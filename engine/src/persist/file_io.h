// Durable file primitives used by project persistence (BE-4).
// All paths are UTF-8 strings; on Windows the wide API is used underneath.
#pragma once

#include <filesystem>
#include <string>

#include "autocut_engine.h"

namespace ac::persist {

std::filesystem::path u8_path(const std::string& utf8);
std::string to_u8(const std::filesystem::path& p);
// OS error text in UTF-8 (std::error_code::message() is ANSI-code-page text on Windows).
std::string error_text(int os_error_code);

struct IoStatus {
  ac_result code = AC_OK;  // AC_OK, AC_ERR_IO, AC_ERR_DISK_FULL, AC_ERR_NOT_FOUND
  std::string message;
  bool ok() const noexcept { return code == AC_OK; }
};

// Reads a whole file. NOT_FOUND if missing.
IoStatus read_file(const std::filesystem::path& path, std::string* out);

// Writes `data` to `path` (truncating) and flushes it to stable storage
// (FlushFileBuffers / fsync) before returning. DISK_FULL on ENOSPC.
IoStatus write_file_durable(const std::filesystem::path& path, const std::string& data);

// Atomically makes `replacement` the new `target`, keeping the previous
// target as `backup` (if target existed). The target path never disappears
// when it already existed: Windows ReplaceFileW, POSIX link()+rename().
IoStatus replace_with_backup(const std::filesystem::path& target, const std::filesystem::path& replacement,
                             const std::filesystem::path& backup);

// Plain atomic rename over an existing file.
IoStatus rename_over(const std::filesystem::path& from, const std::filesystem::path& to);

// Flushes directory metadata (POSIX); no-op on Windows.
void sync_directory(const std::filesystem::path& dir);

// Exclusive advisory lock on a file, held for the object's lifetime and
// released automatically by the OS if the process dies (no stale locks).
// Windows: CreateFileW with no sharing; POSIX: flock(LOCK_EX | LOCK_NB).
class FileLock {
 public:
  FileLock() = default;
  ~FileLock();
  FileLock(const FileLock&) = delete;
  FileLock& operator=(const FileLock&) = delete;

  // AC_OK, AC_ERR_PROJECT_LOCKED (held elsewhere), AC_ERR_IO.
  IoStatus acquire(const std::filesystem::path& path, const std::string& content);
  void release();
  bool held() const noexcept;

 private:
#if defined(_WIN32)
  void* handle_ = nullptr;
#else
  int fd_ = -1;
#endif
};

}  // namespace ac::persist
