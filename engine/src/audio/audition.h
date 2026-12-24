// Listening to one sound file outside any project (F-018, F-058): a thread that
// opens, decodes and feeds the output device, so no call waits for the disk.
#pragma once

#include <atomic>
#include <cstdint>
#include <mutex>
#include <string>
#include <thread>

namespace ac::audio {

class Audition {
 public:
  struct State {
    bool playing = false;  // from play() until the end of the file, stop() or an error
    int64_t position_fl = 0;
    int64_t duration_fl = 0;  // 0 until the file is open
    std::string error;        // "no_audio", "no_output"; "" = none
  };

  Audition() = default;
  ~Audition() { stop(); }
  Audition(const Audition&) = delete;
  Audition& operator=(const Audition&) = delete;

  // Replaces the file being played. False when this build cannot decode.
  bool play(const std::string& path_utf8, int64_t start_fl);
  void stop();
  State state() const;

 private:
  void run(const std::string& path, int64_t start_fl);
  void stop_locked();
  void fail(const char* reason);

  std::mutex control_m_;  // play/stop
  std::thread thread_;
  std::atomic<bool> stop_{false}, playing_{false};
  std::atomic<int64_t> position_{0}, duration_{0};
  mutable std::mutex error_m_;
  std::string error_;
};

}  // namespace ac::audio
