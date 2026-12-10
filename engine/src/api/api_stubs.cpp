// C API functions declared in autocut_engine.h that are not implemented yet.
// Every one exists (no missing symbol for ffigen / the dynamic loader), clears
// its out-parameters and returns AC_ERR_NOT_IMPLEMENTED with a message naming
// the M1 work item that will implement it.
#include <cstring>

#include "api/api_util.h"
#include "api/engine_impl.h"
#include "autocut_engine.h"

using ac::api::guard;
using ac::api::set_error;

namespace {

template <class T>
void clear_out(T** p) {
  if (p != nullptr) *p = nullptr;
}
void clear_out(ac_task_id* p) {
  if (p != nullptr) *p = 0;
}

ac_result not_implemented(const char* fn, const char* work_item) {
  return set_error(AC_ERR_NOT_IMPLEMENTED, "%s: not implemented yet (%s)", fn, work_item);
}

// For functions taking the engine handle: a bad handle is reported first.
ac_result engine_not_implemented(ac_engine* engine, const char* fn, const char* work_item) {
  if (!ac::api::is_live_engine(engine)) {
    return set_error(AC_ERR_INVALID_ARGUMENT, "%s: invalid engine handle", fn);
  }
  return not_implemented(fn, work_item);
}

constexpr const char* kExport = "M1 export";
constexpr const char* kJobs = "export jobs (ADR-011)";
constexpr const char* kPackage = "BE-11 project package (F-073)";
constexpr const char* kSketch = "M2/M3 sketch";

}  // namespace

#define AC_STUB(fn, item, ...)                    \
  return guard(fn, [&]() -> ac_result {           \
    __VA_ARGS__;                                  \
    return not_implemented(fn, item);             \
  })
#define AC_ENGINE_STUB(fn, item, ...)                    \
  return guard(fn, [&]() -> ac_result {                  \
    __VA_ARGS__;                                         \
    return engine_not_implemented(engine, fn, item);     \
  })

extern "C" {

// --- Media probe, thumbnails --------------------------------------------------

// --- Project lifecycle --------------------------------------------------------
// --- Project editing ----------------------------------------------------------
// --- Preview ------------------------------------------------------------------

// --- Export -------------------------------------------------------------------
AC_API ac_result ac_export_estimate(ac_project* /*project*/, const char* /*settings_json*/, char** out_json) {
  AC_STUB("ac_export_estimate", kExport, clear_out(out_json));
}

AC_API ac_result ac_export_start(ac_project* /*project*/, const char* /*settings_json*/,
                                 const char* /*output_path*/, ac_task_id* out_task) {
  AC_STUB("ac_export_start", kExport, clear_out(out_task));
}

// --- Export jobs --------------------------------------------------------------
AC_API ac_result ac_export_job_submit(ac_project* /*project*/, const char* /*job_json*/, char** out_job_id) {
  AC_STUB("ac_export_job_submit", kJobs, clear_out(out_job_id));
}

AC_API ac_result ac_export_job_list(ac_engine* engine, char** out_json) {
  AC_ENGINE_STUB("ac_export_job_list", kJobs, clear_out(out_json));
}

AC_API ac_result ac_export_job_get(ac_engine* engine, const char* /*job_id*/, char** out_json) {
  AC_ENGINE_STUB("ac_export_job_get", kJobs, clear_out(out_json));
}

AC_API ac_result ac_export_job_pause(ac_engine* engine, const char* /*job_id*/, int32_t /*reason_system*/) {
  AC_ENGINE_STUB("ac_export_job_pause", kJobs, (void)0);
}

AC_API ac_result ac_export_job_resume(ac_engine* engine, const char* /*job_id*/) {
  AC_ENGINE_STUB("ac_export_job_resume", kJobs, (void)0);
}

AC_API ac_result ac_export_job_cancel(ac_engine* engine, const char* /*job_id*/) {
  AC_ENGINE_STUB("ac_export_job_cancel", kJobs, (void)0);
}

AC_API ac_result ac_export_job_cancel_item(ac_engine* engine, const char* /*job_id*/, const char* /*item_id*/) {
  AC_ENGINE_STUB("ac_export_job_cancel_item", kJobs, (void)0);
}

AC_API ac_result ac_export_job_remove(ac_engine* engine, const char* /*job_id*/) {
  AC_ENGINE_STUB("ac_export_job_remove", kJobs, (void)0);
}

AC_API ac_result ac_export_job_set_observer(ac_engine* engine, ac_job_observer_fn /*fn*/, void* /*user_data*/) {
  AC_ENGINE_STUB("ac_export_job_set_observer", kJobs, (void)0);
}

// --- M2/M3 sketches -----------------------------------------------------------
AC_API ac_result ac_audio_find_word_bounds_start(ac_project* /*project*/, const char* /*clip_id*/,
                                                 int64_t /*timeline_time*/, const char* /*params_json*/,
                                                 ac_task_id* out_task) {
  AC_STUB("ac_audio_find_word_bounds_start", kSketch, clear_out(out_task));
}

AC_API ac_result ac_preview_play_range(ac_preview* /*preview*/, int64_t /*start*/, int64_t /*end*/,
                                       int32_t /*bypass*/) {
  AC_STUB("ac_preview_play_range", kSketch, (void)0);
}

AC_API ac_result ac_sound_import(ac_engine* engine, const char* /*locator*/, const char* /*name*/,
                                 char** out_json) {
  AC_ENGINE_STUB("ac_sound_import", kSketch, clear_out(out_json));
}

AC_API ac_result ac_model_verify(ac_engine* engine, const char* /*model_locator*/, const char* /*manifest_json*/,
                                 char** out_json) {
  AC_ENGINE_STUB("ac_model_verify", kSketch, clear_out(out_json));
}

AC_API ac_result ac_separation_start(ac_project* /*project*/, const char* /*scope_json*/, ac_task_id* out_task) {
  AC_STUB("ac_separation_start", kSketch, clear_out(out_task));
}

AC_API ac_result ac_asr_start(ac_project* /*project*/, const char* /*scope_json*/, ac_task_id* out_task) {
  AC_STUB("ac_asr_start", kSketch, clear_out(out_task));
}

AC_API ac_result ac_profanity_match(ac_engine* engine, const char* /*transcript_json*/,
                                    const char* /*wordlist_json*/, char** out_matches_json) {
  AC_ENGINE_STUB("ac_profanity_match", kSketch, clear_out(out_matches_json));
}

AC_API ac_result ac_media_remux_start(ac_engine* engine, const char* /*inputs_json*/,
                                      const char* /*output_path*/, ac_task_id* out_task) {
  AC_ENGINE_STUB("ac_media_remux_start", kSketch, clear_out(out_task));
}

AC_API ac_result ac_media_transcode_start(ac_engine* engine, const char* /*input_locator*/,
                                          const char* /*settings_json*/, const char* /*output_path*/,
                                          ac_task_id* out_task) {
  AC_ENGINE_STUB("ac_media_transcode_start", kSketch, clear_out(out_task));
}

// --- Project package .acpkg ---------------------------------------------------
AC_API ac_result ac_package_export_estimate_start(ac_engine* engine, const char* /*project_dir*/,
                                                  const char* /*options_json*/, ac_task_id* out_task) {
  AC_ENGINE_STUB("ac_package_export_estimate_start", kPackage, clear_out(out_task));
}

AC_API ac_result ac_package_export_start(ac_engine* engine, const char* /*project_dir*/,
                                         const char* /*options_json*/, const char* /*output_locator*/,
                                         ac_task_id* out_task) {
  AC_ENGINE_STUB("ac_package_export_start", kPackage, clear_out(out_task));
}

AC_API ac_result ac_package_inspect_start(ac_engine* engine, const char* /*package_locator*/,
                                          const char* /*options_json*/, ac_task_id* out_task) {
  AC_ENGINE_STUB("ac_package_inspect_start", kPackage, clear_out(out_task));
}

AC_API ac_result ac_package_import_start(ac_engine* engine, const char* /*package_locator*/,
                                         const char* /*options_json*/, ac_task_id* out_task) {
  AC_ENGINE_STUB("ac_package_import_start", kPackage, clear_out(out_task));
}

AC_API ac_result ac_package_import_finish(ac_engine* engine, const char* /*staging_id*/, int32_t /*accept*/,
                                          char** out_json) {
  AC_ENGINE_STUB("ac_package_import_finish", kPackage, clear_out(out_json));
}

AC_API ac_result ac_project_query_owned_media(ac_engine* engine, const char* /*project_dir*/, char** out_json) {
  AC_ENGINE_STUB("ac_project_query_owned_media", kPackage, clear_out(out_json));
}

// --- F-071 volume keyframes / scenes -----------------------------------------
AC_API ac_result ac_music_scene_analyze_start(ac_project* /*project*/, const char* /*params_json*/,
                                              ac_task_id* out_task) {
  AC_STUB("ac_music_scene_analyze_start", kSketch, clear_out(out_task));
}

AC_API ac_result ac_clip_sample_volume_keyframes(ac_project* /*project*/, const char* /*clip_id*/,
                                                 int64_t /*t0*/, int64_t /*t1*/, int32_t /*count*/,
                                                 float* /*gains_out*/) {
  AC_STUB("ac_clip_sample_volume_keyframes", kSketch, (void)0);
}

}  // extern "C"
