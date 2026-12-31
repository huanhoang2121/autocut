// Apple GPU backend for preview/export (ADR-003): the counterpart of
// gfx/d3d11_compositor.h on Metal. Plain C++ header, Objective-C stays in the
// .mm file.
//
// - MetalContext: default GPU, command queue, VideoToolbox device for decode.
// - FrameUploader: decoded frame -> shader-ready planes (YUV420P upload,
//   VideoToolbox pixel buffers without a copy, anything else via swscale).
// - Compositor: the Painter (gfx/layer.h) on BGRA8 targets, as CVPixelBuffers
//   when Flutter reads them.
// - Nv12Converter: RGB -> NV12 in system memory for the encoder.
#pragma once

#if defined(__APPLE__) && defined(AC_HAVE_GPU)

#include <array>
#include <cstdint>
#include <memory>
#include <string>

#include "gfx/layer.h"
#include "media/ffmpeg_util.h"

struct SwsContext;

namespace ac::gfx {

// An autorelease pool for threads and loops the engine runs itself.
class AutoreleaseScope {
 public:
  AutoreleaseScope();
  ~AutoreleaseScope();
  AutoreleaseScope(const AutoreleaseScope&) = delete;
  AutoreleaseScope& operator=(const AutoreleaseScope&) = delete;

 private:
  void* pool_;
};

class MetalContext {
 public:
  struct Impl;
  ~MetalContext();
  // The adapter is always the default GPU; `adapter_luid` is a Windows thing.
  static std::unique_ptr<MetalContext> create(int64_t adapter_luid, std::string* message);

  // VideoToolbox device (process wide), null when there is none.
  AVBufferRef* ffmpeg_device() const noexcept;
  const std::string& adapter_name() const noexcept { return adapter_name_; }
  int64_t adapter_luid() const noexcept { return 0; }
  Impl& impl() const noexcept { return *impl_; }

 private:
  MetalContext();
  std::unique_ptr<Impl> impl_;
  std::string adapter_name_;
};

class FrameUploader {
 public:
  FrameUploader();
  ~FrameUploader();
  FrameUploader(const FrameUploader&) = delete;
  FrameUploader& operator=(const FrameUploader&) = delete;
  // The textures stay valid until the next upload / destruction. Several
  // uploads between begin() and finish() of the compositor do not disturb
  // each other.
  bool upload(MetalContext& ctx, const AVFrame* frame, FrameTexture* out, std::string* message);

 private:
  struct Impl;
  std::unique_ptr<Impl> impl_;
};

struct RenderTarget {
  struct Impl;
  RenderTarget();
  ~RenderTarget();
  std::unique_ptr<Impl> impl;
  void* shared_handle = nullptr;  // CVPixelBufferRef, owned by this target
  int32_t width = 0;
  int32_t height = 0;
};

class Compositor : public Painter {
 public:
  Compositor();
  ~Compositor() override;
  bool init(MetalContext& ctx, std::string* message);
  // shared: backed by a CVPixelBuffer another framework can read.
  std::shared_ptr<RenderTarget> make_target(int32_t w, int32_t h, bool shared, std::string* message);

  // Clears the target black, then fills `canvas_rect` (x, y, w, h in target
  // pixels) with `background`; draw() maps canvas pixels into that rectangle.
  void begin(RenderTarget& target, const std::array<int32_t, 4>& canvas_rect, int32_t canvas_w,
             int32_t canvas_h, const std::array<float, 4>& background);
  // Submits and waits until the GPU finished (the frame can then be shared).
  void finish();
  // Copies the target into dst as RGBA8.
  bool read_rgba(RenderTarget& target, uint8_t* dst, int32_t dst_stride, std::string* message);

 private:
  void bind_canvas() override;
  bool bind_surface(size_t index, int32_t w, int32_t h, float clear_alpha) override;
  void* surface_plane(size_t index) override;
  void submit(const LayerConstants& k, const FrameTexture& tex) override;

  struct Impl;
  std::unique_ptr<Impl> impl_;
};

// GPU RGB -> NV12 (BT.709, limited range) for export, see d3d11_compositor.h.
class Nv12Converter {
 public:
  Nv12Converter();
  ~Nv12Converter();
  bool init(MetalContext& ctx, std::string* message);
  bool convert(RenderTarget& src, AVFrame* out, std::string* message);

 private:
  struct Impl;
  std::unique_ptr<Impl> impl_;
};

}  // namespace ac::gfx

#endif
