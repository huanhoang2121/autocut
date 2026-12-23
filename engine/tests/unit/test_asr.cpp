// Speech recognition helpers, block-wise transcription and the store (F-036).
#include <gtest/gtest.h>

#include <cmath>
#include <filesystem>
#include <random>

#include "asr/sherpa_recognizer.h"
#include "asr/transcriber.h"
#include "text/unicode.h"

namespace fs = std::filesystem;
using namespace ac::asr;
constexpr int64_t kS = ac::core::kFlicksPerSecond;

namespace {

std::vector<Word> say(const std::string& text, double at = 0, double each = 0.25) {
  std::vector<Word> out;
  std::string cur;
  for (const char c : text + " ") {
    if (c != ' ') {
      cur += c;
      continue;
    }
    if (cur.empty()) continue;
    out.push_back({cur, static_cast<int64_t>(at * kS), static_cast<int64_t>((at + each) * kS)});
    at += each;
    cur.clear();
  }
  return out;
}
std::string joined(const std::vector<Word>& w) {
  std::string s;
  for (const auto& x : w) s += (s.empty() ? "" : " ") + x.text;
  return s;
}

fs::path temp_dir() {
  const fs::path p = fs::temp_directory_path() / ("ac_asr_test_" + std::to_string(std::random_device{}()));
  fs::create_directories(p);
  return p;
}

// One "word" per second of speech; the word is its second in the source.
// Speech is on except in the last 0.4 s of every 10 s.
class FakeRecognizer : public Recognizer {
 public:
  std::string version() const override { return "fake-1"; }
  std::vector<Span> detect_speech(const float* s, int64_t n) override {
    std::vector<Span> out;
    for (int64_t i = 0; i < n; ++i) {
      const bool on = s[i] != 0.0f;
      if (on && (out.empty() || out.back().b != i)) out.push_back({i, i});
      if (on) out.back().b = i + 1;
    }
    return out;
  }
  bool recognize(const float* s, int64_t n, std::vector<Token>* out) override {
    ++calls;
    for (int64_t i = 0; i < n; ++i) {
      if (s[i] >= 1.0f) out->push_back({" w" + std::to_string(std::lround(s[i]) - 1), static_cast<double>(i) / kSampleRate});
    }
    return true;
  }
  int calls = 0;
};

// Every second starts with a marker sample (value = second + 1).
bool fake_audio(int64_t pos, int64_t n, float* out) {
  for (int64_t i = 0; i < n; ++i) {
    const int64_t p = pos + i;
    const int64_t in10 = p % (10 * kSampleRate);
    const bool on = in10 < 9.6 * kSampleRate;
    out[i] = !on ? 0.0f : p % kSampleRate == 0 ? static_cast<float>(p / kSampleRate + 1) : 0.5f;
  }
  return true;
}

}  // namespace

TEST(AsrWords, TokensBecomeWordsWithTimes) {
  const std::vector<Token> t{{" Anh", 0.2}, {" ơi", 0.5}, {",", 0.7}, {" b", 1.5}, {"ánh", 1.6}, {" mì", 1.9}, {" ?", 2.1}};
  const auto w = words_from_tokens(t, nullptr, 4 * kSampleRate);
  ASSERT_EQ(joined(w), "Anh ơi, bánh mì?");
  EXPECT_EQ(w[0].start_fl, kS / 5);
  EXPECT_EQ(w[0].end_fl, kS / 2);
  EXPECT_EQ(w[1].end_fl, kS * 11 / 10);  // at most 0.6 s after the last token
  EXPECT_EQ(w[2].start_fl, kS * 3 / 2);
}

TEST(AsrWords, WordEndsWhereTheSoundStops) {
  std::vector<float> pcm(2 * kSampleRate, 0.0f);
  for (int i = 0; i < kSampleRate / 4; ++i) pcm[static_cast<size_t>(i)] = 0.3f * std::sin(static_cast<float>(i) * 0.2f);
  const auto w = words_from_tokens({{" à", 0.0}}, pcm.data(), static_cast<int64_t>(pcm.size()));
  ASSERT_EQ(w.size(), 1u);
  EXPECT_NEAR(static_cast<double>(w[0].end_fl) / kS, 0.25, 0.03);
}

TEST(AsrWords, FirstTokenEmittedTooEarlyMovesToTheNextWord) {
  auto w = words_from_tokens({{" Anh", 0.02}, {" ơi", 1.5}}, nullptr, 3 * kSampleRate);
  EXPECT_NEAR(static_cast<double>(w[0].start_fl) / kS, 1.15, 0.001);
  EXPECT_EQ(w[0].end_fl, kS * 3 / 2);
}

TEST(AsrWords, BytePiecesAndDecomposedLettersAreJoined) {
  const auto w = words_from_tokens({{" t", 0.1}, {"<0xC3>", 0.1}, {"<0xAA>", 0.1}, {" e\xCC\x82", 0.4}}, nullptr, kSampleRate);
  EXPECT_EQ(joined(w), "tê ê");
}

TEST(AsrWords, LetterFolding) {
  EXPECT_EQ(word_key("ĐƯỢC!"), "được");
  EXPECT_EQ(word_key("\"Ở,"), "ở");
  std::string s;
  for (const uint32_t c : ac::text::utf8_decode("Đặng Thuỳ Ưng")) ac::text::utf8_append(s, base_cp(c));
  EXPECT_EQ(s, "Dang Thuy Ung");
}

TEST(AsrWords, FalsePhrasesAreDropped) {
  auto w = say("Mày ở đâu? Hãy subscribe cho kênh Ghiền Mì Gõ. Thật sự đấy.");
  EXPECT_EQ(drop_false_phrases(&w, default_false_phrases()), 7u);
  EXPECT_EQ(joined(w), "Mày ở đâu? Thật sự đấy.");
}

TEST(AsrWords, LoopsAreCutButShortRepeatsStay) {
  std::vector<Word> loop;
  for (int i = 0; i < 6; ++i)
    for (const auto& x : say("la la la.", i * 5.0)) loop.push_back(x);
  auto w = loop;
  EXPECT_EQ(drop_false_phrases(&w, {}), 15u);
  auto real = say("mày ở đâu? mày ở đâu? mày ở đâu?");
  EXPECT_EQ(drop_false_phrases(&real, {}), 0u);
}

TEST(AsrWords, NamesAreFixed) {
  auto w = say("bánh mì pew pew, gặp piu noi và UPU! popo");
  EXPECT_EQ(apply_names(&w, default_names()), 4u);
  EXPECT_EQ(joined(w), "bánh mì PewPew, gặp Pewnoy và Andipew! POPO");
  EXPECT_EQ(w[2].start_fl, kS / 2);
  EXPECT_EQ(w[2].end_fl, kS);
  auto masked = say("piu piu piu");
  EXPECT_EQ(apply_names(&masked, default_names()), 0u);  // item 14: never into a name
  auto two = say("pew, pew");
  EXPECT_EQ(apply_names(&two, default_names()), 0u);
}

TEST(AsrChunks, JoinedUpToTheLimitAndCutInPauses) {
  const int64_t s = kSampleRate;
  std::vector<float> pcm(static_cast<size_t>(100 * s), 0.5f);
  for (int64_t i = 80 * s; i < 80 * s + s / 5; ++i) pcm[static_cast<size_t>(i)] = 0;
  const auto c = plan_chunks({{1 * s, 10 * s}, {11 * s, 20 * s}, {21 * s, 35 * s}, {55 * s, 95 * s}}, pcm.data(), 100 * s,
                             28 * s, s / 5);
  ASSERT_EQ(c.size(), 4u);
  EXPECT_EQ(c[0].b, 20 * s + s / 5);
  EXPECT_NEAR(static_cast<double>(c[2].b) / s, 80.0, 0.5);  // no pause: the quietest place
  for (size_t i = 0; i < c.size(); ++i) {
    EXPECT_LE(c[i].b - c[i].a, 29 * s);
    if (i > 0) EXPECT_GE(c[i].a, c[i - 1].b);
  }
}

TEST(AsrTranscribe, BlocksJoinWithoutLosingOrRepeatingWords) {
  FakeRecognizer rec;
  const fs::path dir = temp_dir();
  const TranscriptStore store(dir);
  TranscribeJob job{"xxh3:abc", 5 * kS, 700 * kS, 800 * kS, 300 * kS};
  int64_t last = 0;
  auto r = transcribe(job, fake_audio, rec, &store, {}, [&](int64_t d) {
    EXPECT_GE(d, last);
    last = d;
  });
  ASSERT_EQ(r.code, AC_OK);
  EXPECT_EQ(last, 695 * kS);
  ASSERT_EQ(r.words.size(), 695u);
  for (size_t i = 0; i < r.words.size(); ++i) ASSERT_EQ(r.words[i].text, "w" + std::to_string(i + 5));
  EXPECT_EQ(r.words[400].start_fl, 405 * kS);

  // Any part of it again: from the store.
  rec.calls = 0;
  job.start_fl = 100 * kS;
  job.end_fl = 120 * kS;
  r = transcribe(job, fake_audio, rec, &store, {}, {});
  EXPECT_EQ(rec.calls, 0);
  EXPECT_EQ(r.recognized_fl, 0);
  EXPECT_EQ(r.words.size(), 20u);
  // Only the new part is recognised.
  job.end_fl = 750 * kS;
  r = transcribe(job, fake_audio, rec, &store, {}, {});
  EXPECT_EQ(r.recognized_fl, 50 * kS);
  EXPECT_EQ(r.words.size(), 650u);
  store.clear();
  EXPECT_EQ(store.usage_bytes(), 0);
  fs::remove_all(dir);
}

TEST(AsrTranscribe, CancelledRunContinuesAtTheLastBlock) {
  FakeRecognizer rec;
  const fs::path dir = temp_dir();
  const TranscriptStore store(dir);
  const TranscribeJob job{"xxh3:def", 0, 900 * kS, 900 * kS, 300 * kS};
  ac::core::CancelSource cancel;
  auto r = transcribe(job, fake_audio, rec, &store, cancel.token(), [&](int64_t d) {
    if (d > 650 * kS) cancel.cancel();
  });
  EXPECT_EQ(r.code, AC_ERR_CANCELLED);
  r = transcribe(job, fake_audio, rec, &store, {}, {});
  EXPECT_EQ(r.code, AC_OK);
  EXPECT_LE(r.recognized_fl, 330 * kS);
  EXPECT_EQ(r.words.size(), 900u);
  fs::remove_all(dir);
}

TEST(AsrTranscribe, DamagedStoreIsIgnored) {
  const fs::path dir = temp_dir();
  const TranscriptStore store(dir);
  store.save("v", "xxh3:1", {{0, kS, say("xin chào")}});
  ASSERT_EQ(store.load("v", "xxh3:1").size(), 1u);
  EXPECT_TRUE(store.load("v2", "xxh3:1").empty());
  for (auto& f : fs::recursive_directory_iterator(dir))
    if (f.is_regular_file()) fs::resize_file(f.path(), 20);
  EXPECT_TRUE(store.load("v", "xxh3:1").empty());
  EXPECT_TRUE(store.load("v", "../x").empty());
  fs::remove_all(dir);
}

TEST(AsrBundle, MissingBundleHasAReason) {
  const fs::path dir = temp_dir();
  EXPECT_EQ(check_bundle(dir.u8string()).reason, "bundle_missing");
  std::string message;
  EXPECT_EQ(load_sherpa(dir.u8string(), 1, &message), nullptr);
  EXPECT_EQ(message, "bundle_missing");
  fs::remove_all(dir);
}
