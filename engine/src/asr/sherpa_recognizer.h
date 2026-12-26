// VietASR (Zipformer transducer, int8) + Silero VAD through the sherpa-onnx
// C API. The runtime libraries are loaded on first use from the bundle folder,
// so the engine works without them (F-036 then reports a missing model).
//
// Bundle folder (<resources>/asr): bundle.json, sherpa-onnx-c-api + onnxruntime
// libraries, encoder/decoder/joiner.int8.onnx, tokens.txt, silero_vad.onnx.
#pragma once

#include <memory>
#include <string>

#include "asr/speech.h"
#include "asr/transcriber.h"

namespace ac::asr {

struct BundleInfo {
  bool available = false;
  std::string reason;   // why not: "bundle_missing", "file_missing: x", "file_damaged: x", "unsupported_platform"
  std::string version;  // model version of bundle.json
};
// Cheap check (names and sizes), no loading.
BundleInfo check_bundle(const std::string& dir_utf8);

// Loads libraries and models (several seconds). Null + *message on failure.
std::unique_ptr<Recognizer> load_sherpa(const std::string& dir_utf8, int threads, std::string* message);
// Only the voice activity detector: a small model, loaded in no time.
std::unique_ptr<SpeechDetector> load_sherpa_detector(const std::string& dir_utf8, std::string* message);

}  // namespace ac::asr
