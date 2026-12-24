// BE-5: cache manager, thumbnails, multi-level waveform (ADR-008).
// Pure parts run in every build; decoding tests need AC_HAVE_FFMPEG.
#include <gtest/gtest.h>

#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <random>
#include <string>
#include <thread>
#include <vector>

#include <nlohmann/json.hpp>

#include "autocut_engine.h"
#include "cache/cache_manager.h"
#include "core/flicks.h"
#include "media/probe.h"
#include "media/thumbnails.h"
#include "media/waveform.h"

using namespace std::chrono_literals;
namespace fs = std::filesystem;
using Json = nlohmann::json;
using ac::core::kFlicksPerSecond;

namespace {

constexpr int64_t S = kFlicksPerSecond;

std::string fixture(const char* name) {
  return (fs::u8path(AC_TEST_FIXTURES_DIR) / "media" / name).u8string();
}

class CacheTest : public ::testing::Test {
 protected:
  void SetUp() override {
    std::random_device rd;
    root_ = fs::temp_directory_path() / fs::u8path(u8"autocut_cache_b\u1ED9_nh\u1EDB_" + std::to_string(rd()));
    fs::create_directories(root_);
  }
  void TearDown() override {
    if (engine_ != nullptr) ac_engine_destroy(engine_);
    std::error_code ec;
    fs::remove_all(root_, ec);
  }

  void write_bytes(const fs::path& p, size_t n) {
    fs::create_directories(p.parent_path());
    std::ofstream(p, std::ios::binary) << std::string(n, 'x');
  }

  void create_engine(int64_t quota = 0) {
    const std::string app = (root_ / "app").u8string();
    const std::string cache = (root_ / "cache").u8string();
    const std::string temp = (root_ / "temp").u8string();
    ac_engine_config c;
    std::memset(&c, 0, sizeof(c));
    c.struct_size = sizeof(c);
    c.app_data_dir = app.c_str();
    c.cache_dir = cache.c_str();
    c.temp_dir = temp.c_str();
    c.cache_quota_bytes = quota;
    c.log_level = AC_LOG_WARN;
    c.max_worker_threads = 2;
    ASSERT_EQ(ac_engine_create(&c, &engine_), AC_OK) << ac_last_error_message();
  }

  fs::path root_;
  ac_engine* engine_ = nullptr;
};

}  // namespace

// --- Cache manager -------------------------------------------------------------

TEST_F(CacheTest, FingerprintDirNamesAreSafe) {
  EXPECT_EQ(ac::cache::fingerprint_dir_name("xxh3:9f2c"), "xxh3-9f2c");
  EXPECT_EQ(ac::cache::fingerprint_dir_name("../evil"), "");
  EXPECT_EQ(ac::cache::fingerprint_dir_name("a/b"), "");
  EXPECT_EQ(ac::cache::fingerprint_dir_name(""), "");
}

TEST_F(CacheTest, QuotaEvictsLeastRecentlyUsedButNotPinned) {
  ac::cache::CacheManager cache(root_ / "c", 2500);
  const fs::path a = cache.media_dir("xxh3:a");
  const fs::path b = cache.media_dir("xxh3:b");
  const fs::path c = cache.media_dir("xxh3:c");
  ASSERT_FALSE(a.empty());
  write_bytes(a / "waveform.acwf", 1000);
  write_bytes(b / "thumbs" / "x.thz", 1000);
  write_bytes(c / "index.bin", 1000);
  const auto now = fs::file_time_type::clock::now();
  fs::last_write_time(a / ".lastused", now - 3h);  // oldest
  fs::last_write_time(b / ".lastused", now - 2h);
  fs::last_write_time(c / ".lastused", now - 1h);
  EXPECT_EQ(cache.usage().entries, 3);
  EXPECT_EQ(cache.usage().bytes, 3000);

  cache.pin("xxh3:a");  // in use -> skipped, next oldest (b) goes
  EXPECT_EQ(cache.enforce_quota(), 1000);
  EXPECT_TRUE(fs::exists(a));
  EXPECT_FALSE(fs::exists(b));
  EXPECT_TRUE(fs::exists(c));
  EXPECT_EQ(cache.enforce_quota(), 0);  // 2000 <= 2500

  cache.unpin("xxh3:a");
  write_bytes(cache.media_dir("xxh3:d") / "x", 1000);  // 3000 again; a is still the oldest
  EXPECT_EQ(cache.enforce_quota(), 1000);
  EXPECT_FALSE(fs::exists(a));

  write_bytes(cache.tmp_dir() / "left.part", 10);
  cache.clear_tmp();
  EXPECT_TRUE(fs::exists(cache.tmp_dir()));
  EXPECT_TRUE(fs::is_empty(cache.tmp_dir()));
}

// --- Thumbnail helpers -----------------------------------------------------------

TEST_F(CacheTest, FitIntoKeepsAspectAndNeverUpscales) {
  int32_t w = 0, h = 0;
  ac::media::fit_into(1920, 1080, 160, 160, &w, &h);
  EXPECT_EQ(w, 160);
  EXPECT_EQ(h, 90);
  ac::media::fit_into(1080, 1920, 160, 160, &w, &h);
  EXPECT_EQ(w, 90);
  EXPECT_EQ(h, 160);
  ac::media::fit_into(64, 48, 640, 640, &w, &h);
  EXPECT_EQ(w, 64);
  EXPECT_EQ(h, 48);
  ac::media::fit_into(10000, 1, 100, 100, &w, &h);
  EXPECT_EQ(w, 100);
  EXPECT_EQ(h, 1);
}

TEST_F(CacheTest, RotateRgbaClockwise) {
  // 2x1 image: A B  -> 90 cw -> 1x2: A over B
  std::vector<uint8_t> px = {1, 1, 1, 1, 2, 2, 2, 2};
  int32_t w = 0, h = 0;
  auto r90 = ac::media::rotate_rgba(px, 2, 1, 90, &w, &h);
  EXPECT_EQ(w, 1);
  EXPECT_EQ(h, 2);
  EXPECT_EQ(r90[0], 1);
  EXPECT_EQ(r90[4], 2);
  auto r270 = ac::media::rotate_rgba(px, 2, 1, 270, &w, &h);
  EXPECT_EQ(r270[0], 2);
  EXPECT_EQ(r270[4], 1);
  auto r180 = ac::media::rotate_rgba(px, 2, 1, 180, &w, &h);
  EXPECT_EQ(w, 2);
  EXPECT_EQ(r180[0], 2);
}

TEST_F(CacheTest, ThumbnailFileRoundTrip) {
  ac::media::Thumbnail t;
  t.width = 3;
  t.height = 2;
  t.stride = 12;
  t.time_fl = 123 * S;
  for (int i = 0; i < 24; ++i) t.pixels.push_back(static_cast<uint8_t>(i * 7));
  const auto bytes = ac::media::encode_thumbnail_file(t, AC_PIXEL_RGBA8);
  ASSERT_FALSE(bytes.empty());
  ac::media::Thumbnail back;
  ASSERT_TRUE(ac::media::decode_thumbnail_file(bytes, AC_PIXEL_RGBA8, &back));
  EXPECT_EQ(back.width, 3);
  EXPECT_EQ(back.height, 2);
  EXPECT_EQ(back.stride, 12);
  EXPECT_EQ(back.time_fl, 123 * S);
  EXPECT_EQ(back.pixels, t.pixels);
  EXPECT_FALSE(ac::media::decode_thumbnail_file(bytes, AC_PIXEL_BGRA8, &back));  // other format
  auto broken = bytes;
  broken.resize(broken.size() - 3);
  EXPECT_FALSE(ac::media::decode_thumbnail_file(broken, AC_PIXEL_RGBA8, &back));
  EXPECT_FALSE(ac::media::decode_thumbnail_file({}, AC_PIXEL_RGBA8, &back));
}

// --- Waveform data (pure) ---------------------------------------------------------

TEST_F(CacheTest, WaveformPyramidReadyAndLevels) {
  using ac::media::kWaveTileBuckets;
  ac::media::WaveformData d("xxh3:w", "x.wav", 30 * S);  // 30 s
  EXPECT_EQ(d.bucket_count0(), 22500);                 // 30 * 48000 / 64
  EXPECT_EQ(d.tile_count(), 3);
  EXPECT_EQ(ac::media::wave_bucket_count(22500, 1), 5625);
  EXPECT_EQ(ac::media::wave_bucket_count(22500, 7), 2);

  std::vector<uint16_t> peak(kWaveTileBuckets), rms(kWaveTileBuckets, 7);
  for (int64_t i = 0; i < kWaveTileBuckets; ++i) peak[i] = static_cast<uint16_t>(i % 1000);
  EXPECT_EQ(d.next_tile(0), 0);
  d.commit_tile(0, peak, rms);
  EXPECT_NEAR(d.ready_fraction(), 1.0 / 3, 1e-9);

  uint16_t p[8];
  uint8_t r[8];
  ASSERT_EQ(d.read(0, 996, 8, p, r), AC_OK);
  EXPECT_EQ(p[3], 999);
  EXPECT_EQ(p[4], 0);  // 1000 % 1000
  EXPECT_EQ(r[0], 1);
  ASSERT_EQ(d.read(0, kWaveTileBuckets - 1, 2, p, r), AC_OK);
  EXPECT_EQ(r[0], 1);
  EXPECT_EQ(r[1], 0);  // tile 1 not generated
  EXPECT_EQ(p[1], 0);
  ASSERT_EQ(d.read(1, 249, 1, p, r), AC_OK);  // children 996..999 -> max 999
  EXPECT_EQ(p[0], 999);
  ASSERT_EQ(d.read(7, 0, 1, p, r), AC_OK);  // spans tiles 0 and 1
  EXPECT_EQ(r[0], 0);

  EXPECT_EQ(d.read(8, 0, 1, p, r), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(d.read(0, 22499, 2, p, r), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(d.read(0, -1, 1, p, r), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(d.read(0, 0, 0, nullptr, nullptr), AC_OK);

  // Priority: the viewport tile goes first, then sequential order.
  d.prioritize(25 * S, 26 * S);  // tile 2 (21.8 s .. 30 s)
  EXPECT_EQ(d.next_tile(1), 2);
  d.prioritize(0, 0);
  EXPECT_EQ(d.next_tile(1), 1);
  EXPECT_EQ(d.next_tile(3), 1);  // wraps

  d.finish_from(1);
  EXPECT_TRUE(d.complete());
  EXPECT_EQ(d.next_tile(0), -1);
  ASSERT_EQ(d.read(7, 0, 2, p, r), AC_OK);
  EXPECT_EQ(r[0], 1);
  EXPECT_EQ(p[0], 999);
}

TEST_F(CacheTest, WaveformFilePersistsCommittedTiles) {
  const fs::path file = root_ / "waveform.acwf";
  std::vector<uint16_t> peak(ac::media::kWaveTileBuckets, 500), rms(ac::media::kWaveTileBuckets, 100);
  {
    ac::media::WaveformData d("xxh3:w", "x.wav", 30 * S);
    d.attach_file(file);
    ASSERT_TRUE(fs::exists(file));
    d.commit_tile(1, peak, rms);
  }
  {
    ac::media::WaveformData d("xxh3:w", "x.wav", 30 * S);
    d.attach_file(file);
    EXPECT_FALSE(d.tile_done(0));
    EXPECT_TRUE(d.tile_done(1));
    uint16_t p = 0;
    uint8_t r = 0;
    ASSERT_EQ(d.read(0, ac::media::kWaveTileBuckets + 5, 1, &p, &r), AC_OK);
    EXPECT_EQ(p, 500);
    EXPECT_EQ(r, 1);
    ASSERT_EQ(d.read(3, (ac::media::kWaveTileBuckets + 64) / 64, 1, &p, &r), AC_OK);  // levels rebuilt
    EXPECT_EQ(p, 500);
  }
  {
    ac::media::WaveformData other("xxh3:w", "x.wav", 31 * S);  // different layout -> recreated
    other.attach_file(file);
    EXPECT_FALSE(other.tile_done(1));
  }
}

// --- API -------------------------------------------------------------------------

TEST_F(CacheTest, ApiValidatesArguments) {
  create_engine();
  ac_task_id task = 9;
  ac_thumbnail_request req;
  std::memset(&req, 0, sizeof(req));
  req.struct_size = sizeof(req);
  req.locator = "x.mp4";
  req.max_width = 0;
  req.max_height = 90;
  EXPECT_EQ(ac_thumbnails_start(engine_, &req, &task), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(task, 0u);
  EXPECT_EQ(ac_thumbnails_start(engine_, nullptr, &task), AC_ERR_INVALID_ARGUMENT);
  ac_waveform* w = reinterpret_cast<ac_waveform*>(0x1);
  EXPECT_EQ(ac_waveform_open(engine_, nullptr, &w), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(w, nullptr);
  uint16_t p = 0;
  EXPECT_EQ(ac_waveform_read(reinterpret_cast<ac_waveform*>(&p), 0, 0, 1, &p, nullptr), AC_ERR_INVALID_ARGUMENT);
  ac_waveform_close(nullptr);
  if (!ac::media::ffmpeg_available()) {
    req.max_width = 160;
    const int64_t t0 = 0;
    req.times = &t0;
    req.time_count = 1;
    EXPECT_EQ(ac_thumbnails_start(engine_, &req, &task), AC_ERR_NOT_IMPLEMENTED);
    EXPECT_EQ(ac_waveform_open(engine_, fixture("tone_pcm_1s.wav").c_str(), &w), AC_ERR_NOT_IMPLEMENTED);
  }
}

#if defined(AC_HAVE_FFMPEG)

namespace {

struct ThumbEvent {
  int64_t index;
  Json json;
  std::vector<uint8_t> pixels;
};

}  // namespace

class EngineMediaTest : public CacheTest {
 protected:
  // Runs a thumbnail task to completion; returns the THUMBNAIL_READY events.
  std::vector<ThumbEvent> thumbs(const std::string& locator, std::vector<int64_t> times, int w, int h,
                                 bool accurate, int fmt = AC_PIXEL_RGBA8, Json* done = nullptr) {
    ac_thumbnail_request req;
    std::memset(&req, 0, sizeof(req));
    req.struct_size = sizeof(req);
    req.locator = locator.c_str();
    req.times = times.data();
    req.time_count = static_cast<int32_t>(times.size());
    req.max_width = w;
    req.max_height = h;
    req.pixel_format = fmt;
    req.accurate = accurate ? 1 : 0;
    ac_task_id task = 0;
    EXPECT_EQ(ac_thumbnails_start(engine_, &req, &task), AC_OK) << ac_last_error_message();
    std::vector<ThumbEvent> out;
    const auto deadline = std::chrono::steady_clock::now() + 10s;
    while (std::chrono::steady_clock::now() < deadline) {
      ac_event ev;
      if (ac_engine_poll_event(engine_, &ev) != 1) {
        std::this_thread::sleep_for(1ms);
        continue;
      }
      const bool mine = ev.task_id == task;
      if (mine && ev.type == AC_EVENT_THUMBNAIL_READY) {
        out.push_back({ev.value_i64, Json::parse(ev.json),
                       std::vector<uint8_t>(ev.buffer.data, ev.buffer.data + ev.buffer.size)});
      }
      const int32_t type = ev.type;
      const ac_result err = ev.error;
      if (mine && type == AC_EVENT_TASK_COMPLETED && done != nullptr) *done = Json::parse(ev.json);
      ac_event_dispose(&ev);
      if (mine && (type == AC_EVENT_TASK_COMPLETED || type == AC_EVENT_TASK_FAILED)) {
        EXPECT_EQ(type, AC_EVENT_TASK_COMPLETED) << result_name(err);
        return out;
      }
    }
    ADD_FAILURE() << "thumbnail task timed out";
    return out;
  }
  static const char* result_name(ac_result r) { return r == AC_OK ? "OK" : "error"; }

  // Polls until the waveform is complete; counts WAVEFORM_UPDATED events.
  int wait_waveform(ac_waveform* w, std::chrono::milliseconds timeout = 10s) {
    int updates = 0;
    const auto deadline = std::chrono::steady_clock::now() + timeout;
    ac_waveform_info info;
    while (std::chrono::steady_clock::now() < deadline) {
      ac_event ev;
      while (ac_engine_poll_event(engine_, &ev) == 1) {
        if (ev.type == AC_EVENT_WAVEFORM_UPDATED) ++updates;
        ac_event_dispose(&ev);
      }
      std::memset(&info, 0, sizeof(info));
      info.struct_size = sizeof(info);
      EXPECT_EQ(ac_waveform_get_info(w, &info), AC_OK);
      if (info.ready_fraction >= 1.0) return updates;
      std::this_thread::sleep_for(2ms);
    }
    ADD_FAILURE() << "waveform not complete";
    return updates;
  }
};

TEST_F(EngineMediaTest, KeyframeThumbnailsAreCachedAndShareKeyframes) {
  create_engine();
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  Json done;
  auto first = thumbs(v, {S * 6 / 5, 0, S / 10}, 64, 64, false, AC_PIXEL_RGBA8, &done);
  ASSERT_EQ(first.size(), 3u);
  EXPECT_EQ(done["produced"], 3);
  EXPECT_EQ(done["cacheHits"], 0);
  // Ascending time order; index points back into the request.
  EXPECT_EQ(first[0].index, 1);
  EXPECT_EQ(first[1].index, 2);
  EXPECT_EQ(first[2].index, 0);
  EXPECT_EQ(first[0].json["time"], 0);
  EXPECT_EQ(first[1].json["time"], 0);  // 0.1 s -> keyframe 0
  EXPECT_EQ(first[2].json["time"], S);  // 1.2 s -> keyframe 1.0 s
  for (const auto& t : first) {
    EXPECT_EQ(t.json["width"], 64);
    EXPECT_EQ(t.json["height"], 36);
    EXPECT_EQ(t.json["stride"], 256);
    EXPECT_EQ(t.pixels.size(), 64u * 36u * 4u);
  }
  auto again = thumbs(v, {S * 6 / 5, 0, S / 10}, 64, 64, false, AC_PIXEL_RGBA8, &done);
  ASSERT_EQ(again.size(), 3u);
  EXPECT_EQ(done["cacheHits"], 2);
  EXPECT_EQ(again[0].json["fromCache"], true);
  EXPECT_EQ(again[2].pixels, first[2].pixels);

  auto bgra = thumbs(v, {0}, 64, 64, false, AC_PIXEL_BGRA8);
  ASSERT_EQ(bgra.size(), 1u);
  for (size_t i = 0; i < 64 * 4; i += 4) {
    EXPECT_EQ(bgra[0].pixels[i], first[0].pixels[i + 2]);
    EXPECT_EQ(bgra[0].pixels[i + 2], first[0].pixels[i]);
  }
}

TEST_F(EngineMediaTest, AccurateThumbnailsPickTheFrameCoveringTheTime) {
  create_engine();
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  auto t = thumbs(v, {S * 5 / 4, S * 2 / 5, S * 13 / 10, 10 * S}, 160, 160, true);
  ASSERT_EQ(t.size(), 4u);
  EXPECT_EQ(t[0].json["time"], 12 * S / 30);  // 0.4 s = frame 12
  EXPECT_EQ(t[1].json["time"], 37 * S / 30);  // 1.25 s -> frame 37 (1.2333 s)
  EXPECT_EQ(t[2].json["time"], 39 * S / 30);  // 1.3 s = frame 39, same GOP, decoded forward
  EXPECT_EQ(t[3].json["time"], 59 * S / 30);  // past the end -> last frame
  EXPECT_EQ(t[0].json["width"], 160);
  EXPECT_EQ(t[0].json["height"], 90);
  EXPECT_NE(t[1].pixels, t[2].pixels);
}

TEST_F(EngineMediaTest, ThumbnailsOfImagesAndRotatedVideo) {
  create_engine();
  auto img = thumbs(fixture("still_64x48.png"), {0, 5 * S}, 32, 32, true);
  ASSERT_EQ(img.size(), 2u);
  EXPECT_EQ(img[0].json["width"], 32);
  EXPECT_EQ(img[0].json["height"], 24);
  EXPECT_NEAR(img[0].pixels[2], 128, 2);  // blue channel of the generated gradient
  EXPECT_EQ(img[0].pixels[3], 255);       // opaque

  // display_rotation 90 (counter-clockwise) = 270 clockwise: 320x180 shows as 180x320.
  ac::core::CancelToken never;
  const Json p = Json::parse(ac::media::probe_media(fixture("h264_rot90_1s.mp4"), never).json);
  EXPECT_EQ(p["video"]["rotation"], 270);
  auto rot = thumbs(fixture("h264_rot90_1s.mp4"), {0}, 64, 64, false);
  ASSERT_EQ(rot.size(), 1u);
  EXPECT_EQ(rot[0].json["width"], 36);
  EXPECT_EQ(rot[0].json["height"], 64);
}

TEST_F(EngineMediaTest, ThumbnailFailuresAreReported) {
  create_engine();
  ac_thumbnail_request req;
  std::memset(&req, 0, sizeof(req));
  req.struct_size = sizeof(req);
  const std::string wav = fixture("tone_pcm_1s.wav");
  req.locator = wav.c_str();
  const int64_t t0 = 0;
  req.times = &t0;
  req.time_count = 1;
  req.max_width = req.max_height = 64;
  ac_task_id task = 0;
  ASSERT_EQ(ac_thumbnails_start(engine_, &req, &task), AC_OK);
  const auto deadline = std::chrono::steady_clock::now() + 5s;
  ac_result err = AC_OK;
  bool failed = false;
  while (!failed && std::chrono::steady_clock::now() < deadline) {
    ac_event ev;
    if (ac_engine_poll_event(engine_, &ev) == 1) {
      if (ev.task_id == task && ev.type == AC_EVENT_TASK_FAILED) {
        failed = true;
        err = ev.error;
      }
      ac_event_dispose(&ev);
    }
  }
  EXPECT_TRUE(failed);
  EXPECT_EQ(err, AC_ERR_UNSUPPORTED_FORMAT);  // audio only
}

TEST_F(EngineMediaTest, WaveformGeneratesPersistsAndReopensFromCache) {
  create_engine();
  const std::string wav = fixture("tone_pcm_1s.wav");
  ac_waveform* w = nullptr;
  const auto t0 = std::chrono::steady_clock::now();
  ASSERT_EQ(ac_waveform_open(engine_, wav.c_str(), &w), AC_OK) << ac_last_error_message();
  int updates = wait_waveform(w);
  // The data is readable before its event is pushed (so an event never promises
  // data that is not there yet): the poll above may end between the two.
  ac_event last;
  for (const auto end = std::chrono::steady_clock::now() + 10s; updates == 0 && std::chrono::steady_clock::now() < end;) {
    if (ac_engine_poll_event(engine_, &last) != 1) {
      std::this_thread::sleep_for(1ms);
      continue;
    }
    if (last.type == AC_EVENT_WAVEFORM_UPDATED) ++updates;
    ac_event_dispose(&last);
  }
  const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
  std::printf("[ waveform ] 1 s wav: %.1f ms, %d update event(s)\n", ms, updates);
  EXPECT_GE(updates, 1);

  ac_waveform_info info;
  std::memset(&info, 0, sizeof(info));
  info.struct_size = sizeof(info);
  ASSERT_EQ(ac_waveform_get_info(w, &info), AC_OK);
  EXPECT_EQ(info.sample_rate, 48000);
  EXPECT_EQ(info.level_count, 8);
  EXPECT_EQ(info.base_samples_per_bucket, 64);
  EXPECT_EQ(info.bucket_count_level0, 750);
  EXPECT_NEAR(static_cast<double>(info.duration), static_cast<double>(S), S / 100.0);

  std::vector<uint16_t> peaks(750);
  std::vector<uint8_t> ready(750);
  ASSERT_EQ(ac_waveform_read(w, 0, 0, 750, peaks.data(), ready.data()), AC_OK);
  uint16_t max_peak = 0;
  for (size_t i = 0; i < 750; ++i) {
    EXPECT_EQ(ready[i], 1) << i;
    max_peak = std::max(max_peak, peaks[i]);
  }
  // Mono = (L + R) / 2 of two 8000/32768 sines: peak <= 0.244.
  EXPECT_GT(max_peak, static_cast<uint16_t>(0.15 * 65535));
  EXPECT_LE(max_peak, static_cast<uint16_t>(0.25 * 65535));
  uint16_t top = 0;
  ASSERT_EQ(ac_waveform_read(w, 4, 0, 1, &top, nullptr), AC_OK);  // 256 level-0 buckets
  EXPECT_GT(top, 0);
  EXPECT_EQ(ac_waveform_read(w, 0, 700, 51, peaks.data(), nullptr), AC_ERR_INVALID_ARGUMENT);

  // Second handle on the same media shares the data.
  ac_waveform* w2 = nullptr;
  ASSERT_EQ(ac_waveform_open(engine_, wav.c_str(), &w2), AC_OK);
  std::memset(&info, 0, sizeof(info));
  info.struct_size = sizeof(info);
  ASSERT_EQ(ac_waveform_get_info(w2, &info), AC_OK);
  EXPECT_EQ(info.ready_fraction, 1.0);
  ac_waveform_close(w2);
  ac_waveform_close(w);

  // New engine on the same cache: loaded from waveform.acwf, ready at once.
  ac_engine_destroy(engine_);
  engine_ = nullptr;
  create_engine();
  ASSERT_EQ(ac_waveform_open(engine_, wav.c_str(), &w), AC_OK);
  std::memset(&info, 0, sizeof(info));
  info.struct_size = sizeof(info);
  ASSERT_EQ(ac_waveform_get_info(w, &info), AC_OK);
  EXPECT_EQ(info.ready_fraction, 1.0);
  std::vector<uint16_t> again(750);
  ASSERT_EQ(ac_waveform_read(w, 0, 0, 750, again.data(), nullptr), AC_OK);
  EXPECT_EQ(again, peaks);
  ac_waveform_close(w);
}

TEST_F(EngineMediaTest, WaveformOfAacVideoAndMediaWithoutAudio) {
  create_engine();
  ac_waveform* w = nullptr;
  ASSERT_EQ(ac_waveform_open(engine_, fixture("h264_aac_320x180_2s.mp4").c_str(), &w), AC_OK)
      << ac_last_error_message();
  wait_waveform(w);
  std::vector<uint16_t> peaks(1500);
  ASSERT_EQ(ac_waveform_read(w, 0, 0, 1500, peaks.data(), nullptr), AC_OK);
  EXPECT_GT(peaks[750], 1000);  // tone in the middle
  // Handles stay readable after the engine is gone.
  ac_engine_destroy(engine_);
  engine_ = nullptr;
  EXPECT_EQ(ac_waveform_read(w, 0, 750, 1, peaks.data(), nullptr), AC_OK);
  ac_waveform_close(w);

  create_engine();
  EXPECT_EQ(ac_waveform_open(engine_, fixture("still_64x48.png").c_str(), &w), AC_ERR_UNSUPPORTED_FORMAT);
  EXPECT_EQ(ac_waveform_open(engine_, (root_ / "nope.wav").u8string().c_str(), &w), AC_ERR_NOT_FOUND);
}

// Manual benchmark: AC_BENCH_AUDIO=<long file> -> waveform generation time.
TEST_F(EngineMediaTest, BenchWaveformGeneration) {
  const char* path = std::getenv("AC_BENCH_AUDIO");
  if (path == nullptr || *path == '\0') GTEST_SKIP() << "set AC_BENCH_AUDIO=<file> to run";
  create_engine();
  ac_waveform* w = nullptr;
  const auto t0 = std::chrono::steady_clock::now();
  ASSERT_EQ(ac_waveform_open(engine_, path, &w), AC_OK) << ac_last_error_message();
  const double open_ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
  // Viewport near the end must be ready first.
  ac_waveform_info info;
  std::memset(&info, 0, sizeof(info));
  info.struct_size = sizeof(info);
  ASSERT_EQ(ac_waveform_get_info(w, &info), AC_OK);
  const int64_t vstart = info.duration * 9 / 10;
  ASSERT_EQ(ac_waveform_prioritize(w, vstart, vstart + 30 * S), AC_OK);
  const int64_t b0 = vstart / 14700 / 64;
  const int32_t nb = static_cast<int32_t>(30 * 48000 / 64);
  std::vector<uint16_t> p(nb);
  std::vector<uint8_t> r(nb);
  double view_ms = -1;
  const auto n = static_cast<int32_t>(std::min<int64_t>(nb, info.bucket_count_level0 - b0));
  for (;;) {
    ASSERT_EQ(ac_waveform_read(w, 0, b0, n, p.data(), r.data()), AC_OK);
    if (std::all_of(r.begin(), r.begin() + n, [](uint8_t x) { return x == 1; })) {
      view_ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
      break;
    }
    std::this_thread::sleep_for(1ms);
  }
  wait_waveform(w, 600s);
  const double all_ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
  std::printf("[ bench ] waveform %.0f s source: open %.1f ms, viewport (30 s @ 90%%) %.0f ms, full %.0f ms\n",
              static_cast<double>(info.duration) / S, open_ms, view_ms, all_ms);
  ac_waveform_close(w);
}

#endif  // AC_HAVE_FFMPEG
