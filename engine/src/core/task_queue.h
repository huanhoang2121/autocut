// Priority task pool with cooperative cancellation.
//
// - Three priorities (Interactive > User > Background), FIFO within a priority.
// - cancel(): a queued task is removed at once and its on_discarded hook runs on
//   the calling thread; a running task gets its CancelToken set and is expected
//   to return at its next checkpoint.
// - shutdown(): discards queued tasks (on_discarded), cancels running ones and
//   joins the workers. Idempotent; also called by the destructor.
#pragma once

#include <condition_variable>
#include <cstddef>
#include <cstdint>
#include <deque>
#include <functional>
#include <memory>
#include <mutex>
#include <thread>
#include <unordered_map>
#include <vector>

#include "core/cancel.h"

namespace ac::core {

using TaskId = uint64_t;  // 0 is never a valid id

// Values match AC_PRIORITY_* in autocut_engine.h.
enum class TaskPriority : int32_t { Interactive = 0, User = 1, Background = 2 };
inline constexpr int kTaskPriorityCount = 3;

class TaskContext {
 public:
  TaskContext(TaskId id, CancelToken token) : id_(id), token_(std::move(token)) {}
  TaskId id() const noexcept { return id_; }
  bool cancelled() const noexcept { return token_.cancelled(); }
  const CancelToken& token() const noexcept { return token_; }

 private:
  TaskId id_;
  CancelToken token_;
};

struct TaskSpec {
  // Runs on a worker thread. Exceptions are caught and swallowed by the queue
  // (callers that care must catch inside run).
  std::function<void(TaskContext&)> run;
  // Called instead of run when the task is removed before it started
  // (cancel or shutdown). Runs on the thread that removed it. May be empty.
  std::function<void(TaskId)> on_discarded;
  TaskPriority priority = TaskPriority::User;
};

class TaskQueue {
 public:
  // worker_count <= 0 selects a default from the hardware concurrency.
  explicit TaskQueue(int worker_count);
  ~TaskQueue();
  TaskQueue(const TaskQueue&) = delete;
  TaskQueue& operator=(const TaskQueue&) = delete;

  static int default_worker_count() noexcept;

  // Returns the new task id, or 0 if the queue is shut down or spec.run is empty.
  TaskId submit(TaskSpec spec);
  // True if the task was queued or running (cancellation requested).
  bool cancel(TaskId id);
  // True if the task is known. Moves a queued task to the end of its new
  // priority queue; for a running task only the stored priority changes.
  bool set_priority(TaskId id, TaskPriority priority);
  void shutdown();

  int worker_count() const noexcept { return static_cast<int>(workers_.size()); }
  size_t queued_count() const;
  size_t running_count() const;
  bool contains(TaskId id) const;
  // Blocks until no task is queued or running (tests, shutdown helpers).
  void wait_idle();

 private:
  enum class State { Queued, Running };
  struct Entry {
    TaskId id = 0;
    TaskSpec spec;
    CancelSource cancel;
    State state = State::Queued;
  };

  void worker_loop();
  bool pop_next_locked(std::shared_ptr<Entry>* out);
  bool remove_from_queue_locked(TaskId id, TaskPriority priority);

  mutable std::mutex mutex_;
  std::condition_variable work_cv_;
  std::condition_variable idle_cv_;
  std::deque<TaskId> queues_[kTaskPriorityCount];
  std::unordered_map<TaskId, std::shared_ptr<Entry>> entries_;
  size_t running_ = 0;
  TaskId next_id_ = 1;
  bool stopping_ = false;
  std::vector<std::thread> workers_;
};

}  // namespace ac::core
