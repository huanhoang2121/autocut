// F-004: canvas background — command and storage (every build), pictures of the
// renderer that preview and export share (Windows + FFmpeg).
#include <gtest/gtest.h>

#include <array>
#include <cmath>
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <functional>
#include <random>

#include "model/background.h"
#include "model_test_util.h"
#include "render/layout.h"
#if defined(_WIN32) && defined(AC_HAVE_FFMPEG)
#include "render/timeline_renderer.h"
#endif

namespace ac::model {
namespace {

using testing::F30;
using testing::S;

const Json kBlack{{"type", "color"}, {"color", "#000000"}, {"rgba", "#000000FF"}};
Json blur(int px) { return Json{{"type", "blur"}, {"blur", px}}; }
Json color(const char* c) { return Json{{"type", "color"}, {"color", c}}; }

class BackgroundModel : public testing::ModelTest {
 protected:
  Json set(Json background, Json ids = nullptr) {
    Json c{{"cmd", "background.set"}, {"background", std::move(background)}};
    if (!ids.is_null()) c["clipIds"] = std::move(ids);
    return ok(c);
  }
};

TEST_F(BackgroundModel, ProjectAndClipBackgrounds) {
  EXPECT_EQ(doc()->settings.background, kBlack);
  const std::string v = add_video("a", 5 * S);
  const std::string a = append(v), b = append(v), c = append(v);
  set(color("#1e90ff"));
  EXPECT_EQ(doc()->settings.background, (Json{{"type", "color"}, {"color", "#1E90FF"}, {"rgba", "#1E90FFFF"}}));
  const Json r = set(blur(60), {b});
  EXPECT_EQ(r["count"], 1);
  EXPECT_EQ(r["skipped"], 0);
  EXPECT_EQ(to_json(clip(b))["background"], blur(60));
  EXPECT_FALSE(to_json(clip(a)).contains("background"));
  // The change lies exactly on the cut.
  EXPECT_EQ(background_at(*doc(), 5 * S - 1).type, BackgroundType::Color);
  EXPECT_EQ(background_at(*doc(), 5 * S).type, BackgroundType::Blur);
  EXPECT_EQ(background_at(*doc(), 10 * S - 1).blur, 60);
  EXPECT_EQ(background_at(*doc(), 10 * S).color, "#1E90FF");
  EXPECT_TRUE(same_document(document_from_json(to_json(*doc())), *doc()));
  // Copies keep it.
  const std::string d = ok({{"cmd", "clip.duplicate"}, {"clipId", b}})["clipId"];
  const std::string e = ok({{"cmd", "clip.split"}, {"clipId", b}, {"atFl", 6 * S}})["rightId"];
  for (const auto& id : {b, d, e}) EXPECT_EQ(clip_background(clip(id)), blur(60));
  // "For every clip" = both commands in one transaction.
  ASSERT_EQ(session_.begin_transaction("background", false, nullptr), AC_OK);
  set(color("#FFFFFF"));
  set(nullptr, {a, b, c, d, e});
  ASSERT_EQ(session_.commit_transaction(nullptr), AC_OK);
  EXPECT_TRUE(clip_background(clip(b)).is_null());
  session_.undo(nullptr);
  EXPECT_EQ(clip_background(clip(b)), blur(60));
  EXPECT_EQ(background_at(*doc(), 0).color, "#1E90FF");
  set(nullptr);
  EXPECT_EQ(doc()->settings.background, kBlack);
}

TEST_F(BackgroundModel, OnlyClipsOfTheMainTrack) {
  const std::string v = add_video("a", 5 * S);
  const std::string a = append(v), o = insert(v, 0, "overlay");
  const Json r = set(blur(40), {a, o});
  EXPECT_EQ(r["count"], 1);
  EXPECT_EQ(r["skipped"], 1);
  fails({{"cmd", "background.set"}, {"clipIds", {o}}, {"background", nullptr}}, AC_ERR_INVALID_ARGUMENT, "not_main_track");
  // On an overlay track it waits until the clip comes back.
  append(v);
  const std::string track = track_of(o);
  ok({{"cmd", "clip.move"}, {"clipId", a}, {"toTrackId", track}, {"atFl", 20 * S}});
  EXPECT_EQ(clip_background(clip(a)), blur(40));
  EXPECT_EQ(background_at(*doc(), 0).type, BackgroundType::Color);
  ok({{"cmd", "clip.move"}, {"clipId", a}, {"toTrackId", "t_main"}, {"atFl", 0}});
  EXPECT_EQ(background_at(*doc(), 0).type, BackgroundType::Blur);
}

TEST_F(BackgroundModel, BadValues) {
  const std::string v = add_video("a", 5 * S), i = add_image("i");
  const std::string a = append(v);
  const auto bad = [&](Json b, ac_result code = AC_ERR_INVALID_ARGUMENT, const char* why = "bad_background") {
    fails({{"cmd", "background.set"}, {"background", b}}, code, why);
    fails({{"cmd", "background.set"}, {"clipIds", {a}}, {"background", b}}, code, why);
  };
  bad("red");
  bad(Json::object());
  bad({{"type", 3}});
  bad({{"type", "video"}});
  bad(color("red"));
  bad(color("#12345"));
  bad({{"type", "color"}});
  bad(blur(101));
  bad(blur(-1));
  bad({{"type", "blur"}, {"blur", "x"}});
  bad({{"type", "image"}});
  bad({{"type", "image"}, {"mediaId", v}});
  bad({{"type", "image"}, {"mediaId", "nope"}}, AC_ERR_NOT_FOUND, "media_not_found");
  fails({{"cmd", "background.set"}}, AC_ERR_INVALID_ARGUMENT, "bad_background");
  set({{"type", "image"}, {"mediaId", i}});
  EXPECT_EQ(background_at(*doc(), 0).media_id, i);
  set({{"type", "blur"}});
  EXPECT_EQ(doc()->settings.background, blur(40));
}

TEST_F(BackgroundModel, OlderFilesStayReadable) {
  Json j = to_json(*doc());
  j["settings"]["background"] = Json{{"type", "color"}, {"rgba", "#C04020FF"}};
  const Document old = document_from_json(j);
  EXPECT_EQ(old.settings.background["color"], "#C04020");
  EXPECT_EQ(background_at(old, 0).color, "#C04020");
  j["settings"]["background"] = Json{{"type", "gradient"}, {"stops", 3}};  // from a later version
  const Document later = document_from_json(j);
  EXPECT_EQ(later.settings.background["stops"], 3);
  EXPECT_EQ(background_at(later, 0).color, "#000000");
  j["settings"].erase("background");
  EXPECT_EQ(background_at(document_from_json(j), 0).color, "#000000");
  j["settings"]["background"] = nullptr;
  EXPECT_EQ(background_at(document_from_json(j), 0).color, "#000000");
}

TEST_F(BackgroundModel, ImportedRangeBringsThePicture) {
  const std::string v = add_video("a", 5 * S), i = add_image("i");
  const std::string a = append(v);
  add_image("unused");
  set({{"type", "image"}, {"mediaId", i}}, {a});
  Session other(make_empty_document("p2", "x"), 7);
  const ExecResult r = other.execute(
      {{"cmd", "project.import_range"}, {"document", to_json(*doc())}, {"startFl", 0}, {"endFl", 2 * S}});
  ASSERT_EQ(r.code, AC_OK) << r.error;
  EXPECT_NE(other.snapshot()->find_media(i), nullptr);
  EXPECT_EQ(other.snapshot()->media.size(), 2u);
}

TEST(CoverQuad, FillsTheCanvasForEveryTurn) {
  for (const double turn : {0.0, 44.0, 46.0, 90.0, -90.0, 180.0, 271.0, -360.0}) {
    for (const int stream : {0, 90}) {
      const render::Quad q = render::cover_quad(false, false, turn, 1080, 1920, 1920, 1080, stream);
      double l = 1e9, r = -1e9, t = 1e9, b = -1e9;
      for (const auto& p : q.pos) {
        l = std::min(l, p.x);
        r = std::max(r, p.x);
        t = std::min(t, p.y);
        b = std::max(b, p.y);
      }
      EXPECT_LT(l, 1e-6);
      EXPECT_GT(r, 1080 - 1e-6);
      EXPECT_LT(t, 1e-6);
      EXPECT_GT(b, 1920 - 1e-6);
      EXPECT_TRUE(std::fabs(r - l - 1080) < 1e-6 || std::fabs(b - t - 1920) < 1e-6) << turn;  // no larger than needed
      EXPECT_NEAR(l + r, 1080, 1e-6);
      EXPECT_NEAR(t + b, 1920, 1e-6);
    }
  }
}

#if defined(_WIN32) && defined(AC_HAVE_FFMPEG)

using Rgb = std::array<int, 3>;

// Uncompressed PNG.
void write_png(const std::filesystem::path& path, int w, int h, int channels, const std::function<std::array<int, 4>(int, int)>& px) {
  std::string raw;
  for (int y = 0; y < h; ++y) {
    raw += '\0';
    for (int x = 0; x < w; ++x) {
      const auto p = px(x, y);
      for (int c = 0; c < channels; ++c) raw += static_cast<char>(p[static_cast<size_t>(c)]);
    }
  }
  const auto be = [](uint32_t v) {
    std::string s;
    for (int i = 3; i >= 0; --i) s += static_cast<char>(v >> (8 * i) & 255);
    return s;
  };
  std::string z = "\x78\x01";
  uint32_t a = 1, b = 0;
  for (const unsigned char c : raw) {
    a = (a + c) % 65521;
    b = (b + a) % 65521;
  }
  for (size_t i = 0; i < raw.size(); i += 65535) {
    const size_t n = std::min<size_t>(65535, raw.size() - i);
    z += static_cast<char>(i + n == raw.size());
    z += static_cast<char>(n & 255);
    z += static_cast<char>(n >> 8);
    z += static_cast<char>(~n & 255);
    z += static_cast<char>(~n >> 8 & 255);
    z.append(raw, i, n);
  }
  z += be(b << 16 | a);
  std::ofstream f(path, std::ios::binary);
  f << std::string("\x89PNG\r\n\x1a\n", 8);
  const auto chunk = [&](std::string body) {
    uint32_t crc = 0xffffffffu;
    for (const unsigned char c : body) {
      crc ^= c;
      for (int k = 0; k < 8; ++k) crc = crc & 1 ? 0xedb88320u ^ crc >> 1 : crc >> 1;
    }
    f << be(static_cast<uint32_t>(body.size()) - 4) << body << be(~crc);
  };
  chunk("IHDR" + be(static_cast<uint32_t>(w)) + be(static_cast<uint32_t>(h)) + '\x08' + (channels == 4 ? '\x06' : '\x02') +
        std::string(3, '\0'));
  chunk("IDAT" + z);
  chunk("IEND");
}

struct Image {
  int w = 0, h = 0;
  std::vector<uint8_t> px;
  Rgb at(int x, int y) const {
    const uint8_t* p = &px[(static_cast<size_t>(y) * w + x) * 4];
    return {p[0], p[1], p[2]};
  }
};

class BackgroundPicture : public testing::ModelTest {
 protected:
  void SetUp() override {
    std::random_device rd;
    dir_ = std::filesystem::temp_directory_path() / ("autocut_bg_" + std::to_string(rd()));
    std::filesystem::create_directories(dir_);
    std::string msg;
    gfx_ = gfx::D3D11Context::create(0, &msg);
    ASSERT_TRUE(gfx_) << msg;
    comp_ = std::make_unique<gfx::Compositor>();
    ASSERT_TRUE(comp_->init(*gfx_, &msg)) << msg;
    renderer_ = std::make_unique<render::TimelineRenderer>(*gfx_, *comp_);
  }
  void TearDown() override {
    renderer_.reset();
    comp_.reset();
    gfx_.reset();
    std::error_code ec;
    std::filesystem::remove_all(dir_, ec);
  }
  std::string picture(const std::string& name, int w, int h, const std::function<std::array<int, 4>(int, int)>& px,
                      int channels = 3) {
    write_png(dir_ / (name + ".png"), w, h, channels, px);
    return add_image(name);
  }
  Image draw(int w = 1080, int h = 1920, int64_t t = 0) {
    std::string msg;
    auto target = comp_->make_target(w, h, false, &msg);
    renderer_->render(*doc(), t, *target, [this](const MediaRef& m) { return path_of(m); }, false, &stats_);
    Image img{w, h, std::vector<uint8_t>(static_cast<size_t>(w) * h * 4)};
    EXPECT_TRUE(comp_->read_rgba(*target, img.px.data(), w * 4, &msg)) << msg;
    return img;
  }
  std::string path_of(const MediaRef& m) const {
    if (m.fingerprint == "video") return (std::filesystem::u8path(AC_TEST_FIXTURES_DIR) / "media" / "h264_aac_320x180_2s.mp4").u8string();
    return (dir_ / (m.fingerprint + ".png")).u8string();
  }
  void background(Json b, Json ids = nullptr) {
    Json c{{"cmd", "background.set"}, {"background", std::move(b)}};
    if (!ids.is_null()) c["clipIds"] = std::move(ids);
    ok(c);
  }
  static void expect_rgb(const Rgb& a, const Rgb& b, int tolerance, const char* where) {
    for (size_t i = 0; i < 3; ++i) EXPECT_NEAR(a[i], b[i], tolerance) << where << " channel " << i;
  }

  std::filesystem::path dir_;
  std::unique_ptr<gfx::D3D11Context> gfx_;
  std::unique_ptr<gfx::Compositor> comp_;
  std::unique_ptr<render::TimelineRenderer> renderer_;
  render::RenderStats stats_;
};

std::array<int, 4> brick(int, int) { return {0xC0, 0x40, 0x20, 255}; }

TEST_F(BackgroundPicture, ColourAndPerClip) {
  const std::string m = picture("brick", 320, 180, brick);
  append(m);
  const std::string b = append(m);
  expect_rgb(draw().at(540, 100), {0, 0, 0}, 0, "default");
  background(color("#1E90FF"));
  Image i = draw();
  expect_rgb(i.at(5, 5), {0x1E, 0x90, 0xFF}, 0, "top");
  expect_rgb(i.at(540, 1900), {0x1E, 0x90, 0xFF}, 0, "bottom");
  expect_rgb(i.at(540, 960), {0xC0, 0x40, 0x20}, 1, "picture");
  background(color("#00FF00"), {b});
  expect_rgb(draw(270, 480, 3 * S - F30).at(9, 9), {0x1E, 0x90, 0xFF}, 0, "last frame of clip 1");
  expect_rgb(draw(270, 480, 3 * S).at(9, 9), {0, 255, 0}, 0, "first frame of clip 2");
  expect_rgb(draw(270, 480, 99 * S).at(9, 9), {0, 255, 0}, 0, "past the end");
}

TEST_F(BackgroundPicture, BlurOfAPlainColourCoversEverything) {
  append(picture("brick", 320, 180, brick));
  for (const int px : {0, 1, 5, 40, 64, 65, 100}) {
    background(blur(px));
    for (const auto& [w, h] : {std::pair{1080, 1920}, std::pair{270, 480}}) {
      const Image i = draw(w, h);
      for (const auto& [x, y] : {std::pair{0, 0}, std::pair{w - 1, 0}, std::pair{0, h - 1}, std::pair{w - 1, h - 1},
                                 std::pair{w / 2, 3}, std::pair{w / 2, h / 3}})
        expect_rgb(i.at(x, y), {0xC0, 0x40, 0x20}, 1, "corner");
    }
  }
}

// 10 .. 90 % of the way from black to white along row y.
double edge_width(const Image& i, int y) {
  const auto cross = [&](double level) {
    for (int x = 1; x < i.w; ++x) {
      const double a = i.at(x - 1, y)[0], b = i.at(x, y)[0];
      if (a < level && b >= level) return x - 1 + (level - a) / (b - a);
    }
    return -1e9;
  };
  return cross(229.5) - cross(25.5);
}

TEST_F(BackgroundPicture, BlurWidthIsTheSigmaAtEverySize) {
  append(picture("edge", 1920, 1080, [](int x, int) { return x < 960 ? std::array<int, 4>{0, 0, 0, 255} : std::array<int, 4>{255, 255, 255, 255}; }));
  for (const int px : {5, 12, 40, 70, 100}) {
    background(blur(px));
    const double want = 2.563 * px;
    const double full = edge_width(draw(1080, 1920), 200);
    const double uhd = edge_width(draw(2160, 3840), 400);
    const double half = edge_width(draw(540, 960), 100);
    std::printf("[ blur ] %3d px: 10-90%% edge %.1f (want %.1f), at 2160: %.1f, at 540: %.1f\n", px, full, want, uhd, half);
    EXPECT_NEAR(full / want, 1.0, 0.08) << px;
    EXPECT_NEAR(uhd / want / 2, 1.0, 0.08) << px;
    EXPECT_NEAR(half / want * 2, 1.0, 0.10) << px;
  }
}

TEST_F(BackgroundPicture, BlurShowsTheWholeSourceWhateverTheCrop) {
  // Left third red, middle green, right blue; 9:16 covers with the middle.
  const std::string a = append(picture("bars", 1920, 1080, [](int x, int) {
    return x < 640 ? std::array<int, 4>{255, 0, 0, 255} : x < 1280 ? std::array<int, 4>{0, 255, 0, 255} : std::array<int, 4>{0, 0, 255, 255};
  }));
  background(blur(20), {a});
  expect_rgb(draw().at(540, 100), {0, 255, 0}, 2, "whole");
  ok({{"cmd", "clip.set_crop"}, {"clipId", a}, {"rect", {{"x", 0}, {"y", 0}, {"w", 0.3}, {"h", 0.3}}}});
  ok({{"cmd", "clip.set_transform"}, {"clipId", a}, {"x", 0.2}, {"scale", 0.5}});
  expect_rgb(draw().at(540, 100), {0, 255, 0}, 2, "cropped");
  // Turned by about 90 degrees: the background turns too (red on top).
  ok({{"cmd", "clip.set_transform"}, {"clipId", a}, {"x", 0}, {"rotationDeg", 85}});
  expect_rgb(draw().at(540, 60), {255, 0, 0}, 2, "turned, top");
  expect_rgb(draw().at(540, 1860), {0, 0, 255}, 2, "turned, bottom");
  ok({{"cmd", "clip.set_transform"}, {"clipId", a}, {"flipH", true}});
  expect_rgb(draw().at(540, 60), {0, 0, 255}, 2, "flipped, top");
  // Regions: whole and upright again.
  ok({{"cmd", "layout.set"}, {"clipId", a},
      {"regions", Json::array({{{"src", {{"x", 0}, {"y", 0}, {"w", 0.2}, {"h", 1}}}, {"box", {{"x", 0.25}, {"y", 0.4}, {"w", 0.5}, {"h", 0.2}}}}})}});
  const Image i = draw();
  expect_rgb(i.at(540, 100), {0, 255, 0}, 2, "regions, background");
  expect_rgb(i.at(540, 960), {255, 0, 0}, 2, "regions, layer");
}

TEST_F(BackgroundPicture, PictureCoversTheCanvasCentred) {
  const std::string clip = append(picture("brick", 320, 180, brick));
  const std::string bg = picture("bg", 1200, 1200, [](int x, int y) {
    const bool dot = std::abs(x - 600) < 20 && std::abs(y - 100) < 20;
    if (dot) return std::array<int, 4>{255, 255, 255, 255};
    return std::array<int, 4>{0, 0, 200, y > 1100 ? 0 : 255};  // see-through at the bottom
  }, 4);
  background({{"type", "image"}, {"mediaId", bg}});
  const Image i = draw();
  // 1200 -> 1920: the dot of 40 px at (600, 100) is 64 px at (540, 160).
  int l = 1080, r = 0, t = 1920, b = 0;
  for (int y = 0; y < 600; ++y)
    for (int x = 0; x < 1080; ++x)
      if (i.at(x, y)[0] > 128) {
        l = std::min(l, x);
        r = std::max(r, x);
        t = std::min(t, y);
        b = std::max(b, y);
      }
  EXPECT_NEAR((l + r) / 2.0, 540, 2);
  EXPECT_NEAR((t + b) / 2.0, 160, 2);
  EXPECT_NEAR(r - l, 63, 2);
  EXPECT_NEAR(b - t, 63, 2);
  expect_rgb(i.at(2, 2), {0, 0, 200}, 1, "corner");
  expect_rgb(i.at(540, 1850), {0, 0, 0}, 0, "see-through part");
  expect_rgb(i.at(540, 960), {0xC0, 0x40, 0x20}, 1, "clip above it");
  ok({{"cmd", "project.set_aspect"}, {"aspect", "16:9"}});
  ok({{"cmd", "clip.set_transform"}, {"clipId", clip}, {"scale", 0.5}});
  expect_rgb(draw(1920, 1080).at(2, 2), {0, 0, 200}, 1, "wide canvas");
  // Lost file: black, the rest is drawn.
  const std::string gone = add_image("gone");
  background({{"type", "image"}, {"mediaId", gone}});
  const Image lost = draw(1920, 1080);
  expect_rgb(lost.at(2, 2), {0, 0, 0}, 0, "no picture");
  expect_rgb(lost.at(960, 540), {0xC0, 0x40, 0x20}, 1, "clip without its background");
}

TEST_F(BackgroundPicture, BlurAndClipShowTheSameFrame) {
  append(add_video("video", 2 * S));
  background(blur(40));
  // Mean brightness of the background follows the picture from frame to frame.
  const auto mean = [](const Image& i, int y0, int y1) {
    double s = 0;
    for (int y = y0; y < y1; ++y)
      for (int x = 0; x < i.w; ++x) s += i.at(x, y)[1];
    return s / ((y1 - y0) * i.w);
  };
  const Image a = draw(270, 480, 0), b = draw(270, 480, S);
  EXPECT_GT(mean(a, 0, 100), 5);
  EXPECT_GT(mean(b, 380, 480), 5);
  EXPECT_TRUE(stats_.any);
  // Back to the first frame: exactly the first picture again.
  EXPECT_EQ(draw(270, 480, 0).px, a.px);
  ok({{"cmd", "track.set_hidden"}, {"trackId", "t_main"}, {"hidden", true}});
  expect_rgb(draw(270, 480).at(9, 9), {0, 0, 0}, 0, "hidden track");
}

#endif

}  // namespace
}  // namespace ac::model
