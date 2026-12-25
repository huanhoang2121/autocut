// C API: version, errors, memory helpers, engine lifecycle, events, tasks.
#include <algorithm>
#include <cstddef>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <memory>
#include <string>
#include <system_error>

#include "ac_version.h"
#include "api/api_util.h"
#include "api/engine_impl.h"
#include "media/probe.h"
#include "persist/file_io.h"
#include "api/project_impl.h"
#include "autocut_engine.h"
#include "package/media_store.h"
#include "persist/project_store.h"
#include "export/encoder.h"
#include "core/json_util.h"

#if defined(__APPLE__)
#include <TargetConditionals.h>
#endif

using ac::api::guard;
using ac::api::guard_value;
using ac::api::guard_void;
using ac::api::set_error;

static_assert(static_cast<int>(ac::core::LogLevel::Error) == AC_LOG_ERROR, "log level mismatch");
static_assert(static_cast<int>(ac::core::LogLevel::Trace) == AC_LOG_TRACE, "log level mismatch");
static_assert(static_cast<int>(ac::core::TaskPriority::Interactive) == AC_PRIORITY_INTERACTIVE, "");
static_assert(static_cast<int>(ac::core::TaskPriority::Background) == AC_PRIORITY_BACKGROUND, "");

namespace ac::api {

const char* platform_name() noexcept {
#if defined(_WIN32)
  return "windows";
#elif defined(__ANDROID__)
  return "android";
#elif defined(__APPLE__) && TARGET_OS_IPHONE
  return "ios";
#elif defined(__APPLE__)
  return "macos";
#else
  return "linux";
#endif
}

}  // namespace ac::api

namespace {

constexpr const char* kTag = "engine";

#define AC_CHECK_ENGINE(fn_name, engine)                                               \
  do {                                                                                 \
    if (!ac::api::is_live_engine(engine))                                              \
      return set_error(AC_ERR_INVALID_ARGUMENT, "%s: invalid engine handle", fn_name); \
  } while (0)

// Creates `dir` (UTF-8) and its parents. Returns AC_OK or AC_ERR_IO.
ac_result ensure_directory(const char* what, const std::string& dir) {
  std::error_code ec;
#if defined(__cpp_lib_char8_t)
  const std::filesystem::path p(std::u8string(dir.begin(), dir.end()));
#else
  const std::filesystem::path p = std::filesystem::u8path(dir);
#endif
  std::filesystem::create_directories(p, ec);
  if (ec && !std::filesystem::is_directory(p)) {
    return set_error(AC_ERR_IO, "ac_engine_create: cannot create %s '%s': %s", what, dir.c_str(),
                     ec.message().c_str());
  }
  return AC_OK;
}

}  // namespace

// ---------------------------------------------------------------------------
// Versioning
// ---------------------------------------------------------------------------
extern "C" AC_API uint32_t ac_get_abi_version(void) {
  return (static_cast<uint32_t>(AC_ABI_VERSION_MAJOR) << 16) | static_cast<uint32_t>(AC_ABI_VERSION_MINOR);
}

extern "C" AC_API const char* ac_get_version_string(void) { return AC_ENGINE_VERSION_STRING; }

// ---------------------------------------------------------------------------
// Errors and memory helpers
// ---------------------------------------------------------------------------
extern "C" AC_API const char* ac_last_error_message(void) { return ac::api::last_error(); }

extern "C" AC_API void ac_string_free(char* s) { std::free(s); }

extern "C" AC_API void ac_buffer_free(ac_buffer* buffer) {
  if (buffer == nullptr) return;
  std::free(buffer->data);
  buffer->data = nullptr;
  buffer->size = 0;
}

// ---------------------------------------------------------------------------
// Engine lifecycle
// ---------------------------------------------------------------------------
extern "C" AC_API ac_result ac_engine_create(const ac_engine_config* config, ac_engine** out_engine) {
  return guard(__func__, [&]() -> ac_result {
    if (out_engine == nullptr) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_engine_create: out_engine is NULL");
    *out_engine = nullptr;
    if (config == nullptr) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_engine_create: config is NULL");

    // Forward compatibility: accept older (smaller) structs, read only what the
    // caller declared; unknown trailing fields of newer callers are ignored.
    constexpr size_t kMinSize = offsetof(ac_engine_config, log_fn);
    if (config->struct_size < kMinSize) {
      return set_error(AC_ERR_INVALID_ARGUMENT,
                       "ac_engine_create: config->struct_size %u too small (expected %zu)",
                       config->struct_size, sizeof(ac_engine_config));
    }
    ac_engine_config cfg;
    std::memset(&cfg, 0, sizeof(cfg));
    std::memcpy(&cfg, config, std::min<size_t>(config->struct_size, sizeof(cfg)));

    auto non_empty = [](const char* s) { return s != nullptr && s[0] != '\0'; };
    if (!non_empty(cfg.app_data_dir) || !non_empty(cfg.cache_dir) || !non_empty(cfg.temp_dir)) {
      return set_error(AC_ERR_INVALID_ARGUMENT,
                       "ac_engine_create: app_data_dir, cache_dir and temp_dir are required");
    }
    if (cfg.cache_quota_bytes < 0 || cfg.max_worker_threads < 0) {
      return set_error(AC_ERR_INVALID_ARGUMENT,
                       "ac_engine_create: cache_quota_bytes and max_worker_threads must be >= 0");
    }
    if (cfg.log_level < AC_LOG_ERROR || cfg.log_level > AC_LOG_TRACE) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_engine_create: log_level %d out of range",
                       cfg.log_level);
    }

    auto engine = std::make_unique<ac_engine>();
    engine->app_data_dir = cfg.app_data_dir;
    engine->cache_dir = cfg.cache_dir;
    engine->temp_dir = cfg.temp_dir;
    engine->cache_quota_bytes = cfg.cache_quota_bytes;
    engine->max_worker_threads = cfg.max_worker_threads;
    engine->platform_open_fn = cfg.platform_open_fn;
    engine->platform_close_fn = cfg.platform_close_fn;
    engine->platform_user_data = cfg.platform_user_data;
    engine->android_java_vm = cfg.android_java_vm;
    engine->logger.set_level(cfg.log_level);
    engine->logger.set_sink(cfg.log_fn, cfg.log_user_data);

    ac_result rc = ensure_directory("app_data_dir", engine->app_data_dir);
    if (rc == AC_OK) rc = ensure_directory("cache_dir", engine->cache_dir);
    if (rc == AC_OK) rc = ensure_directory("temp_dir", engine->temp_dir);
    if (rc != AC_OK) return rc;

    engine->tasks = std::make_unique<ac::core::TaskQueue>(cfg.max_worker_threads);
    engine->cache = std::make_shared<ac::cache::CacheManager>(ac::persist::u8_path(engine->cache_dir),
                                                             engine->cache_quota_bytes);
    engine->waveforms = std::make_shared<ac::media::WaveformRegistry>();
    const std::string resources =
        non_empty(cfg.resources_dir) ? std::string(cfg.resources_dir) : ac::text::default_resources_dir();
    engine->fonts = std::make_shared<ac::text::FontLibrary>(resources);
    engine->asr = std::make_shared<ac::api::AsrService>(resources + "/asr",
                                                        ac::persist::u8_path(engine->app_data_dir) / "transcripts");
    // Start-up cache upkeep: drop leftovers of interrupted tasks, apply the quota.
    engine->start_internal(ac::core::TaskPriority::Background, [cache = engine->cache](ac::core::TaskContext&) {
      cache->clear_tmp();
      cache->enforce_quota();
    });
    // Leftovers of package exports and imports that were cut short (F-073).
    engine->start_internal(ac::core::TaskPriority::Background,
                           [raw = engine.get()](ac::core::TaskContext&) {
                             ac::package::clean_up(
                                 ac::package::StorePaths{ac::persist::u8_path(raw->app_data_dir)},
                                 [raw](const std::string& line) { AC_LOGI(raw->logger, "package", "%s", line.c_str()); });
                           });

    AC_LOGI(engine->logger, kTag, "Autocut engine %s (ABI %d.%d) started on %s, %d workers",
            AC_ENGINE_VERSION_STRING, AC_ABI_VERSION_MAJOR, AC_ABI_VERSION_MINOR, ac::api::platform_name(),
            engine->tasks->worker_count());

    ac_engine* raw = engine.release();
    ac::api::register_engine(raw);
    *out_engine = raw;
    return AC_OK;
  });
}

extern "C" AC_API void ac_engine_destroy(ac_engine* engine) {
  guard_void(__func__, [&] {
    if (engine == nullptr) return;
    if (!ac::api::is_live_engine(engine)) {
      set_error(AC_ERR_INVALID_ARGUMENT, "ac_engine_destroy: invalid engine handle");
      return;
    }
    ac::api::unregister_engine(engine);
    AC_LOGI(engine->logger, kTag, "engine shutting down");
    ac::api::close_projects_of(engine);  // BE-4: save dirty projects first
    engine->shutdown();
    engine->logger.set_sink(nullptr, nullptr);
    delete engine;
  });
}

extern "C" AC_API ac_result ac_engine_get_capabilities(ac_engine* engine, char** out_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_json != nullptr) *out_json = nullptr;
    AC_CHECK_ENGINE("ac_engine_get_capabilities", engine);
    if (out_json == nullptr) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_engine_get_capabilities: out_json is NULL");

    const std::string platform = ac::api::platform_name();
    const bool ios = platform == "ios";
#if defined(AC_HAVE_FFMPEG)
    const char* flavor = AC_FFMPEG_FLAVOR;
#else
    const char* flavor = "none";  // engine built without FFmpeg (BE-1 skeleton)
#endif
    std::string json;
    json.reserve(512);
    json += "{\"platform\":" + ac::core::json_quote(platform);
    json += ",\"engineVersion\":" + ac::core::json_quote(AC_ENGINE_VERSION_STRING);
    json += ",\"gpu\":{\"backend\":\"none\",\"adapter\":null}";
    json += ",\"decode\":" + ac::media::decode_capabilities_json();
    json += ",\"build\":{\"ffmpegFlavor\":" + ac::core::json_quote(flavor) + "}";
#if defined(AC_HAVE_FFMPEG)
    json += ",\"encode\":" + ac::exporter::encode_capabilities_json();  // probed once (~100 ms)
#else
    json += ",\"encode\":{}";
#endif
    json += ",\"ai\":{\"asr\":\"unsupported\",\"separation\":\"unsupported\"}";
    json += ",\"export\":{\"background\":{\"mode\":";
    json += ios ? "\"pause_resume\"" : "\"continue\"";
    json += ",\"segmentSeconds\":10}}}";

    char* s = ac::api::dup_cstring(json);
    if (s == nullptr) return set_error(AC_ERR_NO_MEMORY, "ac_engine_get_capabilities: out of memory");
    *out_json = s;
    return AC_OK;
  });
}

extern "C" AC_API ac_result ac_engine_set_app_state(ac_engine* engine, int32_t state) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_ENGINE("ac_engine_set_app_state", engine);
    if (state < AC_APP_STATE_FOREGROUND || state > AC_APP_STATE_BACKGROUND_GRANTED) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_engine_set_app_state: unknown state %d", state);
    }
    const int32_t prev = engine->app_state.exchange(state);
    if (prev != state) AC_LOGI(engine->logger, kTag, "app state %d -> %d", prev, state);
    // BE-6/BE-8: pause/resume preview, AI and export jobs here.
    return AC_OK;
  });
}

extern "C" AC_API void ac_engine_on_memory_warning(ac_engine* engine) {
  guard_void(__func__, [&] {
    if (!ac::api::is_live_engine(engine)) {
      set_error(AC_ERR_INVALID_ARGUMENT, "ac_engine_on_memory_warning: invalid engine handle");
      return;
    }
    engine->asr->unload();  // loaded again on the next use
    AC_LOGI(engine->logger, kTag, "memory warning: speech model unloaded");
  });
}

// ---------------------------------------------------------------------------
// Events
// ---------------------------------------------------------------------------
extern "C" AC_API ac_result ac_engine_set_wakeup_callback(ac_engine* engine, ac_wakeup_fn fn, void* user_data) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_ENGINE("ac_engine_set_wakeup_callback", engine);
    engine->events.set_wakeup(fn, user_data);
    return AC_OK;
  });
}

extern "C" AC_API int32_t ac_engine_poll_event(ac_engine* engine, ac_event* out_event) {
  return guard_value<int32_t>(__func__, -AC_ERR_INTERNAL, [&]() -> int32_t {
    if (!ac::api::is_live_engine(engine)) {
      return -set_error(AC_ERR_INVALID_ARGUMENT, "ac_engine_poll_event: invalid engine handle");
    }
    if (out_event == nullptr) {
      return -set_error(AC_ERR_INVALID_ARGUMENT, "ac_engine_poll_event: out_event is NULL");
    }
    const int32_t rc = engine->events.pop_to_c(out_event);
    if (rc < 0) set_error(-rc, "ac_engine_poll_event: out of memory");
    return rc;
  });
}

extern "C" AC_API void ac_event_dispose(ac_event* event) {
  if (event == nullptr) return;
  std::free(event->object_id);
  std::free(event->json);
  std::free(event->buffer.data);
  std::memset(event, 0, sizeof(*event));
}

// ---------------------------------------------------------------------------
// Tasks
// ---------------------------------------------------------------------------
extern "C" AC_API ac_result ac_task_cancel(ac_engine* engine, ac_task_id task) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_ENGINE("ac_task_cancel", engine);
    if (task == 0 || !engine->tasks->cancel(task)) {
      return set_error(AC_ERR_NOT_FOUND, "ac_task_cancel: unknown or finished task %llu",
                       static_cast<unsigned long long>(task));
    }
    return AC_OK;
  });
}

extern "C" AC_API ac_result ac_task_set_priority(ac_engine* engine, ac_task_id task, int32_t priority) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_ENGINE("ac_task_set_priority", engine);
    if (priority < AC_PRIORITY_INTERACTIVE || priority > AC_PRIORITY_BACKGROUND) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_task_set_priority: unknown priority %d", priority);
    }
    if (task == 0 || !engine->tasks->set_priority(task, static_cast<ac::core::TaskPriority>(priority))) {
      return set_error(AC_ERR_NOT_FOUND, "ac_task_set_priority: unknown or finished task %llu",
                       static_cast<unsigned long long>(task));
    }
    return AC_OK;
  });
}
