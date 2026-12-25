// Pictures over the main video (F-031), opacity and frame of picture clips.
//
// Clip::extra["opacity"] = 0 .. 1 (missing = 1), every picture clip.
// Clip::extra["frame"] = {"radius","border" (canvas pixels),"borderColor"},
// clips of an overlay track without a layout of regions (F-064 has its own).
//
// The layers of an overlay clip are the overlay clips that share time with it,
// itself included, counted from the bottom.
#pragma once

#include "model/editor.h"

namespace ac::model {

inline constexpr double kOverlayScale = 0.35;
inline constexpr double kOverlayMargin = 40;  // canvas pixels

double opacity_of(const Clip& c);

struct ClipFrame {
  double radius = 0;
  double border = 0;
  std::string border_color = "#FFFFFF";
};
ClipFrame frame_of(const Clip& c);

// clip.set_opacity {clipIds, opacity} -> {count, skipped}
void cmd_set_opacity(Editor& ed, const Json& cmd, Json& result);
// clip.set_frame {clipIds, radius?, border?, borderColor?} -> {count, skipped}
void cmd_set_frame(Editor& ed, const Json& cmd, Json& result);
// overlay.add {mediaId, atFl, trackId?, durationFl?} -> {clipId, trackId, startFl}
void cmd_overlay_add(Editor& ed, const Json& cmd, Json& result);
// overlay.place {clipIds, anchor} -> {count, skipped}
void cmd_overlay_place(Editor& ed, const Json& cmd, Json& result);
// overlay.reorder {clipId, to} -> {clipId, trackId, layer, layers}
void cmd_overlay_reorder(Editor& ed, const Json& cmd, Json& result);
// overlay.cover {clipId} -> {clipId, trackId, durationFl}
void cmd_overlay_cover(Editor& ed, const Json& cmd, Json& result);

}  // namespace ac::model
