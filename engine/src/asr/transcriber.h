// Offline transcription of one media file (ADR-004): audio -> voice activity
// -> chunks -> recogniser -> words, saved block by block in a store shared by
// all projects on this device, so an interrupted run continues where it was.
#pragma once

#include <filesystem>
#include <functional>
#include <memory>
#include <string>
#include <vector>

#include "asr/words.h"
#include "autocut_engine.h"
#include "core/cancel.h"
#include "core/flicks.h"
#include "persist/file_io.h"

namespace ac::asr {

// A speech model. Not thread-safe: one transcription at a time (AsrService).
class Recognizer {
 public:
  virtual ~Recognizer() = default;
  virtual std::string version() const = 0;  // part of the store key
  // Speech segments in 16 kHz mono audio.
  virtual std::vector<Span> detect_speech(const float* samples, int64_t count) = 0;
  // Tokens with times relative to samples[0]. False on failure.
  virtual bool recognize(const float* samples, int64_t count, std::vector<Token>* out) = 0;
  // A slower recogniser that listens for `phrases`; its version differs, so
  // its transcripts are stored apart. Null when not supported. `work_dir`
  // takes temporary files.
  virtual std::unique_ptr<Recognizer> with_hints(const std::vector<std::string>& phrases,
                                                 const std::filesystem::path& work_dir) {
    (void)phrases;
    (void)work_dir;
    return nullptr;
  }
};

// Fills `out` with `count` mono samples from position `pos` (16 kHz source
// samples), zeros outside the media. False on a read error.
using AudioSource = std::function<bool(int64_t pos, int64_t count, float* out)>;

struct Covered {  // recognised source range [a, b) in flicks and its words
  int64_t a = 0;
  int64_t b = 0;
  std::vector<Word> words;
};

// <root>/<model version>/<fingerprint>.json. Failures are never fatal: an
// unreadable entry counts as missing, a failed write is skipped.
class TranscriptStore {
 public:
  explicit TranscriptStore(std::filesystem::path root, int64_t limit_bytes = int64_t{1} << 30)
      : root_(std::move(root)), limit_(limit_bytes) {}
  std::vector<Covered> load(const std::string& version, const std::string& fingerprint) const;
  void save(const std::string& version, const std::string& fingerprint, const std::vector<Covered>& ranges) const;
  int64_t usage_bytes() const;
  const std::filesystem::path& root() const { return root_; }
  void clear() const;
  // Where data about a media file is kept; empty for a bad fingerprint.
  std::filesystem::path file(const std::string& version, const std::string& fingerprint, const char* extension = ".json") const;
  // Replaces a file of the store in one step, then applies the size limit.
  persist::IoStatus write(const std::filesystem::path& file, const std::string& data) const;

 private:
  void enforce_limit(const std::filesystem::path& keep) const;
  std::filesystem::path root_;
  int64_t limit_;
};

// Adds `piece` to sorted, disjoint `ranges`, joining neighbours that touch.
void add_covered(std::vector<Covered>* ranges, Covered piece);
// Parts of [a, b) not in `ranges`.
std::vector<Covered> missing_ranges(const std::vector<Covered>& ranges, int64_t a, int64_t b);

struct TranscribeJob {
  std::string fingerprint;
  int64_t start_fl = 0;  // source range wanted
  int64_t end_fl = 0;
  int64_t media_fl = 0;  // media duration (0 = unknown)
  int64_t block_fl = 300 * core::kFlicksPerSecond;
};

struct TranscribeResult {
  ac_result code = AC_OK;
  std::string message;
  std::vector<Word> words;      // raw recogniser output, source time, inside the range
  int64_t recognized_fl = 0;    // audio actually recognised (0 = all from the store)
};

// done(fl): recognised source time so far, monotonous, up to end - start.
TranscribeResult transcribe(const TranscribeJob& job, const AudioSource& audio, Recognizer& rec,
                            const TranscriptStore* store, const core::CancelToken& cancel,
                            const std::function<void(int64_t)>& done);

}  // namespace ac::asr
