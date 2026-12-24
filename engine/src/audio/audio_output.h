// Audio output device (miniaudio) with a lock-free single-producer ring buffer
// and the playback clock (frames actually played). 48 kHz stereo float.
#pragma once

#include <atomic>
#include <cstdint>
#include <memory>
#include <string>
#include <vector>

namespace ac::audio {

class AudioOutput {
 public:
  // null_backend: miniaudio's null device (real-time pacing, no sound) — tests
  // and machines without an audio device.
  static std::unique_ptr<AudioOutput> open(bool null_backend, std::string* message);
  // Tests/CI: every device opened by the engine from now on is the null one.
  static void use_null_device(bool use_null);
  static bool null_device();
  ~AudioOutput();
  AudioOutput(const AudioOutput&) = delete;
  AudioOutput& operator=(const AudioOutput&) = delete;

  bool start();
  void stop();  // blocks until the device callback stopped
  bool running() const { return running_.load(); }

  // Producer side (one thread). Returns frames accepted.
  int write(const float* interleaved, int frames);
  int free_frames() const;
  int buffered_frames() const;
  // Only while stopped.
  void clear();

  // Frames of real audio handed to the device since the last clear().
  int64_t frames_played() const { return played_.load(std::memory_order_acquire); }
  // Steady-clock time (ns) at which the first frame since clear() leaves the
  // speaker, by the clock of the device where it has one; 0 = not known yet.
  int64_t start_time_ns() const;
  int64_t underrun_frames() const { return underruns_.load(); }
  // From the callback to the speaker. An estimate from the buffer sizes until
  // the device told better; never changes while running.
  int64_t latency_frames() const { return latency_; }
  const std::string& backend_name() const { return backend_; }

  void on_callback(float* out, uint32_t frames);  // device thread

 private:
  AudioOutput() = default;
  struct Impl;
  std::unique_ptr<Impl> impl_;
  std::vector<float> ring_;
  int capacity_ = 0;  // frames
  std::atomic<uint64_t> read_{0}, write_{0};
  std::atomic<int64_t> played_{0}, underruns_{0};
  std::atomic<int64_t> origin_ns_{0};  // smallest "now - time of the frames handed over"
  std::atomic<bool> running_{false};
  int64_t latency_ = 0;
  void measure_latency(uint32_t frames);
  int64_t written_ = 0;                // device thread: frames given since start(), silence too
  std::atomic<int64_t> measured_{0};   // latency by the device clock; 0 = not known
  std::atomic<bool> has_clock_{false};
  std::string backend_;
};

}  // namespace ac::audio
