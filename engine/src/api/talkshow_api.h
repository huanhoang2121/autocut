// Helpers of the talkshow API (F-063) for ac_project_execute.
#pragma once

#include <nlohmann/json.hpp>

#include "autocut_engine.h"

namespace ac::api {

// talkshow.build: puts the captions of every clip into the command, made from
// the stored transcript. Whatever the caller sent as such is removed. False
// when captions are wanted and there is no transcript.
bool add_live_captions(ac_project* project, nlohmann::json* command);
// Adds what the title template says about each title ("title_too_long").
void add_title_flags(ac_project* project, nlohmann::json* result);

}  // namespace ac::api
