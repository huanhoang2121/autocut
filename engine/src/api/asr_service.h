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

namespace ac::api {

class AsrService {
 public:
  AsrService(std::string bundle_dir, std::filesystem::path store_dir)
      : bundle_dir_(std::move(bundle_dir)), store_(std::move(store_dir)) {}
  // Null + *message when the bundle is missing or damaged.
  std::shared_ptr<asr::Recognizer> recognizer(std::string* message);
  // Low memory: a running recognition keeps its own reference.
  void unload() {
    std::lock_guard<std::mutex> lock(mutex_);
    recognizer_.reset();
  }
  const asr::TranscriptStore& store() const { return store_; }
  const std::string& bundle_dir() const { return bundle_dir_; }
  std::atomic<bool> busy{false};  // one recognition at a time

 private:
  std::string bundle_dir_;
  asr::TranscriptStore store_;
  std::mutex mutex_;
  std::shared_ptr<asr::Recognizer> recognizer_;
};

}  // namespace ac::api
