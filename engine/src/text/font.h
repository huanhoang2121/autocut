// Fonts for the text layer (BE-TEXT): metadata of font files (bundled with
// the engine or installed on the machine), font references stored in text
// clips, and shaping-ready instances (HarfBuzz, variable axes applied).
#pragma once

#include <cstdint>
#include <filesystem>
#include <map>
#include <memory>
#include <mutex>
#include <optional>
#include <string>
#include <vector>

#include <nlohmann/json.hpp>

#include "text/raster.h"

struct hb_blob_t;
struct hb_face_t;
struct hb_font_t;

namespace ac::text {

using Json = nlohmann::json;

struct VarAxis {
  std::string tag;  // "wght", "wdth", ...
  float min = 0, def = 0, max = 0;
};

// One face of a font file (a .ttc can hold several).
struct FaceInfo {
  std::string path;            // UTF-8
  uint32_t face_index = 0;
  std::string family;          // typographic family (name ID 16, else 1)
  std::string style;           // typographic subfamily (name ID 17, else 2)
  std::string postscript_name; // name ID 6
  int weight = 400;            // OS/2 usWeightClass (default instance)
  bool italic = false;
  std::vector<VarAxis> axes;
  bool supports_vietnamese = false;
  std::string source;          // "bundled" | "system"

  bool variable_weight(float* lo, float* hi) const;
  // Distance of `w` from the weights this face can render (0 = exact).
  float weight_distance(int w) const;
};

// Reads every face of a font file; empty when the file is not a font.
std::vector<FaceInfo> read_font_file(const std::string& path, const std::string& source);

// Font reference stored in a text clip ("font" object of the text layer).
struct FontRef {
  std::string family = "Baloo 2";
  int weight = 800;
  bool italic = false;
  float opsz = 0;                  // optical size axis value; 0 = font default
  std::string source = "bundled";  // "bundled" | "system"
  std::string path;                // system fonts: file path (hint)
  uint32_t face_index = 0;
  std::string postscript_name;     // system fonts: identity check

  static FontRef from_json(const Json& j, const FontRef& defaults);
  Json to_json() const;
};

// A face at one weight, ready for shaping and outline extraction. Immutable
// and thread-safe after creation.
class FontInstance {
 public:
  ~FontInstance();
  FontInstance(const FontInstance&) = delete;
  FontInstance& operator=(const FontInstance&) = delete;

  // weight sets the 'wght' axis (variable fonts) or is ignored (static
  // faces: no faux bold); opsz > 0 sets the 'opsz' axis when present.
  static std::shared_ptr<const FontInstance> create(const FaceInfo& face, int weight, std::string* message,
                                                    float opsz = 0);

  hb_font_t* hb() const { return font_; }
  int units_per_em() const { return upem_; }
  const FaceInfo& face() const { return face_; }
  int weight() const { return weight_; }
  // Outline of a glyph at `size_px`, origin at (x, y) (y down, baseline).
  void glyph_outline(uint32_t glyph, float size_px, float x, float y, PathSet* out) const;
  bool has_codepoint(uint32_t cp) const;

 private:
  FontInstance() = default;
  hb_blob_t* blob_ = nullptr;
  hb_face_t* hbface_ = nullptr;
  hb_font_t* font_ = nullptr;
  int upem_ = 1000;
  int weight_ = 400;
  FaceInfo face_;
};
using FontPtr = std::shared_ptr<const FontInstance>;

struct ResolvedFont {
  FontPtr font;
  bool fallback = false;    // the requested font was not found; `font` is the default
  std::string reason;       // "font_not_found" | "font_unreadable" | ""
  FontRef used;             // the reference actually drawn (fallback entry when fallback)
};

// Bundled fonts (<resources>/fonts/<family>/*.ttf|otf) and, on demand, the
// fonts installed on the machine. Thread-safe.
class FontLibrary {
 public:
  explicit FontLibrary(std::string resources_dir);

  const std::string& resources_dir() const { return resources_dir_; }
  std::vector<FaceInfo> bundled();
  // Fonts of the system font folders (Windows: %WINDIR%\Fonts and the
  // per-user font folder). Scanned on the first call, then cached; `rescan`
  // looks at the folders again (only new or changed files are read).
  std::vector<FaceInfo> system(bool rescan = false);
  // Font list JSON (engine-api.md, ac_font_list_start result).
  Json list_json(bool include_system, bool rescan = false);

  // Resolves a reference; when it cannot be found, falls back along `chain`
  // (preset fonts, first available wins), then to any bundled face.
  // font == nullptr only when no font at all is available.
  ResolvedFont resolve(const FontRef& ref, const std::vector<FontRef>& chain);
  ResolvedFont resolve(const FontRef& ref, const FontRef& fallback) {
    return resolve(ref, std::vector<FontRef>{fallback});
  }
  // Test hook: replace the system scan result.
  void set_system_faces_for_test(std::vector<FaceInfo> faces);
  // Test hook: folder scanned instead of the system font folders.
  void set_system_dir_for_test(std::string dir);

 private:
  // read_font_file, remembered while the file keeps its size and time.
  std::vector<FaceInfo> read_file(const std::string& path, const std::string& source);
  void scan_dir(const std::filesystem::path& dir, const std::string& source, bool recursive,
                std::vector<FaceInfo>* out);
  void scan_system_dirs(std::vector<FaceInfo>* out);
  std::optional<FaceInfo> find(const FontRef& ref);
  FontPtr instance(const FaceInfo& face, int weight, float opsz, std::string* message);

  std::string resources_dir_;
  std::mutex mu_;
  bool bundled_scanned_ = false;
  std::vector<FaceInfo> bundled_;
  bool system_scanned_ = false;
  std::vector<FaceInfo> system_;
  std::string test_system_dir_;
  struct CachedFile {
    std::uintmax_t size = 0;
    std::filesystem::file_time_type time;
    std::vector<FaceInfo> faces;
  };
  std::mutex files_mu_;                      // taken after mu_ when both are needed
  std::map<std::string, CachedFile> files_;  // source|path
  std::map<std::string, std::weak_ptr<const FontInstance>> cache_;  // path|index|weight
  // Last fonts used, kept loaded: shaping tables of large fonts (emoji) take
  // tens of ms to prepare, too slow to repeat on every key typed.
  static constexpr size_t kKeepLoaded = 4;
  std::vector<FontPtr> recent_;  // oldest first
};

// Directory of the module (DLL/.so/exe) holding the engine code + "/resources".
std::string default_resources_dir();

}  // namespace ac::text
