#include "gfx/layer.h"

#if defined(AC_HAVE_GPU)

#include <algorithm>
#include <cmath>

namespace ac::gfx {

namespace {

constexpr size_t kGroup = 0;      // surface of begin_group()
constexpr size_t kFirstBlur = 1;  // and of the blur steps

}  // namespace

std::array<float, 12> yuv_matrix(const AVFrame* f) {
  const bool jpeg_fmt = f->format == AV_PIX_FMT_YUVJ420P;
  const bool full = f->color_range == AVCOL_RANGE_JPEG || jpeg_fmt;
  bool bt709 = f->colorspace == AVCOL_SPC_BT709;
  if (f->colorspace == AVCOL_SPC_UNSPECIFIED) bt709 = f->height >= 720;
  // Coefficients: R = Y + a*V, G = Y - b*U - c*V, B = Y + e*U.
  const double kr = bt709 ? 0.2126 : 0.299;
  const double kb = bt709 ? 0.0722 : 0.114;
  const double kg = 1.0 - kr - kb;
  double a = 2.0 * (1.0 - kr);
  double e = 2.0 * (1.0 - kb);
  double b = e * kb / kg;
  double c = a * kr / kg;
  double ys = 1.0, yo = 0.0, cs = 1.0;
  if (!full) {
    ys = 255.0 / 219.0;
    yo = -16.0 / 255.0 * ys;
    cs = 255.0 / 224.0;
  }
  a *= cs;
  b *= cs;
  c *= cs;
  e *= cs;
  // rgb = row . (y, u, v, 1), with u, v centred at 0.5.
  return {static_cast<float>(ys), 0.0f, static_cast<float>(a), static_cast<float>(yo - 0.5 * a),
          static_cast<float>(ys), static_cast<float>(-b), static_cast<float>(-c), static_cast<float>(yo + 0.5 * (b + c)),
          static_cast<float>(ys), static_cast<float>(e), 0.0f, static_cast<float>(yo - 0.5 * e)};
}

FrameTexture describe_frame(const AVFrame* f) {
  FrameTexture t;
  double sar = 1.0;
  if (f->sample_aspect_ratio.num > 0 && f->sample_aspect_ratio.den > 0) sar = av_q2d(f->sample_aspect_ratio);
  t.width = f->width * sar;
  t.height = f->height;
  t.yuv_to_rgb = yuv_matrix(f);
  return t;
}

void Painter::set_canvas(int32_t w, int32_t h, int32_t pixel_w, int32_t pixel_h) {
  cw_ = std::max(1, w);
  ch_ = std::max(1, h);
  pixel_w_ = pixel_w;
  pixel_h_ = pixel_h;
}

ac::render::Quad Painter::whole_canvas() const {
  const auto w = static_cast<double>(cw_), h = static_cast<double>(ch_);
  ac::render::Quad q;
  q.pos = {ac::render::Vec2{0, 0}, {w, 0}, {0, h}, {w, h}};
  q.uv = {ac::render::Vec2{0, 0}, {1, 0}, {0, 1}, {1, 1}};
  return q;
}

void Painter::fill(const std::array<float, 4>& c) {
  FrameTexture solid;
  solid.mode = 3;
  solid.yuv_to_rgb = {c[0], c[1], c[2], c[3], 0, 0, 0, 0, 0, 0, 0, 0};
  draw(solid, whole_canvas());
}

bool Painter::begin_group() {
  if (bind_surface(kGroup, pixel_w_, pixel_h_, 0)) return true;
  bind_canvas();
  return false;
}

void Painter::end_group(float opacity) {
  bind_canvas();
  FrameTexture t;
  t.mode = 6;
  t.plane[0] = surface_plane(kGroup);
  draw(t, whole_canvas(), opacity);
}

void Painter::draw_blurred(const FrameTexture& tex, const ac::render::Quad& quad, double sigma) {
  if (sigma <= 0) {
    draw(tex, quad);
    return;
  }
  // Shrink until the blur is 2.5 .. 8 pixels wide, by halves (no flicker from
  // skipped pixels), blur there and let the sampler enlarge it.
  int shrink = sigma >= 5 ? 2 : 1;
  size_t level = 0;
  const auto size = [&](int32_t side) { return std::max(1, (side + shrink - 1) / shrink); };
  const ac::render::Quad whole = whole_canvas();
  const auto view = [&](size_t index, int32_t mode) {
    FrameTexture t;
    t.mode = mode;
    t.plane[0] = surface_plane(kFirstBlur + index);
    return t;
  };
  bool ok = bind_surface(kFirstBlur, size(cw_), size(ch_), 1);
  if (ok) draw(tex, quad);
  while (ok && sigma / shrink > 8) {
    shrink *= 2;
    ok = bind_surface(kFirstBlur + ++level, size(cw_), size(ch_), 1);
    if (ok) draw(view(level - 1, 2), whole);
  }
  const int32_t w = size(cw_), h = size(ch_);
  // Shrinking and enlarging blur a little too: about shrink^2 / 4.
  const double rest = std::sqrt(std::max(0.25, sigma * sigma - (shrink > 1 ? shrink * shrink / 4.0 : 0.0)));
  const BlurPass across{1.0f / static_cast<float>(w), 0, rest * w / cw_};
  const BlurPass down{0, 1.0f / static_cast<float>(h), rest * h / ch_};
  ok = ok && bind_surface(kFirstBlur + level + 1, w, h, 1);
  if (ok) draw_layer(view(level, 4), whole, 1.0f, nullptr, &across);
  ok = ok && bind_surface(kFirstBlur + level, w, h, 1);
  if (ok) draw_layer(view(level + 1, 4), whole, 1.0f, nullptr, &down);
  bind_canvas();
  if (ok) draw(view(level, 2), whole);
}

void Painter::draw(const FrameTexture& tex, const ac::render::Quad& q, float opacity,
                      const ac::render::QuadShape* shape) {
  draw_layer(tex, q, opacity, shape, nullptr);
}

void Painter::draw_layer(const FrameTexture& tex, const ac::render::Quad& q, float opacity,
                            const ac::render::QuadShape* shape, const BlurPass* blur) {
  LayerConstants k{};
  for (int i = 0; i < 4; ++i) {
    k.pos[i][0] = static_cast<float>(q.pos[i].x / cw_ * 2.0 - 1.0);
    k.pos[i][1] = static_cast<float>(1.0 - q.pos[i].y / ch_ * 2.0);
    k.uv[i][0] = static_cast<float>(q.uv[i].x);
    k.uv[i][1] = static_cast<float>(q.uv[i].y);
  }
  for (int r = 0; r < 3; ++r) {
    for (int c = 0; c < 4; ++c) k.m[r][c] = tex.yuv_to_rgb[static_cast<size_t>(r * 4 + c)];
  }
  k.mode = tex.mode;
  k.opacity = opacity;
  if (shape != nullptr && shape->half_w > 0) {
    k.shape[0] = static_cast<float>(shape->half_w);
    k.shape[1] = static_cast<float>(shape->half_h);
    k.shape[2] = static_cast<float>(shape->radius);
    k.shape[3] = static_cast<float>(shape->border);
    k.frame = shape->solid_border ? 1.0f : 0.0f;
    std::copy(shape->border_color.begin(), shape->border_color.end(), k.border);
    for (int i = 0; i < 4; ++i) {  // TL, TR, BL, BR
      k.uv[i][2] = (i & 1) != 0 ? k.shape[0] : -k.shape[0];
      k.uv[i][3] = (i & 2) != 0 ? k.shape[1] : -k.shape[1];
    }
  }
  if (blur != nullptr) {
    const int radius = std::min(31, static_cast<int>(std::ceil(3 * blur->sigma)));
    k.blur[0] = blur->dx;
    k.blur[1] = blur->dy;
    k.blur[2] = static_cast<float>(radius);
    double sum = 0;
    const auto g = [&](int i) { return std::exp(-0.5 * i * i / (blur->sigma * blur->sigma)); };
    for (int i = -radius; i <= radius; ++i) sum += g(i);
    for (int i = 0; i <= radius; ++i) k.weight[i] = static_cast<float>(g(i) / sum);
  }
  submit(k, tex);
}

}  // namespace ac::gfx

#endif
