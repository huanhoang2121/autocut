#include "text/font.h"

#include <algorithm>
#include <cctype>
#include <cmath>
#include <cstdlib>
#include <filesystem>
#include <sstream>

#include <hb-ot.h>
#include <hb.h>

#if defined(_WIN32)
#include <windows.h>
#else
#include <dlfcn.h>
#endif

#include "text/unicode.h"

namespace fs = std::filesystem;

namespace ac::text {

namespace {

std::string lower(std::string s) {
  for (char& c : s) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
  return s;
}

fs::path u8(const std::string& s) { return fs::u8path(s); }

std::string name_of(hb_face_t* face, hb_ot_name_id_t id) {
  static hb_language_t en = hb_language_from_string("en", -1);
  unsigned int len = hb_ot_name_get_utf8(face, id, en, nullptr, nullptr);
  if (len == 0) len = hb_ot_name_get_utf8(face, id, HB_LANGUAGE_INVALID, nullptr, nullptr);
  if (len == 0) return {};
  std::string s(len + 1, '\0');
  unsigned int size = len + 1;
  if (hb_ot_name_get_utf8(face, id, en, &size, s.data()) == 0) {
    size = len + 1;
    hb_ot_name_get_utf8(face, id, HB_LANGUAGE_INVALID, &size, s.data());
  }
  s.resize(size);
  return s;
}

bool is_font_ext(const fs::path& p) {
  const std::string e = lower(p.extension().u8string());
  return e == ".ttf" || e == ".otf" || e == ".ttc" || e == ".otc";
}

// Windows lists condensed faces under the typographic family of the normal
// width (Arial Narrow = "Arial" + style "Narrow Bold"). Returns the width part
// of the style name ("Narrow", "Semi Condensed", ""), so such faces become a
// family of their own.
std::string width_words(const std::string& style) {
  std::istringstream in(style);
  std::string word, prev;
  while (in >> word) {
    const std::string w = lower(word);
    for (const char* k : {"narrow", "condensed", "compressed", "expanded", "extended"}) {
      if (w.find(k) == std::string::npos) continue;
      const std::string p = lower(prev);
      const bool degree = p == "semi" || p == "extra" || p == "ultra";
      return degree ? prev + " " + word : word;
    }
    prev = word;
  }
  return {};
}

}  // namespace

bool FaceInfo::variable_weight(float* lo, float* hi) const {
  for (const auto& a : axes) {
    if (a.tag == "wght") {
      *lo = a.min;
      *hi = a.max;
      return true;
    }
  }
  return false;
}

float FaceInfo::weight_distance(int w) const {
  float lo = 0, hi = 0;
  if (variable_weight(&lo, &hi)) {
    const float fw = static_cast<float>(w);
    return fw < lo ? lo - fw : fw > hi ? fw - hi : 0.0f;
  }
  return std::fabs(static_cast<float>(weight - w));
}

std::vector<FaceInfo> read_font_file(const std::string& path, const std::string& source) {
  std::vector<FaceInfo> out;
  hb_blob_t* blob = hb_blob_create_from_file_or_fail(path.c_str());
  if (blob == nullptr) return out;
  const unsigned int count = hb_face_count(blob);
  for (unsigned int i = 0; i < count; ++i) {
    hb_face_t* face = hb_face_create(blob, i);
    if (hb_face_get_glyph_count(face) == 0) {
      hb_face_destroy(face);
      continue;
    }
    FaceInfo fi;
    fi.path = path;
    fi.face_index = i;
    fi.source = source;
    fi.family = name_of(face, HB_OT_NAME_ID_TYPOGRAPHIC_FAMILY);
    if (fi.family.empty()) fi.family = name_of(face, HB_OT_NAME_ID_FONT_FAMILY);
    fi.style = name_of(face, HB_OT_NAME_ID_TYPOGRAPHIC_SUBFAMILY);
    if (fi.style.empty()) fi.style = name_of(face, HB_OT_NAME_ID_FONT_SUBFAMILY);
    if (source == "system") {
      const std::string width = width_words(fi.style);
      if (!width.empty() && lower(fi.family).find(lower(width)) == std::string::npos) fi.family += " " + width;
    }
    fi.postscript_name = name_of(face, HB_OT_NAME_ID_POSTSCRIPT_NAME);
    hb_font_t* font = hb_font_create(face);
    fi.weight = static_cast<int>(std::lround(hb_style_get_value(font, HB_STYLE_TAG_WEIGHT)));
    fi.italic = hb_style_get_value(font, HB_STYLE_TAG_ITALIC) > 0.5f;
    const unsigned int naxes = hb_ot_var_get_axis_count(face);
    if (naxes > 0) {
      std::vector<hb_ot_var_axis_info_t> infos(naxes);
      unsigned int n = naxes;
      hb_ot_var_get_axis_infos(face, 0, &n, infos.data());
      for (unsigned int k = 0; k < n; ++k) {
        char tag[5] = {0};
        hb_tag_to_string(infos[k].tag, tag);
        fi.axes.push_back({tag, infos[k].min_value, infos[k].default_value, infos[k].max_value});
      }
    }
    bool viet = true;
    for (uint32_t cp : vietnamese_letters()) {
      hb_codepoint_t g = 0;
      if (!hb_font_get_nominal_glyph(font, cp, &g)) {
        viet = false;
        break;
      }
    }
    fi.supports_vietnamese = viet;
    hb_font_destroy(font);
    hb_face_destroy(face);
    if (!fi.family.empty()) out.push_back(std::move(fi));
  }
  hb_blob_destroy(blob);
  return out;
}

// --- FontRef -----------------------------------------------------------------

FontRef FontRef::from_json(const Json& j, const FontRef& d) {
  FontRef r = d;
  if (!j.is_object()) return r;
  auto str = [&](const char* k, const std::string& def) {
    const auto it = j.find(k);
    return it != j.end() && it->is_string() ? it->get<std::string>() : def;
  };
  r.family = str("family", d.family);
  if (j.contains("weight") && j["weight"].is_number()) r.weight = std::clamp(j["weight"].get<int>(), 1, 1000);
  if (j.contains("italic") && j["italic"].is_boolean()) r.italic = j["italic"].get<bool>();
  if (lower(r.family) != lower(d.family)) r.opsz = 0;  // the preset's optical size belongs to its font
  if (j.contains("opsz") && j["opsz"].is_number()) r.opsz = std::clamp(j["opsz"].get<float>(), 0.0f, 1000.0f);
  r.source = str("source", d.source);
  if (r.source != "system") r.source = "bundled";
  r.path = r.source == "system" ? str("path", "") : "";
  r.postscript_name = r.source == "system" ? str("postscriptName", "") : "";
  r.face_index = 0;
  if (r.source == "system" && j.contains("faceIndex") && j["faceIndex"].is_number_unsigned())
    r.face_index = j["faceIndex"].get<uint32_t>();
  return r;
}

Json FontRef::to_json() const {
  Json j{{"family", family}, {"weight", weight}, {"italic", italic}, {"source", source}};
  if (opsz > 0) j["opsz"] = opsz;
  if (source == "system") {
    j["path"] = path;
    j["faceIndex"] = face_index;
    j["postscriptName"] = postscript_name;
  }
  return j;
}

// --- FontInstance ----------------------------------------------------------------

FontInstance::~FontInstance() {
  if (font_ != nullptr) hb_font_destroy(font_);
  if (hbface_ != nullptr) hb_face_destroy(hbface_);
  if (blob_ != nullptr) hb_blob_destroy(blob_);
}

std::shared_ptr<const FontInstance> FontInstance::create(const FaceInfo& face, int weight, std::string* message,
                                                         float opsz) {
  std::shared_ptr<FontInstance> f(new FontInstance());
  f->face_ = face;
  f->blob_ = hb_blob_create_from_file_or_fail(face.path.c_str());
  if (f->blob_ == nullptr) {
    if (message != nullptr) *message = "cannot read font file " + face.path;
    return nullptr;
  }
  f->hbface_ = hb_face_create(f->blob_, face.face_index);
  if (hb_face_get_glyph_count(f->hbface_) == 0) {
    if (message != nullptr) *message = "not a font: " + face.path;
    return nullptr;
  }
  f->upem_ = static_cast<int>(hb_face_get_upem(f->hbface_));
  f->font_ = hb_font_create(f->hbface_);
  hb_font_set_scale(f->font_, f->upem_, f->upem_);  // positions in font units
  std::vector<hb_variation_t> vars;
  float lo = 0, hi = 0;
  if (face.variable_weight(&lo, &hi)) {
    const float w = std::clamp(static_cast<float>(weight), lo, hi);
    vars.push_back({HB_TAG('w', 'g', 'h', 't'), w});
    f->weight_ = static_cast<int>(std::lround(w));
  } else {
    f->weight_ = face.weight;  // static face: no synthetic bold
  }
  if (opsz > 0) {
    for (const auto& a : face.axes) {
      if (a.tag == "opsz") vars.push_back({HB_TAG('o', 'p', 's', 'z'), std::clamp(opsz, a.min, a.max)});
    }
  }
  if (!vars.empty()) hb_font_set_variations(f->font_, vars.data(), static_cast<unsigned int>(vars.size()));
  hb_font_make_immutable(f->font_);
  return f;
}

bool FontInstance::has_codepoint(uint32_t cp) const {
  hb_codepoint_t g = 0;
  return hb_font_get_nominal_glyph(font_, cp, &g) != 0;
}

namespace {

struct DrawCtx {
  PathSet* path;
  float scale;  // font units -> px
  float x, y;
};

void d_move(hb_draw_funcs_t*, void* data, hb_draw_state_t*, float x, float y, void*) {
  auto* c = static_cast<DrawCtx*>(data);
  c->path->move_to(c->x + x * c->scale, c->y - y * c->scale);
}
void d_line(hb_draw_funcs_t*, void* data, hb_draw_state_t*, float x, float y, void*) {
  auto* c = static_cast<DrawCtx*>(data);
  c->path->line_to(c->x + x * c->scale, c->y - y * c->scale);
}
void d_quad(hb_draw_funcs_t*, void* data, hb_draw_state_t*, float cx, float cy, float x, float y, void*) {
  auto* c = static_cast<DrawCtx*>(data);
  c->path->quad_to(c->x + cx * c->scale, c->y - cy * c->scale, c->x + x * c->scale, c->y - y * c->scale);
}
void d_cubic(hb_draw_funcs_t*, void* data, hb_draw_state_t*, float c1x, float c1y, float c2x, float c2y, float x,
             float y, void*) {
  auto* c = static_cast<DrawCtx*>(data);
  c->path->cubic_to(c->x + c1x * c->scale, c->y - c1y * c->scale, c->x + c2x * c->scale, c->y - c2y * c->scale,
                    c->x + x * c->scale, c->y - y * c->scale);
}
void d_close(hb_draw_funcs_t*, void* data, hb_draw_state_t*, void*) { static_cast<DrawCtx*>(data)->path->close(); }

hb_draw_funcs_t* draw_funcs() {
  static hb_draw_funcs_t* funcs = [] {
    hb_draw_funcs_t* f = hb_draw_funcs_create();
    hb_draw_funcs_set_move_to_func(f, d_move, nullptr, nullptr);
    hb_draw_funcs_set_line_to_func(f, d_line, nullptr, nullptr);
    hb_draw_funcs_set_quadratic_to_func(f, d_quad, nullptr, nullptr);
    hb_draw_funcs_set_cubic_to_func(f, d_cubic, nullptr, nullptr);
    hb_draw_funcs_set_close_path_func(f, d_close, nullptr, nullptr);
    hb_draw_funcs_make_immutable(f);
    return f;
  }();
  return funcs;
}

}  // namespace

void FontInstance::glyph_outline(uint32_t glyph, float size_px, float x, float y, PathSet* out) const {
  DrawCtx ctx{out, size_px / static_cast<float>(upem_), x, y};
  hb_font_draw_glyph(font_, glyph, draw_funcs(), &ctx);
  out->close();
}

// --- FontLibrary ----------------------------------------------------------------

FontLibrary::FontLibrary(std::string resources_dir) : resources_dir_(std::move(resources_dir)) {}

std::vector<FaceInfo> FontLibrary::read_file(const std::string& path, const std::string& source) {
  std::error_code ec;
  const auto size = fs::file_size(u8(path), ec);
  if (ec) return {};
  const auto time = fs::last_write_time(u8(path), ec);
  if (ec) return {};
  const std::string key = source + "|" + path;
  {
    std::lock_guard<std::mutex> lock(files_mu_);
    const auto it = files_.find(key);
    if (it != files_.end() && it->second.size == size && it->second.time == time) return it->second.faces;
  }
  auto faces = read_font_file(path, source);
  std::lock_guard<std::mutex> lock(files_mu_);
  files_[key] = CachedFile{size, time, faces};
  return faces;
}

void FontLibrary::scan_dir(const fs::path& dir, const std::string& source, bool recursive, std::vector<FaceInfo>* out) {
  std::error_code ec;
  if (!fs::is_directory(dir, ec)) return;
  std::vector<fs::path> files;
  if (recursive) {
    for (fs::recursive_directory_iterator it(dir, fs::directory_options::skip_permission_denied, ec), end;
         !ec && it != end; it.increment(ec)) {
      if (it->is_regular_file(ec) && is_font_ext(it->path())) files.push_back(it->path());
    }
  } else {
    for (fs::directory_iterator it(dir, fs::directory_options::skip_permission_denied, ec), end; !ec && it != end;
         it.increment(ec)) {
      if (it->is_regular_file(ec) && is_font_ext(it->path())) files.push_back(it->path());
    }
  }
  std::sort(files.begin(), files.end());  // deterministic order
  for (const auto& f : files) {
    auto faces = read_file(f.u8string(), source);
    out->insert(out->end(), faces.begin(), faces.end());
  }
}

std::vector<FaceInfo> FontLibrary::bundled() {
  std::lock_guard<std::mutex> lock(mu_);
  if (!bundled_scanned_) {
    bundled_scanned_ = true;
    if (!resources_dir_.empty()) scan_dir(u8(resources_dir_) / "fonts", "bundled", true, &bundled_);
  }
  return bundled_;
}

std::vector<FaceInfo> FontLibrary::system(bool rescan) {
  std::string test_dir;
  {
    std::lock_guard<std::mutex> lock(mu_);
    if (system_scanned_ && !rescan) return system_;
    test_dir = test_system_dir_;
  }
  std::vector<FaceInfo> faces;
  if (test_dir.empty()) {
    scan_system_dirs(&faces);
  } else {
    scan_dir(u8(test_dir), "system", false, &faces);
  }
  std::lock_guard<std::mutex> lock(mu_);
  if (!system_scanned_ || rescan) {
    system_ = std::move(faces);
    system_scanned_ = true;
  }
  return system_;
}

void FontLibrary::set_system_dir_for_test(std::string dir) {
  std::lock_guard<std::mutex> lock(mu_);
  test_system_dir_ = std::move(dir);
  system_.clear();
  system_scanned_ = false;
}

void FontLibrary::scan_system_dirs(std::vector<FaceInfo>* out) {
#if defined(_WIN32)
  wchar_t buf[MAX_PATH];
  const UINT n = GetWindowsDirectoryW(buf, MAX_PATH);
  if (n > 0 && n < MAX_PATH) scan_dir(fs::path(buf) / L"Fonts", "system", false, out);
  if (const wchar_t* local = _wgetenv(L"LOCALAPPDATA")) {
    scan_dir(fs::path(local) / L"Microsoft" / L"Windows" / L"Fonts", "system", false, out);
  }
#elif defined(__APPLE__)
  // TODO(BE-TEXT): CoreText enumeration (CTFontManagerCopyAvailableFontURLs) for
  // macOS/iOS; the folder scan below is a stop-gap for macOS only.
  scan_dir("/System/Library/Fonts", "system", true, out);
  scan_dir("/Library/Fonts", "system", true, out);
  if (const char* home = std::getenv("HOME")) scan_dir(fs::u8path(home) / "Library" / "Fonts", "system", true, out);
#elif defined(__ANDROID__)
  scan_dir("/system/fonts", "system", false, out);
#else
  scan_dir("/usr/share/fonts", "system", true, out);
#endif
}

void FontLibrary::set_system_faces_for_test(std::vector<FaceInfo> faces) {
  std::lock_guard<std::mutex> lock(mu_);
  system_ = std::move(faces);
  system_scanned_ = true;
}

Json FontLibrary::list_json(bool include_system, bool rescan) {
  std::vector<FaceInfo> all = bundled();
  if (include_system) {
    const auto sys = system(rescan);
    all.insert(all.end(), sys.begin(), sys.end());
  }
  // Group faces by (source, family).
  Json families = Json::array();
  std::map<std::pair<std::string, std::string>, size_t> index;
  for (const auto& f : all) {
    const auto key = std::make_pair(f.source, lower(f.family));
    auto it = index.find(key);
    if (it == index.end()) {
      it = index.emplace(key, families.size()).first;
      families.push_back(Json{{"family", f.family}, {"source", f.source}, {"supportsVietnamese", true},
                              {"weights", Json::array()}, {"faces", Json::array()}});
    }
    Json& fam = families[it->second];
    Json face{{"path", f.path},         {"faceIndex", f.face_index}, {"style", f.style},
              {"postscriptName", f.postscript_name}, {"weight", f.weight}, {"italic", f.italic},
              {"supportsVietnamese", f.supports_vietnamese}};
    Json axes = Json::array();
    for (const auto& a : f.axes) axes.push_back(Json{{"tag", a.tag}, {"min", a.min}, {"default", a.def}, {"max", a.max}});
    face["axes"] = std::move(axes);
    float lo = 0, hi = 0;
    if (f.variable_weight(&lo, &hi)) {
      face["weightRange"] = Json::array({static_cast<int>(lo), static_cast<int>(hi)});
      for (int w = 100; w <= 900; w += 100)
        if (w >= lo && w <= hi) fam["weights"].push_back(w);
    } else {
      fam["weights"].push_back(f.weight);
    }
    fam["supportsVietnamese"] = fam["supportsVietnamese"].get<bool>() && f.supports_vietnamese;
    fam["faces"].push_back(std::move(face));
  }
  for (auto& fam : families) {
    std::vector<int> w = fam["weights"].get<std::vector<int>>();
    std::sort(w.begin(), w.end());
    w.erase(std::unique(w.begin(), w.end()), w.end());
    fam["weights"] = w;
  }
  return Json{{"families", std::move(families)}};
}

std::optional<FaceInfo> FontLibrary::find(const FontRef& ref) {
  auto best_of = [&](const std::vector<FaceInfo>& faces, bool by_family) -> std::optional<FaceInfo> {
    const FaceInfo* best = nullptr;
    float best_d = 0;
    for (const auto& f : faces) {
      if (by_family && lower(f.family) != lower(ref.family)) continue;
      const float d = f.weight_distance(ref.weight) + (f.italic != ref.italic ? 1000.0f : 0.0f);
      if (best == nullptr || d < best_d) {
        best = &f;
        best_d = d;
      }
    }
    return best != nullptr ? std::optional<FaceInfo>(*best) : std::nullopt;
  };
  if (ref.source == "system") {
    // 1. The stored file, if it still holds the same face.
    std::error_code ec;
    if (!ref.path.empty() && fs::is_regular_file(u8(ref.path), ec)) {
      for (const auto& f : read_file(ref.path, "system")) {
        if (f.face_index == ref.face_index &&
            (ref.postscript_name.empty() || f.postscript_name == ref.postscript_name ||
             lower(f.family) == lower(ref.family))) {
          return f;
        }
      }
    }
    // 2. Same PostScript name / family elsewhere on this machine.
    const auto sys = system();
    if (!ref.postscript_name.empty()) {
      for (const auto& f : sys)
        if (f.postscript_name == ref.postscript_name) return f;
    }
    if (auto f = best_of(sys, true)) return f;
    return std::nullopt;
  }
  return best_of(bundled(), true);
}

FontPtr FontLibrary::instance(const FaceInfo& face, int weight, float opsz, std::string* message) {
  const std::string key = face.path + "|" + std::to_string(face.face_index) + "|" + std::to_string(weight) + "|" +
                          std::to_string(opsz);
  // Called with mu_ held. The font dropped from the list is freed by the caller
  // of the last reference, usually here.
  auto keep = [this](const FontPtr& p) {
    recent_.erase(std::remove(recent_.begin(), recent_.end(), p), recent_.end());
    recent_.push_back(p);
    if (recent_.size() > kKeepLoaded) recent_.erase(recent_.begin());
  };
  {
    std::lock_guard<std::mutex> lock(mu_);
    auto it = cache_.find(key);
    if (it != cache_.end()) {
      if (auto p = it->second.lock()) {
        keep(p);
        return p;
      }
    }
  }
  FontPtr p = FontInstance::create(face, weight, message, opsz);
  if (p) {
    std::lock_guard<std::mutex> lock(mu_);
    cache_[key] = p;
    keep(p);
  }
  return p;
}

ResolvedFont FontLibrary::resolve(const FontRef& ref, const std::vector<FontRef>& chain) {
  ResolvedFont r;
  std::string msg;
  if (auto face = find(ref)) {
    r.font = instance(*face, ref.weight, ref.opsz, &msg);
    r.used = ref;
    if (r.font) return r;
    r.reason = "font_unreadable";
  } else {
    r.reason = "font_not_found";
  }
  r.fallback = true;
  for (const auto& fb : chain) {
    if (auto face = find(fb)) r.font = instance(*face, fb.weight, fb.opsz, &msg);
    if (r.font) {
      r.used = fb;
      return r;
    }
  }
  const int w = chain.empty() ? 400 : chain.front().weight;
  for (const auto& f : bundled()) {
    r.font = instance(f, w, 0, &msg);
    if (r.font) {
      r.used = FontRef{};
      r.used.family = f.family;
      r.used.weight = w;
      break;
    }
  }
  return r;
}

std::string default_resources_dir() {
#if defined(_WIN32)
  HMODULE mod = nullptr;
  if (!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                          reinterpret_cast<LPCWSTR>(&default_resources_dir), &mod)) {
    return {};
  }
  std::wstring buf(32768, L'\0');
  const DWORD n = GetModuleFileNameW(mod, buf.data(), static_cast<DWORD>(buf.size()));
  if (n == 0) return {};
  buf.resize(n);
  return (fs::path(buf).parent_path() / L"resources").u8string();
#else
  Dl_info info{};
  if (dladdr(reinterpret_cast<void*>(&default_resources_dir), &info) == 0 || info.dli_fname == nullptr) return {};
  const fs::path dir = fs::u8path(info.dli_fname).parent_path();
#if defined(__APPLE__)
  // In the app the library is a framework, whose folder is named with a capital.
  std::error_code ec;
  if (fs::exists(dir / "Resources" / "fonts", ec)) return (dir / "Resources").u8string();
  // Build tree: lib/ holds the library, bin/ the resources.
  if (!fs::exists(dir / "resources", ec) && fs::exists(dir.parent_path() / "bin" / "resources", ec)) {
    return (dir.parent_path() / "bin" / "resources").u8string();
  }
#endif
  return (dir / "resources").u8string();
#endif
}

}  // namespace ac::text
