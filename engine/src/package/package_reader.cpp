#include "package/package_reader.h"

#include <algorithm>
#include <cstring>
#include <map>
#include <set>

namespace ac::package {

namespace {

const char* const kKnownRoles[] = {"magic",   "header", "manifest", "project", "project_summary", "thumbnail", "picture",
                                   "design",  "sound",  "creator",  "font",    "stem",            "media",
                                   "other"};

bool is_hex(const std::string& s, size_t len) {
  if (s.size() != len) return false;
  return std::all_of(s.begin(), s.end(), [](char c) { return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'); });
}

}  // namespace

bool parse_json(const std::string& text, Json* out, std::string* why) {
  int depth = 0;
  bool quoted = false;
  for (size_t i = 0; i < text.size(); ++i) {
    const char c = text[i];
    if (quoted) {
      if (c == '\\') ++i;
      if (c == '"') quoted = false;
    } else if (c == '"') {
      quoted = true;
    } else if (c == '{' || c == '[') {
      if (++depth > kMaxJsonDepth) {
        *why = "nested too deeply";
        return false;
      }
    } else if (c == '}' || c == ']') {
      --depth;
    }
  }
  try {
    *out = Json::parse(text);
    return true;
  } catch (const nlohmann::json::exception& e) {
    *why = e.what();
    return false;
  }
}

bool known_role(const std::string& role) {
  return std::any_of(std::begin(kKnownRoles), std::end(kKnownRoles), [&](const char* r) { return role == r; });
}

PackageReader::PackageReader(ByteSource& source, ReaderLimits limits) : src_(source), lim_(limits) {
  lim_.buffer_bytes = std::max<size_t>(lim_.buffer_bytes, 4096);
}

IoStatus PackageReader::corrupt(const std::string& msg) { return IoStatus{AC_ERR_CORRUPT_FILE, "corrupt_file: " + msg}; }

IoStatus PackageReader::truncated_error(const std::string& msg) {
  truncated_ = true;
  return IoStatus{AC_ERR_CORRUPT_FILE, "truncated: " + msg};
}

const EntryInfo* PackageReader::find(const std::string& name) const {
  for (const auto& e : entries_)
    if (e.name == name) return &e;
  return nullptr;
}

IoStatus PackageReader::check_versions(const Json& j, const char* what) {
  if (!j.contains("formatVersion") || !j["formatVersion"].is_number_integer() || j["formatVersion"].get<int64_t>() < 1)
    return corrupt(std::string(what) + ": bad formatVersion");
  const int64_t min_reader = j.value("minReaderVersion", int64_t{1});
  if (min_reader > kPackageFormatVersion) {
    std::string writer;
    if (header_.contains("writer") && header_["writer"].is_object())
      writer = header_["writer"].value("app", std::string());
    return IoStatus{AC_ERR_VERSION_TOO_NEW, "version_too_new: " + std::string(what) + " needs reader version " +
                                                std::to_string(min_reader) + " (written by app " +
                                                (writer.empty() ? "?" : writer) + ")"};
  }
  return {};
}

IoStatus PackageReader::read_end(uint64_t* cd_offset, uint64_t* cd_size, uint64_t* count, uint64_t* end_start) {
  const uint64_t size = src_.size();
  if (size < zip::kEocdSize) return truncated_error("file too short for end records");
  const uint64_t tail_len = std::min<uint64_t>(size, 65535 + zip::kEocdSize);
  std::vector<uint8_t> tail(static_cast<size_t>(tail_len));
  IoStatus st = src_.read_at(size - tail_len, tail.data(), tail.size());
  if (!st.ok()) return st;
  // Last EOCD whose comment length matches the bytes after it.
  int64_t at = -1;
  for (int64_t i = static_cast<int64_t>(tail_len) - static_cast<int64_t>(zip::kEocdSize); i >= 0; --i) {
    const uint8_t* p = tail.data() + i;
    if (zip::get32(p) != zip::kEocdSig) continue;
    if (zip::get16(p + 20) == tail_len - static_cast<uint64_t>(i) - zip::kEocdSize) {
      at = i;
      break;
    }
  }
  if (at < 0) return truncated_error("end of central directory not found (copy incomplete?)");
  const uint8_t* e = tail.data() + at;
  const uint64_t eocd_pos = size - tail_len + static_cast<uint64_t>(at);
  if (zip::get16(e + 4) != 0 || zip::get16(e + 6) != 0) return corrupt("multi-disk archive");
  *count = zip::get16(e + 10);
  *cd_size = zip::get32(e + 12);
  *cd_offset = zip::get32(e + 16);
  *end_start = eocd_pos;
  if (eocd_pos >= zip::kZip64LocatorSize) {
    uint8_t loc[zip::kZip64LocatorSize];
    st = src_.read_at(eocd_pos - zip::kZip64LocatorSize, loc, sizeof(loc));
    if (!st.ok()) return st;
    if (zip::get32(loc) == zip::kZip64LocatorSig) {
      const uint64_t z = zip::get64(loc + 8);
      if (z > eocd_pos - zip::kZip64LocatorSize || eocd_pos - zip::kZip64LocatorSize - z < zip::kZip64EocdSize)
        return corrupt("ZIP64 end record out of range");
      uint8_t rec[zip::kZip64EocdSize];
      st = src_.read_at(z, rec, sizeof(rec));
      if (!st.ok()) return st;
      if (zip::get32(rec) != zip::kZip64EocdSig) return corrupt("bad ZIP64 end record signature");
      *count = zip::get64(rec + 32);
      *cd_size = zip::get64(rec + 40);
      *cd_offset = zip::get64(rec + 48);
      *end_start = z;
      return {};
    }
  }
  if (*count == zip::kMax16 || *cd_size == zip::kMax32 || *cd_offset == zip::kMax32)
    return corrupt("ZIP64 values without a ZIP64 end record");
  return {};
}

IoStatus PackageReader::open() {
  entries_.clear();
  header_ = Json::object();
  manifest_ = Json::object();
  truncated_ = false;
  try {
    const uint64_t size = src_.size();
    uint8_t sig[4];
    if (size < 4) return truncated_error("empty file");
    IoStatus st = src_.read_at(0, sig, 4);
    if (!st.ok()) return st;
    if (zip::get32(sig) != zip::kLocalSig) return corrupt("not_a_package: missing ZIP local header at offset 0");

    uint64_t cd_offset = 0, cd_size = 0, count = 0, end_start = 0;
    st = read_end(&cd_offset, &cd_size, &count, &end_start);
    if (!st.ok()) return st;
    if (cd_offset > end_start || cd_size != end_start - cd_offset)
      return corrupt("central directory does not end at the end records");
    if (cd_size > lim_.max_central_dir_bytes) return corrupt("central directory too large");
    if (count == 0 || count > lim_.max_entries || count > cd_size / zip::kCentralFixed)
      return corrupt("implausible entry count");

    std::vector<uint8_t> cd(static_cast<size_t>(cd_size));
    st = src_.read_at(cd_offset, cd.data(), cd.size());
    if (!st.ok()) return st;
    std::map<std::string, size_t> by_name;
    size_t at = 0;
    for (uint64_t i = 0; i < count; ++i) {
      size_t used = 0;
      std::string why;
      auto c = zip::parse_central(cd.data() + at, cd.size() - at, &used, &why);
      if (!c) return corrupt("central record " + std::to_string(i) + ": " + why);
      at += used;
      if (!zip::valid_entry_name(c->name)) return corrupt("invalid entry name in central directory");
      if (by_name.count(c->name) != 0) return corrupt("duplicate entry '" + c->name + "'");
      if (c->method != 0) return corrupt("entry '" + c->name + "' is compressed (only STORE is allowed)");
      if ((c->flags & 0x0001) != 0) return corrupt("entry '" + c->name + "' is encrypted");
      if ((c->flags & 0x0008) != 0) return corrupt("entry '" + c->name + "' uses a data descriptor");
      if (c->compressed != c->size) return corrupt("entry '" + c->name + "' sizes disagree");
      if (c->local_offset >= cd_offset) return corrupt("entry '" + c->name + "' starts inside the directory");

      // Local header must agree with the central record.
      const uint64_t avail = cd_offset - c->local_offset;
      const size_t want = static_cast<size_t>(std::min<uint64_t>(avail, zip::kLocalFixed + 255 + 65535));
      std::vector<uint8_t> lh(want);
      st = src_.read_at(c->local_offset, lh.data(), lh.size());
      if (!st.ok()) return st;
      auto l = zip::parse_local(lh.data(), lh.size(), &why);
      if (!l) return corrupt("local header of '" + c->name + "': " + why);
      if (l->name != c->name || l->method != 0 || l->crc32 != c->crc32 || l->size != c->size ||
          l->compressed != c->compressed)
        return corrupt("local header of '" + c->name + "' disagrees with the central directory");
      EntryInfo info;
      info.name = c->name;
      info.header_offset = c->local_offset;
      info.data_offset = c->local_offset + l->header_size;
      info.size = c->size;
      info.crc32 = c->crc32;
      if (info.data_offset > cd_offset || info.size > cd_offset - info.data_offset)
        return corrupt("entry '" + c->name + "' extends past the central directory");
      by_name[info.name] = entries_.size();
      entries_.push_back(std::move(info));
    }
    if (at != cd.size()) return corrupt("trailing bytes in central directory");

    std::sort(entries_.begin(), entries_.end(),
              [](const EntryInfo& a, const EntryInfo& b) { return a.header_offset < b.header_offset; });
    for (size_t i = 0; i + 1 < entries_.size(); ++i)
      if (entries_[i].data_offset + entries_[i].size > entries_[i + 1].header_offset)
        return corrupt("entries overlap");
    if (entries_.size() < 3 || entries_[0].name != kMagicEntry || entries_[0].header_offset != 0 ||
        entries_[1].name != kHeaderEntry || entries_.back().name != kManifestEntry)
      return corrupt("not_a_package: entry order must be magic, header.json, ..., manifest.json");
    for (size_t i = 0; i < entries_.size(); ++i) by_name[entries_[i].name] = i;
    entries_[0].role = "magic";
    entries_[1].role = "header";
    entries_.back().role = "manifest";

    std::string text;
    st = read_small(kMagicEntry, 16, &text);
    if (!st.ok()) return st;
    if (text != kMagicContent) return corrupt("not_a_package: bad magic");

    st = read_small(kHeaderEntry, lim_.max_header_bytes, &text);
    if (!st.ok()) return st;
    std::string why_json;
    if (!parse_json(text, &header_, &why_json)) return corrupt("header.json: " + why_json);
    if (!header_.is_object() || header_.value("format", std::string()) != "autocut.package")
      return corrupt("header.json is not an Autocut package header");
    st = check_versions(header_, "package");
    if (!st.ok()) return st;

    st = read_small(kManifestEntry, lim_.max_manifest_bytes, &text);
    if (!st.ok()) return st;
    if (!parse_json(text, &manifest_, &why_json)) return corrupt("bad_manifest: " + why_json);
    if (!manifest_.is_object() || manifest_.value("format", std::string()) != "autocut.package.manifest")
      return corrupt("bad_manifest: manifest.json has the wrong format");
    st = check_versions(manifest_, "manifest");
    if (!st.ok()) return st;
    if (manifest_["formatVersion"] != header_["formatVersion"])
      return corrupt("header.json and manifest.json disagree on formatVersion");
    if (manifest_.value("hash", std::string()) != "xxh3-128") return corrupt("bad_manifest: unsupported hash");
    if (!manifest_.contains("entries") || !manifest_["entries"].is_array()) return corrupt("bad_manifest: manifest without entries");

    // Every entry except the manifest itself is described exactly once.
    std::map<std::string, bool> listed;
    for (const auto& r : manifest_["entries"]) {
      if (!r.is_object() || !r.contains("name") || !r["name"].is_string()) return corrupt("bad_manifest: bad manifest record");
      const std::string name = r["name"].get<std::string>();
      const auto known = by_name.find(name);
      const auto it = entries_.begin() + static_cast<std::ptrdiff_t>(known == by_name.end() ? 0 : known->second);
      if (known == by_name.end() || name == kManifestEntry) return corrupt("manifest lists unknown entry '" + name + "'");
      if (listed.count(name) != 0) return corrupt("manifest lists '" + name + "' twice");
      listed[name] = true;
      const uint64_t off = r.value("offset", uint64_t{0});
      const uint64_t sz = r.value("size", uint64_t{0});
      const std::string crc = r.value("crc32", std::string());
      const std::string x = r.value("xxh3", std::string());
      if (off != it->data_offset || sz != it->size || crc != crc32_hex(it->crc32) || !is_hex(x, 32))
        return corrupt("manifest record of '" + name + "' disagrees with the archive");
      it->xxh3 = x;
      it->role = r.value("role", std::string("other"));
      it->required = r.value("required", true);
      it->meta = r;
      if (it->required && !known_role(it->role))
        return IoStatus{AC_ERR_VERSION_TOO_NEW,
                        "version_too_new: required entry '" + name + "' has unknown role '" + it->role + "'"};
    }
    for (const auto& e : entries_)
      if (e.name != kManifestEntry && listed.count(e.name) == 0)
        return corrupt("entry '" + e.name + "' is missing from the manifest");
    return {};
  } catch (const nlohmann::json::exception& e) {
    return corrupt(std::string("bad JSON: ") + e.what());
  }
}

IoStatus PackageReader::salvage() {
  entries_.clear();
  header_ = Json::object();
  manifest_ = Json::object();
  const uint64_t size = src_.size();
  uint64_t pos = 0;
  std::set<std::string> names;
  while (size - pos >= zip::kLocalFixed && entries_.size() < lim_.max_entries) {
    uint8_t fixed[zip::kLocalFixed];
    IoStatus st = src_.read_at(pos, fixed, sizeof(fixed));
    if (!st.ok()) return st;
    if (zip::get32(fixed) != zip::kLocalSig) break;  // central directory, garbage or zero fill
    const size_t hdr = zip::kLocalFixed + zip::get16(fixed + 26) + zip::get16(fixed + 28);
    if (size - pos < hdr) break;
    std::vector<uint8_t> lh(hdr);
    st = src_.read_at(pos, lh.data(), lh.size());
    if (!st.ok()) return st;
    std::string why;
    auto l = zip::parse_local(lh.data(), lh.size(), &why);
    if (!l || !zip::valid_entry_name(l->name) || l->method != 0 || (l->flags & 0x0009) != 0 ||
        l->compressed != l->size)
      break;
    const uint64_t data = pos + l->header_size;
    if (l->size > size - data) break;  // cut inside this entry: it and everything after are missing
    if (!names.insert(l->name).second) break;
    EntryInfo info;
    info.name = l->name;
    info.header_offset = pos;
    info.data_offset = data;
    info.size = l->size;
    info.crc32 = l->crc32;
    info.role = info.name == kMagicEntry ? "magic" : info.name == kHeaderEntry ? "header" : "";
    entries_.push_back(std::move(info));
    pos = data + l->size;
  }
  if (entries_.empty() || entries_[0].name != kMagicEntry)
    return corrupt("not_a_package: the beginning of the file is damaged");
  std::string text;
  if (read_small(kMagicEntry, 16, &text).ok() && text != kMagicContent) return corrupt("not_a_package: bad magic");
  if (find(kHeaderEntry) != nullptr && read_small(kHeaderEntry, lim_.max_header_bytes, &text).ok()) {
    Json h;
    if (parse_json(text, &h, &text) && h.is_object()) header_ = std::move(h);
  }
  return {};
}

IoStatus PackageReader::read_small(const std::string& name, uint64_t max_bytes, std::string* out) {
  const EntryInfo* e = find(name);
  if (e == nullptr) return IoStatus{AC_ERR_NOT_FOUND, "entry_not_found: '" + name + "'"};
  if (e->size > max_bytes) return corrupt("entry '" + name + "' is larger than allowed");
  std::string data(static_cast<size_t>(e->size), '\0');
  IoStatus st = src_.read_at(e->data_offset, data.data(), data.size());
  if (!st.ok()) return st;
  if (crc32_update(0, data.data(), data.size()) != e->crc32 ||
      (!e->xxh3.empty() && xxh3_128_hex(data.data(), data.size()) != e->xxh3))
    return IoStatus{AC_ERR_CORRUPT_FILE, "entry_hash_mismatch: '" + name + "'"};
  *out = std::move(data);
  return {};
}

IoStatus PackageReader::copy_entry(const std::string& name, const Sink& sink, const Progress& progress,
                                   Digest* digest) {
  const EntryInfo* e = find(name);
  if (e == nullptr) return IoStatus{AC_ERR_NOT_FOUND, "entry_not_found: '" + name + "'"};
  if (buffer_.size() != lim_.buffer_bytes) buffer_.assign(lim_.buffer_bytes, 0);
  EntryHasher hasher;
  uint64_t done = 0;
  while (done < e->size) {
    const size_t n = static_cast<size_t>(std::min<uint64_t>(buffer_.size(), e->size - done));
    IoStatus st = src_.read_at(e->data_offset + done, buffer_.data(), n);
    if (!st.ok()) return st;
    hasher.update(buffer_.data(), n);
    if (sink) {
      st = sink(buffer_.data(), n);
      if (!st.ok()) return st;
    }
    done += n;
    bytes_done_ += n;
    if (progress && !progress(bytes_done_)) return IoStatus{AC_ERR_CANCELLED, "cancelled: package reading cancelled"};
  }
  const Digest d = hasher.digest();
  if (digest != nullptr) *digest = d;
  if (d.crc32 != e->crc32 || (!e->xxh3.empty() && d.xxh3 != e->xxh3))
    return IoStatus{AC_ERR_CORRUPT_FILE, "entry_hash_mismatch: '" + name + "'"};
  return {};
}

IoStatus PackageReader::verify_entry(const std::string& name, const Progress& progress) {
  return copy_entry(name, Sink(), progress);
}

}  // namespace ac::package
