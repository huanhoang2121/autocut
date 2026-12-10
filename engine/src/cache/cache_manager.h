// Disk cache manager (overview.md §7): entries keyed by media fingerprint under
// <cache>/media/<fp>/, LRU eviction by a per-entry "last used" stamp, quota,
// pinning of entries in use, and a tmp/ folder cleared at start-up.
// Everything here is re-creatable: deleting the cache never breaks a project.
#pragma once

#include <cstdint>
#include <filesystem>
#include <map>
#include <mutex>
#include <string>

namespace ac::cache {

// Desktop 20 GB, mobile 4 GB (overview.md §7, adjustable in settings).
int64_t default_quota_bytes() noexcept;

// "xxh3:9f2c..." -> "xxh3-9f2c..."; empty string if the fingerprint has
// characters that are not safe in a file name.
std::string fingerprint_dir_name(const std::string& fingerprint);

class CacheManager {
 public:
  CacheManager(std::filesystem::path root, int64_t quota_bytes);

  const std::filesystem::path& root() const noexcept { return root_; }
  int64_t quota_bytes() const noexcept { return quota_; }

  // <root>/media/<fp>/ (created) and marks it used now. Empty path on failure.
  std::filesystem::path media_dir(const std::string& fingerprint);
  std::filesystem::path tmp_dir() const { return root_ / "tmp"; }

  // Pinned entries are never evicted (open waveforms, running thumbnail tasks).
  void pin(const std::string& fingerprint);
  void unpin(const std::string& fingerprint);

  struct Usage {
    int64_t bytes = 0;
    int64_t entries = 0;
  };
  Usage usage() const;

  // Evicts least recently used unpinned media entries until usage <= quota.
  // Returns the number of bytes freed.
  int64_t enforce_quota();

  // Removes leftovers of interrupted tasks in tmp/ (start-up).
  void clear_tmp();

 private:
  std::filesystem::path root_;
  int64_t quota_;
  mutable std::mutex mutex_;
  std::map<std::string, int> pins_;  // dir name -> count
};

// RAII pin.
class PinGuard {
 public:
  PinGuard(CacheManager* cache, std::string fingerprint) : cache_(cache), fp_(std::move(fingerprint)) {
    if (cache_ != nullptr) cache_->pin(fp_);
  }
  ~PinGuard() {
    if (cache_ != nullptr) cache_->unpin(fp_);
  }
  PinGuard(const PinGuard&) = delete;
  PinGuard& operator=(const PinGuard&) = delete;

 private:
  CacheManager* cache_;
  std::string fp_;
};

}  // namespace ac::cache
