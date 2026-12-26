// Volume of music by scene (F-071, m3-music-auto-volume.md sections 4 and 5).
//
// The level reaches that of a quieter scene exactly when the scene starts, 1 s
// after it began to fall; it starts to rise at the first cut within 1 s after a
// quiet scene, else at once, and takes 1 s. Nothing goes to zero here: the ends
// of a music clip have fades (F-021).
#pragma once

#include <cstdint>
#include <map>
#include <string>
#include <vector>

#include "model/editor.h"
#include "model/scenes.h"
#include "model/types.h"

namespace ac::model {

inline constexpr int64_t kLevelRampFl = core::kFlicksPerSecond;
inline constexpr int64_t kCutSearchFl = core::kFlicksPerSecond;
inline constexpr int64_t kMinSceneFl = core::kFlicksPerSecond / 100;  // shorter: part of the scene before
inline constexpr int64_t kUserPointRoomFl = core::kFlicksPerSecond / 10;
inline constexpr double kMinSpeechLevel = 0.1;

struct LevelSpan {
  int64_t start_fl = 0, end_fl = 0;
  double level = 1.0;
};
struct LevelPoint {
  int64_t at_fl = 0;
  double gain = 1.0;
};
// Points for the timeline part [start, end), all inside it, ascending; at least
// one. `spans` are the scenes in order; the first and last level hold outside.
std::vector<LevelPoint> level_points(const std::vector<LevelSpan>& spans, const std::vector<int64_t>& cuts, int64_t start_fl,
                                     int64_t end_fl);

std::map<std::string, double> default_levels(SceneMode mode);

// music.auto_volume.apply {clipIds?, mode, signature, scenes, cutsFl, levels?,
// resetVolume?, userPoints?} -> {count, points, keptUserPoints, clamped, skipped}
void cmd_auto_volume_apply(Editor& ed, const Json& cmd, Json& result);

// {"clips":[{"clipId","enabled","points","userPoints","mode","levels","stale"}]}
Json music_volume_view(const Document& doc);

// After project.import_range from `src`: music whose points were up to date
// there is up to date in the new project as well.
void carry_auto_volume(const Document& src, Editor& ed);

}  // namespace ac::model
