// BE-2: media probe, fingerprint, decoding (SW + platform HW) and keyframe index.
// Tests that need FFmpeg are compiled only with AC_HAVE_FFMPEG; the rest run in
// every build (fingerprint, locator checks, API behaviour without FFmpeg).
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
#include "media/fingerprint.h"
#include "media/probe.h"
#if defined(AC_HAVE_FFMPEG)
#include "media/decoder.h"
#endif

using namespace std::chrono_literals;
namespace fs = std::filesystem;
using Json = nlohmann::json;
using ac::core::kFlicksPerSecond;

namespace {

constexpr int64_t S = kFlicksPerSecond;

std::string fixture(const char* name) {
  return (fs::u8path(AC_TEST_FIXTURES_DIR) / "media" / name).u8string();
}

class MediaTest : public ::testing::Test {
 protected:
  void SetUp() override {
    std::random_device rd;
    root_ = fs::temp_directory_path() / fs::u8path(u8"autocut_media_\u0111o\u1EA1n_" + std::to_string(rd()));
    fs::create_directories(root_);
  }
  void TearDown() override {
    if (project_ != nullptr) ac_project_close(project_);
    if (engine_ != nullptr) ac_engine_destroy(engine_);
    std::error_code ec;
    fs::remove_all(root_, ec);
  }

  fs::path write_file(const char* name, const std::string& bytes) {
    const fs::path p = root_ / fs::u8path(name);
    std::ofstream(p, std::ios::binary).write(bytes.data(), static_cast<std::streamsize>(bytes.size()));
    return p;
  }

  void create_engine() {
    const std::string app = (root_ / "app").u8string();
    const std::string cache = (root_ / "cache").u8string();
    const std::string temp = (root_ / "temp").u8string();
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

  // Waits for the task's terminal event; returns its type and fills error/json.
  int32_t wait_task(ac_task_id task, ac_result* error, Json* json) {
    const auto deadline = std::chrono::steady_clock::now() + 10s;
    while (std::chrono::steady_clock::now() < deadline) {
      ac_event ev;
      if (ac_engine_poll_event(engine_, &ev) == 1) {
        const int32_t type = ev.type;
        const bool terminal = ev.task_id == task && type != AC_EVENT_TASK_PROGRESS;
        if (terminal) {
          *error = ev.error;
          *json = ev.json != nullptr ? Json::parse(ev.json) : Json();
        }
        ac_event_dispose(&ev);
        if (terminal) return type;
      } else {
        std::this_thread::sleep_for(1ms);
      }
    }
    return -1;
  }

  fs::path root_;
  ac_engine* engine_ = nullptr;
  ac_project* project_ = nullptr;
};

}  // namespace

// --- Every build -----------------------------------------------------------------

TEST_F(MediaTest, FingerprintIsStableAndCoversSizeHeadTailAndDuration) {
  std::string data(3 * 1024 * 1024, '\0');
  for (size_t i = 0; i < data.size(); ++i) data[i] = static_cast<char>(i * 31 + 7);
  const fs::path a = write_file("a.bin", data);
  const auto fp1 = ac::media::media_fingerprint(a, 10 * S);
  ASSERT_EQ(fp1.code, AC_OK) << fp1.message;
  EXPECT_EQ(fp1.value.rfind("xxh3:", 0), 0u);
  EXPECT_EQ(fp1.value.size(), 5u + 32u);
  EXPECT_EQ(ac::media::media_fingerprint(a, 10 * S).value, fp1.value);
  EXPECT_NE(ac::media::media_fingerprint(a, 11 * S).value, fp1.value);

  std::string tail = data;
  tail.back() ^= 1;
  EXPECT_NE(ac::media::media_fingerprint(write_file("b.bin", tail), 10 * S).value, fp1.value);
  std::string middle = data;
  middle[data.size() / 2] ^= 1;  // outside the sampled ranges: same fingerprint by design
  EXPECT_EQ(ac::media::media_fingerprint(write_file("c.bin", middle), 10 * S).value, fp1.value);

  const auto small = ac::media::media_fingerprint(write_file("s.bin", "abc"), 0);
  EXPECT_EQ(small.code, AC_OK);
  EXPECT_EQ(ac::media::media_fingerprint(root_ / "missing.bin", 0).code, AC_ERR_NOT_FOUND);
}

TEST_F(MediaTest, ProbeRejectsMissingFilesAndPlatformLocators) {
  ac::core::CancelToken never;
  EXPECT_EQ(ac::media::probe_media("", never).code, AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac::media::probe_media((root_ / "nope.mp4").u8string(), never).code, AC_ERR_NOT_FOUND);
  EXPECT_EQ(ac::media::probe_media("content://media/external/video/1", never).code, AC_ERR_NOT_FOUND);
  EXPECT_EQ(ac::media::probe_media(root_.u8string(), never).code, AC_ERR_NOT_FOUND);  // a folder
}

TEST_F(MediaTest, ProbeStartValidatesArguments) {
  create_engine();
  ac_task_id task = 7;
  EXPECT_EQ(ac_media_probe_start(nullptr, "x", &task), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(task, 0u);
  EXPECT_EQ(ac_media_probe_start(engine_, nullptr, &task), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_media_probe_start(engine_, "x", nullptr), AC_ERR_INVALID_ARGUMENT);
  if (!ac::media::ffmpeg_available()) {
    EXPECT_EQ(ac_media_probe_start(engine_, fixture("h264_aac_320x180_2s.mp4").c_str(), &task),
              AC_ERR_NOT_IMPLEMENTED);
    EXPECT_NE(std::string(ac_last_error_message()).find("without FFmpeg"), std::string::npos);
    EXPECT_EQ(task, 0u);
  }
}

TEST_F(MediaTest, CapabilitiesReportDecodeSupport) {
  create_engine();
  char* caps = nullptr;
  ASSERT_EQ(ac_engine_get_capabilities(engine_, &caps), AC_OK);
  const Json j = Json::parse(caps);
  ac_string_free(caps);
  ASSERT_TRUE(j["decode"].is_object());
  if (ac::media::ffmpeg_available()) {
    EXPECT_NE(j["build"]["ffmpegFlavor"], "none");
    for (const char* c : {"h264", "hevc", "vp9", "av1"}) {
      ASSERT_TRUE(j["decode"].contains(c)) << c;
      const std::string v = j["decode"][c];
      EXPECT_TRUE(v == "hw" || v == "sw") << c << "=" << v;
    }
    std::printf("[ capabilities ] decode=%s\n", j["decode"].dump().c_str());
  } else {
    EXPECT_EQ(j["build"]["ffmpegFlavor"], "none");
    EXPECT_TRUE(j["decode"].empty());
  }
}

#if defined(AC_HAVE_FFMPEG)

// --- FFmpeg builds -------------------------------------------------------------

namespace {

Json probe_ok(const std::string& path) {
  ac::core::CancelToken never;
  const auto t0 = std::chrono::steady_clock::now();
  const ac::media::ProbeOutcome o = ac::media::probe_media(path, never);
  const auto ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
  EXPECT_EQ(o.code, AC_OK) << o.message;
  std::printf("[ probe ] %s: %.1f ms\n", fs::u8path(path).filename().u8string().c_str(), ms);
  return o.code == AC_OK ? Json::parse(o.json) : Json();
}

}  // namespace

TEST_F(MediaTest, ProbeH264AacMp4) {
  const Json j = probe_ok(fixture("h264_aac_320x180_2s.mp4"));
  ASSERT_TRUE(j.is_object());
  EXPECT_EQ(j["locator"], fixture("h264_aac_320x180_2s.mp4"));
  EXPECT_EQ(j["fingerprint"].get<std::string>().rfind("xxh3:", 0), 0u);
  EXPECT_NE(j["container"].get<std::string>().find("mp4"), std::string::npos);
  EXPECT_NEAR(static_cast<double>(j["durationFl"].get<int64_t>()), 2.0 * S, 0.05 * S);
  const Json& v = j["video"];
  EXPECT_EQ(v["codec"], "h264");
  EXPECT_EQ(v["width"], 320);
  EXPECT_EQ(v["height"], 180);
  EXPECT_EQ(v["rotation"], 0);
  EXPECT_EQ(v["fps"], (Json{{"num", 30}, {"den", 1}}));
  EXPECT_EQ(v["vfr"], false);
  EXPECT_EQ(v["hdr"], false);
  EXPECT_TRUE(v["hwDecodable"].is_boolean());
  EXPECT_EQ(j["audio"]["codec"], "aac");
  EXPECT_EQ(j["audio"]["channels"], 2);
  EXPECT_EQ(j["audio"]["sampleRate"], 48000);
  EXPECT_EQ(j["audio"]["streamCount"], 1);
  EXPECT_TRUE(j["image"].is_null());
  EXPECT_TRUE(j["warnings"].empty());
}

TEST_F(MediaTest, ProbeAudioOnlyAndImage) {
  const Json wav = probe_ok(fixture("tone_pcm_1s.wav"));
  EXPECT_TRUE(wav["video"].is_null());
  EXPECT_EQ(wav["audio"]["codec"], "pcm_s16le");
  EXPECT_NEAR(static_cast<double>(wav["durationFl"].get<int64_t>()), 1.0 * S, 0.01 * S);

  const Json mka = probe_ok(fixture("tone_flac_1s.mka"));
  EXPECT_EQ(mka["container"], "matroska,webm");
  EXPECT_EQ(mka["audio"]["codec"], "flac");

  const Json png = probe_ok(fixture("still_64x48.png"));
  EXPECT_TRUE(png["video"].is_null());
  EXPECT_TRUE(png["audio"].is_null());
  EXPECT_EQ(png["durationFl"], 0);
  EXPECT_EQ(png["image"]["codec"], "png");
  EXPECT_EQ(png["image"]["width"], 64);
  EXPECT_EQ(png["image"]["height"], 48);
}

TEST_F(MediaTest, ProbeClassifiesDamagedAndUnknownFiles) {
  std::ifstream in(fs::u8path(fixture("h264_aac_320x180_2s.mp4")), std::ios::binary);
  std::string mp4((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
  ac::core::CancelToken never;
  // MP4 written by the encoder puts moov at the end: the head alone is a damaged file.
  const fs::path cut = write_file("cut.mp4", mp4.substr(0, 4096));
  const auto a = ac::media::probe_media(cut.u8string(), never);
  EXPECT_EQ(a.code, AC_ERR_CORRUPT_FILE) << a.message;
  const auto b = ac::media::probe_media(write_file("notes.mp4", "just some text, not media").u8string(), never);
  EXPECT_EQ(b.code, AC_ERR_UNSUPPORTED_FORMAT) << b.message;
  const auto c = ac::media::probe_media(write_file("empty.mp4", "").u8string(), never);
  EXPECT_EQ(c.code, AC_ERR_CORRUPT_FILE) << c.message;
}

TEST_F(MediaTest, ProbeTaskResultFeedsMediaAddOnUnicodePath) {
  const fs::path src = root_ / fs::u8path(u8"Live 01-12 ph\u1EA7n 1.mp4");
  fs::copy_file(fs::u8path(fixture("h264_aac_320x180_2s.mp4")), src);
  create_engine();
  ac_task_id task = 0;
  ASSERT_EQ(ac_media_probe_start(engine_, src.u8string().c_str(), &task), AC_OK) << ac_last_error_message();
  ASSERT_NE(task, 0u);
  ac_result err = AC_ERR_INTERNAL;
  Json probe;
  ASSERT_EQ(wait_task(task, &err, &probe), AC_EVENT_TASK_COMPLETED);
  EXPECT_EQ(err, AC_OK);
  EXPECT_EQ(probe["locator"], src.u8string());

  // Missing file: reported by TASK_FAILED, not by the start call.
  ASSERT_EQ(ac_media_probe_start(engine_, (root_ / "gone.mp4").u8string().c_str(), &task), AC_OK);
  Json failed;
  ASSERT_EQ(wait_task(task, &err, &failed), AC_EVENT_TASK_FAILED);
  EXPECT_EQ(err, AC_ERR_NOT_FOUND);
  EXPECT_TRUE(failed.contains("message"));

  // The probe JSON is exactly what media.add takes (F-002 import flow).
  ASSERT_EQ(ac_project_create(engine_, (root_ / "proj").u8string().c_str(),
                              R"({"name":"p","aspect":"9:16","fps":{"num":30,"den":1}})", &project_),
            AC_OK)
      << ac_last_error_message();
  const Json cmd = {{"cmd", "media.add"}, {"locator", src.u8string()}, {"probe", probe}};
  char* out = nullptr;
  ASSERT_EQ(ac_project_execute(project_, cmd.dump().c_str(), &out), AC_OK) << ac_last_error_message();
  const Json added = Json::parse(out);
  ac_string_free(out);
  EXPECT_TRUE(added["ok"].get<bool>());
  // Same file probed again -> same fingerprint -> media.add returns the existing media.
  ASSERT_EQ(ac_project_execute(project_, cmd.dump().c_str(), &out), AC_OK);
  EXPECT_EQ(Json::parse(out)["mediaId"], added["mediaId"]);
  ac_string_free(out);
}

TEST_F(MediaTest, KeyframeIndexFromContainerMatchesPacketScan) {
  ac::core::CancelToken never;
  ac::media::KeyframeIndex idx, scan;
  std::string msg;
  ASSERT_EQ(ac::media::build_keyframe_index(fixture("h264_aac_320x180_2s.mp4"), never, &idx, &msg), AC_OK) << msg;
  ASSERT_EQ(ac::media::build_keyframe_index(fixture("h264_aac_320x180_2s.mp4"), never, &scan, &msg, true), AC_OK)
      << msg;
  EXPECT_TRUE(idx.from_container_index);
  EXPECT_FALSE(scan.from_container_index);
  ASSERT_EQ(idx.entries.size(), 4u);  // GOP 15 at 30 fps: 0, 0.5, 1.0, 1.5 s
  ASSERT_EQ(scan.entries.size(), idx.entries.size());
  for (size_t i = 0; i < idx.entries.size(); ++i) {
    EXPECT_NEAR(static_cast<double>(idx.entries[i].time_fl), i * 0.5 * S, S / 1000.0) << i;
    EXPECT_EQ(idx.entries[i].time_fl, scan.entries[i].time_fl) << i;
    EXPECT_EQ(idx.entries[i].pos, scan.entries[i].pos) << i;
  }
}

namespace {

struct DecodeRun {
  int64_t frames = 0;
  int64_t first_fl = -1;
  int64_t last_fl = -1;
  bool monotonic = true;
  bool hw = false;
  double ms = 0;
};

DecodeRun decode_all(const std::string& path, bool prefer_hw, int64_t max_frames = -1) {
  DecodeRun r;
  std::unique_ptr<ac::media::VideoDecoder> d;
  std::string msg;
  const auto t0 = std::chrono::steady_clock::now();
  EXPECT_EQ(ac::media::VideoDecoder::open(path, {prefer_hw, 0}, &d, &msg), AC_OK) << msg;
  if (!d) return r;
  for (;;) {
    const auto s = d->next(&msg);
    if (s == ac::media::VideoDecoder::Status::End) break;
    EXPECT_NE(s, ac::media::VideoDecoder::Status::Error) << msg;
    if (s != ac::media::VideoDecoder::Status::Frame) break;
    if (r.first_fl < 0) r.first_fl = d->frame_time_fl();
    if (d->frame_time_fl() <= r.last_fl) r.monotonic = false;
    r.last_fl = d->frame_time_fl();
    r.hw = r.hw || d->hw_active();
    if (++r.frames == max_frames) break;
  }
  r.ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
  return r;
}

}  // namespace

TEST_F(MediaTest, SoftwareAndHardwareDecodeAllFrames) {
  const std::string path = fixture("h264_aac_320x180_2s.mp4");
  const DecodeRun sw = decode_all(path, false);
  EXPECT_EQ(sw.frames, 60);
  EXPECT_FALSE(sw.hw);
  EXPECT_TRUE(sw.monotonic);
  EXPECT_EQ(sw.first_fl, 0);
  EXPECT_EQ(sw.last_fl, 59 * S / 30);

  const DecodeRun hw = decode_all(path, true);
  EXPECT_EQ(hw.frames, 60);
  EXPECT_TRUE(hw.monotonic);
  EXPECT_EQ(hw.last_fl, sw.last_fl);
  ac::core::CancelToken never;
  const Json p = Json::parse(ac::media::probe_media(path, never).json);
  if (p["video"]["hwDecodable"].get<bool>()) EXPECT_TRUE(hw.hw) << "hwDecodable but decoder fell back";
  std::printf("[ decode ] 320x180 h264 60 frames: sw %.1f ms, %s %.1f ms\n", sw.ms,
              hw.hw ? ac::media::platform_hw_name() : "hw-unavailable(sw)", hw.ms);
}

TEST_F(MediaTest, SeekLandsOnPrecedingKeyframe) {
  std::unique_ptr<ac::media::VideoDecoder> d;
  std::string msg;
  ASSERT_EQ(ac::media::VideoDecoder::open(fixture("h264_aac_320x180_2s.mp4"), {}, &d, &msg), AC_OK) << msg;
  ASSERT_EQ(d->seek(S * 6 / 5, &msg), AC_OK) << msg;  // 1.2 s -> keyframe at 1.0 s
  ASSERT_EQ(d->next(&msg), ac::media::VideoDecoder::Status::Frame) << msg;
  EXPECT_EQ(d->frame_time_fl(), S);
  ASSERT_EQ(d->seek(0, &msg), AC_OK);
  ASSERT_EQ(d->next(&msg), ac::media::VideoDecoder::Status::Frame);
  EXPECT_EQ(d->frame_time_fl(), 0);
}

// Manual benchmark: set AC_BENCH_MEDIA to a long/large file (e.g. 1080p) to
// compare software and hardware decode throughput. Skipped otherwise.
TEST_F(MediaTest, BenchDecodeThroughput) {
  const char* path = std::getenv("AC_BENCH_MEDIA");
  if (path == nullptr || *path == '\0') GTEST_SKIP() << "set AC_BENCH_MEDIA=<file> to run";
  probe_ok(path);
  ac::core::CancelToken never;
  ac::media::KeyframeIndex idx;
  std::string msg;
  auto t0 = std::chrono::steady_clock::now();
  ASSERT_EQ(ac::media::build_keyframe_index(path, never, &idx, &msg), AC_OK) << msg;
  std::printf("[ bench ] keyframe index: %zu entries (%s) in %.1f ms\n", idx.entries.size(),
              idx.from_container_index ? "container" : "scan",
              std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count());
  for (const bool hw : {false, true}) {
    const DecodeRun r = decode_all(path, hw);
    std::printf("[ bench ] %s: %lld frames in %.0f ms = %.1f fps\n", hw ? (r.hw ? "hw" : "hw->sw") : "sw",
                static_cast<long long>(r.frames), r.ms, r.frames * 1000.0 / r.ms);
  }
}

#endif  // AC_HAVE_FFMPEG
