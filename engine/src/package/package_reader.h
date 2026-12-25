// .acpkg reader (ADR-010 §5.2). Defensive: every offset/size is checked
// against the file size, entries must not overlap, names are never used as
// paths, JSON sizes are bounded. Two ways in:
//  - open(): fast structural check from the end (EOCD -> central directory ->
//    manifest.json), a few reads regardless of package size;
//  - salvage(): when open() reports "truncated" (copy not finished, cut file),
//    a sequential scan of local headers lists the entries that are complete.
#pragma once

#include <cstdint>
#include <string>
#include <vector>

#include <nlohmann/json.hpp>

#include "package/byte_io.h"
#include "package/package_writer.h"

namespace ac::package {

struct ReaderLimits {
  size_t buffer_bytes = size_t{8} << 20;
  uint64_t max_manifest_bytes = uint64_t{64} << 20;
  uint64_t max_header_bytes = uint64_t{1} << 20;
  uint64_t max_central_dir_bytes = uint64_t{64} << 20;
  uint64_t max_entries = 200000;
};

struct EntryInfo {
  std::string name;
  std::string role;
  bool required = true;
  Json meta = Json::object();  // the manifest record (or {} after salvage)
  uint64_t header_offset = 0;
  uint64_t data_offset = 0;
  uint64_t size = 0;
  uint32_t crc32 = 0;
  std::string xxh3;  // empty when unknown (salvage without manifest)
};

// Parses JSON from a package or another place that is not trusted: nesting is
// limited, because copying or writing a value goes one call deeper per level.
inline constexpr int kMaxJsonDepth = 100;
bool parse_json(const std::string& text, Json* out, std::string* why);

// Roles this reader version understands (unknown + required -> VERSION_TOO_NEW).
bool known_role(const std::string& role);

class PackageReader {
 public:
  explicit PackageReader(ByteSource& source, ReaderLimits limits = {});

  // AC_OK; AC_ERR_VERSION_TOO_NEW ("version_too_new"); AC_ERR_CORRUPT_FILE with
  // reason "truncated" (no end records / data beyond the end: call salvage())
  // or "corrupt_file" (anything else inconsistent).
  IoStatus open();
  bool truncated() const { return truncated_; }

  // Sequential scan from offset 0 (works without the end of the file). Fills
  // entries() with the complete entries (CRC known, XXH3 unknown) and
  // header() if header.json is complete. AC_ERR_CORRUPT_FILE if not even the
  // magic entry is intact.
  IoStatus salvage();

  const Json& header() const { return header_; }
  const Json& manifest() const { return manifest_; }
  const std::vector<EntryInfo>& entries() const { return entries_; }
  const EntryInfo* find(const std::string& name) const;

  // Whole small entry (JSON...) with CRC (+ XXH3 when known) checked.
  IoStatus read_small(const std::string& name, uint64_t max_bytes, std::string* out);
  // Streams an entry through the fixed buffer into `sink(data, len)`,
  // verifying CRC-32 and XXH3-128 at the end ("entry_hash_mismatch").
  using Sink = std::function<IoStatus(const void* data, size_t len)>;
  // `digest` (may be null) gets what was read, also on a mismatch.
  IoStatus copy_entry(const std::string& name, const Sink& sink, const Progress& progress = {},
                      Digest* digest = nullptr);
  IoStatus verify_entry(const std::string& name, const Progress& progress = {});

 private:
  IoStatus corrupt(const std::string& msg);
  IoStatus truncated_error(const std::string& msg);
  IoStatus read_end(uint64_t* cd_offset, uint64_t* cd_size, uint64_t* count, uint64_t* end_start);
  IoStatus check_versions(const Json& j, const char* what);

  ByteSource& src_;
  ReaderLimits lim_;
  std::vector<uint8_t> buffer_;
  std::vector<EntryInfo> entries_;
  Json header_ = Json::object();
  Json manifest_ = Json::object();
  bool truncated_ = false;
  uint64_t bytes_done_ = 0;
};

}  // namespace ac::package
