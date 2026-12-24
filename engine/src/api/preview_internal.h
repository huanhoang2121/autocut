// Internal hooks of the preview implementation (api_preview.cpp).
#pragma once

#include <cstdint>

#include "autocut_engine.h"

namespace ac::api {

// Project close / engine destroy: stops the previews bound to `project` (they
// stay valid handles but render nothing; calls return AC_ERR_INVALID_STATE).
void detach_previews_of(ac_project* project);

// Tests/diagnostics: force software decoding for clips opened from now on.
void preview_force_software_decode(ac_preview* preview, bool force);

// Adapter name of the preview's D3D11 device ("" before set_output).
const char* preview_adapter_name(ac_preview* preview);

}  // namespace ac::api

namespace ac::api {

// Document changed (session listener): previews of `project` re-render the
// current frame without a seek from the host (BE-7).
void previews_on_project_changed(ac_project* project);

// Tests/CI: previews created from now on open miniaudio's null device (real-time
// pacing, no sound) instead of the system output when enable_audio = 1.
void preview_use_null_audio_device(bool use_null);

// Tests: name of the audio backend in use ("" = wall clock, no audio device).
const char* preview_audio_backend(ac_preview* preview);
// Tests/diagnostics: audio device counters (frames): played since the last
// clock anchor, device latency, and frames that found the queue empty.
void preview_audio_counters(ac_preview* preview, int64_t* played, int64_t* latency, int64_t* underrun);

// Voice recording (F-020): plays from `at` at normal speed, silent unless
// play_project, and never starts over at the end of the timeline. AC_OK, or an
// error with the thread's last error set.
ac_result preview_begin_recording(ac_preview* preview, ac_project* project, int64_t at, bool play_project);
// Steady-clock time (ns) at which `at` is heard and shown. False = playback has
// not started yet. A preview that was destroyed or stopped early reports now.
bool preview_recording_origin(ac_preview* preview, int64_t* origin_ns);
// Pauses, and gives back the sound and the playback rate.
void preview_end_recording(ac_preview* preview);

}  // namespace ac::api
