// Project packages (F-073): writing a project with all of its media into one
// .acpkg file and making a new project out of one (m3-project-package.md,
// ADR-010). Works on project folders, never on open projects. All functions
// throw PackageError.
//
// What is in a package is data from somebody else. Entry names never become
// paths, a locator that is not "pkg:<entry>" counts as a missing file, and the
// project is only shown to the rest of the app after it passed the same checks
// as a project file.
#pragma once

#include <cstdint>
#include <filesystem>
#include <functional>
#include <map>
#include <memory>
#include <string>
#include <vector>

#include "core/cancel.h"
#include "media/partial_file.h"
#include "model/types.h"
#include "package/media_store.h"
#include "package/package_reader.h"

namespace ac::package {

struct TaskControl {
  Cancelled cancelled;  // may be empty
  core::CancelToken token;  // same, for what works on media files
  std::function<void(const char* phase, uint64_t done, uint64_t total, const std::string& entry)> progress;
};

// One media item of a project.
struct MediaUse {
  std::string id;
  std::string name;    // original file name
  int clips = 0;       // clips that need it
  bool used = false;   // by a clip or anything else, e.g. the background
};
Json to_json(const std::vector<MediaUse>& media);  // [{mediaId,name,clipCount}]

// --- export -----------------------------------------------------------------------
struct Destination {
  bool free_known = false;
  uint64_t free_bytes = 0;
  std::string fs_type = "unknown";
  uint64_t max_file_bytes = 0;  // 0 = no limit, or not known
};
Destination destination_info(const fs::path& dir);  // AC_ERR_NOT_FOUND when it is not a folder

// "full": every file. "used_ranges": of each file only what the clips use and
// a little more, without cutting or encoding (media/partial_file.h).
enum class Kind { Full, UsedRanges };
const char* to_string(Kind kind) noexcept;

struct WholeMedia {  // kept as a whole in a "used_ranges" package
  std::string id;
  std::string name;
  std::string reason;  // "no_index", "mostly_used", "unsupported"
};
struct UsedEstimate {
  uint64_t package_bytes = 0;
  std::vector<WholeMedia> whole;  // without pictures
};

struct Estimate {
  std::string name;
  size_t media_count = 0;
  size_t clip_count = 0;
  uint64_t media_bytes = 0;    // every file once
  uint64_t package_bytes = 0;
  std::vector<MediaUse> missing;
  bool partial_media = false;  // some media is partial already: no full package
  bool has_used = false;       // false in builds without FFmpeg
  UsedEstimate used;
  model::Document doc;
};
Estimate estimate_package(const fs::path& project_dir, const TaskControl& control = {});
// "<project>_<yyyyMMdd-HHmm>.acpkg", local time.
std::string default_file_name(const std::string& project_name);

struct ExportOptions {
  Kind kind = Kind::Full;
  fs::path app_data;
  fs::path output;
  bool mark_missing = false;
  bool unique_name = true;
  bool verify_full = false;
  std::string app_version;
  std::string engine_version;
  std::string platform;
};
// Returns the result JSON of ac_package_export_start.
Json export_package(const fs::path& project_dir, const ExportOptions& options, const TaskControl& control);

// --- import -----------------------------------------------------------------------
struct PackagedMedia : MediaUse {
  std::string entry;   // empty: was missing when the package was written
  uint64_t bytes = 0;
  std::string xxh3;    // empty when the package was cut off
  bool damaged = false;
  bool partial = false;           // entry is a partial file
  model::MediaRef described;      // what the project says about it
};

// A package opened for reading; the file is closed with the object.
struct Package {
  std::unique_ptr<FileSource> source;
  std::unique_ptr<PackageReader> reader;
  Json header;
  Json project;        // project.acproj as packed
  model::Document doc;
  std::string lineage;
  uint64_t bytes = 0;
  Kind kind = Kind::Full;
  bool partial_media = false;
  bool truncated = false;
  std::vector<PackagedMedia> media;
};
Package open_package(const fs::path& file);

// "features" of the header: this version writes none, so whatever is listed
// there is something it does not know.
Json features_of(const Json& header);

struct Space {
  uint64_t required = 0;  // to be written
  uint64_t reused = 0;    // already in the store
};
Space space_needed(const Package& package, const StorePaths& paths);
// Projects of `projects_dir` that are versions of the packed one: [{dir,name}].
Json same_lineage(const fs::path& projects_dir, const std::string& lineage);

struct ImportOptions {
  fs::path app_data;
  fs::path projects_dir;
  fs::path file;
  std::string name;         // empty: the name in the package
  std::string project_id;   // of the new project, also its folder
  uint64_t reserve_bytes = 0;
};

// An import between copying the media and appearing in the project list. Holds
// its staging area; destroying it before finish() succeeded removes everything.
class StagedImport {
 public:
  // Checks, copies and closes the package.
  static std::unique_ptr<StagedImport> start(const ImportOptions& options, const TaskControl& control);
  ~StagedImport();
  StagedImport(const StagedImport&) = delete;
  StagedImport& operator=(const StagedImport&) = delete;

  const std::string& id() const { return id_; }
  std::vector<MediaUse> damaged() const;
  uint64_t package_bytes() const { return package_bytes_; }
  // Moves everything into place; the project folder comes last. After a failure
  // nothing was changed and it can be called again. Returns the "done" JSON.
  Json finish(const Cancelled& cancelled = {});
  const model::Document& document() const { return doc_; }  // after finish()

 private:
  struct Item : PackagedMedia {
    fs::path staged;  // copied file, empty when it was in the store already
  };
  StagedImport() = default;
  void copy_media(Package& package, const TaskControl& control);
  void write_state(const std::vector<std::string>& placed);
  Json packed_project(const std::map<std::string, fs::path>& files);

  ImportOptions opt_;
  StorePaths paths_;
  std::string id_;
  fs::path dir_;
  persist::FileLock lock_;
  Json project_;
  Json header_;
  Kind kind_ = Kind::Full;
  std::string lineage_;
  std::string thumbnail_;
  std::vector<Item> media_;
  std::vector<std::string> hashes_;  // the store must keep these for this import
  uint64_t package_bytes_ = 0;
  uint64_t copied_bytes_ = 0;
  model::Document doc_;
};

}  // namespace ac::package
