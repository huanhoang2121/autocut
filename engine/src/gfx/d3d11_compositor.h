// Windows GPU backend for preview/export (ADR-003 option B, spike S2): a thin
// layer over D3D11 written directly (no sokol_gfx: the spike needs NV12 texture
// arrays from D3D11VA, legacy DXGI shared handles for Flutter and a device on a
// given adapter LUID, which are all native D3D11 concerns).
//
// - D3D11Context: device on Flutter's adapter (LUID), video support for
//   D3D11VA zero-copy decode, WARP fallback when there is no usable GPU.
// - FrameUploader: decoded frame -> shader-ready planes (YUV420P upload,
//   D3D11VA NV12/P010 GPU copy, anything else via swscale to RGBA).
// - Compositor: BGRA8 render targets (optionally shareable), YUV->RGB, alpha
//   blended textured quads, solid fills, GPU completion wait, RGBA readback.
#pragma once

#if defined(_WIN32) && defined(AC_HAVE_FFMPEG)

#include <d3d11.h>
#include <wrl/client.h>

#include <array>
#include <cstdint>
#include <memory>
#include <string>
#include <vector>

#include "media/ffmpeg_util.h"
#include "render/layout.h"

struct SwsContext;

namespace ac::gfx {

using Microsoft::WRL::ComPtr;

class D3D11Context {
 public:
  ~D3D11Context();
  // luid 0 = default adapter. Falls back to WARP (software) when no hardware
  // device can be created.
  static std::unique_ptr<D3D11Context> create(int64_t adapter_luid, std::string* message);

  ID3D11Device* device() const noexcept { return device_.Get(); }
  ID3D11DeviceContext* context() const noexcept { return context_.Get(); }
  // FFmpeg D3D11VA device wrapping this device (null without video support).
  AVBufferRef* ffmpeg_device() const noexcept { return ff_device_.get(); }
  const std::string& adapter_name() const noexcept { return adapter_name_; }
  int64_t adapter_luid() const noexcept { return luid_; }
  bool is_warp() const noexcept { return warp_; }

 private:
  D3D11Context() = default;
  ComPtr<ID3D11Device> device_;
  ComPtr<ID3D11DeviceContext> context_;
  ac::media::BufferPtr ff_device_;
  std::string adapter_name_;
  int64_t luid_ = 0;
  bool warp_ = false;
};

// Shader input for one decoded frame.
struct FrameTexture {
  int32_t mode = 0;  // 0 = Y,U,V planes; 1 = NV12/P010 (Y, UV); 2 = RGBA; 5 = RGBA, kSoftAlpha
  ID3D11ShaderResourceView* srv[3] = {nullptr, nullptr, nullptr};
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

class FrameUploader {
 public:
  FrameUploader();
  ~FrameUploader();
  FrameUploader(const FrameUploader&) = delete;
  FrameUploader& operator=(const FrameUploader&) = delete;
  // The textures stay valid until the next upload / destruction.
  bool upload(D3D11Context& ctx, const AVFrame* frame, FrameTexture* out, std::string* message);

 private:
  bool ensure(D3D11Context& ctx, int plane, DXGI_FORMAT fmt, int w, int h, bool dynamic);
  ComPtr<ID3D11Texture2D> tex_[3];
  ComPtr<ID3D11ShaderResourceView> srv_[3];
  D3D11_TEXTURE2D_DESC desc_[3]{};
  ComPtr<ID3D11Texture2D> hw_tex_;  // NV12/P010 copy target
  ComPtr<ID3D11ShaderResourceView> hw_srv_[2];
  D3D11_TEXTURE2D_DESC hw_desc_{};
  SwsContext* sws_ = nullptr;
  // What the textures hold: a still picture is converted and uploaded once.
  ac::media::BufferPtr last_;
  const uint8_t* last_data_ = nullptr;
  FrameTexture last_out_;
};

struct RenderTarget {
  ComPtr<ID3D11Texture2D> texture;
  ComPtr<ID3D11RenderTargetView> rtv;
  HANDLE shared_handle = nullptr;  // legacy DXGI shared handle (not closed: owned by the resource)
  int32_t width = 0;
  int32_t height = 0;
};

class Compositor {
 public:
  bool init(D3D11Context& ctx, std::string* message);
  std::shared_ptr<RenderTarget> make_target(int32_t w, int32_t h, bool shared, std::string* message);

  // Clears the target black, then fills `canvas_rect` (x, y, w, h in target
  // pixels) with `background`; draw() maps canvas pixels into that rectangle.
  void begin(RenderTarget& target, const std::array<int32_t, 4>& canvas_rect, int32_t canvas_w,
             int32_t canvas_h, const std::array<float, 4>& background);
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
  // Submits and waits until the GPU finished (the frame can then be shared).
  void finish();
  // Copies the target into dst as RGBA8.
  bool read_rgba(RenderTarget& target, uint8_t* dst, int32_t dst_stride, std::string* message);

 private:
  struct BlurPass {
    float dx = 0, dy = 0;  // one texel along the pass
    double sigma = 0;      // in texels
  };
  struct Surface {
    ComPtr<ID3D11Texture2D> texture;
    ComPtr<ID3D11RenderTargetView> rtv;
    ComPtr<ID3D11ShaderResourceView> srv;
    int32_t w = 0, h = 0;
  };
  void bind_canvas();
  bool bind_surface(size_t index, int32_t w, int32_t h);  // clears it black
  bool bind(Surface& s, int32_t w, int32_t h, float clear_alpha);
  void draw_layer(const FrameTexture& tex, const ac::render::Quad& quad, float opacity,
                  const ac::render::QuadShape* shape, const BlurPass* blur);

  D3D11Context* ctx_ = nullptr;
  ID3D11RenderTargetView* target_ = nullptr;  // between begin() and finish()
  D3D11_VIEWPORT canvas_{};
  std::vector<Surface> surfaces_;  // blur steps, reused between frames
  Surface group_;
  ComPtr<ID3D11VertexShader> vs_;
  ComPtr<ID3D11PixelShader> ps_;
  ComPtr<ID3D11Buffer> cb_;
  ComPtr<ID3D11SamplerState> sampler_;
  ComPtr<ID3D11BlendState> blend_;
  ComPtr<ID3D11RasterizerState> raster_;
  ComPtr<ID3D11Query> done_;
  ComPtr<ID3D11Texture2D> staging_;
  int32_t cw_ = 1, ch_ = 1;
};

// GPU RGB -> NV12 (BT.709, limited range) for export: renders the luma plane
// (R8, w x h) and the chroma plane (R8G8, w/2 x h/2, 2x2 box average) from a
// render target, then reads both planes back into a system-memory NV12 frame.
class Nv12Converter {
 public:
  bool init(D3D11Context& ctx, std::string* message);
  // src: an RGBA render target (even width/height); out: NV12 AVFrame of the
  // same size with buffers allocated. Blocks until the copy is done.
  bool convert(RenderTarget& src, AVFrame* out, std::string* message);

 private:
  bool ensure(int32_t w, int32_t h, std::string* message);
  D3D11Context* ctx_ = nullptr;
  ComPtr<ID3D11VertexShader> vs_;
  ComPtr<ID3D11PixelShader> ps_y_, ps_uv_;
  ComPtr<ID3D11SamplerState> sampler_;
  ComPtr<ID3D11Texture2D> y_, uv_, y_staging_, uv_staging_;
  ComPtr<ID3D11RenderTargetView> y_rtv_, uv_rtv_;
  int32_t w_ = 0, h_ = 0;
};

}  // namespace ac::gfx

#endif
