#include "package/hash.h"

#include <algorithm>
#include <cstdio>
#include <new>

// xxHash is used header-only: the implementation is compiled in this TU.
#define XXH_STATIC_LINKING_ONLY
#define XXH_IMPLEMENTATION
#include <xxhash.h>

#include <zlib-ng.h>

namespace ac::package {

uint32_t crc32_update(uint32_t crc, const void* data, size_t len) noexcept {
  const auto* p = static_cast<const uint8_t*>(data);
  while (len > 0) {
    const uint32_t n = static_cast<uint32_t>(std::min<size_t>(len, 1u << 30));  // zng_crc32 takes uint32_t
    crc = zng_crc32(crc, p, n);
    p += n;
    len -= n;
  }
  return crc;
}

std::string crc32_hex(uint32_t crc) {
  char buf[9];
  std::snprintf(buf, sizeof(buf), "%08x", crc);
  return buf;
}

namespace {
std::string to_hex(const XXH128_hash_t& h) {
  XXH128_canonical_t c;
  XXH128_canonicalFromHash(&c, h);
  static const char* digits = "0123456789abcdef";
  std::string out(32, '0');
  for (size_t i = 0; i < 16; ++i) {
    out[2 * i] = digits[c.digest[i] >> 4];
    out[2 * i + 1] = digits[c.digest[i] & 0xF];
  }
  return out;
}
}  // namespace

std::string xxh3_128_hex(const void* data, size_t len) { return to_hex(XXH3_128bits(data, len)); }

struct EntryHasher::State {
  XXH3_state_t* xxh = nullptr;
  uint32_t crc = 0;
  uint64_t bytes = 0;
};

EntryHasher::EntryHasher() : s_(std::make_unique<State>()) {
  s_->xxh = XXH3_createState();  // 64-byte aligned allocation
  if (s_->xxh == nullptr) throw std::bad_alloc();
  reset();
}

EntryHasher::~EntryHasher() {
  if (s_ && s_->xxh != nullptr) XXH3_freeState(s_->xxh);
}

void EntryHasher::reset() {
  XXH3_128bits_reset(s_->xxh);
  s_->crc = 0;
  s_->bytes = 0;
}

void EntryHasher::update(const void* data, size_t len) {
  if (len == 0) return;
  XXH3_128bits_update(s_->xxh, data, len);
  s_->crc = crc32_update(s_->crc, data, len);
  s_->bytes += len;
}

Digest EntryHasher::digest() const { return Digest{to_hex(XXH3_128bits_digest(s_->xxh)), s_->crc, s_->bytes}; }

}  // namespace ac::package
