// Text motion (F-016): how a text clip comes in and goes out.
//
// Clip::extra["motion"] = {"in": M, "out": M}, a missing side = none.
// M = {"kind": "fade"|"slide"|"zoom"|"type", "dir"? (slide only, the way the
// text travels): "up"|"down"|"left"|"right", "durationFl"}. The lengths stay as
// the user set them; on a shorter clip both shrink together ("activeFl", only
// in what Session::query returns). A kind from a newer version is kept and the
// text stands still.
#pragma once

#include "model/editor.h"

namespace ac::model {

inline constexpr int64_t kMotionStepFl = core::kFlicksPerSecond / 20;  // 0.05 s
inline constexpr int64_t kMinMotionFl = 2 * kMotionStepFl;             // 0.1 s
inline constexpr int64_t kMaxMotionFl = 40 * kMotionStepFl;            // 2.0 s
inline constexpr int64_t kDefaultMotionFl = 6 * kMotionStepFl;         // 0.3 s
inline constexpr int64_t kDefaultTypeFl = 20 * kMotionStepFl;          // 1.0 s
inline constexpr double kSlidePx = 120;  // canvas pixels
inline constexpr double kZoomFrom = 0.8;

enum class MotionKind { None, Fade, Slide, Zoom, Type };  // None: not set or not known
enum class MotionDir { Up, Down, Left, Right };

struct MotionSide {
  MotionKind kind = MotionKind::None;
  MotionDir dir = MotionDir::Up;
  int64_t duration_fl = 0;  // as set
  int64_t active_fl = 0;    // what fits the clip
};
struct Motion {
  MotionSide in, out;
};
Motion motion_of(const Clip& c);

// What the motion does to the finished text block at one moment.
struct MotionState {
  double opacity = 1;
  double dx = 0, dy = 0;  // canvas pixels
  double scale = 1;       // around the centre of the block
  double typed = 1;       // part of the characters that show
  bool moved() const { return dx != 0 || dy != 0 || scale != 1; }
};
MotionState motion_state(const Clip& c, int64_t t);
// Characters shown out of `total`.
int typed_count(double typed, int total);

// Forgets one side ("in" / "out"), or both for nullptr.
void drop_motion(Clip& c, const char* side = nullptr);
// Adds / removes the derived "activeFl" of a clip in JSON form.
void add_active_motion(const Clip& c, Json* clip_json);
void add_active_motions(const Track& t, Json* track_json);
void strip_active_motion(Json* clip_extra);

// text.set_motion {clipIds, in?, out?} -> {count, skipped, limited}
void cmd_set_motion(Editor& ed, const Json& cmd, Json& result);
// text.apply_motion_to_track {fromClipId} -> {count, limited}
void cmd_apply_motion_to_track(Editor& ed, const Json& cmd, Json& result);

}  // namespace ac::model
