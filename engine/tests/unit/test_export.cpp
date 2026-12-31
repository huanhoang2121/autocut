// BE-8: export settings (pure) and end-to-end export (GPU +
// FFmpeg): export a short timeline, probe/decode the file back, encoder
// fallback (init/runtime), cancel, busy, validation.
#include <gtest/gtest.h>

#include <chrono>
#include <cmath>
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
#include "text/text_layer.h"
#include "core/flicks.h"
#include "export/export_settings.h"
#include "model/json_io.h"
#include "model/types.h"

#if defined(AC_HAVE_FFMPEG)
#include "audio/audio_reader.h"
#include "audio/mixer.h"
#include "export/encoder.h"
#include "media/decoder.h"
#include "media/partial_file.h"
#include "media/partial_plan.h"
#include "partial_test_util.h"
extern "C" {
#include <libswscale/swscale.h>
}
#endif

using namespace std::chrono_literals;
namespace fs = std::filesystem;
using Json = nlohmann::json;
namespace ex = ac::exporter;

namespace {

constexpr int64_t S = ac::core::kFlicksPerSecond;

ex::Availability all_available() {
  ex::Availability a;
  a.system_h264 = a.system_hevc = a.x264 = a.x265 = true;
  return a;
}

ac_result parse(const char* json, const ex::Availability& a, ex::Settings* s, std::string* why) {
  return ex::parse_settings(json, a, s, why);
}

}  // namespace

TEST(ExportSettings, DefaultsAndFields) {
  ex::Settings s;
  std::string why;
  ASSERT_EQ(parse(nullptr, all_available(), &s, &why), AC_OK);
  EXPECT_EQ(s.short_side, 1080);
  EXPECT_EQ(s.codec, ex::Codec::H264);
  EXPECT_EQ(s.encoder, ex::EncoderKind::System);
  EXPECT_TRUE(s.allow_fallback);
  ASSERT_EQ(parse(R"({"shortSide":720,"fps":{"num":60,"den":1},"videoCodec":"hevc","encoder":"x265",
                     "encoderPreset":"best","quality":"high","allowFallback":false,
                     "audio":{"codec":"aac","sampleRate":48000,"channels":2}})",
                  all_available(), &s, &why),
            AC_OK)
      << why;
  EXPECT_EQ(s.short_side, 720);
  EXPECT_EQ(s.fps.num, 60);
  EXPECT_EQ(s.codec, ex::Codec::Hevc);
  EXPECT_EQ(s.encoder, ex::EncoderKind::X265);
  EXPECT_EQ(s.preset, ex::Preset::Best);
  EXPECT_EQ(s.quality, ex::Quality::High);
  EXPECT_FALSE(s.allow_fallback);
}

TEST(ExportSettings, ValidationReasons) {
  ex::Settings s;
  std::string why;
  EXPECT_EQ(parse(R"({"videoCodec":"h264","encoder":"x265"})", all_available(), &s, &why), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(why, "encoder_codec_mismatch");
  ex::Availability lgpl = all_available();
  lgpl.x264 = lgpl.x265 = false;
  EXPECT_EQ(parse(R"({"encoder":"x264"})", lgpl, &s, &why), AC_ERR_UNSUPPORTED_ON_DEVICE);
  EXPECT_EQ(why, "encoder_not_in_build");
  ex::Availability mobile = all_available();
  mobile.desktop = false;
  EXPECT_EQ(parse(R"({"videoCodec":"hevc","encoder":"x265"})", mobile, &s, &why), AC_ERR_UNSUPPORTED_ON_DEVICE);
  EXPECT_EQ(why, "desktop_only");
  ex::Availability no_hevc = lgpl;
  no_hevc.system_hevc = false;
  EXPECT_EQ(parse(R"({"videoCodec":"hevc"})", no_hevc, &s, &why), AC_ERR_UNSUPPORTED_ON_DEVICE);
  EXPECT_EQ(why, "codec_unavailable");
  for (const char* bad : {R"({"shortSide":100})", R"({"shortSide":"1080"})", R"({"fps":{"num":0,"den":1}})",
                          R"({"quality":"ultra"})", R"({"audio":{"sampleRate":44100}})", "[1]", "{bad"}) {
    EXPECT_EQ(parse(bad, all_available(), &s, &why), AC_ERR_INVALID_ARGUMENT) << bad;
  }
}

TEST(ExportSettings, SizeBitrateFrames) {
  ex::Settings s;
  int32_t w = 0, h = 0;
  ex::output_size(s, 1080, 1920, &w, &h);
  EXPECT_EQ(w, 1080);
  EXPECT_EQ(h, 1920);
  s.short_side = 720;
  ex::output_size(s, 1920, 1080, &w, &h);
  EXPECT_EQ(w, 1280);
  EXPECT_EQ(h, 720);
  s.short_side = 405;  // odd sizes are rounded to even
  ex::output_size(s, 1080, 1080, &w, &h);
  EXPECT_EQ(w % 2, 0);
  EXPECT_EQ(h, w);
  s.short_side = 1080;
  const int64_t b1080 = ex::video_bitrate(s, 1920, 1080);
  EXPECT_EQ(b1080, 10'000'000);
  EXPECT_LT(ex::video_bitrate(s, 1280, 720), b1080);
  s.quality = ex::Quality::High;
  EXPECT_GT(ex::video_bitrate(s, 1920, 1080), b1080);
  s.codec = ex::Codec::Hevc;
  EXPECT_LT(ex::video_bitrate(s, 1920, 1080), 16'000'000);
  s = ex::Settings();
  EXPECT_EQ(ex::frame_count(s, 2 * S), 60);
  EXPECT_EQ(ex::frame_count(s, 2 * S + 1), 61);
  EXPECT_EQ(ex::frame_count(s, 0), 0);
  EXPECT_EQ(ex::frame_time_fl(s, 30), S);
}

TEST(ExportSettings, EstimateJson) {
  ac::model::Document doc;
  auto track = std::make_shared<ac::model::Track>();
  track->type = ac::model::TrackType::Main;
  auto clip = std::make_shared<ac::model::Clip>();
  clip->src_out_fl = 60 * S;
  track->items.push_back(clip);
  doc.tracks.push_back(track);
  ex::Settings s;
  const Json j = Json::parse(ex::estimate_json(s, doc, "h264_mf"));
  EXPECT_TRUE(j["supported"].get<bool>());
  EXPECT_EQ(j["width"], 1080);
  EXPECT_EQ(j["height"], 1920);
  EXPECT_EQ(j["encoder"], "h264_mf");
  EXPECT_EQ(j["rateControl"], "bitrate");
  EXPECT_EQ(j["frames"], 1800);
  // A range counts alone; past the end it is clamped.
  ex::Settings part = s;
  part.range_start_fl = 50 * S;
  part.range_end_fl = 70 * S;
  int64_t from = 0, to = 0;
  ex::export_range(part, 60 * S, &from, &to);
  EXPECT_EQ(from, 50 * S);
  EXPECT_EQ(to, 60 * S);
  // 60 s at 10 Mbps + 192 kbps ~= 76 MB.
  EXPECT_NEAR(j["estimatedBytes"].get<double>(), 60.0 * (10e6 + 192e3) / 8.0, 2e6);
}

#if defined(AC_HAVE_GPU)

namespace {

std::string fixture(const char* name) {
  return (fs::u8path(AC_TEST_FIXTURES_DIR) / "media" / name).u8string();
}

class ExportTest : public ::testing::Test {
 protected:
  void SetUp() override {
    std::random_device rd;
    root_ = fs::temp_directory_path() / fs::u8path(u8"autocut_xuất_" + std::to_string(rd()));
    fs::create_directories(root_);
    const std::string app = (root_ / "app").u8string(), cache = (root_ / "cache").u8string(),
                      temp = (root_ / "temp").u8string();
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
    ex::force_system_encoder_failure(0);
    if (project_ != nullptr) ac_project_close(project_);
    if (engine_ != nullptr) ac_engine_destroy(engine_);
    std::error_code ec;
    fs::remove_all(root_, ec);
  }

  Json exec(const Json& cmd) {
    char* out = nullptr;
    EXPECT_EQ(ac_project_execute(project_, cmd.dump().c_str(), &out), AC_OK) << ac_last_error_message() << cmd.dump();
    Json j = out != nullptr ? Json::parse(out) : Json();
    ac_string_free(out);
    return j;
  }

  struct Done {
    int32_t type = 0;
    ac_result error = AC_OK;
    Json json;
    std::vector<Json> fallbacks;
    int progress_events = 0;
  };

  // Waits for the end of `task`, collecting fallback/progress events.
  Done wait(ac_task_id task, std::chrono::seconds timeout = 60s) {
    Done d;
    const auto deadline = std::chrono::steady_clock::now() + timeout;
    while (std::chrono::steady_clock::now() < deadline) {
      ac_event ev;
      if (ac_engine_poll_event(engine_, &ev) != 1) {
        std::this_thread::sleep_for(2ms);
        continue;
      }
      const bool mine = ev.task_id == task;
      const int32_t type = ev.type;
      Json j = ev.json != nullptr ? Json::parse(ev.json, nullptr, false) : Json();
      const ac_result err = ev.error;
      ac_event_dispose(&ev);
      if (!mine) continue;
      if (type == AC_EVENT_EXPORT_ENCODER_FALLBACK) d.fallbacks.push_back(j);
      if (type == AC_EVENT_TASK_PROGRESS) ++d.progress_events;
      if (type == AC_EVENT_TASK_COMPLETED || type == AC_EVENT_TASK_FAILED || type == AC_EVENT_TASK_CANCELLED) {
        d.type = type;
        d.error = err;
        d.json = j;
        return d;
      }
    }
    ADD_FAILURE() << "task timeout";
    return d;
  }

  Json probe(const std::string& path) {
    ac_task_id task = 0;
    EXPECT_EQ(ac_media_probe_start(engine_, path.c_str(), &task), AC_OK);
    const Done d = wait(task);
    EXPECT_EQ(d.type, AC_EVENT_TASK_COMPLETED) << d.json.dump();
    return d.json;
  }

  // 16:9 project with the 2 s H.264/AAC fixture on the main track.
  std::string make_project() {
    const std::string v = fixture("h264_aac_320x180_2s.mp4");
    const Json pr = probe(v);
    const Json init = {{"name", "p"}, {"aspect", "16:9"}, {"fps", {{"num", 30}, {"den", 1}}}};
    EXPECT_EQ(ac_project_create(engine_, (root_ / "proj").u8string().c_str(), init.dump().c_str(), &project_), AC_OK)
        << ac_last_error_message();
    const Json m = exec({{"cmd", "media.add"}, {"locator", v}, {"probe", pr}});
    return exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}})["clipId"];
  }

  Done export_to(const std::string& out, const Json& settings) {
    ac_task_id task = 0;
    EXPECT_EQ(ac_export_start(project_, settings.dump().c_str(), out.c_str(), &task), AC_OK) << ac_last_error_message();
    return wait(task);
  }

  // Decoded video frames of a file (software).
  static int64_t count_frames(const std::string& path) {
    std::unique_ptr<ac::media::VideoDecoder> d;
    std::string msg;
    ac::media::DecoderOptions o;
    o.prefer_hw = false;
    EXPECT_EQ(ac::media::VideoDecoder::open(path, o, &d, &msg), AC_OK) << msg;
    if (!d) return -1;
    int64_t n = 0;
    while (d->next(&msg) == ac::media::VideoDecoder::Status::Frame) ++n;
    return n;
  }

  // Frame at time t of a file, decoded in software and scaled to w x h RGBA.
  static std::vector<uint8_t> frame_rgba(const std::string& path, int64_t t, int w, int h) {
    std::unique_ptr<ac::media::VideoDecoder> d;
    std::string msg;
    ac::media::DecoderOptions o;
    o.prefer_hw = false;
    EXPECT_EQ(ac::media::VideoDecoder::open(path, o, &d, &msg), AC_OK) << msg;
    std::vector<uint8_t> out(static_cast<size_t>(w) * h * 4);
    if (!d) return out;
    ac::media::FramePtr held(av_frame_alloc());
    while (d->next(&msg) == ac::media::VideoDecoder::Status::Frame) {
      if (d->frame_time_fl() > t) break;
      av_frame_unref(held.get());
      av_frame_ref(held.get(), d->frame());
    }
    SwsContext* sc = sws_getContext(held->width, held->height, static_cast<AVPixelFormat>(held->format), w, h,
                                    AV_PIX_FMT_RGBA, SWS_BILINEAR, nullptr, nullptr, nullptr);
    // Honour the frame's matrix/range tags (export writes BT.709; the fixture is untagged = BT.601).
    const int cs = held->colorspace == AVCOL_SPC_BT709 ? SWS_CS_ITU709 : SWS_CS_DEFAULT;
    sws_setColorspaceDetails(sc, sws_getCoefficients(cs), held->color_range == AVCOL_RANGE_JPEG ? 1 : 0,
                             sws_getCoefficients(SWS_CS_DEFAULT), 1, 0, 1 << 16, 1 << 16);
    uint8_t* planes[4] = {out.data(), nullptr, nullptr, nullptr};
    const int strides[4] = {w * 4, 0, 0, 0};
    sws_scale(sc, held->data, held->linesize, 0, held->height, planes, strides);
    sws_freeContext(sc);
    return out;
  }

  static double audio_rms(const std::string& path, int64_t from, int frames) {
    std::unique_ptr<ac::audio::FfmpegAudioReader> r;
    std::string msg;
    EXPECT_EQ(ac::audio::FfmpegAudioReader::open(path, &r, &msg), AC_OK) << msg;
    if (!r) return 0;
    std::vector<float> buf(static_cast<size_t>(frames) * 2);
    r->read(from, frames, buf.data());
    double s = 0;
    for (float v : buf) s += v * v;
    return std::sqrt(s / static_cast<double>(buf.size()));
  }

  fs::path root_;
  ac_engine* engine_ = nullptr;
  ac_project* project_ = nullptr;
};

const Json kSmall = {{"shortSide", 360}, {"quality", "low"}};

}  // namespace

TEST_F(ExportTest, ExportsH264AacAndProbesBack) {
  make_project();
  const std::string out = (root_ / u8"xuất.mp4").u8string();
  const Done d = export_to(out, kSmall);
  ASSERT_EQ(d.type, AC_EVENT_TASK_COMPLETED) << d.json.dump();
  // Virtual machines have no hardware encoder: then the change is reported.
  const bool hardware = ex::encoder_availability().hardware_h264;
  EXPECT_EQ(d.fallbacks.size(), hardware ? 0u : 1u);
  EXPECT_GT(d.progress_events, 0);
  EXPECT_EQ(d.json["path"], out);
  EXPECT_EQ(d.json["frames"], 60);
  EXPECT_EQ(d.json["width"], 640);
  EXPECT_EQ(d.json["height"], 360);
  EXPECT_EQ(d.json["encoder"]["requested"], "system");
  EXPECT_EQ(d.json["encoder"]["fallback"].get<bool>(), !hardware);
  EXPECT_GT(d.json["bytes"].get<int64_t>(), 10000);
  EXPECT_FALSE(fs::exists(fs::u8path(out + ".part")));
  std::printf("[ info ] 2 s 640x360 export: %lld ms, encoder %s, %lld bytes\n",
              static_cast<long long>(d.json["elapsedMs"].get<int64_t>()), d.json["encoder"]["used"].dump().c_str(),
              static_cast<long long>(d.json["bytes"].get<int64_t>()));

  const Json p = probe(out);
  EXPECT_EQ(p["video"]["codec"], "h264");
  EXPECT_EQ(p["video"]["width"], 640);
  EXPECT_EQ(p["video"]["height"], 360);
  EXPECT_EQ(p["video"]["fps"]["num"].get<int64_t>() / p["video"]["fps"]["den"].get<int64_t>(), 30);
  EXPECT_EQ(p["audio"]["codec"], "aac");
  EXPECT_EQ(p["audio"]["sampleRate"], 48000);
  EXPECT_EQ(p["audio"]["channels"], 2);
  EXPECT_NEAR(static_cast<double>(p["durationFl"].get<int64_t>()) / S, 2.0, 0.05);
  EXPECT_EQ(count_frames(out), 60);
  // Picture: frame at 1 s matches the source (GPU NV12 conversion, lossy encode).
  const auto a = frame_rgba(fixture("h264_aac_320x180_2s.mp4"), S, 640, 360);
  const auto b = frame_rgba(out, S, 640, 360);
  double diff = 0;
  for (size_t i = 0; i < a.size(); i += 4) {
    for (int c = 0; c < 3; ++c) diff += std::abs(static_cast<int>(a[i + c]) - static_cast<int>(b[i + c]));
  }
  diff /= static_cast<double>(a.size() / 4 * 3);
  std::printf("[ info ] exported frame vs source: mean abs diff %.2f / 255\n", diff);
  EXPECT_LT(diff, 6.0);
  // Sound came through the audio graph (source has a tone).
  const double src = audio_rms(fixture("h264_aac_320x180_2s.mp4"), 48000, 9600);
  const double dst = audio_rms(out, 48000, 9600);
  EXPECT_GT(dst, 0.5 * src);
  EXPECT_LT(dst, 1.5 * src);
}

// BUG-001: mono -12 dBFS tone on an audio track -> each exported channel -12 dBFS +-0.5 dB.
// F-074: one child clip = one range, from the project as it was read before.
TEST_F(ExportTest, RangeOfAnEarlierDocumentIsFrameExact) {
  const std::string clip = make_project();
  char* text = nullptr;
  ASSERT_EQ(ac_project_get_json(project_, "project", &text), AC_OK);
  const Json document = Json::parse(text);
  ac_string_free(text);
  exec({{"cmd", "clip.set_volume"}, {"clipId", clip}, {"volume", 0.0}});  // edited after the click
  const int64_t F = S / 30;
  Json st = kSmall;
  st["rangeFl"] = {20 * F, 50 * F};
  char* est = nullptr;
  ASSERT_EQ(ac_export_estimate(project_, st.dump().c_str(), &est), AC_OK);
  EXPECT_EQ(Json::parse(est)["frames"], 30);
  ac_string_free(est);
  st["document"] = document;
  const std::string out = (root_ / "range.mp4").u8string();
  const Done d = export_to(out, st);
  ASSERT_EQ(d.type, AC_EVENT_TASK_COMPLETED) << d.json.dump();
  EXPECT_EQ(d.json["frames"], 30);
  EXPECT_EQ(d.json["durationFl"], 30 * F);
  EXPECT_EQ(count_frames(out), 30);
  // Frame k of the file is frame 20 + k of the source, not a neighbour.
  const auto got = frame_rgba(out, 0, 640, 360);
  const auto diff = [&](int64_t src_frame) {
    const auto a = frame_rgba(fixture("h264_aac_320x180_2s.mp4"), src_frame * F, 640, 360);
    double sum = 0;
    for (size_t i = 0; i < a.size(); ++i) sum += std::abs(static_cast<int>(a[i]) - static_cast<int>(got[i]));
    return sum / static_cast<double>(a.size());
  };
  EXPECT_LT(diff(20), diff(19));
  EXPECT_LT(diff(20), diff(21));
  const double src = audio_rms(fixture("h264_aac_320x180_2s.mp4"), 48000, 9600);
  EXPECT_GT(audio_rms(out, 16000, 9600), 0.5 * src);
  st["rangeFl"] = {90 * F, 100 * F};
  ac_task_id task = 0;
  EXPECT_EQ(ac_export_start(project_, st.dump().c_str(), out.c_str(), &task), AC_ERR_INVALID_ARGUMENT);
}

TEST_F(ExportTest, MonoSourceKeepsItsLevelOnBothChannels) {
  const std::string video = make_project();
  exec({{"cmd", "clip.set_volume"}, {"clipIds", {video}}, {"volume", 0.0}});
  const std::string tone = fixture("tone_mono_m12dbfs_2s.wav");
  const Json m = exec({{"cmd", "media.add"}, {"locator", tone}, {"probe", probe(tone)}});
  exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}, {"atFl", 0}});
  const std::string out = (root_ / "mono.mp4").u8string();
  ASSERT_EQ(export_to(out, kSmall).type, AC_EVENT_TASK_COMPLETED);
  std::unique_ptr<ac::audio::FfmpegAudioReader> r;
  std::string msg;
  ASSERT_EQ(ac::audio::FfmpegAudioReader::open(out, &r, &msg), AC_OK) << msg;
  const int frames = 48000;
  std::vector<float> buf(static_cast<size_t>(frames) * 2);
  ASSERT_TRUE(r->read(24000, frames, buf.data()));
  for (int ch = 0; ch < 2; ++ch) {
    double s = 0;
    for (int i = 0; i < frames; ++i) s += static_cast<double>(buf[static_cast<size_t>(i) * 2 + ch]) * buf[static_cast<size_t>(i) * 2 + ch];
    const double dbfs = 20.0 * std::log10(std::sqrt(s / frames) * std::sqrt(2.0));  // sine: peak = rms * sqrt(2)
    std::printf("[ info ] mono -12 dBFS source -> exported channel %d: %.2f dBFS\n", ch, dbfs);
    EXPECT_NEAR(dbfs, -12.0, 0.5) << "channel " << ch;
  }
}

// F-018 item 10, F-055 item 9: a looped song and a music region in the file are
// what the preview plays (the same mixer on the same document), at the same time.
TEST_F(ExportTest, LoopedMusicAndMusicRegionsMatchThePreview) {
  const std::string first = make_project();
  Json clips = Json::array({first});
  for (int i = 0; i < 3; ++i) clips.push_back(exec({{"cmd", "clip.duplicate"}, {"clipId", first}})["created"][0]);
  exec({{"cmd", "clip.set_volume"}, {"clipIds", clips}, {"volume", 0.0}});
  const std::string tone = fixture("tone_mono_m12dbfs_2s.wav");
  const Json m = exec({{"cmd", "media.add"}, {"locator", tone}, {"probe", probe(tone)}});
  const std::string music = exec({{"cmd", "music.add"}, {"mediaIds", {m["mediaId"]}}, {"atFl", 0}})["clipIds"][0];
  exec({{"cmd", "clip.set_fade"}, {"clipIds", {music}}, {"inFl", 0}});
  const Json looped = exec({{"cmd", "music.set_loop"}, {"clipId", music}, {"loop", true}});
  EXPECT_GT(looped["durationFl"].get<int64_t>(), 7 * S);
  exec({{"cmd", "clip.set_fade"}, {"clipIds", {music}}, {"outFl", 0}});
  exec({{"cmd", "regions.add"}, {"purpose", "music"}, {"regions", {{{"clipId", music}, {"startFl", 5 * S}, {"endFl", 6 * S}}}}});
  const std::string out = (root_ / "loop.mp4").u8string();
  ASSERT_EQ(export_to(out, kSmall).type, AC_EVENT_TASK_COMPLETED);

  char* text = nullptr;
  ASSERT_EQ(ac_project_get_json(project_, "project", &text), AC_OK);
  const ac::model::Document doc = ac::model::document_from_json(Json::parse(text));
  ac_string_free(text);
  std::unique_ptr<ac::audio::FfmpegAudioReader> song, file;
  std::string msg;
  ASSERT_EQ(ac::audio::FfmpegAudioReader::open(tone, &song, &msg), AC_OK) << msg;
  ASSERT_EQ(ac::audio::FfmpegAudioReader::open(out, &file, &msg), AC_OK) << msg;
  const int n = 7 * 48000;
  std::vector<float> want(static_cast<size_t>(n) * 2), got(want.size());
  ac::audio::Mixer mixer;
  for (int i = 0; i < n; i += 480)
    mixer.mix(doc, i, 480, want.data() + static_cast<ptrdiff_t>(i) * 2, [&](const ac::model::MediaRef&) { return song.get(); });
  ASSERT_TRUE(file->read(0, n, got.data()));
  const auto level = [](const std::vector<float>& x, int from, int count) {
    double s = 0;
    for (int i = from; i < from + count; ++i) s += static_cast<double>(x[static_cast<size_t>(i) * 2]) * x[static_cast<size_t>(i) * 2];
    return 10 * std::log10(s / count + 1e-10);
  };
  for (int i = 4800; i + 2400 <= n; i += 2400) {
    const double a = level(want, i, 2400), b = level(got, i, 2400);
    if (a > -50) EXPECT_NEAR(a, b, 0.7) << i;
    else EXPECT_LT(b, -45) << i;
  }
  double err = 0, all = 0;  // sample by sample: nothing is shifted
  for (int i = 4800; i < 4 * 48000; ++i) {
    const double w = want[static_cast<size_t>(i) * 2], d = w - got[static_cast<size_t>(i) * 2];
    err += d * d;
    all += w * w;
  }
  std::printf("[ info ] looped music, file against preview: %.1f dB\n", 10 * std::log10(err / all));
  EXPECT_LT(err, all * 0.01);
}

// F-071: the level of the music in the file is what the points say, at the right
// time, and the preview plays the same.
TEST_F(ExportTest, MusicVolumeBySceneReachesTheFile) {
  const std::string first = make_project();
  Json clips = Json::array({first});
  for (int i = 0; i < 5; ++i) clips.push_back(exec({{"cmd", "clip.duplicate"}, {"clipId", first}})["created"][0]);
  exec({{"cmd", "clip.set_volume"}, {"clipIds", clips}, {"volume", 0.0}});
  const std::string tone = fixture("tone_mono_m12dbfs_2s.wav");
  const Json m = exec({{"cmd", "media.add"}, {"locator", tone}, {"probe", probe(tone)}});
  const std::string music = exec({{"cmd", "music.add"}, {"mediaIds", {m["mediaId"]}}, {"atFl", 0}})["clipIds"][0];
  exec({{"cmd", "music.set_loop"}, {"clipId", music}, {"loop", true}});
  exec({{"cmd", "clip.set_volume"}, {"clipIds", {music}}, {"volume", 0.8}});
  const std::string plain = (root_ / "plain.mp4").u8string(), out = (root_ / "ducked.mp4").u8string();
  ASSERT_EQ(export_to(plain, kSmall).type, AC_EVENT_TASK_COMPLETED);

  // Speech 4 .. 7.5 s; the cut at 8 s is where the music comes up again.
  exec({{"cmd", "scene.set_kind"}, {"startFl", 4 * S}, {"endFl", 7 * S + S / 2}, {"kind", "speech"}});
  exec({{"cmd", "scene.set_kind"}, {"startFl", 0}, {"endFl", 2 * S}, {"kind", "teaser"}});
  ac_task_id task = 0;
  ASSERT_EQ(ac_music_scene_analyze_start(project_, R"({"mode":"scenes"})", &task), AC_OK) << ac_last_error_message();
  const Done d = wait(task);
  ASSERT_EQ(d.type, AC_EVENT_TASK_COMPLETED) << d.json.dump();
  EXPECT_EQ(d.json["speechSource"], "none");  // nothing but music is heard
  ASSERT_EQ(d.json["scenes"].size(), 4u) << d.json.dump();
  EXPECT_EQ(d.json["scenes"][2]["source"], "user");
  Json apply = d.json;
  apply["cmd"] = "music.auto_volume.apply";
  apply["mode"] = "scenes";
  EXPECT_EQ(exec(apply)["count"], 1);
  ASSERT_EQ(export_to(out, kSmall).type, AC_EVENT_TASK_COMPLETED);

  const auto load = [](const std::string& path, int n) {
    std::unique_ptr<ac::audio::FfmpegAudioReader> r;
    std::string msg;
    EXPECT_EQ(ac::audio::FfmpegAudioReader::open(path, &r, &msg), AC_OK) << msg;
    std::vector<float> x(static_cast<size_t>(n) * 2);
    if (r) EXPECT_TRUE(r->read(0, n, x.data()));
    return x;
  };
  constexpr int kMs = 48, n = 12000 * kMs;
  const std::vector<float> a = load(plain, n), b = load(out, n);
  const auto rms = [](const std::vector<float>& x, int from, int count) {
    double e = 0;
    for (int i = from; i < from + count; ++i) e += static_cast<double>(x[static_cast<size_t>(i) * 2]) * x[static_cast<size_t>(i) * 2];
    return std::sqrt(e / count);
  };
  const auto points_at = [&](int64_t ms) {
    float g = 0;
    EXPECT_EQ(ac_clip_sample_volume_keyframes(project_, music.c_str(), ms * (S / 1000), ms * (S / 1000), 1, &g), AC_OK);
    return static_cast<double>(g);
  };
  EXPECT_NEAR(points_at(1000), 1.0, 1e-6);
  EXPECT_NEAR(points_at(3500), 0.45, 1e-6);
  EXPECT_NEAR(points_at(4000), 0.2, 1e-6);
  EXPECT_NEAR(points_at(8000), 0.2, 1e-6);
  EXPECT_NEAR(points_at(9000), 0.7, 1e-6);
  double worst = 0, late = 0;
  for (int ms = 700; ms < 11900; ms += 10) {
    const double base = rms(a, ms * kMs, 20 * kMs);
    if (base < 0.02) continue;  // fades
    const double got = rms(b, ms * kMs, 20 * kMs) / base;
    worst = std::max(worst, std::abs(20 * std::log10(got / points_at(ms + 10))));
    // How far away the curve has this value.
    double best = 1e9;
    for (int k = -40; k <= 40; ++k)
      if (std::abs(points_at(ms + 10 + k) - got) < 0.01) best = std::min(best, std::abs(static_cast<double>(k)));
    late = std::max(late, best);
  }
  std::printf("[ info ] music level in the file against the points: at most %.2f dB and %.0f ms off\n", worst, late);
  EXPECT_LE(worst, 0.5);
  EXPECT_LE(late, 20);

  // Preview: the same mixer on the same document.
  char* text = nullptr;
  ASSERT_EQ(ac_project_get_json(project_, "project", &text), AC_OK);
  const ac::model::Document doc = ac::model::document_from_json(Json::parse(text));
  ac_string_free(text);
  std::unique_ptr<ac::audio::FfmpegAudioReader> song;
  std::string msg;
  ASSERT_EQ(ac::audio::FfmpegAudioReader::open(tone, &song, &msg), AC_OK) << msg;
  std::vector<float> want(static_cast<size_t>(n) * 2);
  ac::audio::Mixer mixer;
  for (int i = 0; i < n; i += 480)
    mixer.mix(doc, i, 480, want.data() + static_cast<ptrdiff_t>(i) * 2, [&](const ac::model::MediaRef&) { return song.get(); });
  double err = 0, all = 0;
  for (int i = 4800; i < n - 4800; ++i) {
    const double w = want[static_cast<size_t>(i) * 2], e = w - b[static_cast<size_t>(i) * 2];
    err += e * e;
    all += w * w;
  }
  std::printf("[ info ] music with points, file against preview: %.1f dB\n", 10 * std::log10(err / all));
  EXPECT_LT(err, all * 0.01);

  // One undo gives the first file back.
  Json view;
  ASSERT_EQ(ac_project_get_json(project_, "music_volume", &text), AC_OK);
  view = Json::parse(text);
  ac_string_free(text);
  ASSERT_EQ(view["clips"].size(), 1u);
  EXPECT_EQ(view["clips"][0]["stale"], false);
}

TEST_F(ExportTest, SceneAnalysisAndSamplingErrors) {
  const Json init = {{"name", "p"}, {"aspect", "16:9"}, {"fps", {{"num", 30}, {"den", 1}}}};
  ASSERT_EQ(ac_project_create(engine_, (root_ / "proj").u8string().c_str(), init.dump().c_str(), &project_), AC_OK);
  ac_task_id task = 0;
  EXPECT_EQ(ac_music_scene_analyze_start(project_, R"({"mode":"voice"})", &task), AC_ERR_INVALID_STATE);
  EXPECT_EQ(std::string(ac_last_error_message()).rfind("no_main_clip:", 0), 0u);
  for (const char* p : {"", "{}", R"({"mode":"x"})", R"({"mode":3})"})
    EXPECT_EQ(ac_music_scene_analyze_start(project_, p, &task), AC_ERR_INVALID_ARGUMENT) << p;
  EXPECT_EQ(ac_music_scene_analyze_start(project_, nullptr, &task), AC_ERR_INVALID_ARGUMENT);
  const std::string v = fixture("h264_aac_320x180_2s.mp4"), still = fixture("still_64x48.png");
  const std::string c = exec({{"cmd", "clip.insert"}, {"mediaId", exec({{"cmd", "media.add"}, {"locator", v}, {"probe", probe(v)}})["mediaId"]}})["clipId"];
  const std::string i = exec({{"cmd", "clip.insert"}, {"mediaId", exec({{"cmd", "media.add"}, {"locator", still}, {"probe", probe(still)}})["mediaId"]}})["clipId"];
  float g[3] = {0, 0, 0};
  EXPECT_EQ(ac_clip_sample_volume_keyframes(project_, i.c_str(), 0, S, 3, g), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_clip_sample_volume_keyframes(project_, "c_x", 0, S, 3, g), AC_ERR_NOT_FOUND);
  EXPECT_EQ(ac_clip_sample_volume_keyframes(project_, c.c_str(), 0, S, 0, g), AC_ERR_INVALID_ARGUMENT);
  ASSERT_EQ(ac_clip_sample_volume_keyframes(project_, c.c_str(), 0, S, 3, g), AC_OK);
  EXPECT_EQ(g[1], 1.0f);
  exec({{"cmd", "clip.volume_kf.add"}, {"clipId", c}, {"timelineFl", 0}, {"gain", 0}, {"curve", "linear"}});
  exec({{"cmd", "clip.volume_kf.add"}, {"clipId", c}, {"timelineFl", S}, {"gain", 1}});
  ASSERT_EQ(ac_clip_sample_volume_keyframes(project_, c.c_str(), 0, S, 3, g), AC_OK);
  EXPECT_NEAR(g[1], 0.5f, 1e-6);
  EXPECT_EQ(g[2], 1.0f);
  // An error with something to tell.
  const std::string tone = fixture("tone_mono_m12dbfs_2s.wav");
  const Json m = exec({{"cmd", "media.add"}, {"locator", tone}, {"probe", probe(tone)}});
  const std::string music = exec({{"cmd", "music.add"}, {"mediaIds", {m["mediaId"]}}, {"atFl", 0}})["clipIds"][0];
  exec({{"cmd", "clip.volume_kf.add"}, {"clipId", music}, {"timelineFl", S}, {"gain", 0.5}});
  exec({{"cmd", "clip.set_muted"}, {"clipIds", {c}}, {"muted", true}});
  ASSERT_EQ(ac_music_scene_analyze_start(project_, R"({"mode":"voice"})", &task), AC_OK);
  Json apply = wait(task).json;
  apply["cmd"] = "music.auto_volume.apply";
  apply["mode"] = "voice";
  char* out = nullptr;
  EXPECT_EQ(ac_project_execute(project_, apply.dump().c_str(), &out), AC_ERR_INVALID_STATE);
  EXPECT_EQ(std::string(ac_last_error_message()).rfind("user_points_exist:", 0), 0u);
  ASSERT_NE(out, nullptr);
  EXPECT_EQ(Json::parse(out), Json({{"userPoints", 1}}));
  ac_string_free(out);
}

// Voice activity with the real model, on media of which only a part is there.
TEST_F(ExportTest, VoiceActivityIsStoredOnlyForWhatIsThere) {
  char* text = nullptr;
  ASSERT_EQ(ac_asr_info(engine_, 0, &text), AC_OK);
  const Json info = Json::parse(text);
  ac_string_free(text);
  const fs::path whole = root_ / "a.mov", part = root_ / "a.acpart";
  ac::testing::synthesize("h264_bframes_2s.mp4", ac::testing::Recipe{}, whole);
  const auto plan = ac::media::plan_partial(whole, {{20 * S, 24 * S}, {40 * S, 41 * S}}, ac::core::CancelToken());
  ASSERT_EQ(plan.whole, "");
  {
    std::unique_ptr<ac::media::MediaBytes> bytes;
    ASSERT_TRUE(ac::media::MediaBytes::open(whole, &bytes).ok());
    ac::media::PartialWriterSource src(*bytes, plan.info);
    std::vector<char> all(static_cast<size_t>(src.size()));
    ASSERT_TRUE(src.read_at(0, all.data(), all.size()).ok());
    std::ofstream(part, std::ios::binary).write(all.data(), static_cast<std::streamsize>(all.size()));
  }
  const Json init = {{"name", "p"}, {"aspect", "16:9"}, {"fps", {{"num", 30}, {"den", 1}}}};
  ASSERT_EQ(ac_project_create(engine_, (root_ / "proj").u8string().c_str(), init.dump().c_str(), &project_), AC_OK);
  // The project believes the media is whole: the file knows better.
  const Json m = exec({{"cmd", "media.add"}, {"locator", part.u8string()}, {"probe", probe(whole.u8string())}});
  exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}});
  ac_task_id task = 0;
  ASSERT_EQ(ac_music_scene_analyze_start(project_, R"({"mode":"voice"})", &task), AC_OK) << ac_last_error_message();
  Done d = wait(task);
  if (!info["available"].get<bool>()) {
    EXPECT_EQ(d.error, AC_ERR_MODEL_MISSING);
    EXPECT_NE(d.json.dump().find("model_missing"), std::string::npos) << d.json.dump();
    return;
  }
  ASSERT_EQ(d.type, AC_EVENT_TASK_COMPLETED) << d.json.dump();
  EXPECT_EQ(d.json["speechSource"], "vad");
  EXPECT_GT(d.progress_events, 0);
  Json stored;
  for (const auto& e : fs::recursive_directory_iterator(root_))
    if (e.path().extension() == ".json" && e.path().parent_path().u8string().find("-vad1") != std::string::npos)
      stored = Json::parse(std::ifstream(e.path()));
  ASSERT_TRUE(stored.is_object());
  ASSERT_EQ(stored["ranges"].size(), 2u) << stored.dump();
  int64_t known = 0;
  for (const Json& r : stored["ranges"]) known += r["endFl"].get<int64_t>() - r["startFl"].get<int64_t>();
  EXPECT_GE(known, 5 * S);
  EXPECT_LT(known, 30 * S);
  EXPECT_LE(stored["ranges"][0]["startFl"], 20 * S);
  EXPECT_GE(stored["ranges"][0]["endFl"], 24 * S);
}

// F-071 with F-055: points and a region that lowers the music are both heard.
TEST_F(ExportTest, VolumePointsAndMusicRegionsTogether) {
  const std::string first = make_project();
  Json clips = Json::array({first});
  for (int i = 0; i < 4; ++i) clips.push_back(exec({{"cmd", "clip.duplicate"}, {"clipId", first}})["created"][0]);
  exec({{"cmd", "clip.set_volume"}, {"clipIds", clips}, {"volume", 0.0}});
  const std::string tone = fixture("tone_mono_m12dbfs_2s.wav");
  const Json m = exec({{"cmd", "media.add"}, {"locator", tone}, {"probe", probe(tone)}});
  const std::string music = exec({{"cmd", "music.add"}, {"mediaIds", {m["mediaId"]}}, {"atFl", 0}})["clipIds"][0];
  exec({{"cmd", "music.set_loop"}, {"clipId", music}, {"loop", true}});
  const std::string plain = (root_ / "plain.mp4").u8string(), out = (root_ / "both.mp4").u8string();
  ASSERT_EQ(export_to(plain, kSmall).type, AC_EVENT_TASK_COMPLETED);
  // 1.0 until 3 s, 0.2 from 4 s; at half the volume from 2 to 5 s.
  exec({{"cmd", "clip.volume_kf.add"}, {"clipId", music}, {"timelineFl", 3 * S}, {"gain", 1.0}});
  exec({{"cmd", "clip.volume_kf.add"}, {"clipId", music}, {"timelineFl", 4 * S}, {"gain", 0.2}});
  exec({{"cmd", "regions.add"}, {"purpose", "music"}, {"mode", "reduce"}, {"percent", 50},
        {"regions", {{{"clipId", music}, {"startFl", 2 * S}, {"endFl", 5 * S}}}}});
  ASSERT_EQ(export_to(out, kSmall).type, AC_EVENT_TASK_COMPLETED);
  double worst = 0;
  int seen = 0;
  for (int ms = 700; ms < 6300; ms += 50) {
    if (std::abs(ms - 2000) < 400 || std::abs(ms - 5000) < 400) continue;  // fades of the region
    const double base = audio_rms(plain, ms * 48, 960);
    if (base < 0.02) continue;
    float g = 0;
    ASSERT_EQ(ac_clip_sample_volume_keyframes(project_, music.c_str(), (ms + 10) * (S / 1000), (ms + 10) * (S / 1000), 1, &g), AC_OK);
    const double want = g * (ms > 2000 && ms < 5000 ? 0.5 : 1.0);
    worst = std::max(worst, std::abs(20 * std::log10(audio_rms(out, ms * 48, 960) / base / want)));
    ++seen;
  }
  std::printf("[ info ] points and a music region in the file: at most %.2f dB off in %d places\n", worst, seen);
  EXPECT_GT(seen, 60);
  EXPECT_LE(worst, 0.5);
}

// Cancelled half way: what was listened to is kept.
TEST_F(ExportTest, SceneAnalysisCanBeCancelled) {
  char* text = nullptr;
  ASSERT_EQ(ac_asr_info(engine_, 0, &text), AC_OK);
  const bool model = Json::parse(text)["available"].get<bool>();
  ac_string_free(text);
  if (!model) GTEST_SKIP() << "no speech model";
  ac::testing::Recipe recipe;
  recipe.seconds = 900;
  recipe.noise = false;
  const fs::path file = root_ / "long.mov";
  ac::testing::synthesize("h264_bframes_2s.mp4", recipe, file);
  const Json init = {{"name", "p"}, {"aspect", "16:9"}, {"fps", {{"num", 30}, {"den", 1}}}};
  ASSERT_EQ(ac_project_create(engine_, (root_ / "proj").u8string().c_str(), init.dump().c_str(), &project_), AC_OK);
  exec({{"cmd", "clip.insert"}, {"mediaId", exec({{"cmd", "media.add"}, {"locator", file.u8string()}, {"probe", probe(file.u8string())}})["mediaId"]}});
  ac_task_id task = 0;
  ASSERT_EQ(ac_music_scene_analyze_start(project_, R"({"mode":"voice"})", &task), AC_OK) << ac_last_error_message();
  const auto stop_at = std::chrono::steady_clock::now() + 60s;
  bool started = false;
  while (!started && std::chrono::steady_clock::now() < stop_at) {
    ac_event ev;
    if (ac_engine_poll_event(engine_, &ev) != 1) {
      std::this_thread::sleep_for(2ms);
      continue;
    }
    EXPECT_FALSE(ev.task_id == task && ev.type == AC_EVENT_TASK_COMPLETED);
    started = ev.task_id == task && ev.type == AC_EVENT_TASK_PROGRESS && ev.progress > 0.1;
    ac_event_dispose(&ev);
  }
  ASSERT_TRUE(started);
  const auto t0 = std::chrono::steady_clock::now();
  EXPECT_EQ(ac_task_cancel(engine_, task), AC_OK);
  const Done d = wait(task);
  std::printf("[ info ] analysis stopped %.0f ms after the cancel\n",
              std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count());
  EXPECT_EQ(d.type, AC_EVENT_TASK_CANCELLED);
  Json stored;
  for (const auto& e : fs::recursive_directory_iterator(root_))
    if (e.path().extension() == ".json" && e.path().parent_path().u8string().find("-vad1") != std::string::npos)
      stored = Json::parse(std::ifstream(e.path()));
  ASSERT_TRUE(stored.is_object());
  ASSERT_EQ(stored["ranges"].size(), 1u);
  EXPECT_GE(stored["ranges"][0]["endFl"], 119 * S);
  EXPECT_LT(stored["ranges"][0]["endFl"], 890 * S);
}

// Manual benchmark: AC_BENCH_SPEECH=<file with sound>.
TEST_F(ExportTest, BenchVoiceActivity) {
  const char* path = std::getenv("AC_BENCH_SPEECH");
  if (path == nullptr || *path == '\0') GTEST_SKIP() << "set AC_BENCH_SPEECH=<file> to run";
  const Json init = {{"name", "b"}, {"aspect", "16:9"}, {"fps", {{"num", 30}, {"den", 1}}}};
  ASSERT_EQ(ac_project_create(engine_, (root_ / "speech").u8string().c_str(), init.dump().c_str(), &project_), AC_OK);
  const Json pr = probe(path);
  const Json m = exec({{"cmd", "media.add"}, {"locator", path}, {"probe", pr}});
  const std::string v = fixture("still_64x48.png");
  const double seconds = pr["durationFl"].get<double>() / S;
  if (pr.contains("video") && !pr["video"].is_null()) {
    exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}});
  } else {  // a picture for the main track, the sound below it
    const std::string still = exec({{"cmd", "clip.insert"}, {"mediaId", exec({{"cmd", "media.add"}, {"locator", v}, {"probe", probe(v)}})["mediaId"]}})["clipId"];
    exec({{"cmd", "clip.trim"}, {"clipId", still}, {"edge", "end"}, {"deltaFl", pr["durationFl"]}});
    exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}, {"atFl", 0}, {"trackType", "audio"}});
  }
  for (const char* what : {"first", "again"}) {
    const auto t0 = std::chrono::steady_clock::now();
    ac_task_id task = 0;
    ASSERT_EQ(ac_music_scene_analyze_start(project_, R"({"mode":"voice"})", &task), AC_OK) << ac_last_error_message();
    const Done d = wait(task, 600s);
    const double s = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
    ASSERT_EQ(d.type, AC_EVENT_TASK_COMPLETED) << d.json.dump();
    double speech = 0;
    for (const Json& e : d.json["scenes"])
      if (e["kind"] == "speech") speech += (e["endFl"].get<double>() - e["startFl"].get<double>()) / S;
    std::printf("[ bench ] speech %s: %.0f s of sound in %.2f s = %.1f s per hour; %zu scenes, %.0f s speech, source %s\n", what, seconds, s,
                s * 3600 / seconds, d.json["scenes"].size(), speech, d.json["speechSource"].get<std::string>().c_str());
  }
}

// Looking for a syllable in a looped song reads the lap that is heard there.
TEST_F(ExportTest, WordBoundsInALoopedSong) {
  const std::string v = make_project();
  exec({{"cmd", "clip.set_speed"}, {"clipIds", {v}}, {"num", 1}, {"den", 4}});
  const std::string tone = fixture("tone_mono_m12dbfs_2s.wav");
  const Json m = exec({{"cmd", "media.add"}, {"locator", tone}, {"probe", probe(tone)}});
  const std::string music = exec({{"cmd", "music.add"}, {"mediaIds", {m["mediaId"]}}, {"atFl", 0}})["clipIds"][0];
  exec({{"cmd", "music.set_loop"}, {"clipId", music}, {"loop", true}});
  const auto at = [&](int64_t t) {
    ac_task_id task = 0;
    EXPECT_EQ(ac_audio_find_word_bounds_start(project_, music.c_str(), t, nullptr, &task), AC_OK) << ac_last_error_message();
    const Done d = wait(task);
    EXPECT_EQ(d.type, AC_EVENT_TASK_COMPLETED) << d.json.dump();
    return d.json;
  };
  const int64_t lap = 19 * S / 10;
  const Json second = at(12 * S / 10 + lap), third = at(12 * S / 10 + 2 * lap);
  EXPECT_EQ(third["noSpeech"], second["noSpeech"]);
  EXPECT_EQ(third["srcStartFl"].get<int64_t>() - second["srcStartFl"].get<int64_t>(), lap);
  EXPECT_EQ(third["srcEndFl"].get<int64_t>() - second["srcEndFl"].get<int64_t>(), lap);
}

// BE-TEXT: text layers reach the file at full resolution and karaoke words
// switch on the exact frame (lossy encode: compare means, not pixels).
TEST_F(ExportTest, TextLayersReachTheFileFrameExact) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  const Json pr = probe(v);
  const Json init = {{"name", "p"}, {"aspect", "9:16"}, {"fps", {{"num", 30}, {"den", 1}}}};
  ASSERT_EQ(ac_project_create(engine_, (root_ / "proj").u8string().c_str(), init.dump().c_str(), &project_), AC_OK);
  const Json m = exec({{"cmd", "media.add"}, {"locator", v}, {"probe", pr}});
  exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}});
  const int64_t F = S / 30;
  const std::string title = u8"Anh chúc mừng sinh nhật em\nđược không ạ?";
  const Json words = Json::array({Json{{"text", u8"Chúc"}, {"startFl", 0}, {"endFl", 15 * F}},
                                  Json{{"text", u8"mừng"}, {"startFl", 15 * F}, {"endFl", 30 * F}}});
  exec({{"cmd", "text.add"}, {"content", title}, {"atFl", 0}, {"durationFl", 2 * S}});
  exec({{"cmd", "text.add"}, {"preset", ac::text::kPresetKaraoke}, {"atFl", 0}, {"words", words}});
  const std::string out = (root_ / "text.mp4").u8string();
  const Done d = export_to(out, Json{{"shortSide", 1080}, {"quality", "high"}});
  ASSERT_EQ(d.type, AC_EVENT_TASK_COMPLETED) << d.json.dump();
  ASSERT_EQ(d.json["width"], 1080);
  ASSERT_EQ(d.json["height"], 1920);

  ac::text::FontLibrary lib(AC_ASSETS_DIR);
  auto bitmap = [&](const Json& j, int active) {
    const ac::text::TextSpec spec = ac::text::TextSpec::from_json(j);
    const ac::text::TextStyle& st = *ac::text::find_style(spec.preset);
    const ac::text::FontPtr f = lib.resolve(spec.font, ac::text::font_chain(st)).font;
    return ac::text::render_text(ac::text::layout_text(spec, st, *f), spec, st, *f,
                                 ac::text::default_anchor(1080, 1920), active);
  };
  const auto tb = bitmap(Json{{"preset", ac::text::kPresetTitle}, {"content", title}}, -1);
  const auto k0 = bitmap(Json{{"preset", ac::text::kPresetKaraoke}, {"words", words}}, 0);
  // Mean abs RGB difference over the opaque pixels of a bitmap; mean blue
  // channel of the frame over the bitmap's yellow (active-word) pixels.
  auto compare = [](const std::vector<uint8_t>& img, const ac::text::TextBitmap& b, double* blue_on_yellow) {
    double sum = 0, blue = 0;
    int64_t n = 0, ny = 0;
    for (int y = 0; y < b.h; ++y)
      for (int x = 0; x < b.w; ++x) {
        const int cx = b.x + x, cy = b.y + y;
        const uint8_t* s = &b.rgba[(static_cast<size_t>(y) * b.w + x) * 4];
        if (s[3] != 255 || cx < 0 || cy < 0 || cx >= 1080 || cy >= 1920) continue;
        const uint8_t* q = &img[(static_cast<size_t>(cy) * 1080 + cx) * 4];
        for (int c = 0; c < 3; ++c) sum += std::abs(static_cast<int>(s[c]) - static_cast<int>(q[c]));
        ++n;
        if (s[0] == 0xFA && s[1] == 0xFF && s[2] == 0x0B) {
          blue += q[2];
          ++ny;
        }
      }
    if (blue_on_yellow != nullptr) *blue_on_yellow = ny > 0 ? blue / static_cast<double>(ny) : -1;
    return n > 0 ? sum / static_cast<double>(n * 3) : 1e9;
  };
  const auto f14 = frame_rgba(out, 14 * F, 1080, 1920);
  const auto f15 = frame_rgba(out, 15 * F, 1080, 1920);
  double b14 = 0, b15 = 0;
  const double title_diff = compare(f14, tb, nullptr);
  const double k14 = compare(f14, k0, &b14);
  compare(f15, k0, &b15);
  std::printf("[ info ] exported text vs CPU render: title %.2f, caption %.2f / 255; word-0 blue %.0f (f14) -> %.0f (f15)\n",
              title_diff, k14, b14, b15);
  EXPECT_LT(title_diff, 8.0);
  EXPECT_LT(k14, 12.0);
  EXPECT_LT(b14, 90.0);   // yellow at frame 14
  EXPECT_GT(b15, 170.0);  // white at frame 15
}

// F-016 AC 2 in a real file: a title at half way.
TEST_F(ExportTest, TextMotionReachesTheFile) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  const Json init = {{"name", "p"}, {"aspect", "9:16"}, {"fps", {{"num", 30}, {"den", 1}}}};
  ASSERT_EQ(ac_project_create(engine_, (root_ / "proj").u8string().c_str(), init.dump().c_str(), &project_), AC_OK);
  const Json m = exec({{"cmd", "media.add"}, {"locator", v}, {"probe", probe(v)}});
  const std::string main = exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}})["clipId"];
  exec({{"cmd", "clip.trim"}, {"clipId", main}, {"edge", "end"}, {"deltaFl", -S}});
  const std::string out = (root_ / "motion.mp4").u8string();
  const std::string content = "Tiêu đề";
  const std::string title = exec({{"cmd", "text.add"}, {"content", content}, {"atFl", 0}, {"durationFl", S}})["clipId"];
  exec({{"cmd", "text.set_motion"}, {"clipIds", {title}}, {"in", {{"kind", "fade"}, {"durationFl", S * 2 / 5}}}});
  const Json settings{{"shortSide", 1080}, {"quality", "high"}};
  ASSERT_EQ(export_to(out, settings).type, AC_EVENT_TASK_COMPLETED);

  ac::text::FontLibrary lib(AC_ASSETS_DIR);
  const ac::text::TextSpec spec = ac::text::TextSpec::from_json(Json{{"preset", ac::text::kPresetTitle}, {"content", content}});
  const ac::text::TextStyle& st = *ac::text::find_style(spec.preset);
  const ac::text::FontPtr f = lib.resolve(spec.font, ac::text::font_chain(st)).font;
  const auto b = ac::text::render_text(ac::text::layout_text(spec, st, *f), spec, st, *f, ac::text::default_anchor(1080, 1920), -1);
  const auto core = [&](int64_t t) {  // mean over the white of the letters
    const auto img = frame_rgba(out, t, 1080, 1920);
    double sum = 0, n = 0;
    for (int y = 0; y < b.h; ++y)
      for (int x = 0; x < b.w; ++x) {
        const uint8_t* s = &b.rgba[(static_cast<size_t>(y) * b.w + x) * 4];
        if (s[0] != 255 || s[2] != 255 || s[3] != 255) continue;
        sum += img[(static_cast<size_t>(b.y + y) * 1080 + b.x + x) * 4 + 1];
        ++n;
      }
    return sum / n;
  };
  EXPECT_NEAR(core(6 * (S / 30)), 128, 8);
  EXPECT_NEAR(core(12 * (S / 30)), 255, 6);  // encoders blur thin letters a little
  EXPECT_NEAR(core(25 * (S / 30)), 255, 6);
}

// F-031 AC 4: at opacity 0 the overlay is not seen, its sound is heard.
TEST_F(ExportTest, InvisibleOverlayIsStillHeard) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  const Json init = {{"name", "p"}, {"aspect", "9:16"}, {"fps", {{"num", 30}, {"den", 1}}}};
  ASSERT_EQ(ac_project_create(engine_, (root_ / "proj").u8string().c_str(), init.dump().c_str(), &project_), AC_OK);
  const Json m = exec({{"cmd", "media.add"}, {"locator", v}, {"probe", probe(v)}});
  const std::string main = exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}})["clipId"];
  exec({{"cmd", "clip.set_muted"}, {"clipIds", {main}}, {"muted", true}});
  const std::string bare = (root_ / "bare.mp4").u8string(), out = (root_ / "over.mp4").u8string();
  ASSERT_EQ(export_to(bare, kSmall).type, AC_EVENT_TASK_COMPLETED);
  const std::string over = exec({{"cmd", "overlay.add"}, {"mediaId", m["mediaId"]}, {"atFl", 0}})["clipId"];
  exec({{"cmd", "clip.set_opacity"}, {"clipIds", {over}}, {"opacity", 0}});
  ASSERT_EQ(export_to(out, kSmall).type, AC_EVENT_TASK_COMPLETED);
  const auto with = frame_rgba(out, S, 360, 640), without = frame_rgba(bare, S, 360, 640);
  int diff = 0;
  for (size_t i = 0; i < with.size(); ++i) diff = std::max(diff, std::abs(int{with[i]} - int{without[i]}));
  EXPECT_LE(diff, 3);
  EXPECT_LT(audio_rms(bare, 48000, 9600), 1e-3);
  EXPECT_GT(audio_rms(out, 48000, 9600), 0.01);
}

TEST_F(ExportTest, VolumeAndMuteReachTheFile) {
  const std::string clip = make_project();
  exec({{"cmd", "clip.set_volume"}, {"clipIds", {clip}}, {"volume", 0.0}});
  const std::string out = (root_ / "muted.mp4").u8string();
  ASSERT_EQ(export_to(out, kSmall).type, AC_EVENT_TASK_COMPLETED);
  EXPECT_LT(audio_rms(out, 48000, 9600), 1e-4);
}

// F-009: picture and sound of a half speed clip in the file; F-021: fade out.
TEST_F(ExportTest, SpeedAndFadeReachTheFile) {
  const std::string clip = make_project();
  exec({{"cmd", "clip.set_speed"}, {"clipIds", {clip}}, {"num", 1}, {"den", 2}});
  exec({{"cmd", "clip.set_fade"}, {"clipIds", {clip}}, {"outFl", S}});
  const std::string out = (root_ / "slow.mp4").u8string();
  const Done d = export_to(out, kSmall);
  ASSERT_EQ(d.type, AC_EVENT_TASK_COMPLETED) << d.json.dump();
  EXPECT_EQ(d.json["frames"], 120);
  EXPECT_EQ(count_frames(out), 120);
  EXPECT_NEAR(static_cast<double>(probe(out)["durationFl"].get<int64_t>()) / S, 4.0, 0.05);
  const int64_t F = S / 30;
  const std::string src = fixture("h264_aac_320x180_2s.mp4");
  const auto diff = [](const std::vector<uint8_t>& a, const std::vector<uint8_t>& b) {
    double sum = 0;
    for (size_t i = 0; i < a.size(); ++i) sum += std::abs(static_cast<int>(a[i]) - static_cast<int>(b[i]));
    return sum / static_cast<double>(a.size());
  };
  for (const int64_t frame : {0, 40, 41, 100}) {  // file frame k = source frame k / 2
    const auto got = frame_rgba(out, frame * F, 640, 360);
    const double here = diff(got, frame_rgba(src, frame / 2 * F, 640, 360));
    EXPECT_LT(here, 6.0) << frame;
    EXPECT_LT(here, diff(got, frame_rgba(src, (frame / 2 + 2) * F, 640, 360))) << frame;
  }
  const double level = audio_rms(src, 48000, 9600);
  const double a = audio_rms(out, 96000, 9600), b = audio_rms(out, 168000 - 2400, 4800), c = audio_rms(out, 190560, 960);
  std::printf("[ info ] 0.5x export: source rms %.4f, at 2 s %.4f, at 3.5 s (fade) %.4f, at 3.98 s %.4f\n", level, a, b, c);
  EXPECT_NEAR(20 * std::log10(a / level), 0.0, 1.0);
  EXPECT_NEAR(20 * std::log10(b / a), -6.0, 1.0);
  EXPECT_LT(c, 0.05 * a);
}

// F-004: the file shows what the preview renderer shows.
TEST_F(ExportTest, BackgroundReachesTheFile) {
  const std::string clip = make_project();
  exec({{"cmd", "project.set_aspect"}, {"aspect", "9:16"}});
  exec({{"cmd", "background.set"}, {"background", {{"type", "color"}, {"color", "#1E90FF"}}}});
  std::string out = (root_ / "colour.mp4").u8string();
  ASSERT_EQ(export_to(out, kSmall).type, AC_EVENT_TASK_COMPLETED);
  auto img = frame_rgba(out, S, 360, 640);
  for (const int y : {20, 620}) {
    const uint8_t* p = &img[(static_cast<size_t>(y) * 360 + 180) * 4];
    EXPECT_NEAR(p[0], 0x1E, 5);
    EXPECT_NEAR(p[1], 0x90, 5);
    EXPECT_NEAR(p[2], 0xFF, 5);
  }
  exec({{"cmd", "background.set"}, {"clipIds", {clip}}, {"background", {{"type", "blur"}, {"blur", 100}}}});
  out = (root_ / "blur.mp4").u8string();
  ASSERT_EQ(export_to(out, kSmall).type, AC_EVENT_TASK_COMPLETED);
  img = frame_rgba(out, S, 360, 640);
  double step = 0, mean = 0;  // soft: neighbours hardly differ, and not black
  for (int y = 10; y < 180; ++y)
    for (int x = 1; x < 360; ++x) {
      const uint8_t* p = &img[(static_cast<size_t>(y) * 360 + x) * 4];
      step = std::max(step, std::fabs(static_cast<double>(p[1]) - p[-3]));
      mean += p[1] / (170.0 * 359);
    }
  EXPECT_LT(step, 8);
  EXPECT_GT(mean, 10);
}

TEST_F(ExportTest, InitFailureFallsBackAndReportsIt) {
  make_project();
  ex::force_system_encoder_failure(1);
  const std::string out = (root_ / "fb_init.mp4").u8string();
  const Done d = export_to(out, kSmall);
  ASSERT_EQ(d.type, AC_EVENT_TASK_COMPLETED) << d.json.dump();
  ASSERT_EQ(d.fallbacks.size(), 1u);
  EXPECT_EQ(d.fallbacks[0]["stage"], "init");
  EXPECT_EQ(d.fallbacks[0]["reasonCode"], "init_failed");
  EXPECT_EQ(d.fallbacks[0]["requested"], "system");
  EXPECT_EQ(d.fallbacks[0]["failed"], ex::system_encoder_name(ex::Codec::H264));
  EXPECT_TRUE(d.json["encoder"]["fallback"].get<bool>());
  EXPECT_EQ(d.json["encoder"]["fallbackStage"], "init");
  EXPECT_EQ(d.json["encoder"]["used"], d.fallbacks[0]["used"]);
  EXPECT_EQ(count_frames(out), 60);
}

TEST_F(ExportTest, RuntimeFailureRestartsWithFallback) {
  if (!ex::encoder_availability().hardware_h264) GTEST_SKIP() << "no hardware encoder to fail while it runs";
  make_project();
  ex::force_system_encoder_failure(2);
  const std::string out = (root_ / "fb_runtime.mp4").u8string();
  const Done d = export_to(out, kSmall);
  ASSERT_EQ(d.type, AC_EVENT_TASK_COMPLETED) << d.json.dump();
  ASSERT_EQ(d.fallbacks.size(), 1u);
  EXPECT_EQ(d.fallbacks[0]["stage"], "runtime");
  EXPECT_EQ(d.fallbacks[0]["reasonCode"], "encode_error");
  EXPECT_EQ(d.json["encoder"]["fallbackReason"], "encode_error");
  EXPECT_EQ(count_frames(out), 60);  // restarted from the beginning
}

TEST_F(ExportTest, NoFallbackWhenDisallowed) {
  make_project();
  ex::force_system_encoder_failure(1);
  Json s = kSmall;
  s["allowFallback"] = false;
  const std::string out = (root_ / "nofb.mp4").u8string();
  const Done d = export_to(out, s);
  EXPECT_EQ(d.type, AC_EVENT_TASK_FAILED);
  EXPECT_EQ(d.error, AC_ERR_ENCODER);
  EXPECT_TRUE(d.fallbacks.empty());
  EXPECT_FALSE(fs::exists(fs::u8path(out)));
  EXPECT_FALSE(fs::exists(fs::u8path(out + ".part")));
}

TEST_F(ExportTest, CancelBusyAndValidation) {
  make_project();
  const std::string out = (root_ / "cancel.mp4").u8string();
  ac_task_id task = 0;
  ASSERT_EQ(ac_export_start(project_, kSmall.dump().c_str(), out.c_str(), &task), AC_OK);
  ac_task_id other = 0;
  EXPECT_EQ(ac_export_start(project_, kSmall.dump().c_str(), (root_ / "b.mp4").u8string().c_str(), &other), AC_ERR_BUSY);
  ASSERT_EQ(ac_task_cancel(engine_, task), AC_OK);
  const auto t0 = std::chrono::steady_clock::now();
  const Done d = wait(task);
  EXPECT_LT(std::chrono::steady_clock::now() - t0, 2s);  // F-023: cancel <= 2 s
  EXPECT_EQ(d.type, AC_EVENT_TASK_CANCELLED);
  EXPECT_FALSE(fs::exists(fs::u8path(out)));
  EXPECT_FALSE(fs::exists(fs::u8path(out + ".part")));
  // Busy flag released: a new export starts.
  ASSERT_EQ(ac_export_start(project_, kSmall.dump().c_str(), out.c_str(), &task), AC_OK);
  EXPECT_EQ(wait(task).type, AC_EVENT_TASK_COMPLETED);

  EXPECT_EQ(ac_export_start(project_, R"({"encoder":"x265"})", out.c_str(), &task), AC_ERR_INVALID_ARGUMENT);
  EXPECT_NE(std::string(ac_last_error_message()).find("encoder_codec_mismatch"), std::string::npos);
  if (!ex::encoder_availability().x264) {
    EXPECT_EQ(ac_export_start(project_, R"({"encoder":"x264"})", out.c_str(), &task), AC_ERR_UNSUPPORTED_ON_DEVICE);
    EXPECT_NE(std::string(ac_last_error_message()).find("encoder_not_in_build"), std::string::npos);
  }
  char* est = nullptr;
  ASSERT_EQ(ac_export_estimate(project_, kSmall.dump().c_str(), &est), AC_OK);
  const Json e = Json::parse(est);
  ac_string_free(est);
  EXPECT_EQ(e["width"], 640);
  EXPECT_EQ(e["frames"], 60);
  char* caps = nullptr;
  ASSERT_EQ(ac_engine_get_capabilities(engine_, &caps), AC_OK);
  const Json c = Json::parse(caps);
  ac_string_free(caps);
  EXPECT_TRUE(c["encode"]["h264"]["encoders"]["system"]["available"].get<bool>());
  std::printf("[ info ] encode capabilities: %s\n", c["encode"].dump().c_str());
}

TEST_F(ExportTest, EmptyTimelineIsRejected) {
  const Json init = {{"name", "e"}, {"aspect", "9:16"}, {"fps", {{"num", 30}, {"den", 1}}}};
  ASSERT_EQ(ac_project_create(engine_, (root_ / "empty").u8string().c_str(), init.dump().c_str(), &project_), AC_OK);
  ac_task_id task = 0;
  EXPECT_EQ(ac_export_start(project_, nullptr, (root_ / "e.mp4").u8string().c_str(), &task), AC_ERR_INVALID_STATE);
}

// Manual benchmark: AC_BENCH_MEDIA=<file>; 16:9 project, 1080p system encoder.
// F-009/F-004: cost of speed and of the blurred background (hardware H.264).
TEST_F(ExportTest, BenchSpeedAndBlur) {
  const char* path = std::getenv("AC_BENCH_MEDIA");
  if (path == nullptr || *path == '\0') GTEST_SKIP() << "set AC_BENCH_MEDIA=<file> to run";
  const Json pr = probe(path);
  const Json init = {{"name", "b"}, {"aspect", "9:16"}, {"fps", {{"num", 30}, {"den", 1}}}};
  ASSERT_EQ(ac_project_create(engine_, (root_ / "bench2").u8string().c_str(), init.dump().c_str(), &project_), AC_OK);
  const Json m = exec({{"cmd", "media.add"}, {"locator", path}, {"probe", pr}});
  const std::string clip = exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}})["clipId"];
  const auto run = [&](const char* what) {
    const Done d = export_to((root_ / "b.mp4").u8string(), {{"shortSide", 1080}});
    ASSERT_EQ(d.type, AC_EVENT_TASK_COMPLETED) << d.json.dump();
    std::printf("[ bench ] %-12s %4lld frames, %5.0f ms, %.0f fps\n", what,
                static_cast<long long>(d.json["frames"].get<int64_t>()), d.json["elapsedMs"].get<double>(),
                d.json["frames"].get<double>() * 1000 / d.json["elapsedMs"].get<double>());
  };
  run("1x");
  exec({{"cmd", "background.set"}, {"background", {{"type", "blur"}, {"blur", 60}}}});
  run("1x + blur");
  exec({{"cmd", "background.set"}, {"background", nullptr}});
  for (const auto& [num, den] : {std::pair{1, 2}, std::pair{2, 1}, std::pair{8, 1}, std::pair{50, 1}}) {
    exec({{"cmd", "clip.set_speed"}, {"clipIds", {clip}}, {"num", num}, {"den", den}});
    run((std::to_string(num) + "/" + std::to_string(den) + "x").c_str());
  }
}

TEST_F(ExportTest, BenchExport1080p) {
  const char* path = std::getenv("AC_BENCH_MEDIA");
  if (path == nullptr || *path == '\0') GTEST_SKIP() << "set AC_BENCH_MEDIA=<file> to run";
  const Json pr = probe(path);
  const Json init = {{"name", "b"}, {"aspect", "16:9"}, {"fps", {{"num", 30}, {"den", 1}}}};
  ASSERT_EQ(ac_project_create(engine_, (root_ / "bench").u8string().c_str(), init.dump().c_str(), &project_), AC_OK);
  const Json m = exec({{"cmd", "media.add"}, {"locator", path}, {"probe", pr}});
  exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}});
  for (const auto& [codec, preset] : {std::pair<const char*, const char*>{"h264", "fast"}, {"h264", "balanced"},
                                      {"hevc", "balanced"}}) {
    const std::string out = (root_ / (std::string("bench_") + codec + preset + ".mp4")).u8string();
    const Done d = export_to(out, {{"shortSide", 1080}, {"videoCodec", codec}, {"encoderPreset", preset}});
    ASSERT_EQ(d.type, AC_EVENT_TASK_COMPLETED) << d.json.dump();
    const double secs = static_cast<double>(d.json["durationFl"].get<int64_t>()) / S;
    const double ms = d.json["elapsedMs"].get<double>();
    std::printf("[ bench ] export 1080p %s %s: %.1f s of video in %.0f ms (%.2fx realtime, %.1f fps), %s, %.1f MB\n",
                codec, preset, secs, ms, secs * 1000.0 / ms, d.json["frames"].get<double>() * 1000.0 / ms,
                d.json["encoder"]["used"].dump().c_str(), d.json["bytes"].get<double>() / 1e6);
    std::printf("[ bench ]   stages ms: %s\n", d.json["stagesMs"].dump().c_str());
  }
}

#endif
