// Rules that find question + answer clips in a talkshow (F-063). Pure code:
// recognised words, loudness and picture brightness in, proposals out. Reading
// media is in talkshow/analysis.h, how the rules work in
// docs/03-architecture/m3-talkshow-auto.md.
//
// All times are source time in flicks. No edge of a clip, cut or range is ever
// inside of a word.
#pragma once

#include <cstdint>
#include <functional>
#include <optional>
#include <string>
#include <vector>

#include "asr/profanity.h"
#include "asr/words.h"
#include "core/flicks.h"

namespace ac::talkshow {

using asr::Json;
using asr::Word;

inline constexpr int64_t kLoudStepFl = 10 * core::kFlicksPerMillisecond;
inline constexpr int64_t kLumaStepFl = 5 * core::kFlicksPerSecond;

struct Range {  // [a, b)
  int64_t a = 0;
  int64_t b = 0;
  bool operator==(const Range& o) const { return a == o.a && b == o.b; }
};

// What was measured of the whole source.
struct Measures {
  int64_t duration_fl = 0;
  // One value per kLoudStepFl: -dBFS * 2, 0 = full scale, 255 = silence.
  std::vector<uint8_t> loud;
  // One value per kLumaStepFl: mean luma 0..255, full range. Empty: no picture.
  std::vector<float> luma;

  bool has_sound() const { return !loud.empty(); }
  double db(int64_t fl) const;                 // dBFS, -127.5 outside
};

struct Rules {
  double dark_below = 25;
  bool use_brightness = true;
  std::vector<std::string> question_strong, question_weak, lead_in, trailing, answer_end, song_answer;
  std::vector<std::vector<std::string>> drop_auto;  // all phrases of one entry
  std::vector<std::string> suggest_drop, phone_call, talk_end, long_drop;
  double min_sec = 20, short_sec = 30, max_sec = 180, merge_sec = 20, min_answer_sec = 10;
  double head_pad_sec = 0.4, tail_pad_sec = 1.0;
  std::optional<int> max_selected;
};
const Rules& default_rules();
Json to_json(const Rules& r);
// Fields left out keep their default. Throws std::invalid_argument "bad_rules: ..".
Rules rules_from_json(const Json& j);

struct Cut {
  Range range;
  std::string reason;  // donate | side_question | replay | song
};

struct Proposal {
  std::string id;    // stays the same when other rules find the same question
  std::string list;  // main | short | dropped
  bool selected = false;
  Range range;
  std::vector<Cut> cuts;  // sorted, inside of range
  int64_t duration_fl = 0;  // without the cuts
  std::string title;
  Range question;  // empty: no question
  std::string question_text;
  std::vector<std::string> flags;
  std::string reason;        // dropped only
  std::string not_selected;  // flag | limit | short | ""
  bool has_flag(const char* f) const;
};

struct Section {
  Range range;
  bool talk = true;
};

struct Result {
  int64_t duration_fl = 0;
  bool has_speech = false;
  std::vector<std::string> warnings;
  std::vector<Section> sections;
  Range talk;
  std::vector<Proposal> proposals;  // by time
  std::vector<Range> long_ranges;
};
Json to_json(const Result& r);

struct Input {
  const std::vector<Word>* words = nullptr;  // recogniser output, sorted
  const Measures* measures = nullptr;
  std::vector<asr::NameEntry> names = asr::default_names();
  // Does the text fit the title template? Null: always.
  std::function<bool(const std::string&)> title_fits;
};
Result propose(const Input& in, const Rules& rules);

// Quietest moments of [a, b), at least 3 dB below both sides (150 ms).
std::vector<int64_t> dips(const Measures& m, int64_t a, int64_t b);

}  // namespace ac::talkshow
