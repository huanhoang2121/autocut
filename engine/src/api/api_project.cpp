// C API: project lifecycle (in-memory part, BE-3) and editing
// (commands, transactions, undo/redo, read queries).
#include <filesystem>
#include <mutex>
#include <random>
#include <string>
#include <system_error>
#include <unordered_map>

#include "api/api_util.h"
#include "api/engine_impl.h"
#include "api/project_impl.h"
#include "autocut_engine.h"
#include "model/json_io.h"

using ac::api::guard;
using ac::api::guard_value;
using ac::api::set_error;
using ac::model::Json;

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

std::filesystem::path u8_path(const std::string& s) {
#if defined(__cpp_lib_char8_t)
  return std::filesystem::path(std::u8string(s.begin(), s.end()));
#else
  return std::filesystem::u8path(s);
#endif
}

ac_result store_json(const Json& j, char** out, const char* fn) {
  if (out == nullptr) return AC_OK;
  char* s = dup_cstring(dump(j));
  if (s == nullptr) return set_error(AC_ERR_NO_MEMORY, "%s: out of memory", fn);
  *out = s;
  return AC_OK;
}

}  // namespace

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
  for (ac_project* p : victims) delete p;
}

}  // namespace ac::api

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
    ac::model::DocumentPtr doc = std::make_shared<const ac::model::Document>(
        ac::model::make_empty_document(ids.next("p") + ids.next("x").substr(2), ""));
    try {
      Json cmds = Json::array();
      cmds.push_back(Json{{"cmd", "project.set_name"}, {"name", init.value("name", std::string())}});
      if (init.contains("aspect")) cmds.push_back(Json{{"cmd", "project.set_aspect"}, {"aspect", init["aspect"]}});
      if (init.contains("fps")) cmds.push_back(Json{{"cmd", "project.set_fps"}, {"fps", init["fps"]}});
      for (const auto& c : cmds) doc = ac::model::apply_command(doc, c, ids).doc;
    } catch (const ac::model::CommandError& e) {
      return set_error(e.code(), "%s", e.what());
    } catch (const nlohmann::json::exception& e) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_json: %s", e.what());
    }

    const std::filesystem::path dir = ac::api::u8_path(project_dir);
    std::error_code ec;
    if (std::filesystem::exists(dir, ec))
      return set_error(AC_ERR_INVALID_ARGUMENT, "project_dir_exists: %s", project_dir);
    std::filesystem::create_directories(dir, ec);
    if (ec) return set_error(AC_ERR_IO, "io_error: cannot create %s: %s", project_dir, ec.message().c_str());

    auto project = std::make_unique<ac_project>();
    project->engine = engine;
    project->dir = project_dir;
    project->session = std::make_unique<ac::model::Session>(*doc, ac::api::random_seed());
    const std::string project_id = doc->id;
    ac_engine* eng = engine;
    project->session->set_listener([eng, project_id](int64_t revision, const ac::model::ChangeSet& changes) {
      ac::api::OwnedEvent ev;
      ev.type = AC_EVENT_PROJECT_CHANGED;
      ev.object_id = project_id;
      ev.value_i64 = revision;
      ev.json = ac::api::dump(changes.to_json());
      eng->events.push(std::move(ev));
    });
    AC_LOGI(engine->logger, "project", "created project %s in %s (not persisted yet: BE-4)", project_id.c_str(),
            project_dir);
    ac_project* raw = project.release();
    {
      std::lock_guard<std::mutex> lock(ac::api::registry_mutex());
      ac::api::registry().emplace(raw, engine);
    }
    *out_project = raw;
    return AC_OK;
  });
}

extern "C" AC_API ac_result ac_project_close(ac_project* project) {
  return guard(__func__, [&]() -> ac_result {
    {
      std::lock_guard<std::mutex> lock(ac::api::registry_mutex());
      if (project == nullptr || ac::api::registry().erase(project) == 0)
        return set_error(AC_ERR_INVALID_ARGUMENT, "ac_project_close: invalid project handle");
    }
    // BE-4: save if dirty and release the lock file here.
    delete project;
    return AC_OK;
  });
}

extern "C" AC_API ac_result ac_project_execute(ac_project* project, const char* command_json,
                                               char** out_result_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_result_json != nullptr) *out_result_json = nullptr;
    AC_CHECK_PROJECT("ac_project_execute", project);
    if (command_json == nullptr) return set_error(AC_ERR_INVALID_ARGUMENT, "bad_json: command_json is NULL");
    const ac::model::ExecResult r = project->session->execute_json(command_json);
    if (r.code != AC_OK) return set_error(r.code, "%s", r.error.c_str());
    return ac::api::store_json(r.result, out_result_json, "ac_project_execute");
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
    return rc == AC_OK ? AC_OK : set_error(rc, "%s", err.c_str());
  });
}

extern "C" AC_API ac_result ac_project_rollback_transaction(ac_project* project) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PROJECT("ac_project_rollback_transaction", project);
    std::string err;
    const ac_result rc = project->session->rollback_transaction(&err);
    return rc == AC_OK ? AC_OK : set_error(rc, "%s", err.c_str());
  });
}

extern "C" AC_API ac_result ac_project_undo(ac_project* project) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PROJECT("ac_project_undo", project);
    std::string err;
    const ac_result rc = project->session->undo(&err);
    return rc == AC_OK ? AC_OK : set_error(rc, "%s", err.c_str());
  });
}

extern "C" AC_API ac_result ac_project_redo(ac_project* project) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PROJECT("ac_project_redo", project);
    std::string err;
    const ac_result rc = project->session->redo(&err);
    return rc == AC_OK ? AC_OK : set_error(rc, "%s", err.c_str());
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
    if (!project->session->query(query, &j, &code, &err)) return set_error(code, "%s", err.c_str());
    return ac::api::store_json(j, out_json, "ac_project_get_json");
  });
}
