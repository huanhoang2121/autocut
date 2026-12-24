// Syllable bounds from the loudness of speech (F-053 item 7, F-054 item 3,
// ADR-008): one Vietnamese syllable is one bump between two dips. Pure code.
#pragma once

#include <cstdint>
#include <vector>

#include "asr/words.h"

namespace ac::asr {

struct Bounds {
  Span span;               // 16 kHz samples, padding included
  bool estimated = false;  // no clear dip: check by ear
  bool silent = false;     // nothing is said here (span is empty)
};

// Bumps of the audio, in order, without padding.
std::vector<Span> find_syllables(const float* samples, int64_t count);

// The syllable at sample `at`.
Bounds syllable_at(const float* samples, int64_t count, int64_t at);
// The syllable next to `from` on one side; silent when there is none within 1 s.
Bounds syllable_beside(const float* samples, int64_t count, Span from, bool right);

// Tightens the recogniser's times of a phrase of `syllables` syllables.
// `limit`: start of the next word (or count). `late`: the phrase starts with
// "đ", whose vowel comes about 0.1 s after the time the recogniser gives.
Bounds tighten(const float* samples, int64_t count, Span phrase, int syllables, int64_t limit, bool late);

}  // namespace ac::asr
