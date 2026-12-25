// Project folder format (overview §5): project.acproj (+ .prev backup, .tmp
// while writing), summary.json, .lock. Pure functions over a directory; the
// open-project lifecycle (lock, autosave) lives in the API layer.
#pragma once

#include <filesystem>
#include <functional>
#include <map>
#include <string>
#include <vector>

#include "model/session.h"
#include "model/types.h"
#include "persist/file_io.h"

namespace ac::persist {

inline constexpr const char* kProjectFile = "project.acproj";
inline constexpr const char* kBackupFile = "project.acproj.prev";
inline constexpr const char* kTempFile = "project.acproj.tmp";
inline constexpr const char* kSummaryFile = "summary.json";
inline constexpr const char* kLockFile = ".lock";

// One migration step: JSON of version N -> JSON of version N+1 (pure).
using MigrationStep = std::function<model::Json(const model::Json&)>;
// steps[N] migrates N -> N+1. Production table: format v1 is the first
// version, so it is empty; tests inject their own.
const std::map<int, MigrationStep>& default_migrations();

struct SaveResult {
  IoStatus status;
  int64_t bytes = 0;
  double elapsed_ms = 0;
};

struct LoadResult {
  ac_result code = AC_OK;
  std::string message;
  model::Document doc;
  model::UiState ui;
  model::Json warnings = model::Json::array();  // [{"code":"recovered_from_backup",..}, {"code":"migrated",..}]
};

// Serialises document + UI state to the file format (relative media locators
// are recomputed against `dir`).
std::string serialize_project(const model::Document& doc, const model::UiState& ui, const std::filesystem::path& dir);

// Writes project.acproj atomically (tmp -> fsync -> replace, previous kept as
// .prev) and then summary.json. On failure the previous files are untouched.
SaveResult save_project(const std::filesystem::path& dir, const model::Document& doc, const model::UiState& ui);

// Loads the newest valid copy: project.acproj, else a complete .tmp, else
// .prev. VERSION_TOO_NEW when minReaderVersion is above this engine;
// CORRUPT_FILE when no copy is readable; NOT_FOUND when the folder has none.
// Older versions are migrated with `migrations` (original kept as
// project.acproj.v<N>.bak).
LoadResult load_project(const std::filesystem::path& dir,
                        const std::map<int, MigrationStep>& migrations = default_migrations());

// The project as it is stored, for readers that must not write to the folder
// (load_project keeps a .bak when it migrates). `json` is untouched: not
// migrated, unknown fields included; `doc` and `ui` are what the engine makes of it.
struct StoredProject {
  ac_result code = AC_OK;
  std::string message;
  model::Json json;
  model::Document doc;
  model::UiState ui;
};
StoredProject read_project(const std::filesystem::path& dir);

// Checks the version, migrates in memory and builds the document. AC_OK,
// AC_ERR_VERSION_TOO_NEW or AC_ERR_CORRUPT_FILE with *message. Never throws.
// `migrated_from` (may be null) = the version of the file when it was older, else -1.
ac_result decode_project(model::Json j, const std::map<int, MigrationStep>& migrations, model::Document* doc,
                         model::UiState* ui, int* migrated_from, std::string* message);

// File a media locator points to now (relative to the project folder first,
// then absolute); empty when there is none. platformRef is not looked at.
std::filesystem::path find_media_file(const std::filesystem::path& dir, const model::Json& locator);
// "relative" of a locator for `file`: null on another drive.
model::Json relative_locator(const std::filesystem::path& file, const std::filesystem::path& dir);

// Copies the last SAVED state of `src` into the new folder `dst` (must not
// exist) under a new id and name. Media files are shared, not copied.
ac_result duplicate_project(const std::filesystem::path& src, const std::filesystem::path& dst,
                            const std::string& new_id, const std::string& new_name, std::string* message);

// summary.json content for the project list (F-001 item 3).
model::Json make_summary(const model::Document& doc);
// Reads summary.json, or derives it from the project file when missing/corrupt.
ac_result read_summary(const std::filesystem::path& dir, model::Json* out, std::string* message);

std::string now_iso8601_utc();

}  // namespace ac::persist
