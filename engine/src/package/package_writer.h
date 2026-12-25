// .acpkg writer (ADR-010 §3, §5.1): ZIP64, STORE only, entries streamed
// through one fixed buffer, XXH3-128 + CRC-32 computed while copying, local
// headers rewritten with the real size/CRC, manifest.json written last.
#pragma once

#include <cstdint>
#include <filesystem>
#include <functional>
#include <memory>
#include <string>
#include <vector>

#include <nlohmann/json.hpp>

#include "package/byte_io.h"
#include "package/hash.h"
#include "package/zip64.h"

namespace ac::package {

using Json = nlohmann::json;

inline constexpr int kPackageFormatVersion = 1;
inline constexpr int kPackageMinReaderVersion = 1;
inline constexpr const char* kMagicEntry = "autocut-package";
inline constexpr const char* kMagicContent = "autocut.package\n";  // exactly 16 bytes
inline constexpr const char* kHeaderEntry = "header.json";
inline constexpr const char* kManifestEntry = "manifest.json";

// Called after every buffer with the total bytes written to the package so
// far. Returning false cancels (AC_ERR_CANCELLED).
using Progress = std::function<bool(uint64_t bytes_written)>;

struct EntryOptions {
  std::string role = "other";  // manifest "role" (project, media, sound, stem, ...)
  bool required = true;        // unknown role + required -> readers refuse (version too new)
  bool align = false;          // 4 KiB-aligned data (media/stems, ADR-010 rule 3)
  bool zip64 = false;          // force a ZIP64 local header (media always; implied above 4 GiB)
  Json meta = Json::object();  // extra manifest fields, e.g. {"mediaId":"m_01"}
};

struct WrittenEntry {
  std::string name;
  EntryOptions options;
  uint64_t header_offset = 0;
  uint64_t data_offset = 0;
  uint64_t size = 0;
  uint32_t crc32 = 0;
  std::string xxh3;
  bool zip64 = false;
  uint32_t align_pad = 0;
};

struct WriterOptions {
  size_t buffer_bytes = size_t{8} << 20;  // fixed copy buffer (ADR-010 §5.1)
};

class PackageWriter {
 public:
  explicit PackageWriter(ByteSink& sink, WriterOptions options = {});

  // Writes the magic entry and header.json (must be first).
  IoStatus begin(const Json& header);
  // Small entry from memory.
  IoStatus add_bytes(const std::string& name, const std::string& data, EntryOptions options);
  // Streams a whole source through the fixed buffer.
  IoStatus add_from_source(const std::string& name, ByteSource& source, EntryOptions options,
                           const Progress& progress = {});
  // Low-level streaming entry (e.g. a muxer writing in place). `size_hint`
  // (or UINT64_MAX if unknown) decides whether a ZIP64 header is needed.
  IoStatus begin_entry(const std::string& name, EntryOptions options, uint64_t size_hint = UINT64_MAX);
  IoStatus write(const void* data, size_t len);
  IoStatus end_entry();
  // Writes manifest.json (fields of `manifest_fields` + format/version/hash/
  // entries), the central directory and the end records. Does not flush.
  IoStatus finish(const Json& manifest_fields);

  const std::vector<WrittenEntry>& entries() const { return entries_; }
  uint64_t bytes_written() const { return pos_; }
  bool finished() const { return finished_; }
  bool failed() const { return failed_; }

 private:
  IoStatus check_name(const std::string& name) const;
  IoStatus fail(IoStatus st);
  IoStatus add_internal(const std::string& name, const std::string& data, EntryOptions options);

  ByteSink& sink_;
  WriterOptions opt_;
  std::vector<uint8_t> buffer_;  // allocated once, reused for every entry
  std::vector<WrittenEntry> entries_;
  EntryHasher hasher_;
  uint64_t pos_ = 0;
  bool begun_ = false;
  bool in_entry_ = false;
  bool finished_ = false;
  bool failed_ = false;
  bool finishing_ = false;
  zip::DosTime when_;
  WrittenEntry current_;
};

// Package file on disk: writes "<final>.part" (which must not exist yet). After
// writer().finish(): seal(), verify() if wanted, publish(). Destroying a
// PackageFile that was not published deletes the .part file.
class PackageFile {
 public:
  static IoStatus create(const std::filesystem::path& final_path, WriterOptions options,
                         std::unique_ptr<PackageFile>* out);
  ~PackageFile();
  PackageWriter& writer() { return *writer_; }
  const std::filesystem::path& part_path() const { return part_; }
  // Flushes what was written so far, which keeps the flush in seal() short.
  void sync() {
    if (sink_) sink_->flush();
  }
  // Writes everything out, closes the file and reads its structure again.
  IoStatus seal();
  // Reads the whole file back from the disk ("Kiểm kỹ"). AC_ERR_CORRUPT_FILE
  // "verify_mismatch" with the names of the bad entries; AC_ERR_CANCELLED. The
  // file stays in both cases.
  IoStatus verify(std::vector<std::string>* bad, const Progress& progress = {});
  // Renames the file; AC_ERR_INVALID_ARGUMENT "target_exists" leaves it as it is.
  IoStatus publish(const std::filesystem::path& to);
  // All three; the .part is deleted when one of them fails.
  IoStatus commit(bool verify_full, const Progress& progress = {});
  void abort();

 private:
  PackageFile() = default;
  std::filesystem::path final_;
  std::filesystem::path part_;
  std::unique_ptr<FileSink> sink_;
  std::unique_ptr<PackageWriter> writer_;
  bool done_ = false;
};

// File name helpers (ADR-010 §2): characters invalid on any platform, control
// characters, trailing dots/spaces and Windows reserved names -> '_', at most
// 200 bytes of UTF-8 (cut on a character boundary). NFC is the caller's job.
std::string sanitize_file_stem(const std::string& utf8);
// "<dir>/<stem>.acpkg", or "<stem> (2).acpkg", "(3)"... — first name for
// which `exists` is false.
std::filesystem::path unique_package_path(const std::filesystem::path& dir, const std::string& stem,
                                          const std::function<bool(const std::filesystem::path&)>& exists);

}  // namespace ac::package
