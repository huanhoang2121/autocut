// F-016 text motion and F-031 overlays: pixels of the renderer that preview and
// export share.
#include "picture_test_util.h"

#if defined(_WIN32) && defined(AC_HAVE_FFMPEG)

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <cstdlib>

#include "text/font.h"
#include "text/text_layer.h"

namespace ac::model {
namespace {

using testing::F30;
using testing::Image;
using testing::Rgb;
using testing::S;

int64_t ms(int64_t v) { return S * v / 1000; }

struct Bounds {
  int x0 = 1 << 30, y0 = 1 << 30, x1 = -1, y1 = -1;  // inclusive
  double cx() const { return (x0 + x1 + 1) / 2.0; }
  double cy() const { return (y0 + y1 + 1) / 2.0; }
  double w() const { return x1 - x0 + 1; }
  double h() const { return y1 - y0 + 1; }
};

template <class F>
Bounds bounds_of(const Image& i, F&& hit) {
  Bounds b;
  for (int y = 0; y < i.h; ++y)
    for (int x = 0; x < i.w; ++x)
      if (hit(i.at(x, y))) {
        b.x0 = std::min(b.x0, x);
        b.x1 = std::max(b.x1, x);
        b.y0 = std::min(b.y0, y);
        b.y1 = std::max(b.y1, y);
      }
  return b;
}
// The band colour (#F9D308) drawn at `opacity` over black, from 40% coverage up.
auto yellow_at(double opacity) {
  return [k = opacity](const Rgb& c) { return c[0] > 100 * k && c[1] > 85 * k && c[2] < 60 * k && c[0] - c[2] > 80 * k; };
}
const auto yellow = yellow_at(1);

class MotionPicture : public testing::PictureTest {
 protected:
  void SetUp() override {
    PictureTest::SetUp();
    if (renderer_) renderer_->set_fonts(std::make_shared<text::FontLibrary>(AC_ASSETS_DIR));
  }
  // A black main track: text is all there is to see.
  void black(int64_t dur = 5 * S) {
    const std::string m = picture("black", 32, 18, [](int, int) { return std::array<int, 4>{0, 0, 0, 255}; });
    ok({{"cmd", "clip.insert"}, {"mediaId", m}, {"durationFl", dur}});
  }
  std::string text(const std::string& content, int64_t dur) {
    return ok({{"cmd", "text.add"}, {"preset", text::kPresetTitle}, {"content", content}, {"atFl", 0}, {"durationFl", dur}})["clipId"];
  }
  void motion(const std::string& id, const char* side, Json m) {
    ok({{"cmd", "text.set_motion"}, {"clipIds", {id}}, {side, std::move(m)}});
  }
  static double mean_diff(const Image& a, const Image& b) {
    double sum = 0;
    for (size_t i = 0; i < a.px.size(); ++i) sum += std::abs(int{a.px[i]} - int{b.px[i]});
    return sum / static_cast<double>(a.px.size());
  }
};

// F-016 AC 1 and 2: the middle of the strokes at half and at full.
TEST_F(MotionPicture, FadeIn) {
  black();
  const std::string t = text("Mờ dần", 3 * S);
  const Image still = draw(1080, 1920, S);
  EXPECT_EQ(draw(1080, 1920, 0).px, still.px);  // no motion: whole from the first frame
  EXPECT_EQ(draw(1080, 1920, 3 * S - F30).px, still.px);
  motion(t, "in", {{"kind", "fade"}, {"durationFl", ms(400)}});
  const Image half = draw(1080, 1920, ms(200)), full = draw(1080, 1920, ms(400));
  EXPECT_EQ(full.px, still.px);
  int cores = 0;
  for (size_t i = 0; i < still.px.size(); i += 4) {
    if (still.px[i] == 255 && still.px[i + 1] == 255 && still.px[i + 2] == 255) {
      ++cores;
      for (size_t k = 0; k < 3; ++k) ASSERT_NEAR(half.px[i + k], 128, 8);
    }
  }
  EXPECT_GT(cores, 2000);
  const Image first = draw(1080, 1920, 0);
  EXPECT_LT(bounds_of(first, [](const Rgb& c) { return c[0] > 3; }).x1, 0);  // starts from nothing
}

// AC 6.
TEST_F(MotionPicture, FadeOut) {
  black();
  const std::string t = text("Mờ dần", 3 * S);
  const Image still = draw(1080, 1920, S);
  motion(t, "out", {{"kind", "fade"}, {"durationFl", ms(500)}});
  EXPECT_EQ(draw(1080, 1920, ms(2500) - F30).px, still.px);
  const Image half = draw(1080, 1920, ms(2750));
  double sum = 0, n = 0;
  for (size_t i = 0; i < still.px.size(); i += 4)
    if (still.px[i] == 255 && still.px[i + 2] == 255) {
      sum += half.px[i];
      ++n;
    }
  EXPECT_NEAR(sum / n / 255, 0.5, 0.03);
}

// AC 3, and every other direction.
TEST_F(MotionPicture, Slide) {
  black();
  const std::string t = text("Trượt lên", 3 * S);
  const Bounds at = bounds_of(draw(1080, 1920, S), yellow);
  const struct {
    const char* dir;
    double dx, dy;
  } dirs[] = {{"up", 0, -1}, {"down", 0, 1}, {"left", -1, 0}, {"right", 1, 0}};
  for (const auto& d : dirs) {
    motion(t, "in", {{"kind", "slide"}, {"dir", d.dir}, {"durationFl", ms(400)}});
    motion(t, "out", {{"kind", "slide"}, {"dir", d.dir}, {"durationFl", ms(400)}});
    Bounds b = bounds_of(draw(1080, 1920, ms(200)), yellow_at(0.5));
    EXPECT_NEAR(b.cx() - at.cx(), -15 * d.dx, 2) << d.dir;
    EXPECT_NEAR(b.cy() - at.cy(), -15 * d.dy, 2) << d.dir;
    EXPECT_NEAR(b.w(), at.w(), 2) << d.dir;
    b = bounds_of(draw(1080, 1920, ms(400)), yellow);
    EXPECT_NEAR(b.cy(), at.cy(), 0) << d.dir;
    b = bounds_of(draw(1080, 1920, ms(2800)), yellow_at(0.5));
    EXPECT_NEAR(b.cx() - at.cx(), 15 * d.dx, 2) << d.dir;
    EXPECT_NEAR(b.cy() - at.cy(), 15 * d.dy, 2) << d.dir;
  }
  // The same place at a quarter of the size.
  motion(t, "in", {{"kind", "slide"}, {"dir", "up"}, {"durationFl", ms(400)}});
  const Bounds half_size = bounds_of(draw(540, 960, ms(200)), yellow_at(0.5));
  EXPECT_NEAR(half_size.cy() * 2, at.cy() + 15, 2);
}

// AC 4.
TEST_F(MotionPicture, Zoom) {
  black();
  const std::string t = text("Phóng to", 3 * S);
  const Bounds at = bounds_of(draw(1080, 1920, S), yellow);
  motion(t, "in", {{"kind", "zoom"}, {"durationFl", ms(400)}});
  const Bounds b = bounds_of(draw(1080, 1920, ms(200)), yellow_at(0.5));
  EXPECT_NEAR(b.w(), at.w() * 0.975, 3);
  EXPECT_NEAR(b.h(), at.h() * 0.975, 3);
  EXPECT_NEAR(b.cx(), at.cx(), 2);
  EXPECT_NEAR(b.cy(), at.cy(), 2);
}

// AC 5: seven of fourteen characters, exactly where they end up.
TEST_F(MotionPicture, Type) {
  black();
  const std::string id = text("Nguyễn Đắk Lắk", 3 * S);
  const Image still = draw(1080, 1920, S);
  motion(id, "in", {{"kind", "type"}, {"durationFl", S}});
  const Image half = draw(1080, 1920, ms(500));
  // Where the parts are in the finished text.
  text::FontLibrary lib(AC_ASSETS_DIR);
  const text::TextStyle& st = *text::find_style(text::kPresetTitle);
  const text::FontPtr f = lib.resolve(st.font, text::font_chain(st)).font;
  const text::TextSpec spec = text::TextSpec::from_json({{"preset", text::kPresetTitle}, {"content", "Nguyễn Đắk Lắk"}});
  const text::TextLayout l = text::layout_text(spec, st, *f);
  ASSERT_EQ(l.lines.size(), 1u);
  EXPECT_EQ(l.letters(), 14);
  EXPECT_EQ(l.lines[0].glyphs[7].letter, 7);
  const double origin = 540 - (l.lines[0].ink_x0 + l.lines[0].ink_x1) / 2;
  const int seam = static_cast<int>(origin + l.lines[0].glyphs[6].x + 2);  // in the space
  const auto white = [](const Rgb& c) { return c[0] > 250 && c[1] > 250 && c[2] > 250; };
  int left = 0, wrong = 0, right = 0;
  for (int y = 0; y < 1920; ++y)
    for (int x = 0; x < 1080; ++x) {
      if (x < seam) {
        left += white(half.at(x, y));
        for (size_t k = 0; k < 3; ++k) wrong += std::abs(half.at(x, y)[k] - still.at(x, y)[k]) > 1;
      } else {
        right += white(half.at(x, y));
      }
    }
  EXPECT_GT(left, 2000);
  EXPECT_EQ(wrong, 0);
  EXPECT_EQ(right, 0);
  // The band is there from the start, in full.
  const Bounds band = bounds_of(still, yellow), first = bounds_of(draw(1080, 1920, 0), yellow);
  EXPECT_NEAR(first.w(), band.w(), 1);
  EXPECT_NEAR(first.h(), band.h(), 1);
  // Letters are added to the picture one by one: at the end it is the finished
  // text up to rounding.
  const Image end = draw(1080, 1920, S);
  int off_by = 0;
  for (size_t i = 0; i < still.px.size(); ++i) off_by = std::max(off_by, std::abs(int{end.px[i]} - int{still.px[i]}));
  EXPECT_LE(off_by, 1);

  // No frame shows part of a letter: each count draws a prefix of the glyphs
  // whose letters all have every mark.
  for (int n = 0; n <= 14; ++n) {
    std::vector<int> on(14, 0), off(14, 0);
    for (const auto& g : l.lines[0].glyphs) ++(g.letter < n ? on : off)[static_cast<size_t>(g.letter)];
    for (size_t k = 0; k < 14; ++k) EXPECT_TRUE(on[k] == 0 || off[k] == 0);
  }
}

// AC 8 in pixels: both sides of the cut are the untouched picture.
TEST_F(MotionPicture, NothingMovesAtACut) {
  black();
  const std::string t = text("Liền mạch", 4 * S);
  const Image still = draw(1080, 1920, 2 * S);
  motion(t, "in", {{"kind", "zoom"}});
  motion(t, "out", {{"kind", "fade"}});
  ok({{"cmd", "clip.split"}, {"clipId", t}, {"atFl", 2 * S}});
  EXPECT_EQ(draw(1080, 1920, 2 * S - F30).px, still.px);
  EXPECT_EQ(draw(1080, 1920, 2 * S).px, still.px);
}

// AC 9: letters keep their place on the bands.
TEST_F(MotionPicture, TwoLinesMoveAsOneBlock) {
  black();
  const std::string t = text("Hai dòng chữ\ncó dải nền", 3 * S);
  const auto letters_at = [](double k) { return [k](const Rgb& c) { return std::min({c[0], c[1], c[2]}) > 128 * k; }; };
  const Image still = draw(1080, 1920, S);
  const Bounds band = bounds_of(still, yellow), ink = bounds_of(still, letters_at(1));
  for (const char* kind : {"slide", "zoom"}) {
    motion(t, "in", {{"kind", kind}, {"durationFl", ms(400)}});
    const double k = std::string(kind) == "zoom" ? 0.975 : 1;
    const Image i = draw(1080, 1920, ms(200));
    const Bounds b = bounds_of(i, yellow_at(0.5)), n = bounds_of(i, letters_at(0.5));
    EXPECT_NEAR((n.x0 - b.x0) / k, ink.x0 - band.x0, 1.5) << kind;
    EXPECT_NEAR((n.y0 - b.y0) / k, ink.y0 - band.y0, 1.5) << kind;
    EXPECT_NEAR((b.x1 - n.x1) / k, band.x1 - ink.x1, 1.5) << kind;
    EXPECT_NEAR((b.y1 - n.y1) / k, band.y1 - ink.y1, 1.5) << kind;
  }
}

// The edge of a moving band has no dark or light seam: over a yellow canvas
// it can only be yellow.
TEST_F(MotionPicture, MovingTextHasNoSeam) {
  black();
  ok({{"cmd", "background.set"}, {"background", {{"type", "color"}, {"color", "#F9D308"}}}});
  const std::string t = text("Viền", 3 * S);
  motion(t, "in", {{"kind", "slide"}, {"dir", "left"}, {"durationFl", 2 * S}});
  const Image i = draw(1080, 1920, ms(1100));  // between pixels
  // The white letters are half see-through at this moment.
  const Bounds ink = bounds_of(i, [](const Rgb& c) { return c[2] > 100; });
  ASSERT_GT(ink.y0, 320);
  ASSERT_GT(ink.y1, ink.y0);
  int off = 0;  // rows of the band above the letters
  for (int y = 300; y < ink.y0 - 12; ++y)
    for (int x = 0; x < 1080; ++x)
      for (size_t k = 0; k < 3; ++k) off = std::max(off, std::abs(i.at(x, y)[k] - Rgb{0xF9, 0xD3, 0x08}[k]));
  EXPECT_LE(off, 1);
}

// AC 12 needs the reference machines; this is one number for this one.
TEST_F(MotionPicture, BenchFiveMovingTexts) {
  if (std::getenv("AC_BENCH_MOTION") == nullptr) GTEST_SKIP() << "set AC_BENCH_MOTION=1 to run";
  ok({{"cmd", "clip.insert"}, {"mediaId", add_video("video", 2 * S)}});
  std::vector<std::string> ids;
  for (int i = 0; i < 5; ++i) ids.push_back(text("Chữ động số " + std::to_string(i) + "\nchạy cùng một lúc", 2 * S));
  std::string msg;
  auto target = comp_->make_target(1080, 1920, false, &msg);
  const auto run = [&](const char* label) {
    std::vector<double> each;
    for (int i = 0; i < 60; ++i) {
      const auto t0 = std::chrono::steady_clock::now();
      renderer_->render(*doc(), i * F30, *target, [this](const MediaRef& m) { return path_of(m); }, false, &stats_);
      each.push_back(std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count());
    }
    each.erase(each.begin());  // fonts and decoder
    std::sort(each.begin(), each.end());
    std::printf("[ bench ] %-10s median %.2f ms, p95 %.2f ms, max %.2f ms per 1080x1920 frame\n", label, each[each.size() / 2],
                each[each.size() * 95 / 100], each.back());
  };
  run("still");
  run("still");
  for (const char* kind : {"fade", "slide", "zoom", "type"}) {
    for (const auto& id : ids) motion(id, "in", {{"kind", kind}, {"durationFl", 2 * S}});
    run(kind);
  }
}

// ---------------------------------------------------------------------------
class OverlayPicture : public MotionPicture {
 protected:
  std::string plain(const char* name, Rgb c, int w = 1920, int h = 1080) {
    return picture(name, w, h, [c](int, int) { return std::array<int, 4>{c[0], c[1], c[2], 255}; });
  }
  std::string add(const std::string& media, int64_t at = 0) {
    return ok({{"cmd", "overlay.add"}, {"mediaId", media}, {"atFl", at}})["clipId"];
  }
  void probe_size(const std::string&, int, int) {}
};

// F-031 AC 1 and 2, in pixels. The helper's probes say 800 x 600, so the
// pictures have that shape here; the exact numbers of the AC are in the model test.
TEST_F(OverlayPicture, SitsInTheCorner) {
  black();
  add(plain("white", {255, 255, 255}, 800, 600));
  const auto lit = [](const Rgb& c) { return c[0] > 127; };
  Bounds b = bounds_of(draw(), lit);
  EXPECT_NEAR(b.x0, 662, 1);
  EXPECT_NEAR(b.y0, 40, 1);
  EXPECT_NEAR(b.w(), 378, 1);
  EXPECT_NEAR(b.h(), 283.5, 1);
  b = bounds_of(draw(540, 960), lit);
  EXPECT_NEAR(b.x0, 331, 1);
  EXPECT_NEAR(b.y0, 20, 1);
}

// AC 3: transparent pixels hide black, white or green; none of it may show.
TEST_F(OverlayPicture, NoFringeAroundATransparentLogo) {
  const Rgb under{0xC0, 0x40, 0x20};
  append(plain("under", under));
  ok({{"cmd", "background.set"}, {"background", {{"type", "color"}, {"color", "#C04020"}}}});
  const Image bare = draw();
  int n = 0;
  for (const Rgb& hidden : {Rgb{0, 0, 0}, Rgb{255, 255, 255}, Rgb{0, 255, 0}}) {
    // A disc of the colour below: the picture may not change at all.
    const auto disc = [&](const Rgb& ink) {
      return picture("logo" + std::to_string(n++), 800, 600, [=](int x, int y) {
        const bool in = (x - 400) * (x - 400) + (y - 300) * (y - 300) < 250 * 250;
        const Rgb& c = in ? ink : hidden;
        return std::array<int, 4>{c[0], c[1], c[2], in ? 255 : 0};
      }, 4);
    };
    const std::string id = add(disc(under));
    int off = 0;
    for (const double scale : {0.1, 0.35, 0.9, 2.0}) {
      ok({{"cmd", "clip.set_transform"}, {"clipId", id}, {"scale", scale}, {"rotationDeg", scale * 40}});
      const Image i = draw();
      for (size_t k = 0; k < i.px.size(); ++k) off = std::max(off, std::abs(int{i.px[k]} - int{bare.px[k]}));
    }
    EXPECT_LE(off, 2);
    ok({{"cmd", "clip.delete"}, {"clipIds", {id}}});
    // White ink: every pixel lies between the colour below and white.
    const std::string w = add(disc({255, 255, 255}));
    const Image i = draw();
    for (int y = 0; y < 400; ++y)
      for (int x = 600; x < 1080; ++x) {
        const Rgb c = i.at(x, y);
        const double a = (c[0] - under[0]) / double(255 - under[0]);
        ASSERT_GE(c[0], under[0] - 1);
        for (size_t k = 1; k < 3; ++k) ASSERT_NEAR(c[k], under[k] + a * (255 - under[k]), 4) << x << "," << y;
      }
    EXPECT_EQ(i.at(851, 181), (Rgb{255, 255, 255}));
    EXPECT_EQ(i.at(670, 45), bare.at(670, 45));
    ok({{"cmd", "clip.delete"}, {"clipIds", {w}}});
  }
}

// AC 4.
TEST_F(OverlayPicture, Opacity) {
  black();
  const std::string id = add(plain("white", {255, 255, 255}, 800, 600));
  ok({{"cmd", "clip.set_opacity"}, {"clipIds", {id}}, {"opacity", 0.5}});
  expect_rgb(draw().at(850, 180), {128, 128, 128}, 1, "half");
  ok({{"cmd", "clip.set_opacity"}, {"clipIds", {id}}, {"opacity", 0}});
  EXPECT_LT(bounds_of(draw(), [](const Rgb& c) { return c[0] > 0; }).x1, 0);
  ok({{"cmd", "clip.set_opacity"}, {"clipIds", {id}}, {"opacity", 1}});
  expect_rgb(draw().at(850, 180), {255, 255, 255}, 0, "whole");
}

// The main clip fades onto the canvas; text and blur stay as they were.
TEST_F(OverlayPicture, MainClipFadesOntoTheCanvas) {
  const std::string main = append(plain("white", {255, 255, 255}));
  text("Tiêu đề", 3 * S);
  ok({{"cmd", "background.set"}, {"background", {{"type", "blur"}, {"blur", 40}}}});
  const Image before = draw();
  ok({{"cmd", "clip.set_opacity"}, {"clipIds", {main}}, {"opacity", 0.3}});
  EXPECT_EQ(draw().px, before.px);  // its own blur shows through, just as white
  ok({{"cmd", "background.set"}, {"background", {{"type", "color"}, {"color", "#102030"}}}});
  ok({{"cmd", "clip.set_opacity"}, {"clipIds", {main}}, {"opacity", 1}});
  const Bounds title = bounds_of(draw(), yellow);
  ok({{"cmd", "clip.set_opacity"}, {"clipIds", {main}}, {"opacity", 0}});
  const Image gone = draw();
  expect_rgb(gone.at(540, 960), {0x10, 0x20, 0x30}, 0, "canvas");
  EXPECT_EQ(bounds_of(gone, yellow).y0, title.y0);  // the title keeps its place
  EXPECT_EQ(bounds_of(gone, yellow).y1, title.y1);
}

// F-064 regions over each other: one picture that fades, not two.
TEST_F(OverlayPicture, RegionsFadeAsOneBlock) {
  const std::string m = picture("two", 1920, 1080, [](int x, int) {
    return x < 960 ? std::array<int, 4>{255, 0, 0, 255} : std::array<int, 4>{0, 255, 0, 255};
  });
  const std::string id = append(m);
  const auto region = [](double sx, double x, double y) {
    return Json{{"src", {{"x", sx}, {"y", 0}, {"w", 0.4}, {"h", 1}}}, {"box", {{"x", x}, {"y", y}, {"w", 0.5}, {"h", 0.5}}}, {"fit", "fill"}, {"radius", 40}};
  };
  ok({{"cmd", "layout.set"}, {"clipId", id}, {"regions", {region(0, 0.1, 0.1), region(0.6, 0.3, 0.3)}}});
  ok({{"cmd", "background.set"}, {"background", {{"type", "color"}, {"color", "#0000FF"}}}});
  const Image whole = draw();
  ok({{"cmd", "clip.set_opacity"}, {"clipIds", {id}}, {"opacity", 0.5}});
  const Image half = draw();
  expect_rgb(half.at(200, 300), {128, 0, 128}, 1, "red alone");
  expect_rgb(half.at(500, 900), {0, 128, 128}, 1, "overlap: no red shines through");
  expect_rgb(half.at(800, 1400), {0, 128, 128}, 1, "green alone");
  expect_rgb(half.at(5, 5), {0, 0, 255}, 0, "canvas");
  int off = 0;  // everywhere, corners too: halfway between canvas and picture
  for (size_t i = 0; i < whole.px.size(); i += 4)
    for (size_t k = 0; k < 3; ++k)
      off = std::max(off, std::abs(2 * half.px[i + k] - whole.px[i + k] - (k == 2 ? 255 : 0)));
  EXPECT_LE(off, 3);
}

// AC 5 and 6.
TEST_F(OverlayPicture, LayersInOrder) {
  append(plain("grey", {90, 90, 90}));
  const std::string a = add(plain("red", {255, 0, 0}, 800, 600)), b = add(plain("green", {0, 255, 0}, 800, 600));
  ok({{"cmd", "overlay.place"}, {"clipIds", {a, b}}, {"anchor", "t"}});
  ok({{"cmd", "clip.set_transform"}, {"clipIds", {a, b}}, {"scale", 0.9}, {"y", -0.25}});
  text("Trên cùng", 3 * S);
  const Rgb kGreen{0, 255, 0}, kRed{255, 0, 0};
  Image i = draw();
  EXPECT_EQ(i.at(540, 200), kGreen);
  const Bounds title = bounds_of(i, yellow);
  ok({{"cmd", "overlay.reorder"}, {"clipId", a}, {"to", "top"}});
  i = draw();
  EXPECT_EQ(i.at(540, 200), kRed);
  EXPECT_NEAR(bounds_of(i, yellow).w(), title.w(), 4);  // text stays above both
  ok({{"cmd", "overlay.reorder"}, {"clipId", a}, {"to", "down"}});
  EXPECT_EQ(draw().at(540, 200), kGreen);
}

// AC 10: corners and border are canvas pixels, whatever the clip does.
TEST_F(OverlayPicture, FrameKeepsItsThickness) {
  black();
  const std::string id = add(plain("red", {255, 0, 0}, 800, 600));
  ok({{"cmd", "overlay.place"}, {"clipIds", {id}}, {"anchor", "c"}});
  ok({{"cmd", "clip.set_frame"}, {"clipIds", {id}}, {"radius", 60}, {"border", 8}, {"borderColor", "#FFFFFF"}});
  const auto check = [&](const char* what) {
    SCOPED_TRACE(what);
    const Image i = draw();
    const Bounds all = bounds_of(i, [](const Rgb& c) { return c[0] > 127; });
    const Bounds red = bounds_of(i, [](const Rgb& c) { return c[0] > 127 && c[1] < 127; });
    EXPECT_NEAR(red.x0 - all.x0, 8, 1);
    EXPECT_NEAR(all.x1 - red.x1, 8, 1);
    EXPECT_NEAR(red.y0 - all.y0, 8, 1);
    // The corner circle, on the row 10 px below the top edge.
    int first = 0;
    while (first < i.w && i.at(first, all.y0 + 10)[0] < 128) ++first;
    const double expect = 60 - std::sqrt(60.0 * 60 - 49.5 * 49.5);
    EXPECT_NEAR(first - all.x0, expect, 2);
    EXPECT_LT(i.at(all.x0 + 12, all.y0 + 12)[0], 128);  // 60*(1-0.707) = 17.6 on the diagonal
    EXPECT_GT(i.at(all.x0 + 20, all.y0 + 20)[0], 127);
  };
  check("default size");
  ok({{"cmd", "clip.set_transform"}, {"clipId", id}, {"scale", 0.8}});
  check("scaled");
  ok({{"cmd", "clip.set_crop"}, {"clipId", id}, {"rect", {{"x", 0.2}, {"y", 0.1}, {"w", 0.5}, {"h", 0.7}}}});
  check("cropped");
  // The preview at half size agrees with the export at full size.
  const auto lit = [](const Rgb& c) { return c[0] > 127; };
  const Bounds big = bounds_of(draw(), lit), half_size = bounds_of(draw(540, 960), lit);
  EXPECT_NEAR(half_size.x0 * 2, big.x0, 2);
  EXPECT_NEAR(half_size.y0 * 2, big.y0, 2);
  // Turned: still a border all around, still round corners.
  ok({{"cmd", "clip.set_transform"}, {"clipId", id}, {"rotationDeg", 90}});
  const Image i = draw();
  const Bounds all = bounds_of(i, lit), red = bounds_of(i, [](const Rgb& c) { return c[0] > 127 && c[1] < 127; });
  EXPECT_NEAR(red.x0 - all.x0, 8, 1);
  EXPECT_NEAR(red.y0 - all.y0, 8, 1);
  EXPECT_LT(i.at(all.x0 + 12, all.y0 + 12)[0], 128);
}

TEST_F(OverlayPicture, BorderOfASeeThroughPictureIsSolid) {
  black();
  const std::string m = picture("empty", 800, 600, [](int, int) { return std::array<int, 4>{0, 0, 0, 0}; }, 4);
  const std::string id = add(m);
  ok({{"cmd", "overlay.place"}, {"clipIds", {id}}, {"anchor", "c"}});
  ok({{"cmd", "clip.set_frame"}, {"clipIds", {id}}, {"border", 10}, {"borderColor", "#00FF00"}});
  const Image i = draw();
  const Bounds b = bounds_of(i, [](const Rgb& c) { return c[1] > 127; });
  EXPECT_EQ(i.at(b.x0 + 5, 960), (Rgb{0, 255, 0}));
  EXPECT_EQ(i.at(540, 960), (Rgb{0, 0, 0}));
  for (int x = b.x0; x < b.x0 + 14; ++x) EXPECT_EQ(i.at(x, 960)[0] + i.at(x, 960)[2], 0);
}

}  // namespace
}  // namespace ac::model

#endif
