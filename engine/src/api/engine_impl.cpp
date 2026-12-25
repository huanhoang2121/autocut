#include "api/engine_impl.h"

#include <algorithm>
#include <mutex>
#include <unordered_set>

#include "api/api_util.h"
#include "core/json_util.h"

namespace ac::api {
namespace {

std::mutex& registry_mutex() {
  static std::mutex m;
  return m;
}
std::unordered_set<const ac_engine*>& registry() {
  static std::unordered_set<const ac_engine*> s;
  return s;
}

OwnedEvent make_task_event(int32_t type, ac_task_id id, ac_result error) {
  OwnedEvent ev;
  ev.type = type;
  ev.task_id = id;
  ev.error = error;
  return ev;
}

}  // namespace

void register_engine(ac_engine* engine) {
  std::lock_guard<std::mutex> lock(registry_mutex());
  registry().insert(engine);
}

void unregister_engine(ac_engine* engine) {
  std::lock_guard<std::mutex> lock(registry_mutex());
  registry().erase(engine);
}

bool is_live_engine(const ac_engine* engine) {
  if (engine == nullptr) return false;
  std::lock_guard<std::mutex> lock(registry_mutex());
  return registry().count(engine) != 0;
}

bool ProgressReporter::report(double progress, int64_t eta_ms, std::string json) {
  const auto now = std::chrono::steady_clock::now();
  const double p = std::clamp(progress, 0.0, 1.0);
  if (reported_ && p < 1.0 && now - last_ < kMinInterval) return false;
  reported_ = true;
  last_ = now;
  OwnedEvent ev = make_task_event(AC_EVENT_TASK_PROGRESS, id_, AC_OK);
  ev.progress = p;
  ev.eta_ms = eta_ms;
  if (!json.empty()) ev.json = std::move(json);
  events_.push(std::move(ev));
  return true;
}

}  // namespace ac::api

using ac::api::OwnedEvent;
using ac::api::TaskOutcome;

ac_task_id ac_engine::start_task(const char* kind, ac::core::TaskPriority priority,
                                 ac::api::TaskBody body) {
  if (!tasks || !body) return 0;
  const std::string kind_str = kind != nullptr ? kind : "task";
  ac::core::TaskSpec spec;
  spec.priority = priority;
  spec.on_discarded = [this](ac::core::TaskId id) {
    events.push(ac::api::make_task_event(AC_EVENT_TASK_CANCELLED, id, AC_ERR_CANCELLED));
  };
  spec.run = [this, kind_str, body = std::move(body)](ac::core::TaskContext& ctx) {
    TaskOutcome outcome;
    if (ctx.cancelled()) {
      outcome.code = AC_ERR_CANCELLED;
    } else {
      ac::api::ProgressReporter progress(events, ctx.id());
      try {
        outcome = body(ctx, progress);
      } catch (const std::bad_alloc&) {
        outcome = TaskOutcome{AC_ERR_NO_MEMORY, {}, "out of memory"};
      } catch (const std::exception& e) {
        outcome = TaskOutcome{AC_ERR_INTERNAL, {}, e.what()};
      } catch (...) {
        outcome = TaskOutcome{AC_ERR_INTERNAL, {}, "unknown exception"};
      }
    }
    // A failure observed after a cancel request is reported as cancelled.
    if (outcome.code != AC_OK && !outcome.final_code && ctx.cancelled()) outcome.code = AC_ERR_CANCELLED;

    OwnedEvent ev = ac::api::make_task_event(AC_EVENT_TASK_COMPLETED, ctx.id(), outcome.code);
    if (outcome.code == AC_OK) {
      if (!outcome.json.empty()) ev.json = std::move(outcome.json);
    } else if (outcome.code == AC_ERR_CANCELLED) {
      ev.type = AC_EVENT_TASK_CANCELLED;
    } else {
      ev.type = AC_EVENT_TASK_FAILED;
      if (!outcome.json.empty()) {
        ev.json = std::move(outcome.json);
      } else {
        ev.json = "{\"message\":" + ac::core::json_quote(outcome.message) + "}";
      }
      AC_LOGW(logger, "task", "%s task %llu failed: %s (%s)", kind_str.c_str(),
              static_cast<unsigned long long>(ctx.id()), ac::api::result_name(outcome.code),
              outcome.message.c_str());
    }
    events.push(std::move(ev));
  };
  return tasks->submit(std::move(spec));
}

ac_task_id ac_engine::start_internal(ac::core::TaskPriority priority, std::function<void(ac::core::TaskContext&)> run,
                                     std::function<void()> on_discarded) {
  if (!tasks || !run) return 0;
  ac::core::TaskSpec spec;
  spec.priority = priority;
  spec.run = [run = std::move(run)](ac::core::TaskContext& ctx) {
    try {
      run(ctx);
    } catch (...) {
      // Internal upkeep must never take the worker down.
    }
  };
  if (on_discarded) spec.on_discarded = [d = std::move(on_discarded)](ac::core::TaskId) { d(); };
  return tasks->submit(std::move(spec));
}

void ac_engine::shutdown() {
  // Stop wakeups first so the host is not called back during teardown, then
  // cancel + join workers (they may still push events, which are dropped).
  events.set_wakeup(nullptr, nullptr);
  audition.stop();
  if (tasks) tasks->shutdown();
  events.close();
}
