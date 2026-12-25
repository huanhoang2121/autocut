#include "package/media_store.h"

#include <algorithm>
#include <cctype>
#include <chrono>
#include <mutex>
#include <random>
#include <system_error>
#include <thread>

#include "package/byte_io.h"
#include "package/package_reader.h"
#include "package/package_writer.h"
#include "persist/project_store.h"
#include "text/unicode.h"

#if defined(_WIN32)
#include <windows.h>
#else
#include <sys/stat.h>
#endif

namespace ac::package {

using persist::to_u8;
using persist::u8_path;

namespace {

constexpr const char* kLock = ".lock";
constexpr const char* kState = "state.json";
constexpr const char* kJournal = "package-jobs.json";
constexpr size_t kMaxNameBytes = 100;  // the store path must stay below 260 characters on Windows

void make_dirs(const fs::path& dir) {
  std::error_code ec;
  fs::create_directories(dir, ec);
  if (ec && !fs::is_directory(dir))
    throw PackageError(AC_ERR_IO, "io_error: cannot create '" + to_u8(dir) + "': " + persist::error_text(ec.value()));
}

bool is_own_id(const std::string& s, const std::string& prefix) {
  return s.size() == prefix.size() + 16 && s.compare(0, prefix.size(), prefix) == 0 &&
         s.find_first_not_of("0123456789abcdef", prefix.size()) == std::string::npos;
}

// The folder of a hash when it really is a folder inside the store.
bool hash_dir(const StorePaths& paths, const std::string& hash, fs::path* out) {
  if (!is_hash(hash)) return false;
  const fs::path dir = paths.store() / hash;
  std::error_code ec;
  if (is_link(dir) || !fs::is_directory(dir, ec)) return false;
  *out = dir;
  return true;
}

std::vector<fs::path> files_in(const fs::path& dir) {
  std::vector<fs::path> out;
  std::error_code ec;
  for (fs::directory_iterator it(dir, ec), end; !ec && it != end; it.increment(ec)) {
    std::error_code sec;
    if (!is_link(it->path()) && fs::is_regular_file(it->symlink_status(sec))) out.push_back(it->path());
  }
  return out;
}

// Hash when `file` is a stored media file, however its path is written.
std::string hash_of_stored(const StorePaths& paths, const fs::path& file) {
  const fs::path p = file.lexically_normal();
  std::string hash = to_u8(p.parent_path().filename());
  std::transform(hash.begin(), hash.end(), hash.begin(), [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
  fs::path dir;
  std::error_code ec;
  if (!hash_dir(paths, hash, &dir) || !fs::equivalent(p.parent_path(), dir, ec) || ec) return {};
  if (is_link(p) || !fs::is_regular_file(p, ec)) return {};
  return hash;
}

enum class Read { Missing, Unreadable, Broken, Ok };

// One copy of a project file. Broken = read, but not a project this engine knows.
Read read_copy(const fs::path& file, std::string* text, Json* json) {
  IoStatus st;
  for (int i = 0; i < 4; ++i) {  // an autosave may be replacing it right now
    if (i > 0) std::this_thread::sleep_for(std::chrono::milliseconds(30));
    st = persist::read_file(file, text);
    if (st.ok() || st.code == AC_ERR_NOT_FOUND) break;
  }
  if (st.code == AC_ERR_NOT_FOUND) return Read::Missing;
  if (!st.ok()) return Read::Unreadable;
  std::string why;
  if (!parse_json(*text, json, &why)) return Read::Broken;
  model::Document doc;
  model::UiState ui;
  return persist::decode_project(*json, persist::default_migrations(), &doc, &ui, nullptr, &why) == AC_OK ? Read::Ok
                                                                                                         : Read::Broken;
}

struct Copies {
  bool is_project = false;  // has any project file
  bool readable = true;
  std::vector<Json> good;   // main first
  std::set<std::string> hashes;
};

Copies read_copies(const fs::path& dir, int tries = 4) {
  Copies c;
  bool main_ok = true, main_there = false;
  for (const char* name : {persist::kProjectFile, persist::kTempFile, persist::kBackupFile}) {
    std::string text;
    Json j;
    const Read r = read_copy(dir / name, &text, &j);
    if (r == Read::Missing) continue;
    c.is_project = true;
    if (std::string(name) == persist::kProjectFile) main_there = true;
    if (r == Read::Unreadable) c.readable = false;
    if (r == Read::Broken && std::string(name) == persist::kProjectFile) main_ok = false;
    collect_hashes(text, &c.hashes);
    if (r == Read::Ok) c.good.push_back(std::move(j));
  }
  if (c.is_project && !main_there && tries > 1) {
    // Looked at while it was being saved: the new content may be under any of
    // the names, or have changed places between two looks.
    std::this_thread::sleep_for(std::chrono::milliseconds(30));
    return read_copies(dir, tries - 1);
  }
  if (c.is_project && (!main_ok || c.good.empty())) c.readable = false;
  return c;
}

Json read_json_file(const fs::path& p, bool* missing) {
  std::string text, why;
  const IoStatus st = persist::read_file(p, &text);
  *missing = st.code == AC_ERR_NOT_FOUND;
  Json j;
  if (!st.ok() || !parse_json(text, &j, &why)) return Json();
  return j;
}

Json read_journal(const StorePaths& paths) {
  bool missing = false;
  Json j = read_json_file(paths.jobs() / kJournal, &missing);
  if (!j.is_object() || !j.contains("parts") || !j["parts"].is_array()) j = Json{{"parts", Json::array()}};
  Json kept = Json::array();
  for (const auto& e : j["parts"])
    if (e.is_object() && e.contains("id") && e["id"].is_string() && is_own_id(e["id"].get<std::string>(), "x_") &&
        e.contains("path") && e["path"].is_string())
      kept.push_back(e);
  j["parts"] = std::move(kept);
  return j;
}

void write_journal(const StorePaths& paths, const Json& j) {
  const fs::path tmp = paths.jobs() / (std::string(kJournal) + ".tmp");
  IoStatus st = persist::write_file_durable(tmp, j.dump(1, ' ', false, Json::error_handler_t::replace));
  if (st.ok()) st = persist::rename_over(tmp, paths.jobs() / kJournal);
  if (!st.ok()) throw PackageError(st);
}

std::mutex g_checkpoint_m;
Checkpoint g_checkpoint;

}  // namespace

StoreLock::StoreLock(const StorePaths& paths, const Cancelled& cancelled) {
  make_dirs(paths.jobs());
  const auto deadline = std::chrono::steady_clock::now() + std::chrono::seconds(30);
  for (;;) {
    const IoStatus st = lock_.acquire(paths.jobs() / "package.lock", "{}");
    if (st.ok()) return;
    if (st.code != AC_ERR_PROJECT_LOCKED) throw PackageError(st);
    if (cancelled && cancelled()) throw PackageError(AC_ERR_CANCELLED, "cancelled");
    if (std::chrono::steady_clock::now() > deadline)
      throw PackageError(AC_ERR_BUSY, "store_busy: another package or delete operation is running");
    std::this_thread::sleep_for(std::chrono::milliseconds(10));
  }
}

bool is_hash(const std::string& s) {
  return s.size() == 32 && s.find_first_not_of("0123456789abcdef") == std::string::npos;
}

bool is_link(const fs::path& p) {
#if defined(_WIN32)
  // std::filesystem does not count junctions as symbolic links.
  const DWORD a = GetFileAttributesW(p.c_str());
  if (a == INVALID_FILE_ATTRIBUTES || (a & FILE_ATTRIBUTE_REPARSE_POINT) == 0) return false;
  WIN32_FIND_DATAW d;
  const HANDLE h = FindFirstFileW(p.c_str(), &d);
  if (h == INVALID_HANDLE_VALUE) return true;
  FindClose(h);
  return IsReparseTagNameSurrogate(d.dwReserved0) != 0;  // not: files kept in the cloud
#else
  std::error_code ec;
  return fs::is_symlink(fs::symlink_status(p, ec));
#endif
}

std::string random_id(const char* prefix) {
  static constexpr char kHex[] = "0123456789abcdef";
  std::random_device rd;
  std::string id = prefix;
  for (int k = 0; k < 2; ++k) {
    uint32_t v = rd();
    for (int i = 0; i < 8; ++i, v >>= 4) id += kHex[v & 15];
  }
  return id;
}

std::string store_file_name(const std::string& original) {
  const size_t slash = original.find_last_of("/\\");
  const std::string name = text::nfc(slash == std::string::npos ? original : original.substr(slash + 1));
  std::string stem = name, ext;
  const size_t dot = name.rfind('.');
  if (dot != std::string::npos && dot > 0 && name.size() - dot >= 2 && name.size() - dot <= 11 &&
      std::all_of(name.begin() + static_cast<std::ptrdiff_t>(dot) + 1, name.end(),
                  [](unsigned char c) { return c < 0x80 && std::isalnum(c) != 0; })) {
    stem = name.substr(0, dot);
    ext = name.substr(dot);
  }
  size_t cut = std::min(stem.size(), kMaxNameBytes - ext.size());
  while (cut > 0 && cut < stem.size() && (static_cast<unsigned char>(stem[cut]) & 0xC0) == 0x80) --cut;
  return sanitize_file_stem(stem.substr(0, cut)) + ext;
}

IoStatus move_into_place(const fs::path& from, const fs::path& to) {
  IoStatus st;
  for (int i = 0; i < 20; ++i) {
    if (i > 0) std::this_thread::sleep_for(std::chrono::milliseconds(50));
    st = rename_no_replace(from, to);
    if (st.code != AC_ERR_IO) break;  // done, or `to` exists
  }
  return st;
}

bool remove_tree(const fs::path& dir) {
  std::error_code ec;
  for (int i = 0; i < 20; ++i) {
    if (i > 0) std::this_thread::sleep_for(std::chrono::milliseconds(50));
    fs::remove_all(dir, ec);
    if (!ec) return true;
  }
  return false;
}

bool remove_one(const fs::path& path) {
  std::error_code ec;
  for (int i = 0; i < 10; ++i) {
    if (i > 0) std::this_thread::sleep_for(std::chrono::milliseconds(50));
    fs::remove(path, ec);
    if (!ec) return true;
  }
  return false;
}

bool same_volume(const fs::path& a, const fs::path& b) {
#if defined(_WIN32)
  const auto serial = [](const fs::path& p, DWORD* out) {
    const HANDLE h = CreateFileW(p.c_str(), 0, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, nullptr,
                                 OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, nullptr);
    if (h == INVALID_HANDLE_VALUE) return false;
    BY_HANDLE_FILE_INFORMATION info;
    const bool ok = GetFileInformationByHandle(h, &info) != 0;
    CloseHandle(h);
    *out = info.dwVolumeSerialNumber;
    return ok;
  };
  DWORD x = 0, y = 0;
  return serial(a, &x) && serial(b, &y) && x == y;
#else
  struct stat x {}, y {};
  return ::stat(a.c_str(), &x) == 0 && ::stat(b.c_str(), &y) == 0 && x.st_dev == y.st_dev;
#endif
}

// --- the store ------------------------------------------------------------------
fs::path find_in_store(const StorePaths& paths, const std::string& hash, uint64_t bytes) {
  fs::path dir;
  if (!hash_dir(paths, hash, &dir)) return {};
  for (const fs::path& f : files_in(dir)) {
    std::error_code ec;
    if (fs::file_size(f, ec) == bytes && !ec) return f;
  }
  return {};
}

uint64_t stored_bytes(const StorePaths& paths, const std::string& hash) {
  fs::path dir;
  uint64_t sum = 0;
  if (!hash_dir(paths, hash, &dir)) return 0;
  for (const fs::path& f : files_in(dir)) {
    std::error_code ec;
    const uint64_t n = fs::file_size(f, ec);
    if (!ec) sum += n;
  }
  return sum;
}

bool remove_from_store(const StorePaths& paths, const std::string& hash) {
  fs::path dir;
  if (!hash_dir(paths, hash, &dir)) return false;
  for (const fs::path& f : files_in(dir))
    if (!remove_one(f)) return false;
  return remove_one(dir);  // fails when anything is left in it
}

// --- references -------------------------------------------------------------------
void collect_hashes(const std::string& text, std::set<std::string>* out) {
  const auto separator = [](char c) { return c == '/' || c == '\\'; };
  size_t run = 0;  // hex digits just before i
  for (size_t i = 0; i <= text.size(); ++i) {
    const char c = i < text.size() ? text[i] : '\0';
    if (std::isxdigit(static_cast<unsigned char>(c)) != 0) {
      ++run;
      continue;
    }
    if (run == 32 && separator(c) && i > 32 && separator(text[i - 33])) {
      std::string h = text.substr(i - 32, 32);
      std::transform(h.begin(), h.end(), h.begin(), [](unsigned char x) { return static_cast<char>(std::tolower(x)); });
      out->insert(std::move(h));
    }
    run = 0;
  }
}

References find_references(const StorePaths& paths, const std::vector<fs::path>& roots, const fs::path& skip,
                           const std::string& skip_staging) {
  References r;
  const auto give_up = [&](const fs::path& p) {
    if (r.complete) r.why = to_u8(p);
    r.complete = false;
  };
  std::vector<fs::path> seen;
  for (const fs::path& root : roots) {
    std::error_code ec;
    if (root.empty() || !fs::exists(root, ec)) {
      if (ec) give_up(root);
      continue;
    }
    if (std::any_of(seen.begin(), seen.end(), [&](const fs::path& s) {
          std::error_code e;
          return fs::equivalent(s, root, e);
        }))
      continue;
    seen.push_back(root);
    fs::directory_iterator it(root, ec), end;
    for (; !ec && it != end; it.increment(ec)) {
      std::error_code e;
      const bool dir = fs::is_directory(it->path(), e);
      if (e && e != std::errc::no_such_file_or_directory) give_up(it->path());
      if (!dir || (!skip.empty() && fs::equivalent(it->path(), skip, e))) continue;
      const Copies c = read_copies(it->path());
      r.hashes.insert(c.hashes.begin(), c.hashes.end());
      if (!c.readable) give_up(it->path());
    }
    if (ec) give_up(root);
  }
  std::error_code ec;
  if (fs::exists(paths.staging(), ec)) {
    fs::directory_iterator it(paths.staging(), ec), end;
    for (; !ec && it != end; it.increment(ec)) {
      if (!skip_staging.empty() && to_u8(it->path().filename()) == skip_staging) continue;
      bool missing = false;
      const Json j = read_json_file(it->path() / kState, &missing);
      if (missing) continue;  // it relies on nothing yet
      if (!j.is_object() || !j.contains("hashes") || !j["hashes"].is_array()) {
        give_up(it->path());
        continue;
      }
      for (const auto& h : j["hashes"])
        if (h.is_string()) r.hashes.insert(h.get<std::string>());
    }
  }
  if (ec) give_up(paths.staging());
  return r;
}

OwnedResult owned_media(const StorePaths& paths, const fs::path& dir, const std::set<std::string>& in_use) {
  OwnedResult out;
  const Copies own = read_copies(dir);
  if (!own.readable || is_link(dir)) {  // behind a link the project itself stays
    out.complete = false;
    out.why = to_u8(dir);
    return out;
  }
  std::set<std::string> found;
  for (const Json& j : own.good) {
    if (!j.contains("media") || !j["media"].is_array()) continue;
    for (const auto& m : j["media"]) {
      if (!m.is_object() || !m.contains("locator") || !m["locator"].is_object()) continue;
      const Json rel = m["locator"].value("relative", Json()), abs = m["locator"].value("absolute", Json());
      for (const fs::path& p : {rel.is_string() ? dir / u8_path(rel.get<std::string>()) : fs::path(),
                                abs.is_string() ? u8_path(abs.get<std::string>()) : fs::path()}) {
        if (p.empty()) continue;
        const std::string hash = hash_of_stored(paths, p);
        if (hash.empty() || !found.insert(hash).second) continue;
        const Json id = m.value("id", Json());
        out.items.push_back({id.is_string() ? id.get<std::string>() : std::string(), to_u8(p.filename()), hash,
                             stored_bytes(paths, hash)});
      }
    }
  }
  if (out.items.empty()) return out;  // nothing to delete: the others do not matter
  fs::path parent = dir.lexically_normal();
  if (!parent.has_filename()) parent = parent.parent_path();
  parent = parent.parent_path();
  if (parent.empty()) parent = ".";
  References refs = find_references(paths, {parent, paths.app_data / "projects"}, dir);
  if (!refs.complete) {
    out.items.clear();
    out.complete = false;
    out.why = refs.why;
    return out;
  }
  out.items.erase(std::remove_if(out.items.begin(), out.items.end(),
                                 [&](const OwnedMedia& m) { return refs.hashes.count(m.hash) != 0 || in_use.count(m.hash) != 0; }),
                  out.items.end());
  return out;
}

// --- journal -----------------------------------------------------------------------
void PartJob::begin(const fs::path& part) {
  make_dirs(paths_.jobs());
  const std::string id = random_id("x_"), path = to_u8(part);
  const IoStatus st = lock_.acquire(paths_.jobs() / (id + ".lock"), "{}");
  if (!st.ok()) throw PackageError(st);
  id_ = id;
  Json j = read_journal(paths_);
  Json kept = Json::array();
  for (const auto& e : j["parts"])
    if (e["path"] != path) kept.push_back(e);  // an older one of the same name is done with
  kept.push_back(Json{{"id", id_}, {"path", path}});
  j["parts"] = std::move(kept);
  write_journal(paths_, j);
}

PartJob::~PartJob() {
  if (id_.empty()) return;
  try {
    StoreLock guard(paths_);
    Json j = read_journal(paths_);
    Json kept = Json::array();
    std::error_code ec;
    for (const auto& e : j["parts"])  // a .part that could not be deleted stays noted
      if (e["id"] != id_ || fs::exists(u8_path(e["path"].get<std::string>()), ec)) kept.push_back(e);
    j["parts"] = std::move(kept);
    write_journal(paths_, j);
  } catch (const std::exception&) {
    // The next clean-up finds the entry, and no file.
  }
  lock_.release();
  std::error_code ec;
  fs::remove(paths_.jobs() / (id_ + ".lock"), ec);
}

void clean_up(const StorePaths& paths, const std::function<void(const std::string&)>& log) {
  std::error_code ec;
  if (!fs::exists(paths.staging(), ec) && !fs::exists(paths.jobs() / kJournal, ec)) return;
  std::vector<fs::path> dead;
  {
    StoreLock guard(paths);
    for (fs::directory_iterator it(paths.staging(), ec), end; !ec && it != end; it.increment(ec)) {
      const std::string id = to_u8(it->path().filename());
      std::error_code e;
      if (!is_own_id(id, "st_") || is_link(it->path()) || !fs::is_directory(it->path(), e)) continue;
      persist::FileLock owner;
      if (!owner.acquire(it->path() / kLock, "{}").ok()) continue;  // still at work
      bool missing = false;
      const Json j = read_json_file(it->path() / kState, &missing);
      const Json placed = j.is_object() ? j.value("placed", Json()) : Json();
      if (!placed.is_array() || placed.empty()) {
        dead.push_back(it->path());
        continue;
      }
      const Json dir = j.value("projectsDir", Json());
      const References refs =
          find_references(paths, {dir.is_string() ? u8_path(dir.get<std::string>()) : fs::path(), paths.app_data / "projects"},
                          fs::path(), id);
      if (!refs.complete) {  // keep the note of what was placed for the next time
        dead.push_back(it->path() / "media");
        continue;
      }
      dead.push_back(it->path());
      for (const auto& h : placed)
        if (h.is_string() && refs.hashes.count(h.get<std::string>()) == 0) remove_from_store(paths, h.get<std::string>());
    }
    Json j = read_journal(paths);
    Json kept = Json::array();
    for (const auto& e : j["parts"]) {
      const fs::path lock = paths.jobs() / (e["id"].get<std::string>() + ".lock");
      {
        persist::FileLock owner;
        if (!owner.acquire(lock, "{}").ok()) {
          kept.push_back(e);
          continue;
        }
      }
      fs::remove(lock, ec);
      const fs::path part = u8_path(e["path"].get<std::string>());
      if (!fs::exists(part.parent_path(), ec)) {  // e.g. a drive that is not plugged in
        kept.push_back(e);
        continue;
      }
      if (part.extension() != ".part" || is_link(part) || !fs::is_regular_file(part, ec)) continue;
      fs::remove(part, ec);
      if (ec) kept.push_back(e);  // e.g. the drive is read-only now
      if (log) log("removed an unfinished package: " + to_u8(part));
    }
    for (const fs::path& d : dead)
      if (remove_tree(d) && log) log("removed an unfinished import: " + to_u8(d));
    if (kept != j["parts"]) {
      j["parts"] = std::move(kept);
      write_journal(paths, j);
    }
  }
}

// --- tests -------------------------------------------------------------------------
void set_checkpoint_for_test(Checkpoint fn) {
  std::lock_guard<std::mutex> lock(g_checkpoint_m);
  g_checkpoint = std::move(fn);
}

void checkpoint(const char* step, const fs::path& path) {
  Checkpoint fn;
  {
    std::lock_guard<std::mutex> lock(g_checkpoint_m);
    fn = g_checkpoint;
  }
  if (!fn) return;
  const IoStatus st = fn(step, path);
  if (!st.ok()) throw PackageError(st);
}

}  // namespace ac::package
