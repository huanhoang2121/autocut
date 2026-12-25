// Pictures drawn by the renderer that preview and export share (Windows +
// FFmpeg only): PNG sources written by the test, pixels read back.
#pragma once

#include "model_test_util.h"

#if defined(_WIN32) && defined(AC_HAVE_FFMPEG)

#include <array>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <functional>
#include <memory>
#include <random>
#include <string>
#include <vector>

#include "render/timeline_renderer.h"

namespace ac::model::testing {

using Rgb = std::array<int, 3>;

// Uncompressed PNG.
inline void write_png(const std::filesystem::path& path, int w, int h, int channels, const std::function<std::array<int, 4>(int, int)>& px) {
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

class PictureTest : public ModelTest {
 protected:
  void SetUp() override {
    std::random_device rd;
    dir_ = std::filesystem::temp_directory_path() / ("autocut_pic_" + std::to_string(rd()));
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
  static void expect_rgb(const Rgb& a, const Rgb& b, int tolerance, const char* where) {
    for (size_t i = 0; i < 3; ++i) EXPECT_NEAR(a[i], b[i], tolerance) << where << " channel " << i;
  }

  std::filesystem::path dir_;
  std::unique_ptr<gfx::D3D11Context> gfx_;
  std::unique_ptr<gfx::Compositor> comp_;
  std::unique_ptr<render::TimelineRenderer> renderer_;
  render::RenderStats stats_;
};

}  // namespace ac::model::testing

#endif
