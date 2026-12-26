// Where somebody speaks in a media file (F-071): from the transcripts on this
// device where there are some (F-036), else by voice activity detection, which
// is stored next to them. Never runs speech recognition.
#pragma once

#include <cstdint>
#include <functional>
#include <string>
#include <vector>

#include "asr/transcriber.h"
#include "asr/words.h"
#include "autocut_engine.h"
#include "core/cancel.h"

namespace ac::asr {

// Voice activity detection. detect() may run on several threads at once.
class SpeechDetector {
 public:
  virtual ~SpeechDetector() = default;
  // Speech segments in 16 kHz mono audio. False on failure.
  virtual bool detect(const float* samples, int64_t count, std::vector<Span>* out) = 0;
};

struct TimeRange {  // source time in flicks, [a, b)
  int64_t a = 0;
  int64_t b = 0;
  bool operator==(const TimeRange& o) const { return a == o.a && b == o.b; }
};
// Sorted, without overlaps and empty ranges; ranges at most `gap` apart joined.
std::vector<TimeRange> joined(std::vector<TimeRange> ranges, int64_t gap = 0);
std::vector<TimeRange> intersection(const std::vector<TimeRange>& a, const std::vector<TimeRange>& b);  // both joined

// Words at most 0.5 s apart are one range. Phrases recognisers invent and
// ranges of nothing but fillers ("a", "u", "um") are left out.
std::vector<TimeRange> speech_of_words(std::vector<Word> words);

// Version under which voice activity is stored, for a bundle version.
std::string activity_version(const std::string& bundle_version);

struct KnownSpeech {
  std::vector<TimeRange> speech;   // inside of what was asked for
  std::vector<TimeRange> missing;  // nothing is known about these
  bool transcript = false;         // what the answer is made of
  bool activity = false;
};
KnownSpeech known_speech(const TranscriptStore& store, const std::string& bundle_version, const std::string& fingerprint,
                         const std::vector<TimeRange>& wanted);

struct SpeechScan {
  ac_result code = AC_OK;
  std::string message;
  std::vector<TimeRange> speech;
};
// Listens to `missing` and saves block by block. media_fl: 0 = unknown.
// done(fl): time of `missing` that is finished. threads: parts of a block that
// are listened to at once.
SpeechScan scan_speech(const std::vector<TimeRange>& missing, int64_t media_fl, const AudioSource& audio, SpeechDetector& detector,
                       const TranscriptStore* store, const std::string& bundle_version, const std::string& fingerprint,
                       const core::CancelToken& cancel, const std::function<void(int64_t)>& done, int threads = 1);

}  // namespace ac::asr
