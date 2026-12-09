// Per-entry integrity codes of .acpkg packages (ADR-010 §3.2): XXH3-128 (source
// of truth, also the media dedup key) and CRC-32 (required by ZIP), computed
// together over the same buffer while copying.
#pragma once

#include <cstddef>
#include <cstdint>
#include <memory>
#include <string>

namespace ac::package {

// zlib-ng CRC-32 (hardware accelerated where available). Any length.
uint32_t crc32_update(uint32_t crc, const void* data, size_t len) noexcept;
std::string crc32_hex(uint32_t crc);  // 8 lowercase hex digits

// One-shot XXH3-128 as 32 lowercase hex digits (canonical, big-endian high64 first).
std::string xxh3_128_hex(const void* data, size_t len);

struct Digest {
  std::string xxh3;   // 32 hex digits
  uint32_t crc32 = 0;
  uint64_t bytes = 0;
};

class EntryHasher {
 public:
  EntryHasher();
  ~EntryHasher();
  EntryHasher(const EntryHasher&) = delete;
  EntryHasher& operator=(const EntryHasher&) = delete;

  void reset();
  void update(const void* data, size_t len);
  Digest digest() const;  // does not reset

 private:
  struct State;
  std::unique_ptr<State> s_;
};

}  // namespace ac::package
