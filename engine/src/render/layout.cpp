#include "render/layout.h"

#include <algorithm>
#include <cctype>
#include <cmath>
#include <string>

namespace ac::render {

namespace {

constexpr double kPi = 3.14159265358979323846;

// Display-space uv (after the stream rotation) -> texture uv.
Vec2 display_to_texture(Vec2 d, int rotation) {
  switch (rotation) {
    case 90:
      return {d.y, 1.0 - d.x};
    case 180:
      return {1.0 - d.x, 1.0 - d.y};
    case 270:
      return {1.0 - d.y, d.x};
    default:
      return d;
  }
}

}  // namespace

Quad layout_quad(const model::Transform& t, int32_t cw, int32_t ch, double tex_w, double tex_h, int rot) {
  const bool swap = rot == 90 || rot == 270;
  const double sw = std::max(1.0, swap ? tex_h : tex_w);  // displayed source size
  const double sh = std::max(1.0, swap ? tex_w : tex_h);
  const model::CropRect c = t.crop.value_or(model::CropRect{});
  const double vw = sw * c.w;  // visible (cropped) size in source pixels
  const double vh = sh * c.h;
  const double fx = cw / vw;
  const double fy = ch / vh;
  const double base = t.fit == model::FitMode::Fill ? std::max(fx, fy) : std::min(fx, fy);
  const double s = base * t.scale;
  const double hw = vw * s / 2.0;
  const double hh = vh * s / 2.0;
  const Vec2 centre{cw / 2.0 + t.x * cw, ch / 2.0 + t.y * ch};
  const double a = t.rotation_deg * kPi / 180.0;  // clockwise on screen (y down)
  const double ca = std::cos(a);
  const double sa = std::sin(a);
  const Vec2 local[4] = {{-hw, -hh}, {hw, -hh}, {-hw, hh}, {hw, hh}};
  // Display uv of each corner (crop + flips), then into texture space.
  double u0 = c.x, u1 = c.x + c.w, v0 = c.y, v1 = c.y + c.h;
  if (t.flip_h) std::swap(u0, u1);
  if (t.flip_v) std::swap(v0, v1);
  const Vec2 duv[4] = {{u0, v0}, {u1, v0}, {u0, v1}, {u1, v1}};
  Quad q;
  for (int i = 0; i < 4; ++i) {
    q.pos[i] = {centre.x + local[i].x * ca - local[i].y * sa, centre.y + local[i].x * sa + local[i].y * ca};
    q.uv[i] = display_to_texture(duv[i], rot);
  }
  return q;
}

Quad cover_quad(bool flip_h, bool flip_v, double rotation_deg, int32_t cw, int32_t ch, double tex_w, double tex_h,
                int rot) {
  const bool swap = rot == 90 || rot == 270;
  const double sw = std::max(1.0, swap ? tex_h : tex_w);
  const double sh = std::max(1.0, swap ? tex_w : tex_h);
  const long quarters = std::lround(rotation_deg / 90.0);
  model::Transform t;
  t.fit = model::FitMode::Fill;
  t.flip_h = flip_h;
  t.flip_v = flip_v;
  t.rotation_deg = static_cast<double>(quarters * 90);
  if (quarters % 2 != 0) t.scale = std::max(cw / sh, ch / sw) / std::max(cw / sw, ch / sh);
  return layout_quad(t, cw, ch, tex_w, tex_h, rot);
}

Quad region_quad(const model::RegionLayer& r, int32_t cw, int32_t ch, double tex_w, double tex_h, int rot,
                 QuadShape* shape) {
  const bool swap = rot == 90 || rot == 270;
  const double sw = std::max(1.0, swap ? tex_h : tex_w);
  const double sh = std::max(1.0, swap ? tex_w : tex_h);
  model::CropRect s = r.src;
  double w = r.box.w * cw, h = r.box.h * ch;
  const double cx = r.box.x * cw + w / 2, cy = r.box.y * ch + h / 2;
  const double region = (s.w * sw) / (s.h * sh);  // width : height
  const double box = w / h;
  if (r.fit == model::RegionFit::Fit) {
    if (region > box) h = w / region;
    else w = h * region;
  } else if (region > box) {  // cover the box with the middle of the region
    const double keep = s.w * box / region;
    s.x += (s.w - keep) / 2;
    s.w = keep;
  } else {
    const double keep = s.h * region / box;
    s.y += (s.h - keep) / 2;
    s.h = keep;
  }
  Quad q;
  q.pos = {Vec2{cx - w / 2, cy - h / 2}, Vec2{cx + w / 2, cy - h / 2}, Vec2{cx - w / 2, cy + h / 2},
           Vec2{cx + w / 2, cy + h / 2}};
  double u0 = s.x, u1 = s.x + s.w;
  if (r.flip_h) std::swap(u0, u1);
  const Vec2 duv[4] = {{u0, s.y}, {u1, s.y}, {u0, s.y + s.h}, {u1, s.y + s.h}};
  for (int i = 0; i < 4; ++i) q.uv[i] = display_to_texture(duv[i], rot);
  if (shape != nullptr) {
    *shape = QuadShape{};
    if (r.radius > 0 || r.border > 0) {
      shape->half_w = w / 2;
      shape->half_h = h / 2;
      shape->radius = std::min(r.radius, std::min(w, h) / 2);
      shape->border = std::min(r.border, std::min(w, h) / 2);
      shape->border_color = parse_rgba(r.border_color);
    }
  }
  return q;
}

QuadShape frame_shape(const Quad& q, double radius, double border, const std::string& color) {
  QuadShape s;
  if (radius <= 0 && border <= 0) return s;
  const double w = std::hypot(q.pos[1].x - q.pos[0].x, q.pos[1].y - q.pos[0].y);
  const double h = std::hypot(q.pos[2].x - q.pos[0].x, q.pos[2].y - q.pos[0].y);
  const double most = std::min(w, h) / 2;
  s.half_w = w / 2;
  s.half_h = h / 2;
  s.radius = std::min(radius, most);
  s.border = std::min(border, most);
  s.border_color = parse_rgba(color);
  s.solid_border = true;
  return s;
}

int64_t source_time(const model::Clip& c, int64_t t) {
  const int64_t rel = std::max<int64_t>(0, t - c.start_fl);
  int64_t s = c.src_in_fl + rel * c.speed.num / std::max<int64_t>(1, c.speed.den);
  if (c.src_out_fl > c.src_in_fl) s = std::min(s, c.src_out_fl - 1);
  return s;
}

int64_t clamp_time(const model::Document& doc, int64_t t) {
  int64_t end = 0;
  for (const auto& tr : doc.tracks) end = std::max(end, tr->end_fl());
  if (end > 0 && t >= end) t = end - std::max<int64_t>(1, doc.frame_fl());
  return std::max<int64_t>(0, t);
}

std::vector<Layer> layers_at(const model::Document& doc, int64_t t) {
  std::vector<Layer> out;
  t = clamp_time(doc, t);
  for (size_t ti = 0; ti < doc.tracks.size(); ++ti) {
    const model::Track& tr = *doc.tracks[ti];
    if (tr.hidden || (tr.type != model::TrackType::Main && tr.type != model::TrackType::Overlay)) continue;
    for (const auto& cp : tr.items) {
      const model::Clip& c = *cp;
      if (t < c.start_fl || t >= c.end_fl()) continue;
      if (c.type != model::ClipType::Video && c.type != model::ClipType::Image) continue;
      const model::MediaRef* m = doc.find_media(c.media_id);
      if (m == nullptr) continue;
      Layer l;
      l.clip = &c;
      l.media = m;
      l.source_fl = c.type == model::ClipType::Image ? 0 : source_time(c, t);
      l.track_index = static_cast<int>(ti);
      out.push_back(l);
      break;  // clips on one track do not overlap
    }
  }
  return out;
}

std::array<float, 4> parse_rgba(const std::string& s) {
  std::array<float, 4> c{0, 0, 0, 1};
  if (s.size() != 7 && s.size() != 9) return c;
  if (s[0] != '#') return c;
  for (size_t i = 1; i < s.size(); ++i) {
    if (!std::isxdigit(static_cast<unsigned char>(s[i]))) return c;
  }
  for (size_t i = 1; i < s.size(); i += 2) {
    const int v = std::stoi(s.substr(i, 2), nullptr, 16);
    c[(i - 1) / 2] = static_cast<float>(v) / 255.0f;
  }
  return c;
}

}  // namespace ac::render
