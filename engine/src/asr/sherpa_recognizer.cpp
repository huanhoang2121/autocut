#include "asr/sherpa_recognizer.h"

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <system_error>

#if defined(_WIN32)
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#else
#include <dlfcn.h>
#endif

#include "persist/file_io.h"

// Types and signatures only: every function is looked up at run time.
#include "../third_party/sherpa-onnx/c-api.h"

namespace fs = std::filesystem;

namespace ac::asr {
namespace {

#if defined(_WIN32)
constexpr const char* kLibrary = "sherpa-onnx-c-api.dll";
#elif defined(__APPLE__)
constexpr const char* kLibrary = "libsherpa-onnx-c-api.dylib";
#else
constexpr const char* kLibrary = "libsherpa-onnx-c-api.so";
#endif

struct Api {
#define AC_SHERPA_FN(name) decltype(&SherpaOnnx##name) name = nullptr
  AC_SHERPA_FN(CreateOfflineRecognizer);
  AC_SHERPA_FN(DestroyOfflineRecognizer);
  AC_SHERPA_FN(CreateOfflineStream);
  AC_SHERPA_FN(DestroyOfflineStream);
  AC_SHERPA_FN(AcceptWaveformOffline);
  AC_SHERPA_FN(DecodeOfflineStream);
  AC_SHERPA_FN(GetOfflineStreamResult);
  AC_SHERPA_FN(DestroyOfflineRecognizerResult);
  AC_SHERPA_FN(CreateVoiceActivityDetector);
  AC_SHERPA_FN(DestroyVoiceActivityDetector);
  AC_SHERPA_FN(VoiceActivityDetectorAcceptWaveform);
  AC_SHERPA_FN(VoiceActivityDetectorEmpty);
  AC_SHERPA_FN(VoiceActivityDetectorPop);
  AC_SHERPA_FN(VoiceActivityDetectorFront);
  AC_SHERPA_FN(DestroySpeechSegment);
  AC_SHERPA_FN(VoiceActivityDetectorFlush);
#undef AC_SHERPA_FN
};

void* open_library(const fs::path& path, std::string* message) {
#if defined(_WIN32)
  // Altered search path: onnxruntime.dll comes from the same folder, never
  // the older copy Windows keeps in System32.
  HMODULE h = LoadLibraryExW(fs::path(path).make_preferred().c_str(), nullptr, LOAD_WITH_ALTERED_SEARCH_PATH);
  if (h == nullptr) *message = "cannot load " + persist::to_u8(path.filename()) + ": " +
                               persist::error_text(static_cast<int>(GetLastError()));
  return h;
#else
  void* h = dlopen(path.c_str(), RTLD_NOW | RTLD_LOCAL);
  if (h == nullptr) *message = std::string("cannot load library: ") + dlerror();
  return h;
#endif
}

template <typename Fn>
bool find(void* lib, const char* name, Fn* out) {
#if defined(_WIN32)
  *out = reinterpret_cast<Fn>(reinterpret_cast<void*>(GetProcAddress(static_cast<HMODULE>(lib), name)));
#else
  *out = reinterpret_cast<Fn>(dlsym(lib, name));
#endif
  return *out != nullptr;
}

// Loaded once and kept: ONNX Runtime does not support being unloaded.
bool load_api(const fs::path& dir, Api* api, std::string* message) {
  void* lib = open_library(dir / persist::u8_path(kLibrary), message);
  if (lib == nullptr) return false;
  bool ok = true;
#define AC_SHERPA_FN(name)                                   \
  if (!find(lib, "SherpaOnnx" #name, &api->name)) {          \
    ok = false;                                              \
    *message = "sherpa-onnx library lacks SherpaOnnx" #name; \
  }
  AC_SHERPA_FN(CreateOfflineRecognizer)
  AC_SHERPA_FN(DestroyOfflineRecognizer)
  AC_SHERPA_FN(CreateOfflineStream)
  AC_SHERPA_FN(DestroyOfflineStream)
  AC_SHERPA_FN(AcceptWaveformOffline)
  AC_SHERPA_FN(DecodeOfflineStream)
  AC_SHERPA_FN(GetOfflineStreamResult)
  AC_SHERPA_FN(DestroyOfflineRecognizerResult)
  AC_SHERPA_FN(CreateVoiceActivityDetector)
  AC_SHERPA_FN(DestroyVoiceActivityDetector)
  AC_SHERPA_FN(VoiceActivityDetectorAcceptWaveform)
  AC_SHERPA_FN(VoiceActivityDetectorEmpty)
  AC_SHERPA_FN(VoiceActivityDetectorPop)
  AC_SHERPA_FN(VoiceActivityDetectorFront)
  AC_SHERPA_FN(DestroySpeechSegment)
  AC_SHERPA_FN(VoiceActivityDetectorFlush)
#undef AC_SHERPA_FN
  return ok;
}

// Silero VAD. False when the model cannot be loaded.
bool find_activity(const Api& api, const std::string& model, const float* samples, int64_t count, std::vector<Span>* out) {
  constexpr int kWindow = 512;
  // A new detector per call: segment positions count from its creation.
  SherpaOnnxVadModelConfig v;
  std::memset(&v, 0, sizeof(v));
  v.silero_vad.model = model.c_str();
  v.silero_vad.threshold = 0.4f;
  v.silero_vad.min_silence_duration = 0.25f;
  v.silero_vad.min_speech_duration = 0.1f;
  v.silero_vad.window_size = kWindow;
  v.silero_vad.max_speech_duration = 20.0f;
  v.sample_rate = kSampleRate;
  v.num_threads = 1;
  v.provider = "cpu";
  const SherpaOnnxVoiceActivityDetector* vad = api.CreateVoiceActivityDetector(&v, 60.0f);
  if (vad == nullptr) return false;
  const auto drain = [&] {
    while (api.VoiceActivityDetectorEmpty(vad) == 0) {
      const SherpaOnnxSpeechSegment* s = api.VoiceActivityDetectorFront(vad);
      if (s != nullptr) {
        out->push_back({s->start, s->start + s->n});
        api.DestroySpeechSegment(s);
      }
      api.VoiceActivityDetectorPop(vad);
    }
  };
  for (int64_t p = 0; p + kWindow <= count; p += kWindow) {
    api.VoiceActivityDetectorAcceptWaveform(vad, samples + p, kWindow);
    drain();
  }
  api.VoiceActivityDetectorFlush(vad);
  drain();
  api.DestroyVoiceActivityDetector(vad);
  return true;
}

class SherpaDetector final : public SpeechDetector {
 public:
  SherpaDetector(Api api, std::string model) : api_(api), model_(std::move(model)) {}
  bool detect(const float* samples, int64_t count, std::vector<Span>* out) override {
    return find_activity(api_, model_, samples, count, out);
  }

 private:
  Api api_;
  std::string model_;
};

class SherpaRecognizer final : public Recognizer {
 public:
  SherpaRecognizer(Api api, std::string version) : api_(api), version_(std::move(version)) {}
  ~SherpaRecognizer() override {
    if (rec_ != nullptr) api_.DestroyOfflineRecognizer(rec_);
  }

  bool create(const std::string& dir, int threads, const std::string& vocab = {}, const std::string& hotwords = {}) {
    dir_ = dir;
    threads_ = threads;
    const std::string enc = dir + "/encoder.int8.onnx", dec = dir + "/decoder.int8.onnx",
                      join = dir + "/joiner.int8.onnx", tokens = dir + "/tokens.txt", vad = dir + "/silero_vad.onnx";
    SherpaOnnxOfflineRecognizerConfig c;
    std::memset(&c, 0, sizeof(c));
    c.feat_config.sample_rate = kSampleRate;
    c.feat_config.feature_dim = 80;
    c.model_config.transducer.encoder = enc.c_str();
    c.model_config.transducer.decoder = dec.c_str();
    c.model_config.transducer.joiner = join.c_str();
    c.model_config.tokens = tokens.c_str();
    c.model_config.num_threads = threads;
    c.model_config.provider = "cpu";
    c.decoding_method = "greedy_search";
    if (!hotwords.empty()) {
      c.decoding_method = "modified_beam_search";
      c.max_active_paths = 4;
      c.hotwords_file = hotwords.c_str();
      c.hotwords_score = 1.5f;  // 3 heard nothing more on the sample clip
      c.model_config.modeling_unit = "bpe";
      c.model_config.bpe_vocab = vocab.c_str();
    }
    rec_ = api_.CreateOfflineRecognizer(&c);
    vad_model_ = vad;
    return rec_ != nullptr;
  }

  std::string version() const override { return version_; }

  std::unique_ptr<Recognizer> with_hints(const std::vector<std::string>& phrases, const fs::path& work_dir) override {
    std::string words, tokens, vocab;
    for (const auto& p : phrases) words += p + "\n";
    if (words.empty() || !persist::read_file(persist::u8_path(dir_) / "tokens.txt", &tokens).ok()) return nullptr;
    // "<token> <id>" -> "<token>\t<score>": frequent tokens have small ids.
    for (size_t a = 0; a < tokens.size();) {
      const size_t b = std::min(tokens.find('\n', a), tokens.size());
      const std::string line = tokens.substr(a, b - a);
      const size_t cut = line.rfind(' ');
      if (cut != std::string::npos && cut > 0)
        vocab += line.substr(0, cut) + "\t-" + std::to_string(std::max(0, std::atoi(line.c_str() + cut + 1) - 3)) + "\n";
      a = b + 1;
    }
    uint32_t hash = 2166136261u;
    for (const char c : words) hash = (hash ^ static_cast<unsigned char>(c)) * 16777619u;
    char tag[24];
    std::snprintf(tag, sizeof(tag), "-hint1-%08x", hash);
    std::error_code ec;
    fs::create_directories(work_dir, ec);
    const fs::path v = work_dir / (std::string("vocab") + tag), h = work_dir / (std::string("words") + tag);
    auto r = std::make_unique<SherpaRecognizer>(api_, version_ + tag);
    const bool ok = persist::write_file_durable(v, vocab).ok() && persist::write_file_durable(h, words).ok() &&
                    r->create(dir_, threads_, persist::to_u8(v), persist::to_u8(h));
    fs::remove(v, ec);
    fs::remove(h, ec);
    if (!ok) return nullptr;
    return r;
  }

  std::vector<Span> detect_speech(const float* samples, int64_t count) override {
    std::vector<Span> out;
    if (!find_activity(api_, vad_model_, samples, count, &out)) return {{0, count}};  // still usable: plan_chunks cuts long audio
    return out;
  }

  bool recognize(const float* samples, int64_t count, std::vector<Token>* out) override {
    const SherpaOnnxOfflineStream* st = api_.CreateOfflineStream(rec_);
    if (st == nullptr) return false;
    api_.AcceptWaveformOffline(st, kSampleRate, samples, static_cast<int32_t>(count));
    api_.DecodeOfflineStream(rec_, st);
    const SherpaOnnxOfflineRecognizerResult* r = api_.GetOfflineStreamResult(st);
    const bool ok = r != nullptr;
    if (ok && r->timestamps != nullptr && r->tokens_arr != nullptr) {
      for (int32_t i = 0; i < r->count; ++i) out->push_back({r->tokens_arr[i], static_cast<double>(r->timestamps[i])});
    }
    if (r != nullptr) api_.DestroyOfflineRecognizerResult(r);
    api_.DestroyOfflineStream(st);
    return ok;
  }

 private:
  Api api_;
  std::string version_;
  const SherpaOnnxOfflineRecognizer* rec_ = nullptr;
  std::string vad_model_;
  std::string dir_;
  int threads_ = 1;
};

}  // namespace

BundleInfo check_bundle(const std::string& dir_utf8) {
  BundleInfo info;
  std::string data;
  const fs::path dir = persist::u8_path(dir_utf8);
  if (dir_utf8.empty() || !persist::read_file(dir / "bundle.json", &data).ok()) {
    info.reason = "bundle_missing";
    return info;
  }
  const Json j = Json::parse(data, nullptr, false);
  if (!j.is_object() || !j.contains("files") || !j["files"].is_array()) {
    info.reason = "file_damaged: bundle.json";
    return info;
  }
  info.version = j.value("version", std::string());
  bool has_library = false;
  for (const auto& f : j["files"]) {
    const std::string name = f.value("name", std::string());
    const std::string os = f.value("os", std::string());
#if defined(_WIN32)
    const char* here = "windows";
#elif defined(__APPLE__)
    const char* here = "macos";
#else
    const char* here = "other";
#endif
    if (!os.empty() && os != here) continue;
    if (name == kLibrary) has_library = true;
    std::error_code ec;
    const auto size = fs::file_size(dir / persist::u8_path(name), ec);
    if (ec) {
      info.reason = "file_missing: " + name;
      return info;
    }
    if (static_cast<int64_t>(size) != f.value("size", int64_t{-1})) {
      info.reason = "file_damaged: " + name;
      return info;
    }
  }
  if (!has_library || info.version.empty()) {
    info.reason = "unsupported_platform";
    return info;
  }
  info.available = true;
  return info;
}

std::unique_ptr<Recognizer> load_sherpa(const std::string& dir_utf8, int threads, std::string* message) {
  const BundleInfo info = check_bundle(dir_utf8);
  if (!info.available) {
    *message = info.reason;
    return nullptr;
  }
  Api api;
  if (!load_api(persist::u8_path(dir_utf8), &api, message)) return nullptr;
  auto r = std::make_unique<SherpaRecognizer>(api, info.version);
  if (!r->create(dir_utf8, threads)) {
    *message = "the speech model could not be loaded";
    return nullptr;
  }
  return r;
}

std::unique_ptr<SpeechDetector> load_sherpa_detector(const std::string& dir_utf8, std::string* message) {
  const BundleInfo info = check_bundle(dir_utf8);
  if (!info.available) {
    *message = info.reason;
    return nullptr;
  }
  Api api;
  if (!load_api(persist::u8_path(dir_utf8), &api, message)) return nullptr;
  return std::make_unique<SherpaDetector>(api, dir_utf8 + "/silero_vad.onnx");
}

}  // namespace ac::asr
