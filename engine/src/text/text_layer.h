// Text layer layout and rendering (BE-TEXT): F-015 text clips with the
// built-in presets of design-system §13:
//   hl_yellow_v1       title, white fill, black outer stroke, hard shadow and
//                      a per-line yellow brush band with procedural jagged
//                      edges; max 2 lines, anchored above the source frame.
//   hl_sub_karaoke_v1  one-line caption with per-word karaoke colour and a
//                      soft dark glow, anchored below the source frame.
// Layout is computed once at the reference canvas width (1080 px) and scaled
// linearly to the output (no hinting), so preview and export at any size
// break lines identically. Rendering is CPU, deterministic, into a straight-
// alpha RGBA bitmap that the compositor draws 1:1 on the output pixel grid.
#pragma once

#include <cstdint>
#include <string>
#include <vector>

#include "text/font.h"

namespace ac::text {

inline constexpr const char* kPresetTitle = "hl_yellow_v1";
inline constexpr const char* kPresetKaraoke = "hl_sub_karaoke_v1";
inline constexpr float kRefCanvasWidth = 1080.0f;

struct Rgba {
  float r = 1, g = 1, b = 1, a = 1;
};

// Title template defaults (hl_yellow_v1): change them here only; tests and
// tools read these. Changing them changes the title golden hashes in
// test_text.cpp. Owner's choice 2026-12-23: Texturina 700, opsz 12, 68 px,
// then Baloo 2 700 when Texturina is missing (reported as font_missing).
namespace title_defaults {
inline constexpr char kFamily[] = "Texturina";
inline constexpr int kWeight = 700;
inline constexpr float kOpsz = 12;
inline constexpr float kSizePx = 68;  // at the 1080 px reference width
inline constexpr char kFallbackFamily[] = "Baloo 2";
inline constexpr int kFallbackWeight = 700;
}  // namespace title_defaults

// Brush-stroke edge of the title band. Lengths in px at the reference canvas
// width (scaled by k) unless the name ends in _em (em of the text size).
struct BandEdge {
  // Top/bottom edges: long, slightly wavy flat runs separated by small steps.
  float run_min = 60, run_max = 160;         // run length
  float level_min = -2, level_max = 6;       // run offset from the nominal edge, + = outward
  float step_min = 3, step_max = 8;          // level change between neighbouring runs
  float wave_amp = 1.0f, wave_len_min = 40, wave_len_max = 90, wave_dx = 8;
  // Bristle streaks at the steps: thin slivers continuing the outer run.
  float streak_prob = 0.75f, streak_h_min = 1, streak_h_max = 3, streak_len_min = 5, streak_len_max = 25;
  // Ends: thin horizontal bristles. Tips reach at most end_amp_em beyond the
  // band rectangle (this reach is what max_text_width_px() reserves).
  float end_amp_em = 0.16f;
  float bristle_len_max = 20, bristle_h_min = 1, bristle_h_max = 4;
  // Neighbouring lines: each strip reaches past the midpoint by this much, so
  // stacked strips overlap instead of leaving a black gap.
  float line_overlap = 4;
};

// Resolved preset parameters. Lengths in px at the reference canvas width or
// in em of size_px, as named.
struct TextStyle {
  std::string preset;
  FontRef font;              // default font of the preset
  std::vector<FontRef> fallback_chain;  // when a font is missing: font, then these
  float size_px = 78;
  float line_height_em = 1.30f;
  int max_lines = 2;
  bool auto_break = true;    // split one long line into max_lines at word boundaries
  std::string overflow_flag = "title_too_long";
  float safe_margin_x_px = 54;
  Rgba fill{1, 1, 1, 1};
  bool karaoke = false;
  Rgba active_fill{0xFA / 255.0f, 0xFF / 255.0f, 0x0B / 255.0f, 1};
  bool stroke = false;
  Rgba stroke_color{0, 0, 0, 1};
  float stroke_em = 0.075f, stroke_min_px = 4;
  bool shadow = false;
  Rgba shadow_color{0, 0, 0, 1};
  float shadow_dx_em = 0.05f, shadow_dy_em = 0.065f;
  bool glow = false;
  Rgba glow_color{0, 0, 0, 1};
  float glow_blur_px = 14, glow_opacity = 0.40f;  // blur = Gaussian width (sigma ~ blur/2)
  float glow_dx_px = 0, glow_dy_px = 2;            // reference-canvas px
  bool band = false;
  Rgba band_color{0xF9 / 255.0f, 0xD3 / 255.0f, 0x08 / 255.0f, 1};
  float band_pad_x_em = 0.14f, band_height_em = 1.10f, baseline_below_band_center_em = 0.35f;
  BandEdge edge;
  // Anchoring to the source frame (main track picture).
  enum class Anchor { AboveSource, BelowSource } anchor = Anchor::AboveSource;
  float gap_px = 42;                  // AboveSource: block bottom = frame top - gap
  float min_top_ratio = 0.10f;        // AboveSource: block top >= ratio * canvas height
  float baseline_below_source_px = 248;  // BelowSource: baseline = frame bottom + this,
  float max_baseline_portrait = 0.85f;   // but not under this part of the canvas height
  float max_baseline_other = 0.92f;      // (canvas not taller than wide)

  float stroke_px() const;            // at the reference width
  float max_text_width_px() const;    // widest line that does not raise the overflow flag
};

// Built-in presets; nullptr for unknown names.
const TextStyle* find_style(const std::string& preset);
// Preset font followed by its fallback chain.
std::vector<FontRef> font_chain(const TextStyle& style);

struct WordSpan {
  std::string text;
  int64_t start_fl = 0;  // relative to the clip start
  int64_t end_fl = 0;
};

// The "text" object of a text clip.
struct TextSpec {
  std::string content;           // NFC; '\n' = forced line break
  std::string preset = kPresetTitle;
  FontRef font;                  // = preset font unless the clip sets one
  bool font_set = false;
  std::vector<WordSpan> words;   // karaoke spans (content = words joined by ' ')

  // Throws std::invalid_argument with a reason code on bad input.
  static TextSpec from_json(const Json& j);
  Json to_json() const;
  // Index of the word active at clip-relative time t, -1 if none.
  int active_word(int64_t t_rel) const;
};

struct ShapedGlyph {
  uint32_t gid = 0;
  float x = 0, y = 0;   // px at size_px relative to the line pen origin (y up)
  int word = -1;        // index into TextSpec::words (karaoke), else -1
  int letter = 0;       // which character of the line, as the reader counts them
};

struct LaidLine {
  std::string text;
  std::vector<ShapedGlyph> glyphs;
  int letters = 0;            // characters, spaces included
  float advance = 0;          // pen advance, px
  float ink_x0 = 0, ink_x1 = 0;  // horizontal ink extent, px from the pen origin
  float width = 0;            // measured width: ink + stroke both sides + shadow
};

struct TextLayout {
  std::vector<LaidLine> lines;
  std::vector<std::string> flags;  // e.g. "title_too_long"
  float max_width_px = 0;          // threshold used for the flag
  FontRef font;                    // font actually used
  bool font_fallback = false;
  std::string font_reason;

  Json to_json() const;
  int letters() const;  // of all lines
};

// Shapes and breaks `spec` with `font` at the reference width.
TextLayout layout_text(const TextSpec& spec, const TextStyle& style, const FontInstance& font);

// Where the source picture is, in output pixels of the canvas region.
struct Anchor {
  float canvas_w = 1080, canvas_h = 1920;  // output size of the canvas
  float frame_top = 0, frame_bottom = 0;   // source picture rows
  float center_x = 540;
};

// Default frame for a canvas: a 16:9 picture fitted to the width, centred.
Anchor default_anchor(float canvas_w, float canvas_h);

struct TextBitmap {
  int32_t x = 0, y = 0, w = 0, h = 0;  // position in output pixels of the canvas
  std::vector<uint8_t> rgba;           // straight alpha
  bool empty() const { return w <= 0 || h <= 0; }
};

// Renders the laid-out text for the given output anchor; active_word selects
// the karaoke colour (-1 = none). `letters` >= 0 shows only that many
// characters, in reading order: the rest leaves its place empty and the bands
// and the size of the bitmap stay those of the whole text (F-016 "type").
TextBitmap render_text(const TextLayout& layout, const TextSpec& spec, const TextStyle& style,
                       const FontInstance& font, const Anchor& anchor, int active_word, int letters = -1);

// Takes a bitmap made by render_text() with the same arguments from `shown`
// characters to `letters` (-1 = all), drawing only around the ones that differ (the same picture up to rounding).
void retype_text(const TextLayout& layout, const TextSpec& spec, const TextStyle& style, const FontInstance& font,
                 const Anchor& anchor, int active_word, int shown, int letters, TextBitmap* bitmap);

// Brush band polygon (clockwise, y down) around the rectangle, §13.5.
// Closed outline of one band around the rectangle [x0,x1]x[y0,y1]; `em` is
// the text size and `k` the canvas scale, both in output px. Deterministic
// for a given seed.
std::vector<Pt> brush_band(float x0, float y0, float x1, float y1, const BandEdge& e, float em, float k,
                           uint64_t seed);
uint64_t fnv1a64(const std::string& s);
uint64_t band_seed(const std::string& line_nfc, int line_index, const std::string& preset);

}  // namespace ac::text
