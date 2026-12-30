// F-062: the picture of one file and the sound of another in one MP4.
// AUTOCUT_REMUX_VIDEO / AUTOCUT_REMUX_AUDIO=<files>: also measures a long pair.
#include <gtest/gtest.h>

#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <random>
#include <string>
#include <thread>

#include <nlohmann/json.hpp>

#include "autocut_engine.h"
#include "core/flicks.h"
#include "media/probe.h"
#include "media/remux.h"

using namespace std::chrono_literals;
namespace fs = std::filesystem;
using Json = nlohmann::json;

namespace {

constexpr int64_t S = ac::core::kFlicksPerSecond;

std::string fixture(const char* name) { return (fs::u8path(AC_TEST_FIXTURES_DIR) / "media" / name).u8string(); }

class RemuxTest : public ::testing::Test {
 protected:
  void SetUp() override {
    std::random_device rd;
    root_ = fs::temp_directory_path() / fs::u8path(u8"be_ghép_" + std::to_string(rd()));
    fs::create_directories(root_ / "out");
    const std::string app = (root_ / "app").u8string(), cache = (root_ / "cache").u8string(), temp = (root_ / "temp").u8string();
    ac_engine_config c;
    std::memset(&c, 0, sizeof(c));
    c.struct_size = sizeof(c);
    c.app_data_dir = app.c_str();
    c.cache_dir = cache.c_str();
    c.temp_dir = temp.c_str();
    c.log_level = AC_LOG_WARN;
    c.max_worker_threads = 2;
    ASSERT_EQ(ac_engine_create(&c, &engine_), AC_OK) << ac_last_error_message();
  }
  void TearDown() override {
    if (engine_ != nullptr) ac_engine_destroy(engine_);
    std::error_code ec;
    fs::remove_all(root_, ec);
  }
  std::string out(const char* name) const { return (root_ / "out" / fs::u8path(name)).u8string(); }
  size_t files() const {
    return static_cast<size_t>(std::distance(fs::directory_iterator(root_ / "out"), fs::directory_iterator()));
  }

  fs::path root_;
  ac_engine* engine_ = nullptr;
};

#if !defined(AC_HAVE_FFMPEG)

TEST_F(RemuxTest, NeedsFfmpeg) {
  ac_task_id id = 7;
  EXPECT_EQ(ac_media_remux_start(engine_, "[\"a.mp4\"]", out("a.mp4").c_str(), &id), AC_ERR_NOT_IMPLEMENTED);
  EXPECT_EQ(id, 0u);
}

#else

using ac::media::remux_media;
using ac::media::RemuxOutcome;

Json probe(const std::string& path) {
  ac::core::CancelToken token;
  const auto p = ac::media::probe_media(path, token);
  EXPECT_EQ(p.code, AC_OK) << p.message;
  return Json::parse(p.json, nullptr, false);
}

TEST_F(RemuxTest, PictureOfOneSoundOfTheOther) {
  ac::core::CancelToken token;
  // The first file has sound of its own: that one is taken, the second is not.
  // So the two halves are made first, as a site would serve them.
  const std::string v = out("hình.mp4"), a = out("tiếng.m4a"), both = out("đủ.mp4");
  RemuxOutcome o = remux_media({{fixture("h264_rot90_1s.mp4")}, v}, token, nullptr);
  ASSERT_EQ(o.code, AC_OK) << o.message;
  EXPECT_EQ(Json::parse(o.json)["audioFl"], 0);
  o = remux_media({{v, fixture("h264_bframes_2s.mp4")}, both}, token, nullptr);
  ASSERT_EQ(o.code, AC_OK) << o.message;
  const Json j = Json::parse(o.json);
  EXPECT_NEAR(static_cast<double>(j["videoFl"].get<int64_t>()) / S, 1.0, 0.05);
  EXPECT_NEAR(static_cast<double>(j["audioFl"].get<int64_t>()) / S, 2.0, 0.05);
  EXPECT_EQ(j["durationFl"], j["audioFl"]);
  EXPECT_EQ(j["path"], both);
  EXPECT_EQ(j["bytes"], static_cast<int64_t>(fs::file_size(fs::u8path(both))));
  const Json p = probe(both);
  EXPECT_EQ(p["video"]["codec"], "h264");
  EXPECT_EQ(p["video"]["rotation"], 270);  // side data goes along
  EXPECT_EQ(p["audio"]["codec"], "aac");
}

// B-frames: the order of the pictures and their times stay as they were.
TEST_F(RemuxTest, KeepsTimes) {
  ac::core::CancelToken token;
  for (const char* name : {"h264_bframes_2s.mp4", "hevc_opengop_2s.mp4", "h264_aac_320x180_2s.mp4"}) {
    const std::string to = out(name);
    double last = 0;
    const RemuxOutcome o = remux_media({{fixture(name)}, to}, token, [&](double p) { last = p; });
    ASSERT_EQ(o.code, AC_OK) << name << ": " << o.message;
    const Json was = probe(fixture(name)), is = probe(to);
    EXPECT_EQ(is["video"]["codec"], was["video"]["codec"]) << name;
    EXPECT_EQ(is["video"]["width"], was["video"]["width"]) << name;
    EXPECT_NEAR(static_cast<double>(is["durationFl"].get<int64_t>()) / S,
                static_cast<double>(was["durationFl"].get<int64_t>()) / S, 0.03) << name;
    EXPECT_LE(last, 1.0);
  }
}

TEST_F(RemuxTest, LeavesNothingBehind) {
  ac::core::CancelToken token;
  const std::string src = fixture("h264_aac_320x180_2s.mp4"), to = out("x.mp4");
  EXPECT_EQ(remux_media({{out("none.mp4")}, to}, token, nullptr).code, AC_ERR_NOT_FOUND);
  EXPECT_EQ(files(), 0u);
  {
    std::ofstream f(fs::u8path(out("bad.mp4")), std::ios::binary);
    f << "not a video at all, only some words";
  }
  EXPECT_NE(remux_media({{src, out("bad.mp4")}, to}, token, nullptr).code, AC_OK);
  EXPECT_EQ(files(), 1u);
  EXPECT_EQ(remux_media({{src}, out("bad.mp4")}, token, nullptr).message.rfind("target_exists", 0), 0u);
  EXPECT_EQ(fs::file_size(fs::u8path(out("bad.mp4"))), 35u);
  ac::core::CancelSource off;
  off.cancel();
  EXPECT_EQ(remux_media({{src}, to}, off.token(), nullptr).code, AC_ERR_CANCELLED);
  EXPECT_EQ(files(), 1u);
}

TEST_F(RemuxTest, Task) {
  ac_task_id id = 0;
  for (const char* bad : {"", "{}", "[]", "[1]", "[\"\"]", "[\"a\",\"b\",\"c\"]"}) {
    EXPECT_EQ(ac_media_remux_start(engine_, bad, out("t.mp4").c_str(), &id), AC_ERR_INVALID_ARGUMENT) << bad;
    EXPECT_EQ(std::string(ac_last_error_message()).rfind("bad_params", 0), 0u);
  }
  const std::string in = Json::array({fixture("h264_bframes_2s.mp4")}).dump();
  EXPECT_EQ(ac_media_remux_start(engine_, in.c_str(), "", &id), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_media_remux_start(engine_, in.c_str(), nullptr, &id), AC_ERR_INVALID_ARGUMENT);
  ASSERT_EQ(ac_media_remux_start(engine_, in.c_str(), out("t.mp4").c_str(), &id), AC_OK) << ac_last_error_message();
  const auto end = std::chrono::steady_clock::now() + 30s;
  int32_t type = -1;
  Json j;
  while (std::chrono::steady_clock::now() < end && type != AC_EVENT_TASK_COMPLETED && type != AC_EVENT_TASK_FAILED) {
    ac_event ev;
    if (ac_engine_poll_event(engine_, &ev) != 1) {
      std::this_thread::sleep_for(2ms);
      continue;
    }
    if (ev.task_id == id) {
      type = ev.type;
      if (ev.json != nullptr) j = Json::parse(ev.json, nullptr, false);
    }
    ac_event_dispose(&ev);
  }
  ASSERT_EQ(type, AC_EVENT_TASK_COMPLETED) << j.dump();
  EXPECT_EQ(j["path"], out("t.mp4"));
  EXPECT_EQ(files(), 1u);
}

TEST_F(RemuxTest, Speed) {
  const char* v = std::getenv("AUTOCUT_REMUX_VIDEO");
  const char* a = std::getenv("AUTOCUT_REMUX_AUDIO");
  if (v == nullptr || a == nullptr) GTEST_SKIP() << "AUTOCUT_REMUX_VIDEO / _AUDIO not set";
  ac::core::CancelToken token;
  const auto t = std::chrono::steady_clock::now();
  const RemuxOutcome o = remux_media({{v, a}, out("long.mp4")}, token, nullptr);
  ASSERT_EQ(o.code, AC_OK) << o.message;
  std::printf("[ info ] %.2f s, %s\n", std::chrono::duration<double>(std::chrono::steady_clock::now() - t).count(), o.json.c_str());
}

#endif

}  // namespace
