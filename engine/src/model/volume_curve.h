// Volume keyframes of a clip (F-071, m3-music-auto-volume.md section 1).
//
// Points are kept in source time and never depend on what the clip shows of its
// source: points outside the clip still shape the curve, so splits, trims and
// longer clips sound as before. The value holds before the first and after the
// last point. "auto" remembers how music.auto_volume.apply made the points:
// {"mode","levels","signature","span":{"fromFl","toFl","srcFl","num","den"}};
// the span is the part of the timeline it covered, srcFl the source at fromFl.
#pragma once

#include <cstdint>
#include <optional>
#include <vector>

#include "model/editor.h"
#include "model/types.h"

namespace ac::model {

inline constexpr double kMaxPointGain = 2.0;

Json to_json(const VolumeCurve& curve);
// Skips broken points; nothing when none is left.
std::optional<VolumeCurve> curve_from_json(const Json& j);

// Source position of timeline time t, also outside the clip.
int64_t source_position(const Clip& c, int64_t t) noexcept;
int64_t timeline_position(const Clip& c, int64_t src_fl) noexcept;
// The clip has sound of its own.
bool has_sound(const Document& doc, const Clip& c);
bool point_inside(const Clip& c, const VolumePoint& p);

// Values for ascending or slowly moving source positions.
class CurveReader {
 public:
  explicit CurveReader(const std::vector<VolumePoint>& points) : points_(points) {}
  double at(int64_t src_fl) noexcept;

 private:
  const std::vector<VolumePoint>& points_;
  size_t next_ = 0;  // first point after the last position
};
double curve_at(const std::vector<VolumePoint>& points, int64_t src_fl) noexcept;

// Sorts by time, drops the second of two points at one time and renews ids that
// are missing or used twice.
void tidy_points(std::vector<VolumePoint>* points);

void shift_curve(VolumeCurve& curve, int64_t delta_fl);
// After the source of a clip changed (F-018 "change song"): each point stays
// where it was on the timeline.
void keep_curve_on_timeline(const Clip& was, Clip& now);

// For content hashes: the points that are heard in [start, end) of the
// timeline, or null.
Json heard_points(const Clip& c, int64_t start_fl, int64_t end_fl);

// Adds "timelineFl" and "inside" to the points of a clip or track in JSON.
void add_curve_view(const Clip& c, Json* clip_json);
void add_curve_views(const Track& t, Json* track_json);

// clip.volume_kf.add {clipId, timelineFl, gain?, curve?} -> {pointId, timelineFl, gain}
void cmd_volume_kf_add(Editor& ed, const Json& cmd, Json& result);
// clip.volume_kf.update {clipId, pointId, gain?, timelineFl?, curve?} -> same
void cmd_volume_kf_update(Editor& ed, const Json& cmd, Json& result);
// clip.volume_kf.delete {clipId, pointIds} -> {count}
void cmd_volume_kf_delete(Editor& ed, const Json& cmd, Json& result);
// clip.volume_kf.clear {clipIds} -> {count, skipped}
void cmd_volume_kf_clear(Editor& ed, const Json& cmd, Json& result);
// clip.volume_kf.set_enabled {clipIds, enabled} -> {count, skipped}
void cmd_volume_kf_set_enabled(Editor& ed, const Json& cmd, Json& result);

}  // namespace ac::model
