// Tests of the C API surface implemented in BE-1 (engine handle, errors,
// events, tasks), plus internal task plumbing through ac_engine::start_task.
#include <gtest/gtest.h>

#include <atomic>
#include <chrono>
#include <cstddef>
#include <cstring>
#include <stdexcept>
#include <filesystem>
#include <fstream>
#include <mutex>
#include <random>
#include <string>
#include <thread>
#include <vector>

#include "api/engine_impl.h"
#include "autocut_engine.h"

using namespace std::chrono_literals;
namespace fs = std::filesystem;

namespace {

struct LogCapture {
  std::mutex mutex;
  std::vector<std::string> lines;
};

void capture_log(void* ud, int32_t /*level*/, const char* tag, const char* message) {
  auto* c = static_cast<LogCapture*>(ud);
  std::lock_guard<std::mutex> lock(c->mutex);
  c->lines.push_back(std::string(tag) + ": " + message);
}

void count_wakeup(void* ud) { static_cast<std::atomic<int>*>(ud)->fetch_add(1); }

class EngineTest : public ::testing::Test {
 protected:
  void SetUp() override {
    std::random_device rd;
    // Non-ASCII directory name: paths are UTF-8 on every platform.
    root_ = fs::temp_directory_path() /
            fs::u8path(u8"autocut_test_d\u1EF1_\u00E1n_" + std::to_string(rd()));
    app_ = (root_ / "app").u8string();
    cache_ = (root_ / "cache").u8string();
    temp_ = (root_ / "temp").u8string();
  }
  void TearDown() override {
    if (engine_ != nullptr) ac_engine_destroy(engine_);
    std::error_code ec;
    fs::remove_all(root_, ec);
  }

  ac_engine_config config() {
    ac_engine_config c;
    std::memset(&c, 0, sizeof(c));
    c.struct_size = sizeof(c);
    c.app_data_dir = app_.c_str();
    c.cache_dir = cache_.c_str();
    c.temp_dir = temp_.c_str();
    c.log_level = AC_LOG_DEBUG;
    c.log_fn = &capture_log;
    c.log_user_data = &log_;
    c.max_worker_threads = 2;
    return c;
  }

  void create() {
    ac_engine_config c = config();
    ASSERT_EQ(ac_engine_create(&c, &engine_), AC_OK) << ac_last_error_message();
    ASSERT_NE(engine_, nullptr);
  }

  // Polls until an event of `type` for `task` arrives (or timeout).
  bool wait_event(int32_t type, ac_task_id task, ac_event* out, std::chrono::milliseconds timeout = 5s) {
    const auto deadline = std::chrono::steady_clock::now() + timeout;
    while (std::chrono::steady_clock::now() < deadline) {
      ac_event ev;
      const int32_t rc = ac_engine_poll_event(engine_, &ev);
      if (rc == 1) {
        if (ev.type == type && ev.task_id == task) {
          *out = ev;
          return true;
        }
        ac_event_dispose(&ev);
      } else {
        std::this_thread::sleep_for(1ms);
      }
    }
    return false;
  }

  fs::path root_;
  std::string app_, cache_, temp_;
  LogCapture log_;
  ac_engine* engine_ = nullptr;
};

}  // namespace

TEST(ApiVersion, AbiAndVersionString) {
  EXPECT_EQ(ac_get_abi_version(), (uint32_t{AC_ABI_VERSION_MAJOR} << 16) | AC_ABI_VERSION_MINOR);
  EXPECT_EQ(ac_get_abi_version(), 5u);  // 0.5
  const char* v = ac_get_version_string();
  ASSERT_NE(v, nullptr);
  EXPECT_EQ(std::string(v).rfind("0.1.0+", 0), 0u) << v;
}

TEST(ApiMemory, FreeHelpersAreNullSafe) {
  ac_string_free(nullptr);
  ac_buffer_free(nullptr);
  ac_buffer b{nullptr, 0};
  ac_buffer_free(&b);
  ac_event_dispose(nullptr);
  ac_event ev;
  std::memset(&ev, 0, sizeof(ev));
  ac_event_dispose(&ev);
  SUCCEED();
}

TEST_F(EngineTest, CreateDestroyCreatesDirectoriesAndLogs) {
  create();
  EXPECT_TRUE(fs::is_directory(fs::u8path(app_)));
  EXPECT_TRUE(fs::is_directory(fs::u8path(cache_)));
  EXPECT_TRUE(fs::is_directory(fs::u8path(temp_)));
  ac_engine_destroy(engine_);
  engine_ = nullptr;
  std::lock_guard<std::mutex> lock(log_.mutex);
  ASSERT_FALSE(log_.lines.empty());
  EXPECT_NE(log_.lines.front().find("Autocut engine"), std::string::npos);
}

TEST_F(EngineTest, CreateValidatesArguments) {
  ac_engine_config c = config();
  EXPECT_EQ(ac_engine_create(&c, nullptr), AC_ERR_INVALID_ARGUMENT);
  ac_engine* e = reinterpret_cast<ac_engine*>(0x1);
  EXPECT_EQ(ac_engine_create(nullptr, &e), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(e, nullptr);  // out param cleared on failure
  EXPECT_NE(std::string(ac_last_error_message()).find("config is NULL"), std::string::npos);

  c.struct_size = 4;
  EXPECT_EQ(ac_engine_create(&c, &e), AC_ERR_INVALID_ARGUMENT);
  c = config();
  c.cache_dir = "";
  EXPECT_EQ(ac_engine_create(&c, &e), AC_ERR_INVALID_ARGUMENT);
  c = config();
  c.log_level = 9;
  EXPECT_EQ(ac_engine_create(&c, &e), AC_ERR_INVALID_ARGUMENT);
  c = config();
  c.max_worker_threads = -1;
  EXPECT_EQ(ac_engine_create(&c, &e), AC_ERR_INVALID_ARGUMENT);
}

TEST_F(EngineTest, OlderConfigStructIsAccepted) {
  ac_engine_config c = config();
  c.struct_size = static_cast<uint32_t>(offsetof(ac_engine_config, platform_open_fn));
  ASSERT_EQ(ac_engine_create(&c, &engine_), AC_OK) << ac_last_error_message();
}

TEST_F(EngineTest, UncreatableDirectoryIsIoError) {
  // A path below an existing regular file cannot be created.
  fs::create_directories(root_);
  const fs::path file = root_ / "file.txt";
  {
    std::ofstream f(file, std::ios::binary);  // fs::path: wide API on Windows
    ASSERT_TRUE(f.good());
  }
  const std::string bad = (file / "sub").u8string();
  ac_engine_config c = config();
  c.temp_dir = bad.c_str();
  ac_engine* e = nullptr;
  EXPECT_EQ(ac_engine_create(&c, &e), AC_ERR_IO);
  EXPECT_EQ(e, nullptr);
  EXPECT_NE(std::string(ac_last_error_message()).find("temp_dir"), std::string::npos);
}

TEST_F(EngineTest, InvalidHandlesAreRejected) {
  auto* bogus = reinterpret_cast<ac_engine*>(&log_);
  EXPECT_EQ(ac_engine_set_app_state(nullptr, AC_APP_STATE_FOREGROUND), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_engine_set_app_state(bogus, AC_APP_STATE_FOREGROUND), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_task_cancel(bogus, 1), AC_ERR_INVALID_ARGUMENT);
  ac_event ev;
  EXPECT_EQ(ac_engine_poll_event(bogus, &ev), -AC_ERR_INVALID_ARGUMENT);
  ac_engine_destroy(nullptr);  // no-op
  ac_engine_destroy(bogus);    // rejected, not freed
  EXPECT_NE(std::string(ac_last_error_message()).find("invalid engine handle"), std::string::npos);

  create();
  ac_engine* stale = engine_;
  ac_engine_destroy(engine_);
  engine_ = nullptr;
  EXPECT_EQ(ac_engine_set_app_state(stale, AC_APP_STATE_FOREGROUND), AC_ERR_INVALID_ARGUMENT);
}

TEST_F(EngineTest, LastErrorIsThreadLocalAndClearedOnSuccess) {
  create();
  EXPECT_EQ(ac_engine_set_app_state(engine_, 42), AC_ERR_INVALID_ARGUMENT);
  const std::string msg = ac_last_error_message();
  EXPECT_NE(msg.find("unknown state 42"), std::string::npos) << msg;

  std::string other_thread_msg = "unset";
  std::thread([&] { other_thread_msg = ac_last_error_message(); }).join();
  EXPECT_EQ(other_thread_msg, "");

  EXPECT_EQ(ac_engine_set_app_state(engine_, AC_APP_STATE_BACKGROUND), AC_OK);
  EXPECT_STREQ(ac_last_error_message(), "");
  EXPECT_EQ(engine_->app_state.load(), AC_APP_STATE_BACKGROUND);
  EXPECT_EQ(ac_engine_set_app_state(engine_, AC_APP_STATE_BACKGROUND_GRANTED), AC_OK);
}

TEST_F(EngineTest, CapabilitiesJson) {
  create();
  char* json = nullptr;
  ASSERT_EQ(ac_engine_get_capabilities(engine_, &json), AC_OK);
  ASSERT_NE(json, nullptr);
  const std::string s = json;
  ac_string_free(json);
  EXPECT_NE(s.find("\"platform\":"), std::string::npos);
  EXPECT_NE(s.find("\"ffmpegFlavor\":"), std::string::npos);
  EXPECT_NE(s.find("\"background\":{\"mode\":"), std::string::npos);
  EXPECT_EQ(s.front(), '{');
  EXPECT_EQ(s.back(), '}');
  EXPECT_EQ(ac_engine_get_capabilities(engine_, nullptr), AC_ERR_INVALID_ARGUMENT);
}

TEST_F(EngineTest, NotImplementedFunctionsReportCleanly) {
  create();
  ac_task_id task = 123;
  ac_thumbnail_request req;
  std::memset(&req, 0, sizeof(req));
  req.struct_size = sizeof(req);
  EXPECT_EQ(ac_thumbnails_start(engine_, &req, &task), AC_ERR_NOT_IMPLEMENTED);
  EXPECT_EQ(task, 0u);
  EXPECT_NE(std::string(ac_last_error_message()).find("BE-5"), std::string::npos);

  char* json = reinterpret_cast<char*>(0x1);
  EXPECT_EQ(ac_project_query_owned_media(engine_, "C:/p", &json), AC_ERR_NOT_IMPLEMENTED);
  EXPECT_EQ(json, nullptr);
  json = reinterpret_cast<char*>(0x1);
  EXPECT_EQ(ac_export_job_list(engine_, &json), AC_ERR_NOT_IMPLEMENTED);
  EXPECT_EQ(json, nullptr);
  EXPECT_EQ(ac_project_get_revision(nullptr), -1);
  EXPECT_EQ(ac_preview_get_state(nullptr), AC_PLAYBACK_STOPPED);
  // Engine-handle stubs still validate the handle first.
  EXPECT_EQ(ac_thumbnails_start(nullptr, &req, &task), AC_ERR_INVALID_ARGUMENT);
}

TEST_F(EngineTest, WakeupAndPollForCompletedTask) {
  create();
  std::atomic<int> wakeups{0};
  ASSERT_EQ(ac_engine_set_wakeup_callback(engine_, &count_wakeup, &wakeups), AC_OK);

  const ac_task_id id = engine_->start_task(
      "test", ac::core::TaskPriority::User, [](ac::core::TaskContext&, ac::api::ProgressReporter& p) {
        p.report(0.5, 100, "{\"phase\":\"half\"}");
        return ac::api::TaskOutcome{AC_OK, "{\"answer\":42}", {}};
      });
  ASSERT_NE(id, 0u);

  ac_event ev;
  ASSERT_TRUE(wait_event(AC_EVENT_TASK_COMPLETED, id, &ev));
  EXPECT_EQ(ev.error, AC_OK);
  EXPECT_STREQ(ev.json, "{\"answer\":42}");
  ac_event_dispose(&ev);
  EXPECT_GE(wakeups.load(), 1);
  EXPECT_EQ(ac_engine_poll_event(engine_, &ev), 0);
  // Finished task is unknown afterwards.
  EXPECT_EQ(ac_task_cancel(engine_, id), AC_ERR_NOT_FOUND);
  EXPECT_EQ(ac_task_cancel(engine_, 0), AC_ERR_NOT_FOUND);
}

TEST_F(EngineTest, ProgressEventsPrecedeCompletion) {
  create();
  const ac_task_id id = engine_->start_task(
      "progress", ac::core::TaskPriority::User, [](ac::core::TaskContext&, ac::api::ProgressReporter& p) {
        for (int i = 0; i <= 100; ++i) p.report(i / 100.0);  // throttled
        return ac::api::TaskOutcome{};
      });
  engine_->tasks->wait_idle();
  std::vector<int32_t> types;
  double last_progress = -1;
  ac_event ev;
  while (ac_engine_poll_event(engine_, &ev) == 1) {
    EXPECT_EQ(ev.task_id, id);
    types.push_back(ev.type);
    if (ev.type == AC_EVENT_TASK_PROGRESS) {
      EXPECT_GE(ev.progress, last_progress);
      last_progress = ev.progress;
    }
    ac_event_dispose(&ev);
  }
  ASSERT_GE(types.size(), 2u);
  EXPECT_LE(types.size(), 5u);  // throttled + coalesced, not 101 events
  EXPECT_EQ(types.back(), AC_EVENT_TASK_COMPLETED);
  EXPECT_DOUBLE_EQ(last_progress, 1.0);
}

TEST_F(EngineTest, FailedTaskCarriesErrorAndMessage) {
  create();
  const ac_task_id id = engine_->start_task(
      "fail", ac::core::TaskPriority::User, [](ac::core::TaskContext&, ac::api::ProgressReporter&) {
        return ac::api::TaskOutcome{AC_ERR_CORRUPT_FILE, {}, "bad \"header\""};
      });
  ac_event ev;
  ASSERT_TRUE(wait_event(AC_EVENT_TASK_FAILED, id, &ev));
  EXPECT_EQ(ev.error, AC_ERR_CORRUPT_FILE);
  EXPECT_STREQ(ev.json, "{\"message\":\"bad \\\"header\\\"\"}");
  ac_event_dispose(&ev);
}

TEST_F(EngineTest, ThrowingTaskBecomesInternalError) {
  create();
  const ac_task_id id = engine_->start_task(
      "throw", ac::core::TaskPriority::User,
      [](ac::core::TaskContext&, ac::api::ProgressReporter&) -> ac::api::TaskOutcome {
        throw std::runtime_error("kaboom");
      });
  ac_event ev;
  ASSERT_TRUE(wait_event(AC_EVENT_TASK_FAILED, id, &ev));
  EXPECT_EQ(ev.error, AC_ERR_INTERNAL);
  EXPECT_NE(std::string(ev.json).find("kaboom"), std::string::npos);
  ac_event_dispose(&ev);
}

TEST_F(EngineTest, CancelRunningTask) {
  create();
  std::atomic<bool> started{false};
  const ac_task_id id = engine_->start_task(
      "loop", ac::core::TaskPriority::User, [&](ac::core::TaskContext& ctx, ac::api::ProgressReporter&) {
        started = true;
        while (!ctx.cancelled()) std::this_thread::sleep_for(1ms);
        return ac::api::TaskOutcome{AC_ERR_CANCELLED, {}, {}};
      });
  while (!started) std::this_thread::sleep_for(1ms);
  EXPECT_EQ(ac_task_cancel(engine_, id), AC_OK);
  ac_event ev;
  ASSERT_TRUE(wait_event(AC_EVENT_TASK_CANCELLED, id, &ev));
  EXPECT_EQ(ev.error, AC_ERR_CANCELLED);
  ac_event_dispose(&ev);
}

TEST_F(EngineTest, CancelQueuedTaskAndChangePriority) {
  ac_engine_config c = config();
  c.max_worker_threads = 1;
  ASSERT_EQ(ac_engine_create(&c, &engine_), AC_OK);
  std::atomic<bool> release{false};
  std::atomic<bool> started{false};
  engine_->start_task("blocker", ac::core::TaskPriority::User,
                      [&](ac::core::TaskContext&, ac::api::ProgressReporter&) {
                        started = true;
                        while (!release) std::this_thread::sleep_for(1ms);
                        return ac::api::TaskOutcome{};
                      });
  while (!started) std::this_thread::sleep_for(1ms);
  std::atomic<bool> queued_ran{false};
  const ac_task_id queued = engine_->start_task(
      "queued", ac::core::TaskPriority::Background, [&](ac::core::TaskContext&, ac::api::ProgressReporter&) {
        queued_ran = true;
        return ac::api::TaskOutcome{};
      });
  EXPECT_EQ(ac_task_set_priority(engine_, queued, AC_PRIORITY_INTERACTIVE), AC_OK);
  EXPECT_EQ(ac_task_set_priority(engine_, queued, 7), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_task_set_priority(engine_, 999999, AC_PRIORITY_USER), AC_ERR_NOT_FOUND);
  EXPECT_EQ(ac_task_cancel(engine_, queued), AC_OK);
  ac_event ev;
  ASSERT_TRUE(wait_event(AC_EVENT_TASK_CANCELLED, queued, &ev));
  ac_event_dispose(&ev);
  release = true;
  engine_->tasks->wait_idle();
  EXPECT_FALSE(queued_ran.load());
}

TEST_F(EngineTest, DestroyWithRunningTasksIsBoundedAndSilent) {
  create();
  std::atomic<int> wakeups{0};
  ASSERT_EQ(ac_engine_set_wakeup_callback(engine_, &count_wakeup, &wakeups), AC_OK);
  for (int i = 0; i < 10; ++i) {
    engine_->start_task("long", ac::core::TaskPriority::Background,
                        [](ac::core::TaskContext& ctx, ac::api::ProgressReporter&) {
                          while (!ctx.cancelled()) std::this_thread::sleep_for(1ms);
                          return ac::api::TaskOutcome{AC_ERR_CANCELLED, {}, {}};
                        });
  }
  std::this_thread::sleep_for(20ms);
  // Drain anything already queued so a wakeup during destroy would be visible.
  ac_event ev;
  while (ac_engine_poll_event(engine_, &ev) == 1) ac_event_dispose(&ev);
  const int before = wakeups.load();
  const auto t0 = std::chrono::steady_clock::now();
  ac_engine_destroy(engine_);
  engine_ = nullptr;
  EXPECT_LT(std::chrono::steady_clock::now() - t0, 2s);
  EXPECT_EQ(wakeups.load(), before);  // no callbacks during/after destroy
}

TEST_F(EngineTest, WakeupCallbackMayPollSynchronously) {
  create();
  struct Ctx {
    ac_engine* engine;
    std::atomic<int> drained{0};
  } ctx{engine_};
  auto drain = [](void* ud) {
    auto* c = static_cast<Ctx*>(ud);
    ac_event ev;
    while (ac_engine_poll_event(c->engine, &ev) == 1) {
      c->drained.fetch_add(1);
      ac_event_dispose(&ev);
    }
  };
  ASSERT_EQ(ac_engine_set_wakeup_callback(engine_, drain, &ctx), AC_OK);
  for (int i = 0; i < 50; ++i) {
    engine_->start_task("quick", ac::core::TaskPriority::User,
                        [](ac::core::TaskContext&, ac::api::ProgressReporter&) { return ac::api::TaskOutcome{}; });
  }
  engine_->tasks->wait_idle();
  const auto deadline = std::chrono::steady_clock::now() + 2s;
  while (ctx.drained.load() < 50 && std::chrono::steady_clock::now() < deadline) std::this_thread::sleep_for(1ms);
  EXPECT_EQ(ctx.drained.load(), 50);
  ASSERT_EQ(ac_engine_set_wakeup_callback(engine_, nullptr, nullptr), AC_OK);
}
