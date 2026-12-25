// Pure, backend-independent compositing math (BE-6, F-003/F-013):
// which clips are visible at a timeline time, and where each one lands on the
// canvas (fit/fill, scale, position, rotation, flip, crop, stream rotation).
#pragma once

#include <array>
#include <cstdint>
#include <string>
#include <vector>

#include "model/region_layout.h"
#include "model/types.h"

namespace ac::render {

struct Vec2 {
  double x = 0, y = 0;
};

// One textured quad. Corners in canvas pixels (y down), order TL, TR, BL, BR
// (triangle strip); uv = texture coordinates of the decoded (unrotated) frame.
struct Quad {
  std::array<Vec2, 4> pos;
  std::array<Vec2, 4> uv;
};

// tex_w/tex_h: decoded frame size (after SAR correction), stream_rotation:
// clockwise degrees to display it (probe video.rotation).
Quad layout_quad(const model::Transform& t, int32_t canvas_w, int32_t canvas_h, double tex_w, double tex_h,
                 int stream_rotation);

// Rounded corners and border of a quad, in canvas pixels. half_w 0 = plain quad.
struct QuadShape {
  double half_w = 0, half_h = 0;
  double radius = 0;
  double border = 0;  // inside the edge
  std::array<float, 4> border_color{1, 1, 1, 1};
  bool solid_border = false;  // also over see-through parts of the picture (F-031)
};

// Corners and border of a whole picture (F-031): canvas pixels, whatever the
// size, crop or angle of the clip.
QuadShape frame_shape(const Quad& q, double radius, double border, const std::string& color);

// Where one region of a clip lands on the canvas (F-064).
Quad region_quad(const model::RegionLayer& r, int32_t canvas_w, int32_t canvas_h, double tex_w, double tex_h,
                 int stream_rotation, QuadShape* shape);

// Background blur (F-004 item 5): the whole source frame covering the canvas,
// centred, flipped and turned by the nearest multiple of 90 degrees.
Quad cover_quad(bool flip_h, bool flip_v, double rotation_deg, int32_t canvas_w, int32_t canvas_h, double tex_w,
                double tex_h, int stream_rotation);

struct Layer {
  const model::Clip* clip = nullptr;
  const model::MediaRef* media = nullptr;
  int64_t source_fl = 0;  // time in the media (0 for images)
  int track_index = 0;
};

// t inside the timeline: past the end = its last frame ("seek to end").
int64_t clamp_time(const model::Document& doc, int64_t t);

// Visual layers at timeline time t, bottom to top: main track first, then the
// overlay tracks in document order. Hidden tracks, text/subtitle tracks (drawn
// separately by TimelineRenderer, BE-TEXT) and clips without media are skipped. t is clamped to the last
// frame of the timeline so "seek to end" shows the final frame.
std::vector<Layer> layers_at(const model::Document& doc, int64_t t);

// Source time of a video clip at timeline time t (speed applied, clamped into
// [src_in, src_out)).
int64_t source_time(const model::Clip& c, int64_t t);

// "#RRGGBBAA" / "#RRGGBB" -> rgba 0..1; black on parse failure.
std::array<float, 4> parse_rgba(const std::string& s);

}  // namespace ac::render
