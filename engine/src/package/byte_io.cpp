#include "package/byte_io.h"

#include <algorithm>
#include <cerrno>
#include <cstring>
#include <system_error>

#if defined(_WIN32)
#include <windows.h>
#else
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#endif

namespace ac::package {
namespace fs = std::filesystem;
using persist::error_text;
using persist::to_u8;

namespace {

IoStatus fail(ac_result code, const char* reason, const std::string& what, const fs::path& p, int os_error) {
  return IoStatus{code, std::string(reason) + ": " + what + " '" + to_u8(p) + "': " + error_text(os_error)};
}

#if defined(_WIN32)
ac_result write_error_code(DWORD e) {
  if (e == ERROR_DISK_FULL || e == ERROR_HANDLE_DISK_FULL) return AC_ERR_DISK_FULL;
  if (e == ERROR_FILE_TOO_LARGE) return AC_ERR_FILE_TOO_LARGE;  // e.g. FAT32 4 GiB limit (ADR-010 §8)
  return AC_ERR_IO;
}
#else
ac_result write_error_code(int e) {
  if (e == ENOSPC) return AC_ERR_DISK_FULL;
  if (e == EFBIG) return AC_ERR_FILE_TOO_LARGE;
  return AC_ERR_IO;
}
#endif

const char* reason_of(ac_result code) {
  switch (code) {
    case AC_ERR_DISK_FULL: return "disk_full";
    case AC_ERR_FILE_TOO_LARGE: return "file_too_large";
    case AC_ERR_NOT_FOUND: return "not_found";
    default: return "io_error";
  }
}

constexpr size_t kMaxIo = size_t{1} << 30;  // per system call

}  // namespace

// --- memory -------------------------------------------------------------------
IoStatus MemorySource::read_at(uint64_t offset, void* buf, size_t len) {
  if (offset > data_.size() || len > data_.size() - offset)
    return IoStatus{AC_ERR_IO, "io_error: read past the end of the buffer"};
  if (len > 0) std::memcpy(buf, data_.data() + offset, len);
  return {};
}

IoStatus MemorySink::write_at(uint64_t offset, const void* data, size_t len) {
  if (offset + len > capacity_) {
    return IoStatus{capacity_code_, std::string(reason_of(capacity_code_)) + ": simulated capacity reached"};
  }
  if (data_.size() < offset + len) data_.resize(static_cast<size_t>(offset + len));
  if (len > 0) std::memcpy(data_.data() + offset, data, len);
  return {};
}

// --- files --------------------------------------------------------------------
#if defined(_WIN32)

IoStatus FileSource::open(const fs::path& path, std::unique_ptr<FileSource>* out) {
  HANDLE h = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, nullptr,
                         OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL | FILE_FLAG_SEQUENTIAL_SCAN, nullptr);
  if (h == INVALID_HANDLE_VALUE) {
    const DWORD e = GetLastError();
    const bool missing = e == ERROR_FILE_NOT_FOUND || e == ERROR_PATH_NOT_FOUND;
    return fail(missing ? AC_ERR_NOT_FOUND : AC_ERR_IO, missing ? "not_found" : "io_error", "cannot open", path,
                static_cast<int>(e));
  }
  LARGE_INTEGER sz;
  if (!GetFileSizeEx(h, &sz)) {
    const DWORD e = GetLastError();
    CloseHandle(h);
    return fail(AC_ERR_IO, "io_error", "cannot stat", path, static_cast<int>(e));
  }
  std::unique_ptr<FileSource> s(new FileSource());
  s->path_ = path;
  s->size_ = static_cast<uint64_t>(sz.QuadPart);
  s->handle_ = h;
  *out = std::move(s);
  return {};
}

FileSource::~FileSource() {
  if (handle_ != nullptr) CloseHandle(static_cast<HANDLE>(handle_));
}

IoStatus FileSource::read_at(uint64_t offset, void* buf, size_t len) {
  auto* p = static_cast<uint8_t*>(buf);
  while (len > 0) {
    const DWORD n = static_cast<DWORD>(std::min(len, kMaxIo));
    OVERLAPPED ov{};
    ov.Offset = static_cast<DWORD>(offset & 0xFFFFFFFFu);
    ov.OffsetHigh = static_cast<DWORD>(offset >> 32);
    DWORD got = 0;
    if (!ReadFile(static_cast<HANDLE>(handle_), p, n, &got, &ov)) {
      const DWORD e = GetLastError();
      if (e != ERROR_HANDLE_EOF) return fail(AC_ERR_IO, "io_error", "cannot read", path_, static_cast<int>(e));
    }
    if (got == 0) return IoStatus{AC_ERR_IO, "io_error: unexpected end of file '" + to_u8(path_) + "'"};
    p += got;
    offset += got;
    len -= got;
  }
  return {};
}

IoStatus FileSink::create(const fs::path& path, std::unique_ptr<FileSink>* out) {
  HANDLE h = CreateFileW(path.c_str(), GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ, nullptr, CREATE_ALWAYS,
                         FILE_ATTRIBUTE_NORMAL, nullptr);
  if (h == INVALID_HANDLE_VALUE) {
    const DWORD e = GetLastError();
    return fail(write_error_code(e), reason_of(write_error_code(e)), "cannot create", path, static_cast<int>(e));
  }
  std::unique_ptr<FileSink> s(new FileSink());
  s->path_ = path;
  s->handle_ = h;
  *out = std::move(s);
  return {};
}

FileSink::~FileSink() { close(); }

void FileSink::close() {
  if (handle_ != nullptr) {
    CloseHandle(static_cast<HANDLE>(handle_));
    handle_ = nullptr;
  }
}

IoStatus FileSink::write_at(uint64_t offset, const void* data, size_t len) {
  if (handle_ == nullptr) return IoStatus{AC_ERR_INVALID_STATE, "io_error: sink closed"};
  const auto* p = static_cast<const uint8_t*>(data);
  while (len > 0) {
    const DWORD n = static_cast<DWORD>(std::min(len, kMaxIo));
    OVERLAPPED ov{};
    ov.Offset = static_cast<DWORD>(offset & 0xFFFFFFFFu);
    ov.OffsetHigh = static_cast<DWORD>(offset >> 32);
    DWORD put = 0;
    if (!WriteFile(static_cast<HANDLE>(handle_), p, n, &put, &ov) || put == 0) {
      const DWORD e = GetLastError();
      const ac_result code = write_error_code(e);
      return fail(code, reason_of(code), "cannot write", path_, static_cast<int>(e));
    }
    p += put;
    offset += put;
    len -= put;
  }
  return {};
}

IoStatus FileSink::flush() {
  if (handle_ != nullptr && !FlushFileBuffers(static_cast<HANDLE>(handle_))) {
    const DWORD e = GetLastError();
    const ac_result code = write_error_code(e);
    return fail(code, reason_of(code), "cannot flush", path_, static_cast<int>(e));
  }
  return {};
}

IoStatus rename_no_replace(const fs::path& from, const fs::path& to) {
  // Without MOVEFILE_REPLACE_EXISTING the move fails if `to` exists.
  if (MoveFileExW(from.c_str(), to.c_str(), MOVEFILE_WRITE_THROUGH)) return {};
  const DWORD e = GetLastError();
  if (e == ERROR_ALREADY_EXISTS || e == ERROR_FILE_EXISTS)
    return IoStatus{AC_ERR_INVALID_ARGUMENT, "target_exists: '" + to_u8(to) + "' already exists"};
  return fail(AC_ERR_IO, "io_error", "cannot rename", from, static_cast<int>(e));
}

#else  // POSIX

IoStatus FileSource::open(const fs::path& path, std::unique_ptr<FileSource>* out) {
  const int fd = ::open(path.c_str(), O_RDONLY | O_CLOEXEC);
  if (fd < 0) {
    const int e = errno;
    return fail(e == ENOENT ? AC_ERR_NOT_FOUND : AC_ERR_IO, e == ENOENT ? "not_found" : "io_error", "cannot open",
                path, e);
  }
  struct stat st {};
  if (::fstat(fd, &st) != 0) {
    const int e = errno;
    ::close(fd);
    return fail(AC_ERR_IO, "io_error", "cannot stat", path, e);
  }
#if defined(__linux__) || defined(__ANDROID__)
  ::posix_fadvise(fd, 0, 0, POSIX_FADV_SEQUENTIAL);
#endif
  std::unique_ptr<FileSource> s(new FileSource());
  s->path_ = path;
  s->size_ = static_cast<uint64_t>(st.st_size);
  s->fd_ = fd;
  *out = std::move(s);
  return {};
}

FileSource::~FileSource() {
  if (fd_ >= 0) ::close(fd_);
}

IoStatus FileSource::read_at(uint64_t offset, void* buf, size_t len) {
  auto* p = static_cast<uint8_t*>(buf);
  while (len > 0) {
    const ssize_t got = ::pread(fd_, p, std::min(len, kMaxIo), static_cast<off_t>(offset));
    if (got < 0) {
      if (errno == EINTR) continue;
      return fail(AC_ERR_IO, "io_error", "cannot read", path_, errno);
    }
    if (got == 0) return IoStatus{AC_ERR_IO, "io_error: unexpected end of file '" + to_u8(path_) + "'"};
    p += got;
    offset += static_cast<uint64_t>(got);
    len -= static_cast<size_t>(got);
  }
  return {};
}

IoStatus FileSink::create(const fs::path& path, std::unique_ptr<FileSink>* out) {
  const int fd = ::open(path.c_str(), O_RDWR | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
  if (fd < 0) {
    const int e = errno;
    return fail(write_error_code(e), reason_of(write_error_code(e)), "cannot create", path, e);
  }
#if defined(__APPLE__)
  ::fcntl(fd, F_NOCACHE, 1);  // large sequential output: do not evict the page cache
#endif
  std::unique_ptr<FileSink> s(new FileSink());
  s->path_ = path;
  s->fd_ = fd;
  *out = std::move(s);
  return {};
}

FileSink::~FileSink() { close(); }

void FileSink::close() {
  if (fd_ >= 0) {
    ::close(fd_);
    fd_ = -1;
  }
}

IoStatus FileSink::write_at(uint64_t offset, const void* data, size_t len) {
  if (fd_ < 0) return IoStatus{AC_ERR_INVALID_STATE, "io_error: sink closed"};
  const auto* p = static_cast<const uint8_t*>(data);
  while (len > 0) {
    const ssize_t put = ::pwrite(fd_, p, std::min(len, kMaxIo), static_cast<off_t>(offset));
    if (put < 0) {
      if (errno == EINTR) continue;
      const int e = errno;
      return fail(write_error_code(e), reason_of(write_error_code(e)), "cannot write", path_, e);
    }
    p += put;
    offset += static_cast<uint64_t>(put);
    len -= static_cast<size_t>(put);
  }
  return {};
}

IoStatus FileSink::flush() {
  if (fd_ < 0) return {};
#if defined(__APPLE__)
  if (::fcntl(fd_, F_FULLFSYNC) == 0) return {};
#endif
  if (::fsync(fd_) != 0) {
    const int e = errno;
    return fail(write_error_code(e), reason_of(write_error_code(e)), "cannot fsync", path_, e);
  }
  return {};
}

IoStatus rename_no_replace(const fs::path& from, const fs::path& to) {
  // link() fails with EEXIST if `to` exists: atomic "rename if absent".
  if (::link(from.c_str(), to.c_str()) == 0) {
    ::unlink(from.c_str());
    return {};
  }
  const int e = errno;
  if (e == EEXIST) return IoStatus{AC_ERR_INVALID_ARGUMENT, "target_exists: '" + to_u8(to) + "' already exists"};
  // File systems without hard links (FAT/exFAT, some FUSE): check + rename.
  std::error_code ec;
  if (fs::exists(to, ec)) return IoStatus{AC_ERR_INVALID_ARGUMENT, "target_exists: '" + to_u8(to) + "' already exists"};
  if (::rename(from.c_str(), to.c_str()) != 0) return fail(AC_ERR_IO, "io_error", "cannot rename", from, errno);
  return {};
}

#endif

}  // namespace ac::package
