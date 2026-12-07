#include "persist/file_io.h"

#include <algorithm>
#include <cerrno>
#include <cstring>
#include <system_error>

#if defined(_WIN32)
#include <windows.h>
#else
#include <fcntl.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <unistd.h>
#endif

namespace ac::persist {
namespace fs = std::filesystem;

fs::path u8_path(const std::string& utf8) {
#if defined(__cpp_lib_char8_t)
  return fs::path(std::u8string(utf8.begin(), utf8.end()));
#else
  return fs::u8path(utf8);
#endif
}

std::string to_u8(const fs::path& p) {
#if defined(__cpp_lib_char8_t)
  const auto s = p.u8string();
  return std::string(s.begin(), s.end());
#else
  return p.u8string();
#endif
}

std::string error_text(int code) {
#if defined(_WIN32)
  // FormatMessageA would return text in the ANSI code page (e.g. CP932):
  // ask for UTF-16 and convert so every message crossing the C API is UTF-8.
  wchar_t* buf = nullptr;
  const DWORD n = FormatMessageW(FORMAT_MESSAGE_ALLOCATE_BUFFER | FORMAT_MESSAGE_FROM_SYSTEM |
                                     FORMAT_MESSAGE_IGNORE_INSERTS,
                                 nullptr, static_cast<DWORD>(code), 0, reinterpret_cast<wchar_t*>(&buf), 0, nullptr);
  std::string out;
  if (n > 0 && buf != nullptr) {
    const int len = WideCharToMultiByte(CP_UTF8, 0, buf, static_cast<int>(n), nullptr, 0, nullptr, nullptr);
    out.resize(static_cast<size_t>(len));
    WideCharToMultiByte(CP_UTF8, 0, buf, static_cast<int>(n), out.data(), len, nullptr, nullptr);
    while (!out.empty() && (out.back() == '\n' || out.back() == '\r' || out.back() == ' ' || out.back() == '.'))
      out.pop_back();
  }
  if (buf != nullptr) LocalFree(buf);
  return (out.empty() ? std::string("error") : out) + " (" + std::to_string(code) + ")";
#else
  return std::string(std::strerror(code)) + " (" + std::to_string(code) + ")";
#endif
}

namespace {

const char* reason_of(ac_result code) {
  switch (code) {
    case AC_ERR_DISK_FULL: return "disk_full";
    case AC_ERR_PROJECT_LOCKED: return "project_locked";
    case AC_ERR_NOT_FOUND: return "not_found";
    default: return "io_error";
  }
}

// Message format shared with the C API: "<reason>: <what> '<path>': <why>".
IoStatus fail(ac_result code, const std::string& what, const fs::path& p, const std::string& why) {
  return IoStatus{code, std::string(reason_of(code)) + ": " + what + " '" + to_u8(p) + "': " + why};
}

#if defined(_WIN32)
std::string win_error(DWORD e) { return error_text(static_cast<int>(e)); }
bool is_disk_full(DWORD e) { return e == ERROR_DISK_FULL || e == ERROR_HANDLE_DISK_FULL; }
#endif

}  // namespace

IoStatus read_file(const fs::path& path, std::string* out) {
#if defined(_WIN32)
  HANDLE h = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, nullptr,
                         OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (h == INVALID_HANDLE_VALUE) {
    const DWORD e = GetLastError();
    const bool missing = e == ERROR_FILE_NOT_FOUND || e == ERROR_PATH_NOT_FOUND;
    return fail(missing ? AC_ERR_NOT_FOUND : AC_ERR_IO, "cannot open", path, win_error(e));
  }
  LARGE_INTEGER size;
  if (!GetFileSizeEx(h, &size) || size.QuadPart > (1LL << 31)) {
    CloseHandle(h);
    return fail(AC_ERR_IO, "cannot size", path, "too large or unreadable");
  }
  out->assign(static_cast<size_t>(size.QuadPart), '\0');
  DWORD total = 0;
  while (total < static_cast<DWORD>(size.QuadPart)) {
    DWORD got = 0;
    if (!ReadFile(h, &(*out)[total], static_cast<DWORD>(size.QuadPart) - total, &got, nullptr) || got == 0) {
      const DWORD e = GetLastError();
      CloseHandle(h);
      return fail(AC_ERR_IO, "cannot read", path, win_error(e));
    }
    total += got;
  }
  CloseHandle(h);
  return {};
#else
  const int fd = ::open(path.c_str(), O_RDONLY | O_CLOEXEC);
  if (fd < 0) return fail(errno == ENOENT ? AC_ERR_NOT_FOUND : AC_ERR_IO, "cannot open", path, std::strerror(errno));
  out->clear();
  char buf[65536];
  for (;;) {
    const ssize_t n = ::read(fd, buf, sizeof(buf));
    if (n < 0) {
      if (errno == EINTR) continue;
      const int e = errno;
      ::close(fd);
      return fail(AC_ERR_IO, "cannot read", path, std::strerror(e));
    }
    if (n == 0) break;
    out->append(buf, static_cast<size_t>(n));
  }
  ::close(fd);
  return {};
#endif
}

IoStatus write_file_durable(const fs::path& path, const std::string& data) {
#if defined(_WIN32)
  HANDLE h = CreateFileW(path.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (h == INVALID_HANDLE_VALUE) {
    const DWORD e = GetLastError();
    return fail(is_disk_full(e) ? AC_ERR_DISK_FULL : AC_ERR_IO, "cannot create", path, win_error(e));
  }
  size_t done = 0;
  while (done < data.size()) {
    const DWORD chunk = static_cast<DWORD>(std::min<size_t>(data.size() - done, 1u << 24));
    DWORD written = 0;
    if (!WriteFile(h, data.data() + done, chunk, &written, nullptr)) {
      const DWORD e = GetLastError();
      CloseHandle(h);
      DeleteFileW(path.c_str());
      return fail(is_disk_full(e) ? AC_ERR_DISK_FULL : AC_ERR_IO, "cannot write", path, win_error(e));
    }
    done += written;
  }
  if (!FlushFileBuffers(h)) {
    const DWORD e = GetLastError();
    CloseHandle(h);
    DeleteFileW(path.c_str());
    return fail(is_disk_full(e) ? AC_ERR_DISK_FULL : AC_ERR_IO, "cannot flush", path, win_error(e));
  }
  CloseHandle(h);
  return {};
#else
  const int fd = ::open(path.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
  if (fd < 0) return fail(errno == ENOSPC ? AC_ERR_DISK_FULL : AC_ERR_IO, "cannot create", path, std::strerror(errno));
  size_t done = 0;
  while (done < data.size()) {
    const ssize_t n = ::write(fd, data.data() + done, data.size() - done);
    if (n < 0) {
      if (errno == EINTR) continue;
      const int e = errno;
      ::close(fd);
      ::unlink(path.c_str());
      return fail(e == ENOSPC ? AC_ERR_DISK_FULL : AC_ERR_IO, "cannot write", path, std::strerror(e));
    }
    done += static_cast<size_t>(n);
  }
#if defined(__APPLE__)
  const int rc = ::fcntl(fd, F_FULLFSYNC) == 0 ? 0 : ::fsync(fd);
#else
  const int rc = ::fsync(fd);
#endif
  if (rc != 0) {
    const int e = errno;
    ::close(fd);
    ::unlink(path.c_str());
    return fail(e == ENOSPC ? AC_ERR_DISK_FULL : AC_ERR_IO, "cannot fsync", path, std::strerror(e));
  }
  ::close(fd);
  return {};
#endif
}

IoStatus rename_over(const fs::path& from, const fs::path& to) {
#if defined(_WIN32)
  if (!MoveFileExW(from.c_str(), to.c_str(), MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH)) {
    return fail(AC_ERR_IO, "cannot rename", from, win_error(GetLastError()));
  }
  return {};
#else
  if (::rename(from.c_str(), to.c_str()) != 0) return fail(AC_ERR_IO, "cannot rename", from, std::strerror(errno));
  return {};
#endif
}

IoStatus replace_with_backup(const fs::path& target, const fs::path& replacement, const fs::path& backup) {
  std::error_code ec;
  if (!fs::exists(target, ec)) return rename_over(replacement, target);
#if defined(_WIN32)
  if (ReplaceFileW(target.c_str(), replacement.c_str(), backup.c_str(), REPLACEFILE_IGNORE_MERGE_ERRORS, nullptr,
                   nullptr)) {
    return {};
  }
  // ReplaceFileW can refuse on some file systems (e.g. FAT/network shares):
  // fall back to copy-to-backup + atomic rename (target never disappears).
  if (!CopyFileW(target.c_str(), backup.c_str(), FALSE)) {
    return fail(AC_ERR_IO, "cannot back up", target, win_error(GetLastError()));
  }
  return rename_over(replacement, target);
#else
  // backup <- hard link of target (atomic swap through a temp name), then
  // replacement -> target with rename(2). The target path always exists.
  fs::path tmp_backup = backup;
  tmp_backup += ".new";
  ::unlink(tmp_backup.c_str());
  if (::link(target.c_str(), tmp_backup.c_str()) != 0) {
    std::error_code cec;
    fs::copy_file(target, tmp_backup, fs::copy_options::overwrite_existing, cec);
    if (cec) return fail(AC_ERR_IO, "cannot back up", target, cec.message());
  }
  IoStatus st = rename_over(tmp_backup, backup);
  if (!st.ok()) return st;
  return rename_over(replacement, target);
#endif
}

void sync_directory(const fs::path& dir) {
#if !defined(_WIN32)
  const int fd = ::open(dir.c_str(), O_RDONLY | O_DIRECTORY | O_CLOEXEC);
  if (fd >= 0) {
    ::fsync(fd);
    ::close(fd);
  }
#else
  (void)dir;
#endif
}

FileLock::~FileLock() { release(); }

bool FileLock::held() const noexcept {
#if defined(_WIN32)
  return handle_ != nullptr;
#else
  return fd_ >= 0;
#endif
}

IoStatus FileLock::acquire(const fs::path& path, const std::string& content) {
  release();
#if defined(_WIN32)
  // No sharing: a second opener (any process, or this one) gets a sharing violation.
  HANDLE h = CreateFileW(path.c_str(), GENERIC_READ | GENERIC_WRITE, 0, nullptr, OPEN_ALWAYS,
                         FILE_ATTRIBUTE_NORMAL, nullptr);
  if (h == INVALID_HANDLE_VALUE) {
    const DWORD e = GetLastError();
    if (e == ERROR_SHARING_VIOLATION || e == ERROR_LOCK_VIOLATION)
      return fail(AC_ERR_PROJECT_LOCKED, "project is open elsewhere", path, win_error(e));
    return fail(AC_ERR_IO, "cannot create lock", path, win_error(e));
  }
  SetFilePointer(h, 0, nullptr, FILE_BEGIN);
  SetEndOfFile(h);
  DWORD written = 0;
  WriteFile(h, content.data(), static_cast<DWORD>(content.size()), &written, nullptr);
  handle_ = h;
  return {};
#else
  const int fd = ::open(path.c_str(), O_RDWR | O_CREAT | O_CLOEXEC, 0644);
  if (fd < 0) return fail(AC_ERR_IO, "cannot create lock", path, std::strerror(errno));
  if (::flock(fd, LOCK_EX | LOCK_NB) != 0) {
    const int e = errno;
    ::close(fd);
    if (e == EWOULDBLOCK) return fail(AC_ERR_PROJECT_LOCKED, "project is open elsewhere", path, std::strerror(e));
    return fail(AC_ERR_IO, "cannot lock", path, std::strerror(e));
  }
  if (::ftruncate(fd, 0) == 0) {
    ssize_t ignored = ::write(fd, content.data(), content.size());
    (void)ignored;
  }
  fd_ = fd;
  return {};
#endif
}

void FileLock::release() {
#if defined(_WIN32)
  if (handle_ != nullptr) {
    CloseHandle(static_cast<HANDLE>(handle_));
    handle_ = nullptr;
  }
#else
  if (fd_ >= 0) {
    ::flock(fd_, LOCK_UN);
    ::close(fd_);
    fd_ = -1;
  }
#endif
}

}  // namespace ac::persist
