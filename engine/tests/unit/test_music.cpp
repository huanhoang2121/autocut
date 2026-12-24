// F-018 roles and music commands, F-020 voice.add.
#include <gtest/gtest.h>

#include <set>

#include "model/music.h"
#include "model_test_util.h"

namespace ac::model {
namespace {

using testing::F30;
using testing::S;

class Music : public testing::ModelTest {
 protected:
  Json add(const std::vector<std::string>& media, int64_t at) {
    return ok({{"cmd", "music.add"}, {"mediaIds", media}, {"atFl", at}});
  }
  std::string role(const std::string& id) const { return clip_role(clip(id)); }
  void set_role(const std::string& id, const char* r) { ok({{"cmd", "clip.set_role"}, {"clipIds", {id}}, {"role", r}}); }
  static Json recording(int64_t dur) {
    return {{"path", "recordings/r_1.wav"}, {"absolute", "D:/p/recordings/r_1.wav"}, {"probe", testing::audio_probe("rec", dur)}};
  }
};

// --- Roles --------------------------------------------------------------------

TEST_F(Music, SetRole) {
  const std::string v = append(add_video("v", 60 * S));
  const std::string a = insert(add_audio("a", 20 * S), 0, "audio");
  EXPECT_EQ(role(a), "other");
  EXPECT_FALSE(to_json(clip(a)).contains("role"));
  const Json r = ok({{"cmd", "clip.set_role"}, {"clipIds", {v, a}}, {"role", "music"}});
  EXPECT_EQ(r["count"], 1);
  EXPECT_EQ(r["skipped"], 1);
  EXPECT_EQ(to_json(clip(a))["role"], "music");
  EXPECT_FALSE(to_json(clip(v)).contains("role"));
  set_role(a, "voice");
  EXPECT_EQ(role(a), "voice");
  set_role(a, "other");
  EXPECT_FALSE(to_json(clip(a)).contains("role"));
  session_.undo(nullptr);
  EXPECT_EQ(role(a), "voice");
  fails({{"cmd", "clip.set_role"}, {"clipIds", {a}}, {"role", "noise"}}, AC_ERR_INVALID_ARGUMENT, "bad_role");
  fails({{"cmd", "clip.set_role"}, {"clipIds", {v}}, {"role", "music"}}, AC_ERR_INVALID_ARGUMENT, "not_audio");
  fails({{"cmd", "clip.set_role"}, {"clipIds", {"c_none"}}, {"role", "music"}}, AC_ERR_NOT_FOUND, "clip_not_found");
}

TEST_F(Music, CopiesKeepTheRole) {
  append(add_video("v", 60 * S));
  const std::string a = insert(add_audio("a", 20 * S), 0, "audio");
  set_role(a, "music");
  const Json split = ok({{"cmd", "clip.split"}, {"clipId", a}, {"atFl", 8 * S}});
  ASSERT_EQ(split["created"].size(), 1u);
  EXPECT_EQ(role(split["created"][0]), "music");
  EXPECT_EQ(role(a), "music");
  const Json dup = ok({{"cmd", "clip.duplicate"}, {"clipId", a}});
  ASSERT_EQ(dup["created"].size(), 1u);
  EXPECT_EQ(role(dup["created"][0]), "music");
  // Through JSON, as in the project file.
  const Document back = document_from_json(to_json(*doc()));
  EXPECT_EQ(clip_role(*back.clip(a)), "music");
  Session other(make_empty_document("p_new", "New"), 7);
  const ExecResult r = other.execute(
      {{"cmd", "project.import_range"}, {"document", to_json(*doc())}, {"startFl", 2 * S}, {"endFl", 6 * S}});
  ASSERT_EQ(r.code, AC_OK) << r.error;
  int music = 0;
  for (const auto& t : other.snapshot()->tracks)
    for (const auto& c : t->items) music += is_music(*c);
  EXPECT_GE(music, 1);
}

TEST_F(Music, DetachedSoundIsOtherAndScanSkipsMusicOnly) {
  const std::string v = append(add_video("v", 60 * S));
  const Json det = ok({{"cmd", "clip.detach_audio"}, {"clipId", v}});
  const auto d = doc();
  std::string sound;
  for (const auto& t : d->tracks)
    if (t->type == TrackType::Audio)
      for (const auto& c : t->items) sound = c->id;
  ASSERT_FALSE(sound.empty()) << det.dump();
  EXPECT_EQ(role(sound), "other");
  const std::string m = add({add_audio("m", 10 * S)}, 0)["clipIds"][0];
  const std::string voice = insert(add_audio("x", 10 * S), 0, "audio");
  set_role(voice, "voice");
  std::set<std::string> scanned;
  for (const auto& t : doc()->tracks)
    for (const auto& c : t->items)
      if (scanned_by_default(*t, *c)) scanned.insert(c->id);
  EXPECT_EQ(scanned, (std::set<std::string>{v, sound, voice}));
  EXPECT_EQ(scanned.count(m), 0u);
}

// --- music.add ------------------------------------------------------------------

TEST_F(Music, AddOneSongTrimsToTheVideo) {
  append(add_video("v", 95 * S));
  const std::string m = add_audio("m", 200 * S);
  const Json r = add({m}, 0);
  ASSERT_EQ(r["clipIds"].size(), 1u);
  const std::string id = r["clipIds"][0];
  EXPECT_EQ(r["trimmed"], 1);
  EXPECT_EQ(r["skipped"], 0);
  EXPECT_EQ(r["trackId"], track_of(id));
  const Clip c = clip(id);
  EXPECT_EQ(c.start_fl, 0);
  EXPECT_EQ(c.end_fl(), 95 * S);
  EXPECT_EQ(c.src_in_fl, 0);
  EXPECT_DOUBLE_EQ(c.audio.volume, 1.0);
  EXPECT_EQ(c.audio.fade_in_fl, S * 6 / 10);
  EXPECT_EQ(c.audio.fade_out_fl, S * 35 / 10);
  EXPECT_EQ(role(id), "music");
  session_.undo(nullptr);
  EXPECT_EQ(doc()->clip(id), nullptr);
}

TEST_F(Music, AddSeveralSongsInARow) {
  append(add_video("v", 100 * S));
  const std::string a = add_audio("a", 40 * S), b = add_audio("b", 50 * S), c = add_audio("c", 30 * S), d = add_audio("d", 30 * S);
  const Json r = add({a, b, c, d}, 5 * S);
  ASSERT_EQ(r["clipIds"].size(), 3u);
  EXPECT_EQ(r["skipped"], 1);
  EXPECT_EQ(r["trimmed"], 1);
  int64_t at = 5 * S;
  for (const auto& id : r["clipIds"]) {
    EXPECT_EQ(clip(id).start_fl, at);
    EXPECT_EQ(track_of(id), r["trackId"]);
    at = clip(id).end_fl();
  }
  EXPECT_EQ(at, 100 * S);
  EXPECT_EQ(clip(r["clipIds"][0]).audio.fade_out_fl, S);
  EXPECT_EQ(clip(r["clipIds"][2]).audio.fade_out_fl, S * 35 / 10);
  session_.undo(nullptr);  // the whole chain is one step
  for (const auto& id : r["clipIds"]) EXPECT_EQ(doc()->clip(id), nullptr);
}

TEST_F(Music, AddTakesAFreeTrackAndKeepsWholeSongsPastTheVideo) {
  const std::string m = add_audio("m", 30 * S);
  const Json empty = add({m}, 0);  // no video yet
  EXPECT_EQ(clip(empty["clipIds"][0]).duration_fl(), 30 * S);
  EXPECT_EQ(clip(empty["clipIds"][0]).audio.fade_out_fl, S);
  append(add_video("v", 20 * S));
  const Json over = add({m}, 0);
  EXPECT_NE(over["trackId"], empty["trackId"]);
  const Json past = add({m, m}, 20 * S);
  EXPECT_EQ(past["skipped"], 0);
  EXPECT_EQ(past["trimmed"], 0);
  ASSERT_EQ(past["clipIds"].size(), 2u);
  EXPECT_EQ(clip(past["clipIds"][1]).end_fl(), 80 * S);
}

TEST_F(Music, AddErrorsChangeNothing) {
  append(add_video("v", 20 * S));
  const std::string m = add_audio("m", 30 * S), silent = add_video("s", 5 * S, false);
  const auto before = doc();
  fails({{"cmd", "music.add"}, {"mediaIds", {m, "m_none"}}, {"atFl", 0}}, AC_ERR_NOT_FOUND, "media_not_found");
  fails({{"cmd", "music.add"}, {"mediaIds", {m, silent}}, {"atFl", 0}}, AC_ERR_INVALID_ARGUMENT, "no_audio");
  fails({{"cmd", "music.add"}, {"mediaIds", Json::array()}, {"atFl", 0}}, AC_ERR_INVALID_ARGUMENT, "bad_command");
  EXPECT_EQ(to_json(*doc()), to_json(*before));
  for (int i = 0; i < 200; ++i) {
    const ExecResult r = session_.execute({{"cmd", "music.add"}, {"mediaIds", {m}}, {"atFl", 0}});
    if (r.code == AC_OK) continue;
    EXPECT_EQ(r.error.rfind("track_limit:", 0), 0u) << r.error;
    return;
  }
  FAIL() << "no track limit";
}

// --- music.fit_end, music.replace ---------------------------------------------------

TEST_F(Music, FitEndLongerAndShorter) {
  const std::string v = append(add_video("v", 60 * S));
  const std::string a = add({add_audio("a", 100 * S)}, 0)["clipIds"][0];
  append(add_video("w", 20 * S));
  Json r = ok({{"cmd", "music.fit_end"}});
  EXPECT_EQ(r["clipId"], a);
  EXPECT_EQ(r["durationFl"], 80 * S);
  EXPECT_EQ(r["missingFl"], 0);
  EXPECT_EQ(clip(a).audio.fade_out_fl, S * 35 / 10);
  ok({{"cmd", "clip.trim"}, {"clipId", v}, {"edge", "end"}, {"deltaFl", -40 * S}});
  r = ok({{"cmd", "music.fit_end"}, {"clipId", a}});
  EXPECT_EQ(clip(a).end_fl(), 40 * S);
  session_.undo(nullptr);
  EXPECT_EQ(clip(a).end_fl(), 80 * S);
}

TEST_F(Music, FitEndRunsOutOfSongOrMeetsAClip) {
  append(add_video("v", 60 * S));
  const std::string m = add_audio("a", 25 * S);
  const std::string a = add({m}, 0)["clipIds"][0];
  ok({{"cmd", "clip.trim"}, {"clipId", a}, {"edge", "end"}, {"deltaFl", -15 * S}});
  Json r = ok({{"cmd", "music.fit_end"}, {"clipId", a}});
  EXPECT_EQ(r["durationFl"], 25 * S);
  EXPECT_EQ(r["missingFl"], 35 * S);
  EXPECT_EQ(clip(a).audio.fade_out_fl, S);
  ok({{"cmd", "clip.trim"}, {"clipId", a}, {"edge", "end"}, {"deltaFl", -15 * S}});
  const std::string b = add({m}, 20 * S)["clipIds"][0];
  ASSERT_EQ(track_of(a), track_of(b));
  r = ok({{"cmd", "music.fit_end"}, {"clipId", a}});
  EXPECT_EQ(clip(a).end_fl(), 20 * S);
  EXPECT_EQ(clip(b).start_fl, 20 * S);
  EXPECT_EQ(r["missingFl"], 40 * S);
}

TEST_F(Music, FitEndErrors) {
  const std::string a = insert(add_audio("a", 25 * S), 0, "audio");
  fails({{"cmd", "music.fit_end"}}, AC_ERR_INVALID_STATE, "no_main_clip");
  append(add_video("v", 60 * S));
  fails({{"cmd", "music.fit_end"}}, AC_ERR_INVALID_STATE, "no_music");
  fails({{"cmd", "music.fit_end"}, {"clipId", a}}, AC_ERR_INVALID_ARGUMENT, "no_music");
  const std::string past = add({add_audio("b", 5 * S)}, 70 * S)["clipIds"][0];
  fails({{"cmd", "music.fit_end"}, {"clipId", past}}, AC_ERR_INVALID_ARGUMENT, "clip_too_short");
}

TEST_F(Music, Replace) {
  append(add_video("v", 60 * S));
  const std::string a = add({add_audio("a", 100 * S)}, 10 * S)["clipIds"][0];
  ok({{"cmd", "clip.set_fade"}, {"clipIds", {a}}, {"inFl", 2 * S}});
  ok({{"cmd", "clip.set_speed"}, {"clipIds", {a}}, {"num", 2}, {"den", 1}});
  const int64_t old = clip(a).duration_fl();
  Json r = ok({{"cmd", "music.replace"}, {"clipId", a}, {"mediaId", add_audio("long", 300 * S)}});
  EXPECT_EQ(r["clipId"], a);
  EXPECT_EQ(r["durationFl"], old);
  EXPECT_EQ(clip(a).start_fl, 10 * S);
  EXPECT_EQ(clip(a).src_in_fl, 0);
  EXPECT_TRUE(clip(a).speed.num == clip(a).speed.den);
  EXPECT_EQ(clip(a).audio.fade_in_fl, 2 * S);
  EXPECT_EQ(role(a), "music");
  r = ok({{"cmd", "music.replace"}, {"clipId", a}, {"mediaId", add_audio("short", 7 * S)}});
  EXPECT_EQ(r["durationFl"], 7 * S);
  EXPECT_EQ(clip(a).audio.fade_out_fl, S);
  session_.undo(nullptr);
  EXPECT_EQ(clip(a).duration_fl(), old);
  const std::string x = insert(add_audio("x", 5 * S), 0, "audio");
  fails({{"cmd", "music.replace"}, {"clipId", x}, {"mediaId", clip(a).media_id}}, AC_ERR_INVALID_ARGUMENT, "no_music");
  fails({{"cmd", "music.replace"}, {"clipId", a}, {"mediaId", "m_none"}}, AC_ERR_NOT_FOUND, "media_not_found");
  fails({{"cmd", "music.replace"}, {"clipId", a}, {"mediaId", add_video("s", 5 * S, false)}}, AC_ERR_INVALID_ARGUMENT, "no_audio");
}

// --- voice.add ------------------------------------------------------------------------

TEST_F(Music, VoiceAdd) {
  append(add_video("v", 60 * S));
  const Json cmd{{"cmd", "voice.add"}, {"recordingId", "r_1"}, {"atFl", 4 * S}, {"name", "Take 1"}, {"recording", recording(6 * S)}};
  const Json r = ok(cmd);
  const std::string id = r["clipId"];
  EXPECT_EQ(role(id), "voice");
  EXPECT_EQ(clip(id).start_fl, 4 * S);
  EXPECT_EQ(clip(id).duration_fl(), 6 * S);
  EXPECT_DOUBLE_EQ(clip(id).audio.volume, 1.0);
  EXPECT_EQ(clip(id).audio.fade_in_fl, 0);
  EXPECT_EQ(clip(id).audio.fade_out_fl, 0);
  EXPECT_EQ(clip(id).media_id, r["mediaId"]);
  EXPECT_EQ(track_of(id), r["trackId"]);
  EXPECT_EQ(to_json(clip(id))["name"], "Take 1");
  const Json again = ok(cmd);  // same media, another track
  EXPECT_EQ(again["mediaId"], r["mediaId"]);
  EXPECT_NE(again["trackId"], r["trackId"]);
  session_.undo(nullptr);
  session_.undo(nullptr);  // media and clip go together
  EXPECT_EQ(doc()->media.size(), 1u);
  fails({{"cmd", "voice.add"}, {"recordingId", "r_2"}, {"atFl", 0}}, AC_ERR_NOT_FOUND, "recording_not_found");
}

}  // namespace
}  // namespace ac::model
