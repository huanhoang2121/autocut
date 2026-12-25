// Files the engine manages for project packages (F-073, m3-project-package.md):
//
//   <app_data>/media-store/<xxh3-128>/<name>   imported media, shared by content
//   <app_data>/staging/<id>/                   one import at work: .lock, state.json, media, project
//   <app_data>/jobs/package-jobs.json          ".part" files being written, for the clean-up
//   <app_data>/jobs/package.lock               guards all of the above between threads and processes
//
// There is no list of who uses what: it is read from the projects themselves,
// and as long as one of them cannot be read, nothing is deleted. An import
// names the media it relies on in its state.json before it starts to copy, so a
// project deleted meanwhile leaves them alone.
#pragma once

#include <cstdint>
#include <filesystem>
#include <functional>
#include <set>
#include <stdexcept>
#include <string>
#include <vector>

#include <nlohmann/json.hpp>

#include "persist/file_io.h"

namespace ac::package {

namespace fs = std::filesystem;
using Json = nlohmann::json;
using persist::IoStatus;

// Failure of a package operation: what() = "<reason>: <text>", `detail` = extra
// fields of the event JSON.
class PackageError : public std::runtime_error {
 public:
  PackageError(ac_result code, const std::string& message, Json detail = Json::object())
      : std::runtime_error(message), code_(code), detail_(std::move(detail)) {}
  explicit PackageError(const IoStatus& st) : PackageError(st.code, st.message) {}
  ac_result code() const noexcept { return code_; }
  const Json& detail() const noexcept { return detail_; }

 private:
  ac_result code_;
  Json detail_;
};

using Cancelled = std::function<bool()>;

struct StorePaths {
  fs::path app_data;
  fs::path store() const { return app_data / "media-store"; }
  fs::path staging() const { return app_data / "staging"; }
  fs::path jobs() const { return app_data / "jobs"; }
};

// Held for short steps only (planning, renames, deletions), never while copying.
class StoreLock {
 public:
  // Waits up to 30 s. Throws AC_ERR_BUSY "store_busy", AC_ERR_CANCELLED, AC_ERR_IO.
  explicit StoreLock(const StorePaths& paths, const Cancelled& cancelled = {});

 private:
  persist::FileLock lock_;
};

// Deletes a folder of ours; tries for a second when something still has a file open.
bool remove_tree(const fs::path& dir);
// The same for one file or empty folder. True when it is gone.
bool remove_one(const fs::path& path);

bool is_hash(const std::string& s);  // 32 lowercase hex digits
// Symbolic link or junction: never followed when something is to be deleted.
bool is_link(const fs::path& p);
// "<prefix><16 random hex digits>"
std::string random_id(const char* prefix);
// Last component of a path of any platform, made safe as a file name on all of
// them; at most 100 bytes, the extension is kept.
std::string store_file_name(const std::string& original);
// Renames without replacing; waits a moment for virus scanners and indexers.
IoStatus move_into_place(const fs::path& from, const fs::path& to);
bool same_volume(const fs::path& a, const fs::path& b);

// Regular file of `bytes` bytes stored under `hash`, or an empty path.
fs::path find_in_store(const StorePaths& paths, const std::string& hash, uint64_t bytes);
// Bytes of the files directly in media-store/<hash>.
uint64_t stored_bytes(const StorePaths& paths, const std::string& hash);
// Deletes the files directly in media-store/<hash> and then the folder. False
// when something had to stay. Never leaves media-store, never follows links.
bool remove_from_store(const StorePaths& paths, const std::string& hash);

// --- who uses the media --------------------------------------------------------
struct References {
  bool complete = true;  // false: a project could not be read, `why` names it
  std::string why;
  std::set<std::string> hashes;
};
// Hashes that appear as a folder in any path of `text` (JSON or plain).
void collect_hashes(const std::string& text, std::set<std::string>* out);
// All projects directly in `roots` (their .prev and .tmp too) except `skip`, and
// all imports at work except the one called `skip_staging`.
References find_references(const StorePaths& paths, const std::vector<fs::path>& roots, const fs::path& skip,
                           const std::string& skip_staging = {});

struct OwnedMedia {
  std::string media_id;
  std::string name;
  std::string hash;
  uint64_t bytes = 0;
};
struct OwnedResult {
  bool complete = true;
  std::string why;
  std::vector<OwnedMedia> items;
};
// Store media only the project in `dir` uses. `in_use`: hashes needed by open projects.
OwnedResult owned_media(const StorePaths& paths, const fs::path& dir, const std::set<std::string>& in_use);

// --- journal of ".part" files ---------------------------------------------------
// One package being written: the entry is there before the file is created and
// goes away with this object, whatever happened to the file.
class PartJob {
 public:
  PartJob(const StorePaths& paths) : paths_(paths) {}
  ~PartJob();
  PartJob(const PartJob&) = delete;
  PartJob& operator=(const PartJob&) = delete;
  // StoreLock held by the caller.
  void begin(const fs::path& part);

 private:
  StorePaths paths_;
  std::string id_;
  persist::FileLock lock_;
};

// Removes what a killed app left behind: staging areas and ".part" files whose
// lock nobody holds, media moved to the store for a project that never appeared.
void clean_up(const StorePaths& paths, const std::function<void(const std::string&)>& log);

// --- tests ------------------------------------------------------------------------
// Called at named steps; a status that is not AC_OK makes that step fail.
using Checkpoint = std::function<IoStatus(const std::string& step, const fs::path& path)>;
void set_checkpoint_for_test(Checkpoint fn);
void checkpoint(const char* step, const fs::path& path);  // throws PackageError

}  // namespace ac::package
