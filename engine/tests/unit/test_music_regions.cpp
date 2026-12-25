// F-055 music regions and their replacement music, F-018 looped songs: commands,
// what follows them, and the sound.
#include <gtest/gtest.h>

#include <algorithm>
#include <cmath>
#include <memory>

#include "audio/loop_reader.h"
#include "audio/mixer.h"
#include "model/captions.h"
#include "model/music.h"
#include "model/mutes.h"
#include "model/subclips.h"
#include "model_test_util.h"

namespace ac::model {
namespace {

using testing::F30;
using testing::S;
constexpr int64_t MS = core::kFlicksPerMillisecond;

class MusicRegions : public testing::ModelTest {
 protected:
  Json query(const char* what) const {
    Json out;
    ac_result code = AC_OK;
    std::string err;
    EXPECT_TRUE(session_.query(what, &out, &code, &err)) << err;
    return out;
  }
  Json region(const std::string& c, int64_t a, int64_t b, Json more = Json::object()) {
    Json j{{"cmd", "regions.add"}, {"purpose", "music"}, {"regions", {{{"clipId", c}, {"startFl", a}, {"endFl", b}}}}};
    j.update(more);
    return ok(j);
  }
  Json word(const std::string& c, int64_t a, int64_t b, Json more = Json::object()) {
    more["purpose"] = "word";
    return region(c, a, b, more);
  }
  std::vector<MuteRegion> regions(const std::string& c) const { return mutes_of(clip(c)); }
  Json on(const char* cmd, const std::string& c, const std::string& r, Json more = Json::object()) {
    Json j{{"cmd", cmd}, {"clipId", c}, {"regionId", r}};
    j.update(more);
    return j;
  }
  std::string song(const std::string& id, int64_t start, int64_t end) {  // music.add without a video end
    const Json r = ok({{"cmd", "music.add"}, {"mediaIds", {id}}, {"atFl", start}});
    const std::string c = r["clipIds"][0];
    const int64_t over = clip(c).end_fl() - end;
    if (over > 0) ok({{"cmd", "clip.trim"}, {"clipId", c}, {"edge", "end"}, {"deltaFl", -over}});
    return c;
  }
  Json loop(const std::string& c, bool on) { return ok({{"cmd", "music.set_loop"}, {"clipId", c}, {"loop", on}}); }
  Json speed(const std::string& c, int num, int den) {
    return ok({{"cmd", "clip.set_speed"}, {"clipIds", {c}}, {"num", num}, {"den", den}});
  }
};

// --- Regions ---------------------------------------------------------------------------

TEST_F(MusicRegions, DefaultsAndLimits) {
  const std::string v = append(add_video("v", 60 * S));
  const Json r = region(v, 5 * S, 8 * S);
  EXPECT_EQ(r["count"], 1);
  EXPECT_EQ(r["widened"], 0);
  EXPECT_EQ(r["merged"], 0);
  MuteRegion m = regions(v).at(0);
  EXPECT_TRUE(m.music);
  EXPECT_EQ(m.mode, MuteMode::Mute);
  EXPECT_EQ(m.percent, 10.0);
  EXPECT_EQ(m.scope, "all");
  EXPECT_EQ(m.fade_fl, 300 * MS);
  EXPECT_EQ(m.start_fl, 5 * S);
  EXPECT_EQ(m.end_fl, 8 * S);
  const Json stored = to_json(clip(v))["muteRegions"][0];
  EXPECT_EQ(stored["purpose"], "music");
  EXPECT_EQ(stored["fadeFl"], 300 * MS);
  EXPECT_FALSE(stored.contains("musicClipId"));
  const std::string id = m.id;
  const auto set = [&](Json style) {
    ok(on("regions.update", v, id, std::move(style)));
    m = regions(v).at(0);
  };
  set({{"mode", "reduce"}, {"percent", 13}, {"fadeFl", 320 * MS}, {"scope", "voice"}});
  EXPECT_EQ(m.mode, MuteMode::Reduce);
  EXPECT_EQ(m.percent, 15.0);
  EXPECT_EQ(m.fade_fl, 300 * MS);
  EXPECT_EQ(m.scope, "all");
  set({{"percent", 80}, {"fadeFl", 9 * S}});
  EXPECT_EQ(m.percent, 50.0);
  EXPECT_EQ(m.fade_fl, 2 * S);
  set({{"fadeFl", 0}});
  EXPECT_EQ(m.fade_fl, 0);
  fails(on("regions.update", v, id, {{"mode", "sound"}}), AC_ERR_INVALID_ARGUMENT, "bad_mode");
  fails({{"cmd", "regions.add"}, {"clipId", v}, {"startFl", 0}, {"endFl", S}, {"purpose", "music"}, {"mode", "sound"}},
        AC_ERR_INVALID_ARGUMENT, "bad_mode");
  fails({{"cmd", "regions.add"}, {"clipId", v}, {"startFl", 0}, {"endFl", S}, {"purpose", "song"}}, AC_ERR_INVALID_ARGUMENT,
        "bad_command");
  const std::string i = append(add_image("i"));
  fails({{"cmd", "regions.add"}, {"clipId", i}, {"startFl", 61 * S}, {"endFl", 62 * S}, {"purpose", "music"}},
        AC_ERR_INVALID_ARGUMENT, "no_audio");
  // Word regions do not know any of this.
  word(v, 20 * S, 21 * S, {{"fadeFl", S}});
  const Json w = to_json(clip(v))["muteRegions"][1];
  EXPECT_FALSE(w.contains("purpose"));
  EXPECT_FALSE(w.contains("fadeFl"));
}

TEST_F(MusicRegions, ShortOnesGrowToHalfASecond) {
  const std::string v = append(add_video("v", 60 * S));
  const auto last = [&](const Json& r) {
    EXPECT_EQ(r["widened"], 1);
    for (const Json& row : query("regions"))
      if (row["id"] == r["regions"][0]["regionId"]) return std::pair{row["startFl"].get<int64_t>(), row["endFl"].get<int64_t>()};
    return std::pair{int64_t{-1}, int64_t{-1}};
  };
  EXPECT_EQ(last(region(v, 5 * S, 52 * S / 10)), (std::pair{485 * S / 100, 535 * S / 100}));
  EXPECT_EQ(last(region(v, 0, S / 10)), (std::pair{int64_t{0}, S / 2}));
  EXPECT_EQ(last(region(v, 599 * S / 10, 61 * S)), (std::pair{595 * S / 10, 60 * S}));
  // Time of the timeline, not of the source.
  const std::string f = append(add_video("f", 60 * S));
  speed(f, 2, 1);
  EXPECT_EQ(last(region(f, 70 * S, 702 * S / 10)), (std::pair{6985 * S / 100, 7035 * S / 100}));
  EXPECT_EQ(regions(f).at(0).end_fl - regions(f).at(0).start_fl, S);
  EXPECT_EQ(region(f, 80 * S, 805 * S / 10)["widened"], 0);
  const std::string tiny = append(add_video("t", 3 * S / 10));
  const int64_t at = clip(tiny).start_fl;
  EXPECT_EQ(last(region(tiny, at + S / 10, at + S / 5)), (std::pair{at, at + 3 * S / 10}));
  EXPECT_EQ(region(tiny, at, at + S)["widened"], 0);  // all of it already
}

TEST_F(MusicRegions, OnlyTheSamePurposeJoins) {
  const std::string v = append(add_video("v", 60 * S));
  region(v, 5 * S, 8 * S, {{"fadeFl", S}});
  word(v, 6 * S, 7 * S, {{"mode", "sound"}});
  EXPECT_EQ(regions(v).size(), 2u);
  const Json r = region(v, 8 * S, 9 * S, {{"mode", "reduce"}, {"percent", 20}});
  EXPECT_EQ(r["merged"], 1);
  ASSERT_EQ(regions(v).size(), 2u);
  const MuteRegion m = regions(v)[0], w = regions(v)[1];
  EXPECT_EQ(m.id, r["regions"][0]["regionId"]);
  EXPECT_EQ(m.start_fl, 5 * S);
  EXPECT_EQ(m.end_fl, 9 * S);
  EXPECT_EQ(m.mode, MuteMode::Reduce);
  EXPECT_EQ(m.fade_fl, 300 * MS);
  EXPECT_FALSE(w.music);
  EXPECT_EQ(w.start_fl, 6 * S);
  // Two in one command that touch are one new region, not a joined old one.
  const Json two = ok({{"cmd", "regions.add"}, {"purpose", "music"},
                       {"regions", {{{"clipId", v}, {"startFl", 20 * S}, {"endFl", 21 * S}},
                                    {{"clipId", v}, {"startFl", 21 * S}, {"endFl", 22 * S}}}}});
  EXPECT_EQ(two["merged"], 0);
  EXPECT_EQ(two["regions"].size(), 1u);
  // Dragged onto the other one.
  const Json u = ok(on("regions.update", v, m.id, {{"startFl", 5 * S}, {"endFl", 20 * S}}));
  EXPECT_EQ(u["merged"], 1);
  EXPECT_EQ(regions(v).size(), 2u);
}

TEST_F(MusicRegions, ChangingThePurpose) {
  const std::string v = append(add_video("v", 60 * S));
  const std::string a = word(v, 5 * S, 51 * S / 10, {{"mode", "sound"}, {"percent", 12}})["regions"][0]["regionId"];
  const std::string b = word(v, 55 * S / 10, 56 * S / 10, {{"mode", "reduce"}, {"percent", 12}})["regions"][0]["regionId"];
  region(v, 30 * S, 31 * S);
  const Json both = Json::array({{{"clipId", v}, {"regionId", a}}, {{"clipId", v}, {"regionId", b}}});
  const Json before = to_json(clip(v));
  Json r = ok({{"cmd", "regions.update"}, {"regions", both}, {"purpose", "music"}});
  EXPECT_EQ(r["count"], 2);
  EXPECT_EQ(r["muted"], 1);
  EXPECT_EQ(r["widened"], 2);
  EXPECT_EQ(r["merged"], 1);  // they touch now
  ASSERT_EQ(regions(v).size(), 2u);
  MuteRegion m = regions(v)[0];
  EXPECT_TRUE(m.music);
  EXPECT_EQ(m.scope, "all");
  EXPECT_EQ(m.fade_fl, 300 * MS);
  EXPECT_EQ(m.mode, MuteMode::Reduce);
  EXPECT_EQ(m.percent, 10.0);
  session_.undo(nullptr);
  EXPECT_EQ(to_json(clip(v)), before);  // one step
  r = ok(on("regions.update", v, a, {{"purpose", "music"}, {"fadeFl", S}}));
  m = regions(v)[0];
  EXPECT_EQ(m.mode, MuteMode::Mute);
  EXPECT_EQ(m.fade_fl, S);
  ok(on("regions.set_music", v, a, {{"mediaId", add_audio("m", 30 * S)}}));
  r = ok(on("regions.update", v, a, {{"purpose", "word"}}));
  EXPECT_EQ(r["muted"], 0);
  const Json back = to_json(clip(v))["muteRegions"][0];
  EXPECT_EQ(back["mode"], "mute");
  EXPECT_EQ(back["scope"], "voice");
  for (const char* key : {"purpose", "fadeFl", "musicClipId"}) EXPECT_FALSE(back.contains(key)) << key;
}

TEST_F(MusicRegions, AllMeansOnePurpose) {
  const std::string v = append(add_video("v", 60 * S));
  word(v, 5 * S, 6 * S);
  word(v, 7 * S, 8 * S);
  region(v, 20 * S, 25 * S);
  EXPECT_EQ(ok({{"cmd", "regions.update"}, {"all", true}, {"mode", "sound"}})["count"], 2);  // no bad_mode
  EXPECT_EQ(ok({{"cmd", "regions.remove"}, {"all", true}})["count"], 2);
  ASSERT_EQ(regions(v).size(), 1u);
  EXPECT_TRUE(regions(v)[0].music);
  EXPECT_EQ(ok({{"cmd", "regions.remove"}, {"all", true}, {"purpose", "music"}})["count"], 1);
  EXPECT_FALSE(to_json(clip(v)).contains("muteRegions"));
}

TEST_F(MusicRegions, CaptionsKeepTheirWords) {
  const std::string v = append(add_video("v", 60 * S));
  const Json words = Json::array({{{"text", "xin"}, {"startFl", 10 * S}, {"endFl", 11 * S}},
                                  {{"text", "chao"}, {"startFl", 11 * S}, {"endFl", 12 * S}}});
  ok({{"cmd", "captions.apply"},
      {"asr", {{"captions", {{{"clipId", v}, {"words", words}}}},
               {"clips", {{{"clipId", v}, {"startFl", 0}, {"durationFl", 60 * S}, {"srcInFl", 0}, {"srcOutFl", 60 * S},
                           {"fromFl", 0}, {"toFl", 60 * S}}}}}}});
  const Clip* cap = nullptr;
  const DocumentPtr d = doc();
  for (const auto& t : d->tracks)
    for (const auto& c : t->items)
      if (c->type == ClipType::Text) cap = c.get();
  ASSERT_NE(cap, nullptr);
  region(v, 9 * S, 13 * S);
  EXPECT_TRUE(censored_text(*doc(), *cap).is_null());
  word(v, 11 * S, 12 * S);
  EXPECT_FALSE(censored_text(*doc(), *cap).is_null());
}

// --- Replacement music -------------------------------------------------------------------

TEST_F(MusicRegions, SetReplaceRealignClear) {
  const std::string v = append(add_video("v", 60 * S));
  const std::string longer = add_audio("long", 100 * S), shorter = add_audio("short", 8 * S);
  const std::string r = region(v, 10 * S + F30 / 3, 30 * S, {{"fadeFl", 500 * MS}})["regions"][0]["regionId"];
  EXPECT_FALSE(query("regions")[0].contains("music"));
  fails(on("regions.realign_music", v, r), AC_ERR_INVALID_STATE, "no_region_music");
  fails(on("regions.clear_music", v, r), AC_ERR_INVALID_STATE, "no_region_music");
  Json x = ok(on("regions.set_music", v, r, {{"mediaId", longer}}));
  const std::string m = x["musicClipId"];
  EXPECT_EQ(x["trackId"], track_of(m));
  EXPECT_EQ(x["startFl"], 10 * S);
  EXPECT_EQ(x["durationFl"], 20 * S);
  EXPECT_TRUE(is_music(clip(m)));
  EXPECT_EQ(clip(m).src_in_fl, 0);
  EXPECT_EQ(clip(m).audio.volume, 1.0);
  EXPECT_EQ(clip(m).audio.fade_in_fl, 500 * MS);
  EXPECT_EQ(clip(m).audio.fade_out_fl, 500 * MS);
  Json view = query("regions")[0]["music"];
  EXPECT_EQ(view, (Json{{"clipId", m}, {"mediaId", longer}, {"startFl", 10 * S}, {"endFl", 30 * S}, {"loop", false},
                        {"short", false}, {"drift", false}}));
  // Another song on the same clip: volume stays.
  ok({{"cmd", "clip.set_volume"}, {"clipIds", {m}}, {"volume", 0.4}});
  x = ok(on("regions.set_music", v, r, {{"mediaId", shorter}}));
  EXPECT_EQ(x["musicClipId"], m);
  EXPECT_EQ(x["durationFl"], 8 * S);
  EXPECT_EQ(clip(m).audio.volume, 0.4);
  view = query("regions")[0]["music"];
  EXPECT_EQ(view["short"], true);
  EXPECT_EQ(view["drift"], false);
  x = ok(on("regions.set_music", v, r, {{"mediaId", shorter}, {"loop", true}}));
  EXPECT_EQ(x["durationFl"], 20 * S);
  view = query("regions")[0]["music"];
  EXPECT_EQ(view["loop"], true);
  EXPECT_EQ(view["short"], false);
  // Moved away, and something else in its place.
  ok({{"cmd", "clip.move"}, {"clipId", m}, {"atFl", 35 * S}});
  EXPECT_EQ(query("regions")[0]["music"]["drift"], true);
  const std::string busy = insert(longer, 5 * S, "audio");
  x = ok(on("regions.realign_music", v, r));
  EXPECT_EQ(clip(m).start_fl, 10 * S);
  EXPECT_EQ(clip(m).duration_fl(), 20 * S);
  EXPECT_NE(track_of(m), track_of(busy));
  EXPECT_TRUE(is_looped(clip(m)));
  EXPECT_EQ(clip(m).audio.volume, 0.4);
  EXPECT_EQ(query("regions")[0]["music"]["drift"], false);
  // A frame of difference is none; two are.
  for (const int frames : {1, 2}) {
    ok({{"cmd", "clip.trim"}, {"clipId", m}, {"edge", "end"}, {"deltaFl", -F30}});
    EXPECT_EQ(query("regions")[0]["music"]["drift"], frames == 2);
  }
  EXPECT_EQ(ok(on("regions.clear_music", v, r))["removed"], Json::array({m}));
  EXPECT_EQ(doc()->clip(m), nullptr);
  EXPECT_FALSE(to_json(clip(v))["muteRegions"][0].contains("musicClipId"));
  session_.undo(nullptr);
  EXPECT_EQ(query("regions")[0]["music"]["clipId"], m);
  // Deleted by hand: as if there never was one.
  ok({{"cmd", "clip.delete"}, {"clipIds", {m}}});
  EXPECT_FALSE(query("regions")[0].contains("music"));
  fails(on("regions.clear_music", v, r), AC_ERR_INVALID_STATE, "no_region_music");
  EXPECT_NE(ok(on("regions.set_music", v, r, {{"mediaId", longer}}))["musicClipId"], m);
  // Deleting the source leaves the music.
  const std::string left = query("regions")[0]["music"]["clipId"];
  append(add_video("w", 60 * S));
  ok({{"cmd", "clip.delete"}, {"clipIds", {v}}});
  EXPECT_NE(doc()->clip(left), nullptr);
}

// Joining regions never moves or deletes their music. The new region takes over
// the earliest one that still has music; other music stays as an ordinary clip.
TEST_F(MusicRegions, JoinedRegionsKeepOneLink) {
  const std::string v = append(add_video("v", 60 * S));
  const std::string media = add_audio("m", 100 * S);
  const auto with_music = [&](int64_t a, int64_t b) {
    const std::string r = region(v, a, b)["regions"][0]["regionId"];
    return std::pair{r, ok(on("regions.set_music", v, r, {{"mediaId", media}}))["musicClipId"].get<std::string>()};
  };
  const auto [r1, m1] = with_music(5 * S, 8 * S);
  const auto [r2, m2] = with_music(10 * S, 13 * S);
  const auto [r3, m3] = with_music(20 * S, 23 * S);
  const Json before = to_json(clip(m2));
  ok({{"cmd", "clip.delete"}, {"clipIds", {m1}}});  // r1 names music that is gone
  const Json added = region(v, 8 * S, 20 * S, {{"fadeFl", 0}});
  EXPECT_EQ(added["merged"], 3);
  ASSERT_EQ(regions(v).size(), 1u);
  EXPECT_EQ(regions(v)[0].id, added["regions"][0]["regionId"]);
  EXPECT_EQ(regions(v)[0].music_clip, m2);
  EXPECT_EQ(to_json(clip(m2)), before);  // place, length, fades
  EXPECT_NE(doc()->clip(m3), nullptr);
  EXPECT_EQ(query("regions")[0]["music"]["drift"], true);
  ok(on("regions.realign_music", v, regions(v)[0].id));
  EXPECT_EQ(clip(m2).start_fl, 5 * S);
  EXPECT_EQ(clip(m2).end_fl(), 23 * S);
  // A region dragged onto another one keeps its own music.
  const auto [r4, m4] = with_music(40 * S, 42 * S);
  EXPECT_EQ(ok(on("regions.update", v, r4, {{"startFl", 22 * S}, {"endFl", 42 * S}}))["merged"], 1);
  ASSERT_EQ(regions(v).size(), 1u);
  EXPECT_EQ(regions(v)[0].music_clip, m4);
  EXPECT_NE(doc()->clip(m2), nullptr);
}

TEST_F(MusicRegions, ReplacementMusicErrors) {
  const std::string v = append(add_video("v", 60 * S));
  const std::string m = add_audio("m", 30 * S);
  const std::string w = word(v, S, 2 * S)["regions"][0]["regionId"];
  const std::string r = region(v, 10 * S, 20 * S)["regions"][0]["regionId"];
  for (const char* cmd : {"regions.set_music", "regions.realign_music", "regions.clear_music"})
    fails(on(cmd, v, w, {{"mediaId", m}}), AC_ERR_INVALID_STATE, "not_music_region");
  fails(on("regions.set_music", v, "r_x", {{"mediaId", m}}), AC_ERR_NOT_FOUND, "region_not_found");
  fails(on("regions.set_music", v, r, {{"mediaId", "m_x"}}), AC_ERR_NOT_FOUND, "media_not_found");
  fails(on("regions.set_music", v, r), AC_ERR_INVALID_ARGUMENT, "bad_command");
  fails(on("regions.set_music", v, r, {{"mediaId", add_video("mute", S, false)}}), AC_ERR_INVALID_ARGUMENT, "no_audio");
  fails(on("regions.set_music", v, r, {{"mediaId", add_audio("tiny", 9 * S / 10)}, {"loop", true}}), AC_ERR_INVALID_ARGUMENT,
        "too_short_to_loop");
  for (int i = 0; i < kMaxAudioTracks; ++i) insert(m, 0, "audio");
  const Json before = to_json(*doc());
  fails(on("regions.set_music", v, r, {{"mediaId", m}}), AC_ERR_INVALID_STATE, "track_limit");
  EXPECT_EQ(to_json(*doc()), before);
}

TEST_F(MusicRegions, TheLinkThroughSplitCopyAndImport) {
  const std::string v = append(add_video("v", 60 * S));
  const std::string r = region(v, 10 * S, 30 * S)["regions"][0]["regionId"];
  const std::string m = ok(on("regions.set_music", v, r, {{"mediaId", add_audio("m", 100 * S)}}))["musicClipId"];
  const std::string right = ok({{"cmd", "clip.split"}, {"clipId", v}, {"atFl", 20 * S}})["rightId"];
  Json rows = query("regions");
  ASSERT_EQ(rows.size(), 2u);
  for (const Json& row : rows) {
    EXPECT_EQ(row["music"]["clipId"], m);
    EXPECT_EQ(row["music"]["drift"], false);
  }
  // Another song through either piece covers both.
  EXPECT_EQ(ok(on("regions.set_music", right, r, {{"mediaId", add_audio("n", 100 * S)}}))["durationFl"], 20 * S);
  const std::string copy = ok({{"cmd", "clip.duplicate"}, {"clipId", v}})["created"][0];
  EXPECT_TRUE(regions(copy).at(0).music_clip.empty());
  EXPECT_EQ(regions(v).at(0).music_clip, m);
  session_.undo(nullptr);

  const auto import = [&](int64_t a, int64_t b) {
    Session other(make_empty_document("p_new", "New"), 7);
    const ExecResult x = other.execute({{"cmd", "project.import_range"}, {"document", to_json(*doc())}, {"startFl", a}, {"endFl", b}});
    EXPECT_EQ(x.code, AC_OK) << x.error;
    return mutes_view(*other.snapshot());
  };
  rows = import(12 * S, 18 * S);
  ASSERT_EQ(rows.size(), 1u);
  EXPECT_TRUE(rows[0].contains("music")) << rows.dump();
  EXPECT_EQ(rows[0]["music"]["drift"], false);
  ok({{"cmd", "clip.trim"}, {"clipId", m}, {"edge", "start"}, {"deltaFl", 9 * S}});
  rows = import(12 * S, 18 * S);
  ASSERT_EQ(rows.size(), 1u);
  EXPECT_FALSE(rows[0].contains("musicClipId"));
  session_.undo(nullptr);

  ok(on("regions.clear_music", v, r));  // from both pieces
  for (const std::string& c : {v, right}) EXPECT_TRUE(regions(c).at(0).music_clip.empty());
}

TEST_F(MusicRegions, SubclipHashSeesTheRegionAndTheLoop) {
  const std::string v = append(add_video("v", 60 * S));
  const auto hash = [&] { return content_hash(*doc(), 10 * S, 30 * S); };
  const std::string plain = hash();
  const std::string r = region(v, 31 * S, 40 * S)["regions"][0]["regionId"];
  EXPECT_EQ(hash(), plain);  // its fade starts after the range
  ok(on("regions.update", v, r, {{"fadeFl", 1500 * MS}}));
  EXPECT_NE(hash(), plain);
  const std::string m = song(add_audio("m", 100 * S), 10 * S, 20 * S);
  const std::string once = hash();
  ok({{"cmd", "music.set_loop"}, {"clipId", m}, {"loop", true}});
  EXPECT_NE(hash(), once);
}

// --- Loop --------------------------------------------------------------------------------

TEST_F(MusicRegions, LoopOnFillsTheVideoAndOffIsOnePass) {
  append(add_video("v", 60 * S));
  const std::string m = song(add_audio("m", 10 * S), 5 * S, 15 * S);
  ok({{"cmd", "clip.set_fade"}, {"clipIds", {m}}, {"inFl", S}});
  const Json before = to_json(*doc());
  Json r = loop(m, true);
  EXPECT_EQ(r["clipId"], m);
  EXPECT_EQ(r["durationFl"], 55 * S);
  EXPECT_EQ(r["loop"], true);
  EXPECT_EQ(clip(m).src_out_fl, 55 * S);
  EXPECT_EQ(to_json(clip(m))["loop"], true);
  EXPECT_EQ(clip(m).audio.fade_out_fl, kMusicFadeOutAtEndFl);
  EXPECT_EQ(ok({{"cmd", "music.fit_end"}})["missingFl"], 0);
  session_.undo(nullptr);
  EXPECT_EQ(to_json(*doc()), before);  // one step
  session_.redo(nullptr);

  r = loop(m, false);
  EXPECT_EQ(r["durationFl"], 10 * S);
  EXPECT_EQ(clip(m).audio.fade_out_fl, kMusicFadeOutFl);
  EXPECT_FALSE(to_json(clip(m)).contains("loop"));
  // A later part: back to the same place in the first lap, regions with it.
  loop(m, true);
  const std::string right = ok({{"cmd", "clip.split"}, {"clipId", m}, {"atFl", 25 * S}})["rightId"];
  EXPECT_TRUE(is_looped(clip(right)));
  EXPECT_EQ(clip(right).src_in_fl, 20 * S);
  region(right, 26 * S, 28 * S);
  loop(right, false);
  const int64_t in = 20 * S - 2 * (99 * S / 10);  // laps of 9.9 s
  EXPECT_EQ(clip(right).src_in_fl, in);
  EXPECT_LE(clip(right).src_out_fl, 10 * S);
  EXPECT_GT(clip(right).src_out_fl, 10 * S - F30);
  EXPECT_EQ(regions(right).at(0).start_fl, in + S);
  // Never shorter by switching on; stops at the next clip.
  loop(right, true);
  EXPECT_EQ(clip(right).end_fl(), 60 * S);
  const std::string n = song(add_audio("n", 10 * S), 70 * S, 80 * S);
  loop(n, true);
  EXPECT_EQ(clip(n).duration_fl(), 10 * S);
}

TEST_F(MusicRegions, LoopStopsAtTheNextClipAndReportsErrors) {
  const std::string v = append(add_video("v", 60 * S));
  const std::string m = song(add_audio("m", 10 * S), 0, 10 * S);
  const std::string n = add_audio("n", 5 * S);
  const std::string next = ok({{"cmd", "clip.insert"}, {"mediaId", n}, {"atFl", 30 * S}, {"trackId", track_of(m)}})["clipId"];
  ASSERT_EQ(track_of(next), track_of(m));
  EXPECT_EQ(loop(m, true)["durationFl"], 30 * S);
  EXPECT_EQ(clip(m).audio.fade_out_fl, kMusicFadeOutFl);
  fails({{"cmd", "clip.set_role"}, {"clipIds", {m}}, {"role", "voice"}}, AC_ERR_INVALID_STATE, "loop_needs_music");
  ok({{"cmd", "clip.set_role"}, {"clipIds", {m}}, {"role", "music"}});
  const std::string tiny = song(add_audio("t", 9 * S / 10), 40 * S, 41 * S);
  fails({{"cmd", "music.set_loop"}, {"clipId", tiny}, {"loop", true}}, AC_ERR_INVALID_ARGUMENT, "too_short_to_loop");
  fails({{"cmd", "music.set_loop"}, {"clipId", v}, {"loop", true}}, AC_ERR_INVALID_ARGUMENT, "no_music");
  fails({{"cmd", "music.set_loop"}, {"clipId", m}}, AC_ERR_INVALID_ARGUMENT, "bad_command");
}

TEST_F(MusicRegions, LoopedReplacementMusicEndsWithItsRegion) {
  const std::string v = append(add_video("v", 60 * S));
  const std::string r = region(v, 10 * S, 30 * S)["regions"][0]["regionId"];
  const std::string m = ok(on("regions.set_music", v, r, {{"mediaId", add_audio("m", 8 * S)}}))["musicClipId"];
  EXPECT_EQ(loop(m, true)["durationFl"], 20 * S);
  EXPECT_EQ(clip(m).audio.fade_out_fl, 300 * MS);
  // Not said: another song keeps looping if it can.
  EXPECT_EQ(ok(on("regions.set_music", v, r, {{"mediaId", add_audio("n", 6 * S)}}))["durationFl"], 20 * S);
  EXPECT_TRUE(is_looped(clip(m)));
  EXPECT_EQ(ok(on("regions.set_music", v, r, {{"mediaId", add_audio("t", 9 * S / 10)}}))["durationFl"], 9 * S / 10);
  EXPECT_FALSE(is_looped(clip(m)));
}

TEST_F(MusicRegions, EditingALoopedClip) {
  append(add_video("v", 60 * S));
  const std::string song10 = add_audio("m", 10 * S);
  const std::string m = song(song10, 0, 10 * S);
  loop(m, true);
  // Past the end of the song, and of the video.
  ok({{"cmd", "clip.trim"}, {"clipId", m}, {"edge", "end"}, {"deltaFl", 40 * S}});
  EXPECT_EQ(clip(m).duration_fl(), 100 * S);
  ok({{"cmd", "clip.trim"}, {"clipId", m}, {"edge", "start"}, {"deltaFl", 25 * S}});
  EXPECT_EQ(clip(m).src_in_fl, 25 * S);
  ok({{"cmd", "clip.trim"}, {"clipId", m}, {"edge", "start"}, {"deltaFl", -5 * S}});
  EXPECT_EQ(clip(m).src_in_fl, 20 * S);
  // Speeds: the same sound, faster or slower.
  speed(m, 1, 2);
  EXPECT_EQ(clip(m).duration_fl(), 160 * S);
  EXPECT_EQ(clip(m).src_out_fl, 100 * S);
  ok({{"cmd", "clip.fit_duration"}, {"clipId", m}, {"durationFl", 40 * S}});
  EXPECT_EQ(clip(m).duration_fl(), 40 * S);
  EXPECT_EQ(clip(m).src_out_fl, 100 * S);
  speed(m, 1, 1);
  EXPECT_EQ(clip(m).duration_fl(), 80 * S);
  // Shorter only.
  EXPECT_EQ(ok({{"cmd", "music.fit_end"}})["missingFl"], 0);
  EXPECT_EQ(clip(m).end_fl(), 60 * S);
  // Another song: same place and length.
  const std::string other = add_audio("o", 7 * S), tiny = add_audio("t", S / 2);
  Json r = ok({{"cmd", "music.replace"}, {"clipId", m}, {"mediaId", other}});
  EXPECT_EQ(r["durationFl"], 40 * S);
  EXPECT_TRUE(is_looped(clip(m)));
  EXPECT_EQ(clip(m).src_in_fl, 0);
  r = ok({{"cmd", "music.replace"}, {"clipId", m}, {"mediaId", tiny}});
  EXPECT_EQ(r["durationFl"], S / 2);
  EXPECT_FALSE(is_looped(clip(m)));
}

TEST_F(MusicRegions, RelinkedSongKeepsTheLoop) {
  append(add_video("v", 60 * S));
  const std::string media = add_audio("m", 10 * S);
  const std::string m = song(media, 0, 10 * S);
  loop(m, true);
  const std::string right = ok({{"cmd", "clip.split"}, {"clipId", m}, {"atFl", 25 * S}})["rightId"];
  const auto relink = [&](int64_t dur) {
    ok({{"cmd", "media.relink"}, {"mediaId", media}, {"locator", "D:/a/new.m4a"}, {"probe", testing::audio_probe("new", dur)},
        {"force", true}});
  };
  relink(6 * S);
  EXPECT_EQ(clip(m).duration_fl(), 25 * S);
  EXPECT_EQ(clip(right).duration_fl(), 35 * S);
  // 25 s was 5.2 s into the third lap: of 5.9 s laps now.
  EXPECT_EQ(clip(right).src_in_fl, 2 * (59 * S / 10) + 52 * S / 10);
  session_.undo(nullptr);
  relink(S / 2);
  for (const std::string& c : {m, right}) {
    EXPECT_FALSE(is_looped(clip(c)));
    EXPECT_LE(clip(c).src_out_fl, S / 2);
    EXPECT_GT(clip(c).src_out_fl, clip(c).src_in_fl);
  }
}

// --- Sound -------------------------------------------------------------------------------

constexpr int kSec = 48000;

// A steady tone that fits the 10 s song and its 9.9 s laps, or the sample number.
class Song : public audio::SourceReader {
 public:
  Song(int64_t samples, bool numbers) : samples_(samples), numbers_(numbers) {}
  bool read(int64_t pos, int frames, float* out) override {
    if (pos != next_) ++seeks_;
    next_ = pos + frames;
    for (int i = 0; i < frames; ++i) {
      const int64_t p = pos + i;
      float v = 0;
      if (p >= 0 && p < samples_)
        v = numbers_ ? static_cast<float>(p % 100000) / 200000.0f : static_cast<float>(0.25 * std::sin(p * 6.283185307179586 / 480.0));
      out[2 * i] = out[2 * i + 1] = v;
    }
    return true;
  }
  int seeks_ = 0;

 private:
  int64_t samples_, next_ = 0;
  bool numbers_;
};

std::vector<float> read_all(audio::SourceReader& r, int64_t from, int frames, int step) {
  std::vector<float> x(static_cast<size_t>(frames) * 2);
  for (int i = 0; i < frames; i += step) r.read(from + i, std::min(step, frames - i), x.data() + static_cast<ptrdiff_t>(i) * 2);
  return x;
}

TEST(LoopSound, EverySampleOfTheAxis) {
  EXPECT_EQ(audio::loop_period(S - 1), 0);
  EXPECT_EQ(audio::loop_period(S), 43200);
  const int64_t d = 2 * kSec, p = d - 4800;
  Song song(d, true), ref(d, true);
  audio::LoopReader loop(song, audio::loop_period(2 * S));
  const int n = 7 * kSec;
  const std::vector<float> x = read_all(loop, -100, n, 1024);
  std::vector<float> all(static_cast<size_t>(d) * 2);
  ref.read(0, static_cast<int>(d), all.data());
  const auto at = [&](int64_t i) { return static_cast<double>(all[static_cast<size_t>(i) * 2]); };
  for (int64_t i = 0; i < n; ++i) {
    const int64_t v = i - 100;
    double want = 0;
    if (v >= 0) {
      const int64_t u = v % p;
      const double a = 1.5707963267948966 * static_cast<double>(u) / 4800;
      want = v >= p && u < 4800 ? at(p + u) * std::cos(a) + at(u) * std::sin(a) : at(u);
    }
    ASSERT_NEAR(x[static_cast<size_t>(i) * 2], want, 1e-6) << v;
  }
  EXPECT_LE(song.seeks_, 10);  // at the joins only
  // Any place, any block size.
  for (const int64_t from : {int64_t{0}, p - 10, p + 2400, 3 * p - 700, 2 * p + 4790}) {
    audio::LoopReader other(song, p);
    const std::vector<float> y = read_all(other, from, 3000, 77);
    for (int i = 0; i < 3000; ++i) ASSERT_EQ(y[static_cast<size_t>(i) * 2], x[static_cast<size_t>(from + 100 + i) * 2]) << from + i;
  }
}

Document mix_doc(Clip c, int64_t media_fl) {
  Document d = make_empty_document("p", "P");
  MediaRef m;
  m.id = "m1";
  m.kind = MediaKind::Audio;
  m.duration_fl = media_fl;
  m.has_audio = true;
  d.media.push_back(std::make_shared<const MediaRef>(m));
  auto t = std::make_shared<Track>();
  t->id = "ta";
  t->type = TrackType::Audio;
  c.id = "c1";
  c.type = ClipType::Audio;
  c.media_id = "m1";
  t->items.push_back(std::make_shared<const Clip>(std::move(c)));
  d.tracks.push_back(std::move(t));
  return d;
}

std::vector<float> mix(const Document& d, audio::SourceReader& r, int64_t from, int n, int step = 480) {
  audio::Mixer mixer;
  std::vector<float> x(static_cast<size_t>(n) * 2);
  for (int i = 0; i < n; i += step)
    mixer.mix(d, from + i, std::min(step, n - i), x.data() + static_cast<ptrdiff_t>(i) * 2, [&](const MediaRef&) { return &r; });
  return x;
}
double level(const std::vector<float>& x, int64_t from, int n) {  // dB
  double sum = 0;
  for (int i = 0; i < n; ++i) sum += static_cast<double>(x[static_cast<size_t>(from + i) * 2]) * x[static_cast<size_t>(from + i) * 2];
  return 10 * std::log10(sum / n + 1e-12);
}

Clip looped(int64_t src_in, int64_t src_out, int num, int den, bool keep) {
  Clip c;
  c.src_in_fl = src_in;
  c.src_out_fl = src_out;
  c.speed = Speed{num, den, keep};
  c.extra = Json{{"role", "music"}, {"loop", true}};
  return c;
}

TEST(LoopSound, MixerPlaysItAtEverySpeed) {
  Song numbers(10 * kSec, true);
  const Document d = mix_doc(looped(0, 35 * S, 1, 1, true), 10 * S);
  const std::vector<float> x = mix(d, numbers, 0, 35 * kSec);
  audio::LoopReader axis(numbers, audio::loop_period(10 * S));
  const std::vector<float> want = read_all(axis, 0, 35 * kSec, 4096);
  for (size_t i = 0; i < x.size(); ++i) ASSERT_NEAR(x[i], want[i], 1e-6) << i;
  // A tone that is in step at the join: cos + sin adds up to +3 dB in the middle
  // and nothing drops; everywhere else the level is the same.
  for (const auto& [num, den, keep] : {std::tuple{3, 2, true}, std::tuple{1, 2, true}, std::tuple{3, 2, false}, std::tuple{3, 1, true}}) {
    Song tone(10 * kSec, false);
    const Document fast = mix_doc(looped(0, 30 * S, num, den, keep), 10 * S);
    const int n = static_cast<int>(int64_t{30} * kSec * den / num);
    const std::vector<float> y = mix(fast, tone, 0, n);
    for (int i = kSec / 10; i + 2400 < n; i += 2400) {
      const double db = level(y, i, 2400);
      ASSERT_GT(db, -15.05 - 0.7) << num << "/" << den << " at " << i;
      ASSERT_LT(db, -15.05 + 3.3) << num << "/" << den << " at " << i;
    }
  }
}

TEST(LoopSound, SplitClipsSoundLikeOne) {
  for (const auto& [num, den] : {std::pair{1, 1}, std::pair{3, 2}, std::pair{5, 2}}) {
    Song a(10 * kSec, false), b(10 * kSec, false);
    Document whole = mix_doc(looped(0, 30 * S, num, den, true), 10 * S);
    Document cut = whole;
    auto t = std::make_shared<Track>(*cut.tracks.back());
    Clip left = *t->items[0], right = left;
    left.src_out_fl = right.src_in_fl = 15 * S;
    right.id = "c2";
    right.start_fl = left.end_fl();
    t->items = {std::make_shared<const Clip>(left), std::make_shared<const Clip>(right)};
    cut.tracks.back() = t;
    const int64_t at = audio::fl_to_sample(right.start_fl);
    const std::vector<float> x = mix(whole, a, at - 9600, 19200), y = mix(cut, b, at - 9600, 19200);
    for (size_t i = 0; i < x.size(); ++i) ASSERT_NEAR(x[i], y[i], 2e-4) << num << "/" << den << " " << i;
  }
}

class Ones : public audio::SourceReader {
 public:
  bool read(int64_t, int frames, float* out) override {
    std::fill(out, out + static_cast<ptrdiff_t>(frames) * 2, 0.5f);
    return true;
  }
};

Json music_region(int64_t a, int64_t b, int64_t fade, const char* mode = "mute") {
  return Json{{"id", "r" + std::to_string(a)}, {"srcStartFl", a}, {"srcEndFl", b}, {"mode", mode},
              {"percent", 20.0},               {"purpose", "music"}, {"fadeFl", fade}, {"scope", "all"}};
}

// F-055 item 3: full level 300 ms before the region, silence from its first to
// its last sample, full level 300 ms after it; also with a speed.
TEST(MusicRegionSound, LevelsAtTheEdges) {
  for (const auto& [num, den, keep] : {std::tuple{1, 1, true}, std::tuple{2, 1, true}, std::tuple{3, 2, false}, std::tuple{4, 1, true}}) {
    Clip c;
    c.src_out_fl = 30 * S * num / den;
    c.speed = Speed{num, den, keep};
    c.extra["muteRegions"] = Json::array({music_region(10 * S * num / den, 20 * S * num / den, 300 * MS)});
    const Document d = mix_doc(c, 200 * S);
    Ones ones;
    const std::vector<float> x = mix(d, ones, 0, 30 * kSec);
    const auto at = [&](double s) { return x[static_cast<size_t>(std::llround(s * kSec)) * 2] / 0.5f; };
    const std::string what = std::to_string(num) + "/" + std::to_string(den);
    // The stretched path may be off by a window step at most (5 ms allowed in the export).
    const double slack = num == den ? 0 : 0.005;
    const double full = num == den ? 1e-4 : 0.01;
    EXPECT_NEAR(at(9.70 - slack), 1.0f, full) << what;
    EXPECT_NEAR(at(9.85), 0.5f, num == den ? 1e-3 : 0.04) << what;
    for (int i = static_cast<int>((10 + slack) * kSec); i < static_cast<int>((20 - slack) * kSec); ++i)
      ASSERT_LE(std::fabs(x[static_cast<size_t>(i) * 2]), 3.2e-5f) << what << " " << i;  // -90 dBFS
    EXPECT_NEAR(at(20.15), 0.5f, num == den ? 1e-3 : 0.04) << what;
    EXPECT_NEAR(at(20.30 + slack), 1.0f, full) << what;
    for (size_t i = 2; i < x.size(); i += 2) ASSERT_LT(std::fabs(x[i] - x[i - 2]), 0.002f) << what << " " << i;
  }
}

TEST(MusicRegionSound, FadesOverlapsAndTheStrongerRegion) {
  std::vector<float> x;
  const auto run = [&](Json regions) {
    Clip c;
    c.src_out_fl = 10 * S;
    c.extra["muteRegions"] = std::move(regions);
    x.assign(static_cast<size_t>(10 * kSec) * 2, 1.0f);
    audio::apply_mutes(c, 0, 10 * kSec, x.data());
  };
  const auto at = [&](double s) { return x[static_cast<size_t>(std::llround(s * kSec)) * 2]; };
  // No fade at all.
  run(Json::array({music_region(2 * S, 3 * S, 0)}));
  EXPECT_EQ(x[static_cast<size_t>(2 * kSec - 1) * 2], 1.0f);
  EXPECT_EQ(x[static_cast<size_t>(2 * kSec) * 2], 0.0f);
  EXPECT_EQ(x[static_cast<size_t>(3 * kSec) * 2], 1.0f);
  // Fades that meet: no step between the two, never all the way up.
  run(Json::array({music_region(2 * S, 3 * S, S), music_region(4 * S, 5 * S, S)}));
  EXPECT_NEAR(at(3.5), 0.5f, 1e-3f);
  for (size_t i = 2; i < x.size(); i += 2) ASSERT_LT(std::fabs(x[i] - x[i - 2]), 1e-3f) << i;
  // Cut off at the edge of the clip.
  run(Json::array({music_region(S / 2, S, S)}));
  EXPECT_NEAR(x[0], 0.5f, 1e-4f);
  // Over a word: the lower level, and the "piu" is still heard.
  const Json reduced{{"id", "w"}, {"srcStartFl", 4 * S}, {"srcEndFl", 5 * S}, {"mode", "reduce"}, {"percent", 10.0}};
  Json piu = reduced;
  piu["mode"] = "sound";
  run(Json::array({music_region(2 * S, 8 * S, S / 10, "reduce"), reduced}));
  EXPECT_NEAR(at(3), 0.2f, 1e-5f);
  EXPECT_NEAR(at(4.5), 0.1f, 1e-5f);
  run(Json::array({music_region(2 * S, 8 * S, S / 10), reduced}));
  EXPECT_EQ(at(4.5), 0.0f);
  run(Json::array({music_region(2 * S, 8 * S, S / 10), piu}));
  float peak = 0;
  for (int i = 4 * kSec; i < 5 * kSec; ++i) peak = std::max(peak, std::fabs(x[static_cast<size_t>(i) * 2]));
  EXPECT_NEAR(20 * std::log10(peak), -18.0, 0.2);
}

}  // namespace
}  // namespace ac::model
