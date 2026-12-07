#include "core/task_queue.h"

#include <gtest/gtest.h>

#include <atomic>
#include <chrono>
#include <condition_variable>
#include <future>
#include <mutex>
#include <stdexcept>
#include <thread>
#include <vector>

using namespace ac::core;
using namespace std::chrono_literals;

namespace {

// Manual gate: tasks block on wait() until open().
class Gate {
 public:
  void open() {
    {
      std::lock_guard<std::mutex> lock(m_);
      open_ = true;
    }
    cv_.notify_all();
  }
  void wait() {
    std::unique_lock<std::mutex> lock(m_);
    cv_.wait(lock, [this] { return open_; });
  }

 private:
  std::mutex m_;
  std::condition_variable cv_;
  bool open_ = false;
};

TaskSpec make_spec(std::function<void(TaskContext&)> run, TaskPriority p = TaskPriority::User,
                   std::function<void(TaskId)> discarded = {}) {
  TaskSpec s;
  s.run = std::move(run);
  s.priority = p;
  s.on_discarded = std::move(discarded);
  return s;
}

}  // namespace

TEST(TaskQueue, RunsTasksAndAssignsIncreasingIds) {
  TaskQueue q(2);
  std::atomic<int> ran{0};
  TaskId prev = 0;
  for (int i = 0; i < 20; ++i) {
    const TaskId id = q.submit(make_spec([&](TaskContext&) { ran.fetch_add(1); }));
    EXPECT_GT(id, prev);
    prev = id;
  }
  q.wait_idle();
  EXPECT_EQ(ran.load(), 20);
  EXPECT_EQ(q.queued_count(), 0u);
  EXPECT_EQ(q.running_count(), 0u);
}

TEST(TaskQueue, DefaultWorkerCountIsBounded) {
  TaskQueue q(0);
  EXPECT_GE(q.worker_count(), 2);
  EXPECT_LE(q.worker_count(), 8);
}

TEST(TaskQueue, EmptyTaskIsRejected) {
  TaskQueue q(1);
  EXPECT_EQ(q.submit(TaskSpec{}), 0u);
}

TEST(TaskQueue, HigherPriorityRunsFirst) {
  TaskQueue q(1);
  Gate gate;
  std::promise<void> blocker_started;
  q.submit(make_spec([&](TaskContext&) {
    blocker_started.set_value();
    gate.wait();
  }));
  blocker_started.get_future().wait();

  std::mutex m;
  std::vector<int> order;
  auto record = [&](int v) {
    return [&, v](TaskContext&) {
      std::lock_guard<std::mutex> lock(m);
      order.push_back(v);
    };
  };
  q.submit(make_spec(record(3), TaskPriority::Background));
  q.submit(make_spec(record(2), TaskPriority::User));
  q.submit(make_spec(record(1), TaskPriority::Interactive));
  q.submit(make_spec(record(22), TaskPriority::User));
  gate.open();
  q.wait_idle();
  EXPECT_EQ(order, (std::vector<int>{1, 2, 22, 3}));
}

TEST(TaskQueue, SetPriorityMovesQueuedTask) {
  TaskQueue q(1);
  Gate gate;
  std::promise<void> started;
  q.submit(make_spec([&](TaskContext&) {
    started.set_value();
    gate.wait();
  }));
  started.get_future().wait();

  std::mutex m;
  std::vector<int> order;
  const TaskId bg = q.submit(make_spec(
      [&](TaskContext&) {
        std::lock_guard<std::mutex> lock(m);
        order.push_back(1);
      },
      TaskPriority::Background));
  q.submit(make_spec(
      [&](TaskContext&) {
        std::lock_guard<std::mutex> lock(m);
        order.push_back(2);
      },
      TaskPriority::User));
  EXPECT_TRUE(q.set_priority(bg, TaskPriority::Interactive));
  EXPECT_FALSE(q.set_priority(9999, TaskPriority::User));
  gate.open();
  q.wait_idle();
  EXPECT_EQ(order, (std::vector<int>{1, 2}));
}

TEST(TaskQueue, CancelQueuedTaskDiscardsWithoutRunning) {
  TaskQueue q(1);
  Gate gate;
  std::promise<void> started;
  q.submit(make_spec([&](TaskContext&) {
    started.set_value();
    gate.wait();
  }));
  started.get_future().wait();

  std::atomic<bool> ran{false};
  std::atomic<TaskId> discarded{0};
  const TaskId id = q.submit(make_spec([&](TaskContext&) { ran = true; }, TaskPriority::User,
                                       [&](TaskId d) { discarded = d; }));
  EXPECT_TRUE(q.contains(id));
  EXPECT_TRUE(q.cancel(id));
  EXPECT_EQ(discarded.load(), id);  // synchronous on the cancelling thread
  EXPECT_FALSE(q.contains(id));
  EXPECT_FALSE(q.cancel(id));  // already gone
  gate.open();
  q.wait_idle();
  EXPECT_FALSE(ran.load());
}

TEST(TaskQueue, CancelRunningTaskSetsToken) {
  TaskQueue q(2);
  std::promise<void> started;
  std::atomic<bool> saw_cancel{false};
  const TaskId id = q.submit(make_spec([&](TaskContext& ctx) {
    started.set_value();
    const auto deadline = std::chrono::steady_clock::now() + 5s;
    while (!ctx.cancelled() && std::chrono::steady_clock::now() < deadline) std::this_thread::sleep_for(1ms);
    saw_cancel = ctx.cancelled();
  }));
  started.get_future().wait();
  EXPECT_TRUE(q.cancel(id));
  q.wait_idle();
  EXPECT_TRUE(saw_cancel.load());
  EXPECT_FALSE(q.cancel(id));  // finished -> unknown
}

TEST(TaskQueue, ThrowingTaskDoesNotKillWorker) {
  TaskQueue q(1);
  q.submit(make_spec([](TaskContext&) { throw std::runtime_error("boom"); }));
  std::atomic<bool> ran{false};
  q.submit(make_spec([&](TaskContext&) { ran = true; }));
  q.wait_idle();
  EXPECT_TRUE(ran.load());
}

TEST(TaskQueue, ShutdownCancelsRunningAndDiscardsQueued) {
  std::atomic<int> discarded{0};
  std::atomic<bool> running_saw_cancel{false};
  std::promise<void> started;
  {
    TaskQueue q(1);
    q.submit(make_spec([&](TaskContext& ctx) {
      started.set_value();
      while (!ctx.cancelled()) std::this_thread::sleep_for(1ms);
      running_saw_cancel = true;
    }));
    started.get_future().wait();
    for (int i = 0; i < 5; ++i) {
      q.submit(make_spec([](TaskContext&) { FAIL() << "must not run"; }, TaskPriority::User,
                         [&](TaskId) { discarded.fetch_add(1); }));
    }
    const auto t0 = std::chrono::steady_clock::now();
    q.shutdown();
    EXPECT_LT(std::chrono::steady_clock::now() - t0, 2s);
    EXPECT_EQ(q.submit(make_spec([](TaskContext&) {})), 0u);  // rejected after shutdown
    q.shutdown();                                              // idempotent
  }
  EXPECT_TRUE(running_saw_cancel.load());
  EXPECT_EQ(discarded.load(), 5);
}

TEST(TaskQueue, ConcurrentSubmitAndCancelStress) {
  TaskQueue q(4);
  std::atomic<int> finished{0};
  std::atomic<int> discarded{0};
  std::vector<std::thread> producers;
  for (int t = 0; t < 4; ++t) {
    producers.emplace_back([&] {
      for (int i = 0; i < 250; ++i) {
        const TaskId id = q.submit(make_spec(
            [&](TaskContext& ctx) {
              if (!ctx.cancelled()) std::this_thread::yield();
              finished.fetch_add(1);
            },
            static_cast<TaskPriority>(i % 3), [&](TaskId) { discarded.fetch_add(1); }));
        if (i % 2 == 0) q.cancel(id);
      }
    });
  }
  for (auto& p : producers) p.join();
  q.wait_idle();
  EXPECT_EQ(finished.load() + discarded.load(), 1000);
}

TEST(CancelToken, DefaultNeverCancelled) {
  CancelToken t;
  EXPECT_FALSE(t.cancelled());
  CancelSource s;
  CancelToken t2 = s.token();
  EXPECT_FALSE(t2);
  s.cancel();
  EXPECT_TRUE(t2);
  EXPECT_TRUE(s.cancelled());
}
