// Background side of an open project (BE-4): debounced autosave and media
// online/offline checks, on one worker thread per project.
#pragma once

#include <chrono>
#include <condition_variable>
#include <cstdint>
#include <filesystem>
#include <map>
#include <mutex>
#include <string>
#include <thread>

#include "model/session.h"
#include "persist/file_io.h"

struct ac_engine;

namespace ac::api {

class ProjectRuntime {
 public:
  static constexpr int kDefaultDelayMs = 1500;  // engine-api: autosave debounce default
  static constexpr int kMaxDelayMs = 5000;      // upper bound accepted by set_autosave_delay
  // F-001: a crash loses at most 5 s of edits. The save STARTS at most 4.5 s
  // after the first unsaved change, leaving 0.5 s for the write + flush.
  static constexpr int kMaxUnsavedMs = 4500;

  struct MediaStatus {
    std::string status;  // "online" | "offline"
    std::string resolved_path;
  };

  ProjectRuntime(ac_engine* engine, std::filesystem::path dir, model::Session* session, std::string project_id);
  ~ProjectRuntime();
  ProjectRuntime(const ProjectRuntime&) = delete;
  ProjectRuntime& operator=(const ProjectRuntime&) = delete;

  // Starts the worker. `saved` = state that is already on disk.
  void start(int64_t saved_revision, int64_t saved_ui_sequence);
  // Stops the worker (no save). Idempotent.
  void stop();

  // Called after anything that may have changed the document or UI state.
  void notify_change();
  // Saves now if there are unsaved changes (BLOCKING). Emits PROJECT_SAVED /
  // PROJECT_SAVE_FAILED like autosave does.
  persist::IoStatus save_now();
  bool has_unsaved_changes() const;
  void set_delay_ms(int delay_ms);
  int delay_ms() const;

  // Last known status of a media item; false when not checked yet ("probing").
  bool media_status(const std::string& media_id, MediaStatus* out) const;
  // Resolves a media locator to a readable file now (platformRef, relative, absolute).
  MediaStatus resolve(const model::Json& locator) const;
  // Re-checks every media item (e.g. after the app returns to foreground).
  void recheck_media();

  // Statistics for logs/tests.
  int64_t saves() const;
  double last_save_ms() const;

 private:
  using Clock = std::chrono::steady_clock;
  void run();
  void check_media(bool all);

  ac_engine* engine_;
  const std::filesystem::path dir_;
  model::Session* session_;
  const std::string project_id_;

  // Worker state (m_).
  mutable std::mutex m_;
  std::condition_variable cv_;
  std::thread thread_;
  bool stop_ = false;
  bool dirty_ = false;
  bool media_scan_ = false;
  bool media_scan_all_ = false;
  Clock::time_point first_dirty_{};
  Clock::time_point last_change_{};
  int delay_ms_ = kDefaultDelayMs;

  // Save state (save_m_): serialises disk writes from worker and API callers.
  mutable std::mutex save_m_;
  int64_t saved_revision_ = 0;
  int64_t saved_ui_seq_ = 0;
  int64_t saves_ = 0;
  double last_save_ms_ = 0;

  // Media status (media_m_).
  mutable std::mutex media_m_;
  std::map<std::string, MediaStatus> media_;
  std::map<std::string, std::string> checked_locator_;  // media id -> locator dump used for the check
};

}  // namespace ac::api
