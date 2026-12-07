// Engine -> host event queue (wakeup + poll model, engine-api.md §4.2).
//
// - push() from any thread. The wakeup callback fires only when the queue goes
//   from empty to non-empty (and once when a callback is installed while events
//   are pending). It carries no data.
// - TASK_PROGRESS events still waiting in the queue are coalesced per task: a
//   newer progress replaces the pending one in place (ordering relative to the
//   task's completion event is preserved).
// - pop_to_c() converts to the C struct with malloc'ed fields released by
//   ac_event_dispose.
#pragma once

#include <cstdint>
#include <deque>
#include <mutex>
#include <optional>
#include <string>
#include <vector>

#include "autocut_engine.h"

namespace ac::api {

struct OwnedEvent {
  int32_t type = AC_EVENT_NONE;
  ac_result error = AC_OK;
  ac_task_id task_id = 0;
  double progress = 0.0;
  int64_t eta_ms = -1;
  int64_t value_i64 = 0;
  int64_t value2_i64 = 0;
  std::optional<std::string> object_id;
  std::optional<std::string> json;
  std::vector<uint8_t> buffer;
};

class EventQueue {
 public:
  EventQueue() = default;
  EventQueue(const EventQueue&) = delete;
  EventQueue& operator=(const EventQueue&) = delete;

  void push(OwnedEvent event);
  // Returns 1 and fills *out (caller disposes with ac_event_dispose), 0 if
  // empty, or -AC_ERR_NO_MEMORY (event kept in the queue) on allocation failure.
  int32_t pop_to_c(ac_event* out);
  bool pop(OwnedEvent* out);  // C++ side (tests)

  // Installs/clears the wakeup callback. Blocks until an in-flight callback on
  // another thread returns, so after set_wakeup(nullptr, ...) the previous
  // callback is never invoked again.
  void set_wakeup(ac_wakeup_fn fn, void* user_data);
  // Stops wakeups permanently (engine destroy) and drops pending events.
  void close();

  size_t size() const;

 private:
  void fire_wakeup();

  mutable std::mutex mutex_;
  std::deque<OwnedEvent> queue_;
  bool closed_ = false;

  std::recursive_mutex wakeup_mutex_;  // held while calling the callback
  ac_wakeup_fn wakeup_fn_ = nullptr;
  void* wakeup_user_data_ = nullptr;
};

}  // namespace ac::api
