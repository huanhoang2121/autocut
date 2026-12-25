// Internal definition of the opaque ac_engine handle.
#pragma once

#include "cache/cache_manager.h"
#include "media/waveform.h"
#include "text/font.h"

#include <atomic>
#include <chrono>
#include <functional>
#include <memory>
#include <string>

#include "api/asr_service.h"
#include "api/event_queue.h"
#include "api/package_service.h"
#include "audio/audition.h"
#include "autocut_engine.h"
#include "core/logger.h"
#include "core/task_queue.h"

namespace ac::api {

// Result of a task body. code == AC_OK -> TASK_COMPLETED with `json`;
// AC_ERR_CANCELLED -> TASK_CANCELLED; any other code -> TASK_FAILED with
// {"message": message} (or `json` if set).
struct TaskOutcome {
  ac_result code = AC_OK;
  std::string json;
  std::string message;
  bool final_code = false;  // a failure stays one although the task was cancelled
};

// Throttled progress reporting for one task (<= ~10 events/s, engine-api §4.2).
class ProgressReporter {
 public:
  static constexpr std::chrono::milliseconds kMinInterval{100};

  ProgressReporter(EventQueue& events, ac_task_id id) : events_(events), id_(id) {}
  // progress in [0, 1] (clamped); eta_ms = -1 if unknown; json may be empty.
  // Returns true if an event was queued.
  bool report(double progress, int64_t eta_ms = -1, std::string json = {});

 private:
  EventQueue& events_;
  ac_task_id id_;
  bool reported_ = false;
  std::chrono::steady_clock::time_point last_{};
};

using TaskBody = std::function<TaskOutcome(core::TaskContext&, ProgressReporter&)>;

}  // namespace ac::api

struct ac_engine {
  // Copied configuration (strings owned).
  std::string app_data_dir;
  std::string cache_dir;
  std::string temp_dir;
  int64_t cache_quota_bytes = 0;
  int32_t max_worker_threads = 0;
  ac_platform_open_fn platform_open_fn = nullptr;
  ac_platform_close_fn platform_close_fn = nullptr;
  void* platform_user_data = nullptr;
  void* android_java_vm = nullptr;

  ac::core::Logger logger;
  ac::api::EventQueue events;
  // Disk cache (BE-5) and the shared waveform data per media fingerprint. Shared
  // pointers: waveform handles may outlive the engine (reads stay valid).
  std::shared_ptr<ac::cache::CacheManager> cache;
  std::shared_ptr<ac::media::WaveformRegistry> waveforms;
  std::shared_ptr<ac::text::FontLibrary> fonts;  // bundled + system fonts (BE-TEXT)
  std::shared_ptr<ac::api::AsrService> asr;      // speech recognition (F-036)
  std::shared_ptr<ac::api::PackageService> packages = std::make_shared<ac::api::PackageService>();  // F-073
  std::unique_ptr<ac::core::TaskQueue> tasks;
  ac::audio::Audition audition;  // one file at a time (F-018)
  std::atomic<int32_t> app_state{AC_APP_STATE_FOREGROUND};
  // One ac_export_start at a time (F-023, AC_ERR_BUSY).
  std::atomic<bool> export_busy{false};

  // Starts an asynchronous task. Completion is always reported exactly once as
  // TASK_COMPLETED, TASK_FAILED or TASK_CANCELLED. Returns 0 when the engine is
  // shutting down. `kind` is used in logs only.
  ac_task_id start_task(const char* kind, ac::core::TaskPriority priority, ac::api::TaskBody body);

  // Internal background work without task events (cache upkeep, waveform
  // generation). Returns 0 when shutting down.
  ac_task_id start_internal(ac::core::TaskPriority priority, std::function<void(ac::core::TaskContext&)> run,
                            std::function<void()> on_discarded = {});

  // Cancels everything, joins threads, drops pending events. Idempotent.
  void shutdown();
};

namespace ac::api {

// Registry of live engine handles: lets the API reject stale/garbage handles
// on a best-effort basis (engine-api.md §2.2).
void register_engine(ac_engine* engine);
void unregister_engine(ac_engine* engine);
bool is_live_engine(const ac_engine* engine);
const char* platform_name() noexcept;  // "windows", "macos", ... (api_engine.cpp)

}  // namespace ac::api
