#include "package/zip64.h"

#include <ctime>

namespace ac::package::zip {

void put16(std::vector<uint8_t>& b, uint16_t v) {
  b.push_back(static_cast<uint8_t>(v));
  b.push_back(static_cast<uint8_t>(v >> 8));
}
void put32(std::vector<uint8_t>& b, uint32_t v) {
  for (int i = 0; i < 4; ++i) b.push_back(static_cast<uint8_t>(v >> (8 * i)));
}
void put64(std::vector<uint8_t>& b, uint64_t v) {
  for (int i = 0; i < 8; ++i) b.push_back(static_cast<uint8_t>(v >> (8 * i)));
}
uint16_t get16(const uint8_t* p) { return static_cast<uint16_t>(p[0] | (p[1] << 8)); }
uint32_t get32(const uint8_t* p) {
  return static_cast<uint32_t>(p[0]) | (static_cast<uint32_t>(p[1]) << 8) | (static_cast<uint32_t>(p[2]) << 16) |
         (static_cast<uint32_t>(p[3]) << 24);
}
uint64_t get64(const uint8_t* p) { return static_cast<uint64_t>(get32(p)) | (static_cast<uint64_t>(get32(p + 4)) << 32); }

DosTime dos_time_now() {
  const std::time_t t = std::time(nullptr);
  std::tm tm{};
#if defined(_WIN32)
  localtime_s(&tm, &t);
#else
  localtime_r(&t, &tm);
#endif
  DosTime d;
  if (tm.tm_year + 1900 < 1980) return d;
  d.time = static_cast<uint16_t>((tm.tm_hour << 11) | (tm.tm_min << 5) | (tm.tm_sec / 2));
  d.date = static_cast<uint16_t>(((tm.tm_year + 1900 - 1980) << 9) | ((tm.tm_mon + 1) << 5) | tm.tm_mday);
  return d;
}

size_t local_header_size(const LocalHeader& h) {
  return kLocalFixed + h.name.size() + (h.zip64 ? 20 : 0) + (h.align_pad > 0 ? 4 + h.align_pad : 0);
}

uint32_t align_padding(uint64_t header_offset, size_t name_len, bool zip64) {
  const uint64_t base = header_offset + kLocalFixed + name_len + (zip64 ? 20 : 0);
  if (base % kAlignment == 0) return 0;
  // Extra = 4-byte header + payload (>= 2: the alignment value).
  uint64_t pad = (kAlignment - (base + 4) % kAlignment) % kAlignment;
  if (pad < 2) pad += kAlignment;
  return static_cast<uint32_t>(pad);
}

std::vector<uint8_t> encode_local(const LocalHeader& h) {
  std::vector<uint8_t> b;
  b.reserve(local_header_size(h));
  put32(b, kLocalSig);
  put16(b, h.zip64 ? kVersionZip64 : kVersionStore);
  put16(b, kFlagUtf8);
  put16(b, 0);  // STORE
  put16(b, h.when.time);
  put16(b, h.when.date);
  put32(b, h.crc32);
  const uint32_t s32 = h.zip64 ? kMax32 : static_cast<uint32_t>(h.size);
  put32(b, s32);  // compressed
  put32(b, s32);  // uncompressed
  put16(b, static_cast<uint16_t>(h.name.size()));
  const size_t extra = (h.zip64 ? 20 : 0) + (h.align_pad > 0 ? 4 + h.align_pad : 0);
  put16(b, static_cast<uint16_t>(extra));
  b.insert(b.end(), h.name.begin(), h.name.end());
  if (h.zip64) {
    put16(b, kExtraZip64);
    put16(b, 16);
    put64(b, h.size);  // uncompressed
    put64(b, h.size);  // compressed
  }
  if (h.align_pad > 0) {
    put16(b, kExtraAlign);
    put16(b, static_cast<uint16_t>(h.align_pad));
    put16(b, static_cast<uint16_t>(kAlignment));
    b.insert(b.end(), h.align_pad - 2, 0);
  }
  return b;
}

namespace {

bool fail(std::string* why, const char* msg) {
  if (why != nullptr) *why = msg;
  return false;
}

// Walks extra fields; returns false if malformed. Calls f(id, data, size).
template <typename F>
bool walk_extra(const uint8_t* p, size_t n, F&& f) {
  size_t i = 0;
  while (i < n) {
    if (n - i < 4) return false;
    const uint16_t id = get16(p + i);
    const uint16_t sz = get16(p + i + 2);
    if (n - i - 4 < sz) return false;
    if (!f(id, p + i + 4, static_cast<size_t>(sz))) return false;
    i += 4 + sz;
  }
  return true;
}

}  // namespace

std::optional<ParsedLocal> parse_local(const uint8_t* p, size_t n, std::string* why) {
  if (n < kLocalFixed) return fail(why, "short local header"), std::nullopt;
  if (get32(p) != kLocalSig) return fail(why, "bad local header signature"), std::nullopt;
  ParsedLocal r;
  r.flags = get16(p + 6);
  r.method = get16(p + 8);
  r.crc32 = get32(p + 14);
  r.compressed = get32(p + 18);
  r.size = get32(p + 22);
  const size_t name_len = get16(p + 26);
  const size_t extra_len = get16(p + 28);
  if (n - kLocalFixed < name_len + extra_len) return fail(why, "local header longer than available"), std::nullopt;
  r.name.assign(reinterpret_cast<const char*>(p + kLocalFixed), name_len);
  const bool need64 = r.compressed == kMax32 || r.size == kMax32;
  bool got64 = false;
  const bool ok = walk_extra(p + kLocalFixed + name_len, extra_len, [&](uint16_t id, const uint8_t* d, size_t sz) {
    if (id == kExtraZip64 && need64) {
      if (sz < 16) return false;
      r.size = get64(d);
      r.compressed = get64(d + 8);
      got64 = true;
    }
    return true;
  });
  if (!ok) return fail(why, "malformed local extra field"), std::nullopt;
  if (need64 && !got64) return fail(why, "missing ZIP64 extra in local header"), std::nullopt;
  r.header_size = kLocalFixed + name_len + extra_len;
  return r;
}

std::vector<uint8_t> encode_central(const CentralEntry& e) {
  const bool big_size = e.size >= kMax32 || e.compressed >= kMax32;
  const bool big_off = e.local_offset >= kMax32;
  std::vector<uint8_t> extra;
  if (big_size || big_off) {
    std::vector<uint8_t> payload;
    if (big_size) {
      put64(payload, e.size);
      put64(payload, e.compressed);
    }
    if (big_off) put64(payload, e.local_offset);
    put16(extra, kExtraZip64);
    put16(extra, static_cast<uint16_t>(payload.size()));
    extra.insert(extra.end(), payload.begin(), payload.end());
  }
  std::vector<uint8_t> b;
  b.reserve(kCentralFixed + e.name.size() + extra.size());
  put32(b, kCentralSig);
  put16(b, kVersionZip64);  // made by: MS-DOS host, spec 4.5
  put16(b, (big_size || big_off) ? kVersionZip64 : e.version_needed);
  put16(b, e.flags);
  put16(b, e.method);
  put16(b, e.when.time);
  put16(b, e.when.date);
  put32(b, e.crc32);
  put32(b, big_size ? kMax32 : static_cast<uint32_t>(e.compressed));
  put32(b, big_size ? kMax32 : static_cast<uint32_t>(e.size));
  put16(b, static_cast<uint16_t>(e.name.size()));
  put16(b, static_cast<uint16_t>(extra.size()));
  put16(b, 0);  // comment
  put16(b, 0);  // disk
  put16(b, 0);  // internal attributes
  put32(b, 0);  // external attributes
  put32(b, big_off ? kMax32 : static_cast<uint32_t>(e.local_offset));
  b.insert(b.end(), e.name.begin(), e.name.end());
  b.insert(b.end(), extra.begin(), extra.end());
  return b;
}

std::optional<CentralEntry> parse_central(const uint8_t* p, size_t n, size_t* consumed, std::string* why) {
  if (n < kCentralFixed) return fail(why, "short central record"), std::nullopt;
  if (get32(p) != kCentralSig) return fail(why, "bad central record signature"), std::nullopt;
  CentralEntry e;
  e.version_needed = get16(p + 6);
  e.flags = get16(p + 8);
  e.method = get16(p + 10);
  e.when.time = get16(p + 12);
  e.when.date = get16(p + 14);
  e.crc32 = get32(p + 16);
  e.compressed = get32(p + 20);
  e.size = get32(p + 24);
  const size_t name_len = get16(p + 28);
  const size_t extra_len = get16(p + 30);
  const size_t comment_len = get16(p + 32);
  const uint16_t disk = get16(p + 34);
  e.local_offset = get32(p + 42);
  const size_t total = kCentralFixed + name_len + extra_len + comment_len;
  if (n < total) return fail(why, "central record longer than directory"), std::nullopt;
  if (disk != 0 && disk != kMax16) return fail(why, "multi-disk archives are not supported"), std::nullopt;
  e.name.assign(reinterpret_cast<const char*>(p + kCentralFixed), name_len);
  const bool need_size = e.size == kMax32;
  const bool need_comp = e.compressed == kMax32;
  const bool need_off = e.local_offset == kMax32;
  bool ok64 = !(need_size || need_comp || need_off);
  const bool ok = walk_extra(p + kCentralFixed + name_len, extra_len, [&](uint16_t id, const uint8_t* d, size_t sz) {
    if (id != kExtraZip64) return true;
    size_t i = 0;
    auto take = [&](uint64_t* v) {
      if (sz - i < 8) return false;
      *v = get64(d + i);
      i += 8;
      return true;
    };
    if (need_size && !take(&e.size)) return false;
    if (need_comp && !take(&e.compressed)) return false;
    if (need_off && !take(&e.local_offset)) return false;
    ok64 = true;
    return true;
  });
  if (!ok) return fail(why, "malformed central extra field"), std::nullopt;
  if (!ok64) return fail(why, "missing ZIP64 extra in central record"), std::nullopt;
  *consumed = total;
  return e;
}

std::vector<uint8_t> encode_end(const EndRecord& r) {
  std::vector<uint8_t> b;
  const uint64_t z64_offset = r.cd_offset + r.cd_size;
  // ZIP64 end of central directory record (always written: offsets may exceed 4 GiB).
  put32(b, kZip64EocdSig);
  put64(b, kZip64EocdSize - 12);
  put16(b, kVersionZip64);
  put16(b, kVersionZip64);
  put32(b, 0);
  put32(b, 0);
  put64(b, r.entries);
  put64(b, r.entries);
  put64(b, r.cd_size);
  put64(b, r.cd_offset);
  // Locator.
  put32(b, kZip64LocatorSig);
  put32(b, 0);
  put64(b, z64_offset);
  put32(b, 1);
  // Classic EOCD (saturated values point readers to the ZIP64 record).
  put32(b, kEocdSig);
  put16(b, 0);
  put16(b, 0);
  const uint16_t n16 = r.entries >= kMax16 ? kMax16 : static_cast<uint16_t>(r.entries);
  put16(b, n16);
  put16(b, n16);
  put32(b, r.cd_size >= kMax32 ? kMax32 : static_cast<uint32_t>(r.cd_size));
  put32(b, r.cd_offset >= kMax32 ? kMax32 : static_cast<uint32_t>(r.cd_offset));
  put16(b, 0);  // comment length
  return b;
}

bool valid_entry_name(const std::string& name) {
  if (name.empty() || name.size() > 255 || name.front() == '/' || name.back() == '/') return false;
  size_t seg_start = 0;
  for (size_t i = 0; i <= name.size(); ++i) {
    if (i == name.size() || name[i] == '/') {
      const std::string seg = name.substr(seg_start, i - seg_start);
      if (seg.empty() || seg == "." || seg == "..") return false;
      seg_start = i + 1;
      continue;
    }
    const char c = name[i];
    const bool ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '.' ||
                    c == '_' || c == '-';
    if (!ok) return false;
  }
  return true;
}

}  // namespace ac::package::zip
