// Pure helpers for speech recognition results (F-036): tokens -> words with
// times, false-phrase filter, proper-name dictionary, audio chunk planning.
// No model or FFmpeg needed; everything here is unit-tested.
#pragma once

#include <cstdint>
#include <string>
#include <vector>

#include <nlohmann/json.hpp>

#include "text/text_layer.h"

namespace ac::asr {

using Json = nlohmann::json;
using Word = text::WordSpan;  // times in flicks (source or timeline, as documented)

inline constexpr int kSampleRate = 16000;

// One recognised piece of text; a leading space starts a new word.
struct Token {
  std::string text;
  double start_s = 0;
};

struct Span {  // samples at 16 kHz
  int64_t a = 0;
  int64_t b = 0;
};

// Lower case for Latin letters incl. Vietnamese; fold_accents also drops tone
// and vowel marks. One code point in, one out.
uint32_t lower_cp(uint32_t cp);
uint32_t base_cp(uint32_t cp);
// Lower case, without punctuation at both ends (word comparison key).
std::string word_key(const std::string& word);
bool ends_phrase(const std::string& word);    // . , ? ! : ; and the ellipsis
bool ends_sentence(const std::string& word);  // . ? ! and the ellipsis

// Joins tokens into NFC words. `samples` is the audio the tokens were
// recognised from (token times are relative to its start); word ends are found
// from the energy drop, at most 0.6 s after the last token of the word.
// Returned times are flicks relative to samples[0].
std::vector<Word> words_from_tokens(const std::vector<Token>& tokens, const float* samples, int64_t count);

// Phrases recognisers invent on music or silence (F-036 item 13).
const std::vector<std::string>& default_false_phrases();
// Removes sentences containing one of `phrases`, and repeats of one sentence
// (3 or more in a row spanning over 20 s). Returns the number of words removed.
size_t drop_false_phrases(std::vector<Word>* words, const std::vector<std::string>& phrases);

struct NameEntry {  // F-036 item 14
  std::string right;
  std::vector<std::string> heard;
};
const std::vector<NameEntry>& default_names();
std::vector<NameEntry> names_from_json(const Json& j);  // [{"right":..,"heard":[..]}]
// Replaces misheard names by whole syllables; also fixes the letter case.
size_t apply_names(std::vector<Word>* words, const std::vector<NameEntry>& names);

// Groups speech segments (sorted) into chunks of at most max_len samples, cut
// only in pauses: long context recognises better than single phrases. Longer
// segments are cut at their quietest place. Chunks get up to `pad` samples of
// the surrounding pause.
std::vector<Span> plan_chunks(const std::vector<Span>& speech, const float* samples, int64_t count, int64_t max_len,
                              int64_t pad);

Json words_to_json(const std::vector<Word>& words);
std::vector<Word> words_from_json(const Json& j);  // skips bad entries

}  // namespace ac::asr
