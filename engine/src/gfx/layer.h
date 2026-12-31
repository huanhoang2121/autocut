// What the GPU backends share (ADR-003): the shader input of one layer, colour
// maths, and the drawing steps that do not depend on the graphics API.
#pragma once

#if defined(AC_HAVE_GPU)

#include <array>
#include <cstddef>
#include <cstdint>

#include "media/ffmpeg_util.h"
#include "render/layout.h"

namespace ac::gfx {

// Shader input for one decoded frame.
struct FrameTexture {
  int32_t mode = 0;  // 0 = Y,U,V planes; 1 = NV12/P010 (Y, UV); 2 = RGBA; 5 = RGBA, kSoftAlpha
  // Not owned. D3D11: ID3D11ShaderResourceView*, Metal: id<MTLTexture>.
  void* plane[3] = {nullptr, nullptr, nullptr};
  std::array<float, 12> yuv_to_rgb{};  // 3 rows of (y, u, v, 1) weights
  double width = 0;   // frame size with the sample aspect ratio applied
  double height = 0;
  bool hardware = false;
  bool has_alpha = false;  // RGBA picture with see-through pixels
};

// Mode for see-through RGBA that is not drawn 1:1. Colours are weighted by their
// alpha, so whatever colour a transparent pixel hides never shows at the edges,
// and shrinking averages every source pixel.
inline constexpr int32_t kSoftAlpha = 5;

// Rows of the YUV -> RGB matrix for a frame (BT.601/709, limited/full range).
std::array<float, 12> yuv_matrix(const AVFrame* f);

// Frame size and colours; the backend adds mode and planes.
FrameTexture describe_frame(const AVFrame* f);

// Constant block of the layer shader (same layout in HLSL and MSL).
struct LayerConstants {
  float pos[4][4];
  float uv[4][4];
  float m[3][4];
  int32_t mode;
  float opacity;
  float frame;
  float pad;
  float shape[4];
  float border[4];
  float blur[4];
  float weight[32];
};
static_assert(sizeof(LayerConstants) == 368, "matches the shaders");

// Draws layers on a canvas; the backends say how one quad reaches the GPU.
class Painter {
 public:
  virtual ~Painter() = default;

  void draw(const FrameTexture& tex, const ac::render::Quad& quad, float opacity = 1.0f,
            const ac::render::QuadShape* shape = nullptr);
  // Fills the canvas with the quad under a Gaussian blur of `sigma` canvas
  // pixels. Works at a size that depends on the canvas and sigma only, so
  // preview and export look the same.
  void draw_blurred(const FrameTexture& tex, const ac::render::Quad& quad, double sigma);
  // Draws until end_group() go to a transparent layer that then lands on the
  // canvas as one picture. False: no layer (draw directly).
  bool begin_group();
  void end_group(float opacity);

 protected:
  // Canvas size in canvas units, and the pixels it covers in the target.
  void set_canvas(int32_t w, int32_t h, int32_t pixel_w, int32_t pixel_h);
  void fill(const std::array<float, 4>& color);

  // Draws go to the canvas of the target, whose content stays.
  virtual void bind_canvas() = 0;
  // Draws go to the 16-bit float surface `index`, cleared to black. Created
  // on first use and kept.
  virtual bool bind_surface(size_t index, int32_t w, int32_t h, float clear_alpha) = 0;
  virtual void* surface_plane(size_t index) = 0;
  virtual void submit(const LayerConstants& k, const FrameTexture& tex) = 0;

 private:
  struct BlurPass {
    float dx = 0, dy = 0;  // one texel along the pass
    double sigma = 0;      // in texels
  };
  void draw_layer(const FrameTexture& tex, const ac::render::Quad& quad, float opacity,
                  const ac::render::QuadShape* shape, const BlurPass* blur);
  ac::render::Quad whole_canvas() const;

  int32_t cw_ = 1, ch_ = 1;
  int32_t pixel_w_ = 1, pixel_h_ = 1;
};

}  // namespace ac::gfx

#endif
