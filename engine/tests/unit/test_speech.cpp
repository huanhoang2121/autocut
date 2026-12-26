// Where somebody speaks (F-071): transcripts first, then voice activity.
#include <gtest/gtest.h>

#include <filesystem>
#include <random>

#include "asr/speech.h"
#include "core/flicks.h"

using namespace ac::asr;
namespace fs = std::filesystem;

namespace {

constexpr int64_t S = ac::core::kFlicksPerSecond;

// Speech is every sample that is not zero.
class FakeDetector : public SpeechDetector {
 public:
  bool detect(const float* s, int64_t n, std::vector<Span>* out) override {
    ++calls;
    heard += n;
    for (int64_t i = 0; i < n; ++i) {
      if (s[i] == 0.0f) continue;
      if (out->empty() || out->back().b != i) out->push_back({i, i});
      out->back().b = i + 1;
    }
    return !broken;
  }
  int calls = 0;
  int64_t heard = 0;
  bool broken = false;
};

// Speech in seconds 2 .. 5 of every ten.
bool talk(int64_t pos, int64_t n, float* out) {
  for (int64_t i = 0; i < n; ++i) {
    const int64_t in10 = (pos + i) % (10 * kSampleRate);
    out[i] = in10 >= 2 * kSampleRate && in10 < 5 * kSampleRate ? 0.5f : 0.0f;
  }
  return true;
}

Word word(const char* text, double from, double to) {
  return {text, static_cast<int64_t>(from * S), static_cast<int64_t>(to * S)};
}

class SpeechStore : public ::testing::Test {
 protected:
  SpeechStore() : dir_(fs::temp_directory_path() / ("ac_speech_" + std::to_string(std::random_device{}()))), store_(dir_) {}
  ~SpeechStore() override {
    std::error_code ec;
    fs::remove_all(dir_, ec);
  }
  SpeechScan scan(const std::vector<TimeRange>& missing) {
    return scan_speech(missing, 0, talk, detector_, &store_, "m1", "fp", ac::core::CancelToken(), {});
  }
  fs::path dir_;
  TranscriptStore store_;
  FakeDetector detector_;
};

}  // namespace

TEST(SpeechOfWords, JoinsWordsAndDropsFillersAndInventions) {
  const auto r = speech_of_words({word("Anh", 1, 1.3), word("ơi", 1.7, 2), word("ừm,", 4, 4.4), word("À", 4.6, 5), word("ừ", 8, 8.2),
                                  word("đi", 8.6, 9), word("Hãy", 20, 20.2), word("subscribe", 20.2, 20.6), word("cho", 20.6, 20.8),
                                  word("kênh.", 20.8, 21)});
  EXPECT_EQ(r, (std::vector<TimeRange>{{S, 2 * S}, {8 * S, 9 * S}}));
  EXPECT_TRUE(speech_of_words({}).empty());
  EXPECT_TRUE(speech_of_words({word("ờ", 1, 2)}).empty());
}

TEST(SpeechRanges, JoinAndIntersect) {
  EXPECT_EQ(joined({{5, 9}, {0, 3}, {3, 4}, {7, 12}, {4, 4}}), (std::vector<TimeRange>{{0, 4}, {5, 12}}));
  EXPECT_EQ(intersection({{0, 4}, {5, 12}}, {{3, 6}, {11, 20}}), (std::vector<TimeRange>{{3, 4}, {5, 6}, {11, 12}}));
}

TEST_F(SpeechStore, OnlyListensToWhatIsNotKnown) {
  KnownSpeech k = known_speech(store_, "m1", "fp", {{0, 30 * S}});
  EXPECT_EQ(k.missing, (std::vector<TimeRange>{{0, 30 * S}}));
  EXPECT_FALSE(k.activity);
  SpeechScan s = scan(k.missing);
  ASSERT_EQ(s.code, AC_OK);
  EXPECT_EQ(s.speech, (std::vector<TimeRange>{{2 * S, 5 * S}, {12 * S, 15 * S}, {22 * S, 25 * S}}));
  k = known_speech(store_, "m1", "fp", {{3 * S, 40 * S}});
  EXPECT_TRUE(k.activity);
  EXPECT_EQ(k.speech, (std::vector<TimeRange>{{3 * S, 5 * S}, {12 * S, 15 * S}, {22 * S, 25 * S}}));
  EXPECT_EQ(k.missing, (std::vector<TimeRange>{{30 * S, 40 * S}}));
  EXPECT_FALSE(known_speech(store_, "m2", "fp", {{0, S}}).activity);  // another model
  EXPECT_GT(store_.usage_bytes(), 0);
  store_.clear();
  EXPECT_FALSE(known_speech(store_, "m1", "fp", {{0, S}}).activity);
}

TEST_F(SpeechStore, TranscriptsComeFirst) {
  // Recognised: 0 .. 10 s, and only a cough in it.
  store_.save("m1", "fp", {{0, 10 * S, {word("ừ", 2, 3)}}});
  KnownSpeech k = known_speech(store_, "m1", "fp", {{0, 20 * S}});
  EXPECT_TRUE(k.transcript);
  EXPECT_TRUE(k.speech.empty());
  EXPECT_EQ(k.missing, (std::vector<TimeRange>{{10 * S, 20 * S}}));
  scan(k.missing);
  k = known_speech(store_, "m1", "fp", {{0, 20 * S}});
  EXPECT_TRUE(k.transcript && k.activity);
  EXPECT_EQ(k.speech, (std::vector<TimeRange>{{12 * S, 15 * S}}));
  EXPECT_TRUE(k.missing.empty());
}

TEST_F(SpeechStore, LongFilesGoInBlocksAndPiecesOfOneTakeTogether) {
  int64_t last = 0;
  SpeechScan s = scan_speech({{0, 1000 * S}}, 1000 * S, talk, detector_, &store_, "m1", "fp", ac::core::CancelToken(), [&](int64_t fl) {
    EXPECT_GT(fl, last);
    last = fl;
  });
  EXPECT_EQ(s.speech.size(), 100u);
  EXPECT_EQ(last, 1000 * S);
  EXPECT_EQ(detector_.calls, 9);
  // 100 cuts of half a second each: read once, stored without the gaps.
  store_.clear();
  detector_ = {};
  std::vector<TimeRange> pieces;
  for (int i = 0; i < 100; ++i) pieces.push_back({i * S, i * S + S / 2});
  EXPECT_EQ(scan(pieces).code, AC_OK);
  EXPECT_EQ(detector_.calls, 1);
  const KnownSpeech k = known_speech(store_, "m1", "fp", {{0, 100 * S}});
  EXPECT_EQ(k.missing.size(), 100u);
  EXPECT_EQ(k.missing[0], (TimeRange{S / 2, S}));
}

TEST_F(SpeechStore, ThreadsFindTheSame) {
  class Quiet : public FakeDetector {  // no counters: detect() runs on several threads
   public:
    bool detect(const float* s, int64_t n, std::vector<Span>* out) override { return FakeDetector().detect(s, n, out); }
  } quiet;
  const auto run = [&](int threads) {
    return scan_speech({{3 * S, 400 * S}}, 0, talk, quiet, nullptr, "m1", "fp", ac::core::CancelToken(), {}, threads).speech;
  };
  EXPECT_EQ(run(4), run(1));
  EXPECT_EQ(run(1).size(), 40u);
}

TEST_F(SpeechStore, FailuresAndCancel) {
  detector_.broken = true;
  EXPECT_EQ(scan({{0, S}}).code, AC_ERR_INTERNAL);
  detector_.broken = false;
  ac::core::CancelSource stop;
  const SpeechScan s = scan_speech({{0, 900 * S}}, 0, talk, detector_, &store_, "m1", "fp", stop.token(), [&](int64_t) { stop.cancel(); });
  EXPECT_EQ(s.code, AC_ERR_CANCELLED);
  EXPECT_EQ(known_speech(store_, "m1", "fp", {{0, 900 * S}}).missing, (std::vector<TimeRange>{{120 * S, 900 * S}}));  // kept so far
}
