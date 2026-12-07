#include "core/logger.h"

#include <gtest/gtest.h>

#include <atomic>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

using namespace ac::core;

namespace {

struct Captured {
  std::mutex mutex;
  std::vector<std::pair<int32_t, std::string>> lines;
  std::atomic<int> count{0};
};

void capture_sink(void* ud, int32_t level, const char* tag, const char* message) {
  auto* c = static_cast<Captured*>(ud);
  std::lock_guard<std::mutex> lock(c->mutex);
  c->lines.emplace_back(level, std::string(tag) + ": " + message);
  c->count.fetch_add(1);
}

}  // namespace

TEST(Logger, NoSinkIsDisabled) {
  Logger log;
  EXPECT_FALSE(log.enabled(LogLevel::Error));
  log.log(LogLevel::Error, "t", "dropped %d", 1);  // must not crash
}

TEST(Logger, FiltersByLevelAndFormats) {
  Captured cap;
  Logger log;
  log.set_sink(&capture_sink, &cap);
  log.set_level(static_cast<int32_t>(LogLevel::Warn));
  AC_LOGE(log, "core", "error %d", 7);
  AC_LOGW(log, "core", "warn %s", "x");
  AC_LOGI(log, "core", "info is filtered");
  AC_LOGD(log, "core", "debug is filtered");
  ASSERT_EQ(cap.lines.size(), 2u);
  EXPECT_EQ(cap.lines[0].first, 0);
  EXPECT_EQ(cap.lines[0].second, "core: error 7");
  EXPECT_EQ(cap.lines[1].second, "core: warn x");
}

TEST(Logger, LevelIsClamped) {
  Logger log;
  log.set_level(99);
  EXPECT_EQ(log.level(), static_cast<int32_t>(LogLevel::Trace));
  log.set_level(-5);
  EXPECT_EQ(log.level(), static_cast<int32_t>(LogLevel::Error));
}

TEST(Logger, LongMessagesAreTruncatedNotOverflowed) {
  Captured cap;
  Logger log;
  log.set_sink(&capture_sink, &cap);
  const std::string big(10000, 'a');
  log.log(LogLevel::Error, "t", "%s", big.c_str());
  ASSERT_EQ(cap.lines.size(), 1u);
  EXPECT_EQ(cap.lines[0].second.size(), std::string("t: ").size() + 4095);
}

TEST(Logger, ConcurrentLoggingAndSinkRemoval) {
  Captured cap;
  Logger log;
  log.set_sink(&capture_sink, &cap);
  std::vector<std::thread> threads;
  for (int t = 0; t < 4; ++t) {
    threads.emplace_back([&log, t] {
      for (int i = 0; i < 500; ++i) log.log(LogLevel::Info, "mt", "thread %d line %d", t, i);
    });
  }
  for (auto& th : threads) th.join();
  EXPECT_EQ(cap.count.load(), 2000);
  log.set_sink(nullptr, nullptr);
  log.log(LogLevel::Error, "t", "after removal");
  EXPECT_EQ(cap.count.load(), 2000);
}
