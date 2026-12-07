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

constexpr const char* kBE2 = "BE-2 media/FFmpeg";
constexpr const char* kBE4 = "BE-4 project persistence";
constexpr const char* kBE5 = "BE-5 thumbnails/waveform";
constexpr const char* kBE6 = "BE-6 preview";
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
AC_API ac_result ac_media_probe_start(ac_engine* engine, const char* /*locator*/, ac_task_id* out_task) {
  AC_ENGINE_STUB("ac_media_probe_start", kBE2, clear_out(out_task));
}

AC_API ac_result ac_thumbnails_start(ac_engine* engine, const ac_thumbnail_request* /*request*/,
                                     ac_task_id* out_task) {
  AC_ENGINE_STUB("ac_thumbnails_start", kBE5, clear_out(out_task));
}

// --- Waveform -----------------------------------------------------------------
AC_API ac_result ac_waveform_open(ac_engine* engine, const char* /*locator*/, ac_waveform** out_waveform) {
  AC_ENGINE_STUB("ac_waveform_open", kBE5, clear_out(out_waveform));
}

AC_API void ac_waveform_close(ac_waveform* /*waveform*/) { ac::api::clear_error(); }

AC_API ac_result ac_waveform_get_info(ac_waveform* /*waveform*/, ac_waveform_info* /*out_info*/) {
  AC_STUB("ac_waveform_get_info", kBE5, (void)0);
}

AC_API ac_result ac_waveform_prioritize(ac_waveform* /*waveform*/, int64_t /*start*/, int64_t /*end*/) {
  AC_STUB("ac_waveform_prioritize", kBE5, (void)0);
}

AC_API ac_result ac_waveform_read(ac_waveform* /*waveform*/, int32_t /*level*/, int64_t /*first_bucket*/,
                                  int32_t /*count*/, uint16_t* /*peaks_out*/, uint8_t* /*ready_out*/) {
  AC_STUB("ac_waveform_read", kBE5, (void)0);
}

// --- Project lifecycle --------------------------------------------------------
AC_API ac_result ac_project_open(ac_engine* engine, const char* /*project_dir*/, ac_project** out_project,
                                 char** out_warnings_json) {
  AC_ENGINE_STUB("ac_project_open", kBE4, clear_out(out_project); clear_out(out_warnings_json));
}

AC_API ac_result ac_project_save_now(ac_project* /*project*/) { AC_STUB("ac_project_save_now", kBE4, (void)0); }

AC_API ac_result ac_project_set_autosave_delay(ac_project* /*project*/, int32_t /*delay_ms*/) {
  AC_STUB("ac_project_set_autosave_delay", kBE4, (void)0);
}

AC_API ac_result ac_project_read_summary(ac_engine* engine, const char* /*project_dir*/, char** out_json) {
  AC_ENGINE_STUB("ac_project_read_summary", kBE4, clear_out(out_json));
}

AC_API ac_result ac_project_duplicate(ac_engine* engine, const char* /*src_dir*/, const char* /*new_dir*/,
                                      const char* /*new_name*/) {
  AC_ENGINE_STUB("ac_project_duplicate", kBE4, (void)0);
}

// --- Project editing ----------------------------------------------------------
// --- Preview ------------------------------------------------------------------
AC_API ac_result ac_preview_create(ac_project* /*project*/, const ac_preview_config* /*config*/,
                                   ac_preview** out_preview) {
  AC_STUB("ac_preview_create", kBE6, clear_out(out_preview));
}

AC_API void ac_preview_destroy(ac_preview* /*preview*/) { ac::api::clear_error(); }

AC_API ac_result ac_preview_set_output(ac_preview* /*preview*/, const ac_output_target* /*target*/) {
  AC_STUB("ac_preview_set_output", kBE6, (void)0);
}

AC_API ac_result ac_preview_set_frame_ready_callback(ac_preview* /*preview*/, ac_frame_ready_fn /*fn*/,
                                                     void* /*user_data*/) {
  AC_STUB("ac_preview_set_frame_ready_callback", kBE6, (void)0);
}

AC_API ac_result ac_preview_acquire_frame(ac_preview* /*preview*/, ac_native_frame* /*out_frame*/) {
  AC_STUB("ac_preview_acquire_frame", kBE6, (void)0);
}

AC_API ac_result ac_preview_release_frame(ac_preview* /*preview*/, uint64_t /*frame_id*/) {
  AC_STUB("ac_preview_release_frame", kBE6, (void)0);
}

AC_API ac_result ac_preview_read_pixels(ac_preview* /*preview*/, uint8_t* /*dst*/, int32_t /*dst_stride*/,
                                        int32_t /*width*/, int32_t /*height*/) {
  AC_STUB("ac_preview_read_pixels", kBE6, (void)0);
}

AC_API ac_result ac_preview_play(ac_preview* /*preview*/) { AC_STUB("ac_preview_play", kBE6, (void)0); }

AC_API ac_result ac_preview_pause(ac_preview* /*preview*/) { AC_STUB("ac_preview_pause", kBE6, (void)0); }

AC_API ac_result ac_preview_seek(ac_preview* /*preview*/, int64_t /*timeline_time*/, int32_t /*seek_mode*/) {
  AC_STUB("ac_preview_seek", kBE6, (void)0);
}

AC_API ac_result ac_preview_step(ac_preview* /*preview*/, int32_t /*frames*/) {
  AC_STUB("ac_preview_step", kBE6, (void)0);
}

AC_API int64_t ac_preview_get_position(ac_preview* /*preview*/) {
  set_error(AC_ERR_NOT_IMPLEMENTED, "ac_preview_get_position: not implemented yet (%s)", kBE6);
  return 0;
}

AC_API int32_t ac_preview_get_state(ac_preview* /*preview*/) {
  set_error(AC_ERR_NOT_IMPLEMENTED, "ac_preview_get_state: not implemented yet (%s)", kBE6);
  return AC_PLAYBACK_STOPPED;
}

AC_API ac_result ac_preview_set_rate(ac_preview* /*preview*/, double /*rate*/) {
  AC_STUB("ac_preview_set_rate", kBE6, (void)0);
}

AC_API ac_result ac_preview_get_stats(ac_preview* /*preview*/, ac_preview_stats* /*out_stats*/) {
  AC_STUB("ac_preview_get_stats", kBE6, (void)0);
}

AC_API ac_result ac_preview_reset_stats(ac_preview* /*preview*/) {
  AC_STUB("ac_preview_reset_stats", kBE6, (void)0);
}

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

AC_API ac_result ac_project_delete(ac_engine* engine, const char* /*project_dir*/,
                                   int32_t /*delete_owned_media*/) {
  AC_ENGINE_STUB("ac_project_delete", kPackage, (void)0);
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
