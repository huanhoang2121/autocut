// Random-access byte sources/sinks for the package reader/writer. The reader
// and writer only see these interfaces, so they run unchanged on files,
// Android SAF descriptors (later) and in-memory buffers (tests, fuzzing).
#pragma once

#include <cstddef>
#include <cstdint>
#include <filesystem>
#include <memory>
#include <string>
#include <vector>

#include "persist/file_io.h"

namespace ac::package {

using persist::IoStatus;

class ByteSource {
 public:
  virtual ~ByteSource() = default;
  virtual uint64_t size() const = 0;
  // Reads exactly `len` bytes at `offset`; reading past the end is an error.
  virtual IoStatus read_at(uint64_t offset, void* buf, size_t len) = 0;
};

class ByteSink {
 public:
  virtual ~ByteSink() = default;
  // Writes exactly `len` bytes at `offset` (may extend the output).
  virtual IoStatus write_at(uint64_t offset, const void* data, size_t len) = 0;
  // Makes everything written durable (fsync). No-op for memory.
  virtual IoStatus flush() = 0;
};

class MemorySource final : public ByteSource {
 public:
  explicit MemorySource(std::vector<uint8_t> data) : data_(std::move(data)) {}
  uint64_t size() const override { return data_.size(); }
  IoStatus read_at(uint64_t offset, void* buf, size_t len) override;
  const std::vector<uint8_t>& data() const { return data_; }

 private:
  std::vector<uint8_t> data_;
};

class MemorySink final : public ByteSink {
 public:
  IoStatus write_at(uint64_t offset, const void* data, size_t len) override;
  IoStatus flush() override { return {}; }
  std::vector<uint8_t>& data() { return data_; }
  // Test hook: fail writes that would end past this size (simulates a full disk / FAT32 limit).
  void set_capacity(uint64_t bytes, ac_result code) {
    capacity_ = bytes;
    capacity_code_ = code;
  }

 private:
  std::vector<uint8_t> data_;
  uint64_t capacity_ = UINT64_MAX;
  ac_result capacity_code_ = AC_ERR_DISK_FULL;
};

class FileSource final : public ByteSource {
 public:
  static IoStatus open(const std::filesystem::path& path, std::unique_ptr<FileSource>* out);
  ~FileSource() override;
  uint64_t size() const override { return size_; }
  IoStatus read_at(uint64_t offset, void* buf, size_t len) override;
  // Size and time of the last change as they are now, to notice that another
  // program writes to the file while it is read.
  struct Stamp {
    uint64_t size = 0;
    int64_t modified = 0;
    bool operator==(const Stamp& o) const { return size == o.size && modified == o.modified; }
  };
  bool stamp(Stamp* out) const;

 private:
  FileSource() = default;
  std::filesystem::path path_;
  uint64_t size_ = 0;
#if defined(_WIN32)
  void* handle_ = nullptr;
#else
  int fd_ = -1;
#endif
};

class FileSink final : public ByteSink {
 public:
  // Creates (or truncates) `path` for writing.
  static IoStatus create(const std::filesystem::path& path, std::unique_ptr<FileSink>* out);
  // Fails with "target_exists" instead of touching a file that is there.
  static IoStatus create_new(const std::filesystem::path& path, std::unique_ptr<FileSink>* out);
  ~FileSink() override;
  IoStatus write_at(uint64_t offset, const void* data, size_t len) override;
  IoStatus flush() override;
  void close();

 private:
  FileSink() = default;
  static IoStatus open(const std::filesystem::path& path, bool must_be_new, std::unique_ptr<FileSink>* out);
  std::filesystem::path path_;
#if defined(_WIN32)
  void* handle_ = nullptr;
#else
  int fd_ = -1;
#endif
};

// Makes the next reader get the file from the disk, not from memory (best effort).
void drop_file_cache(const std::filesystem::path& path);

// Tests: writes of FileSink fail with `code` once `bytes` more were written;
// a negative number switches that off.
void set_write_limit_for_test(int64_t bytes, ac_result code = AC_ERR_DISK_FULL);

// Renames `from` to `to` only if `to` does not exist (atomic where the file
// system supports it). AC_ERR_INVALID_ARGUMENT "target_exists" otherwise.
IoStatus rename_no_replace(const std::filesystem::path& from, const std::filesystem::path& to);

}  // namespace ac::package
