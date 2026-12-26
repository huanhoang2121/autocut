// The speech model of an engine (loaded on first use, kept until the engine is
// destroyed: loading takes seconds) and its transcript store (F-036).
#pragma once

#include <atomic>
#include <filesystem>
#include <memory>
#include <mutex>
#include <string>

#include "asr/sherpa_recognizer.h"
#include "asr/transcriber.h"
#include "talkshow/analysis.h"

namespace ac::api {

class AsrService {
 public:
  AsrService(std::string bundle_dir, std::filesystem::path store_dir)
      : bundle_dir_(std::move(bundle_dir)), store_(std::move(store_dir)) {}
  // Null + *message when the bundle is missing or damaged.
  std::shared_ptr<asr::Recognizer> recognizer(std::string* message);
  // Listens for these phrases too (F-053 item 12). Null when not supported.
  std::shared_ptr<asr::Recognizer> hinted(asr::Recognizer& base, const std::vector<std::string>& phrases) {
    std::lock_guard<std::mutex> lock(mutex_);
    if (!hinted_ || hinted_for_ != phrases) {
      hinted_ = base.with_hints(phrases, store_.root() / "tmp");
      hinted_for_ = phrases;
    }
    return hinted_;
  }
  // Voice activity only (F-071), without the big models. Null + *message.
  std::shared_ptr<asr::SpeechDetector> detector(std::string* message) {
    std::lock_guard<std::mutex> lock(mutex_);
    if (!detector_) detector_ = asr::load_sherpa_detector(bundle_dir_, message);
    return detector_;
  }
  // What is stored about a live (F-063); the last one asked for stays in memory.
  std::shared_ptr<const talkshow::Known> live(const std::string& fingerprint);
  void forget_live();
  // Low memory: a running recognition keeps its own reference.
  void unload() {
    std::lock_guard<std::mutex> lock(mutex_);
    recognizer_.reset();
    hinted_.reset();
    forget_live();
  }
  const asr::TranscriptStore& store() const { return store_; }
  const std::string& bundle_dir() const { return bundle_dir_; }
  std::atomic<bool> busy{false};  // one recognition at a time

 private:
  std::string bundle_dir_;
  asr::TranscriptStore store_;
  std::mutex mutex_;
  std::shared_ptr<asr::Recognizer> recognizer_, hinted_;
  std::shared_ptr<asr::SpeechDetector> detector_;
  std::vector<std::string> hinted_for_;
  std::mutex live_mutex_;
  std::shared_ptr<const talkshow::Known> live_;
  std::string live_stamp_;  // the files it was read from
};

}  // namespace ac::api
