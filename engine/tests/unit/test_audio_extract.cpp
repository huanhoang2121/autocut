// F-058 item 1: a part of the sound of a file as a file of its own.
// AUTOCUT_EXTRACT_SOURCE=<file>: also measures 5 minutes and the end of that file.
#include <gtest/gtest.h>

#include <algorithm>
#include <chrono>
#include <cmath>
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
#include "core/flicks.h"
#include "media/audio_extract.h"
#include "media/probe.h"
#if defined(AC_HAVE_FFMPEG)
#include "audio/audio_reader.h"
#endif

using namespace std::chrono_literals;
namespace fs = std::filesystem;
using Json = nlohmann::json;

namespace {

constexpr int64_t S = ac::core::kFlicksPerSecond;

std::string fixture(const char* name) { return (fs::u8path(AC_TEST_FIXTURES_DIR) / "media" / name).u8string(); }

class ExtractTest : public ::testing::Test {
 protected:
  void SetUp() override {
    std::random_device rd;
    root_ = fs::temp_directory_path() / fs::u8path(u8"be_trích_" + std::to_string(rd()));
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
  ac_result start(const Json& params, ac_task_id* id) { return ac_audio_extract_start(engine_, params.dump().c_str(), id); }

  fs::path root_;
  ac_engine* engine_ = nullptr;
};

#if !defined(AC_HAVE_FFMPEG)

TEST_F(ExtractTest, NeedsFfmpeg) {
  ac_task_id id = 7;
  EXPECT_EQ(start({{"locator", "a.wav"}, {"startFl", 0}, {"endFl", 2 * S}, {"outPath", out("a")}}, &id), AC_ERR_NOT_IMPLEMENTED);
  EXPECT_EQ(id, 0u);
}

#else

using ac::media::extract_audio;
using ac::media::ExtractOutcome;
using ac::media::ExtractRequest;

// Interleaved integers of `bits` (16, 24), or 32 = float bits.
void write_wav(const fs::path& path, int rate, int channels, int bits, const std::vector<int32_t>& x) {
  std::ofstream f(path, std::ios::binary);
  const auto put = [&](uint32_t v, int n) {
    for (int i = 0; i < n; ++i) f.put(static_cast<char>(v >> (8 * i)));
  };
  const auto bytes = static_cast<uint32_t>(x.size() * static_cast<size_t>(bits / 8));
  f << "RIFF";
  put(36 + bytes, 4);
  f << "WAVEfmt ";
  put(16, 4);
  put(bits == 32 ? 3 : 1, 2);
  put(static_cast<uint32_t>(channels), 2);
  put(static_cast<uint32_t>(rate), 4);
  put(static_cast<uint32_t>(rate * channels * bits / 8), 4);
  put(static_cast<uint32_t>(channels * bits / 8), 2);
  put(static_cast<uint32_t>(bits), 2);
  f << "data";
  put(bytes, 4);
  for (const int32_t v : x) put(static_cast<uint32_t>(v), bits / 8);
}
struct Wav {
  int rate = 0, channels = 0, bits = 0;
  std::vector<int32_t> x;
};
Wav read_wav(const std::string& path) {
  std::ifstream f(fs::u8path(path), std::ios::binary);
  const std::string s((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
  const auto get = [&](size_t at, int n) {
    uint32_t v = 0;
    for (int i = 0; i < n; ++i) v |= static_cast<uint32_t>(static_cast<uint8_t>(s[at + static_cast<size_t>(i)])) << (8 * i);
    return v;
  };
  Wav w;
  for (size_t at = 12; at + 8 <= s.size();) {
    const std::string id = s.substr(at, 4);
    const size_t n = get(at + 4, 4);
    if (id == "fmt ") {
      w.channels = static_cast<int>(get(at + 10, 2));
      w.rate = static_cast<int>(get(at + 12, 4));
      w.bits = static_cast<int>(get(at + 22, 2));
    } else if (id == "data") {
      const auto b = static_cast<size_t>(w.bits / 8);
      for (size_t i = at + 8; i + b <= std::min(s.size(), at + 8 + n); i += b)
        w.x.push_back(static_cast<int32_t>(get(i, static_cast<int>(b)) << (32 - w.bits)) >> (32 - w.bits));
    }
    at += 8 + n + (n & 1);
  }
  return w;
}
std::vector<int32_t> noise(size_t n, int bits) {
  std::mt19937 rng(5);
  std::uniform_int_distribution<int32_t> d(-(1 << (bits - 1)), (1 << (bits - 1)) - 1);
  std::vector<int32_t> x(n);
  for (auto& v : x) v = d(rng);
  return x;
}
ExtractRequest request(const std::string& from, int64_t a, int64_t b, const std::string& to) {
  ExtractRequest r;
  r.locator = from;
  r.start_fl = a;
  r.end_fl = b;
  r.out_path = to;
  return r;
}
Json run(const ExtractRequest& r) {
  ac::core::CancelToken token;
  const ExtractOutcome o = extract_audio(r, token, nullptr);
  EXPECT_EQ(o.code, AC_OK) << o.message;
  return o.code == AC_OK ? Json::parse(o.json) : Json{{"path", ""}};
}
std::string fail(const ExtractRequest& r, ac_result code) {
  ac::core::CancelToken token;
  const ExtractOutcome o = extract_audio(r, token, nullptr);
  EXPECT_EQ(o.code, code) << o.message;
  return o.message.substr(0, o.message.find(':'));
}

TEST_F(ExtractTest, EveryBitAtEveryRateAndDepth) {
  struct Case {
    int rate, channels, bits;
  };
  int n = 0;
  for (const Case& k : {Case{44100, 2, 16}, Case{48000, 1, 16}, Case{22050, 1, 24}, Case{96000, 2, 24}, Case{48000, 6, 16}}) {
    SCOPED_TRACE(std::to_string(k.rate) + "/" + std::to_string(k.channels) + "/" + std::to_string(k.bits));
    const std::string src = (root_ / ("s" + std::to_string(++n) + ".wav")).u8string();
    const std::vector<int32_t> x = noise(static_cast<size_t>(k.rate) * 6 * static_cast<size_t>(k.channels), k.bits);
    write_wav(fs::u8path(src), k.rate, k.channels, k.bits, x);
    const int64_t a = 2 * S + S / 8, b = 4 * S + S / 4;
    const auto check = [&](const std::string& path, size_t from) {
      const Wav w = read_wav(path);
      EXPECT_EQ(w.rate, k.rate);
      EXPECT_EQ(w.channels, k.channels);
      EXPECT_EQ(w.bits, k.bits);
      const size_t first = static_cast<size_t>(std::llround(k.rate * 2.125)) * static_cast<size_t>(k.channels);
      const size_t last = static_cast<size_t>(std::llround(k.rate * 4.25)) * static_cast<size_t>(k.channels);
      ASSERT_EQ(w.x.size(), last - first);
      EXPECT_TRUE(std::equal(w.x.begin(), w.x.end(), x.begin() + static_cast<std::ptrdiff_t>(first + from)));
    };
    const Json j = run(request(src, a, b, out(("f" + std::to_string(n)).c_str())));
    EXPECT_EQ(j["sampleRate"], k.rate);
    EXPECT_EQ(j["channels"], k.channels);
    EXPECT_NEAR(j["durationFl"].get<double>(), static_cast<double>(b - a), S / 1000.0);
    EXPECT_EQ(j["codec"], "flac");
    const std::string path = j["path"];
    EXPECT_EQ(fs::u8path(path).extension(), ".m4a");
    EXPECT_EQ(j["bytes"], fs::file_size(fs::u8path(path)));
    // What the app gets when it adds the file to a project.
    ac::core::CancelToken token;
    const Json p = Json::parse(ac::media::probe_media(path, token).json);
    EXPECT_EQ(p["fingerprint"], j["fingerprint"]);
    EXPECT_EQ(p["durationFl"], j["durationFl"]);
    // The FLAC file and the fallback both hold the samples of the source.
    ExtractRequest again = request(path, 0, 10 * S, out(("g" + std::to_string(n)).c_str()));
    again.force_wav = true;
    check(run(again)["path"], 0);
    ExtractRequest wav = request(src, a, b, out(("w" + std::to_string(n)).c_str()));
    wav.force_wav = true;
    check(run(wav)["path"], 0);
  }
}

// Same time axis as the preview, whatever the container.
TEST_F(ExtractTest, SamplesAreWhereThePreviewHasThem) {
  const std::string src = fixture("h264_aac_320x180_2s.mp4");
  const Json j = run(request(src, S / 2, 19 * S / 10, out("a")));
  std::unique_ptr<ac::audio::FfmpegAudioReader> a, b;
  std::string why;
  ASSERT_EQ(ac::audio::FfmpegAudioReader::open(src, &a, &why), AC_OK) << why;
  ASSERT_EQ(ac::audio::FfmpegAudioReader::open(j["path"], &b, &why), AC_OK) << why;
  const int n = 48000;
  std::vector<float> x(static_cast<size_t>(24000 + 4800 + n) * 2), y(static_cast<size_t>(n) * 2);
  // From the start: right after a jump the first AAC packet is not exact yet.
  ASSERT_TRUE(a->read(0, 24000 + 4800 + n, x.data()));
  x.erase(x.begin(), x.begin() + (24000 + 4800) * 2);
  ASSERT_TRUE(b->read(4800, n, y.data()));
  double err = 0, all = 0;
  for (size_t i = 0; i < x.size(); ++i) {
    err += (x[i] - y[i]) * static_cast<double>(x[i] - y[i]);
    all += x[i] * static_cast<double>(x[i]);
  }
  EXPECT_GT(all, 0);
  EXPECT_LT(err, all * 1e-6);
}

TEST_F(ExtractTest, JumpsLandOnTheSample) {
  // A long compressed source: its own FLAC copy, 40 s of numbers.
  const int rate = 48000;
  std::vector<int32_t> x(static_cast<size_t>(rate) * 40);
  for (size_t i = 0; i < x.size(); ++i) x[i] = static_cast<int32_t>(i % 65536) - 32768;
  const std::string src = (root_ / "n.wav").u8string();
  write_wav(fs::u8path(src), rate, 1, 16, x);
  const std::string flac = run(request(src, 0, 40 * S, out("n")))["path"];
  int k = 0;
  for (const std::string& from : {src, flac}) {
    for (const int64_t at : {int64_t{0}, S / 3, 11 * S + 12345, 38 * S + S / 7}) {
      ExtractRequest r = request(from, at, at + S, out(("j" + std::to_string(++k)).c_str()));
      r.force_wav = true;
      const Wav w = read_wav(run(r)["path"]);
      ASSERT_EQ(w.x.size(), static_cast<size_t>(rate));
      const auto first = static_cast<int32_t>(std::llround(static_cast<double>(at) * rate / S));
      for (int i = 0; i < rate; ++i) ASSERT_EQ(w.x[static_cast<size_t>(i)], (first + i) % 65536 - 32768) << at << " " << i;
    }
  }
}

TEST_F(ExtractTest, FadesAndTheEndOfTheSource) {
  const std::string src = (root_ / "c.wav").u8string();
  write_wav(fs::u8path(src), 48000, 1, 16, std::vector<int32_t>(48000 * 4, 20000));
  ExtractRequest r = request(src, S, 10 * S, out("f"));  // ends with the source
  r.fade_in_fl = S / 2;
  r.fade_out_fl = S;
  r.force_wav = true;
  Json j = run(r);
  Wav w = read_wav(j["path"]);
  ASSERT_EQ(w.x.size(), 144000u);
  EXPECT_EQ(j["durationFl"], 3 * S);
  EXPECT_EQ(w.x[0], 0);
  EXPECT_NEAR(w.x[12000], 10000, 2);
  EXPECT_EQ(w.x[24000], 20000);
  EXPECT_EQ(w.x[95000], 20000);
  EXPECT_NEAR(w.x[120000], 10000, 2);
  EXPECT_EQ(w.x.back(), 0);
  for (size_t i = 1; i < w.x.size(); ++i) ASSERT_LE(std::abs(w.x[i] - w.x[i - 1]), 2) << i;
  // Longer than the sound: both shrink.
  r = request(src, 0, S, out("g"));
  r.fade_in_fl = r.fade_out_fl = 3 * S;
  r.force_wav = true;
  w = read_wav(run(r)["path"]);
  EXPECT_NEAR(w.x[24000], 20000, 3);
  EXPECT_NEAR(w.x[12000], 10000, 3);
  EXPECT_NEAR(w.x[36000], 10000, 3);
}

TEST_F(ExtractTest, FailuresLeaveNoFile) {
  const std::string src = (root_ / "n.wav").u8string();
  write_wav(fs::u8path(src), 48000, 2, 16, noise(48000 * 2 * 20, 16));
  EXPECT_EQ(fail(request(src, 30 * S, 32 * S, out("a")), AC_ERR_INVALID_ARGUMENT), "bad_range");
  EXPECT_EQ(fail(request(src, 195 * S / 10, 32 * S, out("a")), AC_ERR_INVALID_ARGUMENT), "bad_range");
  EXPECT_EQ(fail(request(fixture("still_64x48.png"), 0, 2 * S, out("a")), AC_ERR_INVALID_STATE), "no_audio");
  EXPECT_EQ(fail(request(src + "x", 0, 2 * S, out("a")), AC_ERR_NOT_FOUND), "media_not_found");
  EXPECT_EQ(fail(request(src, 0, 2 * S, (root_ / "none" / "a").u8string()), AC_ERR_IO), "io_error");
  for (const bool wav : {false, true}) {
    ExtractRequest r = request(src, 0, 20 * S, out("a"));
    r.force_wav = wav;
    r.disk_full_after = 1 << 20;
    EXPECT_EQ(fail(r, AC_ERR_DISK_FULL), "disk_full");
    r.disk_full_after = -1;
    ac::core::CancelSource source;
    const ExtractOutcome o = extract_audio(r, source.token(), [&](double p) {
      if (p > 0.4) source.cancel();
    });
    EXPECT_EQ(o.code, AC_ERR_CANCELLED);
  }
  EXPECT_EQ(files(), 0u);
  // An existing file is never touched.
  const std::string path = run(request(src, 0, 2 * S, out("a")))["path"];
  const auto size = fs::file_size(fs::u8path(path));
  EXPECT_EQ(fail(request(src, 0, 9 * S, out("a")), AC_ERR_INVALID_ARGUMENT), "target_exists");
  EXPECT_EQ(fs::file_size(fs::u8path(path)), size);
  EXPECT_EQ(files(), 1u);
}

TEST_F(ExtractTest, Api) {
  const std::string src = (root_ / "n.wav").u8string();
  write_wav(fs::u8path(src), 48000, 2, 16, noise(48000 * 2 * 60, 16));
  const auto params = [&](int64_t a, int64_t b, Json more = Json::object()) {
    Json j{{"locator", src}, {"startFl", a}, {"endFl", b}, {"outPath", out("bài hát.v1")}};
    j.update(more);
    return j;
  };
  ac_task_id id = 0;
  const auto refused = [&](const Json& p, const char* why) {
    EXPECT_EQ(start(p, &id), AC_ERR_INVALID_ARGUMENT);
    EXPECT_EQ(std::string(ac_last_error_message()).rfind(why, 0), 0u) << ac_last_error_message();
  };
  refused(params(0, S - 1), "bad_range");
  refused(params(5 * S, S), "bad_range");
  refused(params(-S, 5 * S), "bad_range");
  refused(params(0, 3600 * S + 1), "bad_range");
  refused(params(0, 9 * S, {{"fadeInFl", 5 * S + 1}}), "bad_range");
  refused(params(0, 9 * S, {{"fadeOutFl", -1}}), "bad_range");
  refused(params(0, 9 * S, {{"outPath", ""}}), "bad_params");
  refused({{"locator", src}}, "bad_params");
  EXPECT_EQ(ac_audio_extract_start(engine_, nullptr, &id), AC_ERR_INVALID_ARGUMENT);

  const auto wait = [&](Json* json) {
    const auto end = std::chrono::steady_clock::now() + 30s;
    while (std::chrono::steady_clock::now() < end) {
      ac_event ev;
      if (ac_engine_poll_event(engine_, &ev) != 1) {
        std::this_thread::sleep_for(2ms);
        continue;
      }
      const int32_t type = ev.type;
      const bool mine = ev.task_id == id;
      if (mine && ev.json != nullptr) *json = Json::parse(ev.json, nullptr, false);
      ac_event_dispose(&ev);
      if (mine && (type == AC_EVENT_TASK_COMPLETED || type == AC_EVENT_TASK_FAILED || type == AC_EVENT_TASK_CANCELLED)) return type;
    }
    return -1;
  };
  Json j;
  ASSERT_EQ(start(params(0, 60 * S), &id), AC_OK) << ac_last_error_message();
  ac_task_cancel(engine_, id);
  EXPECT_EQ(wait(&j), AC_EVENT_TASK_CANCELLED);
  EXPECT_EQ(files(), 0u);
  ASSERT_EQ(start(params(S, 4 * S), &id), AC_OK) << ac_last_error_message();
  ASSERT_EQ(wait(&j), AC_EVENT_TASK_COMPLETED) << j.dump();
  EXPECT_EQ(j["path"], out("bài hát.v1.m4a"));
  EXPECT_EQ(j["durationFl"], 3 * S);
  EXPECT_EQ(files(), 1u);
}

TEST_F(ExtractTest, Speed) {
  const char* from = std::getenv("AUTOCUT_EXTRACT_SOURCE");
  if (from == nullptr) GTEST_SKIP() << "AUTOCUT_EXTRACT_SOURCE not set";
  ac::core::CancelToken token;
  const int64_t dur = Json::parse(ac::media::probe_media(from, token).json)["durationFl"];
  const auto timed = [&](const char* what, int64_t a, int64_t b) {
    const auto t = std::chrono::steady_clock::now();
    const Json j = run(request(from, a, b, out(what)));
    std::printf("[ info ] %s: %.2f s, %lld KB\n", what,
                std::chrono::duration<double>(std::chrono::steady_clock::now() - t).count(),
                static_cast<long long>(j["bytes"].get<int64_t>() / 1024));
  };
  timed("first 5 min", 0, std::min(dur, 300 * S));
  timed("last 5 min", std::max<int64_t>(0, dur - 300 * S), dur);
  timed("last 30 s", std::max<int64_t>(0, dur - 30 * S), dur);
}

#endif

}  // namespace
