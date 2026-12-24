#include "audio/wasapi_input.h"

#if defined(_WIN32)

// clang-format off
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <audioclient.h>
#include <mmdeviceapi.h>
// clang-format on

#include <atomic>
#include <cstdio>
#include <cstring>
#include <future>
#include <thread>
#include <utility>
#include <vector>

#include "audio/mixer.h"

namespace ac::audio {
namespace {

constexpr REFERENCE_TIME kBuffer = 2'000'000;  // 200 ms: room when the machine is busy

template <class T>
class Com {
 public:
  Com() = default;
  ~Com() { reset(); }
  Com(const Com&) = delete;
  Com& operator=(const Com&) = delete;
  void reset() {
    if (p_ != nullptr) p_->Release();
    p_ = nullptr;
  }
  T* operator->() const { return p_; }
  T* get() const { return p_; }
  T** put() {
    reset();
    return &p_;
  }

 private:
  T* p_ = nullptr;
};

class WasapiInput final : public AudioInput {
 public:
  WasapiInput(std::wstring device, InputSink* sink) : device_(std::move(device)), sink_(sink) {}
  ~WasapiInput() override {
    closing_.store(true);
    if (event_ != nullptr) SetEvent(event_);
    if (thread_.joinable()) thread_.join();
    if (event_ != nullptr) CloseHandle(event_);
  }

  HRESULT open(const char** step) {
    event_ = CreateEventW(nullptr, FALSE, FALSE, nullptr);
    if (event_ == nullptr) return E_OUTOFMEMORY;
    std::promise<HRESULT> opened;
    std::future<HRESULT> result = opened.get_future();
    thread_ = std::thread([this, &opened] { run(&opened); });
    const HRESULT hr = result.get();
    *step = step_;
    return hr;
  }

 private:
  HRESULT init(IMMDevice* device, bool raw) {
    step_ = "activate";
    HRESULT hr = device->Activate(__uuidof(IAudioClient2), CLSCTX_ALL, nullptr, reinterpret_cast<void**>(client_.put()));
    if (FAILED(hr)) return hr;
    if (raw) {
      // Voice processing of the system and the driver (noise, echo, level)
      // holds the sound back by an amount nobody reports: 86 ms on a laptop.
      AudioClientProperties props{};
      props.cbSize = sizeof(props);
      props.eCategory = AudioCategory_Other;
      props.Options = AUDCLNT_STREAMOPTIONS_RAW;
      step_ = "raw mode";
      hr = client_->SetClientProperties(&props);
      if (FAILED(hr)) return hr;
    }
    WAVEFORMATEX f{};
    f.wFormatTag = WAVE_FORMAT_IEEE_FLOAT;
    f.nChannels = 1;
    f.nSamplesPerSec = kRate;
    f.wBitsPerSample = 32;
    f.nBlockAlign = 4;
    f.nAvgBytesPerSec = kRate * 4;
    step_ = "initialize";
    hr = client_->Initialize(AUDCLNT_SHAREMODE_SHARED,
                             AUDCLNT_STREAMFLAGS_EVENTCALLBACK | AUDCLNT_STREAMFLAGS_AUTOCONVERTPCM |
                                 AUDCLNT_STREAMFLAGS_SRC_DEFAULT_QUALITY,
                             kBuffer, 0, &f, nullptr);
    if (FAILED(hr)) return hr;
    step_ = "start";
    hr = client_->SetEventHandle(event_);
    if (SUCCEEDED(hr)) hr = client_->GetService(__uuidof(IAudioCaptureClient), reinterpret_cast<void**>(capture_.put()));
    if (SUCCEEDED(hr)) hr = client_->Start();
    return hr;
  }

  HRESULT start() {
    step_ = "find device";
    Com<IMMDeviceEnumerator> devices;
    HRESULT hr = CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL, IID_PPV_ARGS(devices.put()));
    if (FAILED(hr)) return hr;
    // This device until it is closed: never another microphone (F-020).
    Com<IMMDevice> device;
    hr = device_.empty() ? devices->GetDefaultAudioEndpoint(eCapture, eConsole, device.put())
                         : devices->GetDevice(device_.c_str(), device.put());
    if (FAILED(hr)) return hr;
    hr = init(device.get(), true);
    if (FAILED(hr) && hr != E_ACCESSDENIED && hr != AUDCLNT_E_DEVICE_IN_USE) hr = init(device.get(), false);
    return hr;
  }

  void run(std::promise<HRESULT>* opened) {
    const HRESULT com = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    const HRESULT hr = start();
    opened->set_value(hr);  // *opened is gone after this
    if (SUCCEEDED(hr)) {
      SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_TIME_CRITICAL);
      bool ok = true;
      while (ok && !closing_.load()) {
        // Without the event for a while the packets are looked for anyway.
        WaitForSingleObject(event_, 100);
        ok = drain();
      }
      client_->Stop();
      if (!ok && !closing_.load()) sink_->on_input_lost();
    }
    capture_.reset();
    client_.reset();
    if (SUCCEEDED(com)) CoUninitialize();
  }

  // False = the device is gone.
  bool drain() {
    for (;;) {
      if (closing_.load()) return true;
      UINT32 waiting = 0;
      if (FAILED(capture_->GetNextPacketSize(&waiting))) return false;
      if (waiting == 0) return true;
      BYTE* data = nullptr;
      UINT32 frames = 0;
      DWORD flags = 0;
      UINT64 at = 0, qpc = 0;  // 100 ns, when the first sample was captured
      const HRESULT hr = capture_->GetBuffer(&data, &frames, &flags, &at, &qpc);
      if (FAILED(hr)) return false;
      if (hr == AUDCLNT_S_BUFFER_EMPTY) return true;
      const int64_t now = steady_now_ns();
      // steady_clock is the performance counter on Windows.
      int64_t end = static_cast<int64_t>(qpc) * 100 + static_cast<int64_t>(frames) * 1'000'000'000 / kRate;
      if ((flags & AUDCLNT_BUFFERFLAGS_TIMESTAMP_ERROR) != 0 || end > now + 100'000'000 || end < now - 1'000'000'000) end = now;
      if ((flags & AUDCLNT_BUFFERFLAGS_SILENT) != 0) {
        silence_.assign(frames, 0.0f);
        sink_->on_input(silence_.data(), frames, end);
      } else {
        sink_->on_input(reinterpret_cast<const float*>(data), frames, end);
      }
      if (FAILED(capture_->ReleaseBuffer(frames))) return false;
    }
  }

  std::wstring device_;
  InputSink* sink_;
  HANDLE event_ = nullptr;
  std::atomic<bool> closing_{false};
  const char* step_ = "";
  std::vector<float> silence_;
  Com<IAudioClient2> client_;
  Com<IAudioCaptureClient> capture_;
  std::thread thread_;
};

}  // namespace

std::unique_ptr<AudioInput> open_wasapi_input(const std::wstring& device, InputSink* sink, std::string* reason,
                                              std::string* detail) {
  auto input = std::make_unique<WasapiInput>(device, sink);
  const char* step = "";
  const HRESULT hr = input->open(&step);
  if (SUCCEEDED(hr)) return input;
  *reason = hr == E_ACCESSDENIED                                                          ? "mic_denied"
            : hr == AUDCLNT_E_DEVICE_IN_USE || hr == AUDCLNT_E_EXCLUSIVE_MODE_NOT_ALLOWED ? "mic_busy"
                                                                                          : "no_mic";
  char text[64];
  std::snprintf(text, sizeof(text), "microphone: %s failed (0x%08lx)", step, static_cast<unsigned long>(hr));
  *detail = text;
  return nullptr;
}

}  // namespace ac::audio

#endif
