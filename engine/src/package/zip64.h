// Minimal ZIP64 STORE profile used by .acpkg (ADR-010 §3): record layouts,
// encoders and bounds-checked decoders. Pure functions over byte buffers.
#pragma once

#include <cstddef>
#include <cstdint>
#include <optional>
#include <string>
#include <vector>

namespace ac::package::zip {

inline constexpr uint32_t kLocalSig = 0x04034b50;
inline constexpr uint32_t kCentralSig = 0x02014b50;
inline constexpr uint32_t kEocdSig = 0x06054b50;
inline constexpr uint32_t kZip64EocdSig = 0x06064b50;
inline constexpr uint32_t kZip64LocatorSig = 0x07064b50;

inline constexpr size_t kLocalFixed = 30;
inline constexpr size_t kCentralFixed = 46;
inline constexpr size_t kEocdSize = 22;
inline constexpr size_t kZip64EocdSize = 56;
inline constexpr size_t kZip64LocatorSize = 20;

inline constexpr uint16_t kExtraZip64 = 0x0001;
inline constexpr uint16_t kExtraAlign = 0xD935;  // same id as Android zipalign
inline constexpr uint16_t kFlagUtf8 = 0x0800;
inline constexpr uint16_t kVersionZip64 = 45;
inline constexpr uint16_t kVersionStore = 20;
inline constexpr uint32_t kMax32 = 0xFFFFFFFFu;
inline constexpr uint16_t kMax16 = 0xFFFFu;
inline constexpr uint32_t kAlignment = 4096;

// Little-endian helpers.
void put16(std::vector<uint8_t>& b, uint16_t v);
void put32(std::vector<uint8_t>& b, uint32_t v);
void put64(std::vector<uint8_t>& b, uint64_t v);
uint16_t get16(const uint8_t* p);
uint32_t get32(const uint8_t* p);
uint64_t get64(const uint8_t* p);

struct DosTime {
  uint16_t time = 0;
  uint16_t date = (1 << 5) | 1;  // 1980-01-01
};
DosTime dos_time_now();

// Local file header. zip64: sizes live in a ZIP64 extra (fields = 0xFFFFFFFF),
// so the record keeps the same length when rewritten with the final values.
struct LocalHeader {
  std::string name;
  bool zip64 = false;
  uint32_t align_pad = 0;  // payload length of the 0xD935 extra (0 = none)
  uint32_t crc32 = 0;
  uint64_t size = 0;
  DosTime when;
};
size_t local_header_size(const LocalHeader& h);
std::vector<uint8_t> encode_local(const LocalHeader& h);
// Padding payload so that data starting after the header at `header_offset`
// is aligned (0 = no extra needed).
uint32_t align_padding(uint64_t header_offset, size_t name_len, bool zip64);

struct ParsedLocal {
  std::string name;
  uint16_t flags = 0;
  uint16_t method = 0;
  uint32_t crc32 = 0;
  uint64_t compressed = 0;
  uint64_t size = 0;
  size_t header_size = 0;  // fixed + name + extra
};
// Parses a local header from `p` (n bytes available). nullopt on any
// inconsistency (signature, lengths beyond n, malformed extra).
std::optional<ParsedLocal> parse_local(const uint8_t* p, size_t n, std::string* why);

struct CentralEntry {
  std::string name;
  uint16_t flags = kFlagUtf8;
  uint16_t method = 0;
  uint16_t version_needed = kVersionStore;
  uint32_t crc32 = 0;
  uint64_t compressed = 0;
  uint64_t size = 0;
  uint64_t local_offset = 0;
  DosTime when;
};
std::vector<uint8_t> encode_central(const CentralEntry& e);
// Parses one central record at p (n bytes left). *consumed = record length.
std::optional<CentralEntry> parse_central(const uint8_t* p, size_t n, size_t* consumed, std::string* why);

struct EndRecord {
  uint64_t entries = 0;
  uint64_t cd_size = 0;
  uint64_t cd_offset = 0;
};
// ZIP64 EOCD + locator + classic EOCD for a central directory written at cd_offset.
std::vector<uint8_t> encode_end(const EndRecord& r);

// Name rule (ADR-010 §3 rule 1): ASCII [A-Za-z0-9._-] segments separated by
// '/', no empty/"."/".." segments, no leading '/', <= 255 bytes.
bool valid_entry_name(const std::string& name);

}  // namespace ac::package::zip
