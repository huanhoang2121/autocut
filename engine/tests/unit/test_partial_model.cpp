// Projects with media of which only parts are there (F-073, "partial"): no
// command makes a clip reach into what is missing.
#include <gtest/gtest.h>

#include "model/music.h"
#include "model/source_ranges.h"
#include "model_test_util.h"
#include "persist/project_store.h"

namespace ac::model {
namespace {

using testing::F30;
using testing::S;

class PartialModel : public testing::ModelTest {
 protected:
  // 60 s of which 10..20 s and 30..45 s are there.
  static Json with_parts(Json probe, Json ranges = Json::array({{10 * S, 20 * S}, {30 * S, 45 * S}})) {
    probe["partial"] = {{"ranges", std::move(ranges)}, {"originalBytes", 1000}};
    return probe;
  }
  std::string add_partial(const std::string& fp = "p", bool video = true) {
    const Json probe = with_parts(video ? testing::video_probe(fp, 60 * S) : testing::audio_probe(fp, 60 * S));
    return ok({{"cmd", "media.add"}, {"locator", "D:/v/" + fp + ".mp4.acpart"}, {"probe", probe}})["mediaId"];
  }
  std::string cut(const std::string& media, int64_t a, int64_t b) {
    return ok({{"cmd", "clip.insert"}, {"mediaId", media}, {"srcInFl", a}, {"srcOutFl", b}})["clipId"];
  }
  Json trim(const std::string& id, const char* edge, int64_t delta) {
    return ok({{"cmd", "clip.trim"}, {"clipId", id}, {"edge", edge}, {"deltaFl", delta}});
  }
  void source_is(const std::string& id, int64_t a, int64_t b) {
    EXPECT_EQ(clip(id).src_in_fl, a) << static_cast<double>(clip(id).src_in_fl) / S;
    EXPECT_EQ(clip(id).src_out_fl, b) << static_cast<double>(clip(id).src_out_fl) / S;
  }
  static bool clamped(const Json& r) { return r.contains("clamped") && r["clamped"] == "partial_media_range"; }
};

TEST_F(PartialModel, StoredAndReadBack) {
  const std::string m = add_partial();
  const std::string full = add_video("full", 60 * S);
  const Json j = to_json(*doc()->find_media(m));
  EXPECT_EQ(j["partial"], (Json{{"ranges", {{10 * S, 20 * S}, {30 * S, 45 * S}}}, {"originalBytes", 1000}}));
  EXPECT_FALSE(j["probe"].contains("partial"));
  EXPECT_FALSE(to_json(*doc()->find_media(full)).contains("partial"));
  EXPECT_EQ(to_json(document_from_json(to_json(*doc()))), to_json(*doc()));
  EXPECT_EQ(persist::make_summary(*doc())["partialMedia"], true);
  ok({{"cmd", "media.relink"}, {"mediaId", m}, {"locator", "D:/v/p.mp4"}, {"probe", testing::video_probe("p", 60 * S)}});
  EXPECT_FALSE(persist::make_summary(*doc()).contains("partialMedia"));

  Json bad = j;
  for (const Json& ranges : {Json::array(), Json::array({{5, 5}}), Json::array({{-1, 5}}), Json::array({{0, 9}, {9, 12}}),
                             Json::array({{8, 9}, {1, 2}}), Json::array({{1, 2, 3}}), Json::array({"x"}), Json(5)}) {
    bad["partial"]["ranges"] = ranges;
    EXPECT_THROW(media_from_json(bad), SchemaError) << ranges.dump();
  }
  bad["partial"] = 7;
  EXPECT_THROW(media_from_json(bad), SchemaError);
  fails({{"cmd", "media.add"}, {"locator", "D:/x"}, {"probe", with_parts(testing::video_probe("x", 60 * S), {{0, 61 * S}})}},
        AC_ERR_INVALID_ARGUMENT, "bad_command");
}

TEST_F(PartialModel, Insert) {
  const std::string m = add_partial();
  source_is(append(m), 10 * S, 20 * S);  // the first part
  source_is(cut(m, 31 * S, 33 * S), 31 * S, 33 * S);
  const Json r = ok({{"cmd", "clip.insert"}, {"mediaId", m}, {"srcInFl", 15 * S}, {"srcOutFl", 25 * S}});
  EXPECT_TRUE(clamped(r));
  source_is(r["clipId"], 15 * S, 20 * S);
  for (const auto& [a, b] : {std::pair{0 * S, 5 * S}, std::pair{21 * S, 29 * S}, std::pair{50 * S, 60 * S}})
    fails({{"cmd", "clip.insert"}, {"mediaId", m}, {"srcInFl", a}, {"srcOutFl", b}}, AC_ERR_MEDIA_OFFLINE, "partial_media_range");
  const std::string over = ok({{"cmd", "overlay.add"}, {"mediaId", m}, {"atFl", 0}})["clipId"];
  source_is(over, 10 * S, 20 * S);
}

TEST_F(PartialModel, TrimStopsAtThePart) {
  const std::string a = cut(add_partial(), 32 * S, 40 * S);
  Json r = trim(a, "end", 10 * S);
  EXPECT_TRUE(clamped(r)) << r.dump();
  source_is(a, 32 * S, 45 * S);
  r = trim(a, "start", -10 * S);
  EXPECT_TRUE(clamped(r)) << r.dump();
  source_is(a, 30 * S, 45 * S);
  EXPECT_FALSE(clamped(trim(a, "start", 3 * S)));
  source_is(a, 33 * S, 45 * S);
  session_.undo(nullptr);
  session_.undo(nullptr);
  session_.undo(nullptr);
  source_is(a, 32 * S, 40 * S);
  session_.redo(nullptr);
  source_is(a, 32 * S, 45 * S);
  // The end of the part is the end of the media: the usual reason.
  const std::string m = ok({{"cmd", "media.add"},
                            {"locator", "D:/e"},
                            {"probe", with_parts(testing::video_probe("e", 60 * S), {{50 * S, 60 * S}})}})["mediaId"];
  EXPECT_EQ(trim(cut(m, 52 * S, 55 * S), "end", 20 * S)["clamped"], "source_end");
}

TEST_F(PartialModel, PartsOfAClip) {
  const std::string m = add_partial();
  const std::string a = cut(m, 12 * S, 18 * S);
  const std::string b = ok({{"cmd", "clip.split"}, {"clipId", a}, {"atFl", 3 * S}})["created"][0];
  EXPECT_TRUE(clamped(trim(a, "end", 20 * S)));
  source_is(a, 12 * S, 20 * S);
  EXPECT_TRUE(clamped(trim(b, "start", -20 * S)));
  source_is(b, 10 * S, 18 * S);
  const std::string sound = ok({{"cmd", "clip.detach_audio"}, {"clipId", b}})["clipId"];
  EXPECT_TRUE(clamped(trim(sound, "end", 20 * S)));
  source_is(sound, 10 * S, 20 * S);
}

TEST_F(PartialModel, Speed) {
  const std::string a = cut(add_partial(), 10 * S, 20 * S);
  for (const int num : {3, 7, 1}) {
    ok({{"cmd", "clip.set_speed"}, {"clipIds", {a}}, {"num", num}, {"den", 2}});
    EXPECT_LE(clip(a).src_out_fl, 20 * S);
    EXPECT_TRUE(source_is_there(clip(a), *doc()->media[0]));
  }
  ok({{"cmd", "clip.fit_duration"}, {"clipId", a}, {"durationFl", 7 * S + 5 * F30}});
  EXPECT_LE(clip(a).src_out_fl, 20 * S);
  ok({{"cmd", "clip.set_speed"}, {"clipIds", {a}}, {"num", 1}, {"den", 1}});
  EXPECT_LE(clip(a).src_out_fl, 20 * S);
}

TEST_F(PartialModel, Music) {
  append(add_video("v", 300 * S));
  const std::string song = add_partial("song", false);
  const std::string a = ok({{"cmd", "music.add"}, {"mediaIds", {song}}, {"atFl", 0}})["created"][0];
  source_is(a, 10 * S, 20 * S);
  Json r = ok({{"cmd", "music.fit_end"}, {"clipId", a}});
  EXPECT_LE(clip(a).src_out_fl, 20 * S);
  EXPECT_TRUE(source_is_there(clip(a), *doc()->find_media(song))) << r.dump();
  // Looped, it would need the start of the song: it stays within its part.
  r = ok({{"cmd", "music.set_loop"}, {"clipId", a}, {"loop", true}});
  EXPECT_TRUE(source_is_there(clip(a), *doc()->find_media(song))) << r.dump();
  r = ok({{"cmd", "music.fit_end"}, {"clipId", a}});
  EXPECT_TRUE(clamped(r)) << r.dump();
  EXPECT_TRUE(source_is_there(clip(a), *doc()->find_media(song)));
  EXPECT_TRUE(clamped(trim(a, "end", 100 * S)));
  EXPECT_TRUE(source_is_there(clip(a), *doc()->find_media(song)));
  // Into another song and back.
  const std::string other = add_audio("other", 90 * S);
  ok({{"cmd", "music.replace"}, {"clipId", a}, {"mediaId", other}});
  ok({{"cmd", "music.fit_end"}, {"clipId", a}});
  EXPECT_EQ(clip(a).end_fl(), 300 * S);
  r = ok({{"cmd", "music.replace"}, {"clipId", a}, {"mediaId", song}});
  EXPECT_TRUE(clamped(r)) << r.dump();
  EXPECT_TRUE(source_is_there(clip(a), *doc()->find_media(song)));
}

// What the package keeps of a looped song.
TEST_F(PartialModel, SourceOfALoop) {
  append(add_video("v", 300 * S));
  const std::string song = add_audio("song", 60 * S);
  const std::string a = ok({{"cmd", "music.add"}, {"mediaIds", {song}}, {"atFl", 0}})["created"][0];
  const MediaRef& m = *doc()->find_media(song);
  ok({{"cmd", "music.set_loop"}, {"clipId", a}, {"loop", true}});
  Clip c = clip(a);
  const int64_t period = loop_period_fl(m);
  c.src_out_fl = c.src_in_fl + 2 * period;
  EXPECT_EQ(clip_source(c, m), (std::vector<SourceRange>{{0, 60 * S}}));
  c.src_in_fl = 50 * S;
  c.src_out_fl = 70 * S;
  EXPECT_EQ(clip_source(c, m), (std::vector<SourceRange>{{0, 70 * S - period}, {50 * S, 60 * S}}));
  c.src_in_fl = period + 10 * S;
  c.src_out_fl = period + 20 * S;
  EXPECT_EQ(clip_source(c, m), (std::vector<SourceRange>{{10 * S, 20 * S}}));
  c.src_in_fl = period;
  c.src_out_fl = period + 20 * S;
  EXPECT_EQ(clip_source(c, m), (std::vector<SourceRange>{{0, 20 * S}, {period, 60 * S}}));
}

TEST_F(PartialModel, RelinkToTheOriginal) {
  const std::string m = add_partial();
  const std::string a = cut(m, 32 * S, 40 * S);
  const Json was = to_json(clip(a));
  ok({{"cmd", "media.relink"}, {"mediaId", m}, {"locator", "D:/v/p.mp4"}, {"probe", testing::video_probe("p", 60 * S)}});
  EXPECT_TRUE(doc()->find_media(m)->partial.empty());
  EXPECT_EQ(to_json(clip(a)), was);
  EXPECT_FALSE(clamped(trim(a, "end", 10 * S)));
  source_is(a, 32 * S, 50 * S);
  // Back to parts that do not have all of it: refused.
  fails({{"cmd", "media.relink"}, {"mediaId", m}, {"locator", "D:/q"}, {"probe", with_parts(testing::video_probe("p", 60 * S))}},
        AC_ERR_MEDIA_OFFLINE, "partial_media_range");
  session_.undo(nullptr);
  session_.undo(nullptr);
  EXPECT_EQ(doc()->find_media(m)->partial.size(), 2u);
  // Other parts that have it.
  ok({{"cmd", "media.relink"}, {"mediaId", m}, {"locator", "D:/q"},
      {"probe", with_parts(testing::video_probe("p", 60 * S), {{31 * S, 41 * S}})}});
  EXPECT_TRUE(clamped(trim(a, "end", 10 * S)));
  source_is(a, 32 * S, 41 * S);
}

TEST_F(PartialModel, AddingTheOriginalReplacesTheParts) {
  const std::string m = add_partial();
  EXPECT_EQ(add_video("p", 60 * S), m);
  EXPECT_TRUE(doc()->find_media(m)->partial.empty());
  EXPECT_EQ(add_partial(), m);  // and the whole media stays
  EXPECT_TRUE(doc()->find_media(m)->partial.empty());
}

TEST_F(PartialModel, IntoAnotherProject) {
  cut(add_partial(), 12 * S, 18 * S);
  Session other(make_empty_document("p_new", "New"), 7);
  const Json from = to_json(*doc());
  ASSERT_EQ(other.execute({{"cmd", "project.import_range"}, {"document", from}, {"startFl", 0}, {"endFl", 6 * S}}).code, AC_OK);
  ASSERT_EQ(other.snapshot()->media.size(), 1u);
  EXPECT_EQ(other.snapshot()->media[0]->partial.size(), 2u);
  for (const auto& t : other.snapshot()->tracks)
    for (const auto& c : t->items) {
      EXPECT_EQ(c->src_in_fl, 12 * S);
      const ExecResult r = other.execute({{"cmd", "clip.trim"}, {"clipId", c->id}, {"edge", "end"}, {"deltaFl", 9 * S}});
      EXPECT_EQ(r.code, AC_OK) << r.error;
      EXPECT_TRUE(clamped(r.result));
    }
}

}  // namespace
}  // namespace ac::model
