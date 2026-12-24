// Region layout (F-064): one clip shown as up to five picture layers, each a
// rectangle of the source placed on the canvas. All layers show the same
// source frame; the sound of the clip is not touched.
//
// Clip::extra["layout"] = {"regions": [{"id","name",
//   "src":{"x","y","w","h"},   fractions of the (rotation-corrected) source
//   "box":{"x","y","w","h"},   fractions of the canvas, may reach outside it
//   "fit":"free"|"fill"|"fit", "radius","border" (canvas pixels),
//   "borderColor":"#RRGGBB", "flipH","hidden"}]}, bottom layer first.
//
// "free": the box follows the shape of the region (the app keeps them equal);
// "fill": the box is a template slot, covered by the middle of the region;
// "fit": the whole region inside the slot. While a clip has a layout its
// transform is not used.
#pragma once

#include <string>
#include <vector>

#include "model/editor.h"

namespace ac::model {

inline constexpr size_t kMaxRegions = 5;       // Q-19
inline constexpr double kMaxCornerRadius = 200.0;
inline constexpr double kMaxBorder = 20.0;

enum class RegionFit { Free, Fill, Fit };

struct RegionLayer {
  Id id;
  std::string name;
  CropRect src;
  CropRect box;
  RegionFit fit = RegionFit::Free;
  double radius = 0;
  double border = 0;
  std::string border_color = "#FFFFFF";
  bool flip_h = false;
  bool hidden = false;
};

// Layers of a clip, bottom first; empty = shown as a whole.
std::vector<RegionLayer> regions_of(const Clip& c);
bool has_layout(const Clip& c);
Json to_json(const RegionLayer& r);

bool is_layout_command(const std::string& cmd);
// layout.set {clipId | clipIds, regions}: replaces the layout, [] removes it.
void apply_layout_command(Editor& ed, const std::string& cmd, const Json& command, Json& result);

// Keeps the shape of "free" layers when the canvas changes size (F-003).
void refit_layouts(Editor& ed, int32_t old_w, int32_t old_h);

}  // namespace ac::model
