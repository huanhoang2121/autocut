#include "audio/audio_output.h"

#include <algorithm>
#include <chrono>
#include <cstring>

#include "audio/mixer.h"
#include "miniaudio.h"

#if defined(_WIN32)
// clang-format off
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <audioclient.h>
// clang-format on
#endif

namespace ac::audio {

struct AudioOutput::Impl {
  ma_context context{};
  bool context_ok = false;
  ma_device device{};
  bool device_ok = false;
#if defined(_WIN32)
  void* clock_client = nullptr;  // the client `clock` belongs to
  IAudioClock* clock = nullptr;
  UINT64 clock_rate = 0;
  void drop_clock() {
    if (clock != nullptr) clock->Release();
    clock = nullptr;
    clock_client = nullptr;
  }
#endif
};

namespace {
std::atomic<bool> g_null_device{false};

void data_callback(ma_device* dev, void* out, const void* /*in*/, ma_uint32 frames) {
  static_cast<AudioOutput*>(dev->pUserData)->on_callback(static_cast<float*>(out), frames);
}
}  // namespace

void AudioOutput::use_null_device(bool use_null) { g_null_device.store(use_null); }
bool AudioOutput::null_device() { return g_null_device.load(); }

std::unique_ptr<AudioOutput> AudioOutput::open(bool null_backend, std::string* message) {
  std::unique_ptr<AudioOutput> o(new AudioOutput());
  o->impl_ = std::make_unique<Impl>();
  ma_backend nb[] = {ma_backend_null};
  if (ma_context_init(null_backend ? nb : nullptr, null_backend ? 1 : 0, nullptr, &o->impl_->context) != MA_SUCCESS) {
    if (message != nullptr) *message = "audio context init failed";
    return nullptr;
  }
  o->impl_->context_ok = true;
  ma_device_config cfg = ma_device_config_init(ma_device_type_playback);
  cfg.playback.format = ma_format_f32;
  cfg.playback.channels = kChannels;
  cfg.sampleRate = kRate;
  cfg.dataCallback = &data_callback;
  cfg.pUserData = o.get();
  cfg.performanceProfile = ma_performance_profile_low_latency;
  if (ma_device_init(&o->impl_->context, &cfg, &o->impl_->device) != MA_SUCCESS) {
    if (message != nullptr) *message = "no audio output device";
    return nullptr;
  }
  o->impl_->device_ok = true;
  const ma_device& d = o->impl_->device;
  o->latency_ = static_cast<int64_t>(d.playback.internalPeriodSizeInFrames) * d.playback.internalPeriods *
                kRate / std::max<ma_uint32>(1, d.playback.internalSampleRate);
  o->backend_ = ma_get_backend_name(o->impl_->context.backend);
  o->capacity_ = kRate / 2;  // 0.5 s
  o->ring_.assign(static_cast<size_t>(o->capacity_) * kChannels, 0.0f);
  return o;
}

AudioOutput::~AudioOutput() {
  if (impl_) {
#if defined(_WIN32)
    if (impl_->device_ok) ma_device_stop(&impl_->device);
    impl_->drop_clock();
#endif
    if (impl_->device_ok) ma_device_uninit(&impl_->device);
    if (impl_->context_ok) ma_context_uninit(&impl_->context);
  }
}

bool AudioOutput::start() {
  if (running_.load()) return true;
  if (const int64_t measured = measured_.exchange(0)) latency_ = measured;
  written_ = 0;
  if (ma_device_start(&impl_->device) != MA_SUCCESS) return false;
  running_.store(true);
  return true;
}

void AudioOutput::stop() {
  if (!running_.exchange(false)) return;
  ma_device_stop(&impl_->device);
}

int AudioOutput::buffered_frames() const {
  return static_cast<int>(write_.load(std::memory_order_acquire) - read_.load(std::memory_order_acquire));
}

int AudioOutput::free_frames() const { return capacity_ - buffered_frames(); }

int AudioOutput::write(const float* in, int frames) {
  const uint64_t w = write_.load(std::memory_order_relaxed);
  const int n = std::min(frames, free_frames());
  for (int i = 0; i < n; ++i) {
    const size_t slot = static_cast<size_t>((w + static_cast<uint64_t>(i)) % static_cast<uint64_t>(capacity_));
    ring_[slot * kChannels] = in[i * kChannels];
    ring_[slot * kChannels + 1] = in[i * kChannels + 1];
  }
  write_.store(w + static_cast<uint64_t>(n), std::memory_order_release);
  return n;
}

void AudioOutput::clear() {
  read_.store(0);
  write_.store(0);
  played_.store(0);
  underruns_.store(0);
  origin_ns_.store(0);
}

int64_t AudioOutput::start_time_ns() const {
  // The first callbacks fill the device buffer in one go; after that a block
  // comes when there is room for it, late at worst.
  const int64_t played = frames_played();
  if (played < latency_ + kRate / 100) return 0;
  int64_t latency = latency_;
  if (has_clock_.load()) {
    // A few hundred ms of blocks: one that came on time is among them.
    if (played < kRate * 3 / 10) return 0;
    if (const int64_t measured = measured_.load()) latency = measured;
  }
  return origin_ns_.load(std::memory_order_acquire) + latency * 1'000'000'000 / kRate;
}

// What was given to the device and has not left the speaker yet. A block that
// comes late finds less of it, so the largest value counts, like the smallest
// origin above.
void AudioOutput::measure_latency(uint32_t frames) {
  written_ += frames;
#if defined(_WIN32)
  if (impl_->context.backend != ma_backend_wasapi) return;
  void* client = impl_->device.wasapi.pAudioClientPlayback;  // another one after a change of device
  if (client == nullptr) return;
  if (client != impl_->clock_client) {
    impl_->drop_clock();
    impl_->clock_client = client;
    const HRESULT hr = static_cast<IAudioClient*>(client)->GetService(__uuidof(IAudioClock),
                                                                      reinterpret_cast<void**>(&impl_->clock));
    if (FAILED(hr) || FAILED(impl_->clock->GetFrequency(&impl_->clock_rate)) || impl_->clock_rate == 0) {
      if (SUCCEEDED(hr)) impl_->clock->Release();
      impl_->clock = nullptr;
    }
    has_clock_.store(impl_->clock != nullptr);
  }
  UINT64 position = 0;
  if (impl_->clock == nullptr || FAILED(impl_->clock->GetPosition(&position, nullptr))) return;
  const double heard = static_cast<double>(position) / static_cast<double>(impl_->clock_rate) * kRate;
  if (heard < kRate / 20.0) return;  // the first moments are not steady
  const int64_t latency = written_ - static_cast<int64_t>(heard);
  // A change of device while playing starts its clock again: not a latency.
  if (latency > 0 && latency < kRate / 2 && latency > measured_.load()) measured_.store(latency);
#endif
}

void AudioOutput::on_callback(float* out, uint32_t frames) {
  const uint64_t r = read_.load(std::memory_order_relaxed);
  const uint64_t avail = write_.load(std::memory_order_acquire) - r;
  const uint32_t n = static_cast<uint32_t>(std::min<uint64_t>(avail, frames));
  for (uint32_t i = 0; i < n; ++i) {
    const size_t slot = static_cast<size_t>((r + i) % static_cast<uint64_t>(capacity_));
    out[i * kChannels] = ring_[slot * kChannels];
    out[i * kChannels + 1] = ring_[slot * kChannels + 1];
  }
  measure_latency(frames);
  if (n < frames) {
    std::memset(out + static_cast<size_t>(n) * kChannels, 0, static_cast<size_t>(frames - n) * kChannels * sizeof(float));
    underruns_.fetch_add(frames - n);
  }
  read_.store(r + n, std::memory_order_release);
  const int64_t played = played_.fetch_add(n, std::memory_order_release) + n;
  if (n > 0) {
    const int64_t now = std::chrono::duration_cast<std::chrono::nanoseconds>(
                            std::chrono::steady_clock::now().time_since_epoch()).count();
    const int64_t origin = now - played * 1'000'000'000 / kRate;
    const int64_t best = origin_ns_.load(std::memory_order_relaxed);  // only this thread writes while running
    if (best == 0 || origin < best) origin_ns_.store(origin, std::memory_order_release);
  }
}

}  // namespace ac::audio
