// Media API: ac_media_probe_start (engine-api.md §7.1, BE-2).
#include <string>

#include "api/api_util.h"
#include "api/engine_impl.h"
#include "autocut_engine.h"
#include "media/probe.h"

using ac::api::guard;
using ac::api::set_error;

extern "C" {

AC_API ac_result ac_media_probe_start(ac_engine* engine, const char* locator, ac_task_id* out_task) {
  return guard(__func__, [&]() -> ac_result {
    if (out_task != nullptr) *out_task = 0;
    if (!ac::api::is_live_engine(engine)) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_media_probe_start: invalid engine handle");
    }
    if (locator == nullptr || *locator == '\0' || out_task == nullptr) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_media_probe_start: locator and out_task are required");
    }
    if (!ac::media::ffmpeg_available()) {
      return set_error(AC_ERR_NOT_IMPLEMENTED,
                       "ac_media_probe_start: engine built without FFmpeg (BE-2 media/FFmpeg)");
    }
    std::string path(locator);
    const ac_task_id id = engine->start_task(
        "media.probe", ac::core::TaskPriority::User,
        [path = std::move(path)](ac::core::TaskContext& ctx, ac::api::ProgressReporter&) {
          ac::media::ProbeOutcome o = ac::media::probe_media(path, ctx.token());
          return ac::api::TaskOutcome{o.code, std::move(o.json), std::move(o.message)};
        });
    if (id == 0) return set_error(AC_ERR_INVALID_STATE, "ac_media_probe_start: engine is shutting down");
    *out_task = id;
    return AC_OK;
  });
}

}  // extern "C"
