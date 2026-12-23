// Deterministic CPU vector rasterisation for the text layer (BE-TEXT).
//
// Glyph outlines and brush-band polygons are flattened to line segments and
// filled with an exact-area coverage accumulator (non-zero winding, union of
// overlapping contours). The outer stroke is a distance field around the
// segments (round joins/caps by construction). Everything is plain float
// arithmetic in a fixed order, so the same input gives the same pixels.
#pragma once

#include <cstdint>
#include <vector>

namespace ac::text {

struct Pt {
  float x = 0, y = 0;
};

// Closed polygons (the last point connects back to the first).
struct PathSet {
  std::vector<std::vector<Pt>> contours;

  void move_to(float x, float y);
  void line_to(float x, float y);
  void quad_to(float cx, float cy, float x, float y);
  void cubic_to(float c1x, float c1y, float c2x, float c2y, float x, float y);
  void close();
  void translate(float dx, float dy);
  void append(const PathSet& o);
  bool empty() const;
  // Bounding box of all points; false when empty.
  bool bounds(float* x0, float* y0, float* x1, float* y1) const;

 private:
  Pt cur_{};
  bool open_ = false;
};

// Single-channel float image, row-major.
struct Mask {
  int32_t w = 0, h = 0;
  std::vector<float> a;
  Mask() = default;
  Mask(int32_t width, int32_t height) : w(width), h(height), a(static_cast<size_t>(width) * height, 0.0f) {}
  float at(int32_t x, int32_t y) const {
    return (x < 0 || y < 0 || x >= w || y >= h) ? 0.0f : a[static_cast<size_t>(y) * w + x];
  }
};

// Fills `paths` (coordinates in mask pixels; pixel (x, y) covers [x, x+1) x
// [y, y+1)) into a coverage mask: min(1, |winding area|). Geometry outside the
// mask is clipped.
Mask fill_paths(const PathSet& paths, int32_t w, int32_t h);

// Outer stroke mask: max(fill, clamp(radius + 0.5 - distance to the outline)).
// `fill` must be the fill mask of the same paths.
Mask stroke_outer(const PathSet& paths, const Mask& fill, float radius);

}  // namespace ac::text
