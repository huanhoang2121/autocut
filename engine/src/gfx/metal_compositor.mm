#include "gfx/metal_compositor.h"

#if defined(AC_HAVE_GPU)

#import <CoreVideo/CoreVideo.h>
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <TargetConditionals.h>

#include <algorithm>
#include <cstring>
#include <utility>
#include <vector>

extern "C" {
#include <libavutil/hwcontext.h>
#include <libavutil/pixdesc.h>
#include <libswscale/swscale.h>
}

#if !__has_feature(objc_arc)
#error "compile this file with -fobjc-arc"
#endif

extern "C" void* objc_autoreleasePoolPush(void);
extern "C" void objc_autoreleasePoolPop(void*);

namespace ac::gfx {

namespace {

// The same shader as kShader in d3d11_compositor.cpp, in Metal's language:
// change both.
constexpr const char* kShader = R"(
#include <metal_stdlib>
using namespace metal;
struct Layer {
  float4 pos[4];
  float4 uv[4];
  float4 m0;
  float4 m1;
  float4 m2;
  int mode;
  float opacity;
  float frame;    // border and corners of a picture that may be see-through
  float pad;
  float4 shape;   // half width, half height, corner radius, border (canvas px)
  float4 border;  // rgba
  float4 blur;    // mode 4: texel step x, y, radius
  float4 weight[8];
};
struct VSOut { float4 p [[position]]; float4 uv; };
vertex VSOut vs_main(uint id [[vertex_id]], constant Layer& k [[buffer(0)]]) {
  VSOut o;
  o.p = float4(k.pos[id].xy, 0, 1);
  o.uv = k.uv[id];  // zw = position from the centre, canvas px
  return o;
}
constexpr sampler s0(coord::normalized, address::clamp_to_edge, filter::linear);
static float4 texel(texture2d<float> t0, int2 p, int2 size) {
  float4 c = t0.read(uint2(clamp(p, int2(0), size - 1)));
  return float4(c.rgb * c.a, c.a);
}
static float4 bilinear(texture2d<float> t0, float2 at, int2 size) {
  at -= 0.5;
  float2 f = fract(at);
  int2 p = int2(floor(at));
  return mix(mix(texel(t0, p, size), texel(t0, p + int2(1, 0), size), f.x),
             mix(texel(t0, p + int2(0, 1), size), texel(t0, p + int2(1, 1), size), f.x), f.y);
}
static float4 soft_alpha(texture2d<float> t0, float2 uv) {
  int2 size = int2(t0.get_width(), t0.get_height());
  float2 at = uv * float2(size);
  float2 dx = dfdx(at), dy = dfdy(at);
  float span = max(length(dx), length(dy));  // source pixels per output pixel
  int n = span > 1.3 ? int(min(ceil(span), 8.0)) : 1;
  float4 c = float4(0);
  for (int y = 0; y < n; ++y)
    for (int x = 0; x < n; ++x)
      c += bilinear(t0, at + dx * ((x + 0.5) / n - 0.5) + dy * ((y + 0.5) / n - 0.5), size);
  return c.a > 0 ? float4(c.rgb / c.a, c.a / float(n * n)) : float4(0);
}
fragment float4 ps_main(VSOut v [[stage_in]], constant Layer& k [[buffer(0)]], texture2d<float> t0 [[texture(0)]],
                        texture2d<float> t1 [[texture(1)]], texture2d<float> t2 [[texture(2)]]) {
  float2 uv = v.uv.xy;
  float4 c;
  if (k.mode == 3) {
    c = k.m0;
  } else if (k.mode == 4) {
    c = float4(0, 0, 0, 1);
    int r = int(k.blur.z);
    for (int i = -r; i <= r; ++i) {
      uint n = uint(abs(i));
      c.rgb += t0.sample(s0, uv + k.blur.xy * i, level(0)).rgb * k.weight[n / 4][n % 4];
    }
  } else if (k.mode == 2) {
    c = t0.sample(s0, uv);
  } else if (k.mode == 5) {
    c = soft_alpha(t0, uv);
  } else if (k.mode == 6) {
    c = t0.sample(s0, uv, level(0));  // premultiplied layer
    c.rgb = c.a > 0 ? c.rgb / c.a : c.rgb;
  } else {
    float y = t0.sample(s0, uv).r;
    float2 cbcr = k.mode == 1 ? t1.sample(s0, uv).rg : float2(t1.sample(s0, uv).r, t2.sample(s0, uv).r);
    float4 yuv = float4(y, cbcr, 1);
    c = float4(saturate(dot(k.m0, yuv)), saturate(dot(k.m1, yuv)), saturate(dot(k.m2, yuv)), 1);
  }
  if (k.shape.x > 0) {
    // Signed distance to the rounded rectangle, negative inside. Straight
    // edges stay hard (the quad ends there); corners and the border blend.
    float px = max(fwidth(v.uv.z), 1e-4);
    float2 d = abs(v.uv.zw) - (k.shape.xy - k.shape.z);
    float dist = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - k.shape.z;
    if (k.shape.w > 0 && k.frame > 0) {  // the border is solid whatever is under it
      float b = saturate((dist + k.shape.w) / px + 0.5);
      float a = mix(c.a, 1.0, b);
      c.rgb = a > 0 ? mix(c.rgb * c.a, k.border.rgb, b) / a : c.rgb;
      c.a = a;
    } else if (k.shape.w > 0) c.rgb = mix(c.rgb, k.border.rgb, saturate((dist + k.shape.w) / px + 0.5));
    if (k.shape.z > 0 && d.x > 0 && d.y > 0) c.a *= saturate(0.5 - dist / px);
  }
  c.a *= k.opacity;
  return c;
}
)";

constexpr const char* kNv12Shader = R"(
#include <metal_stdlib>
using namespace metal;
struct VSOut { float4 p [[position]]; float2 uv; };
vertex VSOut vs_full(uint id [[vertex_id]]) {
  VSOut o;
  float2 t = float2((id << 1) & 2, id & 2);
  o.uv = t;
  o.p = float4(t * float2(2, -2) + float2(-1, 1), 0, 1);
  return o;
}
constexpr sampler smp(coord::normalized, address::clamp_to_edge, filter::linear);
// BT.709, limited range. Luma samples land on source pixel centres; chroma
// samples land between 2x2 source pixels, so bilinear filtering averages them.
fragment float4 ps_y(VSOut i [[stage_in]], texture2d<float> src [[texture(0)]]) {
  float3 c = src.sample(smp, i.uv).rgb;
  return float4(16.0 / 255.0 + dot(c, float3(0.2126, 0.7152, 0.0722)) * (219.0 / 255.0), 0, 0, 1);
}
fragment float4 ps_uv(VSOut i [[stage_in]], texture2d<float> src [[texture(0)]]) {
  float3 c = src.sample(smp, i.uv).rgb;
  float u = dot(c, float3(-0.114572, -0.385428, 0.5));
  float v = dot(c, float3(0.5, -0.454153, -0.045847));
  return float4(128.0 / 255.0 + u * (224.0 / 255.0), 128.0 / 255.0 + v * (224.0 / 255.0), 0, 1);
}
)";

void set_msg(std::string* m, std::string s) {
  if (m != nullptr) *m = std::move(s);
}

std::string text_of(NSError* e, const char* what) {
  return std::string(what) + ": " + (e != nil ? e.localizedDescription.UTF8String : "unknown error");
}

NSUInteger ns(int64_t v) { return static_cast<NSUInteger>(v); }

// A Core Foundation object held for as long as this one lives.
template <typename T>
class CfRef {
 public:
  CfRef() = default;
  explicit CfRef(T owned) : ref_(owned) {}
  CfRef(CfRef&& o) noexcept : ref_(std::exchange(o.ref_, nullptr)) {}
  CfRef& operator=(CfRef&& o) noexcept {
    if (this != &o) {
      reset();
      ref_ = std::exchange(o.ref_, nullptr);
    }
    return *this;
  }
  ~CfRef() { reset(); }
  void reset() {
    if (ref_ != nullptr) CFRelease(ref_);
    ref_ = nullptr;
  }
  T get() const { return ref_; }

 private:
  T ref_ = nullptr;
};

}  // namespace

AutoreleaseScope::AutoreleaseScope() : pool_(objc_autoreleasePoolPush()) {}
AutoreleaseScope::~AutoreleaseScope() { objc_autoreleasePoolPop(pool_); }

// --- MetalContext ------------------------------------------------------------------

struct MetalContext::Impl {
  id<MTLDevice> device = nil;
  id<MTLCommandQueue> queue = nil;
  CfRef<CVMetalTextureCacheRef> cache;
  id<MTLTexture> blank = nil;  // for texture slots a layer does not use
  MTLStorageMode upload_mode = MTLStorageModeShared;
  // Frame being drawn: goes up when the GPU is done with one.
  uint64_t serial = 1;
  // Pixel buffers the GPU reads in this frame.
  std::vector<CfRef<CFTypeRef>> in_use;

  id<MTLTexture> texture(MTLPixelFormat format, int32_t w, int32_t h, MTLStorageMode mode, MTLTextureUsage usage) {
    MTLTextureDescriptor* d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:format
                                                                                 width:ns(w)
                                                                                height:ns(h)
                                                                             mipmapped:NO];
    d.storageMode = mode;
    d.usage = usage;
    return [device newTextureWithDescriptor:d];
  }

  id<MTLRenderPipelineState> pipeline(id<MTLLibrary> lib, NSString* vs, NSString* fs, MTLPixelFormat format, bool blend,
                                      std::string* message) {
    MTLRenderPipelineDescriptor* d = [MTLRenderPipelineDescriptor new];
    d.vertexFunction = [lib newFunctionWithName:vs];
    d.fragmentFunction = [lib newFunctionWithName:fs];
    MTLRenderPipelineColorAttachmentDescriptor* c = d.colorAttachments[0];
    c.pixelFormat = format;
    if (blend) {
      c.blendingEnabled = YES;
      c.sourceRGBBlendFactor = MTLBlendFactorSourceAlpha;
      c.destinationRGBBlendFactor = MTLBlendFactorOneMinusSourceAlpha;
      c.sourceAlphaBlendFactor = MTLBlendFactorOne;
      c.destinationAlphaBlendFactor = MTLBlendFactorOneMinusSourceAlpha;
    }
    NSError* e = nil;
    id<MTLRenderPipelineState> p = [device newRenderPipelineStateWithDescriptor:d error:&e];
    if (p == nil) set_msg(message, text_of(e, "Metal pipeline"));
    return p;
  }

  id<MTLLibrary> compile(const char* source, std::string* message) {
    NSError* e = nil;
    id<MTLLibrary> lib = [device newLibraryWithSource:@(source) options:nil error:&e];
    if (lib == nil) set_msg(message, text_of(e, "shader compile failed"));
    return lib;
  }
};

MetalContext::MetalContext() : impl_(std::make_unique<Impl>()) {}
MetalContext::~MetalContext() {
  @autoreleasepool {
    impl_.reset();
  }
}

std::unique_ptr<MetalContext> MetalContext::create(int64_t, std::string* message) {
  @autoreleasepool {
    std::unique_ptr<MetalContext> c(new MetalContext());
    Impl& m = *c->impl_;
    m.device = MTLCreateSystemDefaultDevice();
    if (m.device == nil) {
      set_msg(message, "this computer has no Metal GPU");
      return nullptr;
    }
    m.queue = [m.device newCommandQueue];
    CVMetalTextureCacheRef cache = nullptr;
    const CVReturn r = CVMetalTextureCacheCreate(kCFAllocatorDefault, nullptr, m.device, nullptr, &cache);
    if (m.queue == nil || r != kCVReturnSuccess) {
      set_msg(message, "cannot set up Metal (" + std::to_string(r) + ")");
      return nullptr;
    }
    m.cache = CfRef<CVMetalTextureCacheRef>(cache);
#if TARGET_OS_OSX
    // Graphics cards with their own memory: the CPU copy is synchronised.
    if (!m.device.hasUnifiedMemory) m.upload_mode = MTLStorageModeManaged;
#endif
    m.blank = m.texture(MTLPixelFormatRGBA8Unorm, 1, 1, m.upload_mode, MTLTextureUsageShaderRead);
    c->adapter_name_ = m.device.name.UTF8String;
    return c;
  }
}

AVBufferRef* MetalContext::ffmpeg_device() const noexcept { return ac::media::shared_hw_device(); }

// --- FrameUploader -------------------------------------------------------------------

struct FrameUploader::Impl {
  // Textures of one picture. Written again only when the GPU is done with it.
  struct Planes {
    id<MTLTexture> tex[3] = {nil, nil, nil};
    MTLPixelFormat format = MTLPixelFormatInvalid;
    int32_t w = 0, h = 0;
    uint64_t used = 0;  // last frame that draws it
  };
  std::vector<Planes> pool;
  // The hardware frame shown last.
  CfRef<CVMetalTextureRef> hw[2];
  SwsContext* sws = nullptr;
  std::vector<uint8_t> rgba;
  // What the textures hold: a still picture is converted and uploaded once.
  ac::media::BufferPtr last;
  const uint8_t* last_data = nullptr;
  FrameTexture last_out;

  Planes* planes(MetalContext::Impl& m, MTLPixelFormat format, int32_t w, int32_t h) {
    Planes* found = nullptr;
    for (Planes& p : pool) {
      if (p.used < m.serial && p.format == format && p.w == w && p.h == h) found = &p;
    }
    if (found == nullptr) {
      pool.erase(std::remove_if(pool.begin(), pool.end(), [&](const Planes& p) { return p.used < m.serial; }), pool.end());
      Planes p;
      p.format = format;
      p.w = w;
      p.h = h;
      const bool yuv = format == MTLPixelFormatR8Unorm;
      for (int i = 0; i < (yuv ? 3 : 1); ++i) {
        p.tex[i] = m.texture(format, i == 0 ? w : (w + 1) / 2, i == 0 ? h : (h + 1) / 2, m.upload_mode,
                             MTLTextureUsageShaderRead);
        if (p.tex[i] == nil) return nullptr;
      }
      pool.push_back(p);
      found = &pool.back();
    }
    found->used = m.serial;
    return found;
  }

  bool map(MetalContext::Impl& m, CVPixelBufferRef buffer, FrameTexture* out) {
    MTLPixelFormat luma = MTLPixelFormatInvalid, chroma = MTLPixelFormatInvalid;
    switch (CVPixelBufferGetPixelFormatType(buffer)) {
      case kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange:
      case kCVPixelFormatType_420YpCbCr8BiPlanarFullRange:
        luma = MTLPixelFormatR8Unorm;
        chroma = MTLPixelFormatRG8Unorm;
        break;
      case kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange:
      case kCVPixelFormatType_420YpCbCr10BiPlanarFullRange:
        luma = MTLPixelFormatR16Unorm;
        chroma = MTLPixelFormatRG16Unorm;
        break;
      default:
        return false;
    }
    CfRef<CVMetalTextureRef> t[2];
    for (size_t i = 0; i < 2; ++i) {
      CVMetalTextureRef ref = nullptr;
      const CVReturn r = CVMetalTextureCacheCreateTextureFromImage(
          kCFAllocatorDefault, m.cache.get(), buffer, nullptr, i == 0 ? luma : chroma,
          CVPixelBufferGetWidthOfPlane(buffer, i), CVPixelBufferGetHeightOfPlane(buffer, i), i, &ref);
      t[i] = CfRef<CVMetalTextureRef>(ref);
      if (r != kCVReturnSuccess || ref == nullptr || CVMetalTextureGetTexture(ref) == nil) return false;
    }
    // The decoder may take the buffer back and an upload for another layer of
    // this frame may follow: hold them until the GPU has read them.
    m.in_use.emplace_back(CFRetain(buffer));
    for (int i = 0; i < 2; ++i) {
      m.in_use.emplace_back(CFRetain(t[i].get()));
      hw[i] = std::move(t[i]);
      out->plane[i] = (__bridge void*)CVMetalTextureGetTexture(hw[i].get());
    }
    out->mode = 1;
    out->hardware = true;
    return true;
  }
};

FrameUploader::FrameUploader() : impl_(std::make_unique<Impl>()) {}
FrameUploader::~FrameUploader() {
  @autoreleasepool {
    if (impl_->sws != nullptr) sws_freeContext(impl_->sws);
    impl_.reset();
  }
}

bool FrameUploader::upload(MetalContext& ctx, const AVFrame* f, FrameTexture* out, std::string* message) {
  @autoreleasepool {
    MetalContext::Impl& m = ctx.impl();
    Impl& u = *impl_;
    if (u.last && f->buf[0] != nullptr && f->buf[0]->data == u.last->data && f->data[0] == u.last_data) {
      *out = u.last_out;
      for (Impl::Planes& p : u.pool) {
        if ((__bridge void*)p.tex[0] == out->plane[0]) p.used = m.serial;
      }
      return true;
    }
    u.last.reset();
    *out = describe_frame(f);

    ac::media::FramePtr copy;
    if (f->format == AV_PIX_FMT_VIDEOTOOLBOX) {
      if (u.map(m, reinterpret_cast<CVPixelBufferRef>(f->data[3]), out)) return true;
      copy.reset(av_frame_alloc());  // a layout Metal cannot read
      if (!copy || av_hwframe_transfer_data(copy.get(), f, 0) < 0) {
        set_msg(message, "cannot read the hardware frame");
        return false;
      }
      av_frame_copy_props(copy.get(), f);
      f = copy.get();
    }

    const auto write = [](id<MTLTexture> t, const uint8_t* data, int stride) {
      [t replaceRegion:MTLRegionMake2D(0, 0, t.width, t.height) mipmapLevel:0 withBytes:data bytesPerRow:ns(stride)];
    };

    if ((f->format == AV_PIX_FMT_YUV420P || f->format == AV_PIX_FMT_YUVJ420P) && f->linesize[0] > 0 &&
        f->linesize[1] > 0 && f->linesize[2] > 0) {
      Impl::Planes* p = u.planes(m, MTLPixelFormatR8Unorm, f->width, f->height);
      if (p == nullptr) {
        set_msg(message, "YUV upload failed");
        return false;
      }
      for (int i = 0; i < 3; ++i) {
        write(p->tex[i], f->data[i], f->linesize[i]);
        out->plane[i] = (__bridge void*)p->tex[i];
      }
      out->mode = 0;
      return true;
    }

    // Any other software format: convert to RGBA on the CPU (images, 4:2:2, 10-bit SW).
    u.sws = sws_getCachedContext(u.sws, f->width, f->height, static_cast<AVPixelFormat>(f->format), f->width, f->height,
                                 AV_PIX_FMT_RGBA, SWS_POINT, nullptr, nullptr, nullptr);
    Impl::Planes* p = u.sws != nullptr ? u.planes(m, MTLPixelFormatRGBA8Unorm, f->width, f->height) : nullptr;
    if (p == nullptr) {
      set_msg(message, "RGBA conversion failed");
      return false;
    }
    const int stride = (f->width * 4 + 63) & ~63;  // swscale likes aligned rows
    u.rgba.resize(static_cast<size_t>(stride) * static_cast<size_t>(f->height) + 64);
    uint8_t* first = u.rgba.data() + (64 - reinterpret_cast<uintptr_t>(u.rgba.data()) % 64) % 64;
    uint8_t* planes[4] = {first, nullptr, nullptr, nullptr};
    const int strides[4] = {stride, 0, 0, 0};
    sws_scale(u.sws, f->data, f->linesize, 0, f->height, planes, strides);
    const AVPixFmtDescriptor* fmt = av_pix_fmt_desc_get(static_cast<AVPixelFormat>(f->format));
    if (fmt != nullptr && ((fmt->flags & AV_PIX_FMT_FLAG_ALPHA) != 0 || f->format == AV_PIX_FMT_PAL8)) {
      for (int y = 0; y < f->height && !out->has_alpha; ++y) {
        const uint8_t* row = first + static_cast<ptrdiff_t>(y) * stride;
        uint8_t all = 255;
        for (int x = 0; x < f->width; ++x) all &= row[4 * x + 3];
        out->has_alpha = all != 255;
      }
    }
    write(p->tex[0], first, stride);
    out->mode = 2;
    out->plane[0] = (__bridge void*)p->tex[0];
    if (f != copy.get() && f->buf[0] != nullptr) {
      u.last.reset(av_buffer_ref(f->buf[0]));  // holding it keeps the address from being reused
      u.last_data = f->data[0];
      u.last_out = *out;
    }
    return true;
  }
}

// --- Compositor -----------------------------------------------------------------------

struct RenderTarget::Impl {
  id<MTLTexture> texture = nil;
  CfRef<CVPixelBufferRef> buffer;
};

RenderTarget::RenderTarget() : impl(std::make_unique<Impl>()) {}
RenderTarget::~RenderTarget() {
  @autoreleasepool {
    impl.reset();
  }
}

struct Compositor::Impl {
  MetalContext::Impl* gpu = nullptr;
  id<MTLRenderPipelineState> on_canvas = nil, on_surface = nil;
  std::vector<id<MTLTexture>> surfaces;  // reused between frames
  id<MTLBuffer> read_back = nil;

  // Between begin() and finish().
  id<MTLCommandBuffer> commands = nil;
  id<MTLRenderCommandEncoder> encoder = nil;
  id<MTLTexture> target = nil;
  MTLViewport canvas{};

  void pass(id<MTLTexture> t, bool clear, float alpha, const MTLViewport& view, id<MTLRenderPipelineState> state) {
    [encoder endEncoding];
    MTLRenderPassDescriptor* d = [MTLRenderPassDescriptor renderPassDescriptor];
    d.colorAttachments[0].texture = t;
    d.colorAttachments[0].loadAction = clear ? MTLLoadActionClear : MTLLoadActionLoad;
    d.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, static_cast<double>(alpha));
    d.colorAttachments[0].storeAction = MTLStoreActionStore;
    encoder = [commands renderCommandEncoderWithDescriptor:d];
    [encoder setViewport:view];
    [encoder setRenderPipelineState:state];
  }
};

Compositor::Compositor() : impl_(std::make_unique<Impl>()) {}
Compositor::~Compositor() {
  @autoreleasepool {
    [impl_->encoder endEncoding];
    impl_.reset();
  }
}

bool Compositor::init(MetalContext& ctx, std::string* message) {
  @autoreleasepool {
    Impl& c = *impl_;
    c.gpu = &ctx.impl();
    id<MTLLibrary> lib = c.gpu->compile(kShader, message);
    if (lib == nil) return false;
    c.on_canvas = c.gpu->pipeline(lib, @"vs_main", @"ps_main", MTLPixelFormatBGRA8Unorm, true, message);
    c.on_surface = c.gpu->pipeline(lib, @"vs_main", @"ps_main", MTLPixelFormatRGBA16Float, true, message);
    return c.on_canvas != nil && c.on_surface != nil;
  }
}

std::shared_ptr<RenderTarget> Compositor::make_target(int32_t w, int32_t h, bool shared, std::string* message) {
  @autoreleasepool {
    MetalContext::Impl& m = *impl_->gpu;
    auto t = std::make_shared<RenderTarget>();
    t->width = w;
    t->height = h;
    const MTLTextureUsage usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead;
    if (!shared) {
      t->impl->texture = m.texture(MTLPixelFormatBGRA8Unorm, w, h, MTLStorageModePrivate, usage);
    } else {
      NSDictionary* attributes = @{
        (__bridge NSString*)kCVPixelBufferIOSurfacePropertiesKey : @{},
        (__bridge NSString*)kCVPixelBufferMetalCompatibilityKey : @YES,
      };
      CVPixelBufferRef buffer = nullptr;
      const CVReturn r = CVPixelBufferCreate(kCFAllocatorDefault, static_cast<size_t>(w), static_cast<size_t>(h),
                                             kCVPixelFormatType_32BGRA, (__bridge CFDictionaryRef)attributes, &buffer);
      t->impl->buffer = CfRef<CVPixelBufferRef>(buffer);
      if (r != kCVReturnSuccess || buffer == nullptr) {
        set_msg(message, "pixel buffer failed (" + std::to_string(r) + ")");
        return nullptr;
      }
      MTLTextureDescriptor* d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                                                   width:ns(w)
                                                                                  height:ns(h)
                                                                               mipmapped:NO];
      d.storageMode = m.upload_mode;
      d.usage = usage;
      t->impl->texture = [m.device newTextureWithDescriptor:d iosurface:CVPixelBufferGetIOSurface(buffer) plane:0];
      t->shared_handle = buffer;
    }
    if (t->impl->texture == nil) {
      set_msg(message, "render target " + std::to_string(w) + "x" + std::to_string(h) + " failed");
      return nullptr;
    }
    return t;
  }
}

void Compositor::begin(RenderTarget& target, const std::array<int32_t, 4>& r, int32_t cw, int32_t ch,
                       const std::array<float, 4>& background) {
  @autoreleasepool {
    Impl& c = *impl_;
    c.commands = [c.gpu->queue commandBuffer];
    c.target = target.impl->texture;
    c.canvas = MTLViewport{static_cast<double>(r[0]), static_cast<double>(r[1]), static_cast<double>(r[2]),
                           static_cast<double>(r[3]), 0, 1};
    c.pass(c.target, true, 1, c.canvas, c.on_canvas);
    set_canvas(cw, ch, r[2], r[3]);
    fill(background);
  }
}

void Compositor::bind_canvas() {
  @autoreleasepool {
    impl_->pass(impl_->target, false, 0, impl_->canvas, impl_->on_canvas);
  }
}

bool Compositor::bind_surface(size_t index, int32_t w, int32_t h, float clear_alpha) {
  @autoreleasepool {
    Impl& c = *impl_;
    if (c.surfaces.size() <= index) c.surfaces.resize(index + 1);
    id<MTLTexture> s = c.surfaces[index];
    if (s == nil || s.width != ns(w) || s.height != ns(h)) {
      // 8 bits would show steps in the soft gradients.
      s = c.gpu->texture(MTLPixelFormatRGBA16Float, w, h, MTLStorageModePrivate,
                         MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead);
      c.surfaces[index] = s;
      if (s == nil) return false;
    }
    c.pass(s, true, clear_alpha, MTLViewport{0, 0, static_cast<double>(w), static_cast<double>(h), 0, 1}, c.on_surface);
    return true;
  }
}

void* Compositor::surface_plane(size_t index) { return (__bridge void*)impl_->surfaces[index]; }

void Compositor::submit(const LayerConstants& k, const FrameTexture& tex) {
  @autoreleasepool {
    Impl& c = *impl_;
    [c.encoder setVertexBytes:&k length:sizeof(k) atIndex:0];
    [c.encoder setFragmentBytes:&k length:sizeof(k) atIndex:0];
    for (NSUInteger i = 0; i < 3; ++i) {
      id<MTLTexture> t = (__bridge id<MTLTexture>)tex.plane[i];
      [c.encoder setFragmentTexture:t != nil ? t : c.gpu->blank atIndex:i];
    }
    [c.encoder drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4];
  }
}

void Compositor::finish() {
  @autoreleasepool {
    Impl& c = *impl_;
    [c.encoder endEncoding];
    [c.commands commit];
    [c.commands waitUntilCompleted];
    c.encoder = nil;
    c.commands = nil;
    c.target = nil;
    ++c.gpu->serial;
    c.gpu->in_use.clear();
    CVMetalTextureCacheFlush(c.gpu->cache.get(), 0);  // gives decoded frames back
  }
}

bool Compositor::read_rgba(RenderTarget& t, uint8_t* dst, int32_t stride, std::string* message) {
  @autoreleasepool {
    Impl& c = *impl_;
    const NSUInteger row = (ns(t.width) * 4 + 255) & ~ns(255);
    const NSUInteger size = row * ns(t.height);
    if (c.read_back == nil || c.read_back.length < size) {
      c.read_back = [c.gpu->device newBufferWithLength:size options:MTLResourceStorageModeShared];
    }
    id<MTLCommandBuffer> cmd = [c.gpu->queue commandBuffer];
    id<MTLBlitCommandEncoder> blit = [cmd blitCommandEncoder];
    if (c.read_back == nil || blit == nil) {
      set_msg(message, "cannot read the picture back");
      return false;
    }
    [blit copyFromTexture:t.impl->texture
                     sourceSlice:0
                     sourceLevel:0
                    sourceOrigin:MTLOriginMake(0, 0, 0)
                      sourceSize:MTLSizeMake(ns(t.width), ns(t.height), 1)
                        toBuffer:c.read_back
               destinationOffset:0
          destinationBytesPerRow:row
        destinationBytesPerImage:size];
    [blit endEncoding];
    [cmd commit];
    [cmd waitUntilCompleted];
    if (cmd.status != MTLCommandBufferStatusCompleted) {
      set_msg(message, text_of(cmd.error, "Metal"));
      return false;
    }
    const auto* from = static_cast<const uint8_t*>(c.read_back.contents);
    for (int32_t y = 0; y < t.height; ++y) {
      const uint8_t* s = from + ns(y) * row;
      uint8_t* o = dst + static_cast<ptrdiff_t>(y) * stride;
      for (int32_t x = 0; x < t.width; ++x) {
        o[4 * x + 0] = s[4 * x + 2];
        o[4 * x + 1] = s[4 * x + 1];
        o[4 * x + 2] = s[4 * x + 0];
        o[4 * x + 3] = s[4 * x + 3];
      }
    }
    return true;
  }
}

// --- NV12 conversion (export) ------------------------------------------------------

struct Nv12Converter::Impl {
  MetalContext::Impl* gpu = nullptr;
  id<MTLRenderPipelineState> luma = nil, chroma = nil;
  id<MTLTexture> y = nil, uv = nil;
  id<MTLBuffer> out = nil;
};

Nv12Converter::Nv12Converter() : impl_(std::make_unique<Impl>()) {}
Nv12Converter::~Nv12Converter() {
  @autoreleasepool {
    impl_.reset();
  }
}

bool Nv12Converter::init(MetalContext& ctx, std::string* message) {
  @autoreleasepool {
    Impl& c = *impl_;
    c.gpu = &ctx.impl();
    id<MTLLibrary> lib = c.gpu->compile(kNv12Shader, message);
    if (lib == nil) return false;
    c.luma = c.gpu->pipeline(lib, @"vs_full", @"ps_y", MTLPixelFormatR8Unorm, false, message);
    c.chroma = c.gpu->pipeline(lib, @"vs_full", @"ps_uv", MTLPixelFormatRG8Unorm, false, message);
    return c.luma != nil && c.chroma != nil;
  }
}

bool Nv12Converter::convert(RenderTarget& src, AVFrame* out, std::string* message) {
  @autoreleasepool {
    Impl& c = *impl_;
    const NSUInteger w = ns(src.width), h = ns(src.height);
    const NSUInteger row = (w + 255) & ~ns(255);  // both planes: chroma is half as wide, two bytes each
    if (c.y == nil || c.y.width != w || c.y.height != h) {
      c.y = c.gpu->texture(MTLPixelFormatR8Unorm, src.width, src.height, MTLStorageModePrivate, MTLTextureUsageRenderTarget);
      c.uv = c.gpu->texture(MTLPixelFormatRG8Unorm, src.width / 2, src.height / 2, MTLStorageModePrivate,
                            MTLTextureUsageRenderTarget);
      c.out = [c.gpu->device newBufferWithLength:row * h * 3 / 2 options:MTLResourceStorageModeShared];
      if (c.y == nil || c.uv == nil || c.out == nil) {
        c.y = nil;
        set_msg(message, "nv12 planes failed");
        return false;
      }
    }
    id<MTLCommandBuffer> cmd = [c.gpu->queue commandBuffer];
    const auto pass = [&](id<MTLTexture> to, id<MTLRenderPipelineState> state) {
      MTLRenderPassDescriptor* d = [MTLRenderPassDescriptor renderPassDescriptor];
      d.colorAttachments[0].texture = to;
      d.colorAttachments[0].loadAction = MTLLoadActionDontCare;
      d.colorAttachments[0].storeAction = MTLStoreActionStore;
      id<MTLRenderCommandEncoder> e = [cmd renderCommandEncoderWithDescriptor:d];
      [e setRenderPipelineState:state];
      [e setFragmentTexture:src.impl->texture atIndex:0];
      [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
      [e endEncoding];
    };
    pass(c.y, c.luma);
    pass(c.uv, c.chroma);
    id<MTLBlitCommandEncoder> blit = [cmd blitCommandEncoder];
    const auto copy = [&](id<MTLTexture> from, NSUInteger offset) {
      [blit copyFromTexture:from
                       sourceSlice:0
                       sourceLevel:0
                      sourceOrigin:MTLOriginMake(0, 0, 0)
                        sourceSize:MTLSizeMake(from.width, from.height, 1)
                          toBuffer:c.out
                 destinationOffset:offset
            destinationBytesPerRow:row
          destinationBytesPerImage:row * from.height];
    };
    copy(c.y, 0);
    copy(c.uv, row * h);
    [blit endEncoding];
    [cmd commit];
    [cmd waitUntilCompleted];
    if (cmd.status != MTLCommandBufferStatusCompleted) {
      set_msg(message, text_of(cmd.error, "Metal"));
      return false;
    }
    const auto* data = static_cast<const uint8_t*>(c.out.contents);
    for (NSUInteger i = 0; i < h; ++i) std::memcpy(out->data[0] + ns(out->linesize[0]) * i, data + row * i, w);
    for (NSUInteger i = 0; i < h / 2; ++i) {
      std::memcpy(out->data[1] + ns(out->linesize[1]) * i, data + row * (h + i), w);
    }
    return true;
  }
}

}  // namespace ac::gfx

#endif
