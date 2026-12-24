// F-036: captions — phrase splitting, commands, SRT, following their clip.
#include <gtest/gtest.h>

#include <chrono>
#include <set>

#include "model/captions.h"
#include "model_test_util.h"

namespace ac::model {
namespace {

using asr::Word;
using testing::F30;
using testing::S;

std::vector<Word> words(const std::string& text, int64_t at = 0, int64_t each = S / 4) {
  std::vector<Word> w = estimate_words(text, 1000);
  for (auto& x : w) {
    x.start_fl = at;
    x.end_fl = at += each;
  }
  return w;
}
std::vector<std::string> texts(const std::vector<std::vector<Word>>& p) {
  std::vector<std::string> out;
  for (const auto& w : p) {
    std::string s;
    for (const auto& x : w) s += (s.empty() ? "" : " ") + x.text;
    out.push_back(s);
  }
  return out;
}
using V = std::vector<std::string>;

TEST(CaptionSplit, BalancedPhrases) {
  EXPECT_EQ(texts(split_phrases(words("hôm nay anh em mình chơi game nhé"), 3, {})),
            (V{"hôm nay anh", "em mình chơi", "game nhé"}));
  EXPECT_EQ(texts(split_phrases(words("a b c d"), 3, {})), (V{"a b", "c d"}));
  EXPECT_EQ(texts(split_phrases(words("a b c d e"), 3, {})), (V{"a b c", "d e"}));
  EXPECT_EQ(texts(split_phrases(words("a b c d e f g"), 3, {})), (V{"a b c", "d e", "f g"}));
  EXPECT_EQ(texts(split_phrases(words("a b c"), 1, {})), (V{"a", "b", "c"}));
  EXPECT_EQ(texts(split_phrases(words("mày ở đâu? tao đây, nè"), 5, {})), (V{"mày ở đâu?", "tao đây,", "nè"}));
}

TEST(CaptionSplit, PausesBreakAndShortGapsClose) {
  auto w = words("a b c d");
  for (size_t i = 2; i < 4; ++i) {
    w[i].start_fl += S * 12 / 10;
    w[i].end_fl += S * 12 / 10;
  }
  auto p = split_phrases(w, 3, {});
  ASSERT_EQ(texts(p), (V{"a b", "c d"}));
  EXPECT_EQ(p[0].back().end_fl, S / 2);  // nothing shown in the pause
  w = words("a, b");
  w[1].start_fl += S / 10;
  w[1].end_fl += S / 10;
  p = split_phrases(w, 3, {});
  EXPECT_EQ(p[0].back().end_fl, p[1].front().start_fl);
}

TEST(CaptionSplit, TooWidePhrasesAreSplit) {
  const auto fits = [](const std::vector<Word>& w) {
    size_t n = 0;
    for (const auto& x : w) n += x.text.size() + 1;
    return n <= 12;
  };
  EXPECT_EQ(texts(split_phrases(words("nghiêng xx yy"), 3, fits)), (V{"nghiêng", "xx yy"}));
  EXPECT_EQ(texts(split_phrases(words("mmmmmmmmmmmmmmmmmmmm"), 3, fits)).size(), 1u);  // one word stays
}

class Captions : public testing::ModelTest {
 protected:
  // Main track: A [0,10) B [10,20), sources 5 s into the media.
  void SetUp() override {
    a_ = append(add_video("a", 60 * S));
    b_ = append(add_video("b", 60 * S));
    for (const auto& id : {a_, b_}) {
      ok({{"cmd", "clip.trim"}, {"clipId", id}, {"edge", "start"}, {"deltaFl", 5 * S}});
      ok({{"cmd", "clip.trim"}, {"clipId", id}, {"edge", "end"}, {"deltaFl", -45 * S}});
    }
  }
  Json asr(const std::vector<std::pair<std::string, std::vector<Word>>>& caps) const {
    Json j{{"captions", Json::array()}, {"clips", Json::array()}};
    std::set<std::string> used;
    for (const auto& [id, w] : caps) {
      j["captions"].push_back({{"clipId", id}, {"words", asr::words_to_json(w)}});
      if (!used.insert(id).second) continue;
      const Clip& c = clip(id);
      j["clips"].push_back({{"clipId", id}, {"startFl", c.start_fl}, {"durationFl", c.duration_fl()},
                            {"srcInFl", c.src_in_fl}, {"srcOutFl", c.src_out_fl}, {"fromFl", c.start_fl},
                            {"toFl", c.end_fl()}});
    }
    return j;
  }
  void apply_three() {
    const Json r = ok({{"cmd", "captions.apply"},
                       {"asr", asr({{a_, words("anh ơi em", S)}, {a_, words("đói quá", 8 * S)}, {b_, words("mày ở đâu", 12 * S)}})}});
    EXPECT_EQ(r["count"], 3);
  }
  Json view() const {
    Json out;
    ac_result code = AC_OK;
    std::string err;
    EXPECT_TRUE(session_.query("captions", &out, &code, &err)) << err;
    return out;
  }
  std::string shape() const {  // "text@start-end" in tenths of a second
    std::string s;
    for (const Json& c : view())
      s += c["text"].get<std::string>() + "@" + std::to_string(c["startFl"].get<int64_t>() * 10 / S) + "-" +
           std::to_string(c["endFl"].get<int64_t>() * 10 / S) + ";";
    return s;
  }
  std::string a_, b_;
};

TEST_F(Captions, ApplyIsOneUndoStepAndReplaces) {
  apply_three();
  EXPECT_EQ(shape(), "anh ơi em@10-17;đói quá@80-85;mày ở đâu@120-127;");
  std::string err;
  ASSERT_EQ(session_.undo(&err), AC_OK);
  EXPECT_TRUE(view().empty());
  ASSERT_EQ(session_.redo(&err), AC_OK);
  // Again for clip A only: B keeps its caption, an edited one can stay.
  ok({{"cmd", "captions.update"}, {"clipId", view()[0]["id"]}, {"text", "Anh ơi em"}});
  Json r = ok({{"cmd", "captions.apply"}, {"keepEdited", true},
               {"asr", asr({{a_, words("anh ơi", S)}, {a_, words("no", 5 * S)}})}});
  EXPECT_EQ(r["dropped"], 1);
  EXPECT_EQ(shape(), "Anh ơi em@10-17;no@50-52;mày ở đâu@120-127;");
  r = ok({{"cmd", "captions.apply"}, {"asr", asr({{a_, words("anh ơi", S)}})}});
  EXPECT_EQ(shape(), "anh ơi@10-15;mày ở đâu@120-127;");
  EXPECT_EQ(doc()->tracks.size(), 2u);  // one subtitle track
}

TEST_F(Captions, ApplySkipsClipsChangedMeanwhile) {
  const Json result = asr({{a_, words("một", S)}, {b_, words("hai", 12 * S)}});
  ok({{"cmd", "clip.trim"}, {"clipId", a_}, {"edge", "end"}, {"deltaFl", -2 * S}});
  const Json r = ok({{"cmd", "captions.apply"}, {"asr", result}});
  EXPECT_EQ(r["staleClipIds"], Json::array({a_}));
  EXPECT_EQ(shape(), "hai@100-102;");  // B moved 2 s to the left meanwhile
  fails({{"cmd", "captions.apply"}, {"asr", Json::object()}}, AC_ERR_INVALID_ARGUMENT, "bad_command");
}

TEST_F(Captions, FollowTheirClip) {
  apply_three();
  const std::string all = shape();
  // Moving B before A.
  ok({{"cmd", "clip.move"}, {"clipId", b_}, {"trackId", track_of(b_)}, {"toFl", 0}, {"atFl", 0}, {"index", 0}});
  if (main_order().front() == b_) EXPECT_EQ(shape(), "mày ở đâu@20-27;anh ơi em@110-117;đói quá@180-185;");
  std::string err;
  if (shape() != all) ASSERT_EQ(session_.undo(&err), AC_OK);
  ASSERT_EQ(shape(), all);
  // Trimming the start of A: cut away, shortened or moved.
  ok({{"cmd", "clip.trim"}, {"clipId", a_}, {"edge", "start"}, {"deltaFl", S * 3 / 10 * 4 + F30 * 2}});
  const Json v = view();
  ASSERT_EQ(v.size(), 3u) << shape();
  EXPECT_EQ(v[0]["startFl"], 0);
  EXPECT_EQ(v[0]["text"], "ơi em");
  ASSERT_EQ(session_.undo(&err), AC_OK);
  // Deleting A takes its captions along and pulls B's.
  ok({{"cmd", "clip.delete"}, {"clipId", a_}});
  EXPECT_EQ(shape(), "mày ở đâu@20-27;");
  ASSERT_EQ(session_.undo(&err), AC_OK);
  EXPECT_EQ(shape(), all);
  // Splitting inside a caption shares its words; the parts stay with their clips.
  const std::string right = ok({{"cmd", "clip.split"}, {"clipId", a_}, {"atFl", S + S / 4}})["rightId"];
  EXPECT_EQ(shape(), "anh@10-12;ơi em@12-17;đói quá@80-85;mày ở đâu@120-127;");
  ok({{"cmd", "clip.delete"}, {"clipId", a_}});
  EXPECT_EQ(shape(), "ơi em@0-5;đói quá@67-72;mày ở đâu@107-115;");
  EXPECT_FALSE(right.empty());
}

TEST_F(Captions, ManualOnesStayAtTheirTime) {
  apply_three();
  ok({{"cmd", "captions.add"}, {"text", "ghi chú"}, {"startFl", 15 * S}, {"endFl", 16 * S}});
  ok({{"cmd", "clip.delete"}, {"clipId", a_}});
  EXPECT_EQ(shape(), "mày ở đâu@20-27;ghi chú@150-160;");
  // Deleting a caption and a clip in one command: the others still follow.
  const std::string cap = view()[0]["id"];
  ok({{"cmd", "clip.delete"}, {"clipIds", {cap}}});
  EXPECT_EQ(shape(), "ghi chú@150-160;");
}

TEST_F(Captions, EditTextKeepsOrEstimatesTimes) {
  apply_three();
  const std::string id = view()[0]["id"];
  ok({{"cmd", "captions.update"}, {"clipId", id}, {"text", "em ơi anh"}});
  Json c = view()[0];
  EXPECT_EQ(c["words"][1]["startFl"], S / 4);
  EXPECT_FALSE(c["estimated"]);
  ok({{"cmd", "captions.update"}, {"clipId", id}, {"text", "em nghiêng"}});
  c = view()[0];
  EXPECT_TRUE(c["estimated"]);
  EXPECT_EQ(c["words"].size(), 2u);
  EXPECT_LT(c["words"][1]["startFl"].get<int64_t>(), S / 4);  // 2 of 9 letters
  // Longer: the words stretch.
  ok({{"cmd", "captions.update"}, {"clipId", id}, {"endFl", S + S * 3 / 2}});
  EXPECT_EQ(view()[0]["words"][1]["endFl"], S * 3 / 2);
  fails({{"cmd", "captions.update"}, {"clipId", id}, {"endFl", 9 * S}}, AC_ERR_INVALID_ARGUMENT, "caption_overlap");
  fails({{"cmd", "captions.update"}, {"clipId", id}, {"text", "  "}}, AC_ERR_INVALID_ARGUMENT, "empty_text");
  fails({{"cmd", "captions.update"}, {"clipId", a_}, {"text", "x"}}, AC_ERR_INVALID_ARGUMENT, "not_caption");
  // Edge dragged on the timeline: same stretching.
  ok({{"cmd", "clip.trim"}, {"clipId", id}, {"edge", "end"}, {"deltaFl", -S / 2}});
  EXPECT_EQ(view()[0]["words"][1]["endFl"], S);
}

TEST_F(Captions, SplitAndMerge) {
  apply_three();
  const std::string id = view()[0]["id"];
  const Json r = ok({{"cmd", "captions.split"}, {"clipId", id}, {"wordIndex", 1}});
  EXPECT_EQ(shape(), "anh@10-12;ơi em@12-17;đói quá@80-85;mày ở đâu@120-127;");
  fails({{"cmd", "captions.split"}, {"clipId", id}, {"wordIndex", 1}}, AC_ERR_INVALID_ARGUMENT, "bad_split");
  fails({{"cmd", "captions.merge"}, {"clipIds", {id, view()[2]["id"]}}}, AC_ERR_INVALID_ARGUMENT, "not_adjacent");
  ok({{"cmd", "captions.merge"}, {"clipIds", {id, r["rightId"]}}});
  EXPECT_EQ(shape(), "anh ơi em@10-17;đói quá@80-85;mày ở đâu@120-127;");
  ok({{"cmd", "captions.merge"}, {"clipIds", {id, view()[1]["id"]}}});
  EXPECT_EQ(view()[0]["words"][3]["startFl"], 7 * S);
}

TEST_F(Captions, FindAndReplace) {
  apply_three();
  Json r = ok({{"cmd", "captions.replace"}, {"find", "doi"}, {"replace", "no"}});
  EXPECT_EQ(r["replaced"], 0);
  r = ok({{"cmd", "captions.replace"}, {"find", "DOI"}, {"replace", "no"}, {"ignoreAccents", true}});
  EXPECT_EQ(r["replaced"], 1);
  EXPECT_EQ(view()[1]["text"], "no quá");
  ok({{"cmd", "captions.replace"}, {"find", "no quá"}, {"replace", ""}});
  EXPECT_EQ(view().size(), 2u);
}

TEST_F(Captions, SrtRoundTripAndBadLines) {
  apply_three();
  Json out;
  ac_result code = AC_OK;
  std::string err;
  ASSERT_TRUE(session_.query("captions.srt", &out, &code, &err));
  const std::string srt = out["srt"];
  EXPECT_EQ(srt.rfind("1\r\n00:00:01,000 --> 00:00:01,767\r\nanh ơi em\r\n\r\n2\r\n", 0), 0u) << srt;
  const std::string before = shape();
  ok({{"cmd", "captions.import_srt"}, {"srt", "\xEF\xBB\xBF" + srt}});
  EXPECT_EQ(shape(), before);
  EXPECT_EQ(view()[0]["source"], "srt");
  const Json r = ok({{"cmd", "captions.import_srt"},
                     {"srt", "1\n00:00:01,000 --> 00:00:02,000\n<i>xin</i>\nchào\n\n2\nrác --> 3\nx\n\n3\n00:00:03.500 --> 00:00:04.000\nđây"}});
  EXPECT_EQ(r["errorLines"], Json::array({7}));
  EXPECT_EQ(shape(), "xin chào@10-20;đây@35-40;");
  fails({{"cmd", "captions.import_srt"}, {"srt", "hello"}}, AC_ERR_INVALID_ARGUMENT, "bad_srt");
  EXPECT_EQ(view().size(), 2u);  // a bad file changes nothing
}

TEST_F(Captions, NamesLookAndSaving) {
  apply_three();
  ok({{"cmd", "captions.update"}, {"clipId", view()[0]["id"]}, {"text", "anh pew pew"}});
  EXPECT_EQ(ok({{"cmd", "captions.apply_names"}})["fixed"], 1);
  EXPECT_EQ(view()[0]["text"], "anh PewPew");
  ok({{"cmd", "captions.set_look"}, {"look", {{"font", {{"family", "Baloo 2"}, {"weight", 700}}}}}});
  const Document again = document_from_json(to_json(*doc()));
  EXPECT_EQ(captions_view(again), view());
  for (const auto& c : again.tracks[1]->items) EXPECT_EQ(c->text["font"]["family"], "Baloo 2");
  ok({{"cmd", "captions.clear"}});
  EXPECT_EQ(doc()->tracks.size(), 1u);
}

TEST_F(Captions, ThousandsStayFast) {
  std::vector<std::pair<std::string, std::vector<Word>>> caps;
  const std::string big = append(add_video("big", 3600 * S));
  for (int i = 0; i < 3000; ++i) caps.emplace_back(big, words("một hai ba", 20 * S + i * S));
  const Json in = asr(caps);
  EXPECT_EQ(ok({{"cmd", "captions.apply"}, {"asr", in}})["count"], 3000);
  const auto t0 = std::chrono::steady_clock::now();
  ok({{"cmd", "clip.delete"}, {"clipId", a_}});
  const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
#ifdef NDEBUG  // debug builds are several times slower and depend on the load (BUG-006)
  EXPECT_LT(ms, 1500);
#endif
  EXPECT_EQ(view()[0]["startFl"], 10 * S);
  RecordProperty("delete_ms", static_cast<int>(ms));
}

}  // namespace
}  // namespace ac::model
