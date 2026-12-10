#include "audio/audio_output.h"

#include <algorithm>
#include <cstring>

#include "audio/mixer.h"
#include "miniaudio.h"

namespace ac::audio {

struct AudioOutput::Impl {
  ma_context context{};
  bool context_ok = false;
  ma_device device{};
  bool device_ok = false;
};

namespace {
void data_callback(ma_device* dev, void* out, const void* /*in*/, ma_uint32 frames) {
  static_cast<AudioOutput*>(dev->pUserData)->on_callback(static_cast<float*>(out), frames);
}
}  // namespace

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
    if (impl_->device_ok) ma_device_uninit(&impl_->device);
    if (impl_->context_ok) ma_context_uninit(&impl_->context);
  }
}

bool AudioOutput::start() {
  if (running_.load()) return true;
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
  if (n < frames) {
    std::memset(out + static_cast<size_t>(n) * kChannels, 0, static_cast<size_t>(frames - n) * kChannels * sizeof(float));
    underruns_.fetch_add(frames - n);
  }
  read_.store(r + n, std::memory_order_release);
  played_.fetch_add(n, std::memory_order_release);
}

}  // namespace ac::audio
