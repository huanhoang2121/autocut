// Recorder handles as seen by the project API (api_audio.cpp).
#pragma once

#include <set>
#include <string>

#include <nlohmann/json.hpp>

#include "audio/recorder.h"
#include "autocut_engine.h"

namespace ac::api {

// Project close / engine destroy: closes the microphones of the recorders bound
// to `project`; a running recording is completed and kept in the project.
void detach_recorders_of(ac_project* project);

// get_json "recordings": recordings no clip was made from yet.
nlohmann::json pending_recordings(ac_project* project);
// "recording" for voice.add; null when there is none (or it is still running).
nlohmann::json recording_for_command(ac_project* project, const std::string& recording_id);
// Copies the recordings used by the document that lie in another project into
// this one. Returns how many could not be copied.
size_t adopt_recordings(ac_project* project);

// Tests: the recorder behind a handle.
ac::audio::Recorder* recorder_of(ac_recorder* recorder);

}  // namespace ac::api
