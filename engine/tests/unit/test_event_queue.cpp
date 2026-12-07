#include "api/event_queue.h"

#include <gtest/gtest.h>

#include <atomic>
#include <cstring>
#include <string>
#include <thread>
#include <vector>

using ac::api::EventQueue;
using ac::api::OwnedEvent;

namespace {

void count_wakeup(void* ud) { static_cast<std::atomic<int>*>(ud)->fetch_add(1); }

OwnedEvent progress(ac_task_id id, double p) {
  OwnedEvent ev;
  ev.type = AC_EVENT_TASK_PROGRESS;
  ev.task_id = id;
  ev.progress = p;
  return ev;
}

OwnedEvent simple(int32_t type, ac_task_id id = 0) {
  OwnedEvent ev;
  ev.type = type;
  ev.task_id = id;
  return ev;
}

}  // namespace

TEST(EventQueue, WakeupOnlyOnEmptyToNonEmpty) {
  EventQueue q;
  std::atomic<int> wakeups{0};
  q.set_wakeup(&count_wakeup, &wakeups);
  EXPECT_EQ(wakeups.load(), 0);  // nothing pending
  q.push(simple(AC_EVENT_PROJECT_SAVED));
  q.push(simple(AC_EVENT_PROJECT_SAVED));
  q.push(simple(AC_EVENT_PROJECT_SAVED));
  EXPECT_EQ(wakeups.load(), 1);
  OwnedEvent ev;
  while (q.pop(&ev)) {
  }
  q.push(simple(AC_EVENT_PROJECT_SAVED));
  EXPECT_EQ(wakeups.load(), 2);
}

TEST(EventQueue, InstallingCallbackWithPendingEventsWakesOnce) {
  EventQueue q;
  q.push(simple(AC_EVENT_PROJECT_SAVED));
  std::atomic<int> wakeups{0};
  q.set_wakeup(&count_wakeup, &wakeups);
  EXPECT_EQ(wakeups.load(), 1);
  q.set_wakeup(nullptr, nullptr);
  OwnedEvent ev;
  ASSERT_TRUE(q.pop(&ev));
  q.push(simple(AC_EVENT_PROJECT_SAVED));
  EXPECT_EQ(wakeups.load(), 1);  // cleared callback is never called
}

TEST(EventQueue, ProgressIsCoalescedPerTaskKeepingOrder) {
  EventQueue q;
  q.push(progress(1, 0.1));
  q.push(progress(2, 0.1));
  q.push(progress(1, 0.2));
  q.push(progress(1, 0.3));
  q.push(simple(AC_EVENT_TASK_COMPLETED, 1));
  q.push(progress(1, 1.0));  // after completion: appended, never merged backwards
  ASSERT_EQ(q.size(), 4u);
  OwnedEvent ev;
  ASSERT_TRUE(q.pop(&ev));
  EXPECT_EQ(ev.task_id, 1u);
  EXPECT_DOUBLE_EQ(ev.progress, 0.3);
  ASSERT_TRUE(q.pop(&ev));
  EXPECT_EQ(ev.task_id, 2u);
  ASSERT_TRUE(q.pop(&ev));
  EXPECT_EQ(ev.type, AC_EVENT_TASK_COMPLETED);
  ASSERT_TRUE(q.pop(&ev));
  EXPECT_EQ(ev.type, AC_EVENT_TASK_PROGRESS);
}

TEST(EventQueue, PopToCCopiesFieldsAndDisposeFrees) {
  EventQueue q;
  OwnedEvent in;
  in.type = AC_EVENT_THUMBNAIL_READY;
  in.error = AC_OK;
  in.task_id = 77;
  in.eta_ms = 1234;
  in.value_i64 = 5;
  in.value2_i64 = -6;
  in.object_id = "proj_1";
  in.json = "{\"width\":2}";
  in.buffer = {1, 2, 3, 4};
  q.push(in);

  ac_event ev;
  std::memset(&ev, 0xAB, sizeof(ev));
  ASSERT_EQ(q.pop_to_c(&ev), 1);
  EXPECT_EQ(ev.type, AC_EVENT_THUMBNAIL_READY);
  EXPECT_EQ(ev.task_id, 77u);
  EXPECT_EQ(ev.eta_ms, 1234);
  EXPECT_EQ(ev.value_i64, 5);
  EXPECT_EQ(ev.value2_i64, -6);
  EXPECT_STREQ(ev.object_id, "proj_1");
  EXPECT_STREQ(ev.json, "{\"width\":2}");
  ASSERT_EQ(ev.buffer.size, 4u);
  EXPECT_EQ(ev.buffer.data[3], 4);
  ac_event_dispose(&ev);
  EXPECT_EQ(ev.json, nullptr);
  EXPECT_EQ(ev.object_id, nullptr);
  EXPECT_EQ(ev.buffer.data, nullptr);
  EXPECT_EQ(q.pop_to_c(&ev), 0);
}

TEST(EventQueue, MissingOptionalFieldsAreNull) {
  EventQueue q;
  q.push(simple(AC_EVENT_PROJECT_SAVED));
  ac_event ev;
  ASSERT_EQ(q.pop_to_c(&ev), 1);
  EXPECT_EQ(ev.object_id, nullptr);
  EXPECT_EQ(ev.json, nullptr);
  EXPECT_EQ(ev.buffer.data, nullptr);
  EXPECT_EQ(ev.buffer.size, 0u);
  EXPECT_EQ(ev.eta_ms, -1);
  ac_event_dispose(&ev);
}

TEST(EventQueue, CloseDropsEventsAndStopsWakeups) {
  EventQueue q;
  std::atomic<int> wakeups{0};
  q.set_wakeup(&count_wakeup, &wakeups);
  q.push(simple(AC_EVENT_PROJECT_SAVED));
  q.close();
  EXPECT_EQ(q.size(), 0u);
  q.push(simple(AC_EVENT_PROJECT_SAVED));
  EXPECT_EQ(q.size(), 0u);
  EXPECT_EQ(wakeups.load(), 1);
}

TEST(EventQueue, ConcurrentProducersSingleConsumerLosesNothing) {
  EventQueue q;
  std::atomic<int> wakeups{0};
  q.set_wakeup(&count_wakeup, &wakeups);
  constexpr int kProducers = 4, kPerProducer = 2000;
  std::vector<std::thread> producers;
  for (int t = 0; t < kProducers; ++t) {
    producers.emplace_back([&q, t] {
      for (int i = 0; i < kPerProducer; ++i) {
        OwnedEvent ev = simple(AC_EVENT_MEDIA_STATUS);
        ev.value_i64 = t;
        ev.json = std::to_string(i);
        q.push(std::move(ev));
      }
    });
  }
  int received = 0;
  std::vector<int> last(kProducers, -1);
  bool ordered = true;
  while (received < kProducers * kPerProducer) {
    ac_event ev;
    if (q.pop_to_c(&ev) == 1) {
      const int i = std::stoi(ev.json);
      ordered = ordered && i == last[static_cast<size_t>(ev.value_i64)] + 1;
      last[static_cast<size_t>(ev.value_i64)] = i;
      ++received;
      ac_event_dispose(&ev);
    } else {
      std::this_thread::yield();
    }
  }
  for (auto& p : producers) p.join();
  EXPECT_EQ(received, kProducers * kPerProducer);
  EXPECT_TRUE(ordered);  // per-producer FIFO
  EXPECT_GE(wakeups.load(), 1);
}
