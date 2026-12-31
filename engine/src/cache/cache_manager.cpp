#include "cache/cache_manager.h"

#include <algorithm>
#include <cstdio>
#include <vector>

#if defined(__APPLE__)
#include <TargetConditionals.h>
#endif

namespace ac::cache {

namespace fs = std::filesystem;

namespace {

constexpr const char* kStamp = ".lastused";

int64_t dir_size(const fs::path& dir) {
  int64_t total = 0;
  std::error_code ec;
  for (fs::recursive_directory_iterator it(dir, fs::directory_options::skip_permission_denied, ec), end;
       !ec && it != end; it.increment(ec)) {
    std::error_code ec2;
    if (it->is_regular_file(ec2)) {
      const auto s = it->file_size(ec2);
      if (!ec2) total += static_cast<int64_t>(s);
    }
  }
  return total;
}

void touch(const fs::path& file) {
  std::error_code ec;
  if (!fs::exists(file, ec)) {
#if defined(_WIN32)
    if (std::FILE* f = _wfopen(file.c_str(), L"wb")) std::fclose(f);
#else
    if (std::FILE* f = std::fopen(file.c_str(), "wb")) std::fclose(f);
#endif
  }
  fs::last_write_time(file, fs::file_time_type::clock::now(), ec);
}

}  // namespace

int64_t default_quota_bytes() noexcept {
#if defined(__ANDROID__) || (defined(__APPLE__) && TARGET_OS_IPHONE)
  return int64_t{4} * 1024 * 1024 * 1024;
#else
  return int64_t{20} * 1024 * 1024 * 1024;
#endif
}

std::string fingerprint_dir_name(const std::string& fp) {
  if (fp.empty() || fp.size() > 120) return {};
  std::string out;
  out.reserve(fp.size());
  for (const char c : fp) {
    if ((c >= '0' && c <= '9') || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '-' || c == '_') {
      out += c;
    } else if (c == ':') {
      out += '-';
    } else {
      return {};
    }
  }
  return out;
}

CacheManager::CacheManager(fs::path root, int64_t quota_bytes)
    : root_(std::move(root)), quota_(quota_bytes > 0 ? quota_bytes : default_quota_bytes()) {}

fs::path CacheManager::media_dir(const std::string& fingerprint) {
  const std::string name = fingerprint_dir_name(fingerprint);
  if (name.empty()) return {};
  const fs::path dir = root_ / "media" / name;
  std::error_code ec;
  fs::create_directories(dir, ec);
  if (ec) return {};
  touch(dir / kStamp);
  return dir;
}

void CacheManager::pin(const std::string& fingerprint) {
  std::lock_guard<std::mutex> lock(mutex_);
  ++pins_[fingerprint_dir_name(fingerprint)];
}

void CacheManager::unpin(const std::string& fingerprint) {
  std::lock_guard<std::mutex> lock(mutex_);
  auto it = pins_.find(fingerprint_dir_name(fingerprint));
  if (it != pins_.end() && --it->second <= 0) pins_.erase(it);
}

CacheManager::Usage CacheManager::usage() const {
  Usage u;
  std::error_code ec;
  for (fs::directory_iterator it(root_ / "media", ec), end; !ec && it != end; it.increment(ec)) {
    if (!it->is_directory()) continue;
    ++u.entries;
    u.bytes += dir_size(it->path());
  }
  return u;
}

int64_t CacheManager::enforce_quota() {
  struct Entry {
    fs::path dir;
    std::string name;
    fs::file_time_type used;
    int64_t bytes;
  };
  std::vector<Entry> entries;
  int64_t total = 0;
  std::error_code ec;
  for (fs::directory_iterator it(root_ / "media", ec), end; !ec && it != end; it.increment(ec)) {
    if (!it->is_directory()) continue;
    Entry e{it->path(), it->path().filename().u8string(), {}, dir_size(it->path())};
    std::error_code ec2;
    e.used = fs::last_write_time(it->path() / kStamp, ec2);
    if (ec2) e.used = fs::file_time_type::min();
    total += e.bytes;
    entries.push_back(std::move(e));
  }
  if (total <= quota_) return 0;
  std::sort(entries.begin(), entries.end(), [](const Entry& a, const Entry& b) { return a.used < b.used; });
  int64_t freed = 0;
  for (const Entry& e : entries) {
    if (total - freed <= quota_) break;
    {
      std::lock_guard<std::mutex> lock(mutex_);
      if (pins_.count(e.name) != 0) continue;
    }
    std::error_code ec2;
    fs::remove_all(e.dir, ec2);
    freed += ec2 ? e.bytes - dir_size(e.dir) : e.bytes;
  }
  return freed;
}

void CacheManager::clear_tmp() {
  std::error_code ec;
  fs::remove_all(tmp_dir(), ec);
  fs::create_directories(tmp_dir(), ec);
}

}  // namespace ac::cache
