// Clip speed (F-009) and audio fades (F-021).
//
// The timeline length of a clip is its source length / speed and always a whole
// number of frames, so clip.set_speed moves the end of the source by at most
// half a timeline frame. Clip::extra["speedSrc"] = {"set","full"} remembers the
// end it had before (valid while srcOutFl == "set"): changing the speed again
// starts from there, and going back to 1x gives the original clip.
#pragma once

#include "model/editor.h"

namespace ac::model {

inline constexpr int64_t kSpeedDen = 1000;  // speeds are kept to 0.001x
inline constexpr int64_t kEdgeSlackFl = 16;  // rounding of slow clips, far under one sample

// clip.set_speed {clipIds, num, den, keepPitch?} -> {count, skipped, limited?}
void cmd_set_speed(Editor& ed, const Json& cmd, Json& result);
// clip.fit_duration {clipId, durationFl} -> {num, den, durationFl, limited?}
void cmd_fit_duration(Editor& ed, const Json& cmd, Json& result);
// clip.set_fade {clipIds, inFl?, outFl?} -> {count, skipped, limited?}
void cmd_set_fade(Editor& ed, const Json& cmd, Json& result);

}  // namespace ac::model
