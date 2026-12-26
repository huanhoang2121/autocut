#include "media/partial_file.h"

#include <algorithm>
#include <cstring>

#include "package/hash.h"

namespace ac::media {

using package::IoStatus;

namespace {

constexpr char kMagic[8] = {'A', 'C', 'P', 'A', 'R', 'T', '\r', '\n'};
constexpr uint32_t kVersion = 1;
constexpr size_t kExtBytes = 8;
constexpr size_t kFingerprintBytes = 40;
constexpr size_t kFixed = 8 + 4 + 4 + 8 + 8 + 4 + 4 + kExtBytes + kFingerprintBytes;
constexpr size_t kCheck = 16;
constexpr uint64_t kMaxBytes = uint64_t{1} << 50;  // far more than any file, sums cannot overflow

void put(std::vector<uint8_t>* out, uint64_t v, int bytes) {
  for (int i = 0; i < bytes; ++i) out->push_back(static_cast<uint8_t>(v >> (8 * i)));
}
uint64_t get(const uint8_t* p, int bytes) {
  uint64_t v = 0;
  for (int i = bytes; i-- > 0;) v = v << 8 | p[i];
  return v;
}
void put_text(std::vector<uint8_t>* out, const std::string& s, size_t bytes) {
  for (size_t i = 0; i < bytes; ++i) out->push_back(i < s.size() ? static_cast<uint8_t>(s[i]) : 0);
}
std::string get_text(const uint8_t* p, size_t bytes) {
  const auto* c = reinterpret_cast<const char*>(p);
  return std::string(c, std::find(c, c + bytes, '\0'));
}

bool is_word(const std::string& s) {
  return std::all_of(s.begin(), s.end(), [](char c) { return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'z'); });
}

std::string check_of(const uint8_t* data, size_t len) { return package::xxh3_128_hex(data, len); }

IoStatus damaged(const std::string& why) { return {AC_ERR_CORRUPT_FILE, "partial_damaged: " + why}; }

IoStatus decode(const std::vector<uint8_t>& h, uint64_t file_bytes, PartialInfo* out) {
  const std::string check = check_of(h.data(), h.size() - kCheck);
  for (size_t i = 0; i < kCheck; ++i) {
    static const char* const kHex = "0123456789abcdef";
    const uint8_t b = h[h.size() - kCheck + i];
    if (check[2 * i] != kHex[b >> 4] || check[2 * i + 1] != kHex[b & 15]) return damaged("the header is not intact");
  }
  const uint8_t* p = h.data() + 16;
  PartialInfo r;
  r.original_bytes = get(p, 8);
  r.duration_fl = static_cast<int64_t>(get(p + 8, 8));
  const size_t segments = get(p + 16, 4), ranges = get(p + 20, 4);
  r.extension = get_text(p + 24, kExtBytes);
  r.fingerprint = get_text(p + 24 + kExtBytes, kFingerprintBytes);
  if (r.original_bytes == 0 || r.original_bytes > kMaxBytes || r.duration_fl <= 0) return damaged("bad size or duration");
  if (!is_word(r.extension) || r.fingerprint.size() != 37 || r.fingerprint.rfind("xxh3:", 0) != 0 ||
      !is_word(r.fingerprint.substr(5)))
    return damaged("bad name or fingerprint");

  p = h.data() + kFixed;
  uint64_t end = 0, sum = 0;
  for (size_t i = 0; i < segments; ++i, p += 16) {
    const ByteRange s{get(p, 8), get(p + 8, 8)};
    if (s.length == 0 || s.offset > r.original_bytes || s.length > r.original_bytes - s.offset || (i > 0 && s.offset <= end))
      return damaged("bad table of bytes");
    end = s.offset + s.length;
    sum += s.length;
    r.segments.push_back(s);
  }
  int64_t last = -1;
  for (size_t i = 0; i < ranges; ++i, p += 16) {
    const TimeRange t{static_cast<int64_t>(get(p, 8)), static_cast<int64_t>(get(p + 8, 8))};
    if (t.start_fl <= last || t.end_fl <= t.start_fl || t.end_fl > r.duration_fl) return damaged("bad table of times");
    last = t.end_fl;
    r.ranges.push_back(t);
  }
  if (h.size() + sum != file_bytes) return damaged("the file is not complete");
  *out = std::move(r);
  return {};
}

// *header stays empty for a file that is not a partial one.
IoStatus read_header(package::FileSource& f, std::vector<uint8_t>* header) {
  uint8_t fixed[kFixed];
  if (f.size() < sizeof(kMagic)) return {};
  if (const IoStatus st = f.read_at(0, fixed, sizeof(kMagic)); !st.ok()) return st;
  if (std::memcmp(fixed, kMagic, sizeof(kMagic)) != 0) return {};
  if (f.size() < kFixed + kCheck) return damaged("the file is not complete");
  if (const IoStatus st = f.read_at(0, fixed, kFixed); !st.ok()) return st;
  if (get(fixed + 8, 4) != kVersion) return {AC_ERR_VERSION_TOO_NEW, "version_too_new: this partial media needs a newer app"};
  const uint64_t bytes = get(fixed + 12, 4), segments = get(fixed + 32, 4), ranges = get(fixed + 36, 4);
  if (segments == 0 || segments > kMaxPartialSegments || ranges == 0 || ranges > kMaxPartialRanges ||
      bytes != kFixed + kCheck + 16 * (segments + ranges) || bytes > f.size())
    return damaged("bad header");
  header->resize(static_cast<size_t>(bytes));
  return f.read_at(0, header->data(), header->size());
}

}  // namespace

void join_ranges(std::vector<ByteRange>* ranges, uint64_t gap) {
  auto& r = *ranges;
  std::sort(r.begin(), r.end(), [](const ByteRange& a, const ByteRange& b) { return a.offset < b.offset; });
  size_t n = 0;
  for (const ByteRange b : std::vector<ByteRange>(r)) {
    if (b.length == 0) continue;
    if (n > 0 && b.offset <= r[n - 1].offset + r[n - 1].length + gap) {
      r[n - 1].length = std::max(r[n - 1].length, b.offset + b.length - r[n - 1].offset);
    } else {
      r[n++] = b;
    }
  }
  r.resize(n);
}

void join_ranges(std::vector<TimeRange>* ranges) {
  auto& r = *ranges;
  std::sort(r.begin(), r.end(), [](const TimeRange& a, const TimeRange& b) { return a.start_fl < b.start_fl; });
  size_t n = 0;
  for (const TimeRange t : std::vector<TimeRange>(r)) {
    if (t.end_fl <= t.start_fl) continue;
    if (n > 0 && t.start_fl <= r[n - 1].end_fl) {
      r[n - 1].end_fl = std::max(r[n - 1].end_fl, t.end_fl);
    } else {
      r[n++] = t;
    }
  }
  r.resize(n);
}

uint64_t PartialInfo::kept_bytes() const {
  uint64_t sum = 0;
  for (const auto& s : segments) sum += s.length;
  return sum;
}

nlohmann::json to_json(const PartialInfo& info) {
  nlohmann::json ranges = nlohmann::json::array();
  for (const auto& t : info.ranges) ranges.push_back({t.start_fl, t.end_fl});
  return {{"ranges", std::move(ranges)}, {"originalBytes", info.original_bytes}};
}

uint64_t PartialInfo::header_bytes() const { return kFixed + kCheck + 16 * (segments.size() + ranges.size()); }

std::vector<uint8_t> encode_partial_header(const PartialInfo& info) {
  std::vector<uint8_t> out;
  out.reserve(static_cast<size_t>(info.header_bytes()));
  out.insert(out.end(), kMagic, kMagic + sizeof(kMagic));
  put(&out, kVersion, 4);
  put(&out, info.header_bytes(), 4);
  put(&out, info.original_bytes, 8);
  put(&out, static_cast<uint64_t>(info.duration_fl), 8);
  put(&out, info.segments.size(), 4);
  put(&out, info.ranges.size(), 4);
  put_text(&out, info.extension, kExtBytes);
  put_text(&out, info.fingerprint, kFingerprintBytes);
  for (const auto& s : info.segments) {
    put(&out, s.offset, 8);
    put(&out, s.length, 8);
  }
  for (const auto& t : info.ranges) {
    put(&out, static_cast<uint64_t>(t.start_fl), 8);
    put(&out, static_cast<uint64_t>(t.end_fl), 8);
  }
  const std::string check = check_of(out.data(), out.size());
  for (size_t i = 0; i < kCheck; ++i) {
    const auto digit = [&](size_t k) { return check[k] <= '9' ? check[k] - '0' : check[k] - 'a' + 10; };
    out.push_back(static_cast<uint8_t>(digit(2 * i) << 4 | digit(2 * i + 1)));
  }
  return out;
}

IoStatus MediaBytes::open(const std::filesystem::path& file, std::unique_ptr<MediaBytes>* out) {
  out->reset();
  std::unique_ptr<MediaBytes> m(new MediaBytes());
  if (const IoStatus st = package::FileSource::open(file, &m->file_); !st.ok()) return st;
  std::vector<uint8_t> header;
  if (const IoStatus st = read_header(*m->file_, &header); !st.ok()) return st;
  if (header.empty()) {
    m->info_.segments.push_back({0, m->file_->size()});
    m->at_.push_back(0);
  } else {
    if (const IoStatus st = decode(header, m->file_->size(), &m->info_); !st.ok()) return st;
    m->partial_ = true;
    m->key_ = check_of(header.data(), header.size()).substr(0, 16);
    uint64_t at = header.size();
    for (const auto& s : m->info_.segments) {
      m->at_.push_back(at);
      at += s.length;
    }
  }
  *out = std::move(m);
  return {};
}

IoStatus MediaBytes::read(uint64_t offset, void* buf, size_t len, size_t* got) {
  *got = 0;
  const auto& segs = info_.segments;
  const auto holds = [&](size_t i) { return offset >= segs[i].offset && offset - segs[i].offset < segs[i].length; };
  if (last_ >= segs.size() || !holds(last_)) {
    const auto it = std::upper_bound(segs.begin(), segs.end(), offset,
                                     [](uint64_t v, const ByteRange& s) { return v < s.offset; });
    if (it == segs.begin()) return {};
    last_ = static_cast<size_t>(it - segs.begin()) - 1;
    if (!holds(last_)) return {};
  }
  const uint64_t in = offset - segs[last_].offset;
  const size_t n = static_cast<size_t>(std::min<uint64_t>(len, segs[last_].length - in));
  if (n == 0) return {};
  if (const IoStatus st = file_->read_at(at_[last_] + in, buf, n); !st.ok()) return st;
  *got = n;
  return {};
}

std::string cache_key(const std::filesystem::path& file, const std::string& fingerprint) {
  bool partial = false;
  PartialInfo info;
  std::string key;
  if (!is_partial_file(file) || !read_partial_info(file, &partial, &info, &key).ok() || !partial) return fingerprint;
  return fingerprint + "-p" + key;
}

bool is_partial_file(const std::filesystem::path& file) {
  std::unique_ptr<package::FileSource> f;
  char head[sizeof(kMagic)];
  return package::FileSource::open(file, &f).ok() && f->size() >= sizeof(head) && f->read_at(0, head, sizeof(head)).ok() &&
         std::memcmp(head, kMagic, sizeof(head)) == 0;
}

IoStatus read_partial_info(const std::filesystem::path& file, bool* partial, PartialInfo* info, std::string* key) {
  *partial = false;
  std::unique_ptr<MediaBytes> m;
  if (const IoStatus st = MediaBytes::open(file, &m); !st.ok()) return st;
  if (!m->partial()) return {};
  *partial = true;
  *info = m->info();
  if (key != nullptr) *key = m->content_key();
  return {};
}

PartialWriterSource::PartialWriterSource(MediaBytes& from, const PartialInfo& info)
    : from_(from), header_(encode_partial_header(info)), segments_(info.segments), size_(header_.size()) {
  for (const auto& s : segments_) {
    at_.push_back(size_);
    size_ += s.length;
  }
}

IoStatus PartialWriterSource::read_at(uint64_t offset, void* buf, size_t len) {
  if (offset > size_ || len > size_ - offset) return {AC_ERR_IO, "io_error: read past the end"};
  auto* out = static_cast<uint8_t*>(buf);
  if (offset < header_.size()) {
    const size_t n = static_cast<size_t>(std::min<uint64_t>(len, header_.size() - offset));
    std::memcpy(out, header_.data() + offset, n);
    offset += n;
    out += n;
    len -= n;
  }
  while (len > 0) {
    const size_t i = static_cast<size_t>(std::upper_bound(at_.begin(), at_.end(), offset) - at_.begin()) - 1;
    const uint64_t in = offset - at_[i];
    const size_t want = static_cast<size_t>(std::min<uint64_t>(len, segments_[i].length - in));
    size_t got = 0;
    if (const IoStatus st = from_.read(segments_[i].offset + in, out, want, &got); !st.ok()) return st;
    if (got == 0) return {AC_ERR_IO, "io_error: bytes of the media are missing"};
    offset += got;
    out += got;
    len -= got;
  }
  return {};
}

}  // namespace ac::media
