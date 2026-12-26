// Captions (F-036): text clips on the subtitle track, with a time per word
// (karaoke). This file splits recognised words into short phrases, holds the
// captions.* commands, SRT, and keeps automatic captions with their clip.
//
// Clip::extra["caption"] = {"source":"auto"|"manual"|"srt",
//   "trackId": track of the recognised clip (auto only),
//   "edited": text or times changed by hand, "estimated": word times guessed}
#pragma once

#include <functional>
#include <string>
#include <vector>

#include "asr/words.h"
#include "model/editor.h"

namespace ac::model {

inline constexpr int kDefaultPhraseWords = 3;  // F-036 item 4a
inline constexpr int kMaxPhraseWords = 5;

// Splits words (timeline time) into phrases of at most max_words: at pauses of
// 300 ms or more, after punctuation, else balanced (4 = 2+2, 7 = 3+2+2).
// `fits` (optional) tells if a phrase fits one line; wider ones are split.
// Gaps under 150 ms are closed by extending the word before the gap.
std::vector<std::vector<asr::Word>> split_phrases(const std::vector<asr::Word>& words, int max_words,
                                                  const std::function<bool(const std::vector<asr::Word>&)>& fits);

// Word times for `content` in [0, duration) in proportion to the letters.
std::vector<asr::Word> estimate_words(const std::string& content, int64_t duration_fl);

// One automatic caption: words in timeline time, and the track they come from.
struct CaptionRow {
  Id track;
  std::vector<asr::Word> words;
};
// Puts captions on the subtitle track, snapped to frames, never overlapping.
// `dropped` counts those without room. Returns how many were added.
size_t place_captions(Editor& ed, std::vector<CaptionRow> rows, const Json& look, size_t* dropped, Json& result);

bool is_caption_command(const std::string& cmd);
void apply_caption_command(Editor& ed, const std::string& cmd, const Json& command, Json& result);

// After a command on other clips: automatic captions follow the source
// position of their clip (item 10). Captions left without content are removed.
void captions_follow(const Document& before, Document& next, const std::string& cmd);

// After clip.trim / clip.split of a text clip with words: keeps word times
// inside the clip (trim stretches them, split shares them out).
void refit_words(const Document& before, Document& next, const std::string& cmd, const Json& command,
                 const Json& result);

Json captions_view(const Document& doc);    // [{id,startFl,endFl,text,words,source,edited,estimated}]
std::string captions_srt(const Document& doc);  // as shown: "piu" for muted words
std::string caption_text(const Json& text);      // the words of a text object joined

}  // namespace ac::model
