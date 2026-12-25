// BE-7: audio graph M1 (mixer, gain rules, limiter) and the FFmpeg audio reader.
#include <gtest/gtest.h>

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <filesystem>
#include <memory>
#include <string>
#include <vector>

#include "audio/mixer.h"
#include "core/flicks.h"
#include "model/types.h"

#if defined(AC_HAVE_FFMPEG)
#include "audio/audio_reader.h"
#include "audio/loop_reader.h"
#endif

namespace {

using namespace ac::model;
using ac::audio::kChannels;
using ac::audio::kRate;
constexpr int64_t S = ac::core::kFlicksPerSecond;

// Constant value, or (ramp) the source sample index * 1e-6 on both channels.
class FakeReader : public ac::audio::SourceReader {
 public:
  explicit FakeReader(float value, bool ramp = false) : value_(value), ramp_(ramp) {}
  bool read(int64_t pos, int frames, float* out) override {
    for (int i = 0; i < frames; ++i) {
      const float v = ramp_ ? static_cast<float>(pos + i) * 1e-6f : value_;
      out[i * kChannels] = v;
      out[i * kChannels + 1] = v;
    }
    return true;
  }

 private:
  float value_;
  bool ramp_;
};

struct Fixture {
  Document doc;
  std::shared_ptr<MediaRef> media = std::make_shared<MediaRef>();
  std::shared_ptr<Track> main = std::make_shared<Track>();
  std::shared_ptr<Track> audio = std::make_shared<Track>();

  Fixture() {
    media->id = "m1";
    media->kind = MediaKind::Video;
    media->has_audio = true;
    media->has_video = true;
    media->duration_fl = 10 * S;
    main->id = "t0";
    main->type = TrackType::Main;
    audio->id = "t1";
    audio->type = TrackType::Audio;
    doc.media = {media};
    doc.tracks = {main, audio};
  }
  std::shared_ptr<Clip> add(Track& t, ClipType type, int64_t start, int64_t in, int64_t out) {
    auto c = std::make_shared<Clip>();
    c->id = "c" + std::to_string(t.items.size()) + t.id;
    c->type = type;
    c->media_id = "m1";
    c->start_fl = start;
    c->src_in_fl = in;
    c->src_out_fl = out;
    t.items.push_back(c);
    return c;
  }
  std::vector<float> mix(ac::audio::SourceReader* r, int64_t start, int frames, ac::audio::Mixer* mixer = nullptr) {
    ac::audio::Mixer local;
    std::vector<float> out(static_cast<size_t>(frames) * kChannels, -9.0f);
    (mixer != nullptr ? mixer : &local)->mix(doc, start, frames, out.data(), [r](const MediaRef&) { return r; });
    return out;
  }
};

TEST(AudioMixer, VolumeMuteAndDetachRules) {
  Fixture f;
  FakeReader r(0.1f);
  auto v = f.add(*f.main, ClipType::Video, 0, 0, S);
  EXPECT_NEAR(f.mix(&r, 0, 64)[10], 0.1f, 1e-6);
  v->audio.volume = 2.0;  // 200 %
  EXPECT_NEAR(f.mix(&r, 0, 64)[10], 0.2f, 1e-6);
  v->audio.volume = 9.0;  // clamped to 400 %
  EXPECT_NEAR(f.mix(&r, 0, 64)[10], 0.4f, 1e-6);
  v->audio.volume = 1.0;
  v->audio.muted = true;
  EXPECT_EQ(f.mix(&r, 0, 64)[10], 0.0f);
  v->audio.muted = false;
  v->audio.detached = true;  // its audio lives in a separate audio clip now
  EXPECT_EQ(f.mix(&r, 0, 64)[10], 0.0f);
  v->audio.detached = false;
  f.main->muted = true;
  EXPECT_EQ(f.mix(&r, 0, 64)[10], 0.0f);
  f.main->muted = false;
  f.media->has_audio = false;
  EXPECT_EQ(f.mix(&r, 0, 64)[10], 0.0f);
  f.media->has_audio = true;
  v->type = ClipType::Image;
  EXPECT_EQ(f.mix(&r, 0, 64)[10], 0.0f);
}

TEST(AudioMixer, ClipsSumAtTheirOffsetsAndSilenceElsewhere) {
  Fixture f;
  FakeReader ramp(0.0f, true);
  f.add(*f.main, ClipType::Video, 0, 0, S);
  // Audio clip at 1 s on the timeline, source from 0.5 s.
  f.add(*f.audio, ClipType::Audio, S, S / 2, S);
  const auto out = f.mix(&ramp, kRate - 2, 4);
  EXPECT_NEAR(out[0], static_cast<float>(kRate - 2) * 1e-6f, 1e-6);  // main only, source = timeline
  EXPECT_NEAR(out[2 * kChannels], static_cast<float>(kRate / 2) * 1e-6f, 1e-6);  // audio clip starts
  EXPECT_NEAR(out[3 * kChannels + 1], static_cast<float>(kRate / 2 + 1) * 1e-6f, 1e-6);
  // Past every clip: silence (not the -9 sentinel).
  const auto tail = f.mix(&ramp, 3 * kRate, 8);
  for (float s : tail) EXPECT_EQ(s, 0.0f);
}

TEST(AudioMixer, SpeedResamplesTheSource) {
  Fixture f;
  FakeReader ramp(0.0f, true);
  auto c = f.add(*f.audio, ClipType::Audio, 0, 0, 2 * S);
  c->speed.num = 20;  // 2x: one timeline second covers two source seconds
  c->speed.den = 10;
  c->speed.keep_pitch = false;  // kept pitch: test_clip_timing.cpp
  EXPECT_EQ(c->duration_fl(), S);
  const auto out = f.mix(&ramp, 100, 3);
  EXPECT_NEAR(out[0], 200e-6f, 1e-6);
  EXPECT_NEAR(out[2 * kChannels], 204e-6f, 1e-6);
}

TEST(AudioMixer, LimiterKeepsPeaksUnderTheCeilingAndRecovers) {
  Fixture f;
  FakeReader loud(0.6f);
  f.add(*f.main, ClipType::Video, 0, 0, 2 * S);
  auto a = f.add(*f.audio, ClipType::Audio, 0, 0, 2 * S);
  a->audio.volume = 4.0;  // 0.6 + 2.4 = 3.0 before the limiter
  ac::audio::Mixer mixer;
  const auto out = f.mix(&loud, 0, kRate / 10, &mixer);
  float peak = 0;
  for (float s : out) peak = std::max(peak, std::fabs(s));
  EXPECT_LE(peak, 0.98f + 1e-5f);
  EXPECT_NEAR(out.back(), 0.98f, 1e-3);
  // Quiet signal afterwards: the gain releases back towards 1 (~80 ms).
  a->audio.volume = 0.0;
  FakeReader quiet(0.1f);
  const auto rel = f.mix(&quiet, kRate / 10, kRate / 2, &mixer);
  EXPECT_LT(rel[0], 0.05f);                // still attenuated right after the burst
  EXPECT_NEAR(rel.back(), 0.1f, 0.002f);   // recovered after 0.5 s
  ac::audio::Limiter l;
  std::vector<float> x(2 * 100, 0.5f);
  l.process(x.data(), 100);
  EXPECT_EQ(x[199], 0.5f);  // below the ceiling: untouched
}

#if defined(AC_HAVE_FFMPEG)

std::string fixture(const char* name) {
  return (std::filesystem::u8path(AC_TEST_FIXTURES_DIR) / "media" / name).u8string();
}

double rms(const std::vector<float>& v, int ch) {
  double s = 0;
  size_t n = 0;
  for (size_t i = static_cast<size_t>(ch); i < v.size(); i += kChannels, ++n) s += v[i] * v[i];
  return n > 0 ? std::sqrt(s / static_cast<double>(n)) : 0.0;
}

TEST(AudioReader, DecodesPcmAndRandomAccessMatchesSequential) {
  std::unique_ptr<ac::audio::FfmpegAudioReader> r;
  std::string msg;
  ASSERT_EQ(ac::audio::FfmpegAudioReader::open(fixture("tone_pcm_1s.wav"), &r, &msg), AC_OK) << msg;
  std::vector<float> seq(static_cast<size_t>(kRate) * kChannels);
  for (int off = 0; off < kRate; off += 1000) {
    const int n = std::min(1000, kRate - off);
    ASSERT_TRUE(r->read(off, n, seq.data() + static_cast<size_t>(off) * kChannels));
  }
  EXPECT_LE(r->seeks(), 1);  // sequential reads decode forward
  // 440/660 Hz tones at amplitude 8000/32768: RMS = 0.244/sqrt(2).
  const std::vector<float> mid(seq.begin() + kRate / 4 * kChannels, seq.begin() + kRate * 3 / 4 * kChannels);
  EXPECT_NEAR(rms(mid, 0), 0.2441 / std::sqrt(2.0), 0.01);
  EXPECT_NEAR(rms(mid, 1), 0.2441 / std::sqrt(2.0), 0.01);
  std::vector<float> jump(512 * kChannels);
  const int64_t seeks = r->seeks();
  ASSERT_TRUE(r->read(kRate / 8, 512, jump.data()));  // far backwards: seek
  EXPECT_EQ(r->seeks(), seeks + 1);
  for (int i = 0; i < 512 * kChannels; ++i) {
    ASSERT_NEAR(jump[static_cast<size_t>(i)], seq[static_cast<size_t>(kRate / 8 * kChannels + i)], 1e-4) << i;
  }
  ASSERT_TRUE(r->read(kRate / 8 + 500, 512, jump.data()));  // a small step back does not
  EXPECT_EQ(r->seeks(), seeks + 1);
  EXPECT_NEAR(jump[0], seq[static_cast<size_t>((kRate / 8 + 500) * kChannels)], 1e-4);
  std::vector<float> past(64 * kChannels, 1.0f);
  ASSERT_TRUE(r->read(2 * kRate, 64, past.data()));  // past the end: silence
  for (float s : past) EXPECT_EQ(s, 0.0f);
}

// BUG-001: a mono source must reach both output channels at its original level
// (swresample's default mono->stereo upmix is -3 dB).
TEST(AudioReader, MonoUpmixKeepsTheLevelOnBothChannels) {
  std::unique_ptr<ac::audio::FfmpegAudioReader> r;
  std::string msg;
  ASSERT_EQ(ac::audio::FfmpegAudioReader::open(fixture("tone_mono_m12dbfs_2s.wav"), &r, &msg), AC_OK) << msg;
  std::vector<float> buf(static_cast<size_t>(kRate) * kChannels);
  ASSERT_TRUE(r->read(kRate / 2, kRate, buf.data()));
  for (int ch = 0; ch < kChannels; ++ch) {
    const double dbfs = 20.0 * std::log10(rms(buf, ch) * std::sqrt(2.0));  // sine: peak = rms * sqrt(2)
    EXPECT_NEAR(dbfs, -12.0, 0.5) << "channel " << ch;
  }
}

TEST(AudioReader, AacInMp4AndNoAudioStream) {
  std::unique_ptr<ac::audio::FfmpegAudioReader> r;
  std::string msg;
  ASSERT_EQ(ac::audio::FfmpegAudioReader::open(fixture("h264_aac_320x180_2s.mp4"), &r, &msg), AC_OK) << msg;
  std::vector<float> buf(4800 * kChannels);
  ASSERT_TRUE(r->read(kRate, 4800, buf.data()));
  EXPECT_GT(rms(buf, 0), 0.001);
  EXPECT_EQ(ac::audio::FfmpegAudioReader::open(fixture("still_64x48.png"), &r, &msg), AC_ERR_UNSUPPORTED_FORMAT);
}

// A compressed song: every lap has the samples of the first one, with one jump
// back per lap (F-018 item 10).
TEST(AudioReader, LoopedAacIsTheSameEveryLap) {
  std::unique_ptr<ac::audio::FfmpegAudioReader> r;
  std::string msg;
  ASSERT_EQ(ac::audio::FfmpegAudioReader::open(fixture("h264_aac_320x180_2s.mp4"), &r, &msg), AC_OK) << msg;
  const int64_t period = ac::audio::loop_period(2 * S);
  ac::audio::LoopReader loop(*r, period);
  const int laps = 50, n = static_cast<int>(period) * laps;
  std::vector<float> x(static_cast<size_t>(n) * kChannels);
  const auto t = std::chrono::steady_clock::now();
  for (int i = 0; i < n; i += 480) ASSERT_TRUE(loop.read(i, 480, x.data() + static_cast<ptrdiff_t>(i) * kChannels));
  const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t).count();
  std::printf("[ info ] %d laps (%.0f s of sound) in %.0f ms, %lld jumps\n", laps, n / 48000.0, ms, static_cast<long long>(r->seeks()));
  EXPECT_LE(r->seeks(), 2 * laps + 2);
  for (int lap = 1; lap < laps; ++lap)
    for (int64_t u = ac::audio::kLoopJoin; u < period; u += 7) {
      const float a = x[static_cast<size_t>(u) * 2], b = x[static_cast<size_t>(lap * period + u) * 2];
      ASSERT_NEAR(a, b, 1e-4f) << lap << " " << u;
    }
}

#endif

}  // namespace
