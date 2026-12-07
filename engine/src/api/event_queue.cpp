#include "api/event_queue.h"

#include <cstdlib>
#include <cstring>

#include "api/api_util.h"

namespace ac::api {

void EventQueue::push(OwnedEvent event) {
  bool was_empty = false;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    if (closed_) return;
    if (event.type == AC_EVENT_TASK_PROGRESS && event.task_id != 0) {
      for (auto it = queue_.rbegin(); it != queue_.rend(); ++it) {
        if (it->task_id == event.task_id) {
          if (it->type == AC_EVENT_TASK_PROGRESS) {
            *it = std::move(event);  // coalesce in place
            return;
          }
          break;  // a newer non-progress event of this task exists: append
        }
      }
    }
    was_empty = queue_.empty();
    queue_.push_back(std::move(event));
  }
  if (was_empty) fire_wakeup();
}

bool EventQueue::pop(OwnedEvent* out) {
  std::lock_guard<std::mutex> lock(mutex_);
  if (queue_.empty()) return false;
  *out = std::move(queue_.front());
  queue_.pop_front();
  return true;
}

int32_t EventQueue::pop_to_c(ac_event* out) {
  std::lock_guard<std::mutex> lock(mutex_);
  if (queue_.empty()) return 0;
  const OwnedEvent& ev = queue_.front();

  char* object_id = nullptr;
  char* json = nullptr;
  uint8_t* data = nullptr;
  bool ok = true;
  if (ev.object_id) ok = ok && (object_id = dup_cstring(*ev.object_id)) != nullptr;
  if (ok && ev.json) ok = (json = dup_cstring(*ev.json)) != nullptr;
  if (ok && !ev.buffer.empty()) {
    data = static_cast<uint8_t*>(std::malloc(ev.buffer.size()));
    ok = data != nullptr;
    if (ok) std::memcpy(data, ev.buffer.data(), ev.buffer.size());
  }
  if (!ok) {
    std::free(object_id);
    std::free(json);
    std::free(data);
    return -AC_ERR_NO_MEMORY;
  }

  std::memset(out, 0, sizeof(*out));
  out->type = ev.type;
  out->error = ev.error;
  out->task_id = ev.task_id;
  out->progress = ev.progress;
  out->eta_ms = ev.eta_ms;
  out->value_i64 = ev.value_i64;
  out->value2_i64 = ev.value2_i64;
  out->object_id = object_id;
  out->json = json;
  out->buffer.data = data;
  out->buffer.size = data != nullptr ? ev.buffer.size() : 0;
  queue_.pop_front();
  return 1;
}

void EventQueue::set_wakeup(ac_wakeup_fn fn, void* user_data) {
  {
    std::lock_guard<std::recursive_mutex> lock(wakeup_mutex_);
    wakeup_fn_ = fn;
    wakeup_user_data_ = user_data;
  }
  if (fn != nullptr && size() != 0) fire_wakeup();
}

void EventQueue::close() {
  {
    std::lock_guard<std::recursive_mutex> lock(wakeup_mutex_);
    wakeup_fn_ = nullptr;
    wakeup_user_data_ = nullptr;
  }
  std::lock_guard<std::mutex> lock(mutex_);
  closed_ = true;
  queue_.clear();
}

size_t EventQueue::size() const {
  std::lock_guard<std::mutex> lock(mutex_);
  return queue_.size();
}

void EventQueue::fire_wakeup() {
  std::lock_guard<std::recursive_mutex> lock(wakeup_mutex_);
  if (wakeup_fn_ != nullptr) wakeup_fn_(wakeup_user_data_);
}

}  // namespace ac::api
