#include "text/raster.h"

#include <algorithm>
#include <cmath>
#include <limits>

namespace ac::text {

namespace {
constexpr float kFlatTolerance = 0.05f;  // max deviation of a flattened curve, px
constexpr int kMaxSubdiv = 64;

int subdivisions(float dev) {
  if (!(dev > 0.0f)) return 1;
  const int n = static_cast<int>(std::ceil(std::sqrt(dev / kFlatTolerance)));
  return std::clamp(n, 1, kMaxSubdiv);
}
}  // namespace

void PathSet::move_to(float x, float y) {
  close();
  contours.emplace_back();
  contours.back().push_back({x, y});
  cur_ = {x, y};
  open_ = true;
}

void PathSet::line_to(float x, float y) {
  if (!open_) move_to(cur_.x, cur_.y);
  contours.back().push_back({x, y});
  cur_ = {x, y};
}

void PathSet::quad_to(float cx, float cy, float x, float y) {
  const Pt p0 = cur_;
  // Max distance between the curve and its chord polygon of n segments is
  // |p0 - 2c + p1| / (8 n^2).
  const float ddx = p0.x - 2 * cx + x, ddy = p0.y - 2 * cy + y;
  const int n = subdivisions(std::sqrt(ddx * ddx + ddy * ddy) / 8.0f);
  for (int i = 1; i <= n; ++i) {
    const float t = static_cast<float>(i) / static_cast<float>(n), u = 1.0f - t;
    line_to(u * u * p0.x + 2 * u * t * cx + t * t * x, u * u * p0.y + 2 * u * t * cy + t * t * y);
  }
}

void PathSet::cubic_to(float c1x, float c1y, float c2x, float c2y, float x, float y) {
  const Pt p0 = cur_;
  const float ax = p0.x - 2 * c1x + c2x, ay = p0.y - 2 * c1y + c2y;
  const float bx = c1x - 2 * c2x + x, by = c1y - 2 * c2y + y;
  const float dd = std::max(std::sqrt(ax * ax + ay * ay), std::sqrt(bx * bx + by * by));
  const int n = subdivisions(dd * 0.75f);
  for (int i = 1; i <= n; ++i) {
    const float t = static_cast<float>(i) / static_cast<float>(n), u = 1.0f - t;
    const float a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t;
    line_to(a * p0.x + b * c1x + c * c2x + d * x, a * p0.y + b * c1y + c * c2y + d * y);
  }
}

void PathSet::close() {
  if (open_ && !contours.empty() && contours.back().size() < 3) contours.pop_back();
  open_ = false;
}

void PathSet::translate(float dx, float dy) {
  for (auto& c : contours)
    for (auto& p : c) {
      p.x += dx;
      p.y += dy;
    }
}

void PathSet::append(const PathSet& o) {
  close();
  for (const auto& c : o.contours)
    if (c.size() >= 3) contours.push_back(c);
}

bool PathSet::empty() const { return contours.empty(); }

bool PathSet::bounds(float* x0, float* y0, float* x1, float* y1) const {
  bool any = false;
  float a = 0, b = 0, c = 0, d = 0;
  for (const auto& con : contours)
    for (const auto& p : con) {
      if (!any) {
        a = c = p.x;
        b = d = p.y;
        any = true;
      }
      a = std::min(a, p.x);
      b = std::min(b, p.y);
      c = std::max(c, p.x);
      d = std::max(d, p.y);
    }
  *x0 = a;
  *y0 = b;
  *x1 = c;
  *y1 = d;
  return any;
}

namespace {

// Signed-area accumulation of one line segment (font-rs style). acc has
// (w + 2) columns per row; x is already clamped to [0, w].
void accumulate_line(std::vector<float>& acc, int32_t w, int32_t h, Pt p0, Pt p1) {
  if (p0.y == p1.y) return;
  float dir = 1.0f;
  if (p0.y > p1.y) {
    std::swap(p0, p1);
    dir = -1.0f;
  }
  const float dxdy = (p1.x - p0.x) / (p1.y - p0.y);
  float x = p0.x;
  const float ystart = std::max(p0.y, 0.0f);
  if (p0.y < 0.0f) x -= p0.y * dxdy;
  const int32_t y0 = static_cast<int32_t>(std::floor(ystart));
  const int32_t y1 = std::min<int32_t>(h, static_cast<int32_t>(std::ceil(p1.y)));
  const size_t stride = static_cast<size_t>(w) + 2;
  for (int32_t y = std::max(0, y0); y < y1; ++y) {
    const size_t row = static_cast<size_t>(y) * stride;
    const float dy = std::min(static_cast<float>(y + 1), p1.y) - std::max(static_cast<float>(y), p0.y);
    if (dy <= 0.0f) continue;
    const float xnext = x + dxdy * dy;
    const float d = dy * dir;
    float xa = std::clamp(std::min(x, xnext), 0.0f, static_cast<float>(w));
    float xb = std::clamp(std::max(x, xnext), 0.0f, static_cast<float>(w));
    const float x0floor = std::floor(xa);
    const int32_t x0i = static_cast<int32_t>(x0floor);
    const float x1ceil = std::ceil(xb);
    const int32_t x1i = static_cast<int32_t>(x1ceil);
    if (x1i <= x0i + 1) {
      const float xmf = 0.5f * (xa + xb) - x0floor;
      acc[row + static_cast<size_t>(x0i)] += d - d * xmf;
      acc[row + static_cast<size_t>(x0i) + 1] += d * xmf;
    } else {
      const float s = 1.0f / (xb - xa);
      const float x0f = xa - x0floor;
      const float a0 = 0.5f * s * (1.0f - x0f) * (1.0f - x0f);
      const float x1f = xb - x1ceil + 1.0f;
      const float am = 0.5f * s * x1f * x1f;
      acc[row + static_cast<size_t>(x0i)] += d * a0;
      if (x1i == x0i + 2) {
        acc[row + static_cast<size_t>(x0i) + 1] += d * (1.0f - a0 - am);
      } else {
        const float a1 = s * (1.5f - x0f);
        acc[row + static_cast<size_t>(x0i) + 1] += d * (a1 - a0);
        for (int32_t xi = x0i + 2; xi < x1i - 1; ++xi) acc[row + static_cast<size_t>(xi)] += d * s;
        const float a2 = a1 + static_cast<float>(x1i - x0i - 3) * s;
        acc[row + static_cast<size_t>(x1i) - 1] += d * (1.0f - a2 - am);
      }
      acc[row + static_cast<size_t>(x1i)] += d * am;
    }
    x = xnext;
  }
}

}  // namespace

Mask fill_paths(const PathSet& paths, int32_t w, int32_t h) {
  Mask m(w, h);
  if (w <= 0 || h <= 0) return m;
  const size_t stride = static_cast<size_t>(w) + 2;
  std::vector<float> acc(stride * static_cast<size_t>(h), 0.0f);
  for (const auto& c : paths.contours) {
    const size_t n = c.size();
    for (size_t i = 0; i < n; ++i) accumulate_line(acc, w, h, c[i], c[(i + 1) % n]);
  }
  for (int32_t y = 0; y < h; ++y) {
    float sum = 0.0f;
    const size_t row = static_cast<size_t>(y) * stride;
    for (int32_t x = 0; x < w; ++x) {
      sum += acc[row + static_cast<size_t>(x)];
      m.a[static_cast<size_t>(y) * w + x] = std::min(1.0f, std::fabs(sum));
    }
  }
  return m;
}

Mask stroke_outer(const PathSet& paths, const Mask& fill, float radius) {
  Mask m = fill;
  if (radius <= 0.0f || m.w <= 0 || m.h <= 0) return m;
  std::vector<float> d2(m.a.size(), std::numeric_limits<float>::max());
  const float reach = radius + 1.0f;
  for (const auto& c : paths.contours) {
    const size_t n = c.size();
    for (size_t i = 0; i < n; ++i) {
      const Pt a = c[i], b = c[(i + 1) % n];
      const int32_t x0 = std::max(0, static_cast<int32_t>(std::floor(std::min(a.x, b.x) - reach)));
      const int32_t x1 = std::min(m.w - 1, static_cast<int32_t>(std::ceil(std::max(a.x, b.x) + reach)));
      const int32_t y0 = std::max(0, static_cast<int32_t>(std::floor(std::min(a.y, b.y) - reach)));
      const int32_t y1 = std::min(m.h - 1, static_cast<int32_t>(std::ceil(std::max(a.y, b.y) + reach)));
      const float ex = b.x - a.x, ey = b.y - a.y;
      const float len2 = ex * ex + ey * ey;
      for (int32_t y = y0; y <= y1; ++y) {
        const float py = static_cast<float>(y) + 0.5f - a.y;
        for (int32_t x = x0; x <= x1; ++x) {
          const float px = static_cast<float>(x) + 0.5f - a.x;
          float t = len2 > 0.0f ? (px * ex + py * ey) / len2 : 0.0f;
          t = std::clamp(t, 0.0f, 1.0f);
          const float qx = px - t * ex, qy = py - t * ey;
          float& cur = d2[static_cast<size_t>(y) * m.w + x];
          cur = std::min(cur, qx * qx + qy * qy);
        }
      }
    }
  }
  for (size_t i = 0; i < m.a.size(); ++i) {
    if (d2[i] == std::numeric_limits<float>::max()) continue;
    const float cov = std::clamp(radius + 0.5f - std::sqrt(d2[i]), 0.0f, 1.0f);
    m.a[i] = std::max(m.a[i], cov);
  }
  return m;
}

}  // namespace ac::text
