// C API: project lifecycle (create/open/save/close, BE-4) and editing
// (commands, transactions, undo/redo, read queries).
#include <chrono>
#include <filesystem>
#include <mutex>
#include <random>
#include <string>
#include <system_error>
#include <unordered_map>

#include "api/api_util.h"
#include "api/engine_impl.h"
#include "api/preview_internal.h"
#include "api/project_impl.h"
#include "api/recorder_api.h"
#include "api/talkshow_api.h"
#include "api/text_api.h"
#include "autocut_engine.h"
#include "model/json_io.h"
#include "package/media_store.h"
#include "persist/project_store.h"

#if defined(_WIN32)
#include <windows.h>
#else
#include <unistd.h>
#endif

using ac::api::guard;
using ac::api::guard_value;
using ac::api::set_error;
using ac::model::Json;
namespace fs = std::filesystem;

namespace ac::api {
namespace {

std::mutex& registry_mutex() {
  static std::mutex m;
  return m;
}
std::unordered_map<ac_project*, ac_engine*>& registry() {
  static std::unordered_map<ac_project*, ac_engine*> r;
  return r;
}

std::string dump(const Json& j) { return j.dump(-1, ' ', false, Json::error_handler_t::replace); }

uint64_t random_seed() {
  std::random_device rd;
  return (static_cast<uint64_t>(rd()) << 32) ^ rd();
}

// Diagnostic content of .lock (who holds the project).
std::string lock_content() {
#if defined(_WIN32)
  const unsigned long pid = GetCurrentProcessId();
#else
  const unsigned long pid = static_cast<unsigned long>(getpid());
#endif
  return "{\"pid\":" + std::to_string(pid) + ",\"since\":\"" + ac::persist::now_iso8601_utc() + "\"}";
}

ac_result store_json(const Json& j, char** out, const char* fn) {
  if (out == nullptr) return AC_OK;
  char* s = dup_cstring(dump(j));
  if (s == nullptr) return set_error(AC_ERR_NO_MEMORY, "%s: out of memory", fn);
  *out = s;
  return AC_OK;
}

// Wraps an opened/created document into a registered project handle with its
// autosave/media worker running. `project` already holds the .lock.
ac_project* finish_open(ac_engine* engine, std::unique_ptr<ac_project> project, const char* project_dir,
                        const ac::model::Document& doc, const ac::model::UiState& ui, bool dirty) {
  project->engine = engine;
  project->dir = project_dir;
  project->session = std::make_unique<ac::model::Session>(doc, random_seed());
  project->session->set_ui(ui);
  const std::string project_id = doc.id;
  project->session->set_listener([engine, project_id, handle = project.get()](int64_t revision,
                                                                             const ac::model::ChangeSet& changes) {
    ac::api::previews_on_project_changed(handle);  // re-render the current frame (BE-7)
    OwnedEvent ev;
    ev.type = AC_EVENT_PROJECT_CHANGED;
    ev.object_id = project_id;
    ev.value_i64 = revision;
    ev.json = dump(changes.to_json());
    engine->events.push(std::move(ev));
  });
  project->runtime = std::make_unique<ProjectRuntime>(engine, ac::persist::u8_path(project_dir),
                                                      project->session.get(), project_id);
  project->runtime->start(dirty ? -1 : 0, 0);
  if (dirty) project->runtime->notify_change();
  ac_project* raw = project.release();
  {
    std::lock_guard<std::mutex> lock(registry_mutex());
    registry().emplace(raw, engine);
  }
  return raw;
}

// Adds the runtime media status ("online"/"offline"/"probing") to media JSON.
void add_media_status(const ac_project* project, Json* media) {
  if (!media->is_object() || !media->contains("id") || !media->contains("locator")) return;
  ProjectRuntime::MediaStatus st;
  if (project->runtime->media_status((*media)["id"].get<std::string>(), &st)) {
    (*media)["status"] = st.status;
    (*media)["resolvedPath"] = st.resolved_path.empty() ? Json(nullptr) : Json(st.resolved_path);
  } else {
    (*media)["status"] = "probing";
  }
}

// Text commands: the result gets the layout (lines, widths, flags) of the
// affected text clip so the UI can show "title too long" at once.
void add_text_layout(const ac_project* project, Json* result) {
  if (!result->is_object() || !result->contains("clipId") || !(*result)["clipId"].is_string()) return;
  Json clip;
  ac_result code = AC_OK;
  std::string err;
  if (!project->session->query("object:" + (*result)["clipId"].get<std::string>(), &clip, &code, &err)) return;
  if (!clip.is_object() || clip.value("type", std::string()) != "text" || !clip.contains("text")) return;
  try {
    (*result)["textLayout"] = text_layout_json(project->engine, clip["text"]);
  } catch (const std::exception&) {
    (*result)["textLayout"] = nullptr;
  }
}

}  // namespace

std::string new_project_id() {
  ac::model::IdGenerator ids(random_seed());
  return ids.next("p") + ids.next("x").substr(2);
}

std::set<std::string> store_hashes_in_use() {
  std::set<std::string> out;
  std::lock_guard<std::mutex> lock(registry_mutex());
  for (const auto& [project, engine] : registry())
    project->session->any_version([&](const model::Document& doc) {
      for (const auto& m : doc.media) package::collect_hashes(m->locator.dump(-1, ' ', false, Json::error_handler_t::replace), &out);
      return false;
    });
  return out;
}

bool is_live_project(const ac_project* project) {
  if (project == nullptr) return false;
  std::lock_guard<std::mutex> lock(registry_mutex());
  return registry().count(const_cast<ac_project*>(project)) != 0;
}

void close_projects_of(ac_engine* engine) {
  std::vector<ac_project*> victims;
  {
    std::lock_guard<std::mutex> lock(registry_mutex());
    for (auto it = registry().begin(); it != registry().end();) {
      if (it->second == engine) {
        victims.push_back(it->first);
        it = registry().erase(it);
      } else {
        ++it;
      }
    }
  }
  for (ac_project* p : victims) {
    p->runtime->save_now();  // best effort: failures are reported as PROJECT_SAVE_FAILED
    detach_recorders_of(p);
    detach_previews_of(p);
    delete p;
  }
}

}  // namespace ac::api

#define AC_CHECK_ENGINE(fn_name, engine)                                                \
  do {                                                                                   \
    if (!ac::api::is_live_engine(engine))                                                \
      return set_error(AC_ERR_INVALID_ARGUMENT, "%s: invalid engine handle", fn_name);   \
  } while (0)

#define AC_CHECK_PROJECT(fn_name, project)                                               \
  do {                                                                                   \
    if (!ac::api::is_live_project(project))                                              \
      return set_error(AC_ERR_INVALID_ARGUMENT, "%s: invalid project handle", fn_name);  \
  } while (0)

extern "C" AC_API ac_result ac_project_create(ac_engine* engine, const char* project_dir, const char* init_json,
                                              ac_project** out_project) {
  return guard(__func__, [&]() -> ac_result {
    if (out_project != nullptr) *out_project = nullptr;
    if (!ac::api::is_live_engine(engine))
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_project_create: invalid engine handle");
    if (out_project == nullptr) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_project_create: out_project is NULL");
    if (project_dir == nullptr || project_dir[0] == '\0')
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_project_create: project_dir is required");
    if (init_json == nullptr) return set_error(AC_ERR_INVALID_ARGUMENT, "bad_json: init_json is NULL");

    Json init;
    try {
      init = Json::parse(init_json);
    } catch (const nlohmann::json::parse_error& e) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_json: %s", e.what());
    }
    if (!init.is_object()) return set_error(AC_ERR_INVALID_ARGUMENT, "bad_json: init_json must be an object");

    // Build the initial document through the regular commands so the same
    // validation applies (name length, aspect, fps).
    ac::model::IdGenerator ids(ac::api::random_seed());
    ac::model::DocumentPtr doc =
        std::make_shared<const ac::model::Document>(ac::model::make_empty_document(ac::api::new_project_id(), ""));
    try {
      Json cmds = Json::array();
      cmds.push_back(Json{{"cmd", "project.set_name"}, {"name", init.value("name", std::string())}});
      if (init.contains("aspect")) cmds.push_back(Json{{"cmd", "project.set_aspect"}, {"aspect", init["aspect"]}});
      if (init.contains("fps")) cmds.push_back(Json{{"cmd", "project.set_fps"}, {"fps", init["fps"]}});
      if (init.contains("creatorId") && !init["creatorId"].is_null())
        cmds.push_back(Json{{"cmd", "project.set_creator"}, {"creatorId", init["creatorId"]}});
      for (const auto& c : cmds) doc = ac::model::apply_command(doc, c, ids).doc;
      // Default live date in file names of child clips (F-074 item 7).
      auto dated = std::make_shared<ac::model::Document>(*doc);
      dated->extra["createdAt"] = ac::persist::now_iso8601_utc();
      doc = std::move(dated);
    } catch (const ac::model::CommandError& e) {
      return set_error(e.code(), "%s", e.what());
    } catch (const nlohmann::json::exception& e) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_json: %s", e.what());
    }

    const fs::path dir = ac::persist::u8_path(project_dir);
    std::error_code ec;
    if (fs::exists(dir, ec)) return set_error(AC_ERR_INVALID_ARGUMENT, "project_dir_exists: %s", project_dir);
    fs::create_directories(dir, ec);
    if (ec) return set_error(AC_ERR_IO, "io_error: cannot create %s: %s", project_dir, ac::persist::error_text(ec.value()).c_str());

    auto project = std::make_unique<ac_project>();
    const ac::persist::IoStatus ls = project->lock.acquire(dir / ac::persist::kLockFile, ac::api::lock_content());
    if (!ls.ok()) {
      fs::remove_all(dir, ec);
      return set_error(ls.code, "%s", ls.message.c_str());
    }
    // The project exists on disk from the start (F-001: autosave from creation).
    const ac::persist::SaveResult sr = ac::persist::save_project(dir, *doc, ac::model::UiState{});
    if (!sr.status.ok()) {
      project->lock.release();
      fs::remove_all(dir, ec);
      return set_error(sr.status.code, "%s", sr.status.message.c_str());
    }
    *out_project = ac::api::finish_open(engine, std::move(project), project_dir, *doc, ac::model::UiState{},
                                        /*dirty=*/false);
    AC_LOGI(engine->logger, "project", "created project %s in %s", doc->id.c_str(), project_dir);
    return AC_OK;
  });
}

extern "C" AC_API ac_result ac_project_open(ac_engine* engine, const char* project_dir, ac_project** out_project,
                                            char** out_warnings_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_project != nullptr) *out_project = nullptr;
    if (out_warnings_json != nullptr) *out_warnings_json = nullptr;
    AC_CHECK_ENGINE("ac_project_open", engine);
    if (out_project == nullptr) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_project_open: out_project is NULL");
    if (project_dir == nullptr || project_dir[0] == '\0')
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_project_open: project_dir is required");
    const auto t0 = std::chrono::steady_clock::now();
    const fs::path dir = ac::persist::u8_path(project_dir);
    std::error_code ec;
    if (!fs::is_directory(dir, ec)) return set_error(AC_ERR_NOT_FOUND, "not_a_project: %s does not exist", project_dir);

    auto project = std::make_unique<ac_project>();
    const ac::persist::IoStatus ls = project->lock.acquire(dir / ac::persist::kLockFile, ac::api::lock_content());
    if (!ls.ok()) return set_error(ls.code, "%s", ls.message.c_str());

    ac::persist::LoadResult lr = ac::persist::load_project(dir);
    if (lr.code != AC_OK) return set_error(lr.code, "%s", lr.message.c_str());  // lock released by ~ac_project

    // A recovered or migrated document is written back by the next autosave.
    // A damaged main file is moved aside first so the good .prev survives.
    bool dirty = false;
    for (const auto& w : lr.warnings) {
      const std::string code = w.value("code", std::string());
      if (code == "recovered_from_temp" || code == "recovered_from_backup") {
        const fs::path main = dir / ac::persist::kProjectFile;
        if (fs::exists(main, ec)) ac::persist::rename_over(main, dir / "project.acproj.corrupt");
        dirty = true;
      } else if (code == "migrated") {
        dirty = true;
      }
    }
    Json warnings = lr.warnings;
    const Json font_warnings = ac::api::missing_font_warnings(engine, lr.doc);
    for (const auto& w : font_warnings) warnings.push_back(w);
    const std::string id = lr.doc.id;
    ac_project* raw = ac::api::finish_open(engine, std::move(project), project_dir, lr.doc, lr.ui, dirty);
    const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
    AC_LOGI(engine->logger, "project", "opened project %s from %s in %.1f ms (%zu warnings)", id.c_str(), project_dir,
            ms, warnings.size());
    if (out_warnings_json != nullptr) {
      const ac_result rc = ac::api::store_json(warnings, out_warnings_json, "ac_project_open");
      if (rc != AC_OK) {
        ac_project_close(raw);
        return rc;
      }
    }
    ac::api::push_font_missing_events(engine, id, font_warnings);
    *out_project = raw;
    return AC_OK;
  });
}

extern "C" AC_API ac_result ac_project_close(ac_project* project) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PROJECT("ac_project_close", project);
    // Save first; on failure the handle stays valid so the app can retry or
    // ask the user (F-001: never lose edits silently).
    const ac::persist::IoStatus st = project->runtime->save_now();
    if (!st.ok()) return set_error(st.code, "%s", st.message.c_str());
    {
      std::lock_guard<std::mutex> lock(ac::api::registry_mutex());
      if (ac::api::registry().erase(project) == 0)
        return set_error(AC_ERR_INVALID_ARGUMENT, "ac_project_close: invalid project handle");
    }
    ac::api::detach_recorders_of(project);  // closes the microphone; previews may still be playing for it
    ac::api::detach_previews_of(project);
    delete project;  // stops the worker, releases .lock
    return AC_OK;
  });
}

extern "C" AC_API ac_result ac_project_save_now(ac_project* project) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PROJECT("ac_project_save_now", project);
    const ac::persist::IoStatus st = project->runtime->save_now();
    return st.ok() ? AC_OK : set_error(st.code, "%s", st.message.c_str());
  });
}

extern "C" AC_API ac_result ac_project_set_autosave_delay(ac_project* project, int32_t delay_ms) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PROJECT("ac_project_set_autosave_delay", project);
    if (delay_ms < 0) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_project_set_autosave_delay: delay_ms < 0");
    project->runtime->set_delay_ms(delay_ms);  // clamped to 5000 (F-001)
    return AC_OK;
  });
}

extern "C" AC_API ac_result ac_project_read_summary(ac_engine* engine, const char* project_dir, char** out_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_json != nullptr) *out_json = nullptr;
    AC_CHECK_ENGINE("ac_project_read_summary", engine);
    if (project_dir == nullptr || out_json == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_project_read_summary: project_dir and out_json are required");
    Json j;
    std::string msg;
    const ac_result rc = ac::persist::read_summary(ac::persist::u8_path(project_dir), &j, &msg);
    if (rc != AC_OK) return set_error(rc, "%s", msg.c_str());
    return ac::api::store_json(j, out_json, "ac_project_read_summary");
  });
}

extern "C" AC_API ac_result ac_project_duplicate(ac_engine* engine, const char* src_dir, const char* new_dir,
                                                 const char* new_name) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_ENGINE("ac_project_duplicate", engine);
    if (src_dir == nullptr || new_dir == nullptr || new_dir[0] == '\0' || new_name == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_project_duplicate: src_dir, new_dir and new_name are required");
    // Same name rules as project.set_name (trim, 1-100 characters).
    std::string name;
    try {
      ac::model::IdGenerator ids(1);
      auto probe = std::make_shared<const ac::model::Document>(ac::model::make_empty_document("p_tmp", ""));
      name = ac::model::apply_command(probe, Json{{"cmd", "project.set_name"}, {"name", new_name}}, ids).doc->name;
    } catch (const ac::model::CommandError& e) {
      return set_error(e.code(), "%s", e.what());
    }
    std::string msg;
    // Until the copy is there, nobody knows that it needs the imported media too.
    std::unique_ptr<ac::package::StoreLock> guard_store;
    try {
      guard_store = std::make_unique<ac::package::StoreLock>(
          ac::package::StorePaths{ac::persist::u8_path(engine->app_data_dir)});
    } catch (const ac::package::PackageError& e) {
      return set_error(e.code(), "%s", e.what());
    }
    const ac_result rc = ac::persist::duplicate_project(ac::persist::u8_path(src_dir), ac::persist::u8_path(new_dir),
                                                        ac::api::new_project_id(), name, &msg);
    return rc == AC_OK ? AC_OK : set_error(rc, "%s", msg.c_str());
  });
}

extern "C" AC_API ac_result ac_project_delete(ac_engine* engine, const char* project_dir, int32_t delete_owned_media) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_ENGINE("ac_project_delete", engine);
    if (project_dir == nullptr || project_dir[0] == '\0')
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_project_delete: project_dir is required");
    const fs::path dir = ac::persist::u8_path(project_dir);
    std::error_code ec;
    // Safety: only ever remove a folder that is recognisably a project.
    const bool is_project = fs::exists(dir / ac::persist::kProjectFile, ec) ||
                            fs::exists(dir / ac::persist::kBackupFile, ec);
    if (!is_project) return set_error(AC_ERR_NOT_FOUND, "not_a_project: %s", project_dir);
    {
      ac::persist::FileLock probe;  // fails if open here or in another process
      const ac::persist::IoStatus ls = probe.acquire(dir / ac::persist::kLockFile, ac::api::lock_content());
      if (!ls.ok()) return set_error(ls.code, "%s", ls.message.c_str());
    }
    // Media of the store that only this project uses (F-073). Trouble with them
    // never keeps the project from being deleted: they just stay.
    const ac::package::StorePaths paths{ac::persist::u8_path(engine->app_data_dir)};
    std::unique_ptr<ac::package::StoreLock> guard_store;
    ac::package::OwnedResult owned;
    if (delete_owned_media != 0) {
      try {
        guard_store = std::make_unique<ac::package::StoreLock>(paths);
        owned = ac::package::owned_media(paths, dir, ac::api::store_hashes_in_use());
        if (!owned.complete)
          AC_LOGW(engine->logger, "project", "imported media kept: cannot read %s", owned.why.c_str());
      } catch (const std::exception& e) {
        owned.items.clear();
        AC_LOGW(engine->logger, "project", "imported media kept: %s", e.what());
      }
    }
    fs::remove_all(dir, ec);
    if (ec) return set_error(AC_ERR_IO, "io_error: cannot delete %s: %s", project_dir, ac::persist::error_text(ec.value()).c_str());
    for (const auto& m : owned.items)
      if (!ac::package::remove_from_store(paths, m.hash))
        AC_LOGW(engine->logger, "project", "imported media %s could not be deleted completely", m.hash.c_str());
    AC_LOGI(engine->logger, "project", "deleted project folder %s", project_dir);
    return AC_OK;
  });
}

extern "C" AC_API ac_result ac_project_execute(ac_project* project, const char* command_json,
                                               char** out_result_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_result_json != nullptr) *out_result_json = nullptr;
    AC_CHECK_PROJECT("ac_project_execute", project);
    if (command_json == nullptr) return set_error(AC_ERR_INVALID_ARGUMENT, "bad_json: command_json is NULL");
    ac::model::ExecResult r;
    const std::string text = command_json;
    Json live = text.find("talkshow.build") != std::string::npos ? Json::parse(text, nullptr, false) : Json();
    const bool building = live.is_object() && live.value("cmd", Json()) == "talkshow.build";
    bool heard = true;
    Json voice = text.find("voice.add") != std::string::npos ? Json::parse(text, nullptr, false) : Json();
    if (voice.is_object() && voice.value("cmd", Json()) == "voice.add") {
      // The file of the recording is looked up here, never taken from the caller.
      const Json id = voice.value("recordingId", Json());
      voice["recording"] = id.is_string() ? ac::api::recording_for_command(project, id.get<std::string>()) : Json();
      r = project->session->execute(voice);
    } else if (building) {
      heard = ac::api::add_live_captions(project, &live);
      r = project->session->execute(live);
    } else {
      r = project->session->execute_json(text);
    }
    if (r.code != AC_OK) {
      if (r.result.is_object()) ac::api::store_json(r.result, out_result_json, "ac_project_execute");
      return set_error(r.code, "%s", r.error.c_str());
    }
    Json result = r.result;
    if (text.find("project.import_range") != std::string::npos) {
      // Its voice recordings must outlive the project they came from (F-020 item 9).
      if (const size_t missing = ac::api::adopt_recordings(project)) result["recordingsMissing"] = missing;
    }
    if (building) {
      ac::api::add_title_flags(project, &result);
      result["warnings"] = heard ? Json::array() : Json::array({"no_transcript"});
    }
    project->runtime->notify_change();
    ac::api::add_text_layout(project, &result);
    return ac::api::store_json(result, out_result_json, "ac_project_execute");
  });
}

extern "C" AC_API ac_result ac_project_begin_transaction(ac_project* project, const char* label, int32_t coalesce) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PROJECT("ac_project_begin_transaction", project);
    std::string err;
    const ac_result rc = project->session->begin_transaction(label != nullptr ? label : "", coalesce != 0, &err);
    return rc == AC_OK ? AC_OK : set_error(rc, "%s", err.c_str());
  });
}

extern "C" AC_API ac_result ac_project_commit_transaction(ac_project* project) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PROJECT("ac_project_commit_transaction", project);
    std::string err;
    const ac_result rc = project->session->commit_transaction(&err);
    if (rc != AC_OK) return set_error(rc, "%s", err.c_str());
    project->runtime->notify_change();
    return AC_OK;
  });
}

extern "C" AC_API ac_result ac_project_rollback_transaction(ac_project* project) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PROJECT("ac_project_rollback_transaction", project);
    std::string err;
    const ac_result rc = project->session->rollback_transaction(&err);
    if (rc != AC_OK) return set_error(rc, "%s", err.c_str());
    project->runtime->notify_change();
    return AC_OK;
  });
}

extern "C" AC_API ac_result ac_project_undo(ac_project* project) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PROJECT("ac_project_undo", project);
    std::string err;
    const ac_result rc = project->session->undo(&err);
    if (rc != AC_OK) return set_error(rc, "%s", err.c_str());
    project->runtime->notify_change();
    return AC_OK;
  });
}

extern "C" AC_API ac_result ac_project_redo(ac_project* project) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PROJECT("ac_project_redo", project);
    std::string err;
    const ac_result rc = project->session->redo(&err);
    if (rc != AC_OK) return set_error(rc, "%s", err.c_str());
    project->runtime->notify_change();
    return AC_OK;
  });
}

extern "C" AC_API ac_result ac_project_get_history(ac_project* project, char** out_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_json != nullptr) *out_json = nullptr;
    AC_CHECK_PROJECT("ac_project_get_history", project);
    if (out_json == nullptr) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_project_get_history: out_json is NULL");
    return ac::api::store_json(project->session->history_json(), out_json, "ac_project_get_history");
  });
}

extern "C" AC_API int64_t ac_project_get_revision(ac_project* project) {
  return guard_value<int64_t>(__func__, -1, [&]() -> int64_t {
    if (!ac::api::is_live_project(project)) {
      set_error(AC_ERR_INVALID_ARGUMENT, "ac_project_get_revision: invalid project handle");
      return -1;
    }
    return project->session->revision();
  });
}

extern "C" AC_API ac_result ac_project_get_json(ac_project* project, const char* query, char** out_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_json != nullptr) *out_json = nullptr;
    AC_CHECK_PROJECT("ac_project_get_json", project);
    if (query == nullptr || out_json == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_project_get_json: query and out_json are required");
    Json j;
    ac_result code = AC_OK;
    std::string err;
    if (std::string(query) == "recordings")
      return ac::api::store_json(ac::api::pending_recordings(project), out_json, "ac_project_get_json");
    if (!project->session->query(query, &j, &code, &err)) return set_error(code, "%s", err.c_str());
    if (std::string(query) == "media") {
      for (auto& m : j) ac::api::add_media_status(project, &m);
    } else if (std::string(query).rfind("object:", 0) == 0) {
      ac::api::add_media_status(project, &j);
      if (j.is_object() && j.value("type", std::string()) == "text" && j.contains("text")) {
        try {
          j["textLayout"] = ac::api::text_layout_json(project->engine, j["text"]);
        } catch (const std::exception&) {
          j["textLayout"] = nullptr;
        }
      }
    }
    return ac::api::store_json(j, out_json, "ac_project_get_json");
  });
}
