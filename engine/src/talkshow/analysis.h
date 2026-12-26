// What the talkshow rules need to know of a live (F-063): its transcript and
// measures of the whole file, both kept in the transcript store.
#pragma once

#include <cstdint>
#include <functional>
#include <memory>
#include <string>
#include <vector>

#include "asr/transcriber.h"
#include "autocut_engine.h"
#include "core/cancel.h"
#include "talkshow/rules.h"

namespace ac::talkshow {

inline constexpr int64_t kMaxSourceFl = 4 * 3600 * core::kFlicksPerSecond;  // F-063 item 1

std::string encode(const Measures& m);
bool decode(const std::string& data, Measures* out);
std::filesystem::path measures_file(const asr::TranscriptStore& store, const std::string& bundle_version,
                                    const std::string& fingerprint);

// What is stored about a live.
struct Known {
  std::vector<Word> raw;    // as recognised
  std::vector<Word> words;  // without phrases the recogniser invented
  std::vector<asr::Covered> ranges;  // recognised parts, words moved out
  std::shared_ptr<const Measures> measures;  // null: not measured
  // Everything of the live is there.
  bool complete() const;
};
Known load_known(const asr::TranscriptStore& store, const std::string& bundle_version, const std::string& fingerprint);

using Progress = std::function<void(double)>;  // 0..1
using Stop = std::function<bool()>;

struct AnalyzeJob {
  std::string fingerprint;
  std::string bundle_version;
  int64_t duration_fl = 0;
};
// The outside world of analyze(); tests put their own here.
struct AnalyzeIo {
  std::function<ac_result(std::shared_ptr<asr::Recognizer>*, std::string* message)> recognizer;  // called when needed
  asr::AudioSource audio;  // 16 kHz mono
  std::function<ac_result(Measures*, const Stop&, const Progress&, std::string* message)> measure;  // on its own thread
  std::function<void(const char* stage, double progress)> report;
};
struct AnalyzeOutcome {
  ac_result code = AC_OK;
  std::string message;
  bool reused_transcript = false, reused_measures = false;
  size_t word_count = 0;
};
// Recognises and measures at the same time what the store does not have yet.
// Cancelled or failed: recognised blocks stay, measures only when complete.
AnalyzeOutcome analyze(const AnalyzeJob& job, const AnalyzeIo& io, const asr::TranscriptStore& store,
                       const core::CancelToken& cancel);

#if defined(AC_HAVE_FFMPEG)
// Loudness of the whole sound and brightness of a key frame every 5 s.
ac_result measure_media(const std::string& path_utf8, int64_t duration_fl, Measures* out, const Stop& stop,
                        const Progress& progress, std::string* message);
#endif

}  // namespace ac::talkshow
