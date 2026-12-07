#include "core/task_queue.h"

#include <algorithm>
#include <utility>

namespace ac::core {

namespace {
int clamp_priority(TaskPriority p) noexcept {
  return std::clamp(static_cast<int>(p), 0, kTaskPriorityCount - 1);
}
}  // namespace

int TaskQueue::default_worker_count() noexcept {
  const unsigned hc = std::thread::hardware_concurrency();
  const int n = hc == 0 ? 2 : static_cast<int>(hc) - 1;
  return std::clamp(n, 2, 8);
}

TaskQueue::TaskQueue(int worker_count) {
  const int n = worker_count > 0 ? std::min(worker_count, 64) : default_worker_count();
  workers_.reserve(static_cast<size_t>(n));
  try {
    for (int i = 0; i < n; ++i) workers_.emplace_back([this] { worker_loop(); });
  } catch (...) {
    shutdown();
    throw;
  }
}

TaskQueue::~TaskQueue() { shutdown(); }

TaskId TaskQueue::submit(TaskSpec spec) {
  if (!spec.run) return 0;
  auto entry = std::make_shared<Entry>();
  entry->spec = std::move(spec);
  const int prio = clamp_priority(entry->spec.priority);
  entry->spec.priority = static_cast<TaskPriority>(prio);
  {
    std::lock_guard<std::mutex> lock(mutex_);
    if (stopping_) return 0;
    entry->id = next_id_++;
    entries_.emplace(entry->id, entry);
    try {
      queues_[prio].push_back(entry->id);
    } catch (...) {
      entries_.erase(entry->id);
      throw;
    }
  }
  work_cv_.notify_one();
  return entry->id;
}

bool TaskQueue::remove_from_queue_locked(TaskId id, TaskPriority priority) {
  auto& q = queues_[clamp_priority(priority)];
  const auto it = std::find(q.begin(), q.end(), id);
  if (it == q.end()) return false;
  q.erase(it);
  return true;
}

bool TaskQueue::cancel(TaskId id) {
  std::shared_ptr<Entry> discarded;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    const auto it = entries_.find(id);
    if (it == entries_.end()) return false;
    std::shared_ptr<Entry> entry = it->second;
    entry->cancel.cancel();
    if (entry->state == State::Queued) {
      remove_from_queue_locked(id, entry->spec.priority);
      entries_.erase(it);
      discarded = std::move(entry);
    }
  }
  if (discarded) {
    if (discarded->spec.on_discarded) {
      try {
        discarded->spec.on_discarded(id);
      } catch (...) {
        // Hooks must not throw; nothing sensible to do here.
      }
    }
    idle_cv_.notify_all();
  }
  return true;
}

bool TaskQueue::set_priority(TaskId id, TaskPriority priority) {
  std::lock_guard<std::mutex> lock(mutex_);
  const auto it = entries_.find(id);
  if (it == entries_.end()) return false;
  Entry& entry = *it->second;
  const auto new_prio = static_cast<TaskPriority>(clamp_priority(priority));
  if (entry.state == State::Queued && entry.spec.priority != new_prio) {
    remove_from_queue_locked(id, entry.spec.priority);
    queues_[static_cast<int>(new_prio)].push_back(id);
  }
  entry.spec.priority = new_prio;
  return true;
}

void TaskQueue::shutdown() {
  std::vector<std::shared_ptr<Entry>> discarded;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    if (!stopping_) {
      stopping_ = true;
      for (auto& q : queues_) q.clear();
      for (auto it = entries_.begin(); it != entries_.end();) {
        it->second->cancel.cancel();
        if (it->second->state == State::Queued) {
          discarded.push_back(it->second);
          it = entries_.erase(it);
        } else {
          ++it;
        }
      }
    }
  }
  work_cv_.notify_all();
  // Report discarded tasks in submission order.
  std::sort(discarded.begin(), discarded.end(),
            [](const auto& a, const auto& b) { return a->id < b->id; });
  for (auto& e : discarded) {
    if (e->spec.on_discarded) {
      try {
        e->spec.on_discarded(e->id);
      } catch (...) {
      }
    }
  }
  for (auto& t : workers_) {
    if (t.joinable() && t.get_id() != std::this_thread::get_id()) t.join();
  }
  idle_cv_.notify_all();
}

size_t TaskQueue::queued_count() const {
  std::lock_guard<std::mutex> lock(mutex_);
  size_t n = 0;
  for (const auto& q : queues_) n += q.size();
  return n;
}

size_t TaskQueue::running_count() const {
  std::lock_guard<std::mutex> lock(mutex_);
  return running_;
}

bool TaskQueue::contains(TaskId id) const {
  std::lock_guard<std::mutex> lock(mutex_);
  return entries_.count(id) != 0;
}

void TaskQueue::wait_idle() {
  std::unique_lock<std::mutex> lock(mutex_);
  idle_cv_.wait(lock, [this] { return entries_.empty(); });
}

bool TaskQueue::pop_next_locked(std::shared_ptr<Entry>* out) {
  for (auto& q : queues_) {
    while (!q.empty()) {
      const TaskId id = q.front();
      q.pop_front();
      const auto it = entries_.find(id);
      if (it == entries_.end()) continue;
      *out = it->second;
      return true;
    }
  }
  return false;
}

void TaskQueue::worker_loop() {
  for (;;) {
    std::shared_ptr<Entry> entry;
    {
      std::unique_lock<std::mutex> lock(mutex_);
      work_cv_.wait(lock, [this] {
        if (stopping_) return true;
        for (const auto& q : queues_)
          if (!q.empty()) return true;
        return false;
      });
      if (stopping_) return;
      if (!pop_next_locked(&entry)) continue;
      entry->state = State::Running;
      ++running_;
    }

    {
      TaskContext ctx(entry->id, entry->cancel.token());
      try {
        entry->spec.run(ctx);
      } catch (...) {
        // Task bodies report their own failures; never let a worker die.
      }
    }
    // Release captured state outside the lock (destructors may be heavy).
    entry->spec.run = nullptr;
    entry->spec.on_discarded = nullptr;

    {
      std::lock_guard<std::mutex> lock(mutex_);
      --running_;
      entries_.erase(entry->id);
    }
    idle_cv_.notify_all();
  }
}

}  // namespace ac::core
