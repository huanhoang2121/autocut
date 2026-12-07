// Thread-safe logger forwarding to a host-provided sink (ac_log_fn compatible).
#pragma once

#include <atomic>
#include <cstdarg>
#include <cstdint>
#include <mutex>

namespace ac::core {

// Values match AC_LOG_* in autocut_engine.h.
enum class LogLevel : int32_t { Error = 0, Warn = 1, Info = 2, Debug = 3, Trace = 4 };

// Same signature as ac_log_fn.
using LogSinkFn = void (*)(void* user_data, int32_t level, const char* tag, const char* message);

class Logger {
 public:
  Logger() = default;
  Logger(const Logger&) = delete;
  Logger& operator=(const Logger&) = delete;

  // Replaces the sink. Waits for in-flight sink calls, so after it returns the
  // previous sink/user_data is never called again. Passing nullptr disables output.
  void set_sink(LogSinkFn fn, void* user_data) noexcept;
  // Messages with level <= max_level are emitted. Values are clamped to [Error, Trace].
  void set_level(int32_t max_level) noexcept;
  int32_t level() const noexcept { return level_.load(std::memory_order_relaxed); }
  bool enabled(LogLevel level) const noexcept;

  // printf-style. Never throws; long messages are truncated to 4 KiB.
#if defined(__GNUC__) || defined(__clang__)
  __attribute__((format(printf, 4, 5)))
#endif
  void log(LogLevel level, const char* tag, const char* fmt, ...) noexcept;
  void vlog(LogLevel level, const char* tag, const char* fmt, va_list args) noexcept;
  // Emits a preformatted message.
  void write(LogLevel level, const char* tag, const char* message) noexcept;

 private:
  std::atomic<int32_t> level_{static_cast<int32_t>(LogLevel::Info)};
  std::atomic<bool> has_sink_{false};
  std::mutex sink_mutex_;  // held while calling the sink
  LogSinkFn sink_ = nullptr;
  void* sink_user_data_ = nullptr;
};

}  // namespace ac::core

#define AC_LOGE(logger, tag, ...) (logger).log(::ac::core::LogLevel::Error, tag, __VA_ARGS__)
#define AC_LOGW(logger, tag, ...) (logger).log(::ac::core::LogLevel::Warn, tag, __VA_ARGS__)
#define AC_LOGI(logger, tag, ...) (logger).log(::ac::core::LogLevel::Info, tag, __VA_ARGS__)
#define AC_LOGD(logger, tag, ...)                                       \
  do {                                                                  \
    if ((logger).enabled(::ac::core::LogLevel::Debug))                  \
      (logger).log(::ac::core::LogLevel::Debug, tag, __VA_ARGS__);      \
  } while (0)
