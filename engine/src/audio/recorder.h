// Voice recorder (F-020): one open microphone, a level meter, and recordings
// lined up with the timeline.
//
// Lining up: every block from the device is stamped with the steady clock, which
// gives the time at which any sample was captured. The preview tells when its
// start position leaves the speaker (or, silent, is on screen) on the same
// clock. The file starts with the sample captured at that moment; what came
// before is dropped.
//
// Threads: the device thread only copies samples into a ring; a writer thread
// owns the file. status() reads atomics.
#pragma once

#include <array>
#include <atomic>
#include <condition_variable>
#include <cstdint>
#include <filesystem>
#include <functional>
#include <memory>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

#include "audio/audio_input.h"
#include "audio/recording_store.h"

namespace ac::audio {

enum class RecorderState : int32_t { Metering = 0, Recording = 1, Stopped = 2 };
enum class RecordEnd : int32_t { User = 0, Length = 1, MicLost = 2, DiskFull = 3, WriteError = 4 };

inline constexpr int64_t kMaxRecordingFrames = int64_t{48000} * 3600;  // 60 min
inline constexpr double kSilenceDb = -120.0;

class Recorder final : public InputSink {
 public:
  struct Status {
    RecorderState state = RecorderState::Metering;
    int64_t elapsed_fl = 0;
    double peak_db = kSilenceDb;
    RecordEnd reason = RecordEnd::User;
  };
  struct Params {
    int64_t at_fl = 0;
    int64_t max_frames = kMaxRecordingFrames;
    // Called once the file is ready: starts the preview.
    std::function<void()> begin;
    // Steady-clock time of at_fl; false while not known yet. Empty = now.
    std::function<bool(int64_t* origin_ns)> origin;
    // The recording is over, for whatever reason (any thread).
    std::function<void()> ended;
  };
  struct Result {
    std::string id;
    int64_t at_fl = 0;
    int64_t frames = 0;
    double peak_db = kSilenceDb;
    RecordEnd reason = RecordEnd::User;
  };
  struct Limits {  // tests shorten these
    std::function<int64_t()> free_bytes;               // empty = ask the file system
    std::function<persist::IoStatus(int64_t)> before_write;  // frames written so far; simulates a failing disk
  };

  // Null with *reason = "mic_denied" | "mic_busy" | "no_mic" on failure.
  static std::unique_ptr<Recorder> open(const std::filesystem::path& project_dir, const std::string& device_id,
                                        std::string* reason, std::string* detail);
  // Closes the microphone at once; a running recording is completed and kept.
  ~Recorder() override;

  // BLOCKING (creates the file).
  persist::IoStatus start(Params params);
  // Ends the recording, or takes the result of one that ended by itself.
  // BLOCKING (completes the file, normally well under 0.5 s).
  persist::IoStatus stop(Result* out);
  Status status();
  // Id of the recording being written, "" when none.
  std::string active_id();
  void set_limits(Limits limits);

  void on_input(const float* mono, uint32_t frames, int64_t now_ns) override;
  void on_input_lost() override;

 private:
  struct Job {
    Params params;
    std::unique_ptr<WavWriter> file;
    int64_t from = 0;    // first sample that may be used (absolute index)
    int64_t first = -1;  // sample of at_fl; -1 = not known yet
    int64_t asked_ns = 0;
    int64_t synced_ns = 0;
    float peak = 0;
  };

  explicit Recorder(std::filesystem::path project_dir);
  void run();
  void step();  // one round of the writer thread
  bool line_up(int64_t now);
  void finish(RecordEnd reason);
  // Time of absolute sample 0; false before the first block.
  bool stream_origin(int64_t* ns);
  bool mic_lost(int64_t now) const;

  const std::filesystem::path dir_;
  std::unique_ptr<AudioInput> input_;

  // Ring (absolute sample indices; device thread writes, writer thread reads).
  std::vector<float> ring_;
  std::atomic<int64_t> written_{0}, read_{0};
  std::atomic<bool> overflow_{false}, lost_{false};
  std::atomic<int64_t> opened_ns_{0}, last_input_ns_{0};

  // Meter and stream clock (short lock, also taken by the device thread).
  std::mutex meter_m_;
  std::array<int64_t, 10> origin_min_{};  // smallest estimate per 200 ms of sound
  std::array<int64_t, 10> origin_slot_{};
  float since_get_ = 0;
  std::array<float, 3> recent_{};  // peaks of the last blocks of 50 ms, newest first
  int recent_fill_ = 0;

  std::atomic<int32_t> state_{0}, reason_{0};
  std::atomic<int64_t> elapsed_fl_{0};

  std::mutex api_m_;  // one start/stop at a time
  std::mutex m_;      // job hand-over: active_, stop_ns_, result_, quit_, limits_
  std::condition_variable cv_;
  bool active_ = false;
  bool has_result_ = false;
  bool quit_ = false;
  int64_t stop_ns_ = 0;  // 0 = not asked
  std::string active_id_;
  Result result_;
  Limits limits_;
  Job job_;  // writer thread while active_, else the thread holding api_m_
  std::thread thread_;
};

}  // namespace ac::audio
