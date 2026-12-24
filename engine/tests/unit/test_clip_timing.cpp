// F-009 speed and F-021 fades: commands, what follows them, and the sound.
#include <gtest/gtest.h>

#include <algorithm>
#include <cmath>
#include <memory>

#include "audio/mixer.h"
#include "audio/stretcher.h"
#include "model/clip_timing.h"
#include "model/mutes.h"
#include "model_test_util.h"
#include "render/layout.h"

namespace ac::model {
namespace {

using testing::F30;
using testing::S;

class ClipTiming : public testing::ModelTest {
 protected:
  Json speed(const std::string& id, int64_t num, int64_t den) {
    return ok({{"cmd", "clip.set_speed"}, {"clipIds", {id}}, {"num", num}, {"den", den}});
  }
  Json query(const char* what) const {
    Json out;
    ac_result code = AC_OK;
    std::string err;
    EXPECT_TRUE(session_.query(what, &out, &code, &err)) << err;
    return out;
  }
};

// --- Speed ------------------------------------------------------------------------------

TEST_F(ClipTiming, SpeedRipplesTheMainTrackInOneStep) {
  const std::string a = append(add_video("a", 20 * S));
  const std::string b = append(add_video("b", 5 * S));
  const Json r = speed(a, 2, 1);
  EXPECT_EQ(r["count"], 1);
  EXPECT_EQ(r["skipped"], 0);
  EXPECT_EQ(clip(a).duration_fl(), 10 * S);
  EXPECT_EQ(clip(b).start_fl, 10 * S);
  EXPECT_EQ(clip(a).src_out_fl, 20 * S);  // the source range stays
  EXPECT_TRUE(clip(a).speed.keep_pitch);
  const Json stored = to_json(clip(a))["speed"];
  EXPECT_EQ(stored, (Json{{"num", 2}, {"den", 1}, {"keepPitch", true}}));
  speed(a, 5, 10);
  EXPECT_EQ(clip(a).duration_fl(), 40 * S);
  EXPECT_EQ(clip(b).start_fl, 40 * S);
  session_.undo(nullptr);
  EXPECT_EQ(clip(a).duration_fl(), 10 * S);
  session_.undo(nullptr);
  EXPECT_EQ(clip(a).duration_fl(), 20 * S);
  EXPECT_EQ(clip(b).start_fl, 20 * S);
  ok({{"cmd", "clip.set_speed"}, {"clipIds", {a}}, {"num", 2}, {"den", 1}, {"keepPitch", false}});
  EXPECT_FALSE(clip(a).speed.keep_pitch);
  speed(a, 3, 1);
  EXPECT_FALSE(clip(a).speed.keep_pitch);  // not given: unchanged
}

TEST_F(ClipTiming, LengthIsWholeFramesAndGoingBackLosesNothing) {
  const std::string a = append(add_video("a", 60 * S));
  ok({{"cmd", "clip.trim"}, {"clipId", a}, {"edge", "end"}, {"deltaFl", -50 * S}});
  for (const auto& [num, den] : {std::pair{17, 10}, std::pair{7, 1}, std::pair{13, 10}, std::pair{3, 10}, std::pair{333, 1000}}) {
    speed(a, num, den);
    const int64_t d = clip(a).duration_fl();
    EXPECT_EQ(d % F30, 0) << num << "/" << den;
    EXPECT_LE(std::llabs(d - 10 * S * den / num), F30 / 2 + 1) << num << "/" << den;
  }
  speed(a, 1, 1);
  EXPECT_EQ(clip(a).duration_fl(), 10 * S);
  EXPECT_EQ(clip(a).src_out_fl, 10 * S);
  EXPECT_FALSE(clip(a).extra.contains("speedSrc"));
  // Never past the end of the media.
  const std::string b = append(add_video("b", 10 * S));
  for (int num = 2; num < 1000; num += 7) {
    speed(b, num, 10);
    ASSERT_LE(clip(b).src_out_fl, 10 * S) << num;
    ASSERT_EQ(clip(b).duration_fl() % F30, 0) << num;
  }
}

TEST_F(ClipTiming, SpeedLimitsAndWhatHasNone) {
  const std::string a = append(add_video("a", 20 * S));
  const std::string i = append(add_image("i"));
  const std::string t = ok({{"cmd", "text.add"}, {"content", "x"}, {"atFl", 0}})["clipId"];
  const Json r = ok({{"cmd", "clip.set_speed"}, {"clipIds", {a, i, t}}, {"num", 3}, {"den", 2}});
  EXPECT_EQ(r["count"], 1);
  EXPECT_EQ(r["skipped"], 2);
  const auto bad = [&](Json ids, int64_t n, int64_t d, const char* why) {
    fails({{"cmd", "clip.set_speed"}, {"clipIds", ids}, {"num", n}, {"den", d}}, AC_ERR_INVALID_ARGUMENT, why);
  };
  bad({i, t}, 2, 1, "no_speed");
  bad({a}, 99, 1000, "speed_out_of_range");
  bad({a}, 1001, 10, "speed_out_of_range");
  bad({a}, 0, 1, "speed_out_of_range");
  bad({a}, 1, 0, "speed_out_of_range");
  bad({a}, -2, -1, "speed_out_of_range");
  fails({{"cmd", "clip.set_speed"}, {"clipIds", {a}}, {"num", 1.5}, {"den", 1}}, AC_ERR_INVALID_ARGUMENT, "bad_command");
  speed(a, 1, 10);
  EXPECT_EQ(clip(a).duration_fl(), 200 * S);
  speed(a, 100, 1);
  EXPECT_EQ(clip(a).duration_fl(), 6 * F30);
  // Too short for that speed: the fastest one that leaves 0.1 s.
  const std::string c = append(add_video("c", S));
  const Json lim = speed(c, 50, 1);
  EXPECT_EQ(lim["limited"], 1);
  EXPECT_EQ(clip(c).speed.num, 100);
  EXPECT_EQ(clip(c).speed.den, 10);
  EXPECT_EQ(clip(c).duration_fl(), 3 * F30);
  EXPECT_FALSE(speed(c, 2, 1).contains("limited"));
}

TEST_F(ClipTiming, FitDuration) {
  const std::string a = append(add_video("a", 600 * S));
  Json r = ok({{"cmd", "clip.fit_duration"}, {"clipId", a}, {"durationFl", 12 * S}});
  EXPECT_EQ(r["num"], 50);
  EXPECT_EQ(r["den"], 1);
  EXPECT_EQ(r["durationFl"], 12 * S);
  EXPECT_EQ(clip(a).duration_fl(), 12 * S);
  r = ok({{"cmd", "clip.fit_duration"}, {"clipId", a}, {"durationFl", 16 * S + S / 7}});  // 37.168x
  EXPECT_EQ(r["num"].get<int64_t>() * 1000 / r["den"].get<int64_t>(), 37168);
  EXPECT_LE(std::llabs(r["durationFl"].get<int64_t>() - (16 * S + S / 7)), F30);
  EXPECT_EQ(r["durationFl"], clip(a).duration_fl());
  fails({{"cmd", "clip.fit_duration"}, {"clipId", a}, {"durationFl", 5 * S}}, AC_ERR_INVALID_ARGUMENT, "speed_out_of_range");
  fails({{"cmd", "clip.fit_duration"}, {"clipId", a}, {"durationFl", 7000 * S}}, AC_ERR_INVALID_ARGUMENT, "speed_out_of_range");
  const std::string i = append(add_image("i"));
  fails({{"cmd", "clip.fit_duration"}, {"clipId", i}, {"durationFl", S}}, AC_ERR_INVALID_ARGUMENT, "no_speed");
}

TEST_F(ClipTiming, LongerClipOnABusyTrackMovesToAnother) {
  const std::string m = add_audio("m", 4 * S);
  const std::string x = insert(m, 0, "audio"), y = insert(m, 4 * S, "audio");
  ASSERT_EQ(track_of(x), track_of(y));
  speed(x, 1, 2);
  EXPECT_EQ(clip(x).start_fl, 0);
  EXPECT_EQ(clip(x).duration_fl(), 8 * S);
  EXPECT_NE(track_of(x), track_of(y));
  speed(y, 2, 1);
  EXPECT_EQ(clip(y).start_fl, 4 * S);
  EXPECT_EQ(clip(y).duration_fl(), 2 * S);
}

TEST_F(ClipTiming, EditingAFastClip) {
  const std::string a = append(add_video("a", 20 * S));
  const std::string b = append(add_video("b", 5 * S));
  ok({{"cmd", "background.set"}, {"clipIds", {a}}, {"background", {{"type", "blur"}, {"blur", 60}}}});
  speed(a, 17, 10);
  const int64_t d = clip(a).duration_fl(), out = clip(a).src_out_fl;
  const std::string c = ok({{"cmd", "clip.split"}, {"clipId", a}, {"atFl", 100 * F30}})["rightId"];
  EXPECT_EQ(clip(a).duration_fl(), 100 * F30);
  EXPECT_EQ(clip(a).src_out_fl, clip(c).src_in_fl);  // nothing lost or repeated
  EXPECT_EQ(clip(c).src_out_fl, out);
  EXPECT_EQ(clip(b).start_fl, d);
  EXPECT_EQ(clip(c).speed.num, 17);
  EXPECT_EQ(clip(c).extra["background"]["blur"], 60);
  ok({{"cmd", "clip.trim"}, {"clipId", c}, {"edge", "start"}, {"deltaFl", 30 * F30}});
  EXPECT_EQ(clip(c).duration_fl(), d - 130 * F30);
  EXPECT_EQ(clip(c).src_in_fl, clip(a).src_out_fl + 30 * F30 * 17 / 10);
  ok({{"cmd", "clip.trim"}, {"clipId", c}, {"edge", "end"}, {"deltaFl", -10 * F30}});
  EXPECT_EQ(clip(c).duration_fl(), d - 140 * F30);
  const Json t = ok({{"cmd", "clip.trim"}, {"clipId", c}, {"edge", "end"}, {"deltaFl", 900 * F30}});
  EXPECT_EQ(t["clamped"], "source_end");
  EXPECT_LE(clip(c).src_out_fl, 20 * S);
  const std::string e = ok({{"cmd", "clip.duplicate"}, {"clipId", c}})["clipId"];
  EXPECT_EQ(clip(e).duration_fl(), clip(c).duration_fl());
  expect_main_packed();
  const Document back = document_from_json(to_json(*doc()));
  EXPECT_TRUE(same_document(back, *doc()));
}

TEST_F(ClipTiming, SplittingASlowNtscClipAtItsOwnEdges) {
  ok({{"cmd", "project.set_fps"}, {"fps", {{"num", 30000}, {"den", 1001}}}});
  const std::string a = append(add_video("a", 20 * S));
  append(add_video("b", 5 * S));
  speed(a, 123, 1000);
  const int64_t end = clip(a).end_fl();
  EXPECT_FALSE(ok({{"cmd", "clip.split"}, {"clipId", a}, {"atFl", end}})["changed"].get<bool>());
  EXPECT_EQ(main_order().size(), 2u);
}

TEST_F(ClipTiming, MuteRegionsCaptionsAndChildClipsFollow) {
  const std::string a = append(add_video("a", 20 * S));
  const std::string b = append(add_video("b", 20 * S));
  ok({{"cmd", "regions.add"}, {"clipId", a}, {"startFl", 8 * S}, {"endFl", 9 * S}});
  const std::string sub = ok({{"cmd", "subclip.add"}, {"startFl", 10 * S}, {"endFl", 20 * S}})["subclipId"];
  const std::string sub2 = ok({{"cmd", "subclip.add"}, {"startFl", 22 * S}, {"endFl", 30 * S}})["subclipId"];
  speed(a, 2, 1);
  Json r = query("regions")[0];
  EXPECT_EQ(r["startFl"], 4 * S);
  EXPECT_EQ(r["endFl"], 9 * S / 2);
  Json s = query("subclips");
  EXPECT_EQ(s[0]["startFl"], 5 * S);
  EXPECT_EQ(s[0]["endFl"], 10 * S);
  EXPECT_EQ(s[1]["startFl"], 12 * S);
  EXPECT_EQ(s[1]["endFl"], 20 * S);
  // Whatever the speed, a child clip that ended with the clip still does.
  for (int n : {7, 13, 171, 530}) {
    speed(a, n, 10);
    EXPECT_EQ(query("subclips")[0]["endFl"], clip(a).end_fl()) << n;
  }
  ok({{"cmd", "layout.set"}, {"clipId", b},
      {"regions", Json::array({{{"src", {{"x", 0}, {"y", 0}, {"w", 0.5}, {"h", 1}}}, {"box", {{"x", 0}, {"y", 0}, {"w", 1}, {"h", 1}}}}})}});
  speed(b, 3, 1);
  EXPECT_TRUE(clip(b).extra.contains("layout"));
}

TEST(SpeedPicture, EveryTimelineFrameShowsItsSourceFrame) {
  Clip c;
  c.start_fl = 3 * S;
  c.src_in_fl = S;
  c.src_out_fl = 11 * S;
  c.speed = Speed{1, 2, true};  // 60 fps source at half speed in a 30 fps project
  for (int i = 0; i < 600; ++i) EXPECT_EQ(render::source_time(c, 3 * S + i * F30), S + i * (S / 60));
  c.speed = Speed{50, 1, true};
  EXPECT_EQ(render::source_time(c, 3 * S + 3 * F30), S + 150 * F30);
}

// --- Fades ------------------------------------------------------------------------------

TEST_F(ClipTiming, FadeLimitsAndStorage) {
  const std::string a = append(add_video("a", 3 * S));
  const auto fade = [&](Json more) {
    Json c{{"cmd", "clip.set_fade"}, {"clipIds", {a}}};
    c.update(more);
    return ok(c);
  };
  EXPECT_FALSE(to_json(clip(a))["audio"].contains("fadeInFl"));
  EXPECT_FALSE(fade({{"inFl", S}}).contains("limited"));
  const Json r = fade({{"outFl", 5 * S}});  // AC 4
  EXPECT_EQ(r["count"], 1);
  EXPECT_EQ(r["skipped"], 0);
  EXPECT_EQ(r["limited"], 1);
  EXPECT_EQ(clip(a).audio.fade_in_fl, S);
  EXPECT_EQ(clip(a).audio.fade_out_fl, 2 * S);
  const Json j = to_json(clip(a))["audio"];
  EXPECT_EQ(j["fadeInFl"], S);
  EXPECT_EQ(j["fadeOutFl"], 2 * S);
  EXPECT_TRUE(same_document(document_from_json(to_json(*doc())), *doc()));
  session_.undo(nullptr);
  EXPECT_EQ(clip(a).audio.fade_out_fl, 0);
  fade({{"inFl", 0}});
  EXPECT_EQ(clip(a).audio.fade_in_fl, 0);
  const std::string l = append(add_video("l", 60 * S));
  ok({{"cmd", "clip.set_fade"}, {"clipIds", {l}}, {"inFl", 15 * S}, {"outFl", -S}});
  EXPECT_EQ(clip(l).audio.fade_in_fl, 10 * S);
  EXPECT_EQ(clip(l).audio.fade_out_fl, 0);
  // Without sound: skipped; nothing left is an error.
  const std::string i = append(add_image("i")), m = append(add_video("mute", 5 * S, false));
  const Json some = ok({{"cmd", "clip.set_fade"}, {"clipIds", {a, i, m}}, {"inFl", S / 10}});
  EXPECT_EQ(some["count"], 1);
  EXPECT_EQ(some["skipped"], 2);
  fails({{"cmd", "clip.set_fade"}, {"clipIds", {i, m}}, {"inFl", S}}, AC_ERR_INVALID_ARGUMENT, "no_audio");
  fails({{"cmd", "clip.set_fade"}, {"clipIds", {a}}}, AC_ERR_INVALID_ARGUMENT, "bad_command");
}

TEST_F(ClipTiming, FadesFollowTheEdits) {
  const std::string a = append(add_video("a", 10 * S));
  ok({{"cmd", "clip.set_fade"}, {"clipIds", {a}}, {"inFl", S * 6 / 10}, {"outFl", S * 35 / 10}});
  const auto heard = [&](const std::string& id) {
    int64_t in = 0, out = 0;
    effective_fades(clip(id), &in, &out);
    return std::pair{static_cast<double>(in) / S, static_cast<double>(out) / S};
  };
  // AC 5: too short for both -> same ratio; longer again -> as set.
  ok({{"cmd", "clip.trim"}, {"clipId", a}, {"edge", "end"}, {"deltaFl", -8 * S}});
  EXPECT_NEAR(heard(a).first, 2.0 * 0.6 / 4.1, 0.001);
  EXPECT_NEAR(heard(a).first + heard(a).second, 2.0, 1e-9);
  ok({{"cmd", "clip.trim"}, {"clipId", a}, {"edge", "end"}, {"deltaFl", 8 * S}});
  EXPECT_EQ(heard(a), (std::pair{0.6, 3.5}));
  // AC 7: seconds on the timeline.
  speed(a, 2, 1);
  EXPECT_EQ(heard(a), (std::pair{0.6, 3.5}));
  speed(a, 1, 1);
  const std::string copy = ok({{"cmd", "clip.duplicate"}, {"clipId", a}})["clipId"];
  EXPECT_EQ(heard(copy), (std::pair{0.6, 3.5}));
  // AC 6.
  const std::string b = ok({{"cmd", "clip.split"}, {"clipId", a}, {"atFl", 5 * S}})["rightId"];
  EXPECT_EQ(heard(a), (std::pair{0.6, 0.0}));
  EXPECT_EQ(heard(b), (std::pair{0.0, 3.5}));
  // Detached sound takes them along.
  const std::string snd = ok({{"cmd", "clip.detach_audio"}, {"clipId", b}})["clipId"];
  EXPECT_EQ(heard(snd), (std::pair{0.0, 3.5}));
  EXPECT_EQ(clip(b).audio.fade_out_fl, 0);
}

TEST_F(ClipTiming, FadesCountAsAnEditOfAnExportedChildClip) {
  const std::string a = append(add_video("a", 20 * S));
  ok({{"cmd", "subclip.add"}, {"startFl", 5 * S}, {"endFl", 20 * S}});
  const auto hash = [&] { return query("subclips")[0]["contentHash"].get<std::string>(); };
  const std::string plain = hash();
  ok({{"cmd", "clip.set_fade"}, {"clipIds", {a}}, {"inFl", S}});
  EXPECT_EQ(hash(), plain);  // over before the child clip starts
  ok({{"cmd", "clip.set_fade"}, {"clipIds", {a}}, {"outFl", S}});
  const std::string faded = hash();
  EXPECT_NE(faded, plain);
  ok({{"cmd", "clip.split"}, {"clipId", a}, {"atFl", 10 * S}});
  EXPECT_EQ(hash(), faded);  // a cut changes nothing
  ok({{"cmd", "background.set"}, {"clipIds", {a}}, {"background", {{"type", "blur"}}}});
  EXPECT_NE(hash(), faded);
}

// --- Sound ------------------------------------------------------------------------------

constexpr int R = audio::kRate;

// A tone, or (voice) 20 pulses a second over a hum; other values outside [0, end).
class Tone : public audio::SourceReader {
 public:
  explicit Tone(double hz, double amp = 0.25) : hz_(hz), amp_(amp) {}
  bool read(int64_t pos, int frames, float* out) override {
    if (pos < next_ - 4800) ++back_;
    next_ = pos + frames;
    for (int i = 0; i < frames; ++i) {
      const auto v = static_cast<float>(amp_ * std::sin(2 * 3.14159265358979 * hz_ * static_cast<double>(pos + i) / R));
      out[2 * i] = out[2 * i + 1] = pos + i < 0 ? 0.0f : v;
    }
    return true;
  }
  int jumps_back() const { return back_; }

 private:
  double hz_, amp_;
  int64_t next_ = 0;
  int back_ = 0;
};

struct Scene {
  Document doc = make_empty_document("p", "p");
  std::shared_ptr<Track> main = std::make_shared<Track>(doc.main_track());
  Scene() {
    auto m = std::make_shared<MediaRef>();
    m->id = "m";
    m->has_audio = m->has_video = true;
    m->duration_fl = 100 * S;
    doc.media = {m};
    doc.tracks = {main};
  }
  std::shared_ptr<Clip> add(int64_t in, int64_t out, Speed speed = {1, 1, true}) {
    auto c = std::make_shared<Clip>();
    c->id = "c" + std::to_string(main->items.size());
    c->media_id = "m";
    c->start_fl = main->end_fl();
    c->src_in_fl = in;
    c->src_out_fl = out;
    c->speed = speed;
    main->items.push_back(c);
    return c;
  }
  // Left channel.
  std::vector<float> mix(audio::SourceReader& r, int64_t from, int64_t to, int block = 4800) {
    audio::Mixer mixer;
    std::vector<float> all, buf(static_cast<size_t>(block) * 2);
    for (int64_t t = from; t < to; t += block) {
      const int n = static_cast<int>(std::min<int64_t>(block, to - t));
      mixer.mix(doc, t, n, buf.data(), [&](const MediaRef&) { return &r; });
      for (int i = 0; i < n; ++i) all.push_back(buf[static_cast<size_t>(i) * 2]);
    }
    return all;
  }
};

double frequency(const std::vector<float>& x) {  // rising zero crossings
  int64_t first = -1, last = -1, n = 0;
  for (size_t i = 1; i < x.size(); ++i) {
    if (x[i - 1] < 0 && x[i] >= 0) {
      if (first < 0) first = static_cast<int64_t>(i);
      else ++n;
      last = static_cast<int64_t>(i);
    }
  }
  return n > 0 ? static_cast<double>(n) * R / static_cast<double>(last - first) : 0;
}
double level(const std::vector<float>& x, size_t from, size_t n) {
  double s = 0;
  for (size_t i = from; i < from + n; ++i) s += x[i] * x[i];
  return std::sqrt(s / static_cast<double>(n));
}
double db(double a, double b) { return 20 * std::log10(a / b); }

TEST(SpeedSound, PitchStaysFromHalfToDoubleSpeed) {
  for (const double hz : {110.0, 440.0, 1000.0}) {
    for (const auto& [num, den] : {std::pair{1, 2}, std::pair{4, 5}, std::pair{5, 4}, std::pair{3, 2}, std::pair{2, 1}}) {
      Scene s;
      s.add(0, 8 * S, Speed{num, den, true});
      Tone tone(hz);
      const auto x = s.mix(tone, 0, 3 * R, 480);
      EXPECT_NEAR(frequency(x), hz, hz * 0.01) << num << "/" << den;
      double lo = 1e9, hi = 0;  // even loudness: 20 ms windows
      for (size_t i = 0; i + 960 <= x.size(); i += 960) {
        lo = std::min(lo, level(x, i, 960));
        hi = std::max(hi, level(x, i, 960));
      }
      if (hz >= 440) EXPECT_LT(db(hi, lo), 1.0) << hz << " " << num << "/" << den;
      EXPECT_NEAR(db(level(x, 0, x.size()), 0.25 / std::sqrt(2.0)), 0.0, 0.5) << hz << " " << num << "/" << den;
      EXPECT_EQ(tone.jumps_back(), 0);
    }
  }
}

TEST(SpeedSound, PitchFollowsWithoutKeepPitchAndBeyondDouble) {
  const auto measured = [](Speed sp) {
    Scene s;
    s.add(0, 90 * S, sp);
    Tone tone(200);
    const auto x = s.mix(tone, 0, R, 480);
    EXPECT_EQ(tone.jumps_back(), 0);
    return frequency(x);
  };
  EXPECT_NEAR(measured({2, 1, false}), 400, 2);
  EXPECT_NEAR(measured({1, 2, false}), 100, 1);
  EXPECT_NEAR(measured({3, 1, true}), 600, 3);
  EXPECT_NEAR(measured({1, 4, true}), 50, 1);
}

TEST(SpeedSound, SoundStaysAtItsPlace) {
  // A burst from 2.0 to 2.1 s of the source.
  class Burst : public Tone {
   public:
    Burst() : Tone(500) {}
    bool read(int64_t pos, int frames, float* out) override {
      Tone::read(pos, frames, out);
      for (int i = 0; i < frames; ++i)
        if (pos + i < 2 * R || pos + i >= 2 * R + R / 10) out[2 * i] = out[2 * i + 1] = 0;
      return true;
    }
  };
  for (const auto& [num, den] : {std::pair{1, 2}, std::pair{3, 2}, std::pair{2, 1}, std::pair{4, 1}}) {
    Scene s;
    s.add(0, 8 * S, Speed{num, den, true});
    Burst burst;
    const auto x = s.mix(burst, 0, 5 * R, 480);
    size_t first = 0;
    while (first < x.size() && std::fabs(x[first]) < 0.05f) ++first;
    size_t last = x.size() - 1;
    while (last > 0 && std::fabs(x[last]) < 0.05f) --last;
    const double k = static_cast<double>(den) / num;
    EXPECT_NEAR(static_cast<double>(first) / R, 2.0 * k, 0.025) << num << "/" << den;
    EXPECT_NEAR(static_cast<double>(last) / R, 2.1 * k, 0.025) << num << "/" << den;
  }
}

TEST(SpeedSound, BlockSizeAndCutsDoNotChangeIt) {
  const Speed sp{13, 10, true};
  Scene whole;
  whole.add(S, 14 * S, sp);
  Tone tone(333);
  const auto a = whole.mix(tone, 0, 6 * R, 4800);
  const auto b = whole.mix(tone, 0, 6 * R, 480);
  EXPECT_EQ(a, b);
  Scene cut;  // at 2 s and 3.5 s of the timeline
  cut.add(S, S + 2 * S * 13 / 10, sp);
  cut.add(S + 2 * S * 13 / 10, S + 7 * (S / 2) * 13 / 10, sp);
  cut.add(S + 7 * (S / 2) * 13 / 10, 14 * S, sp);
  EXPECT_EQ(a, cut.mix(tone, 0, 6 * R, 4800));
}

TEST(SpeedSound, MutedWordsStaySilent) {
  for (const auto& [num, den] : {std::pair{1, 2}, std::pair{3, 2}, std::pair{2, 1}, std::pair{10, 1}}) {
    Scene s;
    auto c = s.add(0, 40 * S, Speed{num, den, true});
    MuteRegion r;
    r.id = "r";
    r.start_fl = 10 * S;
    r.end_fl = 12 * S;
    r.mode = MuteMode::Mute;
    c->extra["muteRegions"] = Json::array({to_json(r)});
    Tone tone(300);
    const double k = static_cast<double>(den) / num;
    const auto from = static_cast<int64_t>(9 * k * R);
    const auto x = s.mix(tone, from, static_cast<int64_t>(13 * k * R));
    const auto at = [&](double src) { return static_cast<size_t>(src * k * R) - static_cast<size_t>(from); };
    // The windows reach 15 ms around a sample: nothing louder than their edge.
    for (size_t i = at(10) + 1200; i + 1200 < at(12); ++i) ASSERT_EQ(x[i], 0.0f) << num << "/" << den << " " << i;
    EXPECT_GT(level(x, at(9.3), 960), 0.1);
    EXPECT_GT(level(x, at(12.5), 960), 0.1);
  }
}

TEST(SpeedSound, MutedWordRightAfterACutStaysSilent) {
  Scene s;
  const Speed sp{3, 2, true};
  s.add(0, 3 * S, sp);
  auto c = s.add(3 * S, 9 * S, sp);
  MuteRegion r;
  r.id = "r";
  r.start_fl = 3 * S;
  r.end_fl = 6 * S;
  r.mode = MuteMode::Mute;
  c->extra["muteRegions"] = Json::array({to_json(r)});
  Tone tone(300);
  const auto x = s.mix(tone, 0, 5 * R, 480);
  EXPECT_GT(level(x, 2 * R - 2400, 960), 0.1);
  for (size_t i = 2 * R + 1200; i < 4 * R - 1200; ++i) ASSERT_EQ(x[i], 0.0f) << i;
  EXPECT_LT(std::fabs(level(x, 2 * R, 1200)), 0.12);  // only the end of the word before it
}

TEST(FadeSound, LevelsOfTheSpec) {
  Scene s;
  auto c = s.add(0, 10 * S);
  c->audio.fade_in_fl = S * 6 / 10;
  c->audio.fade_out_fl = S * 35 / 10;
  Tone tone(1000);
  const auto x = s.mix(tone, 0, 10 * R);
  const double full = 0.25 / std::sqrt(2.0);
  const auto rms_at = [&](double t) { return level(x, static_cast<size_t>(t * R) - 240, 480); };
  EXPECT_LE(std::fabs(x[0]), 0.001f);
  EXPECT_LE(std::fabs(x.back()), 0.001f);
  EXPECT_NEAR(db(rms_at(0.30), full), -6.0, 0.1);
  EXPECT_NEAR(db(rms_at(0.61), full), 0.0, 0.1);
  EXPECT_NEAR(db(rms_at(6.49), full), 0.0, 0.1);
  EXPECT_NEAR(db(rms_at(8.25), full), -6.0, 0.1);
  double last = 0;
  for (size_t i = 0; i < 28800; i += 480) {
    const double v = level(x, i, 480);
    EXPECT_GE(v, last - 1e-6);
    last = v;
  }
  for (int64_t i = 1; i < 28800; ++i) {  // AC 3
    const float g0 = audio::fade_gain(i - 1, 0, 480000, 28800, 0), g1 = audio::fade_gain(i, 0, 480000, 28800, 0);
    if (g0 >= 0.01f) ASSERT_LT(db(g1, g0), 1.0);
  }
  c->audio.volume = 0.5;  // AC 8
  c->audio.fade_in_fl = S;
  EXPECT_NEAR(db(level(s.mix(tone, 0, R), 24000 - 240, 480), full), -12.0, 0.1);
  // Starting in the middle of a fade gives the same sound.
  const auto part = s.mix(tone, R / 2, R);
  EXPECT_NEAR(part[100], s.mix(tone, 0, R)[24100], 1e-6);
}

TEST(FadeSound, SplitSoundsTheSameAndSoundsFadeToo) {
  Scene one, two;
  auto c = one.add(0, 10 * S);
  c->audio.fade_in_fl = S * 6 / 10;
  c->audio.fade_out_fl = S * 35 / 10;
  auto l = two.add(0, 5 * S), r = two.add(5 * S, 10 * S);
  l->audio.fade_in_fl = S * 6 / 10;
  r->audio.fade_out_fl = S * 35 / 10;
  Tone tone(1000);
  EXPECT_EQ(one.mix(tone, 0, 10 * R), two.mix(tone, 0, 10 * R));
  // The "piu" inside a fade is as quiet as the rest.
  MuteRegion m;
  m.id = "r";
  m.start_fl = 0;
  m.end_fl = S / 2;
  m.mode = MuteMode::Sound;
  c->extra["muteRegions"] = Json::array({to_json(m)});
  const auto faded = one.mix(tone, 0, R / 2);
  c->audio.fade_in_fl = 0;
  const auto full = one.mix(tone, 0, R / 2);
  for (size_t i = 0; i < full.size(); i += 97) ASSERT_NEAR(faded[i], full[i] * static_cast<float>(i) / 28800.0f, 1e-5);
}

}  // namespace
}  // namespace ac::model
