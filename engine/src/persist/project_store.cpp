#include "persist/project_store.h"

#include <algorithm>
#include <chrono>
#include <ctime>
#include <system_error>

#include "ac_version.h"
#include "audio/recording_store.h"
#include "model/json_io.h"

namespace ac::persist {
namespace fs = std::filesystem;
using model::Json;

const std::map<int, MigrationStep>& default_migrations() {
  // v1 -> v2 (BE-TEXT): text clips gained the "text" object. v1 files cannot
  // contain text clips with content (no command created them), so the step
  // only renumbers; v1 readers keep "text" as an unknown field (round-trip).
  static const std::map<int, MigrationStep> steps{{1, [](const Json& in) { return in; }}};
  return steps;
}

std::string now_iso8601_utc() {
  const auto now = std::chrono::system_clock::now();
  const std::time_t t = std::chrono::system_clock::to_time_t(now);
  std::tm tm{};
#if defined(_WIN32)
  gmtime_s(&tm, &t);
#else
  gmtime_r(&t, &tm);
#endif
  char buf[32];
  std::strftime(buf, sizeof(buf), "%Y-%m-%dT%H:%M:%SZ", &tm);
  return buf;
}

namespace {

// Forward-slash UTF-8 form (generic_string() would go through the ANSI code page on Windows).
std::string generic_u8(const fs::path& p) {
  const auto s = p.generic_u8string();
  return std::string(s.begin(), s.end());
}

std::string dump(const Json& j) { return j.dump(1, '\t', false, Json::error_handler_t::replace); }

// Fills locator.relative for media with an absolute path (overview §5.3: the
// relative path is tried before the absolute one when the folder moves).
Json with_relative_locators(Json doc, const fs::path& dir) {
  if (!doc.contains("media")) return doc;
  for (auto& m : doc["media"]) {
    if (!m.contains("locator") || !m["locator"].is_object()) continue;
    Json& loc = m["locator"];
    if (!loc.contains("absolute") || !loc["absolute"].is_string()) continue;
    // A relative locator is computed once (first save after media.add/relink)
    // and then kept: it is what still works when the folder has been moved
    // together with its media while the absolute path went stale.
    if (loc.contains("relative") && loc["relative"].is_string()) continue;
    const fs::path abs = u8_path(loc["absolute"].get<std::string>());
    const fs::path rel = abs.lexically_relative(dir);
    loc["relative"] = rel.empty() ? Json(nullptr) : Json(generic_u8(rel));
  }
  return doc;
}

struct Candidate {
  const char* file;
  const char* warning;  // null for the main file
};

}  // namespace

std::string serialize_project(const model::Document& doc, const model::UiState& ui, const fs::path& dir) {
  Json j = with_relative_locators(model::to_json(doc), dir);
  j["writer"] = Json{{"engine", AC_ENGINE_VERSION_STRING}};
  j["savedAt"] = now_iso8601_utc();
  j["ui"] = Json{{"playheadFl", ui.playhead_fl}, {"timelineZoom", ui.zoom}};
  if (!ui.subclip_exports.empty()) j["subclipExports"] = ui.subclip_exports;
  return dump(j);
}

Json make_summary(const model::Document& doc) {
  return Json{{"format", "autocut.summary"},
              {"formatVersion", model::kFormatVersion},
              {"id", doc.id},
              {"name", doc.name},
              {"aspect", doc.settings.aspect},
              {"fps", model::rational_to_json(doc.settings.fps)},
              {"durationFl", doc.duration_fl()},
              {"clipCount", doc.clip_count()},
              {"mediaCount", doc.media.size()},
              {"creatorId", doc.extra.value("creatorId", Json(nullptr))},
              {"modifiedAt", now_iso8601_utc()},
              {"thumbnail", nullptr}};  // thumbnail.jpg: written by the render path (BE-5/BE-6)
}

SaveResult save_project(const fs::path& dir, const model::Document& doc, const model::UiState& ui) {
  const auto t0 = std::chrono::steady_clock::now();
  SaveResult r;
  const std::string data = serialize_project(doc, ui, dir);
  r.bytes = static_cast<int64_t>(data.size());
  const fs::path main = dir / kProjectFile;
  const fs::path tmp = dir / kTempFile;
  r.status = write_file_durable(tmp, data);
  if (r.status.ok()) r.status = replace_with_backup(main, tmp, dir / kBackupFile);
  if (r.status.ok()) {
    sync_directory(dir);
    // The summary is a cache for the project list: write it atomically too,
    // but a failure here never fails the save (it is derived data).
    const fs::path stmp = dir / "summary.json.tmp";
    if (write_file_durable(stmp, dump(make_summary(doc))).ok()) rename_over(stmp, dir / kSummaryFile);
  } else {
    std::error_code ec;
    fs::remove(tmp, ec);  // keep the previous valid files only
  }
  r.elapsed_ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
  return r;
}

LoadResult load_project(const fs::path& dir, const std::map<int, MigrationStep>& migrations) {
  LoadResult r;
  // Order: main file; a complete .tmp (it is fsynced before the swap, so a
  // parseable one is newer than .prev); the .prev backup.
  const Candidate candidates[] = {{kProjectFile, nullptr},
                                  {kTempFile, "recovered_from_temp"},
                                  {kBackupFile, "recovered_from_backup"}};
  std::string errors;
  bool any_file = false;
  for (const Candidate& c : candidates) {
    std::string text;
    const IoStatus st = read_file(dir / c.file, &text);
    if (st.code == AC_ERR_NOT_FOUND) continue;
    any_file = true;
    if (!st.ok()) {
      errors += st.message + "; ";
      continue;
    }
    Json j;
    try {
      j = Json::parse(text);
    } catch (const nlohmann::json::parse_error& e) {
      errors += std::string(c.file) + ": " + e.what() + "; ";
      continue;
    }
    if (!j.is_object() || j.value("format", std::string()) != "autocut.project") {
      errors += std::string(c.file) + ": not an Autocut project; ";
      continue;
    }
    const int min_reader = j.value("minReaderVersion", 1);
    if (min_reader > model::kFormatVersion) {
      r.code = AC_ERR_VERSION_TOO_NEW;
      r.message = "version_too_new: project needs reader version " + std::to_string(min_reader) +
                  " (this engine reads " + std::to_string(model::kFormatVersion) + ")";
      return r;
    }
    // Migrate older formats step by step; keep the original file once.
    int version = j.value("formatVersion", 1);
    if (version < model::kFormatVersion) {
      const int from = version;
      bool migrated = true;
      while (version < model::kFormatVersion) {
        const auto step = migrations.find(version);
        if (step == migrations.end()) {
          migrated = false;
          break;
        }
        j = step->second(j);
        ++version;
        j["formatVersion"] = version;
      }
      if (!migrated) {
        errors += std::string(c.file) + ": no migration from v" + std::to_string(version) + "; ";
        continue;
      }
      const fs::path bak = dir / (std::string(kProjectFile) + ".v" + std::to_string(from) + ".bak");
      std::error_code ec;
      if (!fs::exists(bak, ec)) write_file_durable(bak, text);
      r.warnings.push_back(Json{{"code", "migrated"}, {"from", from}, {"to", model::kFormatVersion}});
    }
    try {
      r.doc = model::document_from_json(j);
    } catch (const std::exception& e) {
      errors += std::string(c.file) + ": " + e.what() + "; ";
      continue;
    }
    if (j.contains("ui") && j["ui"].is_object()) {
      r.ui.playhead_fl = std::max<int64_t>(0, j["ui"].value("playheadFl", int64_t{0}));
      r.ui.zoom = j["ui"].value("timelineZoom", 1.0);
    }
    if (j.contains("subclipExports") && j["subclipExports"].is_object()) {
      for (auto it = j["subclipExports"].begin(); it != j["subclipExports"].end(); ++it)
        if (it->is_object()) r.ui.subclip_exports[it.key()] = *it;
    }
    if (c.warning != nullptr) {
      r.warnings.push_back(Json{{"code", c.warning}, {"detail", errors}});
    }
    r.code = AC_OK;
    return r;
  }
  r.code = any_file ? AC_ERR_CORRUPT_FILE : AC_ERR_NOT_FOUND;
  r.message = any_file ? "corrupt_file: no readable copy (" + errors + ")"
                       : "not_a_project: " + to_u8(dir / kProjectFile) + " does not exist";
  return r;
}

ac_result duplicate_project(const fs::path& src, const fs::path& dst, const std::string& new_id,
                            const std::string& new_name, std::string* message) {
  LoadResult lr = load_project(src);
  if (lr.code != AC_OK) {
    *message = lr.message;
    return lr.code;
  }
  model::Document doc = lr.doc;
  doc.id = new_id;
  doc.name = new_name;
  // Relative locators point from the source folder: re-anchor them on dst.
  for (auto& m : doc.media) {
    const Json& loc = m->locator;
    if (!loc.contains("relative") || !loc["relative"].is_string()) continue;
    model::MediaRef copy = *m;
    const fs::path target = (src / u8_path(loc["relative"].get<std::string>())).lexically_normal();
    const fs::path rel = target.lexically_relative(dst);
    copy.locator["relative"] = rel.empty() ? Json(nullptr) : Json(generic_u8(rel));
    m = std::make_shared<const model::MediaRef>(std::move(copy));
  }
  std::error_code ec;
  if (fs::exists(dst, ec)) {
    *message = "project_dir_exists: " + to_u8(dst);
    return AC_ERR_INVALID_ARGUMENT;
  }
  fs::create_directories(dst, ec);
  if (ec) {
    *message = "io_error: cannot create " + to_u8(dst) + ": " + error_text(ec.value());
    return AC_ERR_IO;
  }
  // Voice recordings live in the project folder: the copy gets its own (F-020).
  for (auto& m : doc.media) {
    const Json id = m->extra.is_object() ? m->extra.value("recordingId", Json()) : Json();
    if (!id.is_string() || !audio::valid_recording_id(id.get<std::string>())) continue;
    const fs::path from = audio::recording_path(src, id.get<std::string>());
    const fs::path to = audio::recording_path(dst, id.get<std::string>());
    if (!fs::is_regular_file(from, ec)) continue;  // offline before, offline after
    fs::create_directories(to.parent_path(), ec);
    if (!fs::exists(to, ec)) fs::copy_file(from, to, ec);
    if (ec) {
      const std::string why = error_text(ec.value());
      const bool full = ec == std::errc::no_space_on_device;
      fs::remove_all(dst, ec);
      *message = (full ? "disk_full" : "io_error") + std::string(": cannot copy a recording: ") + why;
      return full ? AC_ERR_DISK_FULL : AC_ERR_IO;
    }
    model::MediaRef copy = *m;
    copy.locator["relative"] = generic_u8(to.lexically_relative(dst));
    copy.locator["absolute"] = to_u8(to);
    m = std::make_shared<const model::MediaRef>(std::move(copy));
  }
  const SaveResult sr = save_project(dst, doc, lr.ui);
  if (!sr.status.ok()) {
    fs::remove_all(dst, ec);  // never leave a half-made copy in the project list
    *message = sr.status.message;
    return sr.status.code;
  }
  fs::copy_file(src / "thumbnail.jpg", dst / "thumbnail.jpg", ec);  // optional
  return AC_OK;
}

ac_result read_summary(const fs::path& dir, Json* out, std::string* message) {
  std::string text;
  if (read_file(dir / kSummaryFile, &text).ok()) {
    try {
      Json j = Json::parse(text);
      if (j.is_object() && j.value("format", std::string()) == "autocut.summary") {
        *out = std::move(j);
        return AC_OK;
      }
    } catch (const nlohmann::json::parse_error&) {
    }
  }
  // Missing or damaged summary: derive it from the project (slower path).
  LoadResult lr = load_project(dir);
  if (lr.code != AC_OK) {
    *message = lr.message;
    return lr.code;
  }
  *out = make_summary(lr.doc);
  (*out)["modifiedAt"] = nullptr;  // unknown without the summary file
  (*out)["derived"] = true;
  return AC_OK;
}

}  // namespace ac::persist
