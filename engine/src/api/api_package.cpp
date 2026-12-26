// C API: project packages .acpkg (F-073, engine-api.md sec. 13).
#include <algorithm>
#include <filesystem>
#include <functional>
#include <string>
#include <system_error>

#include <nlohmann/json.hpp>

#include "ac_version.h"
#include "api/api_util.h"
#include "api/engine_impl.h"
#include "api/package_service.h"
#include "api/project_impl.h"
#include "api/text_api.h"
#include "autocut_engine.h"
#include "media/probe.h"
#include "package/project_package.h"
#include "persist/project_store.h"
#include "text/text_layer.h"

namespace pkg = ac::package;
namespace fs = std::filesystem;
using ac::api::guard;
using ac::api::ProgressReporter;
using ac::api::set_error;
using ac::api::TaskOutcome;
using ac::persist::to_u8;
using ac::persist::u8_path;
using Json = nlohmann::json;

namespace ac::api {

PackageService::PackageService() = default;
PackageService::~PackageService() = default;

void PackageService::keep(std::unique_ptr<package::StagedImport> staged) {
  std::lock_guard<std::mutex> lock(m_);
  const std::string id = staged->id();
  waiting_[id] = std::move(staged);
}

std::unique_ptr<package::StagedImport> PackageService::take(const std::string& id) {
  std::lock_guard<std::mutex> lock(m_);
  const auto it = waiting_.find(id);
  if (it == waiting_.end()) return nullptr;
  auto out = std::move(it->second);
  waiting_.erase(it);
  return out;
}

}  // namespace ac::api

namespace {

std::string dump(const Json& j) { return j.dump(-1, ' ', false, Json::error_handler_t::replace); }

ac_result store_json(const Json& j, char** out, const char* fn) {
  *out = ac::api::dup_cstring(dump(j));
  return *out != nullptr ? AC_OK : set_error(AC_ERR_NO_MEMORY, "%s: out of memory", fn);
}

// "<reason>: <text>" of any failure; the code goes to *code.
std::string describe(ac_result* code) {
  try {
    throw;
  } catch (const pkg::PackageError& e) {
    *code = e.code();
    return e.what();
  } catch (const fs::filesystem_error& e) {
    *code = AC_ERR_IO;
    return "io_error: " + ac::persist::error_text(e.code().value());
  } catch (const std::bad_alloc&) {
    *code = AC_ERR_NO_MEMORY;
    return "out of memory";
  } catch (const std::exception& e) {
    *code = AC_ERR_INTERNAL;
    return e.what();
  }
}

// Bad options are reported by the call itself.
struct BadOption {
  ac_result code;
  std::string message;
};

class Options {
 public:
  explicit Options(const char* text) {
    if (text == nullptr || *text == '\0') return;
    j_ = Json::parse(text, nullptr, false);
    if (!j_.is_object()) throw BadOption{AC_ERR_INVALID_ARGUMENT, "bad_json: options must be a JSON object"};
  }
  std::string text(const char* key, const std::string& fallback = {}) const {
    const Json* v = find(key);
    if (v == nullptr) return fallback;
    if (!v->is_string()) bad(key);
    return v->get<std::string>();
  }
  bool flag(const char* key, bool fallback) const {
    const Json* v = find(key);
    if (v == nullptr) return fallback;
    if (!v->is_boolean()) bad(key);
    return v->get<bool>();
  }
  uint64_t bytes(const char* key, uint64_t fallback) const {
    const Json* v = find(key);
    if (v == nullptr) return fallback;
    if (!v->is_number_integer() || v->get<int64_t>() < 0) bad(key);
    return v->get<uint64_t>();
  }
  // One of `allowed`, the first one when not given.
  std::string choice(const char* key, std::initializer_list<const char*> allowed) const {
    const std::string v = text(key, *allowed.begin());
    if (std::none_of(allowed.begin(), allowed.end(), [&](const char* a) { return v == a; })) bad(key);
    return v;
  }
  [[noreturn]] static void bad(const char* key) {
    throw BadOption{AC_ERR_INVALID_ARGUMENT, std::string("bad_option: '") + key + "'"};
  }

 private:
  const Json* find(const char* key) const {
    const auto it = j_.find(key);
    return it == j_.end() || it->is_null() ? nullptr : &*it;
  }
  Json j_ = Json::object();
};

void no_descriptors(const std::string& locator) {
  if (locator.rfind("fd:", 0) == 0 || locator.rfind("content://", 0) == 0)
    throw BadOption{AC_ERR_NOT_IMPLEMENTED, "fd: locators are not supported yet"};
}

using Body = std::function<Json(const pkg::TaskControl&)>;

// Shared frame of the four *_start functions. `prepare` reads the options and
// returns the work; what the work returns is the JSON of TASK_COMPLETED.
ac_result start(const char* fn, const char* kind, ac_engine* engine, const char* path, ac_task_id* out_task,
                const std::function<Body()>& prepare) {
  return guard(fn, [&]() -> ac_result {
    if (out_task != nullptr) *out_task = 0;
    if (!ac::api::is_live_engine(engine)) return set_error(AC_ERR_INVALID_ARGUMENT, "%s: invalid engine handle", fn);
    if (out_task == nullptr || path == nullptr || *path == '\0')
      return set_error(AC_ERR_INVALID_ARGUMENT, "%s: a path and out_task are required", fn);
    Body body;
    try {
      body = prepare();
    } catch (const BadOption& e) {
      return set_error(e.code, "%s", e.message.c_str());
    }
    const ac_task_id id = engine->start_task(
        kind, ac::core::TaskPriority::User,
        [body = std::move(body)](ac::core::TaskContext& ctx, ProgressReporter& reporter) {
          const auto t0 = std::chrono::steady_clock::now();
          pkg::TaskControl control;
          control.cancelled = [&] { return ctx.cancelled(); };
          control.token = ctx.token();
          std::string last_phase;
          control.progress = [&](const char* phase, uint64_t done, uint64_t total, const std::string& entry) {
            const double p = total == 0 ? 0.0 : std::min(0.999, static_cast<double>(done) / static_cast<double>(total));
            const auto ms =
                std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - t0).count();
            const int64_t eta = p > 0.01 ? static_cast<int64_t>(static_cast<double>(ms) * (1 - p) / p) : -1;
            reporter.report(p, eta,
                            dump(Json{{"phase", phase}, {"bytesDone", done}, {"bytesTotal", total}, {"entry", entry}}));
          };
          TaskOutcome o;
          try {
            o.json = dump(body(control));
          } catch (...) {
            o.message = describe(&o.code);
            Json j = Json::object();
            try {
              throw;
            } catch (const pkg::PackageError& e) {
              j = e.detail();
            } catch (...) {
            }
            j["message"] = o.message;
            o.json = dump(j);
            // The broken package is there, whether or not somebody pressed Cancel meanwhile.
            o.final_code = o.code == AC_ERR_CORRUPT_FILE;
          }
          return o;
        });
    if (id == 0) return set_error(AC_ERR_INVALID_STATE, "%s: engine is shutting down", fn);
    *out_task = id;
    return AC_OK;
  });
}

// Fonts of this machine (not bundled ones) the text layers use.
Json system_fonts(const ac::model::Document& doc) {
  std::set<std::string> names;
  for (const auto& t : doc.tracks)
    for (const auto& c : t->items) {
      if (c->type != ac::model::ClipType::Text || !c->text.is_object()) continue;
      try {
        const auto spec = ac::text::TextSpec::from_json(c->text);
        if (spec.font.source == "system") names.insert(spec.font.family);
      } catch (const std::exception&) {
        // Not drawn either.
      }
    }
  return Json(names);
}

Json missing_fonts(ac_engine* engine, const ac::model::Document& doc) {
  std::set<std::string> names;
  for (const auto& w : ac::api::missing_font_warnings(engine, doc)) {
    const Json font = w.value("font", Json());
    if (font.is_object() && font.contains("family") && font["family"].is_string())
      names.insert(font["family"].get<std::string>());
  }
  return Json(names);
}

fs::path projects_dir_of(const Options& o) {
  const std::string dir = o.text("projectsDir");
  if (dir.empty()) throw BadOption{AC_ERR_INVALID_ARGUMENT, "bad_option: 'projectsDir' is required"};
  if (!o.text("mediaStoreDir").empty())
    throw BadOption{AC_ERR_NOT_IMPLEMENTED, "mediaStoreDir: choosing the folder is not supported yet"};
  return u8_path(dir);
}

constexpr uint64_t kReserve = uint64_t{1} << 30;

}  // namespace

extern "C" {

AC_API ac_result ac_package_export_estimate_start(ac_engine* engine, const char* project_dir, const char* options_json,
                                                  ac_task_id* out_task) {
  return start(__func__, "package.estimate", engine, project_dir, out_task, [&]() -> Body {
    const Options o(options_json);
    const std::string destination = o.text("destination");
    no_descriptors(destination);
    return [dir = u8_path(project_dir), destination](const pkg::TaskControl& control) {
      const pkg::Estimate e = pkg::estimate_package(dir, control);
      Json kinds = Json::object(), fits = Json::object(), too_large = Json::object();
      if (!e.partial_media) kinds["full"] = Json{{"bytes", e.package_bytes}, {"confidence", "high"}};
      if (e.has_used) {
        Json whole = Json::array();
        for (const auto& m : e.used.whole) whole.push_back(Json{{"mediaId", m.id}, {"name", m.name}, {"reason", m.reason}});
        kinds["used_ranges"] = Json{{"bytes", e.used.package_bytes}, {"confidence", "high"}, {"wholeMedia", std::move(whole)}};
      }
      Json j{{"project",
              {{"name", e.name},
               {"mediaCount", e.media_count},
               {"clipCount", e.clip_count},
               {"mediaBytes", e.media_bytes},
               {"missingMedia", pkg::to_json(e.missing)},
               {"systemFonts", system_fonts(e.doc)}}},
             {"partialMedia", e.partial_media},
             {"kinds", kinds},
             {"destination", nullptr},
             {"defaultFileName", pkg::default_file_name(e.name)}};
      if (!destination.empty()) {
        const pkg::Destination d = pkg::destination_info(u8_path(destination));
        for (const auto& [kind, k] : kinds.items()) {
          const auto bytes = k["bytes"].get<uint64_t>();
          fits[kind] = !d.free_known || d.free_bytes >= bytes + bytes / 20;
          too_large[kind] = d.max_file_bytes != 0 && bytes > d.max_file_bytes;
        }
        j["destination"] =
            Json{{"freeBytes", d.free_known ? Json(d.free_bytes) : Json(nullptr)},
                 {"fsType", d.fs_type},
                 {"maxFileBytes", d.max_file_bytes != 0 ? Json(d.max_file_bytes) : Json(nullptr)},
                 {"seekable", true},
                 {"fits", std::move(fits)},
                 {"fileTooLarge", std::move(too_large)}};
      }
      return j;
    };
  });
}

AC_API ac_result ac_package_export_start(ac_engine* engine, const char* project_dir, const char* options_json,
                                         const char* output_locator, ac_task_id* out_task) {
  return start(__func__, "package.export", engine, project_dir, out_task, [&]() -> Body {
    const Options o(options_json);
    const bool used_only = o.choice("kind", {"full", "used_ranges"}) != "full";
    if (used_only && !ac::media::ffmpeg_available())
      throw BadOption{AC_ERR_NOT_IMPLEMENTED, "used_ranges: engine built without FFmpeg"};
    if (o.flag("includeStems", false)) throw BadOption{AC_ERR_NOT_IMPLEMENTED, "includeStems: not implemented yet"};
    if (output_locator == nullptr || *output_locator == '\0')
      throw BadOption{AC_ERR_INVALID_ARGUMENT, "ac_package_export_start: output_locator is required"};
    no_descriptors(output_locator);
    pkg::ExportOptions x;
    x.kind = used_only ? pkg::Kind::UsedRanges : pkg::Kind::Full;
    x.app_data = u8_path(engine->app_data_dir);
    x.output = u8_path(output_locator);
    x.mark_missing = o.choice("missingMedia", {"fail", "mark_missing"}) == "mark_missing";
    x.unique_name = o.flag("uniqueName", true);
    x.verify_full = o.choice("verify", {"structure", "full"}) == "full";
    x.engine_version = AC_ENGINE_VERSION_STRING;
    x.app_version = o.text("appVersion", x.engine_version);
    x.platform = ac::api::platform_name();
    return [dir = u8_path(project_dir), x](const pkg::TaskControl& control) {
      return pkg::export_package(dir, x, control);
    };
  });
}

AC_API ac_result ac_package_inspect_start(ac_engine* engine, const char* package_locator, const char* options_json,
                                          ac_task_id* out_task) {
  return start(__func__, "package.inspect", engine, package_locator, out_task, [&]() -> Body {
    const Options o(options_json);
    no_descriptors(package_locator);
    const uint64_t reserve = o.bytes("reserveBytes", kReserve);
    return [file = u8_path(package_locator), projects = projects_dir_of(o), reserve,
            paths = pkg::StorePaths{u8_path(engine->app_data_dir)}](const pkg::TaskControl&) {
      const pkg::Package p = pkg::open_package(file);
      const pkg::Space space = pkg::space_needed(p, paths);
      std::error_code ec;
      const fs::space_info disk = fs::space(paths.app_data, ec);
      const uint64_t free = ec ? 0 : disk.available;
      const auto missing = std::count_if(p.media.begin(), p.media.end(), [](const pkg::PackagedMedia& m) {
        return m.damaged || (m.entry.empty() && m.used);
      });
      const Json writer = p.header.value("writer", Json());
      return Json{{"valid", true},
                  {"formatVersion", p.header.value("formatVersion", Json(1))},
                  {"minReaderVersion", p.header.value("minReaderVersion", Json(1))},
                  {"kind", pkg::to_string(p.kind)},
                  {"partialMedia", p.partial_media},
                  {"writer", writer.is_object() ? writer : Json::object()},
                  {"createdAt", p.header.value("createdAt", Json())},
                  {"project",
                   {{"name", p.doc.name},
                    {"lineageId", p.lineage},
                    {"formatVersion", p.project.value("formatVersion", Json(1))}}},
                  {"mediaCount", p.media.size()},
                  {"packageBytes", p.bytes},
                  {"requiredBytes", space.required},
                  {"dedupBytes", space.reused},
                  {"freeBytes", ec ? Json(nullptr) : Json(free)},
                  {"reserveBytes", reserve},
                  {"fits", ec || (free >= space.required && free - space.required >= reserve)},
                  {"existingProjects", pkg::same_lineage(projects, p.lineage)},
                  {"unsupportedFeatures", pkg::features_of(p.header)},
                  {"missingMedia", missing},
                  {"integrity", p.truncated ? "truncated" : "structure_ok"}};
    };
  });
}

AC_API ac_result ac_package_import_start(ac_engine* engine, const char* package_locator, const char* options_json,
                                         ac_task_id* out_task) {
  return start(__func__, "package.import", engine, package_locator, out_task, [&]() -> Body {
    const Options o(options_json);
    no_descriptors(package_locator);
    pkg::ImportOptions x;
    x.app_data = u8_path(engine->app_data_dir);
    x.projects_dir = projects_dir_of(o);
    x.file = u8_path(package_locator);
    x.name = o.text("name");
    const auto chars = std::count_if(x.name.begin(), x.name.end(), [](char c) { return (c & 0xC0) != 0x80; });
    if (chars > 100) throw BadOption{AC_ERR_INVALID_ARGUMENT, "invalid_name: name must be 1-100 characters"};
    x.reserve_bytes = o.bytes("reserveBytes", kReserve);
    x.project_id = ac::api::new_project_id();
    const std::string on_damaged = o.choice("onDamagedMedia", {"ask", "import_rest", "fail"});
    return [engine, x, on_damaged](const pkg::TaskControl& control) -> Json {
      auto staged = pkg::StagedImport::start(x, control);
      const auto damaged = staged->damaged();
      if (!damaged.empty() && on_damaged == "fail")
        throw pkg::PackageError(AC_ERR_CORRUPT_FILE, "media_damaged: " + std::to_string(damaged.size()) + " files",
                                Json{{"damaged", pkg::to_json(damaged)}});
      if (control.cancelled()) throw pkg::PackageError(AC_ERR_CANCELLED, "cancelled");
      if (!damaged.empty() && on_damaged == "ask") {
        Json j{{"state", "awaiting_confirmation"},
               {"stagingId", staged->id()},
               {"damaged", pkg::to_json(damaged)},
               {"packageBytes", staged->package_bytes()},
               {"packageReleased", true}};
        engine->packages->keep(std::move(staged));
        return j;
      }
      control.progress("finalize", 1, 1, "");
      Json done = staged->finish(control.cancelled);
      done["missingFonts"] = missing_fonts(engine, staged->document());
      return done;
    };
  });
}

AC_API ac_result ac_package_import_finish(ac_engine* engine, const char* staging_id, int32_t accept, char** out_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_json != nullptr) *out_json = nullptr;
    if (!ac::api::is_live_engine(engine) || staging_id == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_package_import_finish: invalid engine or staging_id");
    auto staged = engine->packages->take(staging_id);
    if (!staged) return set_error(AC_ERR_NOT_FOUND, "staging_not_found: %s", staging_id);
    if (accept == 0) {
      staged.reset();
      return out_json != nullptr ? store_json(Json{{"state", "discarded"}}, out_json, "ac_package_import_finish") : AC_OK;
    }
    Json done;
    try {
      done = staged->finish();
    } catch (...) {
      ac_result code = AC_ERR_INTERNAL;
      const std::string message = describe(&code);
      engine->packages->keep(std::move(staged));  // can be tried again
      return set_error(code, "%s", message.c_str());
    }
    done["missingFonts"] = missing_fonts(engine, staged->document());
    return out_json != nullptr ? store_json(done, out_json, "ac_package_import_finish") : AC_OK;
  });
}

AC_API ac_result ac_project_query_owned_media(ac_engine* engine, const char* project_dir, char** out_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_json != nullptr) *out_json = nullptr;
    if (!ac::api::is_live_engine(engine) || project_dir == nullptr || *project_dir == '\0' || out_json == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_project_query_owned_media: invalid engine, project_dir or out_json");
    const fs::path dir = u8_path(project_dir);
    std::error_code ec;
    if (!fs::exists(dir / ac::persist::kProjectFile, ec) && !fs::exists(dir / ac::persist::kBackupFile, ec))
      return set_error(AC_ERR_NOT_FOUND, "not_a_project: %s", project_dir);
    const pkg::OwnedResult r = pkg::owned_media(pkg::StorePaths{u8_path(engine->app_data_dir)}, dir,
                                                ac::api::store_hashes_in_use());
    if (!r.complete) AC_LOGW(engine->logger, "package", "cannot tell who uses the media: %s", r.why.c_str());
    uint64_t sum = 0;
    Json items = Json::array();
    for (const auto& m : r.items) {
      sum += m.bytes;
      items.push_back(Json{{"mediaId", m.media_id}, {"name", m.name}, {"bytes", m.bytes}});
    }
    return store_json(Json{{"complete", r.complete}, {"exclusiveBytes", sum}, {"items", std::move(items)}}, out_json,
                      "ac_project_query_owned_media");
  });
}

}  // extern "C"
