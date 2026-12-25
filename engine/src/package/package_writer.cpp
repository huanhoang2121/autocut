#include "package/package_writer.h"

#include <algorithm>
#include <cctype>
#include <set>
#include <system_error>

#include "package/package_reader.h"

namespace ac::package {
namespace fs = std::filesystem;

namespace {

bool reserved(const std::string& name) {
  return name == kMagicEntry || name == kHeaderEntry || name == kManifestEntry;
}

std::string dump(const Json& j) { return j.dump(1, '\t', false, Json::error_handler_t::replace); }

}  // namespace

PackageWriter::PackageWriter(ByteSink& sink, WriterOptions options)
    : sink_(sink), opt_(options), when_(zip::dos_time_now()) {
  opt_.buffer_bytes = std::max<size_t>(opt_.buffer_bytes, 4096);
}

IoStatus PackageWriter::fail(IoStatus st) {
  failed_ = true;
  return st;
}

IoStatus PackageWriter::check_name(const std::string& name) const {
  if (!zip::valid_entry_name(name)) return IoStatus{AC_ERR_INVALID_ARGUMENT, "bad_entry_name: '" + name + "'"};
  for (const auto& e : entries_)
    if (e.name == name) return IoStatus{AC_ERR_INVALID_ARGUMENT, "duplicate_entry: '" + name + "'"};
  return {};
}

IoStatus PackageWriter::begin(const Json& header) {
  if (begun_ || failed_) return IoStatus{AC_ERR_INVALID_STATE, "bad_state: begin() called twice or after a failure"};
  begun_ = true;
  EntryOptions magic;
  magic.role = "magic";
  IoStatus st = add_internal(kMagicEntry, kMagicContent, magic);
  if (!st.ok()) return st;
  Json h = header.is_object() ? header : Json::object();
  h["format"] = "autocut.package";
  if (!h.contains("formatVersion")) h["formatVersion"] = kPackageFormatVersion;
  if (!h.contains("minReaderVersion")) h["minReaderVersion"] = kPackageMinReaderVersion;
  EntryOptions ho;
  ho.role = "header";
  return add_internal(kHeaderEntry, dump(h), ho);
}

IoStatus PackageWriter::add_internal(const std::string& name, const std::string& data, EntryOptions options) {
  IoStatus st = begin_entry(name, std::move(options), data.size());
  if (!st.ok()) return st;
  st = write(data.data(), data.size());
  if (!st.ok()) return st;
  return end_entry();
}

IoStatus PackageWriter::add_bytes(const std::string& name, const std::string& data, EntryOptions options) {
  if (reserved(name)) return IoStatus{AC_ERR_INVALID_ARGUMENT, "bad_entry_name: '" + name + "' is reserved"};
  return add_internal(name, data, std::move(options));
}

IoStatus PackageWriter::begin_entry(const std::string& name, EntryOptions options, uint64_t size_hint) {
  if (failed_ || finished_ || in_entry_ || !begun_)
    return IoStatus{AC_ERR_INVALID_STATE, "bad_state: cannot start entry '" + name + "'"};
  // Reserved names are only written by begin()/finish() (they come first/last).
  const bool internal = reserved(name) && ((name == kMagicEntry && entries_.empty()) ||
                                           (name == kHeaderEntry && entries_.size() == 1) || (name == kManifestEntry && finishing_));
  if (reserved(name) && !internal)
    return IoStatus{AC_ERR_INVALID_ARGUMENT, "bad_entry_name: '" + name + "' is reserved"};
  IoStatus st = check_name(name);
  if (!st.ok()) return st;

  current_ = WrittenEntry{};
  current_.name = name;
  current_.zip64 = options.zip64 || size_hint >= zip::kMax32;
  current_.align_pad = options.align ? zip::align_padding(pos_, name.size(), current_.zip64) : 0;
  current_.options = std::move(options);
  current_.header_offset = pos_;

  zip::LocalHeader h;
  h.name = name;
  h.zip64 = current_.zip64;
  h.align_pad = current_.align_pad;
  h.when = when_;
  const std::vector<uint8_t> bytes = zip::encode_local(h);  // provisional: size/CRC rewritten in end_entry
  st = sink_.write_at(pos_, bytes.data(), bytes.size());
  if (!st.ok()) return fail(st);
  pos_ += bytes.size();
  current_.data_offset = pos_;
  hasher_.reset();
  in_entry_ = true;
  return {};
}

IoStatus PackageWriter::write(const void* data, size_t len) {
  if (!in_entry_ || failed_) return IoStatus{AC_ERR_INVALID_STATE, "bad_state: no open entry"};
  if (!current_.zip64 && current_.size + len >= zip::kMax32)
    return fail(IoStatus{AC_ERR_INTERNAL, "entry_too_large: '" + current_.name + "' needs a ZIP64 header"});
  const IoStatus st = sink_.write_at(pos_, data, len);
  if (!st.ok()) return fail(st);
  hasher_.update(data, len);  // hash exactly the bytes handed to the sink
  pos_ += len;
  current_.size += len;
  return {};
}

IoStatus PackageWriter::end_entry() {
  if (!in_entry_ || failed_) return IoStatus{AC_ERR_INVALID_STATE, "bad_state: no open entry"};
  const Digest d = hasher_.digest();
  current_.crc32 = d.crc32;
  current_.xxh3 = d.xxh3;
  // Rewrite the local header in place with the real size and CRC (ADR-010 rule 5):
  // a sequential reader then knows every entry boundary without the end records.
  zip::LocalHeader h;
  h.name = current_.name;
  h.zip64 = current_.zip64;
  h.align_pad = current_.align_pad;
  h.crc32 = current_.crc32;
  h.size = current_.size;
  h.when = when_;
  const std::vector<uint8_t> bytes = zip::encode_local(h);
  const IoStatus st = sink_.write_at(current_.header_offset, bytes.data(), bytes.size());
  if (!st.ok()) return fail(st);
  entries_.push_back(std::move(current_));
  in_entry_ = false;
  return {};
}

IoStatus PackageWriter::add_from_source(const std::string& name, ByteSource& source, EntryOptions options,
                                        const Progress& progress) {
  if (reserved(name)) return IoStatus{AC_ERR_INVALID_ARGUMENT, "bad_entry_name: '" + name + "' is reserved"};
  const uint64_t total = source.size();
  IoStatus st = begin_entry(name, std::move(options), total);
  if (!st.ok()) return st;
  if (buffer_.size() != opt_.buffer_bytes) buffer_.assign(opt_.buffer_bytes, 0);
  uint64_t done = 0;
  while (done < total) {
    const size_t n = static_cast<size_t>(std::min<uint64_t>(buffer_.size(), total - done));
    st = source.read_at(done, buffer_.data(), n);
    if (!st.ok()) return fail(st);
    st = write(buffer_.data(), n);
    if (!st.ok()) return st;
    done += n;
    if (progress && !progress(pos_)) return fail(IoStatus{AC_ERR_CANCELLED, "cancelled: package writing cancelled"});
  }
  return end_entry();
}

IoStatus PackageWriter::finish(const Json& manifest_fields) {
  if (failed_ || finished_ || in_entry_ || !begun_)
    return IoStatus{AC_ERR_INVALID_STATE, "bad_state: cannot finish the package"};
  Json m = manifest_fields.is_object() ? manifest_fields : Json::object();
  m["format"] = "autocut.package.manifest";
  if (!m.contains("formatVersion")) m["formatVersion"] = kPackageFormatVersion;
  if (!m.contains("minReaderVersion")) m["minReaderVersion"] = kPackageMinReaderVersion;
  m["hash"] = "xxh3-128";
  Json list = Json::array();
  for (const auto& e : entries_) {
    Json r = e.options.meta.is_object() ? e.options.meta : Json::object();
    r["name"] = e.name;
    r["role"] = e.options.role;
    r["required"] = e.options.required;
    r["offset"] = e.data_offset;
    r["size"] = e.size;
    r["xxh3"] = e.xxh3;
    r["crc32"] = crc32_hex(e.crc32);
    list.push_back(std::move(r));
  }
  m["entries"] = std::move(list);
  EntryOptions mo;
  mo.role = "manifest";
  finishing_ = true;
  IoStatus st = add_internal(kManifestEntry, dump(m), mo);
  if (!st.ok()) return st;

  // Central directory + end records, assembled in one buffer per entry.
  const uint64_t cd_offset = pos_;
  for (const auto& e : entries_) {
    zip::CentralEntry c;
    c.name = e.name;
    c.version_needed = e.zip64 ? zip::kVersionZip64 : zip::kVersionStore;
    c.crc32 = e.crc32;
    c.size = e.size;
    c.compressed = e.size;
    c.local_offset = e.header_offset;
    c.when = when_;
    const std::vector<uint8_t> b = zip::encode_central(c);
    st = sink_.write_at(pos_, b.data(), b.size());
    if (!st.ok()) return fail(st);
    pos_ += b.size();
  }
  const std::vector<uint8_t> end = zip::encode_end({entries_.size(), pos_ - cd_offset, cd_offset});
  st = sink_.write_at(pos_, end.data(), end.size());
  if (!st.ok()) return fail(st);
  pos_ += end.size();
  finished_ = true;
  return {};
}

// --- PackageFile ---------------------------------------------------------------
IoStatus PackageFile::create(const fs::path& final_path, WriterOptions options, std::unique_ptr<PackageFile>* out) {
  std::unique_ptr<PackageFile> f(new PackageFile());
  f->final_ = final_path;
  f->part_ = final_path;
  f->part_ += ".part";
  IoStatus st = FileSink::create_new(f->part_, &f->sink_);
  if (!st.ok()) {
    f->done_ = true;  // not ours
    return st;
  }
  f->writer_ = std::make_unique<PackageWriter>(*f->sink_, options);
  *out = std::move(f);
  return {};
}

PackageFile::~PackageFile() {
  if (!done_) abort();
}

void PackageFile::abort() {
  if (sink_) sink_->close();
  std::error_code ec;
  fs::remove(part_, ec);
  done_ = true;
}

IoStatus PackageFile::seal() {
  if (done_ || !writer_->finished()) return IoStatus{AC_ERR_INVALID_STATE, "bad_state: the package is not finished"};
  const IoStatus st = sink_->flush();
  sink_->close();
  if (!st.ok()) return st;
  std::unique_ptr<FileSource> src;
  const IoStatus rs = FileSource::open(part_, &src);
  if (!rs.ok()) return rs;
  const IoStatus structure = PackageReader(*src).open();
  return structure.code == AC_ERR_CORRUPT_FILE ? IoStatus{AC_ERR_CORRUPT_FILE, "verify_mismatch: " + structure.message}
                                               : structure;
}

IoStatus PackageFile::verify(std::vector<std::string>* bad, const Progress& progress) {
  drop_file_cache(part_);
  std::unique_ptr<FileSource> src;
  IoStatus st = FileSource::open(part_, &src);
  if (!st.ok()) return st;
  PackageReader reader(*src);
  st = reader.open();
  if (st.code == AC_ERR_CORRUPT_FILE) return IoStatus{AC_ERR_CORRUPT_FILE, "verify_mismatch: " + st.message};
  if (!st.ok()) return st;
  for (const auto& e : reader.entries()) {
    st = reader.verify_entry(e.name, progress);
    if (st.code == AC_ERR_CORRUPT_FILE) {
      bad->push_back(e.name);
    } else if (!st.ok()) {
      return st;
    }
  }
  if (bad->empty()) return {};
  return IoStatus{AC_ERR_CORRUPT_FILE, "verify_mismatch: " + std::to_string(bad->size()) + " entries differ, first '" +
                                           bad->front() + "'"};
}

IoStatus PackageFile::publish(const fs::path& to) {
  if (done_) return IoStatus{AC_ERR_INVALID_STATE, "bad_state: the package file is gone"};
  const IoStatus st = rename_no_replace(part_, to);
  if (!st.ok()) return st;
  persist::sync_directory(to.parent_path());
  done_ = true;
  return {};
}

IoStatus PackageFile::commit(bool verify_full, const Progress& progress) {
  std::vector<std::string> bad;
  IoStatus st = seal();
  if (st.ok() && verify_full) st = verify(&bad, progress);
  if (st.ok()) st = publish(final_);
  if (!st.ok() && !done_) abort();
  return st;
}

// --- names ---------------------------------------------------------------------
std::string sanitize_file_stem(const std::string& in) {
  std::string out;
  out.reserve(in.size());
  for (unsigned char c : in) {
    const bool bad = c < 0x20 || c == 0x7F || c == '<' || c == '>' || c == ':' || c == '"' || c == '/' ||
                     c == '\\' || c == '|' || c == '?' || c == '*';
    out.push_back(bad ? '_' : static_cast<char>(c));
  }
  // At most 200 bytes, never splitting a UTF-8 sequence.
  if (out.size() > 200) {
    size_t cut = 200;
    while (cut > 0 && (static_cast<unsigned char>(out[cut]) & 0xC0) == 0x80) --cut;
    out.resize(cut);
  }
  for (size_t i = out.size(); i > 0 && (out[i - 1] == '.' || out[i - 1] == ' '); --i) out[i - 1] = '_';
  if (out.empty()) out = "_";
  // Windows reserved device names (with or without an extension).
  std::string base = out.substr(0, out.find('.'));
  for (auto& ch : base) ch = static_cast<char>(std::toupper(static_cast<unsigned char>(ch)));
  static const std::set<std::string> kReserved = {"CON",  "PRN",  "AUX",  "NUL",  "COM1", "COM2", "COM3", "COM4",
                                                  "COM5", "COM6", "COM7", "COM8", "COM9", "LPT1", "LPT2", "LPT3",
                                                  "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9"};
  if (kReserved.count(base) != 0) out = "_" + out;
  return out;
}

fs::path unique_package_path(const fs::path& dir, const std::string& stem,
                             const std::function<bool(const fs::path&)>& exists) {
  const std::string clean = sanitize_file_stem(stem);
  for (int i = 1; i < 10000; ++i) {
    const std::string name = i == 1 ? clean + ".acpkg" : clean + " (" + std::to_string(i) + ").acpkg";
    fs::path p = dir / persist::u8_path(name);
    if (!exists(p)) return p;
  }
  return dir / persist::u8_path(clean + " (" + std::to_string(10000) + ").acpkg");
}

}  // namespace ac::package
