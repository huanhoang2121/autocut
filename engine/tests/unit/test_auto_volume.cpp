// Scenes and music volume by scene (F-071, m3-music-auto-volume.md sections 2-5).
#include <chrono>
#include <cmath>
#include <cstdio>
#include <set>

#include "model/auto_volume.h"
#include "model/scenes.h"
#include "model/volume_curve.h"
#include "model_test_util.h"

using namespace ac::model;
using namespace ac::model::testing;

namespace {

constexpr int64_t kTenth = S / 10;

// Volume at t of the points, as the mixer sees it.
double level(const std::vector<LevelPoint>& points, int64_t t) {
  std::vector<VolumePoint> v;
  for (const LevelPoint& p : points) {
    v.emplace_back();
    v.back().src_fl = p.at_fl;
    v.back().gain = p.gain;
  }
  return curve_at(v, t);
}

void expect_smooth(const std::vector<LevelPoint>& points, int64_t end) {
  for (size_t i = 1; i < points.size(); ++i) EXPECT_GT(points[i].at_fl, points[i - 1].at_fl);
  double last = level(points, 0);
  for (int64_t t = 0; t < end; t += S / 1000) {
    const double g = level(points, t);
    EXPECT_LT(std::abs(20 * std::log10(g / last)), 1.0) << t;
    last = g;
  }
}

class AutoVolumeTest : public ModelTest {
 protected:
  std::string song(int64_t len, int64_t at = 0, const std::string& name = "song") {
    return ok({{"cmd", "music.add"}, {"mediaIds", {add_audio(name, len)}}, {"atFl", at}})["clipIds"][0];
  }
  Json apply_command(const char* mode, const std::vector<SourceRange>& speech) {
    SceneMode m{};
    EXPECT_TRUE(scene_mode_from(mode, &m));
    Json scenes = Json::array();
    for (const Scene& s : build_scenes(*doc(), m, speech))
      scenes.push_back({{"startFl", s.start_fl}, {"endFl", s.end_fl}, {"kind", s.kind}, {"source", s.user ? "user" : "auto"}});
    return {{"cmd", "music.auto_volume.apply"}, {"mode", mode}, {"signature", scene_signature(*doc(), m)},
            {"scenes", scenes}, {"cutsFl", scene_cuts(*doc())}};
  }
  double gain(const std::string& id, int64_t t) { return curve_at(clip(id).audio.curve->points, source_position(clip(id), t)); }
  Json volumes() {
    Json v;
    EXPECT_TRUE(session_.query("music_volume", &v, &code_, &error_));
    return v["clips"];
  }
  void undo() { EXPECT_EQ(session_.undo(&error_), AC_OK) << error_; }
  ac_result code_ = AC_OK;
  std::string error_;
};

}  // namespace

TEST(LevelPoints, FallBeforeAndRiseAfterSpeech) {
  const std::vector<LevelSpan> spans{{0, 10 * S, 1.0}, {10 * S, 20 * S, 0.2}, {20 * S, 40 * S, 1.0}};
  auto p = level_points(spans, {}, 0, 40 * S);
  ASSERT_EQ(p.size(), 4u);
  EXPECT_EQ(p[0].at_fl, 9 * S);
  EXPECT_EQ(p[1].at_fl, 10 * S);
  EXPECT_EQ(p[2].at_fl, 20 * S);
  EXPECT_EQ(p[3].at_fl, 21 * S);
  EXPECT_EQ(level(p, 10 * S), 0.2);
  EXPECT_NEAR(level(p, 9 * S + S / 2), 0.6, 1e-9);
  expect_smooth(p, 40 * S);
  // A cut soon after the speech is where the music comes up.
  p = level_points(spans, {5 * S, 20 * S + 7 * kTenth, 21 * S}, 0, 40 * S);
  EXPECT_EQ(p[2].at_fl, 20 * S + 7 * kTenth);
  EXPECT_EQ(p[3].at_fl, 21 * S + 7 * kTenth);
  p = level_points(spans, {21 * S + 1}, 0, 40 * S);  // too late
  EXPECT_EQ(p[2].at_fl, 20 * S);
}

TEST(LevelPoints, ShortScenesPreferTheLowLevel) {
  // 1.2 s between two quiet scenes: a small bump, quiet at both edges.
  auto p = level_points({{0, 5 * S, 0.2}, {5 * S, 5 * S + 12 * kTenth, 1.0}, {5 * S + 12 * kTenth, 20 * S, 0.2}}, {}, 0, 20 * S);
  EXPECT_EQ(level(p, 5 * S), 0.2);
  EXPECT_EQ(level(p, 5 * S + 12 * kTenth), 0.2);
  EXPECT_NEAR(level(p, 5 * S + 6 * kTenth), 0.2 + 0.8 * 0.6, 1e-9);
  expect_smooth(p, 20 * S);
  // Just enough room; the cut would leave too little.
  p = level_points({{0, 5 * S, 0.2}, {5 * S, 7 * S, 1.0}, {7 * S, 20 * S, 0.2}}, {5 * S + S / 2}, 0, 20 * S);
  ASSERT_EQ(p.size(), 3u);
  EXPECT_EQ(p[1].at_fl, 6 * S);
  EXPECT_EQ(p[1].gain, 1.0);
  // Half a second of speech keeps its level; stairs do not cross.
  p = level_points({{0, 5 * S, 1.0}, {5 * S, 5 * S + S / 2, 0.2}, {5 * S + S / 2, 6 * S, 0.5}, {6 * S, 9 * S, 1.0}}, {}, 0, 9 * S);
  EXPECT_EQ(level(p, 5 * S), 0.2);
  EXPECT_EQ(level(p, 5 * S + S / 2), 0.2);
  EXPECT_EQ(level(p, 6 * S), 0.5);
  EXPECT_EQ(level(p, 7 * S), 1.0);
  expect_smooth(p, 9 * S);
}

TEST(LevelPoints, ClipsStartAndEndInsideScenes) {
  const std::vector<LevelSpan> spans{{0, 10 * S, 1.0}, {10 * S, 20 * S, 0.2}, {20 * S, 30 * S, 1.0}};
  auto p = level_points(spans, {}, 12 * S, 18 * S);  // all inside the speech
  ASSERT_EQ(p.size(), 1u);
  EXPECT_EQ(p[0].at_fl, 12 * S);
  EXPECT_EQ(p[0].gain, 0.2);
  p = level_points(spans, {}, 12 * S, 90 * S);
  EXPECT_EQ(level(p, 12 * S), 0.2);
  EXPECT_EQ(level(p, 80 * S), 1.0);  // past the video: as the last scene
  p = level_points(spans, {}, 0, 20 * S + S / 2);  // half way up at the end
  EXPECT_EQ(p.back().at_fl, 20 * S + S / 2);
  EXPECT_NEAR(p.back().gain, 0.6, 1e-9);
  p = level_points(spans, {}, 9 * S + S / 2, 15 * S);
  EXPECT_EQ(level(p, 9 * S + S / 2), 1.0);
  EXPECT_EQ(level(p, 10 * S), 0.2);
  EXPECT_EQ(level_points({}, {}, 0, S).size(), 1u);
}

TEST(LevelPoints, RandomScenesNeverCrossOrJump) {
  uint32_t seed = 7;
  const auto next = [&](uint32_t n) { return (seed = seed * 1664525u + 1013904223u) / 7 % n; };
  for (int round = 0; round < 300; ++round) {
    std::vector<LevelSpan> spans;
    std::vector<int64_t> cuts;
    int64_t t = 0;
    for (int i = 0; i < 12; ++i) {
      const int64_t len = (1 + next(90)) * F30;
      spans.push_back({t, t + len, 0.1 + 0.1 * next(10)});
      t += len;
      if (next(2) == 0) cuts.push_back(t + next(30) * F30);
    }
    std::sort(cuts.begin(), cuts.end());
    const auto p = level_points(spans, cuts, 0, t);
    for (size_t i = 1; i < p.size(); ++i) ASSERT_GT(p[i].at_fl, p[i - 1].at_fl) << round;
    ASSERT_LE(p.back().at_fl, t);
    for (size_t i = 1; i < spans.size(); ++i) {
      if (spans[i].level >= spans[i - 1].level) continue;
      ASSERT_LE(level(p, spans[i].start_fl), spans[i].level + 1e-9) << round;  // down in time
    }
  }
}

TEST_F(AutoVolumeTest, ScenesFromSpeech) {
  append(add_video("a", 30 * S));
  append(add_video("b", 30 * S));
  // 2.9 s apart: one; 3 s: two; 0.2 s alone: nothing.
  const std::vector<SourceRange> speech{{2 * S, 4 * S}, {4 * S + 29 * kTenth, 9 * S}, {12 * S, 13 * S}, {20 * S, 20 * S + 2 * kTenth},
                                        {55 * S, 99 * S}};
  const auto s = build_scenes(*doc(), SceneMode::Voice, speech);
  ASSERT_EQ(s.size(), 6u);
  EXPECT_EQ(s[1].start_fl, 2 * S);
  EXPECT_EQ(s[1].end_fl, 9 * S);
  EXPECT_EQ(s[3].start_fl, 12 * S);
  EXPECT_EQ(s[3].kind, kSceneSpeech);
  EXPECT_EQ(s[5].end_fl, 60 * S);
  int64_t t = 0;
  for (const Scene& e : s) {
    EXPECT_EQ(e.start_fl, t);
    t = e.end_fl;
  }
  EXPECT_EQ(scene_cuts(*doc()), std::vector<int64_t>{30 * S});
  EXPECT_TRUE(build_scenes(make_empty_document("p", "x"), SceneMode::Voice, {}).empty());
}

TEST_F(AutoVolumeTest, KindsByHandFollowTheVideo) {
  fails({{"cmd", "scene.set_kind"}, {"startFl", 0}, {"endFl", S}, {"kind", "teaser"}}, AC_ERR_INVALID_STATE, "no_main_clip");
  const std::string a = append(add_video("a", 20 * S)), i = append(add_image("i")), b = append(add_video("b", 20 * S));
  const int64_t image = clip(i).duration_fl();
  fails({{"cmd", "scene.set_kind"}, {"startFl", 0}, {"endFl", S}, {"kind", "party"}}, AC_ERR_INVALID_ARGUMENT, "bad_kind");
  fails({{"cmd", "scene.set_kind"}, {"startFl", S}, {"endFl", S}, {"kind", "film"}}, AC_ERR_INVALID_ARGUMENT, "bad_range");
  EXPECT_EQ(ok({{"cmd", "scene.set_kind"}, {"startFl", 15 * S}, {"endFl", 25 * S + image}, {"kind", "montage"}})["count"], 3);
  ok({{"cmd", "scene.set_kind"}, {"startFl", 17 * S}, {"endFl", 18 * S}, {"kind", "film"}});
  EXPECT_EQ(clip(a).extra["sceneKinds"].size(), 3u);
  ok({{"cmd", "scene.clear_kind"}, {"startFl", 17 * S}, {"endFl", 18 * S}});
  // Speech in it does not matter, and neither does it in voice mode.
  auto s = build_scenes(*doc(), SceneMode::Scenes, {{16 * S, 17 * S}});
  ASSERT_EQ(s.size(), 5u);
  EXPECT_EQ(s[1].kind, "montage");
  EXPECT_TRUE(s[1].user);
  EXPECT_EQ(s[2].kind, "broll");
  EXPECT_EQ(s[3].end_fl, 25 * S + image);
  EXPECT_EQ(build_scenes(*doc(), SceneMode::Voice, {{16 * S, 17 * S}})[1].kind, "speech");

  // Moved, cut and split, stills as well: what is seen keeps its kind.
  ok({{"cmd", "clip.trim"}, {"clipId", a}, {"edge", "start"}, {"deltaFl", 10 * S}});
  const std::string right = ok({{"cmd", "clip.split"}, {"clipId", i}, {"atFl", 10 * S + image / 2}})["rightId"];
  ok({{"cmd", "scene.clear_kind"}, {"startFl", 10 * S}, {"endFl", 10 * S + image / 2}});
  s = build_scenes(*doc(), SceneMode::Scenes, {});
  ASSERT_EQ(s.size(), 7u);
  EXPECT_EQ(s[1].start_fl, 5 * S);
  EXPECT_EQ(s[1].end_fl, 7 * S);
  EXPECT_EQ(s[5].start_fl, 10 * S + image / 2);
  EXPECT_EQ(s[5].end_fl, 15 * S + image);
  (void)b;
  (void)right;
}

TEST_F(AutoVolumeTest, FastClipsAndWhatIsListenedTo) {
  const std::string a = append(add_video("a", 30 * S)), b = append(add_video("b", 30 * S)), mute = append(add_video("m", 10 * S, false));
  (void)mute;
  ok({{"cmd", "clip.set_speed"}, {"clipIds", {b}}, {"num", 2}, {"den", 1}});
  ok({{"cmd", "clip.set_speed"}, {"clipIds", {a}}, {"num", 3}, {"den", 2}});  // still speech
  song(60 * S);
  const std::string voice = insert(add_audio("voice", 10 * S), 0, "audio");
  auto parts = speech_parts(*doc());
  ASSERT_EQ(parts.size(), 2u);
  EXPECT_EQ(parts[0].clip->id, a);
  EXPECT_EQ(parts[1].clip->id, voice);
  const auto s = build_scenes(*doc(), SceneMode::Scenes, {});
  ASSERT_EQ(s.size(), 3u);
  EXPECT_EQ(s[1].kind, kSceneTimelapse);
  EXPECT_EQ(s[1].start_fl, clip(b).start_fl);
  EXPECT_EQ(build_scenes(*doc(), SceneMode::Voice, {}).size(), 1u);
  // Not where the music of the clip is removed (F-055).
  ok({{"cmd", "regions.add"}, {"clipId", voice}, {"purpose", "music"}, {"startFl", 2 * S}, {"endFl", 5 * S}});
  parts = speech_parts(*doc());
  ASSERT_EQ(parts.size(), 3u);
  EXPECT_EQ(parts[1].source, (SourceRange{0, 2 * S}));
  EXPECT_EQ(parts[2].source, (SourceRange{5 * S, 10 * S}));
  ok({{"cmd", "clip.set_volume"}, {"clipIds", {voice}}, {"volume", 0}});
  ok({{"cmd", "clip.set_muted"}, {"clipIds", {a}}, {"muted", true}});
  EXPECT_TRUE(speech_parts(*doc()).empty());
}

TEST_F(AutoVolumeTest, SignatureChangesWithWhatDecides) {
  const std::string a = append(add_video("a", 30 * S)), m = song(20 * S);
  const auto voice = [&] { return scene_signature(*doc(), SceneMode::Voice); };
  const auto scenes = [&] { return scene_signature(*doc(), SceneMode::Scenes); };
  const std::string v = voice(), s = scenes();
  EXPECT_NE(v, s);
  ok({{"cmd", "clip.set_volume"}, {"clipIds", {a}}, {"volume", 0.5}});
  ok({{"cmd", "text.add"}, {"content", "x"}, {"atFl", 0}, {"durationFl", S}});
  ok({{"cmd", "clip.move"}, {"clipId", m}, {"atFl", 5 * S}});
  EXPECT_EQ(voice(), v);
  EXPECT_EQ(scenes(), s);
  ok({{"cmd", "scene.set_kind"}, {"startFl", 0}, {"endFl", S}, {"kind", "teaser"}});
  EXPECT_EQ(voice(), v);
  EXPECT_NE(scenes(), s);
  for (const Json& edit : {Json{{"cmd", "clip.set_muted"}, {"clipIds", {a}}, {"muted", true}},
                           Json{{"cmd", "clip.set_volume"}, {"clipIds", {a}}, {"volume", 0}},
                           Json{{"cmd", "clip.set_speed"}, {"clipIds", {a}}, {"num", 11}, {"den", 10}},
                           Json{{"cmd", "clip.split"}, {"clipId", a}, {"atFl", 3 * S}},
                           Json{{"cmd", "clip.trim"}, {"clipId", a}, {"edge", "end"}, {"deltaFl", -S}}}) {
    ok(edit);
    EXPECT_NE(voice(), v) << edit.dump();
    undo();
    EXPECT_EQ(voice(), v);
  }
}

TEST_F(AutoVolumeTest, ApplySetsPointsFadesAndVolume) {
  append(add_video("a", 60 * S));
  const std::string m = song(40 * S), n = insert(add_audio("two", 40 * S), 40 * S, "audio");
  ok({{"cmd", "clip.set_role"}, {"clipIds", {n}}, {"role", "music"}});
  ok({{"cmd", "clip.trim"}, {"clipId", n}, {"edge", "end"}, {"deltaFl", -20 * S}});
  ok({{"cmd", "clip.set_volume"}, {"clipIds", {m}}, {"volume", 0.3}});
  Json c = apply_command("voice", {{10 * S, 20 * S}, {38 * S, 45 * S}});
  c["resetVolume"] = true;
  c["levels"] = {{"speech", 0.05}};
  const Json r = ok(c);
  EXPECT_EQ(r["count"], 2);
  EXPECT_EQ(r["skipped"], 0);
  EXPECT_EQ(r["keptUserPoints"], 0);
  EXPECT_EQ(r["clamped"], true);
  EXPECT_EQ(clip(m).audio.volume, 1.0);
  EXPECT_NEAR(gain(m, 10 * S), 0.1, 1e-9);
  EXPECT_NEAR(gain(m, 9 * S), 1.0, 1e-9);
  EXPECT_NEAR(gain(n, 40 * S), 0.1, 1e-9);
  EXPECT_NEAR(gain(n, 46 * S), 1.0, 1e-9);
  EXPECT_EQ(clip(n).audio.fade_in_fl, S * 6 / 10);
  EXPECT_EQ(clip(n).audio.fade_out_fl, S * 35 / 10);
  Json v = volumes();
  ASSERT_EQ(v.size(), 2u);
  EXPECT_EQ(v[0]["mode"], "voice");
  EXPECT_EQ(v[0]["levels"]["speech"], 0.1);
  EXPECT_EQ(v[0]["stale"], false);
  undo();  // one step
  EXPECT_FALSE(clip(m).audio.curve.has_value());
  EXPECT_EQ(clip(m).audio.volume, 0.3);
  EXPECT_TRUE(volumes().empty());

  c["signature"] = "old";
  fails(c, AC_ERR_INVALID_STATE, "scenes_outdated");
  c = apply_command("voice", {});
  c["levels"] = {{"broll", 2.5}};
  fails(c, AC_ERR_INVALID_ARGUMENT, "bad_gain");
  c.erase("levels");
  c["clipIds"] = {doc()->main_track().items[0]->id};
  fails(c, AC_ERR_INVALID_ARGUMENT, "no_music");
  c.erase("clipIds");
  EXPECT_EQ(ok(c)["points"], 2);  // no speech at all: one point per song
  EXPECT_EQ(gain(m, 10 * S), 1.0);
}

TEST_F(AutoVolumeTest, PointsOfTheUser) {
  append(add_video("a", 60 * S));
  const std::string m = song(60 * S);
  const std::vector<SourceRange> speech{{20 * S, 30 * S}};
  ok(apply_command("voice", speech));  // 19, 20, 30, 31 s
  const std::string id = clip(m).audio.curve->points[1].id;
  ok({{"cmd", "clip.volume_kf.update"}, {"clipId", m}, {"pointId", id}, {"gain", 0.4}, {"timelineFl", 21 * S}});
  EXPECT_EQ(clip(m).audio.curve->points[1].auto_fl, std::optional<int64_t>(20 * S));
  EXPECT_TRUE(clip(m).audio.curve->points[1].user);
  ok({{"cmd", "clip.volume_kf.add"}, {"clipId", m}, {"timelineFl", 50 * S}, {"gain", 0.8}});
  EXPECT_FALSE(clip(m).audio.curve->points.back().auto_fl.has_value());

  Json c = apply_command("voice", speech);
  const ExecResult r = session_.execute(c);
  EXPECT_EQ(r.code, AC_ERR_INVALID_STATE);
  EXPECT_EQ(r.error.rfind("user_points_exist:", 0), 0u);
  EXPECT_EQ(r.result, Json({{"userPoints", 2}}));
  c["userPoints"] = "keep";
  const Json kept = ok(c);
  EXPECT_EQ(kept["keptUserPoints"], 2);
  EXPECT_EQ(kept["points"], 5);  // the automatic one at 20 s does not come back
  EXPECT_EQ(volumes()[0]["userPoints"], 2);
  EXPECT_NEAR(gain(m, 21 * S), 0.4, 1e-9);
  ok({{"cmd", "clip.volume_kf.delete"}, {"clipId", m}, {"pointIds", {id}}});
  EXPECT_EQ(ok(c)["points"], 5);  // deleted: made again
  EXPECT_NEAR(gain(m, 20 * S), 0.2, 1e-9);
  c["userPoints"] = "overwrite";
  EXPECT_EQ(ok(c)["points"], 4);
  EXPECT_EQ(volumes()[0]["userPoints"], 0);
}

TEST_F(AutoVolumeTest, SplitSongsStayInOnePiece) {
  append(add_video("a", 60 * S));
  const std::string m = song(60 * S);
  const std::string right = ok({{"cmd", "clip.split"}, {"clipId", m}, {"atFl", 25 * S}})["rightId"];
  ok({{"cmd", "clip.set_fade"}, {"clipIds", {m, right}}, {"inFl", 0}, {"outFl", 0}});
  ok(apply_command("voice", {{10 * S, 24 * S + S / 2}}));  // comes up across the cut
  EXPECT_EQ(clip(m).audio.fade_out_fl, 0);
  EXPECT_EQ(clip(right).audio.fade_in_fl, 0);
  EXPECT_GT(clip(m).audio.fade_in_fl, 0);
  EXPECT_GT(clip(right).audio.fade_out_fl, 0);
  EXPECT_NEAR(gain(m, 25 * S), 0.6, 1e-6);
  EXPECT_NEAR(gain(right, 25 * S), 0.6, 1e-6);
  EXPECT_EQ(gain(right, 26 * S), 1.0);
  // Each half keeps the points set on it.
  ok({{"cmd", "clip.volume_kf.add"}, {"clipId", m}, {"timelineFl", 5 * S}, {"gain", 0.5}});
  ok({{"cmd", "clip.volume_kf.add"}, {"clipId", right}, {"timelineFl", 40 * S}, {"gain", 0.7}});
  Json c = apply_command("voice", {{10 * S, 24 * S + S / 2}});
  c["userPoints"] = "keep";
  EXPECT_EQ(ok(c)["keptUserPoints"], 2);
  EXPECT_EQ(clip(m).audio.curve->points, clip(right).audio.curve->points);
  std::set<std::string> ids;
  for (const auto& p : clip(m).audio.curve->points) EXPECT_TRUE(ids.insert(p.id).second);
}

TEST_F(AutoVolumeTest, StaleWhenSomethingMoved) {
  append(add_video("a", 60 * S));
  const std::string b = append(add_video("b", 20 * S)), m = song(40 * S);
  ok(apply_command("voice", {{10 * S, 20 * S}}));
  const auto stale = [&] { return volumes()[0]["stale"].get<bool>(); };
  EXPECT_FALSE(stale());
  // Shorter or in two pieces is still right.
  ok({{"cmd", "clip.split"}, {"clipId", m}, {"atFl", 12 * S}});
  for (const Json& v : volumes()) EXPECT_EQ(v["stale"], false);
  undo();
  ok({{"cmd", "clip.trim"}, {"clipId", m}, {"edge", "start"}, {"deltaFl", 2 * S}});
  EXPECT_FALSE(stale());
  ok({{"cmd", "clip.trim"}, {"clipId", m}, {"edge", "end"}, {"deltaFl", -2 * S}});
  EXPECT_FALSE(stale());
  ok({{"cmd", "music.replace"}, {"clipId", m}, {"mediaId", add_audio("other", 90 * S)}});
  EXPECT_FALSE(stale());
  for (const Json& edit : {Json{{"cmd", "clip.move"}, {"clipId", m}, {"atFl", 7 * S}},
                           Json{{"cmd", "clip.set_speed"}, {"clipIds", {m}}, {"num", 11}, {"den", 10}},
                           Json{{"cmd", "music.fit_end"}, {"clipId", m}},
                           Json{{"cmd", "clip.set_muted"}, {"clipIds", {b}}, {"muted", true}}}) {
    ok(edit);
    EXPECT_TRUE(stale()) << edit.dump();
    undo();
    EXPECT_FALSE(stale());
  }
}

TEST_F(AutoVolumeTest, HighlightProjectsAreUpToDate) {
  append(add_video("a", 60 * S));
  const std::string m = song(60 * S);
  ok(apply_command("voice", {{20 * S, 30 * S}}));
  Json project;
  ASSERT_TRUE(session_.query("project", &project, &code_, &error_));
  Session other(make_empty_document("p2", "x"), 7);
  ASSERT_EQ(other.execute({{"cmd", "project.import_range"}, {"document", project}, {"startFl", 15 * S}, {"endFl", 35 * S}}).code, AC_OK);
  Json v;
  ASSERT_TRUE(other.query("music_volume", &v, &code_, &error_));
  ASSERT_EQ(v["clips"].size(), 1u);
  EXPECT_EQ(v["clips"][0]["stale"], false);
  const auto d = other.snapshot();
  const Clip* c = d->clip(v["clips"][0]["clipId"]);
  EXPECT_NEAR(curve_at(c->audio.curve->points, source_position(*c, 5 * S)), 0.2, 1e-9);
  EXPECT_NEAR(curve_at(c->audio.curve->points, source_position(*c, 4 * S)), 1.0, 1e-9);
  (void)m;
}

TEST_F(AutoVolumeTest, ReplacementMusicOnlyWhenNamed) {
  const std::string a = append(add_video("a", 60 * S));
  const std::string m = add_audio("song", 60 * S);
  const Json r = ok({{"cmd", "regions.add"}, {"purpose", "music"}, {"regions", {{{"clipId", a}, {"startFl", 10 * S}, {"endFl", 20 * S}}}}});
  const std::string id = ok({{"cmd", "regions.set_music"}, {"clipId", a}, {"regionId", r["regions"][0]["regionId"]}, {"mediaId", m}})["musicClipId"];
  fails(apply_command("voice", {}), AC_ERR_INVALID_STATE, "no_music");
  song(60 * S, 0, "other");
  EXPECT_EQ(ok(apply_command("voice", {}))["skipped"], 1);
  Json c = apply_command("voice", {});
  c["clipIds"] = {id};
  EXPECT_EQ(ok(c)["count"], 1);
}

// The app asks after every edit.
TEST_F(AutoVolumeTest, QueryIsFastInALargeProject) {
  const std::string v = add_video("a", 3600 * S);
  append(v);
  std::vector<SourceRange> speech;
  for (int i = 1; i < 400; ++i) {
    ok({{"cmd", "clip.split"}, {"clipId", main_order().back()}, {"atFl", i * 9 * S}});
    if (i % 2 == 0) speech.push_back({i * 9 * S, i * 9 * S + 5 * S});
  }
  ok({{"cmd", "scene.set_kind"}, {"startFl", 0}, {"endFl", 100 * S}, {"kind", "teaser"}});
  Json ids = Json::array();
  for (int i = 0; i < 20; ++i) ids.push_back(add_audio("s" + std::to_string(i), 180 * S));
  ok({{"cmd", "music.add"}, {"mediaIds", ids}, {"atFl", 0}});
  const Json cmd = apply_command("scenes", speech);
  auto t0 = std::chrono::steady_clock::now();
  const Json r = ok(cmd);
  const double apply_ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
  t0 = std::chrono::steady_clock::now();
  constexpr int kTimes = 20;
  for (int i = 0; i < kTimes; ++i) EXPECT_EQ(volumes().size(), 20u);
  const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count() / kTimes;
  std::printf("[ info ] 400 video clips, 20 songs, %d points: apply %.2f ms, music_volume %.3f ms\n", r["points"].get<int>(), apply_ms, ms);
  EXPECT_LT(ms, 50);
}
