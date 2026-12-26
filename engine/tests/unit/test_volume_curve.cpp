// Volume keyframes of a clip (F-071, m3-music-auto-volume.md section 1).
#include <cmath>

#include "model/subclips.h"
#include "model/volume_curve.h"
#include "model_test_util.h"

using namespace ac::model;
using namespace ac::model::testing;

namespace {

class VolumeCurveTest : public ModelTest {
 protected:
  std::string song(int64_t len = 60 * S, int64_t at = 0, const std::string& name = "song") {
    return ok({{"cmd", "music.add"}, {"mediaIds", {add_audio(name, len)}}, {"atFl", at}})["clipIds"][0];
  }
  void undo() { EXPECT_EQ(session_.undo(&error_), AC_OK) << error_; }
  ac_result code_ = AC_OK;
  std::string error_;
};

uint64_t fnv(const std::string& s) {
  uint64_t h = 1469598103934665603ull;
  for (const unsigned char c : s) h = (h ^ c) * 1099511628211ull;
  return h;
}

}  // namespace

// A project that does not use the feature is saved byte for byte as before 0.14.
TEST_F(VolumeCurveTest, ProjectsWithoutItAreSavedAsBefore) {
  const std::string v = append(add_video("v", 20 * S));
  append(add_image("i"));
  ok({{"cmd", "clip.split"}, {"clipId", v}, {"atFl", 8 * S}});
  ok({{"cmd", "clip.set_speed"}, {"clipIds", {v}}, {"num", 3}, {"den", 2}});
  const std::string m = song();
  ok({{"cmd", "clip.split"}, {"clipId", m}, {"atFl", 5 * S}});
  ok({{"cmd", "clip.set_volume"}, {"clipIds", {m}}, {"volume", 0.4}});
  ok({{"cmd", "music.set_loop"}, {"clipId", m}, {"loop", true}});
  ok({{"cmd", "clip.detach_audio"}, {"clipId", v}});
  ok({{"cmd", "regions.add"}, {"clipId", m}, {"purpose", "music"}, {"startFl", S}, {"endFl", 2 * S}});
  const std::string text = to_json(*doc()).dump();
  EXPECT_EQ(fnv(text), 12263906489689422651ull) << text;
}

TEST_F(VolumeCurveTest, AddTakesTheValueOfTheCurveAndMergesNearPoints) {
  const std::string m = song();
  const Json a = ok({{"cmd", "clip.volume_kf.add"}, {"clipId", m}, {"timelineFl", 10 * S}});
  EXPECT_EQ(a["pointId"], "k1");
  EXPECT_EQ(a["gain"], 1.0);
  ok({{"cmd", "clip.volume_kf.add"}, {"clipId", m}, {"timelineFl", 20 * S}, {"gain", 0.2}});
  const Json mid = ok({{"cmd", "clip.volume_kf.add"}, {"clipId", m}, {"timelineFl", 15 * S}});
  EXPECT_NEAR(mid["gain"].get<double>(), 0.6, 1e-12);  // smoothstep, half way
  // One frame away: the same point.
  const Json near = ok({{"cmd", "clip.volume_kf.add"}, {"clipId", m}, {"timelineFl", 20 * S + F30}, {"gain", 0.5}, {"curve", "linear"}});
  EXPECT_EQ(near["pointId"], "k2");
  EXPECT_EQ(near["timelineFl"], 20 * S);
  EXPECT_EQ(clip(m).audio.curve->points.size(), 3u);
  EXPECT_TRUE(clip(m).audio.curve->points[2].linear);
  // Outside the clip: its end.
  EXPECT_EQ(ok({{"cmd", "clip.volume_kf.add"}, {"clipId", m}, {"timelineFl", 900 * S}})["timelineFl"], clip(m).end_fl());

  Json view;
  ASSERT_TRUE(session_.query("object:" + m, &view, &code_, &error_));
  EXPECT_EQ(view["audio"]["volumeKeyframes"]["points"][0]["timelineFl"], 10 * S);
  EXPECT_EQ(view["audio"]["volumeKeyframes"]["points"][0]["inside"], true);
  // Read back from the JSON the app gets.
  EXPECT_EQ(clip_from_json(view).audio.curve, clip(m).audio.curve);
}

TEST_F(VolumeCurveTest, UpdateStaysBetweenItsNeighboursAndIsOneUndoStep) {
  const std::string m = song();
  for (const int t : {5, 10, 15}) ok({{"cmd", "clip.volume_kf.add"}, {"clipId", m}, {"timelineFl", t * S}, {"gain", 0.5}});
  const auto move = [&](int64_t t) {
    return ok({{"cmd", "clip.volume_kf.update"}, {"clipId", m}, {"pointId", "k2"}, {"timelineFl", t}})["timelineFl"].get<int64_t>();
  };
  ASSERT_EQ(session_.begin_transaction("drag", true, &error_), AC_OK);
  EXPECT_EQ(move(99 * S), 15 * S - F30);
  EXPECT_EQ(move(0), 5 * S + F30);
  EXPECT_EQ(move(8 * S), 8 * S);
  ASSERT_EQ(session_.commit_transaction(&error_), AC_OK);
  undo();
  EXPECT_EQ(clip(m).audio.curve->points[1].src_fl, 10 * S);
  // The first and last one stay in the clip.
  EXPECT_EQ(ok({{"cmd", "clip.volume_kf.update"}, {"clipId", m}, {"pointId", "k1"}, {"timelineFl", -S}})["timelineFl"], 0);
}

TEST_F(VolumeCurveTest, ErrorsDeleteClearAndSwitch) {
  const std::string m = song(), image = append(add_image("i")), mute = append(add_video("mute", 5 * S, false));
  const Json add{{"cmd", "clip.volume_kf.add"}, {"clipId", m}, {"timelineFl", S}, {"gain", 0.5}};
  for (const std::string& id : {image, mute})
    fails({{"cmd", "clip.volume_kf.add"}, {"clipId", id}, {"timelineFl", S}}, AC_ERR_INVALID_ARGUMENT, "no_audio");
  for (const Json& g : {Json(2.01), Json(-0.1), Json("1")}) {
    Json c = add;
    c["gain"] = g;
    fails(c, AC_ERR_INVALID_ARGUMENT, "bad_gain");
  }
  fails({{"cmd", "clip.volume_kf.clear"}, {"clipIds", {m}}}, AC_ERR_INVALID_STATE, "no_keyframes");
  fails({{"cmd", "clip.volume_kf.set_enabled"}, {"clipIds", {m}}, {"enabled", false}}, AC_ERR_INVALID_STATE, "no_keyframes");
  fails({{"cmd", "clip.volume_kf.update"}, {"clipId", m}, {"pointId", "k1"}, {"gain", 1}}, AC_ERR_NOT_FOUND, "point_not_found");
  ok(add);
  fails({{"cmd", "clip.volume_kf.delete"}, {"clipId", m}, {"pointIds", {"k1", "k9"}}}, AC_ERR_NOT_FOUND, "point_not_found");
  EXPECT_EQ(ok({{"cmd", "clip.volume_kf.set_enabled"}, {"clipIds", {m, image}}, {"enabled", false}})["skipped"], 1);
  EXPECT_FALSE(clip(m).audio.curve->enabled);
  ok({{"cmd", "clip.volume_kf.delete"}, {"clipId", m}, {"pointIds", {"k1"}}});
  EXPECT_FALSE(clip(m).audio.curve.has_value());
  ok(add);
  ok({{"cmd", "clip.volume_kf.clear"}, {"clipIds", {m}}});
  EXPECT_FALSE(to_json(clip(m))["audio"].contains("volumeKeyframes"));
}

// Splitting, trimming, making longer and looping never change what is heard.
TEST_F(VolumeCurveTest, EditsOfTheClipKeepTheCurve) {
  append(add_video("v", 100 * S));
  const std::string m = song();
  ok({{"cmd", "clip.set_speed"}, {"clipIds", {m}}, {"num", 5}, {"den", 4}});
  ok({{"cmd", "clip.volume_kf.add"}, {"clipId", m}, {"timelineFl", 10 * S}, {"gain", 1}});
  ok({{"cmd", "clip.volume_kf.add"}, {"clipId", m}, {"timelineFl", 20 * S}, {"gain", 0.1}});
  const Clip before = clip(m);
  const auto gain = [&](const std::string& id, int64_t t) {
    return curve_at(clip(id).audio.curve->points, source_position(clip(id), t));
  };
  const auto same = [&](const std::string& id, int64_t t) {
    EXPECT_NEAR(gain(id, t), curve_at(before.audio.curve->points, source_position(before, t)), 1e-8) << t / S;
  };
  const std::string right = ok({{"cmd", "clip.split"}, {"clipId", m}, {"atFl", 15 * S}})["rightId"];
  for (const int t : {0, 9, 12, 14}) same(m, t * S);
  for (const int t : {15, 17, 19, 30}) same(right, t * S);
  EXPECT_EQ(clip(right).audio.curve->points.size(), 2u);
  ok({{"cmd", "clip.trim"}, {"clipId", right}, {"edge", "start"}, {"deltaFl", 2 * S}});
  for (const int t : {18, 19, 30}) same(right, t * S);
  Json view;
  ASSERT_TRUE(session_.query("object:" + right, &view, &code_, &error_));
  EXPECT_EQ(view["audio"]["volumeKeyframes"]["points"][0]["inside"], false);
  EXPECT_EQ(view["audio"]["volumeKeyframes"]["points"][1]["inside"], true);
}

TEST_F(VolumeCurveTest, LoopAndAnotherSong) {
  append(add_video("v", 100 * S));
  const std::string m = song(20 * S);
  ok({{"cmd", "music.set_loop"}, {"clipId", m}, {"loop", true}});
  ok({{"cmd", "clip.volume_kf.add"}, {"clipId", m}, {"timelineFl", 50 * S}, {"gain", 0.3}});
  // Start in the third lap, then without the loop: the point moves along.
  ok({{"cmd", "clip.trim"}, {"clipId", m}, {"edge", "start"}, {"deltaFl", 45 * S}});
  const int64_t at = clip(m).audio.curve->points[0].src_fl - clip(m).src_in_fl;
  ok({{"cmd", "music.set_loop"}, {"clipId", m}, {"loop", false}});
  EXPECT_LT(clip(m).src_in_fl, 20 * S);
  EXPECT_EQ(clip(m).audio.curve->points[0].src_fl - clip(m).src_in_fl, at);
  // Another song: the same moment of the video.
  ok({{"cmd", "clip.set_speed"}, {"clipIds", {m}}, {"num", 3}, {"den", 2}});
  const int64_t t = timeline_position(clip(m), clip(m).audio.curve->points[0].src_fl);
  ok({{"cmd", "music.replace"}, {"clipId", m}, {"mediaId", add_audio("other", 90 * S)}});
  EXPECT_NEAR(static_cast<double>(timeline_position(clip(m), clip(m).audio.curve->points[0].src_fl)), static_cast<double>(t), 2);
}

TEST_F(VolumeCurveTest, DetachedSoundTakesThePointsAndHashesCountThem) {
  const std::string v = append(add_video("v", 20 * S));
  const std::string plain = content_hash(*doc(), 0, 10 * S);
  ok({{"cmd", "clip.volume_kf.add"}, {"clipId", v}, {"timelineFl", 5 * S}, {"gain", 0.5}});
  const std::string with = content_hash(*doc(), 0, 10 * S);
  EXPECT_NE(with, plain);
  ok({{"cmd", "clip.split"}, {"clipId", v}, {"atFl", 4 * S}});
  EXPECT_EQ(content_hash(*doc(), 0, 10 * S), with);  // nothing sounds different
  undo();
  ok({{"cmd", "clip.volume_kf.set_enabled"}, {"clipIds", {v}}, {"enabled", false}});
  EXPECT_EQ(content_hash(*doc(), 0, 10 * S), plain);
  const std::string a = ok({{"cmd", "clip.detach_audio"}, {"clipId", v}})["clipId"];
  EXPECT_FALSE(clip(v).audio.curve.has_value());
  ASSERT_TRUE(clip(a).audio.curve.has_value());
}

TEST(VolumeCurve, BrokenJsonIsSkipped) {
  EXPECT_FALSE(curve_from_json(Json::parse(R"({"points":[]})")).has_value());
  EXPECT_FALSE(curve_from_json(Json(3)).has_value());
  const auto c = curve_from_json(Json::parse(
      R"({"enabled":true,"points":[{"id":"k1","srcFl":900,"gain":9},{"srcFl":100,"gain":0.5,"curve":"linear","origin":"auto"},
          {"id":"k1","srcFl":500,"gain":1},{"srcFl":"x","gain":1},7,{"id":"k7","srcFl":900,"gain":0}]})"));
  ASSERT_TRUE(c.has_value());
  ASSERT_EQ(c->points.size(), 3u);
  EXPECT_EQ(c->points[0].src_fl, 100);
  EXPECT_FALSE(c->points[0].user);
  EXPECT_EQ(c->points[2].gain, 2.0);
  EXPECT_NE(c->points[1].id, c->points[2].id);
}
