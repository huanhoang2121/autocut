#include "audio/audition.h"

#include <algorithm>
#include <chrono>
#include <memory>
#include <vector>

#include "audio/audio_output.h"
#include "audio/audio_reader.h"
#include "audio/mixer.h"

namespace ac::audio {

void Audition::stop_locked() {
  stop_.store(true);
  if (thread_.joinable()) thread_.join();
  playing_.store(false);
}

void Audition::stop() {
  std::lock_guard<std::mutex> lock(control_m_);
  stop_locked();
}

Audition::State Audition::state() const {
  State s;
  s.playing = playing_.load();
  s.position_fl = position_.load();
  s.duration_fl = duration_.load();
  std::lock_guard<std::mutex> lock(error_m_);
  s.error = error_;
  return s;
}

void Audition::fail(const char* reason) {
  std::lock_guard<std::mutex> lock(error_m_);
  error_ = reason;
}

#if defined(AC_HAVE_FFMPEG)

bool Audition::play(const std::string& path, int64_t start_fl) {
  std::lock_guard<std::mutex> lock(control_m_);
  stop_locked();
  fail("");
  position_.store(std::max<int64_t>(0, start_fl));
  duration_.store(0);
  stop_.store(false);
  playing_.store(true);
  thread_ = std::thread([this, path, start_fl] {
    try {
      run(path, std::max<int64_t>(0, start_fl));
    } catch (const std::exception&) {
      fail("no_audio");
    }
    playing_.store(false);
  });
  return true;
}

void Audition::run(const std::string& path, int64_t start_fl) {
  constexpr int kChunk = kRate / 100;
  constexpr int kQueue = kRate / 5;
  std::unique_ptr<FfmpegAudioReader> reader;
  std::string message;
  if (FfmpegAudioReader::open(path, &reader, &message) != AC_OK) return fail("no_audio");
  const int64_t duration = reader->duration_fl();
  duration_.store(duration);
  int64_t end = duration > 0 ? fl_to_sample(duration) : INT64_MAX;
  int64_t at = std::min(fl_to_sample(start_fl), end);
  int64_t part_start = 0, part_end = 0;  // of a file with gaps: only up to the next one
  if (!reader->part_at(at, &part_start, &part_end)) return fail("no_audio");
  at = std::max(at, part_start);
  end = std::min(end, part_end);
  const int64_t first = at;
  std::unique_ptr<AudioOutput> out = AudioOutput::open(AudioOutput::null_device(), &message);
  if (!out) return fail("no_output");
  std::vector<float> block(static_cast<size_t>(kChunk) * kChannels);
  while (!stop_.load()) {
    while (at < end && out->buffered_frames() < kQueue && out->free_frames() >= kChunk) {
      const int n = static_cast<int>(std::min<int64_t>(kChunk, end - at));
      if (!reader->read(at, n, block.data())) return fail("no_audio");
      out->write(block.data(), n);
      at += n;
    }
    if (!out->running() && !out->start()) return fail("no_output");
    const int64_t played = out->frames_played();
    position_.store(std::min(sample_to_fl(first + std::max<int64_t>(0, played - out->latency_frames())),
                             duration > 0 ? duration : INT64_MAX));
    if (at >= end && played >= end - first) {
      // Handed over completely: let the device play its last buffer.
      std::this_thread::sleep_for(std::chrono::milliseconds(out->latency_frames() * 1000 / kRate));
      position_.store(part_end == INT64_MAX ? duration : sample_to_fl(end));
      break;
    }
    std::this_thread::sleep_for(std::chrono::milliseconds(5));
  }
}

#else

bool Audition::play(const std::string&, int64_t) { return false; }
void Audition::run(const std::string&, int64_t) {}

#endif

}  // namespace ac::audio
