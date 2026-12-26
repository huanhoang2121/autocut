// Rules of automatic talkshow editing (F-063), on made-up transcripts.
#include <gtest/gtest.h>

#include <algorithm>
#include <chrono>
#include <cstdlib>
#include <functional>
#include <iostream>
#include <random>
#include <set>
#include <string>
#include <vector>

#include "asr/words.h"
#include "talkshow/rules.h"
#include "talkshow_test_util.h"
#include "text/unicode.h"

using ac::testing::Live;
using namespace ac::talkshow;

namespace {

constexpr int64_t S = ac::core::kFlicksPerSecond;
constexpr int64_t MS = ac::core::kFlicksPerMillisecond;

std::vector<const Proposal*> of(const Result& r, const std::string& list) {
  std::vector<const Proposal*> out;
  for (const Proposal& p : r.proposals)
    if (p.list == list) out.push_back(&p);
  return out;
}

const Proposal* reason(const Result& r, const std::string& why) {
  for (const Proposal& p : r.proposals)
    if (p.reason == why) return &p;
  return nullptr;
}

std::string text(const Live& l, int64_t a, int64_t b) {
  std::string s;
  for (const auto& w : l.words)
    if (w.start_fl < b && w.end_fl > a) s += (s.empty() ? "" : " ") + w.text;
  return s;
}

bool inside_a_word(const Live& l, int64_t t) {
  return std::any_of(l.words.begin(), l.words.end(), [&](const Word& w) { return t > w.start_fl && t < w.end_fl; });
}

void expect_no_cut_words(const Live& l, const Result& r) {
  for (const Proposal& p : r.proposals) {
    EXPECT_LT(p.range.a, p.range.b);
    EXPECT_GE(p.range.a, 0);
    EXPECT_LE(p.range.b, r.duration_fl);
    EXPECT_FALSE(inside_a_word(l, p.range.a)) << p.id;
    EXPECT_FALSE(inside_a_word(l, p.range.b)) << p.id;
    int64_t at = p.range.a, cut = 0;
    for (const Cut& c : p.cuts) {
      EXPECT_GE(c.range.a, at);
      EXPECT_LT(c.range.a, c.range.b);
      EXPECT_LE(c.range.b, p.range.b);
      EXPECT_FALSE(inside_a_word(l, c.range.a)) << p.id;
      EXPECT_FALSE(inside_a_word(l, c.range.b)) << p.id;
      at = c.range.b;
      cut += c.range.b - c.range.a;
    }
    EXPECT_EQ(p.duration_fl, p.range.b - p.range.a - cut);
  }
  int64_t at = 0;
  for (const Range& x : r.long_ranges) {
    EXPECT_GE(x.a, at);
    EXPECT_LT(x.a, x.b);
    EXPECT_FALSE(inside_a_word(l, x.a));
    EXPECT_FALSE(inside_a_word(l, x.b));
    at = x.b;
  }
}

// A question with a full answer.
Live& ask(Live& l, const std::string& question, double answer_sec = 45) {
  return l.say("Tèo đã donate 50 nghìn.").pause(0.5).say(question).pause(1).chat(answer_sec).pause(2);
}

const char* const kQuestion = "Anh có nên nghỉ việc để học thêm không ạ?";

}  // namespace

// --- Rule 1, 3, 4, 5: a question and its answer -------------------------------
TEST(TalkshowRules, QuestionWithAnswer) {  // TC-F-063-11, 13, 14
  Live l;
  l.pause(2);
  ask(l, kQuestion);
  ask(l, "Em nên mua xe gì để đi làm xa thế nào ạ?");
  const Result r = l.propose();
  const auto main = of(r, "main");
  ASSERT_EQ(main.size(), 2u);
  const Proposal& p = *main[0];
  EXPECT_TRUE(p.selected);
  EXPECT_TRUE(p.flags.empty()) << to_json(r).dump(1);
  EXPECT_EQ(p.question_text, kQuestion);
  EXPECT_EQ(p.title, "Anh có nên nghỉ việc để học thêm không?");
  // The donation is not in the clip; it starts 0.25 to 0.55 s before the question.
  EXPECT_EQ(text(l, p.range.a, p.range.a + S), "Anh có nên");
  EXPECT_NEAR(static_cast<double>(p.question.a - p.range.a) / S, 0.4, 0.16);
  // 1 s after the last word of the answer.
  const std::string all = text(l, p.range.a, p.range.b);
  EXPECT_EQ(all.substr(all.size() - 4), "vui.");
  const auto next = std::find_if(l.words.begin(), l.words.end(), [&](const Word& w) { return w.start_fl >= p.range.b; });
  ASSERT_NE(next, l.words.end());
  EXPECT_EQ(next->text, "Tèo");
  EXPECT_NEAR(static_cast<double>(p.range.b - std::prev(next)->end_fl) / S, 1.0, 0.16);
  EXPECT_EQ(p.id, "q_2000");
  EXPECT_TRUE(r.has_speech);
  EXPECT_TRUE(r.warnings.empty());
  expect_no_cut_words(l, r);
}

TEST(TalkshowRules, EveryStrongAndWeakSignOpensAQuestion) {  // TC-F-063-11
  for (const std::string& sign : default_rules().question_strong) {
    Live l;
    l.pause(1).say("Bình " + sign + " em muốn đổi nghề khác bây giờ có được không ạ.").pause(1).chat(40);
    EXPECT_EQ(of(l.propose(), "main").size(), 1u) << sign;
  }
  for (const std::string& sign : default_rules().question_weak) {
    Live l;
    l.pause(1).say(sign == "?" ? "Em học nghề đó à?" : "Em học nghề đó " + sign + ".").pause(1).chat(40);
    EXPECT_EQ(of(l.propose(), "main").size(), 1u) << sign;
  }
  Live none;
  none.pause(1).say("Hôm nay trời mưa to.").pause(1).chat(40);
  EXPECT_TRUE(of(none.propose(), "main").empty());
  // The lists can be changed.
  Rules r = default_rules();
  r.question_weak.push_back("trời mưa");
  EXPECT_EQ(of(none.propose(r), "main").size(), 1u);
}

TEST(TalkshowRules, CloseOpeningsAreOneQuestion) {  // TC-F-063-11
  const auto live = [](double apart) {
    Live l;
    l.pause(1).say("Anh ơi em nên học gì ạ?");
    l.chat(apart - 5);
    while (l.now() < static_cast<int64_t>((apart + 1 - 0.01) * S)) l.pause(0.1);
    l.say("Anh ơi em nên làm gì ạ?").pause(1).chat(40);
    return l;
  };
  Live near = live(15), far = live(25);
  const Result one = near.propose(), two = far.propose();
  ASSERT_EQ(of(one, "main").size(), 1u);
  EXPECT_EQ(of(one, "main")[0]->question_text, "em nên học gì ạ?");
  EXPECT_EQ(one.proposals.size(), 1u);
  EXPECT_EQ(of(two, "main").size() + of(two, "short").size(), 2u);
}

TEST(TalkshowRules, RhetoricalQuestionDoesNotSplitTheAnswer) {  // rule 3
  Live l;
  l.pause(1).say("Tèo đã donate 20k.").pause(0.4).say(kQuestion).pause(1);
  l.chat(30).say("Mình phải tự lo cho mình trước, đúng không anh?").pause(0.5).chat(15);
  l.say("Vậy thì phải làm thế nào?").pause(0.6).chat(20).say("Chốt lại là cứ học tiếp đi.").pause(3);
  ask(l, "Em muốn mở quán ăn thì có nên không ạ?");
  const Result r = l.propose();
  const auto main = of(r, "main");
  ASSERT_EQ(main.size(), 2u) << to_json(r).dump(1);
  EXPECT_TRUE(main[0]->cuts.empty());
  EXPECT_NE(text(l, main[0]->range.a, main[0]->range.b).find("cứ học tiếp đi."), std::string::npos);
  // After a real pause it is a new question when a viewer could have asked it.
  const auto after_pause = [](const char* asked) {
    Live m;
    m.pause(1).say(kQuestion).pause(1).chat(40).pause(1.6).say(asked).pause(1).chat(40);
    return of(m.propose(), "main").size();
  };
  EXPECT_EQ(after_pause("Thế thì em phải làm thế nào ạ?"), 2u);
  EXPECT_EQ(after_pause("Vậy thì phải làm thế nào?"), 1u);
  EXPECT_EQ(after_pause("Mày hiểu không?"), 1u);
  EXPECT_EQ(after_pause("Anh em thấy thế nào ạ?"), 1u);
}

// Recognisers write the voice of the donation in many ways, in the middle of
// the answer before it.
TEST(TalkshowRules, DonationHeardWrongInsideASentence) {
  for (const char* paid : {"đã đô thị 50.000 đồng cho bạn.", "đã đô hết năm mươi nghìn đồng cho bản.", "đã 100.000 đồng cho bạn,"}) {
    Live l;
    l.pause(1);
    ask(l, kQuestion);
    l.say("Nói chung là phải cố thôi, Bình Minh").say(paid).say("Em chào anh, em nên mua nhà hay thuê nhà ạ?").pause(1).chat(40);
    const Result r = l.propose();
    const auto main = of(r, "main");
    ASSERT_EQ(main.size(), 2u) << paid << to_json(r).dump(1);
    const std::string first = text(l, main[0]->range.a, main[0]->range.b), second = text(l, main[1]->range.a, main[1]->range.b);
    EXPECT_NE(first.find("phải cố thôi,"), std::string::npos) << first;
    EXPECT_EQ(first.find("đồng cho"), std::string::npos) << first;
    EXPECT_EQ(second.find("đồng cho"), std::string::npos) << second;
    EXPECT_NE(second.find("nên mua nhà"), std::string::npos) << second;
    expect_no_cut_words(l, r);
  }
}

TEST(TalkshowRules, MessagesOfViewersInsideASentence) {
  const auto count = [](const char* said) {
    Live l;
    l.pause(1).say(kQuestion).pause(1).chat(40).say(said).pause(1).chat(40);
    const Result r = l.propose();
    expect_no_cut_words(l, r);
    return of(r, "main").size();
  };
  EXPECT_EQ(count("À nói rồi, chú ơi, cho cháu hỏi nên học trường nào ạ?"), 2u);
  EXPECT_EQ(count("Em năm nay 26 tuổi muốn đổi nghề thì nên làm gì ạ?"), 2u);
  EXPECT_EQ(count("Người ta bảo là cô chú ơi, cháu xin phép dừng lại."), 1u);  // told by the host
  EXPECT_EQ(count("Nếu như em 26 tuổi thì cũng chưa muộn."), 1u);
}

// What was cut off to keep a clip within 3 minutes is searched and listed too.
TEST(TalkshowRules, NothingIsLostBehindAShortenedAnswer) {
  Live l;
  l.pause(1).say(kQuestion).pause(1).chat(150).pause(2).chat(20);
  const int64_t lost = l.now();
  l.chat(60).pause(2);
  ask(l, "Em muốn mở quán ăn thì có nên không ạ?");
  const Result r = l.propose();
  EXPECT_TRUE(std::any_of(r.proposals.begin(), r.proposals.end(), [&](const Proposal& p) { return p.range.a <= lost && p.range.b > lost; }));
}

TEST(TalkshowRules, AnswerEndsWhenTheHostMovesOnOrIsSilent) {
  const auto end_of = [](const std::function<void(Live&)>& then) {
    Live l;
    l.pause(1).say(kQuestion).pause(1).chat(40);
    const int64_t over = l.now();
    then(l);
    l.chat(40);
    const Result r = l.propose();
    const auto main = of(r, "main");
    return main.empty() ? false : main[0]->range.b < over + 2 * S;
  };
  EXPECT_TRUE(end_of([](Live& l) { l.pause(1).say("Rồi tiếp tục này."); }));
  EXPECT_TRUE(end_of([](Live& l) { l.pause(6); }));
  EXPECT_FALSE(end_of([](Live& l) { l.pause(1).say("Trái đất nó vẫn tiếp tục quay."); }));
  EXPECT_FALSE(end_of([](Live& l) { l.pause(3); }));
}

TEST(TalkshowRules, MessageReadAgainStartsWhereItIsReadInFull) {
  Live l;
  l.pause(1).say("Em 25 tuổi công việc ổn định.").pause(0.5).say("Từ từ đã nhanh quá.").chat(18);
  const int64_t again = l.now();
  l.pause(1).say("Em 25 tuổi công việc ổn định nhưng muốn đổi nghề, anh có lời khuyên gì không ạ?").pause(1).chat(40);
  const Result r = l.propose();
  const auto main = of(r, "main");
  ASSERT_EQ(main.size(), 1u) << to_json(r).dump(1);
  EXPECT_GE(main[0]->range.a, again);
}

TEST(TalkshowRules, HeadLeavesOutWhatIsNotTheQuestion) {  // TC-F-063-13, rule 4
  const std::pair<const char*, const char*> cases[] = {
      {"Nguyễn Văn Tèo đã donate 50 nghìn đồng.", "Làm"},
      {"Tèo đã donate 100.000 đồng với lời nhắn là", "Làm"},
      {"Tèo đã ủng hộ năm mươi nghìn.", "Làm"},
      {"Nội dung chứa từ khóa không hợp lệ.", "Làm"},
      {"Nội dung chứa từ khóa không hợp lệ. Chú Pew ơi,", "Làm"},
      {"Tèo đã donate 20k. Dạ em chào anh ơi ờ", "Làm"},
      {"À ờ chú ơi", "Làm"},
  };
  for (const auto& [before, first] : cases) {
    Live l;
    l.pause(1).say(before).pause(0.3).say("Làm sao để hết buồn hả anh?").pause(1).chat(40);
    const Result r = l.propose();
    ASSERT_EQ(of(r, "main").size(), 1u) << before;
    const Proposal& p = *of(r, "main")[0];
    EXPECT_EQ(p.question_text.substr(0, std::string(first).size()), first) << before << " -> " << p.question_text;
    EXPECT_EQ(p.title, "Làm sao để hết buồn hả anh?") << before;
    expect_no_cut_words(l, r);
  }
  // Without a pause in front the clip starts at the end of the word before.
  Live tight;
  tight.pause(1).say("Anh ơi", 0.25, 0).say("em nên học gì ạ?").pause(1).chat(40);
  const Result r = tight.propose();
  ASSERT_EQ(of(r, "main").size(), 1u);
  EXPECT_EQ(of(r, "main")[0]->range.a, tight.words[1].end_fl);
}

TEST(TalkshowRules, TailLeavesOutTrailingWords) {  // TC-F-063-14, rule 5
  Live l;
  l.pause(1).say(kQuestion).pause(1).chat(40).say("Thế là xong chuyện.").pause(1).say("Đấy.").pause(1).say("Ok thôi.").pause(1).say("Rồi.").pause(1);
  ask(l, "Em nên mua xe gì thế nào ạ?");
  const Proposal p = *of(l.propose(), "main").at(0);
  const std::string all = text(l, p.range.a, p.range.b);
  EXPECT_EQ(all.substr(all.size() - std::string("chuyện.").size()), "chuyện.");
  EXPECT_FALSE(p.has_flag("estimated_edge"));
}

TEST(TalkshowRules, EndTouchesTheNextSentence) {  // TC-F-063-15
  Live l;
  l.pause(1).say(kQuestion).pause(1).chat(40).say("Thế là xong chuyện.", 0.25, 0.05).say("Anh ơi em nên làm gì ạ?").pause(1).chat(40);
  const Result r = l.propose();
  ASSERT_EQ(of(r, "main").size(), 2u);
  EXPECT_TRUE(of(r, "main")[0]->has_flag("end_touches_next"));
  EXPECT_FALSE(of(r, "main")[1]->has_flag("end_touches_next"));
  expect_no_cut_words(l, r);
}

TEST(TalkshowRules, EdgesSitInDipsAndSayWhenTheyAreGuessed) {  // rule 5
  Live l;
  l.pause(2);
  ask(l, kQuestion);
  // A click right where the edge would be: it moves to the quiet next to it.
  const Proposal plain = *of(l.propose(), "main").at(0);
  const auto f = static_cast<size_t>(plain.range.a / Live::kStep);
  for (size_t i = f - 4; i < f + 5; ++i) l.measures.loud[i] = 50;
  const Proposal moved = *of(l.propose(), "main").at(0);
  EXPECT_NE(moved.range.a, plain.range.a);
  EXPECT_LE(std::llabs(moved.range.a - plain.range.a), 150 * MS);
  EXPECT_FALSE(moved.has_flag("estimated_edge"));
  // Constant sound around the edge: no dip.
  for (size_t i = f - 40; i < f + 38; ++i) l.measures.loud[i] = 42;
  EXPECT_TRUE(of(l.propose(), "main").at(0)->has_flag("estimated_edge"));
}

// --- Rule 5: length --------------------------------------------------------------
TEST(TalkshowRules, LongAnswerEndsAtTheLastThoughtWithin3Minutes) {  // TC-F-063-16
  Live l;
  l.pause(1).say(kQuestion).pause(1);
  l.chat(60).say("Ý thứ nhất là vậy.").pause(2).chat(60).say("Ý thứ hai là vậy.").pause(2).chat(90).say("Ý thứ ba là vậy.").pause(2);
  const Result r = l.propose();
  const Proposal& p = *of(r, "main").at(0);
  EXPECT_LE(p.duration_fl, 180 * S);
  EXPECT_FALSE(p.has_flag("over_3_min"));
  const std::string all = text(l, p.range.a, p.range.b);
  EXPECT_NE(all.find("thứ hai là vậy."), std::string::npos);
  EXPECT_EQ(all.find("thứ ba"), std::string::npos);
}

TEST(TalkshowRules, StoryWithoutAnEndStaysWholeAndIsFlagged) {  // TC-F-063-16
  Live l;
  l.pause(1).say(kQuestion).pause(1).chat(290).pause(3);
  const Result r = l.propose();
  const Proposal& p = *of(r, "main").at(0);
  EXPECT_GT(p.duration_fl, 285 * S);
  EXPECT_TRUE(p.has_flag("over_3_min"));
  EXPECT_TRUE(p.selected);
}

TEST(TalkshowRules, ShortOnesAreNotPreselected) {  // TC-F-063-16, 19
  const auto with = [](double sec) {
    Live l;
    l.pause(1).say(kQuestion).pause(1).chat(sec).pause(3);
    return l.propose();
  };
  const Result chat = with(10), brief = with(20), full = with(35);
  ASSERT_NE(reason(chat, "short_chat"), nullptr);
  EXPECT_FALSE(reason(chat, "short_chat")->selected);
  ASSERT_EQ(of(brief, "short").size(), 1u);
  EXPECT_FALSE(of(brief, "short")[0]->selected);
  EXPECT_EQ(of(brief, "short")[0]->not_selected, "short");
  EXPECT_EQ(of(full, "main").size(), 1u);
}

// --- Rule 6: cuts ------------------------------------------------------------------
TEST(TalkshowRules, InterruptionIsCutOut) {  // TC-F-063-14, 17
  Live l;
  l.pause(1).say("Tèo đã donate 20k.").pause(0.4).say("Em có nên học lái máy cày không ạ?").pause(1).chat(40).say("Lái máy cày vui lắm.").pause(1);
  const int64_t from = l.now();
  l.say("Tí đã donate 10k.").pause(0.4).say("Chúc anh ngủ ngon.").pause(1).say("Cảm ơn Tí nhiều.").pause(1);
  const int64_t to = l.now();
  l.say("Rồi quay lại câu chuyện máy cày.").pause(0.5).chat(20).say("Cứ thử đi em.").pause(3);
  const Result r = l.propose();
  ASSERT_EQ(of(r, "main").size(), 1u) << to_json(r).dump(1);
  const Proposal& p = *of(r, "main")[0];
  ASSERT_EQ(p.cuts.size(), 1u);
  EXPECT_EQ(p.cuts[0].reason, "donate");
  EXPECT_LE(p.cuts[0].range.a, from);
  EXPECT_GE(p.cuts[0].range.a, from - S);
  EXPECT_LE(p.cuts[0].range.b, to);
  EXPECT_GE(p.cuts[0].range.b, to - S);
  EXPECT_NE(text(l, p.range.a, p.range.b).find("Cứ thử đi em."), std::string::npos);
  EXPECT_EQ(text(l, p.cuts[0].range.a, p.cuts[0].range.b), "Tí đã donate 10k. Chúc anh ngủ ngon. Cảm ơn Tí nhiều.");
  expect_no_cut_words(l, r);
}

TEST(TalkshowRules, SideQuestionAndReplayAreCutOut) {  // TC-F-063-17
  Live l;
  l.pause(1).say("Anh ơi em có nên học lái máy cày không ạ?").pause(1).chat(40).pause(1);
  l.say("Anh ơi mấy giờ rồi ạ?").pause(0.5).say("Chín giờ nhé.").pause(1).say("Nãy đang nói tới đâu nhỉ.").pause(0.5).chat(20);
  l.say("Để anh đọc lại câu hỏi.").pause(0.9).say("Em có nên học lái máy cày không ạ?").pause(1).chat(15).pause(3);
  const Result r = l.propose();
  ASSERT_EQ(of(r, "main").size(), 1u) << to_json(r).dump(1);
  const Proposal& p = *of(r, "main")[0];
  ASSERT_EQ(p.cuts.size(), 2u);
  EXPECT_EQ(p.cuts[0].reason, "side_question");
  EXPECT_EQ(p.cuts[1].reason, "replay");
  EXPECT_EQ(text(l, p.cuts[1].range.a, p.cuts[1].range.b), "Để anh đọc lại câu hỏi. Em có nên học lái máy cày không ạ?");
  expect_no_cut_words(l, r);
}

TEST(TalkshowRules, DonationWithoutAReturnIsTheNextQuestion) {  // rule 3 against 6
  Live l;
  l.pause(1);
  ask(l, "Em có nên học lái máy cày không ạ?", 40);
  ask(l, "Em bán nhà để đi du lịch được không ạ?", 40);
  const Result r = l.propose();
  EXPECT_EQ(of(r, "main").size(), 2u);
  for (const Proposal* p : of(r, "main")) EXPECT_TRUE(p->cuts.empty());
}

TEST(TalkshowRules, TinyCutIsLeftAlone) {  // rule 6
  Live l;
  l.pause(1).say(kQuestion).pause(1).chat(30).say("Đọc lại câu.", 0.2, 0).say("Vui lắm mọi người.").pause(0.4).chat(20);
  const Result r = l.propose();
  EXPECT_TRUE(of(r, "main").at(0)->cuts.empty());
}

// --- Rule 7: songs -------------------------------------------------------------------
TEST(TalkshowRules, SongAsAnAnswer) {  // TC-F-063-18
  Live l;
  l.pause(1).say("Tèo đã donate 50k.").pause(0.4).say("Em vừa chia tay người yêu ạ.").pause(1).say("Buồn nhỉ.").pause(1);
  l.music(60);
  const int64_t end = l.now();
  l.pause(2).chat(12);
  const Result r = l.propose();
  ASSERT_EQ(of(r, "main").size(), 1u) << to_json(r).dump(1);
  const Proposal& p = *of(r, "main")[0];
  EXPECT_TRUE(p.has_flag("song"));
  EXPECT_FALSE(p.has_flag("unclear_question"));
  EXPECT_FALSE(p.has_flag("one_liner"));
  EXPECT_TRUE(p.selected);
  EXPECT_GE(p.range.b, end);
  EXPECT_LE(p.range.b, end + 2 * S);
  EXPECT_EQ(p.title, "Em vừa chia tay người yêu");
  expect_no_cut_words(l, r);
}

TEST(TalkshowRules, SongLaterWhenItWasAnnounced) {  // TC-F-063-18
  const auto live = [](const char* said) {
    Live l;
    l.pause(1).say("Anh ơi em buồn quá thì làm sao ạ?").pause(1).chat(20).say(said).pause(5).music(30).pause(3);
    return l.propose();
  };
  EXPECT_TRUE(of(live("Để anh tặng em một bài nhé."), "main").at(0)->has_flag("song"));
  EXPECT_FALSE(live("Thôi cứ ngủ đi nhé.").proposals.at(0).has_flag("song"));
}

TEST(TalkshowRules, LongSongLosesItsFirstPart) {  // TC-F-063-18
  Live l;
  l.pause(1).say("Anh ơi em buồn quá thì làm sao ạ?").pause(2);
  const int64_t song = l.now();
  l.music(240);
  const int64_t end = l.now();
  l.pause(3);
  const Result r = l.propose();
  const Proposal& p = *of(r, "main").at(0);
  ASSERT_EQ(p.cuts.size(), 1u);
  EXPECT_EQ(p.cuts[0].reason, "song");
  EXPECT_NEAR(static_cast<double>(p.cuts[0].range.a - song) / S, 0, 1.1);
  EXPECT_LE(p.duration_fl, 180 * S);
  EXPECT_GT(p.duration_fl, 175 * S);
  EXPECT_GE(p.range.b, end);
  EXPECT_FALSE(p.has_flag("over_3_min"));
  EXPECT_LE(p.question.b, p.cuts[0].range.a);
  expect_no_cut_words(l, r);
}

TEST(TalkshowRules, LyricsAndInventedPhrasesAreMusicToo) {  // TC-F-063-07, 18
  Live sung;
  sung.pause(1).say("Anh ơi em buồn quá thì làm sao ạ?").pause(3);
  sung.sing("Trời đêm nay sao sáng lung linh mình nhớ về một người xa mãi nơi chốn nào đó xa xôi", 1.1);
  const int64_t sung_end = sung.now();
  sung.pause(3).chat(10);
  const Result a = sung.propose();
  ASSERT_TRUE(a.proposals.at(0).has_flag("song")) << to_json(a).dump(1);
  EXPECT_GE(a.proposals[0].range.b, sung_end);
  EXPECT_LE(a.proposals[0].range.b, sung_end + 2 * S);
  expect_no_cut_words(sung, a);

  Live invented;
  invented.pause(1).say("Anh ơi em buồn quá thì làm sao ạ?").pause(3);
  for (int i = 0; i < 8; ++i) invented.say("Hãy subscribe cho kênh nhé.").pause(1.5);
  invented.pause(2);
  const Result b = invented.propose();
  ASSERT_TRUE(b.proposals.at(0).has_flag("song")) << to_json(b).dump(1);
  EXPECT_EQ(to_json(b).dump().find("subscribe"), std::string::npos);
  // Speech with its pauses is no song.
  Live talk;
  talk.pause(1).say(kQuestion).pause(1).chat(60);
  EXPECT_FALSE(talk.propose().proposals.at(0).has_flag("song"));
}

TEST(TalkshowRules, MusicThatAnswersNothingIsDropped) {  // TC-F-063-18, 19
  Live l;
  l.pause(1).say(kQuestion).pause(1).chat(40).pause(2).music(60).pause(2).chat(8).pause(2);
  ask(l, "Em nên mua xe gì thế nào ạ?");
  const Result r = l.propose();
  const Proposal* song = reason(r, "song_no_question");
  ASSERT_NE(song, nullptr) << to_json(r).dump(1);
  EXPECT_NEAR(static_cast<double>(song->duration_fl) / S, 60, 2);
  EXPECT_LE(of(r, "main").at(0)->range.b, song->range.a);
  EXPECT_EQ(of(r, "main").size(), 2u);
  EXPECT_NE(reason(r, "short_chat"), nullptr);
}

// --- Rule 2, 8: what is not proposed -------------------------------------------------
TEST(TalkshowRules, GameAndTalkByBrightness) {  // TC-F-063-09, 10, 19
  Live l;
  l.layout(90).pause(1).chat(100, "Bắn nó đi anh ơi được không ạ?");
  const int64_t talk = l.now();
  l.layout(8).pause(2).chat(40, "Quảng cáo áo thun nha mọi người.").pause(2);
  ask(l, kQuestion);
  l.layout(100).chat(12).layout(8);  // a clip on the screen: too short to be a game
  l.pause(2);
  ask(l, "Em nên mua xe gì thế nào ạ?");
  const int64_t vlog = l.now();
  l.say("Anh em muốn xem vlog thì ở lại nhé.").pause(1).chat(40);
  const int64_t over = l.now();
  l.layout(100).chat(60, "Ra chơi tiếp game này nha.");
  const Result r = l.propose();
  ASSERT_EQ(r.sections.size(), 3u) << to_json(r).dump(1);
  EXPECT_FALSE(r.sections[0].talk);
  EXPECT_TRUE(r.sections[1].talk);
  EXPECT_NEAR(static_cast<double>(r.sections[1].range.a - talk) / S, 0, 6);
  EXPECT_NEAR(static_cast<double>(r.sections[2].range.a - over) / S, 0, 6);
  EXPECT_FALSE(inside_a_word(l, r.sections[2].range.a));
  const auto main = of(r, "main");
  ASSERT_EQ(main.size(), 2u);
  EXPECT_EQ(r.talk.a, main[0]->range.a);
  EXPECT_LE(r.talk.b, vlog);
  EXPECT_GE(r.talk.b, main[1]->range.b);
  ASSERT_NE(reason(r, "game"), nullptr);
  ASSERT_NE(reason(r, "before_first"), nullptr);
  ASSERT_NE(reason(r, "after_end"), nullptr);
  EXPECT_LT(reason(r, "before_first")->range.a, main[0]->range.a);
  EXPECT_GE(reason(r, "after_end")->range.a, vlog - S);
  for (const Range& x : r.long_ranges) {
    EXPECT_GE(x.a, r.talk.a);
    EXPECT_LE(x.b, r.talk.b);
  }
  expect_no_cut_words(l, r);
  // Another threshold, another answer.
  Rules bright = default_rules();
  bright.dark_below = 200;
  EXPECT_EQ(l.propose(bright).sections.size(), 1u);
}

// Brightness as it is in real lives: noisy game with dark scene changes, talk
// with a bright moment now and then, a dark page that hovers around the limit.
TEST(TalkshowRules, NoisyBrightnessGivesWholeSections) {  // TC-F-063-09
  std::mt19937 random(5);
  const auto between = [&](int a, int b) { return static_cast<float>(a + static_cast<int>(random() % static_cast<unsigned>(b - a + 1))); };
  for (int round = 0; round < 25; ++round) {
    Measures m;
    const auto part = [&](int sec, const std::function<float(int)>& value) {
      for (int i = 0; i < sec / 5; ++i) m.luma.push_back(value(i));
    };
    part(1800, [&](int) { return random() % 6 == 0 ? between(4, 25) : between(45, 110); });
    part(1740, [&](int) { return random() % 25 == 0 ? between(27, 35) : between(9, 16); });
    int left = 0;
    bool dark = true;
    part(250, [&](int) {
      if (left-- <= 0) {  // dark for 15 to 25 s, bright for 20 to 40 s
        dark = !dark;
        left = static_cast<int>(dark ? random() % 3 + 2 : random() % 5 + 3);
      }
      return dark ? between(14, 24) : between(26, 52);
    });
    part(810, [&](int) { return random() % 25 == 0 ? between(27, 35) : between(9, 15); });
    part(210, [&](int) { return 59.0f; });
    m.duration_fl = static_cast<int64_t>(m.luma.size()) * kLumaStepFl;
    m.loud.assign(static_cast<size_t>(m.duration_fl / kLoudStepFl), 40);
    const std::vector<Word> silent;
    Input in;
    in.words = &silent;
    in.measures = &m;
    const Result r = propose(in, default_rules());
    ASSERT_EQ(r.sections.size(), 5u) << round;
    const double edges[] = {1800, 3540, 3790, 4600};
    // Lone bright samples next to an edge, and a dark piece of the page next to
    // the talk, look like the other side.
    const double slack[] = {25, 25, 45, 25};
    for (size_t i = 0; i < 4; ++i) {
      EXPECT_EQ(r.sections[i].talk, i % 2 == 1);
      EXPECT_NEAR(static_cast<double>(r.sections[i].range.b) / S, edges[i], slack[i]) << round;
    }
  }
}

TEST(TalkshowRules, ADimPictureForAMinuteIsStillTalk) {
  Measures m;
  m.luma.assign(240, 14);
  for (size_t i = 100; i < 108; ++i) m.luma[i] = 25.0f + static_cast<float>(i % 4) * 4;  // 40 s just over the limit
  m.duration_fl = static_cast<int64_t>(m.luma.size()) * kLumaStepFl;
  const std::vector<Word> silent;
  Input in;
  in.words = &silent;
  in.measures = &m;
  EXPECT_EQ(propose(in, default_rules()).sections.size(), 1u);
  for (size_t i = 100; i < 108; ++i) m.luma[i] = 90;
  EXPECT_EQ(propose(in, default_rules()).sections.size(), 3u);
}

TEST(TalkshowRules, NothingIsTakenFromAGapInTheTalk) {
  Live l;
  l.pause(1);
  ask(l, kQuestion, 80);
  const int64_t a = l.now();
  l.layout(80).chat(20).say("Anh ơi cái này là gì vậy ạ?").pause(1).chat(80).pause(1).layout(5);
  const int64_t b = l.now();
  l.pause(1);
  ask(l, "Em nên mua xe gì thế nào ạ?", 80);
  const Result r = l.propose();
  ASSERT_EQ(r.sections.size(), 3u);
  EXPECT_LT(r.talk.a, a);
  EXPECT_GT(r.talk.b, b);
  ASSERT_EQ(of(r, "main").size(), 2u);
  const auto apart = [&](const Range& x) { return x.b <= r.sections[1].range.a + 2 * S || x.a >= r.sections[1].range.b - 2 * S; };
  EXPECT_NEAR(static_cast<double>(r.sections[1].range.a - a) / S, 0, 8);
  EXPECT_NEAR(static_cast<double>(r.sections[1].range.b - b) / S, 0, 8);
  for (const Proposal* p : of(r, "main")) EXPECT_TRUE(apart(p->range));
  EXPECT_EQ(r.long_ranges.size(), 2u);
  for (const Range& x : r.long_ranges) EXPECT_TRUE(apart(x));
  expect_no_cut_words(l, r);
}

TEST(TalkshowRules, NoTalkLayout) {  // rule 2
  Live l;
  l.layout(120).pause(1);
  ask(l, kQuestion);
  const Result r = l.propose();
  EXPECT_EQ(r.warnings, std::vector<std::string>{"no_talk_layout"});
  ASSERT_EQ(r.sections.size(), 1u);
  EXPECT_TRUE(r.sections[0].talk);
  EXPECT_EQ(of(r, "main").size(), 1u);
  Rules off = default_rules();
  off.use_brightness = false;
  EXPECT_TRUE(l.propose(off).warnings.empty());
  EXPECT_EQ(of(l.propose(off), "main").size(), 1u);
}

TEST(TalkshowRules, NoQuestionNoWords) {  // TC-F-063-04
  Live chat;
  chat.pause(1).chat(60);
  const Result r = chat.propose();
  EXPECT_TRUE(of(r, "main").empty());
  EXPECT_TRUE(r.has_speech);
  EXPECT_EQ(r.long_ranges.size(), 1u);
  Live silent;
  silent.pause(60);
  const Result none = silent.propose();
  EXPECT_FALSE(none.has_speech);
  EXPECT_TRUE(none.proposals.empty());
  Live nothing;
  EXPECT_TRUE(nothing.propose().proposals.empty());
}

TEST(TalkshowRules, DroppedAndDoubtfulOnes) {  // TC-F-063-19, 20
  const auto one = [](const std::string& q, double sec, const std::string& said = "") {
    Live l;
    l.pause(1).say("Tèo đã donate 50k.").pause(0.4).say(q).pause(1).chat(sec);
    if (!said.empty()) l.say(said).pause(0.4);
    l.pause(3);
    const Result r = l.propose();
    EXPECT_EQ(r.proposals.size(), 1u);
    return r.proposals.at(0);
  };
  const Proposal job = one("Công ty em đang tuyển người anh có muốn làm không ạ?", 60);
  EXPECT_EQ(job.list, "dropped");
  EXPECT_EQ(job.reason, "recruiting");
  EXPECT_FALSE(job.selected);
  const auto doubtful = [&](const Proposal& p, const char* flag) {
    EXPECT_EQ(p.list, "main") << flag;
    EXPECT_FALSE(p.selected) << flag;
    EXPECT_EQ(p.not_selected, "flag") << flag;
    EXPECT_TRUE(p.has_flag(flag)) << flag;
  };
  doubtful(one("Chúc cả nhà buổi tối vui vẻ.", 60), "unclear_question");
  doubtful(one(kQuestion, 60, "Nói dóc vừa thôi."), "anti");
  doubtful(one(kQuestion, 60, "Alo nghe rõ không."), "phone_call");
  doubtful(one("Em kể anh nghe chuyện này dài lắm, hồi đó em đi làm xa nhà, mỗi tháng gửi tiền về cho mẹ, rồi một hôm em bị lạc "
               "đường, em đi hoài mà không thấy nhà ai, trời thì mưa to, xe thì hết xăng, điện thoại thì hết pin, em đi bộ mãi tới "
               "sáng mới gặp một bác bán xôi, bác hỏi em từ đâu tới, em nói em ở tận ngoài quê xa lắm, bác thương nên bác cho em gói xôi rồi chỉ đường, giờ em muốn tìm lại bác thì làm sao ạ?", 5),
           "one_liner");
  EXPECT_TRUE(one(kQuestion, 60).selected);
}

// --- Rule 9 -----------------------------------------------------------------------------
TEST(TalkshowRules, LimitChoosesByVisibleRules) {  // F-063 item 9b
  Live l;
  l.pause(1);
  l.say("Anh ơi em nên học gì ạ?").pause(1).chat(200).pause(2);         // 0: over 3 minutes
  l.say("Anh ơi em nên làm gì ạ?").pause(1).chat(40).pause(2);          // 1
  l.say("Anh ơi em buồn thì làm sao ạ?").pause(1).music(60).pause(2);   // 2: song
  l.say("Anh ơi em nên ăn gì ạ?").pause(1).chat(40).pause(2);           // 3
  Rules rules = default_rules();
  const auto chosen = [&](std::optional<int> n) {
    rules.max_selected = n;
    std::string s;
    const Result r = l.propose(rules);
    EXPECT_EQ(of(r, "main").size(), 4u);
    EXPECT_TRUE(std::is_sorted(r.proposals.begin(), r.proposals.end(), [](const auto& a, const auto& b) { return a.range.a < b.range.a; }));
    for (const Proposal* p : of(r, "main")) {
      s += p->selected ? '1' : '0';
      EXPECT_EQ(p->not_selected, p->selected ? "" : "limit");
    }
    return s;
  };
  EXPECT_EQ(chosen(std::nullopt), "1111");
  EXPECT_EQ(chosen(1), "0010");
  EXPECT_EQ(chosen(2), "0110");
  EXPECT_EQ(chosen(3), "0111");
  EXPECT_EQ(chosen(100), "1111");
}

// --- Rule 10 ----------------------------------------------------------------------------
TEST(TalkshowRules, TitleOnlyLeavesWordsOut) {  // TC-F-063-22, 23
  const auto title = [](const std::string& q, size_t longest = 1000) {
    Live l;
    l.title_fits = [longest](const std::string& s) { return s.size() <= longest; };
    l.pause(1).say("Tèo đã donate 50k.").pause(0.4).say(q).pause(1).chat(40);
    const Result r = l.propose();
    EXPECT_EQ(r.proposals.size(), 1u) << q;
    return r.proposals.at(0);
  };
  EXPECT_EQ(title("anh ơi, ờ đi học có vui không ạ?").title, "Đi học có vui không?");
  EXPECT_EQ(title("Pew Noi với Adipu ai mạnh hơn, pewpew hay popo ạ?").title, "Pewnoy với Andipew ai mạnh hơn, PewPew hay POPO?");
  EXPECT_EQ(title("Sao đéo ai chơi với em thế nào ạ?").title, "Sao piu ai chơi với em thế nào?");
  EXPECT_EQ(title("Địt mẹ sao khó thế nào ạ?").title, "Piu piu sao khó thế nào?");
  // Too long: polite words go first, then the sentences before the question.
  const Proposal p = title("Cho em hỏi là em nên học gì ạ?", 24);
  EXPECT_EQ(p.title, "Em nên học gì?");
  EXPECT_FALSE(p.has_flag("title_long"));
  EXPECT_EQ(title("Em bán hàng online đã năm năm. Giờ em nên làm gì ạ?", 30).title, "Giờ em nên làm gì?");
  const Proposal still = title("Em nên học ngành công nghệ hay là học ngành kinh tế ạ?", 20);
  EXPECT_TRUE(still.has_flag("title_long"));
  EXPECT_EQ(still.title, "Em nên học ngành công nghệ hay là học ngành kinh tế?");
}

// --- Rule 11 ----------------------------------------------------------------------------
// A long story becomes two lines: what it is about and what is asked, cut
// only between clauses.
TEST(TalkshowRules, LongStoryBecomesAShortTitle) {
  const auto title = [](const std::string& q) {
    Live l;
    l.title_fits = [](const std::string& s) { return ac::text::utf8_decode(s).size() <= 58; };
    l.pause(1).say("Tèo đã donate 50k.").pause(0.4).say(q).pause(1).chat(40);
    const Result r = l.propose();
    EXPECT_FALSE(r.proposals.at(0).has_flag("title_long")) << q;
    return r.proposals.at(0).title;
  };
  EXPECT_EQ(title("Em năm nay 30 tuổi, làm thợ mộc được 5 năm, không biết là em có nên mở xưởng riêng hay đi làm thuê tiếp ạ?"),
            "Em có nên mở xưởng riêng hay đi làm thuê tiếp?");
  // Asking for advice is not what the clip is about.
  EXPECT_EQ(title("Em muốn trồng rau sạch để bán online cho người quen, anh có thể cho em vài lời khuyên và chia sẻ kinh nghiệm được không ạ?"),
            "Em muốn trồng rau sạch để bán online cho người quen");
  // The middle may go.
  EXPECT_EQ(title("Học thêm tiếng Nhật, học thêm tiếng Nhật để đi du lịch, để xem phim không cần phụ đề có khó không anh?"),
            "Học thêm tiếng Nhật để đi du lịch có khó không anh?");
}

TEST(TalkshowRules, TheHostsQuestionIsNotTheTitle) {
  Live l;
  l.pause(1).say("Tèo đã donate 50k.").pause(0.4).say("Cái gì nhở?").pause(0.9);
  const int64_t asked = l.now();
  l.say("Em có nên nuôi mèo trong phòng trọ không ạ?").pause(1).chat(40);
  const Result r = l.propose();
  ASSERT_EQ(of(r, "main").size(), 1u) << to_json(r).dump(1);
  EXPECT_EQ(of(r, "main")[0]->title, "Em có nên nuôi mèo trong phòng trọ không?");
  EXPECT_GE(of(r, "main")[0]->range.a, asked - S);
}

TEST(TalkshowRules, LongVersion) {  // TC-F-063-27
  Live l;
  l.pause(1);
  ask(l, kQuestion);
  const int64_t job = l.now();
  ask(l, "Công ty em đang tuyển người anh có muốn làm không ạ?");
  const int64_t job_end = l.now();
  l.say("Anh ơi em buồn quá thì làm sao ạ?").pause(1);
  const int64_t song = l.now();
  l.music(30).pause(2);
  l.say("Anh ơi em nên học gì ạ?").pause(1).chat(30);
  const int64_t secret = l.now();
  l.say("Mật khẩu là một hai ba bốn.").pause(2);
  const int64_t water = l.now();
  l.say("Đi lấy nước cái đã.").pause(20);
  const int64_t back = l.now();
  l.chat(30).pause(2);
  const int64_t call = l.now();
  l.say("Alo tao nghe đây.").pause(1).chat(20).pause(3);
  const Result r = l.propose();
  const auto kept = [&](int64_t t) {
    return std::any_of(r.long_ranges.begin(), r.long_ranges.end(), [&](const Range& x) { return t >= x.a && t < x.b; });
  };
  EXPECT_TRUE(kept(20 * S));
  EXPECT_FALSE(kept(job + 10 * S));
  EXPECT_TRUE(kept(job_end + 2 * S));
  EXPECT_TRUE(kept(song + 15 * S));
  EXPECT_TRUE(kept(secret - 5 * S));
  EXPECT_FALSE(kept(secret + S));
  EXPECT_FALSE(kept(water + S));
  EXPECT_FALSE(kept(water + 12 * S));
  EXPECT_TRUE(kept(back + 5 * S));
  EXPECT_FALSE(kept(call + 5 * S));
  expect_no_cut_words(l, r);
}

// --- Ids, rules as JSON -------------------------------------------------------------------
TEST(TalkshowRules, IdsStayTheSameWithOtherRules) {
  Live l;
  l.pause(1);
  for (int i = 0; i < 4; ++i) ask(l, i % 2 == 0 ? kQuestion : "Em nên mua xe gì thế nào ạ?", 35 + i * 10);
  const auto ids = [](const Result& r) {
    std::set<std::string> s;
    for (const Proposal& p : r.proposals) s.insert(p.id);
    return s;
  };
  const Result plain = l.propose();
  EXPECT_EQ(of(plain, "main").size(), 4u);
  const std::set<std::string> want = ids(plain);
  EXPECT_EQ(want.size(), plain.proposals.size());
  Rules r = default_rules();
  r.head_pad_sec = 0.1;
  r.tail_pad_sec = 0.5;
  r.max_sec = 60;
  r.short_sec = 45;
  r.max_selected = 1;
  r.lead_in.push_back("anh có nên");
  r.trailing.push_back("vui");
  EXPECT_EQ(ids(l.propose(r)), want);
  EXPECT_NE(l.propose(r).proposals[0].range.a, plain.proposals[0].range.a);
}

TEST(TalkshowRules, RulesJson) {
  const Json def = to_json(default_rules());
  EXPECT_EQ(to_json(rules_from_json(def)), def);
  EXPECT_EQ(to_json(rules_from_json(Json())), def);
  EXPECT_EQ(def["maxSelected"], nullptr);
  EXPECT_EQ(def["questionStrong"].size(), default_rules().question_strong.size());
  const Rules r = rules_from_json(Json{{"maxSec", 120}, {"maxSelected", 15}, {"dropAuto", {"thuê", {"công ty", "lương"}}}});
  EXPECT_EQ(r.max_sec, 120);
  EXPECT_EQ(r.max_selected, 15);
  EXPECT_EQ(r.drop_auto.size(), 2u);
  EXPECT_EQ(r.min_sec, 20);
  for (const char* bad : {R"([])", R"({"maxSec":"3"})", R"({"minSec":50})", R"({"maxSelected":0})", R"({"maxSelected":101})",
                          R"({"questionWeak":"?"})", R"({"questionWeak":[1]})", R"({"useBrightness":1})", R"({"headPadSec":-1})"})
    EXPECT_THROW(rules_from_json(Json::parse(bad)), std::invalid_argument) << bad;
}

// --- Whatever is said: no word is ever cut, every clip over the limit is flagged ------------
// 400 lives in sixteen tests: in a debug build one test would run into the time limit.
class TalkshowRulesRandom : public ::testing::TestWithParam<unsigned> {};
INSTANTIATE_TEST_SUITE_P(Lives, TalkshowRulesRandom, ::testing::Range(0u, 16u));

TEST_P(TalkshowRulesRandom, NoWordIsCut) {  // TC-F-063-12, 16
  const std::vector<std::string> lines = {
      "Tèo đã donate 50 nghìn.", "Anh ơi em nên học gì ạ?", "Nội dung chứa từ khóa không hợp lệ.", "Đấy.", "Ok thôi rồi.",
      "Rồi quay lại câu chuyện lúc nãy.", "Để anh đọc lại donate.", "Công ty em tuyển người ạ?", "Alo.", "Mật khẩu là gì ạ?",
      "Tiếp tục học đi em", "Đúng không?", "Hãy subscribe cho kênh.", "Anh em muốn xem vlog thì ở lại.", "mình nghĩ là", "Pew Noi",
      "Để anh mở bài này nhé.", "ờ", "Thế nào cũng được không sao cả đâu mà em cứ lo.", "Chú Pew ơi", "nãy đang nói tới đâu"};
  std::mt19937 random(20261226 + GetParam());
  const auto pick = [&](int n) { return static_cast<int>(random() % static_cast<unsigned>(n)); };
  size_t clips = 0, long_ones = 0, cuts = 0, songs = 0;
  for (int round = 0; round < 25; ++round) {
    Live l;
    const int n = 20 + pick(120);
    for (int i = 0; i < n; ++i) {
      switch (pick(12)) {
        case 0: l.pause(pick(40) / 10.0); break;
        case 1: l.music(pick(300) / 10.0); break;
        case 2: l.sing(lines[static_cast<size_t>(pick(static_cast<int>(lines.size())))], 0.5 + pick(10) / 10.0); break;
        case 3: l.layout(pick(60)); break;
        case 4: l.chat(pick(60)); break;
        case 5: l.chat(pick(200), "Chuyện này kể ra thì dài lắm mọi người à"); break;
        default: l.say(lines[static_cast<size_t>(pick(static_cast<int>(lines.size())))], 0.05 + pick(40) / 100.0, pick(3) == 0 ? 0 : pick(30) / 100.0);
      }
      // Recognisers also give words that overlap or hide in noise.
      if (pick(20) == 0 && !l.words.empty()) l.words.back().end_fl += pick(300) * MS;
    }
    for (int i = 0; i < 200 && !l.measures.loud.empty(); ++i)
      l.measures.loud[static_cast<size_t>(pick(static_cast<int>(l.measures.loud.size())))] = static_cast<uint8_t>(pick(256));
    // The words as the rules see them: sorted, none over the next or the end.
    for (size_t i = 0; i < l.words.size(); ++i) l.words[i].end_fl = std::min(l.words[i].end_fl, i + 1 < l.words.size() ? l.words[i + 1].start_fl : l.now());
    Rules rules = default_rules();
    if (round % 3 == 1) {
      rules.head_pad_sec = pick(50) / 10.0;
      rules.tail_pad_sec = pick(50) / 10.0;
      rules.max_sec = 40 + pick(100);
      rules.merge_sec = pick(40);
    }
    if (round % 5 == 0) rules.max_selected = 1 + pick(4);
    const Result r = l.propose(rules);
    Live heard = l;  // invented phrases are no words
    ac::asr::drop_false_phrases(&heard.words, ac::asr::default_false_phrases());
    expect_no_cut_words(heard, r);
    std::set<std::string> ids;
    int selected = 0;
    for (const Proposal& p : r.proposals) {
      EXPECT_TRUE(ids.insert(p.id).second) << p.id;
      selected += p.selected ? 1 : 0;
      cuts += p.cuts.size();
      if (p.question_text.empty()) continue;
      ++clips;
      songs += p.has_flag("song") ? 1 : 0;
      EXPECT_EQ(p.has_flag("over_3_min"), p.duration_fl > static_cast<int64_t>(rules.max_sec * S)) << p.id;
      long_ones += p.has_flag("over_3_min") ? 1 : 0;
      EXPECT_EQ(p.list == "main", p.duration_fl >= 30 * S && p.reason.empty());
      EXPECT_FALSE(p.selected && p.list != "main");
      EXPECT_TRUE(p.question.a >= p.range.a && p.question.b <= p.range.b);
    }
    if (rules.max_selected) {
      EXPECT_LE(selected, *rules.max_selected);
    }
    if (::testing::Test::HasFailure()) {
      std::cout << "round " << round << "\n";
      break;
    }
  }
  std::cout << "[ random ] clips " << clips << ", over the limit " << long_ones << ", cuts " << cuts << ", songs " << songs << "\n";
  EXPECT_GT(clips, 50u);
  if (GetParam() < 4) {
    EXPECT_GT(long_ones, 0u);  // rare: not in every part
  }
  EXPECT_GT(cuts, 10u);
  EXPECT_GT(songs, 20u);
}

TEST(TalkshowRules, Dips) {
  Measures m;
  m.duration_fl = S;
  m.loud.assign(100, 40);
  for (size_t i = 50; i < 53; ++i) m.loud[i] = 80;
  m.loud[20] = 43;  // 1.5 dB: not clear
  const auto d = dips(m, 0, S);
  ASSERT_EQ(d.size(), 1u);
  EXPECT_NEAR(static_cast<double>(d[0]), 0.515 * S, 0.006 * S);
  EXPECT_TRUE(dips(m, 0, S / 5).empty());
}

// 4 hours of talk: AC_BENCH_TALKSHOW=1.
TEST(TalkshowRules, BenchFourHours) {
  if (std::getenv("AC_BENCH_TALKSHOW") == nullptr) GTEST_SKIP() << "set AC_BENCH_TALKSHOW=1";
  Live l;
  while (l.now() < 14300 * S) ask(l, kQuestion, 75);
  const auto t0 = std::chrono::steady_clock::now();
  const Result r = l.propose();
  const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
  std::cout << "[ bench ] rules, 4 h: " << l.words.size() << " words, " << r.proposals.size() << " proposals, " << ms << " ms\n";
  EXPECT_LT(ms, 1000);
}
