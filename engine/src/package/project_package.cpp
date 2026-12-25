#include "package/project_package.h"

#include <algorithm>
#include <cctype>
#include <chrono>
#include <ctime>
#include <set>
#include <system_error>

#include "package/byte_io.h"
#include "package/package_writer.h"
#include "package/zip64.h"
#include "persist/project_store.h"

#if defined(_WIN32)
#include <windows.h>
#elif defined(__APPLE__)
#include <sys/mount.h>
#include <sys/param.h>
#endif

namespace ac::package {

using persist::to_u8;
using persist::u8_path;

namespace {

constexpr const char* kProjectEntry = "project/project.acproj";
constexpr const char* kSummaryEntry = "project/summary.json";
constexpr const char* kThumbnailEntry = "project/thumbnail.jpg";
constexpr const char* kPkg = "pkg:";
constexpr uint64_t kMaxProjectBytes = uint64_t{256} << 20;
constexpr uint64_t kMaxThumbnailBytes = uint64_t{16} << 20;
constexpr uint64_t kSyncEvery = uint64_t{64} << 20;  // bounds the wait of the last flush, so cancelling stays quick
constexpr int64_t kMaxTimeFl = int64_t{3600} * 24 * 100 * core::kFlicksPerSecond;  // 100 days
constexpr size_t kMaxNameChars = 100;  // F-001 item 5

std::string dump(const Json& j) { return j.dump(1, '\t', false, Json::error_handler_t::replace); }

bool is_cancelled(const TaskControl& c) { return c.cancelled && c.cancelled(); }
void stop_if_cancelled(const TaskControl& c) {
  if (is_cancelled(c)) throw PackageError(AC_ERR_CANCELLED, "cancelled");
}
void need(const IoStatus& st) {
  if (!st.ok()) throw PackageError(st);
}

std::string string_at(const Json& j, const char* key) {
  if (!j.is_object()) return {};
  const auto it = j.find(key);
  return it != j.end() && it->is_string() ? it->get<std::string>() : std::string();
}

std::string base_name(const std::string& path) {
  const size_t slash = path.find_last_of("/\\");
  return slash == std::string::npos ? path : path.substr(slash + 1);
}

// Name to show for a media item whose file is not known here.
std::string name_from_locator(const Json& media) {
  const Json loc = media.is_object() ? media.value("locator", Json()) : Json();
  for (const char* key : {"name", "absolute", "relative"}) {
    const std::string s = string_at(loc, key);
    if (!s.empty() && s.rfind(kPkg, 0) != 0) return base_name(s);
  }
  return string_at(media, "name");
}

void find_ids(const Json& j, const std::set<std::string>& ids, std::set<std::string>* found) {
  if (j.is_string()) {
    if (ids.count(j.get_ref<const std::string&>()) != 0) found->insert(j.get<std::string>());
  } else if (j.is_structured()) {
    for (const auto& v : j) find_ids(v, ids, found);
  }
}

// Media of a stored project in order, with the clips that use them.
std::vector<MediaUse> media_of(const Json& project) {
  std::vector<MediaUse> out;
  std::set<std::string> ids;
  for (const auto& m : project.value("media", Json::array())) {
    MediaUse u;
    u.id = m.at("id").get<std::string>();
    u.name = name_from_locator(m);
    ids.insert(u.id);
    out.push_back(std::move(u));
  }
  std::map<std::string, int> clips;
  std::set<std::string> used;
  for (const auto& [key, value] : project.items()) {
    if (key == "media") continue;
    if (key != "tracks") {
      find_ids(value, ids, &used);
      continue;
    }
    for (const auto& t : value)
      for (const auto& c : t.value("items", Json::array())) {
        std::set<std::string> here;
        find_ids(c, ids, &here);
        for (const auto& id : here) ++clips[id];
      }
  }
  for (auto& u : out) {
    const auto it = clips.find(u.id);
    u.clips = it != clips.end() ? it->second : 0;
    u.used = u.clips > 0 || used.count(u.id) != 0;
  }
  return out;
}

// The path of a font file means nothing on another machine and must not be
// opened when it comes from there: the font is found by its name.
void strip_font_paths(Json* j) {
  if (!j->is_structured()) return;
  if (j->is_object() && j->contains("font") && (*j)["font"].is_object()) (*j)["font"].erase("path");
  if (j->is_object() && j->contains("titleFont") && (*j)["titleFont"].is_object()) (*j)["titleFont"].erase("path");
  for (auto& v : *j) strip_font_paths(&v);
}

void set_locator(Json* media, const Json& relative, const std::string& absolute) {
  (*media)["locator"] = Json{{"relative", relative}, {"absolute", absolute}, {"platformRef", nullptr}};
  if (media->contains("probe") && (*media)["probe"].is_object() && (*media)["probe"].contains("locator"))
    (*media)["probe"]["locator"] = absolute;
}

std::string extension_of(const std::string& name) {
  const size_t dot = name.rfind('.');
  if (dot == std::string::npos || name.size() - dot < 2 || name.size() - dot > 11) return "bin";
  std::string e = name.substr(dot + 1);
  for (char& c : e) {
    if (static_cast<unsigned char>(c) >= 0x80 || std::isalnum(static_cast<unsigned char>(c)) == 0) return "bin";
    c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
  }
  return e;
}

std::string canonical_key(const fs::path& p) {
  std::error_code ec;
  const fs::path c = fs::canonical(p, ec);
  return to_u8(ec ? p.lexically_normal() : c);
}

// --- reading the project to pack ------------------------------------------------------
struct SourceFile {
  fs::path path;
  std::string entry;
  std::string media_id;
  std::string original_name;
  FileSource::Stamp stamp;
};
struct SourceProject {
  persist::StoredProject stored;
  std::vector<MediaUse> media;
  std::vector<std::string> entry_of;  // per media item, empty = missing
  std::vector<SourceFile> files;      // every file once
  uint64_t media_bytes = 0;
  uint64_t thumbnail_bytes = 0;
  std::vector<MediaUse> missing() const {
    std::vector<MediaUse> out;
    for (size_t i = 0; i < media.size(); ++i)
      if (entry_of[i].empty() && media[i].used) out.push_back(media[i]);
    return out;
  }
};

SourceProject read_source(const fs::path& dir) {
  SourceProject s;
  s.stored = persist::read_project(dir);
  if (s.stored.code != AC_OK) throw PackageError(s.stored.code, s.stored.message);
  s.media = media_of(s.stored.json);
  std::map<std::string, std::string> entry_by_file;
  for (size_t i = 0; i < s.media.size(); ++i) {
    MediaUse& m = s.media[i];
    s.entry_of.emplace_back();
    const fs::path file = persist::find_media_file(dir, s.stored.json["media"][i].value("locator", Json()));
    if (file.empty()) continue;
    std::unique_ptr<FileSource> probe;
    SourceFile f;
    if (!FileSource::open(file, &probe).ok() || !probe->stamp(&f.stamp)) continue;  // there, but not for us
    m.name = to_u8(file.filename());
    std::string& entry = entry_by_file[canonical_key(file)];
    if (entry.empty()) {
      const bool plain = !m.id.empty() && m.id.size() <= 64 &&
                         std::all_of(m.id.begin(), m.id.end(), [](unsigned char c) {
                           return c < 0x80 && (std::isalnum(c) != 0 || c == '_' || c == '-');
                         });
      // "." cannot be in an id that is used as it is, so the two never meet.
      entry = "media/" + (plain ? m.id : "item." + std::to_string(i)) + "/source." + extension_of(m.name);
      f.path = file;
      f.entry = entry;
      f.media_id = m.id;
      f.original_name = m.name;
      s.media_bytes += f.stamp.size;
      s.files.push_back(std::move(f));
    }
    s.entry_of[i] = entry;
  }
  std::error_code ec;
  s.thumbnail_bytes = fs::file_size(dir / "thumbnail.jpg", ec);
  if (ec || s.thumbnail_bytes > kMaxThumbnailBytes) s.thumbnail_bytes = 0;
  return s;
}

// Records of an entry: local header, central directory, manifest, alignment.
uint64_t package_size(const SourceProject& s) {
  return s.media_bytes + s.thumbnail_bytes + 4096 + s.stored.json.dump(1, '\t', false, Json::error_handler_t::replace).size() +
         (s.files.size() + s.media.size() + 6) * uint64_t{700} + s.files.size() * uint64_t{2048};
}

fs::path with_suffix(const fs::path& file, const std::string& suffix) {
  fs::path name = file.stem();
  name += u8_path(suffix);
  name += file.extension();
  return file.parent_path() / name;
}

// First free name: "x.acpkg", "x (2).acpkg", ...
template <class Taken>
fs::path free_name(const fs::path& file, const Taken& taken) {
  for (int i = 2; i < 10000; ++i) {
    const fs::path p = i == 2 ? file : with_suffix(file, " (" + std::to_string(i - 1) + ")");
    if (!taken(p)) return p;
  }
  throw PackageError(AC_ERR_IO, "io_error: no free file name for '" + to_u8(file) + "'");
}

fs::path part_of(const fs::path& p) {
  fs::path part = p;
  part += ".part";
  return part;
}

// --- checking a packed project ----------------------------------------------------------
[[noreturn]] void damaged_project(const std::string& why) {
  throw PackageError(AC_ERR_CORRUPT_FILE, "project_damaged: " + why);
}

void check_values(const model::Document& doc, const model::UiState& ui) {
  const auto time = [](int64_t v) {
    if (v < 0 || v > kMaxTimeFl) damaged_project("a time is out of range");
  };
  time(ui.playhead_fl);
  for (const auto& m : doc.media) time(m->duration_fl);
  for (const auto& t : doc.tracks)
    for (const auto& c : t->items) {
      time(c->start_fl);
      time(c->src_in_fl);
      time(c->src_out_fl);
      if (c->speed.num > 1000000 || c->speed.den > 1000000) damaged_project("a speed is out of range");
      time(c->duration_fl());
    }
  time(doc.duration_fl());
}

int64_t int_at(const Json& j, const char* key, int64_t fallback) {
  const auto it = j.find(key);
  return it != j.end() && it->is_number_integer() ? it->get<int64_t>() : fallback;
}

[[noreturn]] void too_new(const Json& header, const std::string& why) {
  const Json writer = header.is_object() ? header.value("writer", Json()) : Json();
  throw PackageError(AC_ERR_VERSION_TOO_NEW, "version_too_new: " + why,
                     Json{{"writer", writer.is_object() ? writer : Json::object()}});
}

bool has_magic(FileSource& src) {
  uint8_t head[zip::kLocalFixed];
  const std::string name = kMagicEntry, content = kMagicContent;
  if (src.size() < sizeof(head) + name.size() + content.size() || !src.read_at(0, head, sizeof(head)).ok()) return false;
  if (zip::get32(head) != zip::kLocalSig || zip::get16(head + 26) != name.size()) return false;
  std::string got(name.size(), '\0');
  if (!src.read_at(sizeof(head), got.data(), got.size()).ok() || got != name) return false;
  got.assign(content.size(), '\0');
  return src.read_at(sizeof(head) + name.size() + zip::get16(head + 28), got.data(), got.size()).ok() && got == content;
}

// "" when it is no name a project can have.
std::string project_name(const std::string& raw) {
  const size_t a = raw.find_first_not_of(" \t\r\n"), b = raw.find_last_not_of(" \t\r\n");
  if (a == std::string::npos) return {};
  std::string s = raw.substr(a, b - a + 1);
  size_t chars = 0;
  for (size_t i = 0; i < s.size(); ++i)
    if ((static_cast<unsigned char>(s[i]) & 0xC0) != 0x80 && ++chars > kMaxNameChars) s.resize(i);
  return s;
}

}  // namespace

Json to_json(const std::vector<MediaUse>& media) {
  Json out = Json::array();
  for (const auto& m : media) out.push_back(Json{{"mediaId", m.id}, {"name", m.name}, {"clipCount", m.clips}});
  return out;
}

// --- export ---------------------------------------------------------------------------
Destination destination_info(const fs::path& dir) {
  std::error_code ec;
  if (!fs::is_directory(dir, ec)) throw PackageError(AC_ERR_NOT_FOUND, "not_found: no folder '" + to_u8(dir) + "'");
  Destination d;
  const fs::space_info s = fs::space(dir, ec);
  d.free_known = !ec;
  d.free_bytes = ec ? 0 : s.available;
#if defined(_WIN32)
  wchar_t root[MAX_PATH + 1] = {}, type[MAX_PATH + 1] = {};
  if (GetVolumePathNameW(fs::absolute(dir, ec).c_str(), root, MAX_PATH) &&
      GetVolumeInformationW(root, nullptr, 0, nullptr, nullptr, nullptr, type, MAX_PATH))
    d.fs_type = to_u8(fs::path(type));
#elif defined(__APPLE__)
  struct statfs st {};
  if (::statfs(dir.c_str(), &st) == 0) d.fs_type = st.f_fstypename;
#endif
  for (char& c : d.fs_type) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
  if (d.fs_type == "msdos") d.fs_type = "fat32";
  if (d.fs_type == "smbfs") d.fs_type = "smb";
  static const std::set<std::string> kKnown = {"ntfs", "refs", "exfat", "fat32", "fat", "apfs", "hfs", "smb"};
  if (kKnown.count(d.fs_type) == 0) d.fs_type = "unknown";
  if (d.fs_type == "fat32" || d.fs_type == "fat") d.max_file_bytes = 4294967295u;
  return d;
}

Estimate estimate_package(const fs::path& project_dir) {
  SourceProject s = read_source(project_dir);
  Estimate e;
  e.name = s.stored.doc.name;
  e.media_count = s.media.size();
  e.clip_count = s.stored.doc.clip_count();
  e.media_bytes = s.media_bytes;
  e.package_bytes = package_size(s);
  e.missing = s.missing();
  e.doc = std::move(s.stored.doc);
  return e;
}

std::string default_file_name(const std::string& name) {
  const std::time_t t = std::time(nullptr);
  std::tm tm{};
#if defined(_WIN32)
  localtime_s(&tm, &t);
#else
  localtime_r(&t, &tm);
#endif
  char stamp[32];
  std::strftime(stamp, sizeof(stamp), "_%Y%m%d-%H%M", &tm);
  std::string stem = sanitize_file_stem(name);
  if (stem.size() > 170) {  // room for the time, " (2)" and the extension
    size_t cut = 170;
    while (cut > 0 && (static_cast<unsigned char>(stem[cut]) & 0xC0) == 0x80) --cut;
    stem.resize(cut);
  }
  return stem + stamp + ".acpkg";
}

Json export_package(const fs::path& project_dir, const ExportOptions& o, const TaskControl& control) {
  const auto t0 = std::chrono::steady_clock::now();
  SourceProject s = read_source(project_dir);
  const std::vector<MediaUse> missing = s.missing();
  if (!missing.empty() && !o.mark_missing)
    throw PackageError(AC_ERR_MEDIA_OFFLINE, "media_offline: " + std::to_string(missing.size()) + " files are missing",
                       Json{{"missingMedia", to_json(missing)}});
  std::error_code ec;
  for (const auto& f : s.files)
    if (fs::equivalent(f.path, o.output, ec) || canonical_key(f.path) == canonical_key(o.output))
      throw PackageError(AC_ERR_INVALID_ARGUMENT, "output_is_media: '" + to_u8(o.output) + "' is a file of the project");

  const uint64_t estimate = package_size(s);
  const Destination dest = destination_info(o.output.has_parent_path() ? o.output.parent_path() : fs::path("."));
  if (dest.max_file_bytes != 0 && estimate > dest.max_file_bytes)
    throw PackageError(AC_ERR_FILE_TOO_LARGE, "file_too_large: this drive takes files of at most 4 GB",
                       Json{{"bytesWritten", 0}});
  if (dest.free_known && dest.free_bytes < estimate + estimate / 20)
    throw PackageError(AC_ERR_DISK_FULL, "disk_full: not enough space for the package",
                       Json{{"requiredBytes", estimate + estimate / 20}, {"freeBytes", dest.free_bytes}});

  // The documents that go into the package.
  Json project = s.stored.json;
  strip_font_paths(&project);
  Json manifest_media = Json::array(), manifest_missing = Json::array(), missing_ids = Json::array();
  for (size_t i = 0; i < s.media.size(); ++i) {
    Json& m = project["media"][i];
    const MediaUse& u = s.media[i];
    if (s.entry_of[i].empty()) {
      set_locator(&m, nullptr, u.name);
      manifest_missing.push_back(Json{{"id", u.id}, {"originalName", u.name}, {"clipCount", u.clips}});
      continue;
    }
    set_locator(&m, nullptr, kPkg + s.entry_of[i]);
    m["locator"]["name"] = u.name;
    manifest_media.push_back(Json{{"id", u.id}, {"originalName", u.name}, {"storage", "whole"}, {"entry", s.entry_of[i]},
                                  {"originalFingerprint", string_at(m, "fingerprint")}});
  }
  for (const auto& m : missing) missing_ids.push_back(m.id);
  const model::Document& doc = s.stored.doc;
  const std::string lineage = string_at(doc.extra, "lineageId").empty() ? doc.id : string_at(doc.extra, "lineageId");
  const Json header{
      {"kind", "full"},
      {"partialMedia", false},
      {"createdAt", persist::now_iso8601_utc()},
      {"writer", {{"app", o.app_version}, {"engine", o.engine_version}, {"platform", o.platform}}},
      {"project",
       {{"id", doc.id}, {"lineageId", lineage}, {"name", doc.name}, {"formatVersion", int_at(project, "formatVersion", 1)}}},
      {"counts", {{"media", s.media.size()}, {"clips", doc.clip_count()}, {"missingMedia", missing.size()}}},
      {"estimate", {{"packageBytes", estimate}, {"requiredBytesAfterImport", s.media_bytes}}},
      {"features", Json::array()}};

  // A name nobody uses, and a note of the .part for the case that we are killed.
  const StorePaths paths{o.app_data};
  PartJob job(paths);
  std::unique_ptr<PackageFile> file;
  fs::path target;
  {
    StoreLock guard(paths, control.cancelled);
    const auto taken = [&](const fs::path& p) {
      std::error_code e;
      return fs::exists(fs::symlink_status(p, e)) || fs::exists(fs::symlink_status(part_of(p), e));
    };
    if (o.unique_name) {
      target = free_name(o.output, taken);
    } else {
      target = o.output;
      if (fs::exists(fs::symlink_status(target, ec)))
        throw PackageError(AC_ERR_INVALID_ARGUMENT, "target_exists: '" + to_u8(target) + "' already exists");
      if (taken(target)) throw PackageError(AC_ERR_BUSY, "output_busy: '" + to_u8(target) + "' is being written");
    }
    job.begin(part_of(target));
    need(PackageFile::create(target, WriterOptions{}, &file));
  }
  checkpoint("export.created", file->part_path());

  PackageWriter& w = file->writer();
  uint64_t total = estimate * (o.verify_full ? 2 : 1);
  const auto report = [&](const char* phase, uint64_t done, const std::string& entry) {
    if (control.progress) control.progress(phase, std::min(done, total), total, entry);
  };
  const auto write_failed = [&](const IoStatus& st) {
    throw PackageError(st.code, st.message, Json{{"bytesWritten", w.bytes_written()}});
  };
  const auto small = [&](const char* name, const char* role, const std::string& data, bool required) {
    EntryOptions eo;
    eo.role = role;
    eo.required = required;
    if (const IoStatus st = w.add_bytes(name, data, eo); !st.ok()) write_failed(st);
  };
  if (const IoStatus st = w.begin(header); !st.ok()) write_failed(st);
  small(kProjectEntry, "project", dump(project), true);
  small(kSummaryEntry, "project_summary", dump(persist::make_summary(doc)), false);
  std::string thumbnail;
  if (s.thumbnail_bytes != 0 && persist::read_file(project_dir / "thumbnail.jpg", &thumbnail).ok())
    small(kThumbnailEntry, "thumbnail", thumbnail, false);

  uint64_t synced = 0;
  for (const auto& f : s.files) {
    stop_if_cancelled(control);
    report("copy", w.bytes_written(), f.entry);
    const auto changed = [&] {
      throw PackageError(AC_ERR_IO, "source_changed: '" + to_u8(f.path) + "' changed while it was copied",
                         Json{{"mediaId", f.media_id}, {"name", f.original_name}});
    };
    std::unique_ptr<FileSource> src;
    const IoStatus open = FileSource::open(f.path, &src);
    if (open.code == AC_ERR_NOT_FOUND) changed();
    need(open);
    FileSource::Stamp now;
    if (src->size() != f.stamp.size || !src->stamp(&now) || !(now == f.stamp)) changed();
    checkpoint("export.media", f.path);
    EntryOptions eo;
    eo.role = "media";
    eo.align = true;
    eo.zip64 = true;
    eo.meta = Json{{"mediaId", f.media_id}};
    const IoStatus st = w.add_from_source(f.entry, *src, eo, [&](uint64_t done) {
      report("copy", done, f.entry);
      if (done - synced >= kSyncEvery) {
        synced = done;
        file->sync();  // a failure shows up again at the end
      }
      return !is_cancelled(control);
    });
    // Another file under the same name counts as a change, too.
    std::unique_ptr<FileSource> again;
    FileSource::Stamp after, by_name;
    const bool same = src->stamp(&after) && after == f.stamp && FileSource::open(f.path, &again).ok() &&
                      again->stamp(&by_name) && by_name == f.stamp;
    if (st.code == AC_ERR_CANCELLED) throw PackageError(st);
    if (!same && (st.ok() || st.code == AC_ERR_IO)) changed();
    if (!st.ok()) write_failed(st);
  }
  stop_if_cancelled(control);
  checkpoint("export.finalize", file->part_path());
  report("finalize", w.bytes_written(), "");
  if (const IoStatus st = w.finish(Json{{"kind", "full"},
                                        {"partialMedia", false},
                                        {"media", manifest_media},
                                        {"missingMedia", manifest_missing},
                                        {"excluded", {"asr_cache", "voice_profiles", "app_wordlist", "banned_music",
                                                      "app_settings", "derived_cache", "ai_models", "system_fonts"}}});
      !st.ok())
    write_failed(st);
  const uint64_t bytes = w.bytes_written();
  if (const IoStatus st = file->seal(); !st.ok()) write_failed(st);
  stop_if_cancelled(control);

  std::string verified = "structure";
  if (o.verify_full) {
    checkpoint("export.verify", file->part_path());
    total = bytes * 2;
    std::vector<std::string> bad;
    const IoStatus st = file->verify(&bad, [&](uint64_t done) {
      report("verify", bytes + done, "");
      return !is_cancelled(control);
    });
    verified = st.ok() ? "full" : "skipped";
    if (!st.ok() && st.code != AC_ERR_CANCELLED) {
      if (st.code != AC_ERR_CORRUPT_FILE) throw PackageError(st);
      // Kept for a closer look, under a name nobody takes for a good package.
      IoStatus moved;
      fs::path broken;
      for (int i = 0; i < 100; ++i) {
        broken = free_name(with_suffix(target, "_HONG"), [](const fs::path& p) {
          std::error_code e;
          return fs::exists(fs::symlink_status(p, e));
        });
        moved = file->publish(broken);
        if (moved.code != AC_ERR_INVALID_ARGUMENT) break;
      }
      throw PackageError(AC_ERR_CORRUPT_FILE, st.message,
                         Json{{"path", moved.ok() ? Json(to_u8(broken)) : Json(nullptr)}, {"entries", bad}});
    }
  }
  checkpoint("export.publish", file->part_path());
  IoStatus st;
  for (int i = 0; i < 100; ++i) {
    st = file->publish(target);
    if (st.code == AC_ERR_IO) st = move_into_place(file->part_path(), target);  // held by a virus scanner
    if (st.code != AC_ERR_INVALID_ARGUMENT || !o.unique_name) break;
    target = free_name(o.output, [](const fs::path& p) {  // somebody took the name meanwhile
      std::error_code e;
      return fs::exists(fs::symlink_status(p, e));
    });
  }
  need(st);
  return Json{{"path", to_u8(target)},
              {"bytes", bytes},
              {"kind", "full"},
              {"partialMedia", false},
              {"entries", w.entries().size()},
              {"elapsedMs", std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - t0).count()},
              {"reencodedMedia", Json::array()},
              {"missingMedia", missing_ids},
              {"verified", verified}};
}

// --- opening a package -----------------------------------------------------------------
Package open_package(const fs::path& path) {
  Package p;
  need(FileSource::open(path, &p.source));
  p.bytes = p.source->size();
  if (!has_magic(*p.source)) throw PackageError(AC_ERR_UNSUPPORTED_FORMAT, "not_a_package: not an Autocut package");
  p.reader = std::make_unique<PackageReader>(*p.source);
  PackageReader& r = *p.reader;
  IoStatus st = r.open();
  p.header = r.header();
  if (st.code == AC_ERR_VERSION_TOO_NEW) too_new(p.header, st.message);
  p.truncated = st.code == AC_ERR_CORRUPT_FILE && r.truncated();
  if (p.truncated) {
    need(r.salvage());
    p.header = r.header();
    if (string_at(p.header, "format") != "autocut.package")
      throw PackageError(AC_ERR_CORRUPT_FILE, "truncated: the package is not complete");
    if (int_at(p.header, "minReaderVersion", 1) > kPackageFormatVersion) too_new(p.header, "written by a newer app");
  } else if (st.code == AC_ERR_CORRUPT_FILE) {
    throw PackageError(AC_ERR_CORRUPT_FILE, "bad_manifest: " + st.message);
  }
  if (!p.truncated) need(st);
  const Json& manifest = r.manifest();
  if (string_at(p.header, "kind") != "full" || p.header.value("partialMedia", Json(false)) != false ||
      (!p.truncated && (string_at(manifest, "kind") != "full" || manifest.value("partialMedia", Json(false)) != false)))
    too_new(p.header, "this kind of package needs a newer app");

  // The project.
  std::string text, why;
  st = r.read_small(kProjectEntry, kMaxProjectBytes, &text);
  if (st.code == AC_ERR_IO) throw PackageError(st);
  if (!st.ok() && p.truncated && r.find(kProjectEntry) == nullptr)
    throw PackageError(AC_ERR_CORRUPT_FILE, "truncated: the package ends before the project");
  if (!st.ok()) damaged_project(st.message);
  if (!parse_json(text, &p.project, &why)) damaged_project(why);
  model::UiState ui;
  const ac_result rc = persist::decode_project(p.project, persist::default_migrations(), &p.doc, &ui, nullptr, &why);
  if (rc == AC_ERR_VERSION_TOO_NEW) too_new(p.header, why);
  if (rc != AC_OK) damaged_project(why);
  check_values(p.doc, ui);
  p.lineage = string_at(p.project, "lineageId").empty() ? p.doc.id : string_at(p.project, "lineageId");

  try {
    const std::vector<MediaUse> uses = media_of(p.project);
    for (size_t i = 0; i < uses.size(); ++i) {
      const Json& m = p.project["media"][i];
      if (m.contains("storage")) too_new(p.header, "parts of media need a newer app");
      PackagedMedia item;
      static_cast<MediaUse&>(item) = uses[i];
      const std::string locator = string_at(m.value("locator", Json()), "absolute");
      if (locator.rfind(kPkg, 0) == 0) {
        item.entry = locator.substr(4);
        const EntryInfo* e = item.entry.rfind("media/", 0) == 0 ? r.find(item.entry) : nullptr;
        if (e == nullptr || (!p.truncated && e->role != "media")) {
          item.damaged = true;
        } else {
          item.bytes = e->size;
          item.xxh3 = e->xxh3;
        }
      }
      p.media.push_back(std::move(item));
    }
  } catch (const nlohmann::json::exception& e) {
    damaged_project(e.what());
  }
  return p;
}

Json features_of(const Json& header) {
  Json out = Json::array();
  const Json list = header.is_object() ? header.value("features", Json()) : Json();
  if (list.is_array())
    for (const auto& f : list)
      if (f.is_string() && out.size() < 32) out.push_back(f);
  return out;
}

Space space_needed(const Package& p, const StorePaths& paths) {
  Space s;
  std::set<std::string> seen;
  for (const auto& m : p.media) {
    if (m.entry.empty() || m.damaged || !seen.insert(m.entry).second) continue;
    if (!m.xxh3.empty() && !find_in_store(paths, m.xxh3, m.bytes).empty()) {
      s.reused += m.bytes;
    } else {
      s.required += m.bytes;
    }
  }
  if (const EntryInfo* e = p.reader->find(kProjectEntry)) s.required += e->size;
  if (const EntryInfo* e = p.reader->find(kThumbnailEntry)) s.required += std::min(e->size, kMaxThumbnailBytes);
  return s;
}

Json same_lineage(const fs::path& projects_dir, const std::string& lineage) {
  Json out = Json::array();
  std::error_code ec;
  for (fs::directory_iterator it(projects_dir, ec), end; !ec && it != end; it.increment(ec)) {
    std::error_code e;
    if (!fs::is_directory(it->path(), e)) continue;
    Json summary;
    std::string why;
    if (persist::read_summary(it->path(), &summary, &why) != AC_OK) continue;
    const std::string own = string_at(summary, "lineageId");
    if ((own.empty() ? string_at(summary, "id") : own) == lineage)
      out.push_back(Json{{"dir", to_u8(it->path())}, {"name", string_at(summary, "name")}});
  }
  return out;
}

// --- import -----------------------------------------------------------------------------
std::unique_ptr<StagedImport> StagedImport::start(const ImportOptions& options, const TaskControl& control) {
  std::unique_ptr<StagedImport> s(new StagedImport());
  s->opt_ = options;
  s->paths_ = StorePaths{options.app_data};
  Package p = open_package(options.file);
  stop_if_cancelled(control);

  std::error_code ec;
  for (const fs::path& dir : {options.projects_dir, s->paths_.store(), s->paths_.staging()}) {
    fs::create_directories(dir, ec);
    if (!fs::is_directory(dir, ec))
      throw PackageError(AC_ERR_IO, "io_error: cannot create '" + to_u8(dir) + "'");
    if (!same_volume(options.app_data, dir))  // the last steps are renames
      throw PackageError(AC_ERR_INVALID_ARGUMENT, "other_volume: '" + to_u8(dir) + "' is not on the drive of the app data");
  }
  {
    StoreLock guard(s->paths_, control.cancelled);
    const Space space = space_needed(p, s->paths_);
    const fs::space_info disk = fs::space(s->paths_.staging(), ec);
    if (!ec && (disk.available < space.required || disk.available - space.required < options.reserve_bytes))
      throw PackageError(AC_ERR_DISK_FULL, "disk_full: not enough space to import the package",
                         Json{{"requiredBytes", space.required}, {"freeBytes", disk.available}});
    const std::string id = random_id("st_");
    const fs::path dir = s->paths_.staging() / id;
    if (!fs::create_directory(dir, ec)) throw PackageError(AC_ERR_IO, "io_error: cannot create the staging area");
    s->id_ = id;
    s->dir_ = dir;
    need(s->lock_.acquire(dir / ".lock", "{}"));
    for (const auto& m : p.media)
      if (!m.xxh3.empty()) s->hashes_.push_back(m.xxh3);
    s->write_state({});  // from here on these stay in the store
    if (!fs::create_directory(dir / "media", ec)) throw PackageError(AC_ERR_IO, "io_error: cannot create the staging area");
  }
  s->package_bytes_ = p.bytes;
  s->header_ = p.header;
  s->lineage_ = p.lineage;
  s->copy_media(p, control);
  // Optional, so a damaged one is simply left out.
  if (!p.reader->read_small(kThumbnailEntry, kMaxThumbnailBytes, &s->thumbnail_).ok()) s->thumbnail_.clear();
  s->project_ = std::move(p.project);
  s->doc_ = std::move(p.doc);
  checkpoint("import.staged", s->dir_);
  return s;  // closes the package
}

StagedImport::~StagedImport() {
  if (dir_.empty()) return;
  lock_.release();
  remove_tree(dir_);  // what is left is found by the next clean-up
}

void StagedImport::write_state(const std::vector<std::string>& placed) {
  const Json j{{"hashes", hashes_}, {"placed", placed}, {"projectsDir", to_u8(fs::absolute(opt_.projects_dir))}};
  need(persist::write_file_durable(dir_ / "state.tmp", dump(j)));
  need(persist::rename_over(dir_ / "state.tmp", dir_ / "state.json"));
}

void StagedImport::copy_media(Package& p, const TaskControl& control) {
  uint64_t total = 0, before = 0;
  std::map<std::string, size_t> first;  // entry -> item that has it
  for (const auto& m : p.media) {
    Item item;
    static_cast<PackagedMedia&>(item) = m;
    media_.push_back(std::move(item));
  }
  // In the order of the file, which is what drives read fastest.
  std::vector<size_t> order;
  for (size_t i = 0; i < media_.size(); ++i) {
    Item& m = media_[i];
    if (m.entry.empty() || m.damaged || !first.emplace(m.entry, i).second) continue;
    if (!m.xxh3.empty() && !find_in_store(paths_, m.xxh3, m.bytes).empty()) continue;
    order.push_back(i);
    total += m.bytes;
  }
  std::sort(order.begin(), order.end(), [&](size_t a, size_t b) {
    return p.reader->find(media_[a].entry)->data_offset < p.reader->find(media_[b].entry)->data_offset;
  });
  for (const size_t i : order) {
    Item& m = media_[i];
    stop_if_cancelled(control);
    if (control.progress) control.progress("copy", before, total, m.entry);
    const fs::path file = dir_ / "media" / std::to_string(i);
    checkpoint("import.media", file);
    std::unique_ptr<FileSink> sink;
    need(FileSink::create_new(file, &sink));
    uint64_t at = 0, synced = 0;
    Digest digest;
    const IoStatus st = p.reader->copy_entry(
        m.entry,
        [&](const void* data, size_t n) {
          const IoStatus ws = sink->write_at(at, data, n);
          at += n;
          if (control.progress) control.progress("copy", before + at, total, m.entry);
          if (!ws.ok() || at - synced < kSyncEvery) return ws;
          synced = at;
          return sink->flush();
        },
        [&](uint64_t) { return !is_cancelled(control); }, &digest);
    if (st.code == AC_ERR_CORRUPT_FILE) {
      sink->close();
      std::error_code ec;
      fs::remove(file, ec);
      m.damaged = true;
    } else {
      need(st);
      need(sink->flush());
      sink->close();
      m.xxh3 = digest.xxh3;
      m.staged = file;
      copied_bytes_ += m.bytes;
    }
    before += m.bytes;
  }
  // Items that share an entry share what became of it.
  for (Item& m : media_) {
    const auto it = first.find(m.entry);
    if (m.entry.empty() || it == first.end()) continue;
    const Item& from = media_[it->second];
    m.damaged = from.damaged;
    m.xxh3 = from.xxh3;
    m.staged = from.staged;
  }
}

std::vector<MediaUse> StagedImport::damaged() const {
  std::vector<MediaUse> out;
  for (const Item& m : media_)
    if (m.damaged) out.push_back(m);
  return out;
}

// The project as it will be stored. files: entry -> file in the store.
Json StagedImport::packed_project(const std::map<std::string, fs::path>& files) {
  Json j = project_;
  strip_font_paths(&j);
  j["id"] = opt_.project_id;
  j["lineageId"] = lineage_;
  std::string name = project_name(opt_.name.empty() ? string_at(j, "name") : opt_.name);
  if (name.empty()) name = project_name(to_u8(opt_.file.stem()));
  j["name"] = name.empty() ? "Autocut" : name;
  const Json writer = header_.value("writer", Json());
  j["importedFrom"] = Json{{"packageCreatedAt", string_at(header_, "createdAt")},
                           {"writerPlatform", string_at(writer, "platform")},
                           {"kind", "full"},
                           {"importedAt", persist::now_iso8601_utc()}};
  const fs::path dir = opt_.projects_dir / u8_path(opt_.project_id);
  for (size_t i = 0; i < media_.size(); ++i) {
    const auto it = files.find(media_[i].entry);
    if (it == files.end()) {
      const std::string shown = store_file_name(media_[i].name.empty() ? media_[i].id : media_[i].name);
      set_locator(&j["media"][i], nullptr, shown);
    } else {
      set_locator(&j["media"][i], persist::relative_locator(it->second, dir), to_u8(it->second));
    }
  }
  return j;
}

Json StagedImport::finish(const Cancelled& cancelled) {
  std::error_code ec;
  const fs::path staged_project = dir_ / "project", target = opt_.projects_dir / u8_path(opt_.project_id);
  StoreLock guard(paths_, cancelled);
  checkpoint("import.finish", dir_);

  std::vector<std::string> fresh;
  for (const Item& m : media_)
    if (!m.staged.empty() && find_in_store(paths_, m.xxh3, m.bytes).empty() &&
        std::find(fresh.begin(), fresh.end(), m.xxh3) == fresh.end())
      fresh.push_back(m.xxh3);
  write_state(fresh);

  struct Move {
    fs::path from, to;
  };
  std::vector<Move> moved;
  std::map<std::string, fs::path> files;
  model::Document doc;
  Json reused = Json::array();
  try {
    for (const Item& m : media_) {
      if (m.entry.empty() || m.damaged) continue;
      fs::path stored = find_in_store(paths_, m.xxh3, m.bytes);
      if (stored.empty()) {
        if (m.staged.empty()) throw PackageError(AC_ERR_IO, "io_error: a file of the media store is gone");
        const fs::path dir = paths_.store() / m.xxh3;
        fs::create_directory(dir, ec);
        if (is_link(dir) || !fs::is_directory(dir, ec))
          throw PackageError(AC_ERR_IO, "io_error: cannot create '" + to_u8(dir) + "'");
        stored = free_name(dir / u8_path(store_file_name(m.name)), [](const fs::path& p) {
          std::error_code e;
          return fs::exists(fs::symlink_status(p, e));
        });
        need(move_into_place(m.staged, stored));
        moved.push_back({m.staged, stored});
        persist::sync_directory(dir);
      } else if (m.staged.empty()) {
        reused.push_back(m.id);
      }
      files[m.entry] = stored;
    }
    persist::sync_directory(paths_.store());
    checkpoint("import.placed", paths_.store());

    const Json project = packed_project(files);
    model::UiState ui;
    std::string why;
    const ac_result rc = persist::decode_project(project, persist::default_migrations(), &doc, &ui, nullptr, &why);
    if (rc != AC_OK) throw PackageError(rc, "project_damaged: " + why);
    fs::remove_all(staged_project, ec);
    fs::create_directory(staged_project, ec);
    need(persist::write_file_durable(staged_project / persist::kProjectFile, dump(project)));
    need(persist::write_file_durable(staged_project / persist::kSummaryFile, dump(persist::make_summary(doc))));
    if (!thumbnail_.empty()) need(persist::write_file_durable(staged_project / "thumbnail.jpg", thumbnail_));
    persist::sync_directory(staged_project);
    checkpoint("import.publish", staged_project);
    need(move_into_place(staged_project, target));
  } catch (...) {
    for (const Move& m : moved) {
      move_into_place(m.to, m.from);
      remove_one(m.to.parent_path());  // when empty
    }
    throw;
  }
  persist::sync_directory(opt_.projects_dir);
  checkpoint("import.done", target);

  doc_ = std::move(doc);
  std::vector<MediaUse> missing;
  for (const Item& m : media_)
    if (m.damaged || (m.entry.empty() && m.used)) missing.push_back(m);
  return Json{{"state", "done"},
              {"projectDir", to_u8(target)},
              {"projectId", opt_.project_id},
              {"name", doc_.name},
              {"importedBytes", copied_bytes_},
              {"reusedMedia", reused},
              {"missingMedia", to_json(missing)},
              {"warnings", Json::array()},
              {"creatorConflicts", Json::array()},
              {"unsupportedFeatures", features_of(header_)},
              {"packageBytes", package_bytes_},
              {"packageReleased", true}};
}

}  // namespace ac::package
