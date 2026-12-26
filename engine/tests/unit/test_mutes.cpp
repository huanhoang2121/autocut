// F-051..F-054: forbidden words, syllable bounds, mute regions, "piu" in sound
// and captions.
#include <gtest/gtest.h>

#include <algorithm>
#include <cmath>
#include <stdexcept>

#include "asr/profanity.h"
#include "asr/syllables.h"
#include "audio/mixer.h"
#include "audio/sounds.h"
#include "model/captions.h"
#include "model/mutes.h"
#include "model/subclips.h"
#include "model_test_util.h"

namespace ac::model {
namespace {

using testing::S;

std::vector<asr::Word> said(const std::string& text, int64_t at = 0, int64_t each = S / 4) {
  std::vector<asr::Word> w = estimate_words(text, 1000);
  for (auto& x : w) {
    x.start_fl = at;
    x.end_fl = at += each;
  }
  return w;
}
// "entry/reason;" per match, a * in front when selected.
std::string found(const std::string& text, int64_t each = 20 * S) {
  std::string s;
  for (const auto& m : asr::find_bad_words(said(text, 0, each), asr::default_word_list(), nullptr))
    s += (m.selected ? "*" : "") + m.entry + (m.reason.empty() ? "" : "/" + m.reason) + ";";
  return s;
}

TEST(BadWords, DefaultListFollowsTheTeamsRules) {
  EXPECT_EQ(asr::default_word_list().entries.size(), 27u);
  EXPECT_EQ(asr::default_word_list().next.size(), 20u);
  EXPECT_EQ(asr::default_word_list().before.size(), 21u);
  EXPECT_EQ(asr::default_word_list().after.size(), 23u);
  EXPECT_EQ(found("Địt mẹ mày, nói gì vậy"), "*địt mẹ mày;");  // longest wins, marks ignored
  for (const char* t : {"kinh mẹ", "múc mẹ", "đúng mẹ", "mẹ luôn", "mẹ nó", "mẹ mà"}) EXPECT_EQ(found(t), "*mẹ;") << t;
  EXPECT_EQ(found("má nó"), "*má;");
  for (const char* t : {"mẹ ơi", "mẹ anh", "mẹ người yêu"}) EXPECT_EQ(found(t), "mẹ/literal;") << t;
  EXPECT_EQ(found("má ơi"), "má/literal;");
  EXPECT_EQ(found("bố mẹ mày"), "mẹ mày/literal;");
  EXPECT_EQ(found("bố mẹ tao đi chợ"), "mẹ tao/literal;");
  EXPECT_EQ(found("cái đeo gì"), "đéo/risky;");
  EXPECT_EQ(found("đeo tai nghe"), "");
  EXPECT_EQ(found("anh đeo"), "");
  EXPECT_EQ(found("mát máy mà ma mả mày tao"), "");
  EXPECT_EQ(found("con chó"), "chó/risky;");
  EXPECT_EQ(found("piu piu piu vãi quan tâm"), "");
}

TEST(BadWords, MisheardOnlyRightAfterTheWordThatGivesItAway) {
  for (const char* t : {"như cất ấy", "như cắt", "như cứ thế"}) EXPECT_EQ(found(t), "cứt/risky;") << t;
  EXPECT_EQ(found("nó chả như cứt ấy"), "*cứt;");
  EXPECT_EQ(found("cất đi, cắt clip, cứ làm"), "");
  // Survives saving and loading the list; "như" itself is not part of the match.
  const auto list = asr::word_list_from_json(asr::to_json(asr::default_word_list()));
  const auto m = asr::find_bad_words(said("mạng như cất"), list, nullptr);
  ASSERT_EQ(m.size(), 1u);
  EXPECT_EQ(m[0].first, 2u);
  EXPECT_EQ(m[0].count, 1u);
}

TEST(BadWords, HintsAreTheSureEntriesInUse) {
  auto list = asr::default_word_list();
  const auto has = [&](const char* t) {
    const auto h = asr::hint_phrases(list);
    return std::find(h.begin(), h.end(), t) != h.end();
  };
  for (const char* t : {"đéo", "cái đéo", "như cứt", "mẹ mày", "mẹ nó"}) EXPECT_TRUE(has(t)) << t;
  for (const char* t : {"mẹ", "má", "chó", "đái"}) EXPECT_FALSE(has(t)) << t;  // everyday words
  for (auto& e : list.entries)
    if (e.text == "đéo") e.enabled = false;
  EXPECT_FALSE(has("đéo"));
  EXPECT_FALSE(has("cái đéo"));
}

TEST(BadWords, SecondPassAddsWhatTheFirstMissed) {
  const auto row = [](double at, const char* entry, bool selected) {
    const auto a = static_cast<int64_t>(at * S);
    return Json{{"srcStartFl", a}, {"srcEndFl", a + S / 4}, {"entry", entry}, {"selected", selected}};
  };
  Json rows = Json::array({row(5, "đéo", true), row(9, "mẹ", false), row(12, "chó", false)});
  asr::merge_hinted(&rows, Json::array({row(5.3, "đéo", true),     // the same word, slightly later
                                        row(9.1, "mẹ mày", true),  // surer than the doubtful one there
                                        row(12.1, "chó", false),   // nothing new
                                        row(2, "cứt", true)}));    // only heard now
  std::string s;
  for (const auto& r : rows) s += r["entry"].get<std::string>() + (r.contains("hinted") ? "+" : "") + ";";
  EXPECT_EQ(s, "cứt+;đéo;mẹ mày+;chó;");
}

TEST(BadWords, SwearingRangesSelectTheMisheardOne) {
  EXPECT_EQ(found("mẹ mình"), "mẹ mày/risky;");
  std::vector<asr::Word> heavy;
  const auto w = said("đéo a địt a mẹ mình a b c");
  const auto m = asr::find_bad_words(w, asr::default_word_list(), &heavy);
  ASSERT_EQ(m.size(), 3u);
  EXPECT_TRUE(m[2].selected);
  ASSERT_EQ(heavy.size(), 1u);
  EXPECT_EQ(heavy[0].start_fl, 0);
}

TEST(BadWords, ListIsCheckedAndRoundTrips) {
  const Json def = asr::to_json(asr::default_word_list());
  EXPECT_EQ(asr::to_json(asr::word_list_from_json(def)), def);
  const auto fails = [](Json entries) {
    try {
      asr::word_list_from_json(Json{{"entries", std::move(entries)}});
    } catch (const std::invalid_argument& e) {
      return std::string(e.what()).substr(0, std::string(e.what()).find(':'));
    }
    return std::string();
  };
  EXPECT_EQ(fails({{{"text", "Cứt "}}, {{"text", "cứt"}}}), "duplicate_entry");
  EXPECT_EQ(fails({{{"text", "  "}}}), "bad_entry");
  EXPECT_EQ(fails({{{"text", "a!b"}}}), "bad_entry");
  EXPECT_EQ(fails({{{"text", "a b c d e f"}}}), "bad_entry");
  asr::WordList l = asr::word_list_from_json(Json{{"entries", {{{"text", "dit"}, {"fold", true}}, {{"text", "số 18"}, {"enabled", false}}}}});
  EXPECT_EQ(asr::find_bad_words(said("địt dít số 18"), l, nullptr).size(), 2u);
}

// "Syllables": bumps of a 200 Hz tone; {start s, length s, loudness}.
struct Tone {
  double at, len, amp;
};
std::vector<float> speech(double seconds, const std::vector<Tone>& tones, double noise = 0.0005) {
  std::vector<float> v(static_cast<size_t>(seconds * asr::kSampleRate));
  for (size_t i = 0; i < v.size(); ++i) {
    const double t = static_cast<double>(i) / asr::kSampleRate;
    double a = noise;
    for (const Tone& n : tones)
      if (t >= n.at && t < n.at + n.len) a = std::max(a, n.amp * std::sin(3.14159265 * (t - n.at) / n.len));
    v[i] = static_cast<float>(a * std::sin(2 * 3.14159265 * 200 * t));
  }
  return v;
}
double sec(int64_t samples) { return static_cast<double>(samples) / asr::kSampleRate; }

TEST(Syllables, ClickFindsTheBumpUnderIt) {
  const auto v = speech(2.0, {{0.4, 0.25, 0.4}, {0.8, 0.25, 0.5}, {1.05, 0.25, 0.4}});
  const int64_t n = static_cast<int64_t>(v.size());
  ASSERT_EQ(asr::find_syllables(v.data(), n).size(), 3u);
  asr::Bounds b = asr::syllable_at(v.data(), n, static_cast<int64_t>(0.52 * asr::kSampleRate));
  EXPECT_FALSE(b.estimated);
  EXPECT_NEAR(sec(b.span.a), 0.4, 0.05);
  EXPECT_NEAR(sec(b.span.b), 0.65, 0.06);
  // Spoken together: the dip is the border.
  b = asr::syllable_at(v.data(), n, static_cast<int64_t>(0.92 * asr::kSampleRate));
  EXPECT_NEAR(sec(b.span.b), 1.05, 0.08);
  const asr::Bounds next = asr::syllable_beside(v.data(), n, b.span, true);
  EXPECT_NEAR(sec(next.span.b), 1.3, 0.06);
  EXPECT_NEAR(sec(asr::syllable_beside(v.data(), n, b.span, false).span.a), 0.4, 0.05);
  EXPECT_TRUE(asr::syllable_at(v.data(), n, static_cast<int64_t>(1.8 * asr::kSampleRate)).silent);
  const auto hum = speech(2.0, {}, 0.3);
  EXPECT_TRUE(asr::syllable_at(hum.data(), n, n / 2).estimated);
}

TEST(Syllables, TightenKeepsOffTheNextWord) {
  const auto v = speech(2.0, {{0.3, 0.2, 0.4}, {0.6, 0.2, 0.4}, {0.8, 0.2, 0.5}, {1.0, 0.25, 0.4}});
  const int64_t n = static_cast<int64_t>(v.size());
  const auto at = [](double s) { return static_cast<int64_t>(s * asr::kSampleRate); };
  // Two syllables, times 60 ms off.
  asr::Bounds b = asr::tighten(v.data(), n, {at(0.54), at(0.96)}, 2, at(1.0), false);
  EXPECT_FALSE(b.estimated);
  EXPECT_NEAR(sec(b.span.a), 0.6, 0.06);
  EXPECT_NEAR(sec(b.span.b), 1.0, 0.05);
  // "đ": the recogniser is 0.1 s early.
  b = asr::tighten(v.data(), n, {at(0.5), at(0.78)}, 1, at(0.8), true);
  EXPECT_NEAR(sec(b.span.a), 0.6, 0.06);
  EXPECT_LE(sec(b.span.b), 0.83);
  // Nothing to hold on to: the given time, not too long.
  const auto hum = speech(2.0, {}, 0.3);
  b = asr::tighten(hum.data(), n, {at(0.5), at(1.5)}, 1, n, false);
  EXPECT_TRUE(b.estimated);
  EXPECT_LE(sec(b.span.b - b.span.a), 0.44);
}

class Mutes : public testing::ModelTest {
 protected:
  void SetUp() override {
    a_ = append(add_video("a", 60 * S));
    ok({{"cmd", "clip.trim"}, {"clipId", a_}, {"edge", "start"}, {"deltaFl", 5 * S}});
    ok({{"cmd", "clip.trim"}, {"clipId", a_}, {"edge", "end"}, {"deltaFl", -45 * S}});  // source 5..15
  }
  Json query(const std::string& q) const {
    Json out;
    ac_result code = AC_OK;
    std::string err;
    EXPECT_TRUE(session_.query(q, &out, &code, &err)) << err;
    return out;
  }
  // "ms-ms xN;" on the timeline
  std::string shape() const {
    std::string s;
    for (const Json& r : query("regions"))
      s += std::to_string(r["startFl"].get<int64_t>() * 1000 / S) + "-" + std::to_string(r["endFl"].get<int64_t>() * 1000 / S) +
           " x" + std::to_string(r["count"].get<int>()) + ";";
    return s;
  }
  Json add(int64_t from_ms, int64_t to_ms, Json more = Json::object()) {
    Json j{{"cmd", "regions.add"}, {"clipId", a_}, {"startFl", from_ms * S / 1000}, {"endFl", to_ms * S / 1000}};
    if (more.is_object()) j.update(more);
    return ok(j);
  }
  std::string a_;
};

TEST_F(Mutes, FollowTheirClip) {
  add(3000, 3400, {{"count", 2}});
  EXPECT_EQ(shape(), "3000-3400 x2;");
  const std::string right = ok({{"cmd", "clip.split"}, {"clipId", a_}, {"atFl", 32 * S / 10}})["rightId"];
  EXPECT_EQ(shape(), "3000-3200 x2;3200-3400 x2;");
  session_.undo(nullptr);
  ok({{"cmd", "clip.trim"}, {"clipId", a_}, {"edge", "start"}, {"deltaFl", 4 * S}});
  EXPECT_EQ(shape(), "");  // hidden, not lost
  ok({{"cmd", "clip.trim"}, {"clipId", a_}, {"edge", "start"}, {"deltaFl", -4 * S}});
  EXPECT_EQ(shape(), "3000-3400 x2;");
  ok({{"cmd", "clip.duplicate"}, {"clipId", a_}});
  EXPECT_EQ(shape(), "3000-3400 x2;13000-13400 x2;");
  session_.undo(nullptr);
  ok({{"cmd", "clip.detach_audio"}, {"clipId", a_}});
  EXPECT_EQ(shape(), "3000-3400 x2;");
  EXPECT_NE(query("regions")[0]["clipId"], a_);
  fails({{"cmd", "regions.add"}, {"clipId", a_}, {"startFl", 0}, {"endFl", S}}, AC_ERR_INVALID_ARGUMENT, "no_audio");
}

TEST_F(Mutes, TouchingRegionsJoinAndBatchIsOneStep) {
  add(1000, 1200, {{"mode", "mute"}});
  add(1200, 1500, {{"count", 2}, {"label", "mẹ mày"}});
  EXPECT_EQ(shape(), "1000-1500 x3;");
  EXPECT_EQ(query("regions")[0]["mode"], "sound");
  add(1000, 1500, {{"count", 3}});  // found again: not six syllables
  EXPECT_EQ(shape(), "1000-1500 x3;");
  Json many = Json::array();
  for (int i = 0; i < 25; ++i)
    many.push_back({{"clipId", a_}, {"startFl", (2000 + i * 300) * S / 1000}, {"endFl", (2200 + i * 300) * S / 1000}});
  EXPECT_EQ(ok({{"cmd", "regions.add"}, {"regions", many}, {"mode", "reduce"}, {"percent", 20}})["count"], 25);
  EXPECT_EQ(query("regions").size(), 26u);
  EXPECT_EQ(ok({{"cmd", "regions.update"}, {"all", true}, {"mode", "sound"}, {"sound", "beep"}})["count"], 26);
  EXPECT_EQ(query("regions")[7]["sound"], "beep");
  EXPECT_EQ(ok({{"cmd", "regions.remove"}, {"all", true}})["count"], 26);
  EXPECT_EQ(shape(), "");
  session_.undo(nullptr);
  EXPECT_EQ(query("regions").size(), 26u);
}

TEST_F(Mutes, UpdateRemoveAndErrors) {
  const Json made = add(1000, 1400)["regions"][0];
  Json cmd{{"cmd", "regions.update"}, {"clipId", a_}, {"regionId", made["regionId"]}, {"endFl", 2 * S}, {"count", 4}};
  ok(cmd);
  EXPECT_EQ(shape(), "1000-2000 x4;");
  cmd["endFl"] = S;
  fails(cmd, AC_ERR_INVALID_ARGUMENT, "region_too_short");
  fails({{"cmd", "regions.update"}, {"clipId", a_}, {"regionId", "nope"}, {"count", 2}}, AC_ERR_NOT_FOUND, "region_not_found");
  fails({{"cmd", "regions.update"}, {"all", true}, {"sound", "zzz"}}, AC_ERR_INVALID_ARGUMENT, "unknown_sound");
  // Saved with the project.
  const Json saved = to_json(*doc());
  EXPECT_EQ(to_json(document_from_json(saved)), saved);
  ok({{"cmd", "regions.remove"}, {"clipId", a_}, {"regionId", made["regionId"]}});
  EXPECT_EQ(shape(), "");
}

TEST_F(Mutes, CaptionsShowPiu) {
  Json asr{{"captions", {{{"clipId", a_}, {"words", asr::words_to_json(said("Địt mẹ mày, nói gì", S))}}}},
           {"clips", {{{"clipId", a_}, {"startFl", 0}, {"durationFl", 10 * S}, {"srcInFl", 5 * S}, {"srcOutFl", 15 * S},
                       {"fromFl", 0}, {"toFl", 10 * S}}}}};
  ok({{"cmd", "captions.apply"}, {"asr", asr}});
  EXPECT_FALSE(query("captions")[0].contains("shownText"));
  add(970, 1760, {{"count", 3}, {"mode", "mute"}});  // silence hides the text too
  Json c = query("captions")[0];
  EXPECT_EQ(c["shownText"], "Piu piu piu, nói gì");
  EXPECT_EQ(c["text"], "Địt mẹ mày, nói gì");  // the text itself is kept
  EXPECT_NE(query("captions.srt")["srt"].get<std::string>().find("Piu piu piu, nói gì"), std::string::npos);
  Json project = query("project");
  for (const Json& t : project["tracks"])
    if (t["type"] == "subtitle") EXPECT_EQ(t["items"][0]["shownText"], "Piu piu piu, nói gì");
  EXPECT_EQ(to_json(document_from_json(project)).dump().find("shownText"), std::string::npos);
  ok({{"cmd", "regions.remove"}, {"all", true}});
  EXPECT_FALSE(query("captions")[0].contains("shownText"));
}

TEST_F(Mutes, ManyRegionsStayFast) {
  Json fit = Json::array();
  for (int i = 0; i < 200; ++i)
    fit.push_back({{"clipId", a_}, {"startFl", (i * 50) * S / 1000}, {"endFl", (i * 50 + 25) * S / 1000}});
  EXPECT_EQ(ok({{"cmd", "regions.add"}, {"regions", fit}})["count"], 200);
  EXPECT_EQ(query("regions").size(), 200u);
}

// --- Sound -----------------------------------------------------------------------------
Clip clip_with(const MuteRegion& r, int64_t speed_num = 1) {
  Clip c;
  c.id = "c";
  c.type = ClipType::Video;
  c.src_in_fl = 0;
  c.src_out_fl = 4 * S;
  c.speed.num = speed_num;
  c.speed.den = 1;
  c.extra = Json{{"muteRegions", Json::array({to_json(r)})}};
  return c;
}
MuteRegion region(MuteMode mode) {
  MuteRegion r;
  r.id = "r";
  r.start_fl = S;
  r.end_fl = 2 * S;
  r.mode = mode;
  r.count = 3;
  return r;
}
std::vector<float> ones(int frames) { return std::vector<float>(static_cast<size_t>(frames) * 2, 1.0f); }

TEST(MuteSound, SilenceReduceAndFades) {
  auto x = ones(3 * 48000);
  audio::apply_mutes(clip_with(region(MuteMode::Mute)), 0, 3 * 48000, x.data());
  const auto at = [&](double s) { return x[static_cast<size_t>(s * 48000) * 2]; };
  EXPECT_FLOAT_EQ(at(0.98), 1.0f);
  EXPECT_NEAR(at(0.995), 0.5f, 0.01f);
  for (int i = 48000; i < 96000; ++i) ASSERT_EQ(x[static_cast<size_t>(i) * 2], 0.0f);
  EXPECT_FLOAT_EQ(at(2.02), 1.0f);
  for (size_t i = 2; i < x.size(); i += 2) ASSERT_LT(std::fabs(x[i] - x[i - 2]), 0.01f);  // no click
  x = ones(3 * 48000);
  audio::apply_mutes(clip_with(region(MuteMode::Reduce)), 0, 3 * 48000, x.data());
  EXPECT_NEAR(at(1.5), 0.1f, 1e-5f);
  // Twice as fast: half as long on the timeline.
  x = ones(3 * 48000);
  audio::apply_mutes(clip_with(region(MuteMode::Mute), 2), 0, 2 * 48000, x.data());
  EXPECT_EQ(at(0.75), 0.0f);
  EXPECT_EQ(at(1.05), 1.0f);
}

TEST(MuteSound, PiuPerSyllableAtItsLevelWhateverTheBlockSize) {
  const Clip c = clip_with(region(MuteMode::Sound));
  std::vector<float> whole(static_cast<size_t>(3 * 48000) * 2, 0.0f);
  audio::apply_mutes(c, 0, 3 * 48000, whole.data());
  std::vector<float> parts(whole.size(), 0.0f);
  for (int i = 0; i < 3 * 48000; i += 480) audio::apply_mutes(c, i, 480, parts.data() + static_cast<ptrdiff_t>(i) * 2);
  EXPECT_EQ(whole, parts);
  float peak = 0;
  for (const float v : whole) peak = std::max(peak, std::fabs(v));
  EXPECT_NEAR(20 * std::log10(peak), -18.0, 0.1);
  const auto loud = [&](double a, double b) {
    float p = 0;
    for (int i = static_cast<int>(a * 48000); i < static_cast<int>(b * 48000); ++i)
      p = std::max(p, std::fabs(whole[static_cast<size_t>(i) * 2]));
    return p;
  };
  EXPECT_EQ(loud(0, 1.0), 0.0f);
  EXPECT_EQ(loud(2.0, 3.0), 0.0f);
  for (const double s : {1.0, 1.3334, 1.6667}) {
    EXPECT_GT(loud(s, s + 0.1), 0.05f) << s;
    EXPECT_LT(loud(s + 0.27, s + 0.33), 0.001f) << s;  // shorter than its slot, then quiet
  }
}

TEST(MuteSound, BuiltInSounds) {
  EXPECT_EQ(audio::sound_ids().size(), 5u);
  for (const auto& id : audio::sound_ids()) {
    const auto& s = audio::sound_samples(id);
    float peak = 0;
    for (const float v : s) peak = std::max(peak, std::fabs(v));
    EXPECT_FLOAT_EQ(peak, 1.0f) << id;
    EXPECT_LT(std::fabs(s.front()), 0.05f) << id;
    EXPECT_LT(std::fabs(s.back()), 0.05f) << id;
  }
}

// --- Projects made before 0.11 ----------------------------------------------------------
// Read, written, hashed and mixed as before music regions and loops existed. The
// numbers come from the engine of ABI 0.10.
Document old_project() {
  const auto region = [](const char* id, int64_t a, int64_t b, const char* mode, Json more) {
    Json j{{"id", id},         {"srcStartFl", a}, {"srcEndFl", b}, {"mode", mode},     {"sound", "piu"},
           {"levelDb", -18.0}, {"percent", 20.0}, {"count", 1},    {"scope", "voice"}, {"source", "manual"}};
    if (more.is_object()) j.update(more);
    return j;
  };
  const Json regions = Json::array(
      {region("r1", 1 * S, 14 * S / 10, "sound", {{"count", 2}, {"syllables", {1 * S, 12 * S / 10}}, {"label", "a b"}}),
       region("r2", 2 * S, 22 * S / 10, "mute", {{"source", "auto"}}), region("r3", 3 * S, 35 * S / 10, "reduce", {})});
  const auto clip = [](const char* id, const char* type, const char* media, int64_t start, int64_t in, int64_t out, int num) {
    return Json{{"id", id}, {"type", type}, {"mediaId", media}, {"startFl", start}, {"srcInFl", in}, {"srcOutFl", out},
                {"speed", {{"num", num}, {"den", 2}, {"keepPitch", false}}}};
  };
  Json a = clip("c1", "video", "m1", 0, 0, 5 * S, 2), b = clip("c2", "video", "m1", 5 * S, 0, 6 * S, 3);
  a["muteRegions"] = b["muteRegions"] = regions;
  Json song = clip("c3", "audio", "m2", 0, S, 9 * S, 2);
  song["role"] = "music";
  song["audio"] = {{"volume", 0.5}, {"fadeInFl", S}, {"fadeOutFl", 2 * S}};
  Json doc = to_json(make_empty_document("p_old", "Old"));
  const auto media = [](const char* id, const char* kind) {
    return Json{{"id", id}, {"kind", kind}, {"fingerprint", std::string("f") + id}, {"durationFl", 10 * S}, {"hasAudio", true}};
  };
  doc["media"] = Json::array({media("m1", "video"), media("m2", "audio")});
  doc["tracks"] = Json::array({{{"id", "t_main"}, {"type", "main"}, {"items", Json::array({a, b})}},
                               {{"id", "t2"}, {"type", "audio"}, {"items", Json::array({song})}}});
  return document_from_json(doc);
}

class Ramp : public audio::SourceReader {
 public:
  bool read(int64_t pos, int frames, float* out) override {
    for (int i = 0; i < frames; ++i) out[2 * i] = out[2 * i + 1] = static_cast<float>((pos + i) % 40000) / 100000.0f;
    return true;
  }
};

TEST(OldProjects, StayTheSame) {
  const Document doc = old_project();
  uint64_t h = 1469598103934665603ull;
  for (const unsigned char c : to_json(doc).dump()) h = (h ^ c) * 1099511628211ull;
  EXPECT_EQ(h, 14567305637924225377ull);
  EXPECT_EQ(content_hash(doc, S / 2, 8 * S), "be40534cc444b1b4");
  Ramp ramp;
  audio::Mixer mixer;
  std::vector<float> x(static_cast<size_t>(9 * 48000) * 2);
  for (int t = 0; t < 9 * 48000; t += 480)
    mixer.mix(doc, t, 480, x.data() + static_cast<ptrdiff_t>(t) * 2, [&](const MediaRef&) { return &ramp; });
  const std::vector<float> want{
      0.000509f, 0.093921f, 0.200666f, 0.320744f, 0.320627f, 0.034039f, 0.096122f, 0.047184f, 0.245992f,
      0.320705f, 0.040705f, 0.160705f, 0.120235f, 0.160235f, 0.320705f, 0.040705f, 0.160705f, 0.280705f,
      0.208329f, 0.064329f, 0.040329f, 0.102767f, 0.280705f, 0.400705f, 0.320705f, 0.040705f, 0.160705f,
      0.280705f, 0.400705f, 0.320705f, 0.040940f, 0.200940f, 0.360940f, 0.520940f, 0.016122f, 0.130754f,
      0.400900f, 0.150860f, 0.133449f, 0.280881f, 0.027508f, 0.167469f, 0.108198f, 0.138825f, 0.022631f,
      0.210744f, 0.334037f, 0.050664f, 0.160705f, 0.280705f, 0.000705f, 0.120705f, 0.240705f, 0.360705f};
  std::string got;
  for (size_t i = 0; i < 54; ++i) {
    const float v = x[(i * 8000 + 47) * 2];  // six a second
    got += std::to_string(v) + "f, ";
    if (i < want.size()) EXPECT_NEAR(v, want[i], 2e-6) << i;
  }
  EXPECT_EQ(want.size(), 54u) << got;
}

}  // namespace
}  // namespace ac::model
