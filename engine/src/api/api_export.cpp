// Export (engine-api sec. 7.2, F-023), BE-8: ac_export_estimate, ac_export_start.
#include <map>
#include <memory>
#include <string>

#include "api/api_util.h"
#include "api/engine_impl.h"
#include "api/project_impl.h"
#include "api/project_runtime.h"
#include "autocut_engine.h"
#include "export/export_settings.h"
#include "model/json_io.h"

#include <nlohmann/json.hpp>

#if defined(AC_HAVE_FFMPEG)
#include "export/encoder.h"
#endif
#if defined(_WIN32) && defined(AC_HAVE_FFMPEG)
#include "export/exporter.h"
#endif

using ac::api::guard;
using ac::api::set_error;

namespace {

#if defined(AC_HAVE_FFMPEG)
ac_result parse(const char* fn, const char* settings_json, ac::exporter::Settings* s) {
  std::string reason;
  const ac_result rc = ac::exporter::parse_settings(settings_json, ac::exporter::encoder_availability(), s, &reason);
  if (rc != AC_OK) return set_error(rc, "%s", reason.c_str());  // message = machine-readable reason (sec. 7.2)
  (void)fn;
  return AC_OK;
}
#endif

}  // namespace

extern "C" {

AC_API ac_result ac_export_estimate(ac_project* project, const char* settings_json, char** out_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_json != nullptr) *out_json = nullptr;
    if (!ac::api::is_live_project(project) || out_json == nullptr) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_export_estimate: invalid project or out_json");
    }
#if defined(AC_HAVE_FFMPEG)
    ac::exporter::Settings s;
    const ac_result rc = parse("ac_export_estimate", settings_json, &s);
    if (rc != AC_OK) return rc;
    const ac::model::DocumentPtr doc = project->session->snapshot();
    char* out = ac::api::dup_cstring(ac::exporter::estimate_json(s, *doc, ac::exporter::system_encoder_name(s.codec)));
    if (out == nullptr) return set_error(AC_ERR_NO_MEMORY, "ac_export_estimate: out of memory");
    *out_json = out;
    return AC_OK;
#else
    (void)settings_json;
    return set_error(AC_ERR_NOT_IMPLEMENTED, "ac_export_estimate: engine built without FFmpeg");
#endif
  });
}

AC_API ac_result ac_export_start(ac_project* project, const char* settings_json, const char* output_path,
                                 ac_task_id* out_task) {
  return guard(__func__, [&]() -> ac_result {
    if (out_task != nullptr) *out_task = 0;
    if (!ac::api::is_live_project(project) || out_task == nullptr || output_path == nullptr || *output_path == '\0') {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_export_start: invalid project, output_path or out_task");
    }
#if defined(_WIN32) && defined(AC_HAVE_FFMPEG)
    ac::exporter::ExportJob job;
    ac_result rc = parse("ac_export_start", settings_json, &job.settings);
    if (rc != AC_OK) return rc;
    job.doc = project->session->snapshot();
    job.fonts = project->engine->fonts;
    // "document": project JSON read earlier (get_json "project"): a batch
    // exports what the project was when it started (F-074 item 10).
    if (settings_json != nullptr && *settings_json != '\0') {
      const nlohmann::json j = nlohmann::json::parse(settings_json, nullptr, false);
      if (j.is_object() && j.contains("document") && !j["document"].is_null()) {
        try {
          job.doc = std::make_shared<const ac::model::Document>(ac::model::document_from_json(j["document"]));
        } catch (const std::exception& e) {
          return set_error(AC_ERR_INVALID_ARGUMENT, "bad_settings: document: %s", e.what());
        }
      }
    }
    if (job.settings.range_start_fl >= job.doc->duration_fl() && job.doc->duration_fl() > 0) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_settings: rangeFl is after the end of the timeline");
    }
    if (job.doc->duration_fl() <= 0) return set_error(AC_ERR_INVALID_STATE, "ac_export_start: the timeline is empty");
    // Resolve media now: the task never touches the project (it may be closed meanwhile).
    for (const auto& m : job.doc->media) {
      const ac::api::ProjectRuntime::MediaStatus st = project->runtime->resolve(m->locator);
      job.paths[m->id] = st.status == "online" ? st.resolved_path : std::string();
    }
    job.output_path = output_path;
    ac_engine* engine = project->engine;
    bool expected = false;
    if (!engine->export_busy.compare_exchange_strong(expected, true)) {
      return set_error(AC_ERR_BUSY, "ac_export_start: another export is running");
    }
    // Released when the task body is destroyed (finished, failed, cancelled or discarded).
    std::shared_ptr<void> busy(nullptr, [engine](void*) { engine->export_busy.store(false); });
    const ac_task_id id = engine->start_task(
        "export", ac::core::TaskPriority::User,
        [engine, busy, job = std::move(job)](ac::core::TaskContext& ctx, ac::api::ProgressReporter& progress) {
          return ac::exporter::run_export(job, ctx, progress, [&](const ac::exporter::FallbackInfo& f) {
            ac::api::OwnedEvent ev;
            ev.type = AC_EVENT_EXPORT_ENCODER_FALLBACK;
            ev.task_id = ctx.id();
            ev.error = AC_ERR_ENCODER;
            ev.json = nlohmann::json{{"itemId", nullptr},     {"requested", f.requested}, {"failed", f.failed},
                                     {"used", f.used},         {"stage", f.stage},         {"reasonCode", f.reason},
                                     {"restartedFromFl", 0},   {"message", f.message}}
                          .dump();
            engine->events.push(std::move(ev));
          });
        });
    if (id == 0) return set_error(AC_ERR_INVALID_STATE, "ac_export_start: engine is shutting down");
    *out_task = id;
    return AC_OK;
#else
    (void)settings_json;
    return set_error(AC_ERR_NOT_IMPLEMENTED,
                     "ac_export_start: export is implemented on Windows (D3D11 + FFmpeg) only so far (BE-8)");
#endif
  });
}

}  // extern "C"
