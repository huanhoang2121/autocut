#include "text/text_layer.h"

#include <algorithm>
#include <cmath>
#include <stdexcept>

#include <hb.h>

#include "text/unicode.h"

namespace ac::text {

// --- Styles -------------------------------------------------------------------

float TextStyle::stroke_px() const { return stroke ? std::max(stroke_em * size_px, stroke_min_px) : 0.0f; }

float TextStyle::max_text_width_px() const {
  const float band_max = kRefCanvasWidth - 2 * safe_margin_x_px;  // 972
  if (!band) return band_max;
  return band_max - 2 * (band_pad_x_em + edge.end_amp) * size_px;
}

namespace {

TextStyle make_title() {
  TextStyle s;
  s.preset = kPresetTitle;
  s.font.family = "Baloo 2";
  s.font.weight = 800;
  s.fallback_chain = {};
  s.size_px = 78;
  s.line_height_em = 1.30f;
  s.max_lines = 2;
  s.auto_break = true;
  s.overflow_flag = "title_too_long";
  s.stroke = true;
  s.shadow = true;
  s.band = true;
  s.anchor = TextStyle::Anchor::AboveSource;
  return s;
}

TextStyle make_karaoke() {
  TextStyle s;
  s.preset = kPresetKaraoke;
  // Owner's choice 2026-12-17: Texturina 700 at optical size 72, then Baloo 2.
  s.font.family = "Texturina";
  s.font.weight = 700;
  s.font.opsz = 72;
  FontRef baloo;
  baloo.family = "Baloo 2";
  baloo.weight = 700;
  s.fallback_chain = {baloo};
  s.size_px = 54;
  s.line_height_em = 1.30f;
  s.max_lines = 1;
  s.auto_break = false;
  s.overflow_flag = "caption_too_wide";
  s.karaoke = true;
  s.glow = true;
  s.anchor = TextStyle::Anchor::BelowSource;
  return s;
}

}  // namespace

std::vector<FontRef> font_chain(const TextStyle& style) {
  std::vector<FontRef> c{style.font};
  c.insert(c.end(), style.fallback_chain.begin(), style.fallback_chain.end());
  return c;
}

const TextStyle* find_style(const std::string& preset) {
  static const TextStyle title = make_title();
  static const TextStyle karaoke = make_karaoke();
  if (preset == kPresetTitle) return &title;
  if (preset == kPresetKaraoke) return &karaoke;
  return nullptr;
}

// --- TextSpec -------------------------------------------------------------------

TextSpec TextSpec::from_json(const Json& j) {
  if (!j.is_object()) throw std::invalid_argument("bad_text: text must be an object");
  TextSpec s;
  s.preset = j.value("preset", std::string(kPresetTitle));
  const TextStyle* st = find_style(s.preset);
  if (st == nullptr) throw std::invalid_argument("unknown_preset: " + s.preset);
  s.font = st->font;
  if (j.contains("font") && j["font"].is_object()) {
    s.font = FontRef::from_json(j["font"], st->font);
    s.font_set = true;
  }
  if (j.contains("words") && j["words"].is_array() && !j["words"].empty()) {
    int64_t prev_end = 0;
    std::string joined;
    for (const auto& w : j["words"]) {
      if (!w.is_object() || !w.contains("text") || !w["text"].is_string())
        throw std::invalid_argument("bad_words: each word needs text");
      WordSpan span;
      span.text = nfc(w["text"].get<std::string>());
      span.start_fl = w.value("startFl", int64_t{0});
      span.end_fl = w.value("endFl", int64_t{0});
      if (span.text.empty() || span.text.find_first_of(" \n") != std::string::npos)
        throw std::invalid_argument("bad_words: a word must be non-empty without spaces");
      if (span.end_fl <= span.start_fl || span.start_fl < prev_end)
        throw std::invalid_argument("bad_words: word times must increase and not overlap");
      prev_end = span.end_fl;
      if (!joined.empty()) joined += ' ';
      joined += span.text;
      s.words.push_back(std::move(span));
    }
    s.content = joined;
  } else {
    if (!j.contains("content") || !j["content"].is_string())
      throw std::invalid_argument("bad_text: missing string 'content'");
    s.content = nfc(j["content"].get<std::string>());
    // Normalise line breaks.
    std::string c;
    for (size_t i = 0; i < s.content.size(); ++i) {
      if (s.content[i] == '\r') {
        c += '\n';
        if (i + 1 < s.content.size() && s.content[i + 1] == '\n') ++i;
      } else {
        c += s.content[i];
      }
    }
    s.content = c;
  }
  if (s.content.find_first_not_of(" \n\t") == std::string::npos) throw std::invalid_argument("empty_text: no text");
  if (utf8_decode(s.content).size() > 1000) throw std::invalid_argument("text_too_long: more than 1000 characters");
  return s;
}

Json TextSpec::to_json() const {
  Json j{{"preset", preset}};
  if (words.empty()) {
    j["content"] = content;
  } else {
    Json w = Json::array();
    for (const auto& s : words) w.push_back(Json{{"text", s.text}, {"startFl", s.start_fl}, {"endFl", s.end_fl}});
    j["words"] = std::move(w);
  }
  if (font_set) j["font"] = font.to_json();
  return j;
}

int TextSpec::active_word(int64_t t) const {
  // Design-system 13.11.7: word i stays active from its start until the next
  // word starts (short pauses keep it lit); the last word stays lit until the
  // clip (the caption) ends. Words are sorted by start (checked on input).
  int active = -1;
  for (size_t i = 0; i < words.size(); ++i) {
    if (words[i].start_fl > t) break;
    active = static_cast<int>(i);
  }
  return active;
}

// --- Layout -------------------------------------------------------------------------

namespace {

std::string trim(const std::string& s) {
  const size_t a = s.find_first_not_of(" \t");
  if (a == std::string::npos) return {};
  const size_t b = s.find_last_not_of(" \t");
  return s.substr(a, b - a + 1);
}

std::vector<std::string> split_words(const std::string& line) {
  std::vector<std::string> w;
  std::string cur;
  for (char c : line) {
    if (c == ' ' || c == '\t') {
      if (!cur.empty()) w.push_back(std::move(cur));
      cur.clear();
    } else {
      cur += c;
    }
  }
  if (!cur.empty()) w.push_back(std::move(cur));
  return w;
}

std::string join(const std::vector<std::string>& w, size_t from, size_t to) {
  std::string s;
  for (size_t i = from; i < to; ++i) {
    if (i > from) s += ' ';
    s += w[i];
  }
  return s;
}

// word_starts: byte offset of each karaoke word inside `text` (empty = none).
LaidLine shape_line(const std::string& text, const TextStyle& st, const FontInstance& font,
                    const std::vector<size_t>& word_starts) {
  LaidLine l;
  l.text = text;
  hb_buffer_t* buf = hb_buffer_create();
  hb_buffer_add_utf8(buf, text.c_str(), static_cast<int>(text.size()), 0, static_cast<int>(text.size()));
  hb_buffer_set_direction(buf, HB_DIRECTION_LTR);
  hb_buffer_set_script(buf, HB_SCRIPT_LATIN);
  hb_buffer_set_language(buf, hb_language_from_string("vi", -1));
  hb_buffer_set_cluster_level(buf, HB_BUFFER_CLUSTER_LEVEL_MONOTONE_CHARACTERS);
  hb_shape(font.hb(), buf, nullptr, 0);
  unsigned int n = 0;
  const hb_glyph_info_t* info = hb_buffer_get_glyph_infos(buf, &n);
  const hb_glyph_position_t* pos = hb_buffer_get_glyph_positions(buf, &n);
  const float scale = st.size_px / static_cast<float>(font.units_per_em());
  int64_t pen = 0;
  bool any_ink = false;
  float x0 = 0, x1 = 0;
  for (unsigned int i = 0; i < n; ++i) {
    ShapedGlyph g;
    g.gid = info[i].codepoint;
    g.x = static_cast<float>(pen + pos[i].x_offset) * scale;
    g.y = static_cast<float>(pos[i].y_offset) * scale;
    if (!word_starts.empty()) {
      const size_t c = info[i].cluster;
      for (size_t w = 0; w < word_starts.size(); ++w)
        if (word_starts[w] <= c) g.word = static_cast<int>(w);
      if (c < text.size() && text[c] == ' ') g.word = -1;
    }
    hb_glyph_extents_t ext{};
    if (hb_font_get_glyph_extents(font.hb(), g.gid, &ext) && ext.width != 0) {
      const float a = g.x + static_cast<float>(std::min(ext.x_bearing, ext.x_bearing + ext.width)) * scale;
      const float b = g.x + static_cast<float>(std::max(ext.x_bearing, ext.x_bearing + ext.width)) * scale;
      if (!any_ink) {
        x0 = a;
        x1 = b;
        any_ink = true;
      }
      x0 = std::min(x0, a);
      x1 = std::max(x1, b);
    }
    pen += pos[i].x_advance;
    l.glyphs.push_back(g);
  }
  hb_buffer_destroy(buf);
  l.advance = static_cast<float>(pen) * scale;
  if (!any_ink) x1 = x0 = 0;
  l.ink_x0 = x0;
  l.ink_x1 = x1;
  const float extra = 2 * st.stroke_px() + (st.shadow ? st.shadow_dx_em * st.size_px : 0.0f);
  l.width = any_ink ? (x1 - x0) + extra : 0.0f;
  return l;
}

bool ends_with_punct(const std::string& w) {
  static const char* const kPunct[] = {",", "?", "!", ".", ":", ";", "\xE2\x80\x94" /* em dash */};
  for (const char* p : kPunct) {
    const size_t n = std::char_traits<char>::length(p);
    if (w.size() >= n && w.compare(w.size() - n, n, p) == 0) return true;
  }
  return false;
}

bool is_number(const std::string& w) {
  bool digit = false;
  for (char c : w) {
    if (c >= '0' && c <= '9') {
      digit = true;
    } else if (c != '.' && c != ',') {
      return false;
    }
  }
  return digit;
}

}  // namespace

TextLayout layout_text(const TextSpec& spec, const TextStyle& st, const FontInstance& font) {
  TextLayout out;
  out.max_width_px = st.max_text_width_px();
  const float maxw = out.max_width_px;
  if (!spec.words.empty()) {
    std::vector<size_t> starts;
    size_t off = 0;
    for (const auto& w : spec.words) {
      starts.push_back(off);
      off += w.text.size() + 1;
    }
    out.lines.push_back(shape_line(spec.content, st, font, starts));
  } else {
    // 1. Forced line breaks.
    std::vector<std::string> lines;
    size_t a = 0;
    while (a <= spec.content.size()) {
      const size_t b = spec.content.find('\n', a);
      const std::string l = trim(spec.content.substr(a, b == std::string::npos ? std::string::npos : b - a));
      if (!l.empty()) lines.push_back(join(split_words(l), 0, split_words(l).size()));
      if (b == std::string::npos) break;
      a = b + 1;
    }
    bool too_many = false;
    if (static_cast<int>(lines.size()) > st.max_lines) {
      // Never a third line: the rest joins the last allowed line (flagged).
      std::string rest;
      for (size_t i = static_cast<size_t>(st.max_lines) - 1; i < lines.size(); ++i) {
        if (!rest.empty()) rest += ' ';
        rest += lines[i];
      }
      lines.resize(static_cast<size_t>(st.max_lines));
      lines.back() = rest;
      too_many = true;
    }
    if (lines.size() == 1 && st.auto_break && st.max_lines >= 2) {
      LaidLine one = shape_line(lines[0], st, font, {});
      const std::vector<std::string> w = split_words(lines[0]);
      if (one.width > maxw && w.size() >= 2) {
        // 2. Balanced split at a word boundary (§13.6 step 3).
        double best = 0;
        size_t best_i = 0;
        LaidLine b1, b2;
        for (size_t i = 1; i < w.size(); ++i) {
          LaidLine l1 = shape_line(join(w, 0, i), st, font, {});
          LaidLine l2 = shape_line(join(w, i, w.size()), st, font, {});
          const double w1 = l1.width, w2 = l2.width;
          double cost = 0;
          const bool fits = std::max(w1, w2) <= maxw;
          if (!fits) cost += 1000.0 + std::max(w1, w2);
          cost += std::fabs(w1 - w2) / maxw;
          if (w2 > w1 * 1.10) cost += 5.0;
          else if (w2 > w1) cost += 0.3;
          if (ends_with_punct(w[i - 1])) cost -= 0.4;
          const bool lone_last = (w.size() - i) == 1 && w.size() > 2;
          if (lone_last || is_number(w[i - 1])) cost += 100.0;
          if (best_i == 0 || cost < best) {
            best = cost;
            best_i = i;
            b1 = std::move(l1);
            b2 = std::move(l2);
          }
        }
        out.lines.push_back(std::move(b1));
        out.lines.push_back(std::move(b2));
      } else {
        out.lines.push_back(std::move(one));
      }
    } else {
      for (const auto& l : lines) out.lines.push_back(shape_line(l, st, font, {}));
    }
    if (too_many) out.flags.push_back(st.overflow_flag);
  }
  bool wide = false;
  for (const auto& l : out.lines) wide = wide || l.width > maxw;
  if (wide && std::find(out.flags.begin(), out.flags.end(), st.overflow_flag) == out.flags.end())
    out.flags.push_back(st.overflow_flag);
  return out;
}

Json TextLayout::to_json() const {
  Json lines_j = Json::array();
  Json widths = Json::array();
  for (const auto& l : lines) {
    lines_j.push_back(l.text);
    widths.push_back(std::round(l.width * 10.0f) / 10.0f);
  }
  Json j{{"lines", lines_j},
         {"lineWidthsPx", widths},
         {"maxWidthPx", std::round(max_width_px * 10.0f) / 10.0f},
         {"flags", flags},
         {"font", font.to_json()},
         {"fontFallback", font_fallback}};
  if (font_fallback) j["fontFallbackReason"] = font_reason;
  return j;
}

Anchor default_anchor(float canvas_w, float canvas_h) {
  Anchor a;
  a.canvas_w = canvas_w;
  a.canvas_h = canvas_h;
  const float fh = canvas_w * 9.0f / 16.0f;
  a.frame_top = (canvas_h - fh) / 2.0f;
  a.frame_bottom = a.frame_top + fh;
  a.center_x = canvas_w / 2.0f;
  return a;
}

// --- Brush band -------------------------------------------------------------------------

uint64_t fnv1a64(const std::string& s) {
  uint64_t h = 0xcbf29ce484222325ull;
  for (const unsigned char c : s) {
    h ^= c;
    h *= 0x100000001b3ull;
  }
  return h;
}

uint64_t band_seed(const std::string& line_nfc, int line_index, const std::string& preset) {
  return fnv1a64(line_nfc + "|" + std::to_string(line_index) + "|" + preset);
}

namespace {

struct SplitMix {
  uint64_t s;
  double next() {
    uint64_t z = (s += 0x9e3779b97f4a7c15ull);
    z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9ull;
    z = (z ^ (z >> 27)) * 0x94d049bb133111ebull;
    z ^= z >> 31;
    return static_cast<double>(z >> 11) * (1.0 / 9007199254740992.0);
  }
};

}  // namespace

std::vector<Pt> brush_band(float x0, float y0, float x1, float y1, const BandEdge& e, float em, uint64_t seed) {
  SplitMix rng{seed};
  const float av = e.amp * em, ah = e.end_amp * em;
  std::vector<Pt> pts;
  auto disp = [&](float a) {
    const double u = rng.next();
    const double r = rng.next();
    if (u < e.spike_prob) return e.spike_mul * a;
    if (u < e.spike_prob + e.notch_prob) return e.notch_mul * a;
    return a * static_cast<float>(0.30 + 0.70 * r);
  };
  auto corner = [&](float x, float y, float sx, float sy) {
    const float f = static_cast<float>(-0.5 + 1.5 * rng.next());
    pts.push_back({x + sx * f * ah, y + sy * f * av});
  };
  // n segments over a side of length len with the given step.
  auto count = [](float len, float step) { return std::max(1, static_cast<int>(std::lround(len / step))); };
  const float w = x1 - x0, h = y1 - y0;
  const int nt = count(w, e.step * em), ne = count(h, e.end_step * em);
  corner(x0, y0, -1, -1);
  for (int i = 1; i < nt; ++i) pts.push_back({x0 + w * static_cast<float>(i) / nt, y0 - disp(av)});
  corner(x1, y0, 1, -1);
  for (int i = 1; i < ne; ++i) pts.push_back({x1 + disp(ah), y0 + h * static_cast<float>(i) / ne});
  corner(x1, y1, 1, 1);
  for (int i = 1; i < nt; ++i) pts.push_back({x1 - w * static_cast<float>(i) / nt, y1 + disp(av)});
  corner(x0, y1, -1, 1);
  for (int i = 1; i < ne; ++i) pts.push_back({x0 - disp(ah), y1 - h * static_cast<float>(i) / ne});
  return pts;
}

// --- Rendering ------------------------------------------------------------------------------

namespace {

// Three box blurs of radius r (~Gaussian with sigma^2 = r(r+1)).
Mask blur(const Mask& in, int r) {
  if (r <= 0) return in;
  Mask a = in, b(in.w, in.h);
  const float inv = 1.0f / static_cast<float>(2 * r + 1);
  for (int pass = 0; pass < 3; ++pass) {
    for (int32_t y = 0; y < a.h; ++y) {  // horizontal
      float sum = 0;
      for (int32_t x = -r; x <= r; ++x) sum += a.at(x, y);
      for (int32_t x = 0; x < a.w; ++x) {
        b.a[static_cast<size_t>(y) * a.w + x] = sum * inv;
        sum += a.at(x + r + 1, y) - a.at(x - r, y);
      }
    }
    for (int32_t x = 0; x < a.w; ++x) {  // vertical
      float sum = 0;
      for (int32_t y = -r; y <= r; ++y) sum += b.at(x, y);
      for (int32_t y = 0; y < a.h; ++y) {
        a.a[static_cast<size_t>(y) * a.w + x] = sum * inv;
        sum += b.at(x, y + r + 1) - b.at(x, y - r);
      }
    }
  }
  return a;
}

struct Canvas {
  int32_t w, h;
  std::vector<float> px;  // premultiplied RGBA
  Canvas(int32_t width, int32_t height) : w(width), h(height), px(static_cast<size_t>(width) * height * 4, 0.0f) {}
  void over(const Mask& m, const Rgba& c, float opacity = 1.0f, int32_t dx = 0, int32_t dy = 0) {
    for (int32_t y = 0; y < h; ++y)
      for (int32_t x = 0; x < w; ++x) {
        const float a = m.at(x - dx, y - dy) * c.a * opacity;
        if (a <= 0.0f) continue;
        float* p = &px[(static_cast<size_t>(y) * w + x) * 4];
        p[0] = c.r * a + p[0] * (1 - a);
        p[1] = c.g * a + p[1] * (1 - a);
        p[2] = c.b * a + p[2] * (1 - a);
        p[3] = a + p[3] * (1 - a);
      }
  }
};

}  // namespace

TextBitmap render_text(const TextLayout& layout, const TextSpec& spec, const TextStyle& st, const FontInstance& font,
                       const Anchor& an, int active_word) {
  TextBitmap out;
  if (layout.lines.empty()) return out;
  const float k = std::min(an.canvas_w, an.canvas_h) / kRefCanvasWidth;  // short side = 1080 ref
  const float em = st.size_px * k;
  const float stroke = st.stroke_px() * k;
  const float line_h = st.line_height_em * em;
  const int32_t sdx = st.shadow ? static_cast<int32_t>(std::lround(st.shadow_dx_em * em)) : 0;
  const int32_t sdy = st.shadow ? static_cast<int32_t>(std::lround(st.shadow_dy_em * em)) : 0;
  const int glow_r = st.glow ? std::max(1, static_cast<int>(std::lround(st.glow_blur_px * k / 2.0f))) : 0;
  const int32_t gdx = st.glow ? static_cast<int32_t>(std::lround(st.glow_dx_px * k)) : 0;
  const int32_t gdy = st.glow ? static_cast<int32_t>(std::lround(st.glow_dy_px * k)) : 0;

  // Baselines of the lines.
  const size_t n = layout.lines.size();
  std::vector<float> band_center(n), baseline(n);
  if (st.anchor == TextStyle::Anchor::AboveSource) {
    const float bottom = an.frame_top - st.gap_px * k;
    float top = bottom - static_cast<float>(n) * line_h;
    top = std::max(top, st.min_top_ratio * an.canvas_h);
    for (size_t i = 0; i < n; ++i) {
      band_center[i] = top + (static_cast<float>(i) + 0.5f) * line_h;
      baseline[i] = band_center[i] + st.baseline_below_band_center_em * em;
    }
  } else {
    for (size_t i = 0; i < n; ++i) {
      baseline[i] = an.frame_bottom + st.baseline_below_source_px * k + static_cast<float>(i) * line_h;
      band_center[i] = baseline[i] - st.baseline_below_band_center_em * em;
    }
  }

  PathSet bands, glyphs, active;
  for (size_t i = 0; i < n; ++i) {
    const LaidLine& l = layout.lines[i];
    const float ox = an.center_x - (l.ink_x0 + l.ink_x1) * 0.5f * k;  // pen origin
    if (st.band) {
      const float pad = st.band_pad_x_em * em;
      const float bx0 = ox + l.ink_x0 * k - stroke - pad;
      const float bx1 = ox + l.ink_x1 * k + stroke + static_cast<float>(sdx) + pad;
      const float bh = st.band_height_em * em;
      const auto poly = brush_band(bx0, band_center[i] - bh / 2, bx1, band_center[i] + bh / 2, st.edge, em,
                                   band_seed(l.text, static_cast<int>(i), spec.preset));
      bands.contours.push_back(poly);
    }
    for (const auto& g : l.glyphs) {
      PathSet p;
      font.glyph_outline(g.gid, em, ox + g.x * k, baseline[i] - g.y * k, &p);
      glyphs.append(p);
      if (active_word >= 0 && g.word == active_word) active.append(p);
    }
  }

  float x0 = 0, y0 = 0, x1 = 0, y1 = 0;
  PathSet all = bands;
  all.append(glyphs);
  if (!all.bounds(&x0, &y0, &x1, &y1)) return out;
  const float pad = stroke + static_cast<float>(std::max({std::abs(sdx), std::abs(sdy), std::abs(gdx), std::abs(gdy)}) + 3 * glow_r) + 3.0f;
  const int32_t lx = static_cast<int32_t>(std::floor(x0 - pad));
  const int32_t ly = static_cast<int32_t>(std::floor(y0 - pad));
  const int32_t lw = static_cast<int32_t>(std::ceil(x1 + pad)) - lx;
  const int32_t lh = static_cast<int32_t>(std::ceil(y1 + pad)) - ly;
  bands.translate(static_cast<float>(-lx), static_cast<float>(-ly));
  glyphs.translate(static_cast<float>(-lx), static_cast<float>(-ly));
  active.translate(static_cast<float>(-lx), static_cast<float>(-ly));

  Canvas cv(lw, lh);
  // Tiers (§13.8): bands, glow, shadow, stroke, fill, karaoke word.
  if (st.band) cv.over(fill_paths(bands, lw, lh), st.band_color);
  const Mask fill = fill_paths(glyphs, lw, lh);
  const Mask outline = st.stroke ? stroke_outer(glyphs, fill, stroke) : fill;
  if (st.glow) cv.over(blur(outline, glow_r), st.glow_color, st.glow_opacity, gdx, gdy);
  if (st.shadow) cv.over(outline, st.shadow_color, 1.0f, sdx, sdy);
  if (st.stroke) cv.over(outline, st.stroke_color);
  cv.over(fill, st.fill);
  if (st.karaoke && !active.empty()) cv.over(fill_paths(active, lw, lh), st.active_fill);

  out.x = lx;
  out.y = ly;
  out.w = lw;
  out.h = lh;
  out.rgba.resize(static_cast<size_t>(lw) * lh * 4);
  for (size_t i = 0; i < static_cast<size_t>(lw) * lh; ++i) {
    const float* p = &cv.px[i * 4];
    const float a = std::clamp(p[3], 0.0f, 1.0f);
    uint8_t* q = &out.rgba[i * 4];
    if (a <= 0.0f) {
      q[0] = q[1] = q[2] = q[3] = 0;
      continue;
    }
    for (int c = 0; c < 3; ++c)
      q[c] = static_cast<uint8_t>(std::lround(std::clamp(p[c] / a, 0.0f, 1.0f) * 255.0f));
    q[3] = static_cast<uint8_t>(std::lround(a * 255.0f));
  }
  return out;
}

}  // namespace ac::text
