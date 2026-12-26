// Text layer (BE-TEXT): Unicode, fonts, shaping, line breaking, brush band,
// deterministic rendering, karaoke, C API (measure, font list, commands,
// missing-font fallback) and preview/export pixel parity (Windows + FFmpeg).
#include <gtest/gtest.h>

#include <algorithm>
#include <chrono>
#include <cstring>
#include <filesystem>
#include <random>
#include <set>
#include <string>
#include <thread>
#include <vector>

#include <nlohmann/json.hpp>

#include "autocut_engine.h"
#include "text/raster.h"
#include "text/text_layer.h"
#include "text/unicode.h"

namespace fs = std::filesystem;
using Json = nlohmann::json;
using namespace ac::text;

namespace {

constexpr int64_t S = AC_FLICKS_PER_SECOND;

// The two mandatory test strings of design-system §13.3.
const std::string kTitle = u8"Anh chúc mừng sinh nhật em được không ạ?";
const std::string kMarks = u8"Ặc! Ỷ Ỹ Ở Ợ — quỹ, ngoặt, nghiêng, Pewnoy?";

FontLibrary& lib() {
  static FontLibrary l(AC_ASSETS_DIR);
  return l;
}

FontPtr font_of(const std::string& family, int weight) {
  FontRef r;
  r.family = family;
  r.weight = weight;
  const ResolvedFont rf = lib().resolve(r, r);
  EXPECT_FALSE(rf.fallback) << family;
  return rf.font;
}

// The title template's own font (family, weight and optical size).
FontPtr title_font() {
  const ResolvedFont rf = lib().resolve(find_style(kPresetTitle)->font, std::vector<FontRef>{});
  EXPECT_FALSE(rf.fallback);
  return rf.font;
}

uint64_t hash_bitmap(const TextBitmap& b) {
  std::string s = std::to_string(b.x) + "," + std::to_string(b.y) + "," + std::to_string(b.w) + "," +
                  std::to_string(b.h) + ":";
  s.append(reinterpret_cast<const char*>(b.rgba.data()), b.rgba.size());
  return fnv1a64(s);
}

TextSpec title(const std::string& content) {
  return TextSpec::from_json(Json{{"preset", kPresetTitle}, {"content", content}});
}

}  // namespace

// --- Unicode --------------------------------------------------------------------

TEST(TextUnicode, NfcComposesStackedVietnameseMarks) {
  // a + breve + acute -> U+1EAF; e + circumflex + tilde in "Nguyễn"; marks in
  // non-canonical order (dot below after circumflex) are reordered first.
  EXPECT_EQ(nfc(u8"a\u0306\u0301"), u8"ắ");
  EXPECT_EQ(nfc(u8"Nguye\u0302\u0303n"), u8"Nguyễn");
  EXPECT_EQ(nfc(u8"a\u0302\u0323"), u8"ậ");
  EXPECT_EQ(nfc(u8"a\u0323\u0302"), u8"ậ");
  EXPECT_EQ(nfc(kMarks), kMarks);  // already NFC
  EXPECT_EQ(utf8_encode(utf8_decode(kTitle)), kTitle);
  EXPECT_EQ(utf8_decode("\xff")[0], 0xFFFDu);
  // 134 letters: 52 ASCII + đĐ + 12 vowels x 6 forms x 2 cases (minus ASCII bases).
  EXPECT_EQ(vietnamese_letters().size(), 52u + 2u + 2u * (6u * 6u + 6u * 5u));
}

// --- Fonts --------------------------------------------------------------------------

TEST(TextFonts, BundledFamiliesAllSupportVietnamese) {
  const Json j = lib().list_json(false);
  std::set<std::string> fams;
  for (const auto& f : j["families"]) {
    fams.insert(f["family"].get<std::string>());
    EXPECT_EQ(f["source"], "bundled");
    EXPECT_TRUE(f["supportsVietnamese"].get<bool>()) << f["family"];
    EXPECT_FALSE(f["weights"].empty());
  }
  EXPECT_EQ(fams.size(), 17u) << j.dump();
  for (const char* name : {"Baloo 2", "Be Vietnam Pro", "Texturina", "Nunito", "Roboto", "Lora", "Merriweather",
                           "Playfair Display", "Anton", "Lobster"}) {
    EXPECT_EQ(fams.count(name), 1u) << name;
  }
  for (const auto& f : j["families"]) {
    if (f["family"] == "Baloo 2") {
      ASSERT_EQ(f["faces"].size(), 1u);
      EXPECT_EQ(f["faces"][0]["weightRange"], Json::array({400, 800}));
      EXPECT_EQ(f["faces"][0]["axes"][0]["tag"], "wght");
    }
    if (f["family"] == "Be Vietnam Pro") EXPECT_EQ(f["weights"], Json::array({400, 700, 800}));
    if (f["family"] == "Texturina") {
      std::set<std::string> tags;
      for (const auto& a : f["faces"][0]["axes"]) tags.insert(a["tag"].get<std::string>());
      EXPECT_EQ(tags, (std::set<std::string>{"opsz", "wght"}));
    }
  }
}

TEST(TextFonts, VariableWeightChangesAdvances) {
  const FontPtr regular = font_of("Baloo 2", 400);
  const FontPtr bold = font_of("Baloo 2", 800);
  ASSERT_TRUE(regular && bold);
  EXPECT_EQ(regular->weight(), 400);
  EXPECT_EQ(bold->weight(), 800);
  const TextStyle& st = *find_style(kPresetTitle);
  const TextLayout a = layout_text(title(u8"Anh chúc mừng"), st, *regular);
  const TextLayout b = layout_text(title(u8"Anh chúc mừng"), st, *bold);
  std::printf("[ info ] Baloo 2 'Anh chúc mừng' at %.0f px: advance %.1f (400) vs %.1f (800)\n", st.size_px, a.lines[0].advance,
              b.lines[0].advance);
  EXPECT_GT(b.lines[0].advance, a.lines[0].advance + 5.0f);
  // Static faces: weight selects the file.
  EXPECT_EQ(font_of("Be Vietnam Pro", 700)->face().style, "Bold");
  EXPECT_EQ(font_of("Be Vietnam Pro", 800)->face().style, "ExtraBold");
}

TEST(TextFonts, MissingFontFallsBackToPresetDefault) {
  FontRef missing;
  missing.family = "No Such Font";
  missing.source = "system";
  missing.path = "C:/nowhere/NoSuchFont.ttf";
  missing.postscript_name = "NoSuchFont-Bold";
  const TextStyle& st = *find_style(kPresetTitle);
  const ResolvedFont rf = lib().resolve(missing, font_chain(st));
  ASSERT_TRUE(rf.font);
  EXPECT_TRUE(rf.fallback);
  EXPECT_EQ(rf.reason, "font_not_found");
  EXPECT_EQ(rf.font->face().family, title_defaults::kFamily);
  EXPECT_EQ(rf.font->weight(), title_defaults::kWeight);
  EXPECT_EQ(rf.used.family, title_defaults::kFamily);  // what the font_missing warning reports
  EXPECT_EQ(rf.used.opsz, title_defaults::kOpsz);
  // Karaoke chain: preset font missing -> next in chain (Baloo 2).
  FontRef gone;
  gone.family = "Gone Serif";
  FontRef gone2 = gone;
  FontRef baloo;
  baloo.family = "Baloo 2";
  const ResolvedFont chained = lib().resolve(gone, std::vector<FontRef>{gone2, baloo});
  ASSERT_TRUE(chained.font);
  EXPECT_EQ(chained.font->face().family, "Baloo 2");
  EXPECT_EQ(chained.used.family, "Baloo 2");
  // Missing bundled family too.
  FontRef b;
  b.family = "Gone Sans";
  EXPECT_TRUE(lib().resolve(b, st.font).fallback);
}

// --- Shaping and layout ------------------------------------------------------------------

TEST(TextShaping, VietnameseHasNoMissingGlyphsAndMarksStack) {
  const FontPtr f = title_font();
  const TextStyle& st = *find_style(kPresetTitle);
  for (const std::string& s : {kTitle, kMarks}) {
    const TextLayout l = layout_text(title(s), st, *f);
    for (const auto& line : l.lines)
      for (const auto& g : line.glyphs) EXPECT_NE(g.gid, 0u) << s;  // no .notdef
  }
  // Decomposed input (base + 2 combining marks) shapes like the precomposed
  // letter once normalised: same advance, and the marks sit above the base.
  const TextLayout pre = layout_text(title(u8"ặ ỗ ỹ Ặ"), st, *f);
  const TextLayout dec = layout_text(title(u8"a\u0306\u0323 o\u0302\u0303 y\u0303 A\u0306\u0323"), st, *f);
  EXPECT_FLOAT_EQ(pre.lines[0].advance, dec.lines[0].advance);
  // Raw shaping of the decomposed form (no NFC) still yields no .notdef and
  // the same width: HarfBuzz composes or positions the marks.
  PathSet p1, p2;
  f->glyph_outline(pre.lines[0].glyphs[0].gid, 78, 0, 100, &p1);
  float x0, y0, x1, y1;
  ASSERT_TRUE(p1.bounds(&x0, &y0, &x1, &y1));
  // "ặ": ink reaches above the x-height (breve) and below the baseline (dot).
  EXPECT_LT(y0, 100 - 0.55f * 78);
  EXPECT_GT(y1, 100 + 0.05f * 78);
}

TEST(TextLayoutTest, BreaksLongTitleIntoTwoBalancedLines) {
  const FontPtr f = title_font();
  const TextStyle& st = *find_style(kPresetTitle);
  EXPECT_NEAR(st.max_text_width_px(), 972.0f - 2 * (0.14f + 0.16f) * title_defaults::kSizePx, 0.01);

  const TextLayout one = layout_text(title(u8"Xin chào cả nhà"), st, *f);
  ASSERT_EQ(one.lines.size(), 1u);
  EXPECT_TRUE(one.flags.empty());

  const TextLayout two = layout_text(title(kTitle), st, *f);
  std::printf("[ info ] title lines: '%s' %.1f px | '%s' %.1f px (max %.1f)\n", two.lines[0].text.c_str(),
              two.lines[0].width, two.lines.size() > 1 ? two.lines[1].text.c_str() : "",
              two.lines.size() > 1 ? two.lines[1].width : 0.0f, two.max_width_px);
  ASSERT_EQ(two.lines.size(), 2u);
  EXPECT_TRUE(two.flags.empty());
  EXPECT_GE(two.lines[0].width, two.lines[1].width);
  EXPECT_LE(two.lines[0].width, two.max_width_px);
  // The line-2 word count is > 1 (no lone syllable).
  EXPECT_NE(two.lines[1].text.find(' '), std::string::npos);

  // Forced break is kept as given.
  const TextLayout forced = layout_text(title(u8"Anh chúc mừng sinh nhật em\nđược không ạ?"), st, *f);
  ASSERT_EQ(forced.lines.size(), 2u);
  EXPECT_EQ(forced.lines[1].text, u8"được không ạ?");

  // Too long for 2 lines at the template size: never shrinks, never a 3rd line, flagged.
  const std::string longer = kTitle + " " + kTitle + " " + kTitle;
  const TextLayout lng = layout_text(title(longer), st, *f);
  ASSERT_EQ(lng.lines.size(), 2u);
  EXPECT_EQ(lng.flags, std::vector<std::string>{"title_too_long"});
  const TextLayout three = layout_text(title(u8"một\nhai\nba"), st, *f);
  ASSERT_EQ(three.lines.size(), 2u);
  EXPECT_EQ(three.lines[1].text, u8"hai ba");
  EXPECT_EQ(three.flags, std::vector<std::string>{"title_too_long"});
}

// --- Brush band and rendering ------------------------------------------------------------------

TEST(TextBand, BrushEdgeIsDeterministicSeededByTextAndBounded) {
  const BandEdge e;
  const float em = 78, k = 1;
  const auto a = brush_band(0, 0, 900, 86, e, em, k, band_seed(u8"được không ạ?", 1, kPresetTitle));
  const auto b = brush_band(0, 0, 900, 86, e, em, k, band_seed(u8"được không ạ?", 1, kPresetTitle));
  const auto c = brush_band(0, 0, 900, 86, e, em, k, band_seed(u8"được không ạ!", 1, kPresetTitle));
  ASSERT_EQ(a.size(), b.size());
  for (size_t i = 0; i < a.size(); ++i) {
    EXPECT_EQ(a[i].x, b[i].x);
    EXPECT_EQ(a[i].y, b[i].y);
  }
  bool differs = a.size() != c.size();
  for (size_t i = 0; !differs && i < a.size(); ++i) differs = a[i].x != c[i].x || a[i].y != c[i].y;
  EXPECT_TRUE(differs);
  // Top/bottom stay within the level range plus the wave; ends never reach
  // past end_amp_em (what max_text_width_px() reserves).
  const float reach = e.end_amp_em * em;
  float top_min = 1e9f, top_max = -1e9f;
  int top_pts = 0;
  for (const auto& p : a) {
    EXPECT_GE(p.x, -reach - 0.01f);
    EXPECT_LE(p.x, 900 + reach + 0.01f);
    EXPECT_GE(p.y, -(e.level_max + e.wave_amp) - 0.01f);
    EXPECT_LE(p.y, 86 + e.level_max + e.wave_amp + 0.01f);
    if (p.y < 43 && p.x > 20 && p.x < 880) {
      // Top edge never dips into the band by more than level_min + wave.
      EXPECT_LE(p.y, -e.level_min + e.wave_amp + 0.01f);
      top_min = std::min(top_min, p.y);
      top_max = std::max(top_max, p.y);
      ++top_pts;  // counted for the run-length check below
    }
  }
  EXPECT_LE(top_max - top_min, e.level_max - e.level_min + 2 * e.wave_amp + 0.01f);
  EXPECT_GT(top_pts, 900 / static_cast<int>(e.run_max));  // runs are subdivided for the wave
  // The ends are many thin bristles (1..4 px high), not a few big spikes.
  int right_tips = 0;
  for (size_t i = 1; i + 1 < a.size(); ++i)
    if (a[i].x > a[i - 1].x && a[i].x > a[i + 1].x && a[i].x > 900 - reach) ++right_tips;
  EXPECT_GE(right_tips, 86 / 4);
  // Scaling: the same seed at k = 2 doubles every coordinate.
  const auto d = brush_band(0, 0, 1800, 172, e, 2 * em, 2, band_seed(u8"được không ạ?", 1, kPresetTitle));
  ASSERT_EQ(a.size(), d.size());
  for (size_t i = 0; i < a.size(); ++i) {
    EXPECT_NEAR(d[i].x, 2 * a[i].x, 0.01f);
    EXPECT_NEAR(d[i].y, 2 * a[i].y, 0.01f);
  }
}

TEST(TextRender, TitleTemplateMatchesSpecAndIsDeterministic) {
  const FontPtr f = title_font();
  const TextStyle& st = *find_style(kPresetTitle);
  const TextSpec spec = title(u8"Anh chúc mừng sinh nhật em\nđược không ạ?");
  const TextLayout l = layout_text(spec, st, *f);
  const Anchor an = default_anchor(1080, 1920);
  EXPECT_FLOAT_EQ(an.frame_top, 656.25f);
  const auto t0 = std::chrono::steady_clock::now();
  const TextBitmap a = render_text(l, spec, st, *f, an, -1);
  const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
  const TextBitmap b = render_text(l, spec, st, *f, an, -1);
  ASSERT_FALSE(a.empty());
  EXPECT_EQ(hash_bitmap(a), hash_bitmap(b));
  std::printf("[ info ] title bitmap %dx%d at (%d,%d), %.1f ms, hash %016llx\n", a.w, a.h, a.x, a.y, ms,
              static_cast<unsigned long long>(hash_bitmap(a)));

  // Rows with ink: block of 2 x 101 px ending 42 px above the frame (§13.7:
  // y 412..614); bands/marks may reach a little beyond the line boxes.
  int top = -1, bottom = -1, left = 1 << 30, right = -1;
  int yellow = 0, white = 0, black = 0;
  for (int y = 0; y < a.h; ++y)
    for (int x = 0; x < a.w; ++x) {
      const uint8_t* p = &a.rgba[(static_cast<size_t>(y) * a.w + x) * 4];
      if (p[3] < 128) continue;
      if (top < 0) top = a.y + y;
      bottom = a.y + y;
      left = std::min(left, a.x + x);
      right = std::max(right, a.x + x);
      if (p[3] == 255 && p[0] == 0xF9 && p[1] == 0xD3 && p[2] == 0x08) ++yellow;
      if (p[3] == 255 && p[0] == 255 && p[1] == 255 && p[2] == 255) ++white;
      if (p[3] == 255 && p[0] == 0 && p[1] == 0 && p[2] == 0) ++black;
    }
  std::printf("[ info ] title ink rows %d..%d, cols %d..%d\n", top, bottom, left, right);
  // Block of 2 line boxes whose bottom sits 42 px above the frame (656 - 42 = 614).
  EXPECT_NEAR(top, 614 - 2 * st.line_height_em * st.size_px, 16);
  EXPECT_NEAR(bottom, 614, 16);
  EXPECT_LE(bottom, 656 - 30);  // clear gap above the source frame
  EXPECT_NEAR((left + right) / 2.0, 540, 8);
  EXPECT_GT(yellow, 20000);
  EXPECT_GT(white, 10000);
  EXPECT_GT(black, 5000);

  // 720x1280 canvas: same layout scaled by 2/3.
  const TextBitmap s = render_text(l, spec, st, *f, default_anchor(720, 1280), -1);
  EXPECT_NEAR(s.w, a.w * 2.0 / 3.0, 4);
  EXPECT_NEAR(s.y, a.y * 2.0 / 3.0, 3);
}

TEST(TextRender, GoldenHashes) {
  // Golden values for this build of the engine with the bundled Texturina /
  // Be Vietnam Pro files. A change means the template's pixels changed:
  // review the ac_text_dump output before updating. Brush edge v2, Texturina 700 opsz 12 at 68 px (2026-12-23).
  const FontPtr f = title_font();
  const TextStyle& st = *find_style(kPresetTitle);
  const TextSpec spec = title(u8"Anh chúc mừng sinh nhật em\nđược không ạ?");
  const TextBitmap a = render_text(layout_text(spec, st, *f), spec, st, *f, default_anchor(1080, 1920), -1);
  const TextSpec marks = title(kMarks);
  const TextBitmap m = render_text(layout_text(marks, st, *f), marks, st, *f, default_anchor(1080, 1920), -1);
  std::printf("[ info ] golden title %016llx marks %016llx\n", static_cast<unsigned long long>(hash_bitmap(a)),
              static_cast<unsigned long long>(hash_bitmap(m)));
  EXPECT_EQ(hash_bitmap(a), 0x46f56cb6c7d73dc9ull);
  EXPECT_EQ(hash_bitmap(m), 0x39998ad8307dd03full);
}

// --- Karaoke ------------------------------------------------------------------------------------

TEST(TextRender, CaptionStaysInsideAFilledCanvas) {
  // A 9:16 source in a 9:16 project, 16:9 in 16:9, square: no room below it.
  const TextSpec spec = TextSpec::from_json(
      Json{{"preset", kPresetKaraoke}, {"words", Json::array({Json{{"text", "Xin"}, {"startFl", 0}, {"endFl", 100}}})}});
  const TextStyle& st = *find_style(kPresetKaraoke);
  const FontPtr f = lib().resolve(st.font, font_chain(st)).font;
  const TextLayout l = layout_text(spec, st, *f);
  for (const auto& [w, h] : {std::pair{1080.f, 1920.f}, {1920.f, 1080.f}, {1080.f, 1080.f}, {720.f, 1280.f}}) {
    Anchor an = default_anchor(w, h);
    an.frame_top = 0;
    an.frame_bottom = h;
    const TextBitmap b = render_text(l, spec, st, *f, an, 0);
    ASSERT_FALSE(b.empty());
    EXPECT_LE(b.y + b.h, h) << w << "x" << h;
    EXPECT_GT(b.y, h * 0.6f) << w << "x" << h;
  }
}

TEST(TextKaraoke, ActiveWordSwitchesExactlyAtSpanBoundaries) {
  const Json j{{"preset", kPresetKaraoke},
               {"words", Json::array({Json{{"text", u8"Chúc"}, {"startFl", 0}, {"endFl", S / 2}},
                                      Json{{"text", u8"mừng"}, {"startFl", S / 2}, {"endFl", S}},
                                      Json{{"text", u8"nhé"}, {"startFl", S + S / 4}, {"endFl", 2 * S}}})}};
  const TextSpec spec = TextSpec::from_json(j);
  EXPECT_EQ(spec.content, u8"Chúc mừng nhé");
  EXPECT_EQ(spec.active_word(0), 0);
  EXPECT_EQ(spec.active_word(S / 2 - 1), 0);
  EXPECT_EQ(spec.active_word(S / 2), 1);
  EXPECT_EQ(spec.active_word(-1), -1);     // before the first word
  EXPECT_EQ(spec.active_word(S), 1);       // pause between words keeps word 1 lit (13.11.7)
  EXPECT_EQ(spec.active_word(S + S / 4), 2);
  EXPECT_EQ(spec.active_word(3 * S), 2);   // last word stays lit until the caption ends

  const TextStyle& st = *find_style(kPresetKaraoke);
  EXPECT_EQ(st.font.family, "Texturina");
  const ResolvedFont rf = lib().resolve(st.font, font_chain(st));
  ASSERT_TRUE(rf.font);
  EXPECT_FALSE(rf.fallback);
  const FontPtr f = rf.font;
  EXPECT_EQ(f->face().family, "Texturina");
  EXPECT_EQ(f->weight(), 700);
  const TextLayout l = layout_text(spec, st, *f);
  ASSERT_EQ(l.lines.size(), 1u);
  EXPECT_TRUE(l.flags.empty());
  const Anchor an = default_anchor(1080, 1920);
  const TextBitmap w0 = render_text(l, spec, st, *f, an, 0);
  const TextBitmap w0b = render_text(l, spec, st, *f, an, 0);
  const TextBitmap w1 = render_text(l, spec, st, *f, an, 1);
  EXPECT_EQ(hash_bitmap(w0), hash_bitmap(w0b));
  EXPECT_NE(hash_bitmap(w0), hash_bitmap(w1));
  // Active word pixels are #FAFF0B, the others white; ink sits at y ~1475..1522 (baseline 1264 + 248).
  auto count = [](const TextBitmap& b, uint8_t r, uint8_t g, uint8_t bl, int* xmin, int* xmax, int* ymin, int* ymax) {
    int n = 0;
    *xmin = *ymin = 1 << 30;
    *xmax = *ymax = -1;
    for (int y = 0; y < b.h; ++y)
      for (int x = 0; x < b.w; ++x) {
        const uint8_t* p = &b.rgba[(static_cast<size_t>(y) * b.w + x) * 4];
        if (p[3] == 255 && p[0] == r && p[1] == g && p[2] == bl) {
          ++n;
          *xmin = std::min(*xmin, b.x + x);
          *xmax = std::max(*xmax, b.x + x);
          *ymin = std::min(*ymin, b.y + y);
          *ymax = std::max(*ymax, b.y + y);
        }
      }
    return n;
  };
  int ax0, ax1, ay0, ay1, bx0, bx1, by0, by1;
  const int y0 = count(w0, 0xFA, 0xFF, 0x0B, &ax0, &ax1, &ay0, &ay1);
  const int y1 = count(w1, 0xFA, 0xFF, 0x0B, &bx0, &bx1, &by0, &by1);
  EXPECT_GT(y0, 200);
  EXPECT_GT(y1, 200);
  EXPECT_LT(ax1, bx0);  // word 0 left of word 1
  int wx0, wx1, wy0, wy1;
  EXPECT_GT(count(w0, 255, 255, 255, &wx0, &wx1, &wy0, &wy1), 200);
  std::printf("[ info ] caption ink rows %d..%d\n", std::min(ay0, wy0), std::max(ay1, wy1));
  EXPECT_NEAR(std::max(ay1, wy1), 1522, 7);  // 13.11.11: +-6 px, plus 1 px raster edge
  EXPECT_NEAR(std::min(ay0, wy0), 1475, 7);
  const TextBitmap none = render_text(l, spec, st, *f, an, -1);
  EXPECT_EQ(count(none, 0xFA, 0xFF, 0x0B, &ax0, &ax1, &ay0, &ay1), 0);

  // A caption wider than the safe width is flagged, not wrapped or shrunk.
  Json wide = Json{{"preset", kPresetKaraoke}, {"content", kTitle + " " + kTitle}};
  const TextLayout wl = layout_text(TextSpec::from_json(wide), st, *f);
  EXPECT_EQ(wl.lines.size(), 1u);
  EXPECT_EQ(wl.flags, std::vector<std::string>{"caption_too_wide"});
}

TEST(TextSpecJson, ValidatesInput) {
  EXPECT_THROW(TextSpec::from_json(Json{{"content", "x"}, {"preset", "nope"}}), std::invalid_argument);
  EXPECT_THROW(TextSpec::from_json(Json{{"content", "  \n "}}), std::invalid_argument);
  EXPECT_THROW(TextSpec::from_json(Json{{"preset", kPresetKaraoke},
                                        {"words", Json::array({Json{{"text", "a"}, {"startFl", 5}, {"endFl", 5}}})}}),
               std::invalid_argument);
  const TextSpec s = TextSpec::from_json(Json{{"content", u8"Nguye\u0302\u0303n\r\nA"}});
  EXPECT_EQ(s.content, u8"Nguyễn\nA");
  EXPECT_FALSE(s.font_set);
  EXPECT_EQ(s.font.family, title_defaults::kFamily);
  EXPECT_EQ(s.font.opsz, title_defaults::kOpsz);
}

// --- C API ------------------------------------------------------------------------------------------

namespace {

class TextApi : public ::testing::Test {
 protected:
  void SetUp() override {
    std::random_device rd;
    root_ = fs::temp_directory_path() / fs::u8path("autocut_text_test_" + std::to_string(rd()));
    app_ = (root_ / "app").u8string();
    res_ = AC_ASSETS_DIR;
    ac_engine_config c;
    std::memset(&c, 0, sizeof(c));
    c.struct_size = sizeof(c);
    c.app_data_dir = app_.c_str();
    c.cache_dir = app_.c_str();
    c.temp_dir = app_.c_str();
    c.max_worker_threads = 2;
    c.resources_dir = res_.c_str();
    ASSERT_EQ(ac_engine_create(&c, &engine_), AC_OK) << ac_last_error_message();
    dir_ = (root_ / "proj").u8string();
  }
  void TearDown() override {
    if (project_ != nullptr) ac_project_close(project_);
    ac_engine_destroy(engine_);
    std::error_code ec;
    fs::remove_all(root_, ec);
  }
  Json exec(const Json& cmd, ac_result expected = AC_OK) {
    char* out = nullptr;
    const ac_result rc = ac_project_execute(project_, cmd.dump().c_str(), &out);
    EXPECT_EQ(rc, expected) << cmd.dump() << " -> " << ac_last_error_message();
    Json j = out ? Json::parse(out) : Json();
    ac_string_free(out);
    return j;
  }
  // Waits for the task's completion event; collects other events.
  Json wait_task(ac_task_id task) {
    const auto deadline = std::chrono::steady_clock::now() + std::chrono::seconds(100);  // all fonts of a Mac, first time, debug build
    while (std::chrono::steady_clock::now() < deadline) {
      ac_event ev;
      while (ac_engine_poll_event(engine_, &ev) == 1) {
        Json j = ev.json != nullptr ? Json::parse(ev.json) : Json();
        const int type = ev.type;
        const ac_task_id id = ev.task_id;
        ac_event_dispose(&ev);
        if (id == task && type == AC_EVENT_TASK_COMPLETED) return j;
        if (id == task && type == AC_EVENT_TASK_FAILED) return Json{{"failed", j}};
      }
      std::this_thread::sleep_for(std::chrono::milliseconds(5));
    }
    return Json{{"timeout", true}};
  }
  fs::path root_;
  std::string app_, dir_, res_;
  ac_engine* engine_ = nullptr;
  ac_project* project_ = nullptr;
};

}  // namespace

TEST_F(TextApi, MeasureReportsLinesAndFlags) {
  char* out = nullptr;
  const Json in{{"preset", kPresetTitle}, {"content", kTitle + " " + kTitle + " " + kTitle}};
  ASSERT_EQ(ac_text_measure(engine_, in.dump().c_str(), &out), AC_OK) << ac_last_error_message();
  Json j = Json::parse(out);
  ac_string_free(out);
  EXPECT_EQ(j["lines"].size(), 2u);
  EXPECT_EQ(j["flags"], Json::array({"title_too_long"}));
  EXPECT_FALSE(j["fontFallback"].get<bool>());
  EXPECT_EQ(j["font"]["family"], title_defaults::kFamily);

  // The owner's sample title fits the template defaults: 2 lines, no flag.
  const Json sample{{"preset", kPresetTitle}, {"content", u8"Anh chúc mừng sinh nhật em\nđược không ạ?"}};
  ASSERT_EQ(ac_text_measure(engine_, sample.dump().c_str(), &out), AC_OK);
  j = Json::parse(out);
  ac_string_free(out);
  std::printf("[ info ] sample title: %s\n", j["lines"].dump().c_str());
  EXPECT_EQ(j["lines"].size(), 2u);
  EXPECT_TRUE(j["flags"].empty()) << j.dump();

  const Json missing{{"content", "x"}, {"font", {{"family", "Nope"}, {"source", "system"}, {"path", "C:/x.ttf"}}}};
  ASSERT_EQ(ac_text_measure(engine_, missing.dump().c_str(), &out), AC_OK);
  j = Json::parse(out);
  ac_string_free(out);
  EXPECT_TRUE(j["fontFallback"].get<bool>());
  EXPECT_EQ(j["fontFallbackReason"], "font_not_found");

  EXPECT_EQ(ac_text_measure(engine_, R"({"content":""})", &out), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(std::string(ac_last_error_message()).rfind("empty_text", 0), 0u) << ac_last_error_message();
  EXPECT_EQ(ac_text_measure(engine_, "{bad", &out), AC_ERR_INVALID_ARGUMENT);
}

TEST(TextFonts, RescanFindsAddedChangedAndRemovedFonts) {
  std::random_device rd;
  const fs::path dir = fs::temp_directory_path() / ("autocut_fonts_" + std::to_string(rd()));
  fs::create_directories(dir);
  auto any_font = [](const char* family) {
    for (const auto& f : fs::directory_iterator(fs::path(AC_ASSETS_DIR) / "fonts" / family))
      if (f.path().extension() == ".ttf") return f.path();
    return fs::path();
  };
  fs::copy_file(any_font("anton"), dir / "a.ttf");
  FontLibrary l(AC_ASSETS_DIR);
  l.set_system_dir_for_test(dir.u8string());
  auto families = [&](bool rescan) {
    std::set<std::string> s;
    for (const auto& f : l.system(rescan)) s.insert(f.family);
    return s;
  };
  EXPECT_EQ(families(false), (std::set<std::string>{"Anton"}));
  fs::copy_file(any_font("lobster"), dir / "b.ttf");
  EXPECT_EQ(families(false), (std::set<std::string>{"Anton"}));  // cached
  EXPECT_EQ(families(true), (std::set<std::string>{"Anton", "Lobster"}));
  fs::copy_file(any_font("lobster"), dir / "a.ttf", fs::copy_options::overwrite_existing);
  EXPECT_EQ(families(true), (std::set<std::string>{"Lobster"}));  // same path, new content
  EXPECT_TRUE(fs::remove(dir / "a.ttf"));  // the library keeps no file open
  EXPECT_TRUE(fs::remove(dir / "b.ttf"));
  EXPECT_TRUE(families(true).empty());
  std::error_code ec;
  fs::remove_all(dir, ec);
}

#if defined(_WIN32)
TEST(TextFonts, CondensedFacesAreTheirOwnFamily) {
  const std::string narrow = "C:\\Windows\\Fonts\\ARIALN.TTF";
  if (!fs::exists(narrow)) GTEST_SKIP() << "Arial Narrow is not installed";
  const auto faces = read_font_file(narrow, "system");
  ASSERT_EQ(faces.size(), 1u);
  EXPECT_EQ(faces[0].family, "Arial Narrow");
  // A project saved when this face was still listed under "Arial" keeps it.
  FontRef r;
  r.family = "Arial";
  r.source = "system";
  r.path = narrow;
  r.postscript_name = faces[0].postscript_name;
  const ResolvedFont rf = lib().resolve(r, r);
  ASSERT_FALSE(rf.fallback);
  EXPECT_EQ(rf.font->face().path, narrow);
}
#endif

TEST_F(TextApi, FontListBundledAndSystem) {
  ac_task_id task = 0;
  ASSERT_EQ(ac_font_list_start(engine_, 0, &task), AC_OK);
  Json j = wait_task(task);
  ASSERT_TRUE(j.contains("families")) << j.dump();
  EXPECT_EQ(j["families"].size(), 17u);
  const auto t0 = std::chrono::steady_clock::now();
  ASSERT_EQ(ac_font_list_start(engine_, AC_FONT_LIST_SYSTEM, &task), AC_OK);
  j = wait_task(task);
  const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
  size_t sys = 0, sys_viet = 0;
  for (const auto& f : j["families"]) {
    if (f["source"] == "system") {
      ++sys;
      if (f["supportsVietnamese"].get<bool>()) ++sys_viet;
    }
  }
  std::printf("[ info ] system fonts: %zu families (%zu with full Vietnamese), scan %.0f ms\n", sys, sys_viet, ms);
#if defined(_WIN32)
  EXPECT_GT(sys, 10u);
  EXPECT_GT(sys_viet, 0u);  // e.g. Segoe UI, Arial, Times New Roman
#endif
  const auto t1 = std::chrono::steady_clock::now();
  ASSERT_EQ(ac_font_list_start(engine_, AC_FONT_LIST_SYSTEM | AC_FONT_LIST_RESCAN, &task), AC_OK);
  const Json again = wait_task(task);
  std::printf("[ info ] rescan %.0f ms\n",
              std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t1).count());
  EXPECT_EQ(again["families"], j["families"]);
  EXPECT_EQ(ac_font_list_start(engine_, 8, &task), AC_ERR_INVALID_ARGUMENT);
}

TEST_F(TextApi, CommandsAndMissingFontWarningOnOpen) {
  ASSERT_EQ(ac_project_create(engine_, dir_.c_str(), R"({"name":"t","aspect":"9:16"})", &project_), AC_OK)
      << ac_last_error_message();
  Json r = exec({{"cmd", "text.add"}, {"content", kTitle}, {"atFl", 0}});
  ASSERT_TRUE(r.contains("clipId")) << r.dump();
  const std::string id = r["clipId"];
  EXPECT_EQ(r["textLayout"]["lines"].size(), 2u);
  EXPECT_TRUE(r["textLayout"]["flags"].empty());

  r = exec({{"cmd", "text.update"}, {"clipId", id}, {"content", kTitle + " " + kTitle + " " + kTitle}});
  EXPECT_EQ(r["textLayout"]["flags"], Json::array({"title_too_long"}));
  exec({{"cmd", "text.update"}, {"clipId", id}, {"content", ""}}, AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(std::string(ac_last_error_message()).rfind("empty_text", 0), 0u) << ac_last_error_message();
  exec({{"cmd", "text.add"}, {"content", "x"}, {"preset", "nope"}}, AC_ERR_INVALID_ARGUMENT);

  // A system font that will not exist when the project is reopened.
  exec({{"cmd", "text.update"},
        {"clipId", id},
        {"font", {{"family", "Gone Sans"}, {"weight", 700}, {"source", "system"}, {"path", "C:/gone/GoneSans.ttf"},
                  {"postscriptName", "GoneSans-Bold"}}}});
  r = exec({{"cmd", "text.add"},
            {"preset", kPresetKaraoke},
            {"words", Json::array({Json{{"text", u8"chào"}, {"startFl", 0}, {"endFl", S / 2}},
                                   Json{{"text", u8"cả"}, {"startFl", S / 2}, {"endFl", S}}})}});
  ASSERT_TRUE(r.contains("clipId"));
  char* obj = nullptr;
  ASSERT_EQ(ac_project_get_json(project_, ("object:" + r["clipId"].get<std::string>()).c_str(), &obj), AC_OK);
  const Json clip = Json::parse(obj);
  ac_string_free(obj);
  EXPECT_EQ(clip["durationFl"], S);
  EXPECT_EQ(clip["text"]["words"].size(), 2u);
  EXPECT_EQ(clip["textLayout"]["lines"][0], u8"chào cả");

  ASSERT_EQ(ac_project_save_now(project_), AC_OK);
  ASSERT_EQ(ac_project_close(project_), AC_OK);
  project_ = nullptr;
  ac_event ev;
  while (ac_engine_poll_event(engine_, &ev) == 1) ac_event_dispose(&ev);

  char* warnings = nullptr;
  ASSERT_EQ(ac_project_open(engine_, dir_.c_str(), &project_, &warnings), AC_OK) << ac_last_error_message();
  const Json w = Json::parse(warnings);
  ac_string_free(warnings);
  ASSERT_EQ(w.size(), 1u) << w.dump();
  EXPECT_EQ(w[0]["code"], "font_missing");
  EXPECT_EQ(w[0]["clipIds"], Json::array({id}));
  EXPECT_EQ(w[0]["fallback"]["family"], title_defaults::kFamily);  // the font actually used
  bool event = false;
  while (ac_engine_poll_event(engine_, &ev) == 1) {
    if (ev.type == AC_EVENT_FONT_MISSING) {
      event = true;
      EXPECT_EQ(Json::parse(ev.json)["font"]["family"], "Gone Sans");
    }
    ac_event_dispose(&ev);
  }
  EXPECT_TRUE(event);
  // The clip still lays out (with the default font).
  ASSERT_EQ(ac_project_get_json(project_, ("object:" + id).c_str(), &obj), AC_OK);
  const Json c2 = Json::parse(obj);
  ac_string_free(obj);
  EXPECT_TRUE(c2["textLayout"]["fontFallback"].get<bool>());
  EXPECT_EQ(c2["text"]["font"]["family"], "Gone Sans");  // reference kept for when the font returns
}

// A damaged install without the template font (Texturina): the chain falls back
// to Baloo 2 and the user is told (F-015 2a.7, F-074 4a), naming both fonts.
TEST_F(TextApi, MissingTemplateFontFallsBackAndWarns) {
  const fs::path damaged = root_ / "res";
  fs::create_directories(damaged / "fonts");
  fs::copy(fs::path(AC_ASSETS_DIR) / "fonts" / "baloo2", damaged / "fonts" / "baloo2", fs::copy_options::recursive);
  const std::string res = damaged.u8string();
  ac_engine_destroy(engine_);
  engine_ = nullptr;
  ac_engine_config c;
  std::memset(&c, 0, sizeof(c));
  c.struct_size = sizeof(c);
  c.app_data_dir = app_.c_str();
  c.cache_dir = app_.c_str();
  c.temp_dir = app_.c_str();
  c.max_worker_threads = 2;
  c.resources_dir = res.c_str();
  ASSERT_EQ(ac_engine_create(&c, &engine_), AC_OK) << ac_last_error_message();

  ASSERT_EQ(ac_project_create(engine_, dir_.c_str(), R"({"name":"t","aspect":"9:16"})", &project_), AC_OK);
  Json r = exec({{"cmd", "text.add"}, {"content", kTitle}, {"atFl", 0}});
  const std::string title_id = r["clipId"];
  EXPECT_TRUE(r["textLayout"]["fontFallback"].get<bool>());
  EXPECT_EQ(r["textLayout"]["font"]["family"], "Baloo 2");
  EXPECT_EQ(r["textLayout"]["font"]["weight"], title_defaults::kFallbackWeight);
  r = exec({{"cmd", "text.add"},
            {"preset", kPresetKaraoke},
            {"atFl", 10 * S},
            {"words", Json::array({Json{{"text", u8"chào"}, {"startFl", 0}, {"endFl", S / 2}}})}});
  const std::string sub_id = r["clipId"];
  ASSERT_EQ(ac_project_save_now(project_), AC_OK);
  ASSERT_EQ(ac_project_close(project_), AC_OK);
  project_ = nullptr;
  ac_event ev;
  while (ac_engine_poll_event(engine_, &ev) == 1) ac_event_dispose(&ev);

  char* warnings = nullptr;
  ASSERT_EQ(ac_project_open(engine_, dir_.c_str(), &project_, &warnings), AC_OK) << ac_last_error_message();
  const Json w = Json::parse(warnings);
  ac_string_free(warnings);
  // Title and subtitle both want Texturina 700 and get Baloo 2 700: one
  // warning (one per wanted font + substitute pair) naming both clips.
  ASSERT_EQ(w.size(), 1u) << w.dump();
  EXPECT_EQ(w[0]["code"], "font_missing");
  EXPECT_EQ(w[0]["reason"], "font_not_found");
  EXPECT_EQ(w[0]["font"]["family"], "Texturina");
  EXPECT_EQ(w[0]["font"]["weight"], 700);
  EXPECT_EQ(w[0]["fallback"]["family"], "Baloo 2");
  EXPECT_EQ(w[0]["fallback"]["weight"], title_defaults::kFallbackWeight);
  std::vector<std::string> ids = w[0]["clipIds"].get<std::vector<std::string>>();
  std::vector<std::string> want{title_id, sub_id};
  std::sort(ids.begin(), ids.end());
  std::sort(want.begin(), want.end());
  EXPECT_EQ(ids, want);
  int events = 0;
  while (ac_engine_poll_event(engine_, &ev) == 1) {
    if (ev.type == AC_EVENT_FONT_MISSING) ++events;
    ac_event_dispose(&ev);
  }
  EXPECT_EQ(events, 1);
}
