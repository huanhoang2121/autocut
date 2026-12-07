#include "core/logger.h"

#include <algorithm>
#include <cstdio>

namespace ac::core {

void Logger::set_sink(LogSinkFn fn, void* user_data) noexcept {
  std::lock_guard<std::mutex> lock(sink_mutex_);
  sink_ = fn;
  sink_user_data_ = user_data;
  has_sink_.store(fn != nullptr, std::memory_order_release);
}

void Logger::set_level(int32_t max_level) noexcept {
  level_.store(std::clamp<int32_t>(max_level, static_cast<int32_t>(LogLevel::Error),
                                   static_cast<int32_t>(LogLevel::Trace)),
               std::memory_order_relaxed);
}

bool Logger::enabled(LogLevel level) const noexcept {
  return has_sink_.load(std::memory_order_acquire) &&
         static_cast<int32_t>(level) <= level_.load(std::memory_order_relaxed);
}

void Logger::log(LogLevel level, const char* tag, const char* fmt, ...) noexcept {
  if (!enabled(level)) return;
  va_list args;
  va_start(args, fmt);
  vlog(level, tag, fmt, args);
  va_end(args);
}

void Logger::vlog(LogLevel level, const char* tag, const char* fmt, va_list args) noexcept {
  if (!enabled(level) || fmt == nullptr) return;
  char buffer[4096];
  const int n = std::vsnprintf(buffer, sizeof(buffer), fmt, args);
  if (n < 0) return;
  write(level, tag, buffer);
}

void Logger::write(LogLevel level, const char* tag, const char* message) noexcept {
  if (!enabled(level)) return;
  std::lock_guard<std::mutex> lock(sink_mutex_);
  if (sink_ != nullptr) {
    sink_(sink_user_data_, static_cast<int32_t>(level), tag != nullptr ? tag : "",
          message != nullptr ? message : "");
  }
}

}  // namespace ac::core
