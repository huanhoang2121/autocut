#include "gfx/d3d11_compositor.h"

#if defined(_WIN32) && defined(AC_HAVE_FFMPEG)

#include <d3dcompiler.h>
#include <dxgi1_2.h>

#include <algorithm>
#include <cmath>
#include <cstring>
#include <thread>
#include <vector>

extern "C" {
#include <libavutil/hwcontext_d3d11va.h>
#include <libavutil/pixdesc.h>
#include <libswscale/swscale.h>
}

namespace ac::gfx {

namespace {

constexpr const char* kShader = R"(
cbuffer Layer : register(b0) {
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
struct VSOut { float4 p : SV_Position; float4 uv : TEXCOORD0; };
VSOut vs_main(uint id : SV_VertexID) {
  VSOut o;
  o.p = float4(pos[id].xy, 0, 1);
  o.uv = uv[id];  // zw = position from the centre, canvas px
  return o;
}
Texture2D t0 : register(t0);
Texture2D t1 : register(t1);
Texture2D t2 : register(t2);
SamplerState s0 : register(s0);
float4 texel(int2 p, int2 size) {
  float4 c = t0.Load(int3(clamp(p, int2(0, 0), size - 1), 0));
  return float4(c.rgb * c.a, c.a);
}
float4 bilinear(float2 at, int2 size) {
  at -= 0.5;
  float2 f = frac(at);
  int2 p = (int2)floor(at);
  return lerp(lerp(texel(p, size), texel(p + int2(1, 0), size), f.x),
              lerp(texel(p + int2(0, 1), size), texel(p + int2(1, 1), size), f.x), f.y);
}
float4 soft_alpha(float2 uv) {
  uint w, h;
  t0.GetDimensions(w, h);
  int2 size = int2(w, h);
  float2 at = uv * size;
  float2 dx = ddx(at), dy = ddy(at);
  float span = max(length(dx), length(dy));  // source pixels per output pixel
  int n = span > 1.3 ? (int)min(ceil(span), 8) : 1;
  float4 c = float4(0, 0, 0, 0);
  [loop] for (int y = 0; y < n; ++y)
    [loop] for (int x = 0; x < n; ++x)
      c += bilinear(at + dx * ((x + 0.5) / n - 0.5) + dy * ((y + 0.5) / n - 0.5), size);
  return c.a > 0 ? float4(c.rgb / c.a, c.a / (n * n)) : float4(0, 0, 0, 0);
}
float4 ps_main(VSOut v) : SV_Target {
  float2 uv = v.uv.xy;
  float4 c;
  if (mode == 3) {
    c = m0;
  } else if (mode == 4) {
    c = float4(0, 0, 0, 1);
    int r = (int)blur.z;
    [loop] for (int i = -r; i <= r; ++i) {
      uint k = (uint)abs(i);
      c.rgb += t0.SampleLevel(s0, uv + blur.xy * i, 0).rgb * weight[k / 4][k % 4];
    }
  } else if (mode == 2) {
    c = t0.Sample(s0, uv);
  } else if (mode == 5) {
    c = soft_alpha(uv);
  } else if (mode == 6) {
    c = t0.SampleLevel(s0, uv, 0);  // premultiplied layer
    c.rgb = c.a > 0 ? c.rgb / c.a : c.rgb;
  } else {
    float y = t0.Sample(s0, uv).r;
    float2 cbcr = mode == 1 ? t1.Sample(s0, uv).rg : float2(t1.Sample(s0, uv).r, t2.Sample(s0, uv).r);
    float4 yuv = float4(y, cbcr, 1);
    c = float4(saturate(dot(m0, yuv)), saturate(dot(m1, yuv)), saturate(dot(m2, yuv)), 1);
  }
  if (shape.x > 0) {
    // Signed distance to the rounded rectangle, negative inside. Straight
    // edges stay hard (the quad ends there); corners and the border blend.
    float px = max(fwidth(v.uv.z), 1e-4);
    float2 d = abs(v.uv.zw) - (shape.xy - shape.z);
    float dist = length(max(d, 0)) + min(max(d.x, d.y), 0) - shape.z;
    if (shape.w > 0 && frame > 0) {  // the border is solid whatever is under it
      float k = saturate((dist + shape.w) / px + 0.5);
      float a = lerp(c.a, 1, k);
      c.rgb = a > 0 ? lerp(c.rgb * c.a, border.rgb, k) / a : c.rgb;
      c.a = a;
    } else if (shape.w > 0) c.rgb = lerp(c.rgb, border.rgb, saturate((dist + shape.w) / px + 0.5));
    if (shape.z > 0 && d.x > 0 && d.y > 0) c.a *= saturate(0.5 - dist / px);
  }
  c.a *= opacity;
  return c;
}
)";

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
static_assert(sizeof(LayerConstants) % 16 == 0, "cbuffer size");

std::string hr_text(const char* what, HRESULT hr) {
  char buf[96];
  std::snprintf(buf, sizeof(buf), "%s failed (hr=0x%08lX)", what, static_cast<unsigned long>(hr));
  return buf;
}

void set_msg(std::string* m, std::string s) {
  if (m != nullptr) *m = std::move(s);
}

std::string narrow(const wchar_t* w) {
  std::string out;
  const int n = WideCharToMultiByte(CP_UTF8, 0, w, -1, nullptr, 0, nullptr, nullptr);
  if (n > 1) {
    out.resize(static_cast<size_t>(n - 1));
    WideCharToMultiByte(CP_UTF8, 0, w, -1, out.data(), n, nullptr, nullptr);
  }
  return out;
}

}  // namespace

// --- D3D11Context ----------------------------------------------------------------

D3D11Context::~D3D11Context() {
  ff_device_.reset();  // releases FFmpeg's reference before ours
}

std::unique_ptr<D3D11Context> D3D11Context::create(int64_t luid, std::string* message) {
  std::unique_ptr<D3D11Context> c(new D3D11Context());
  ComPtr<IDXGIAdapter1> adapter;
  if (luid != 0) {
    ComPtr<IDXGIFactory1> factory;
    if (SUCCEEDED(CreateDXGIFactory1(IID_PPV_ARGS(&factory)))) {
      ComPtr<IDXGIAdapter1> a;
      for (UINT i = 0; factory->EnumAdapters1(i, &a) != DXGI_ERROR_NOT_FOUND; ++i) {
        DXGI_ADAPTER_DESC1 d{};
        a->GetDesc1(&d);
        const int64_t l = (static_cast<int64_t>(d.AdapterLuid.HighPart) << 32) |
                          static_cast<int64_t>(d.AdapterLuid.LowPart);
        if (l == luid) {
          adapter = a;
          break;
        }
        a.Reset();
      }
    }
    if (!adapter) {
      set_msg(message, "adapter_not_found: no adapter with the requested LUID");
      return nullptr;
    }
  }
  const D3D_FEATURE_LEVEL levels[] = {D3D_FEATURE_LEVEL_11_1, D3D_FEATURE_LEVEL_11_0, D3D_FEATURE_LEVEL_10_1};
  const UINT base_flags = D3D11_CREATE_DEVICE_BGRA_SUPPORT;
  const auto try_create = [&](IDXGIAdapter* a, D3D_DRIVER_TYPE type, UINT flags) {
    return D3D11CreateDevice(a, type, nullptr, flags, levels, ARRAYSIZE(levels), D3D11_SDK_VERSION,
                             &c->device_, nullptr, &c->context_);
  };
  const D3D_DRIVER_TYPE type = adapter ? D3D_DRIVER_TYPE_UNKNOWN : D3D_DRIVER_TYPE_HARDWARE;
  bool video = true;
  HRESULT hr = try_create(adapter.Get(), type, base_flags | D3D11_CREATE_DEVICE_VIDEO_SUPPORT);
  if (FAILED(hr)) {
    video = false;
    hr = try_create(adapter.Get(), type, base_flags);
  }
  if (FAILED(hr) && !adapter) {
    c->warp_ = true;
    hr = try_create(nullptr, D3D_DRIVER_TYPE_WARP, base_flags);
  }
  if (FAILED(hr)) {
    set_msg(message, hr_text("D3D11CreateDevice", hr));
    return nullptr;
  }
  // Decoder (FFmpeg) and compositor may touch the immediate context from
  // different threads later (BE-7): serialise it.
  ComPtr<ID3D10Multithread> mt;
  if (SUCCEEDED(c->context_.As(&mt))) mt->SetMultithreadProtected(TRUE);

  ComPtr<IDXGIDevice> dxgi;
  ComPtr<IDXGIAdapter> used;
  if (SUCCEEDED(c->device_.As(&dxgi)) && SUCCEEDED(dxgi->GetAdapter(&used))) {
    DXGI_ADAPTER_DESC d{};
    used->GetDesc(&d);
    c->adapter_name_ = narrow(d.Description);
    c->luid_ = (static_cast<int64_t>(d.AdapterLuid.HighPart) << 32) | static_cast<int64_t>(d.AdapterLuid.LowPart);
  }

  if (video) {
    AVBufferRef* ref = av_hwdevice_ctx_alloc(AV_HWDEVICE_TYPE_D3D11VA);
    if (ref != nullptr) {
      auto* dc = reinterpret_cast<AVHWDeviceContext*>(ref->data);
      auto* d3d = static_cast<AVD3D11VADeviceContext*>(dc->hwctx);
      d3d->device = c->device_.Get();
      d3d->device->AddRef();  // released by FFmpeg when the context is freed
      if (av_hwdevice_ctx_init(ref) >= 0) {
        c->ff_device_.reset(ref);
      } else {
        av_buffer_unref(&ref);
      }
    }
  }
  return c;
}

// --- Colour ------------------------------------------------------------------------

std::array<float, 12> yuv_matrix(const AVFrame* f) {
  const AVPixFmtDescriptor* d = av_pix_fmt_desc_get(static_cast<AVPixelFormat>(f->format));
  const bool jpeg_fmt = f->format == AV_PIX_FMT_YUVJ420P;
  const bool full = f->color_range == AVCOL_RANGE_JPEG || jpeg_fmt;
  bool bt709 = f->colorspace == AVCOL_SPC_BT709;
  if (f->colorspace == AVCOL_SPC_UNSPECIFIED) bt709 = f->height >= 720;
  (void)d;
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

// --- FrameUploader -------------------------------------------------------------------

FrameUploader::FrameUploader() = default;
FrameUploader::~FrameUploader() {
  if (sws_ != nullptr) sws_freeContext(sws_);
}

bool FrameUploader::ensure(D3D11Context& ctx, int plane, DXGI_FORMAT fmt, int w, int h, bool dynamic) {
  D3D11_TEXTURE2D_DESC& d = desc_[plane];
  if (tex_[plane] && d.Width == static_cast<UINT>(w) && d.Height == static_cast<UINT>(h) && d.Format == fmt) {
    return true;
  }
  tex_[plane].Reset();
  srv_[plane].Reset();
  d = D3D11_TEXTURE2D_DESC{};
  d.Width = static_cast<UINT>(w);
  d.Height = static_cast<UINT>(h);
  d.MipLevels = 1;
  d.ArraySize = 1;
  d.Format = fmt;
  d.SampleDesc.Count = 1;
  d.Usage = dynamic ? D3D11_USAGE_DYNAMIC : D3D11_USAGE_DEFAULT;
  d.BindFlags = D3D11_BIND_SHADER_RESOURCE;
  d.CPUAccessFlags = dynamic ? D3D11_CPU_ACCESS_WRITE : 0;
  if (FAILED(ctx.device()->CreateTexture2D(&d, nullptr, &tex_[plane]))) return false;
  return SUCCEEDED(ctx.device()->CreateShaderResourceView(tex_[plane].Get(), nullptr, &srv_[plane]));
}

bool FrameUploader::upload(D3D11Context& ctx, const AVFrame* f, FrameTexture* out, std::string* message) {
  if (last_ && f->buf[0] != nullptr && f->buf[0]->data == last_->data && f->data[0] == last_data_) {
    *out = last_out_;
    return true;
  }
  last_.reset();
  *out = FrameTexture{};
  double sar = 1.0;
  if (f->sample_aspect_ratio.num > 0 && f->sample_aspect_ratio.den > 0) sar = av_q2d(f->sample_aspect_ratio);
  out->width = f->width * sar;
  out->height = f->height;
  out->yuv_to_rgb = yuv_matrix(f);
  ID3D11DeviceContext* dc = ctx.context();

  if (f->format == AV_PIX_FMT_D3D11) {
    // Zero-copy path: GPU copy of the decoder's array slice into a sampleable texture.
    auto* src = reinterpret_cast<ID3D11Texture2D*>(f->data[0]);
    const auto index = static_cast<UINT>(reinterpret_cast<intptr_t>(f->data[1]));
    D3D11_TEXTURE2D_DESC sd{};
    src->GetDesc(&sd);
    ComPtr<ID3D11Device> src_dev;
    src->GetDevice(&src_dev);
    if (src_dev.Get() != ctx.device()) {
      set_msg(message, "hardware frame from another D3D11 device");
      return false;
    }
    const UINT w = static_cast<UINT>(f->width) & ~1u;
    const UINT h = static_cast<UINT>(f->height) & ~1u;
    if (!hw_tex_ || hw_desc_.Width != w || hw_desc_.Height != h || hw_desc_.Format != sd.Format) {
      hw_tex_.Reset();
      hw_srv_[0].Reset();
      hw_srv_[1].Reset();
      hw_desc_ = D3D11_TEXTURE2D_DESC{};
      hw_desc_.Width = w;
      hw_desc_.Height = h;
      hw_desc_.MipLevels = 1;
      hw_desc_.ArraySize = 1;
      hw_desc_.Format = sd.Format;  // NV12 or P010
      hw_desc_.SampleDesc.Count = 1;
      hw_desc_.Usage = D3D11_USAGE_DEFAULT;
      hw_desc_.BindFlags = D3D11_BIND_SHADER_RESOURCE;
      HRESULT hr = ctx.device()->CreateTexture2D(&hw_desc_, nullptr, &hw_tex_);
      if (FAILED(hr)) {
        set_msg(message, hr_text("CreateTexture2D(NV12)", hr));
        return false;
      }
      const bool p010 = sd.Format == DXGI_FORMAT_P010;
      D3D11_SHADER_RESOURCE_VIEW_DESC v{};
      v.ViewDimension = D3D11_SRV_DIMENSION_TEXTURE2D;
      v.Texture2D.MipLevels = 1;
      v.Format = p010 ? DXGI_FORMAT_R16_UNORM : DXGI_FORMAT_R8_UNORM;
      hr = ctx.device()->CreateShaderResourceView(hw_tex_.Get(), &v, &hw_srv_[0]);
      v.Format = p010 ? DXGI_FORMAT_R16G16_UNORM : DXGI_FORMAT_R8G8_UNORM;
      if (SUCCEEDED(hr)) hr = ctx.device()->CreateShaderResourceView(hw_tex_.Get(), &v, &hw_srv_[1]);
      if (FAILED(hr)) {
        hw_tex_.Reset();
        set_msg(message, hr_text("CreateShaderResourceView(NV12)", hr));
        return false;
      }
    }
    const D3D11_BOX box{0, 0, 0, w, h, 1};
    dc->CopySubresourceRegion(hw_tex_.Get(), 0, 0, 0, 0, src, index, &box);
    out->mode = 1;
    out->srv[0] = hw_srv_[0].Get();
    out->srv[1] = hw_srv_[1].Get();
    out->hardware = true;
    return true;
  }

  const auto write_plane = [&](int plane, const uint8_t* data, int linesize, int row_bytes, int rows) {
    D3D11_MAPPED_SUBRESOURCE m{};
    if (FAILED(dc->Map(tex_[plane].Get(), 0, D3D11_MAP_WRITE_DISCARD, 0, &m))) return false;
    for (int y = 0; y < rows; ++y) {
      std::memcpy(static_cast<uint8_t*>(m.pData) + static_cast<size_t>(y) * m.RowPitch,
                  data + static_cast<ptrdiff_t>(y) * linesize, static_cast<size_t>(row_bytes));
    }
    dc->Unmap(tex_[plane].Get(), 0);
    return true;
  };

  if (f->format == AV_PIX_FMT_YUV420P || f->format == AV_PIX_FMT_YUVJ420P) {
    const int cw = (f->width + 1) / 2;
    const int ch = (f->height + 1) / 2;
    if (!ensure(ctx, 0, DXGI_FORMAT_R8_UNORM, f->width, f->height, true) ||
        !ensure(ctx, 1, DXGI_FORMAT_R8_UNORM, cw, ch, true) || !ensure(ctx, 2, DXGI_FORMAT_R8_UNORM, cw, ch, true) ||
        !write_plane(0, f->data[0], f->linesize[0], f->width, f->height) ||
        !write_plane(1, f->data[1], f->linesize[1], cw, ch) || !write_plane(2, f->data[2], f->linesize[2], cw, ch)) {
      set_msg(message, "YUV upload failed");
      return false;
    }
    out->mode = 0;
    for (int i = 0; i < 3; ++i) out->srv[i] = srv_[i].Get();
    return true;
  }

  // Any other software format: convert to RGBA on the CPU (images, 4:2:2, 10-bit SW).
  sws_ = sws_getCachedContext(sws_, f->width, f->height, static_cast<AVPixelFormat>(f->format), f->width, f->height,
                              AV_PIX_FMT_RGBA, SWS_POINT, nullptr, nullptr, nullptr);
  if (sws_ == nullptr || !ensure(ctx, 0, DXGI_FORMAT_R8G8B8A8_UNORM, f->width, f->height, true)) {
    set_msg(message, "RGBA conversion failed");
    return false;
  }
  D3D11_MAPPED_SUBRESOURCE m{};
  if (FAILED(dc->Map(tex_[0].Get(), 0, D3D11_MAP_WRITE_DISCARD, 0, &m))) {
    set_msg(message, "RGBA upload failed");
    return false;
  }
  uint8_t* planes[4] = {static_cast<uint8_t*>(m.pData), nullptr, nullptr, nullptr};
  const int strides[4] = {static_cast<int>(m.RowPitch), 0, 0, 0};
  sws_scale(sws_, f->data, f->linesize, 0, f->height, planes, strides);
  const AVPixFmtDescriptor* fmt = av_pix_fmt_desc_get(static_cast<AVPixelFormat>(f->format));
  if (fmt != nullptr && ((fmt->flags & AV_PIX_FMT_FLAG_ALPHA) != 0 || f->format == AV_PIX_FMT_PAL8)) {
    for (int y = 0; y < f->height && !out->has_alpha; ++y) {
      const uint8_t* row = planes[0] + static_cast<size_t>(y) * m.RowPitch;
      uint8_t all = 255;
      for (int x = 0; x < f->width; ++x) all &= row[4 * x + 3];
      out->has_alpha = all != 255;
    }
  }
  dc->Unmap(tex_[0].Get(), 0);
  out->mode = 2;
  out->srv[0] = srv_[0].Get();
  if (f->buf[0] != nullptr) {
    last_.reset(av_buffer_ref(f->buf[0]));  // holding it keeps the address from being reused
    last_data_ = f->data[0];
    last_out_ = *out;
  }
  return true;
}

// --- Compositor -----------------------------------------------------------------------

bool Compositor::init(D3D11Context& ctx, std::string* message) {
  ctx_ = &ctx;
  ID3D11Device* dev = ctx.device();
  ComPtr<ID3DBlob> vsb, psb, err;
  HRESULT hr = D3DCompile(kShader, std::strlen(kShader), "autocut_compositor", nullptr, nullptr, "vs_main", "vs_4_0",
                          D3DCOMPILE_OPTIMIZATION_LEVEL3, 0, &vsb, &err);
  if (SUCCEEDED(hr)) {
    hr = D3DCompile(kShader, std::strlen(kShader), "autocut_compositor", nullptr, nullptr, "ps_main", "ps_4_0",
                    D3DCOMPILE_OPTIMIZATION_LEVEL3, 0, &psb, &err);
  }
  if (FAILED(hr)) {
    set_msg(message, std::string("shader compile failed: ") +
                         (err ? static_cast<const char*>(err->GetBufferPointer()) : hr_text("D3DCompile", hr)));
    return false;
  }
  hr = dev->CreateVertexShader(vsb->GetBufferPointer(), vsb->GetBufferSize(), nullptr, &vs_);
  if (SUCCEEDED(hr)) hr = dev->CreatePixelShader(psb->GetBufferPointer(), psb->GetBufferSize(), nullptr, &ps_);
  D3D11_BUFFER_DESC bd{};
  bd.ByteWidth = sizeof(LayerConstants);
  bd.Usage = D3D11_USAGE_DYNAMIC;
  bd.BindFlags = D3D11_BIND_CONSTANT_BUFFER;
  bd.CPUAccessFlags = D3D11_CPU_ACCESS_WRITE;
  if (SUCCEEDED(hr)) hr = dev->CreateBuffer(&bd, nullptr, &cb_);
  D3D11_SAMPLER_DESC sd{};
  sd.Filter = D3D11_FILTER_MIN_MAG_MIP_LINEAR;
  sd.AddressU = sd.AddressV = sd.AddressW = D3D11_TEXTURE_ADDRESS_CLAMP;
  sd.MaxLOD = D3D11_FLOAT32_MAX;
  if (SUCCEEDED(hr)) hr = dev->CreateSamplerState(&sd, &sampler_);
  D3D11_BLEND_DESC bl{};
  bl.RenderTarget[0].BlendEnable = TRUE;
  bl.RenderTarget[0].SrcBlend = D3D11_BLEND_SRC_ALPHA;
  bl.RenderTarget[0].DestBlend = D3D11_BLEND_INV_SRC_ALPHA;
  bl.RenderTarget[0].BlendOp = D3D11_BLEND_OP_ADD;
  bl.RenderTarget[0].SrcBlendAlpha = D3D11_BLEND_ONE;
  bl.RenderTarget[0].DestBlendAlpha = D3D11_BLEND_INV_SRC_ALPHA;
  bl.RenderTarget[0].BlendOpAlpha = D3D11_BLEND_OP_ADD;
  bl.RenderTarget[0].RenderTargetWriteMask = D3D11_COLOR_WRITE_ENABLE_ALL;
  if (SUCCEEDED(hr)) hr = dev->CreateBlendState(&bl, &blend_);
  D3D11_RASTERIZER_DESC rd{};
  rd.FillMode = D3D11_FILL_SOLID;
  rd.CullMode = D3D11_CULL_NONE;  // flips/rotation change the winding
  rd.DepthClipEnable = TRUE;
  if (SUCCEEDED(hr)) hr = dev->CreateRasterizerState(&rd, &raster_);
  D3D11_QUERY_DESC qd{D3D11_QUERY_EVENT, 0};
  if (SUCCEEDED(hr)) hr = dev->CreateQuery(&qd, &done_);
  if (FAILED(hr)) {
    set_msg(message, hr_text("compositor init", hr));
    return false;
  }
  return true;
}

std::shared_ptr<RenderTarget> Compositor::make_target(int32_t w, int32_t h, bool shared, std::string* message) {
  auto t = std::make_shared<RenderTarget>();
  D3D11_TEXTURE2D_DESC d{};
  d.Width = static_cast<UINT>(w);
  d.Height = static_cast<UINT>(h);
  d.MipLevels = 1;
  d.ArraySize = 1;
  d.Format = DXGI_FORMAT_B8G8R8A8_UNORM;  // what Flutter's DXGI surface expects
  d.SampleDesc.Count = 1;
  d.Usage = D3D11_USAGE_DEFAULT;
  d.BindFlags = D3D11_BIND_RENDER_TARGET | D3D11_BIND_SHADER_RESOURCE;
  d.MiscFlags = shared ? D3D11_RESOURCE_MISC_SHARED : 0;
  HRESULT hr = ctx_->device()->CreateTexture2D(&d, nullptr, &t->texture);
  if (SUCCEEDED(hr)) hr = ctx_->device()->CreateRenderTargetView(t->texture.Get(), nullptr, &t->rtv);
  if (SUCCEEDED(hr) && shared) {
    ComPtr<IDXGIResource> res;
    hr = t->texture.As(&res);
    if (SUCCEEDED(hr)) hr = res->GetSharedHandle(&t->shared_handle);
  }
  if (FAILED(hr)) {
    set_msg(message, hr_text("render target", hr));
    return nullptr;
  }
  t->width = w;
  t->height = h;
  return t;
}

void Compositor::begin(RenderTarget& target, const std::array<int32_t, 4>& r, int32_t cw, int32_t ch,
                       const std::array<float, 4>& background) {
  ID3D11DeviceContext* dc = ctx_->context();
  const float black[4] = {0, 0, 0, 1};
  dc->ClearRenderTargetView(target.rtv.Get(), black);
  target_ = target.rtv.Get();
  canvas_ = D3D11_VIEWPORT{static_cast<float>(r[0]), static_cast<float>(r[1]), static_cast<float>(r[2]),
                           static_cast<float>(r[3]), 0.0f, 1.0f};
  bind_canvas();
  dc->RSSetState(raster_.Get());
  const float factor[4] = {0, 0, 0, 0};
  dc->OMSetBlendState(blend_.Get(), factor, 0xffffffff);
  dc->IASetPrimitiveTopology(D3D11_PRIMITIVE_TOPOLOGY_TRIANGLESTRIP);
  dc->IASetInputLayout(nullptr);
  dc->VSSetShader(vs_.Get(), nullptr, 0);
  dc->PSSetShader(ps_.Get(), nullptr, 0);
  dc->VSSetConstantBuffers(0, 1, cb_.GetAddressOf());
  dc->PSSetConstantBuffers(0, 1, cb_.GetAddressOf());
  ID3D11SamplerState* s = sampler_.Get();
  dc->PSSetSamplers(0, 1, &s);
  cw_ = std::max(1, cw);
  ch_ = std::max(1, ch);
  // Background fill of the canvas.
  FrameTexture solid;
  solid.mode = 3;
  solid.yuv_to_rgb = {background[0], background[1], background[2], background[3], 0, 0, 0, 0, 0, 0, 0, 0};
  ac::render::Quad q;
  q.pos = {ac::render::Vec2{0, 0}, {static_cast<double>(cw_), 0}, {0, static_cast<double>(ch_)},
           {static_cast<double>(cw_), static_cast<double>(ch_)}};
  draw(solid, q, 1.0f);
}

void Compositor::bind_canvas() {
  ctx_->context()->OMSetRenderTargets(1, &target_, nullptr);
  ctx_->context()->RSSetViewports(1, &canvas_);
}

bool Compositor::bind_surface(size_t index, int32_t w, int32_t h) {
  if (surfaces_.size() <= index) surfaces_.resize(index + 1);
  return bind(surfaces_[index], w, h, 1);
}

bool Compositor::bind(Surface& s, int32_t w, int32_t h, float clear_alpha) {
  if (s.w != w || s.h != h) {
    s = Surface{};
    D3D11_TEXTURE2D_DESC d{};
    d.Width = static_cast<UINT>(w);
    d.Height = static_cast<UINT>(h);
    d.MipLevels = 1;
    d.ArraySize = 1;
    d.Format = DXGI_FORMAT_R16G16B16A16_FLOAT;  // 8 bits would show steps in the soft gradients
    d.SampleDesc.Count = 1;
    d.Usage = D3D11_USAGE_DEFAULT;
    d.BindFlags = D3D11_BIND_RENDER_TARGET | D3D11_BIND_SHADER_RESOURCE;
    ID3D11Device* dev = ctx_->device();
    if (FAILED(dev->CreateTexture2D(&d, nullptr, &s.texture)) ||
        FAILED(dev->CreateRenderTargetView(s.texture.Get(), nullptr, &s.rtv)) ||
        FAILED(dev->CreateShaderResourceView(s.texture.Get(), nullptr, &s.srv))) {
      s = Surface{};
      return false;
    }
    s.w = w;
    s.h = h;
  }
  const float black[4] = {0, 0, 0, clear_alpha};
  ID3D11RenderTargetView* rtv = s.rtv.Get();
  ctx_->context()->ClearRenderTargetView(rtv, black);
  ctx_->context()->OMSetRenderTargets(1, &rtv, nullptr);
  const D3D11_VIEWPORT vp{0, 0, static_cast<float>(w), static_cast<float>(h), 0, 1};
  ctx_->context()->RSSetViewports(1, &vp);
  return true;
}

bool Compositor::begin_group() {
  if (bind(group_, static_cast<int32_t>(canvas_.Width), static_cast<int32_t>(canvas_.Height), 0)) return true;
  bind_canvas();
  return false;
}

void Compositor::end_group(float opacity) {
  bind_canvas();
  FrameTexture t;
  t.mode = 6;
  t.srv[0] = group_.srv.Get();
  const auto w = static_cast<double>(cw_), h = static_cast<double>(ch_);
  ac::render::Quad q;
  q.pos = {ac::render::Vec2{0, 0}, {w, 0}, {0, h}, {w, h}};
  q.uv = {ac::render::Vec2{0, 0}, {1, 0}, {0, 1}, {1, 1}};
  draw(t, q, opacity);
}

void Compositor::draw_blurred(const FrameTexture& tex, const ac::render::Quad& quad, double sigma) {
  if (sigma <= 0) {
    draw(tex, quad);
    return;
  }
  // Shrink until the blur is 2.5 .. 8 pixels wide, by halves (no flicker from
  // skipped pixels), blur there and let the sampler enlarge it.
  int shrink = sigma >= 5 ? 2 : 1;
  size_t level = 0;
  const auto size = [&](int32_t side) { return std::max(1, (side + shrink - 1) / shrink); };
  const auto whole = [&] {
    ac::render::Quad q;
    const auto w = static_cast<double>(cw_), h = static_cast<double>(ch_);
    q.pos = {ac::render::Vec2{0, 0}, {w, 0}, {0, h}, {w, h}};
    q.uv = {ac::render::Vec2{0, 0}, {1, 0}, {0, 1}, {1, 1}};
    return q;
  }();
  const auto view = [&](size_t index, int32_t mode) {
    FrameTexture t;
    t.mode = mode;
    t.srv[0] = surfaces_[index].srv.Get();
    return t;
  };
  bool ok = bind_surface(0, size(cw_), size(ch_));
  if (ok) draw(tex, quad);
  while (ok && sigma / shrink > 8) {
    shrink *= 2;
    ok = bind_surface(++level, size(cw_), size(ch_));
    if (ok) draw(view(level - 1, 2), whole);
  }
  const int32_t w = size(cw_), h = size(ch_);
  // Shrinking and enlarging blur a little too: about shrink^2 / 4.
  const double rest = std::sqrt(std::max(0.25, sigma * sigma - (shrink > 1 ? shrink * shrink / 4.0 : 0.0)));
  const BlurPass across{1.0f / static_cast<float>(w), 0, rest * w / cw_};
  const BlurPass down{0, 1.0f / static_cast<float>(h), rest * h / ch_};
  ok = ok && bind_surface(level + 1, w, h);
  if (ok) draw_layer(view(level, 4), whole, 1.0f, nullptr, &across);
  ok = ok && bind_surface(level, w, h);
  if (ok) draw_layer(view(level + 1, 4), whole, 1.0f, nullptr, &down);
  bind_canvas();
  if (ok) draw(view(level, 2), whole);
}

void Compositor::draw(const FrameTexture& tex, const ac::render::Quad& q, float opacity,
                      const ac::render::QuadShape* shape) {
  draw_layer(tex, q, opacity, shape, nullptr);
}

void Compositor::draw_layer(const FrameTexture& tex, const ac::render::Quad& q, float opacity,
                            const ac::render::QuadShape* shape, const BlurPass* blur) {
  ID3D11DeviceContext* dc = ctx_->context();
  D3D11_MAPPED_SUBRESOURCE m{};
  if (FAILED(dc->Map(cb_.Get(), 0, D3D11_MAP_WRITE_DISCARD, 0, &m))) return;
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
  std::memcpy(m.pData, &k, sizeof(k));
  dc->Unmap(cb_.Get(), 0);
  ID3D11ShaderResourceView* srv[3] = {tex.srv[0], tex.srv[1], tex.srv[2]};
  dc->PSSetShaderResources(0, 3, srv);
  dc->Draw(4, 0);
  ID3D11ShaderResourceView* none[3] = {nullptr, nullptr, nullptr};
  dc->PSSetShaderResources(0, 3, none);
}

void Compositor::finish() {
  ID3D11DeviceContext* dc = ctx_->context();
  dc->OMSetRenderTargets(0, nullptr, nullptr);
  target_ = nullptr;
  dc->End(done_.Get());
  dc->Flush();
  BOOL done = FALSE;
  while (dc->GetData(done_.Get(), &done, sizeof(done), 0) == S_FALSE) std::this_thread::yield();
}

bool Compositor::read_rgba(RenderTarget& t, uint8_t* dst, int32_t stride, std::string* message) {
  ID3D11DeviceContext* dc = ctx_->context();
  D3D11_TEXTURE2D_DESC d{};
  if (staging_) staging_->GetDesc(&d);
  if (!staging_ || d.Width != static_cast<UINT>(t.width) || d.Height != static_cast<UINT>(t.height)) {
    staging_.Reset();
    d = D3D11_TEXTURE2D_DESC{};
    d.Width = static_cast<UINT>(t.width);
    d.Height = static_cast<UINT>(t.height);
    d.MipLevels = 1;
    d.ArraySize = 1;
    d.Format = DXGI_FORMAT_B8G8R8A8_UNORM;
    d.SampleDesc.Count = 1;
    d.Usage = D3D11_USAGE_STAGING;
    d.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
    const HRESULT hr = ctx_->device()->CreateTexture2D(&d, nullptr, &staging_);
    if (FAILED(hr)) {
      set_msg(message, hr_text("staging texture", hr));
      return false;
    }
  }
  dc->CopyResource(staging_.Get(), t.texture.Get());
  D3D11_MAPPED_SUBRESOURCE m{};
  const HRESULT hr = dc->Map(staging_.Get(), 0, D3D11_MAP_READ, 0, &m);
  if (FAILED(hr)) {
    set_msg(message, hr_text("Map(staging)", hr));
    return false;
  }
  for (int32_t y = 0; y < t.height; ++y) {
    const uint8_t* s = static_cast<const uint8_t*>(m.pData) + static_cast<size_t>(y) * m.RowPitch;
    uint8_t* o = dst + static_cast<ptrdiff_t>(y) * stride;
    for (int32_t x = 0; x < t.width; ++x) {
      o[4 * x + 0] = s[4 * x + 2];
      o[4 * x + 1] = s[4 * x + 1];
      o[4 * x + 2] = s[4 * x + 0];
      o[4 * x + 3] = s[4 * x + 3];
    }
  }
  dc->Unmap(staging_.Get(), 0);
  return true;
}

// --- NV12 conversion (export) ------------------------------------------------------

namespace {

constexpr const char* kNv12Shader = R"(
Texture2D src : register(t0);
SamplerState smp : register(s0);
struct VSOut { float4 p : SV_Position; float2 uv : TEXCOORD0; };
VSOut vs_full(uint id : SV_VertexID) {
  VSOut o;
  float2 t = float2((id << 1) & 2, id & 2);
  o.uv = t;
  o.p = float4(t * float2(2, -2) + float2(-1, 1), 0, 1);
  return o;
}
// BT.709, limited range. Luma samples land on source pixel centres; chroma
// samples land between 2x2 source pixels, so bilinear filtering averages them.
float ps_y(VSOut i) : SV_Target {
  float3 c = src.Sample(smp, i.uv).rgb;
  return 16.0 / 255.0 + dot(c, float3(0.2126, 0.7152, 0.0722)) * (219.0 / 255.0);
}
float2 ps_uv(VSOut i) : SV_Target {
  float3 c = src.Sample(smp, i.uv).rgb;
  float u = dot(c, float3(-0.114572, -0.385428, 0.5));
  float v = dot(c, float3(0.5, -0.454153, -0.045847));
  return float2(128.0 / 255.0 + u * (224.0 / 255.0), 128.0 / 255.0 + v * (224.0 / 255.0));
}
)";

HRESULT compile(const char* entry, const char* profile, ComPtr<ID3DBlob>* out, std::string* err_text) {
  ComPtr<ID3DBlob> err;
  const HRESULT hr = D3DCompile(kNv12Shader, std::strlen(kNv12Shader), "autocut_nv12", nullptr, nullptr, entry, profile,
                                D3DCOMPILE_OPTIMIZATION_LEVEL3, 0, &*out, &err);
  if (FAILED(hr) && err) *err_text = static_cast<const char*>(err->GetBufferPointer());
  return hr;
}

}  // namespace

bool Nv12Converter::init(D3D11Context& ctx, std::string* message) {
  ctx_ = &ctx;
  ID3D11Device* dev = ctx.device();
  ComPtr<ID3DBlob> vsb, ysb, uvb;
  std::string err;
  HRESULT hr = compile("vs_full", "vs_4_0", &vsb, &err);
  if (SUCCEEDED(hr)) hr = compile("ps_y", "ps_4_0", &ysb, &err);
  if (SUCCEEDED(hr)) hr = compile("ps_uv", "ps_4_0", &uvb, &err);
  if (FAILED(hr)) {
    set_msg(message, "nv12 shader compile failed: " + (err.empty() ? hr_text("D3DCompile", hr) : err));
    return false;
  }
  hr = dev->CreateVertexShader(vsb->GetBufferPointer(), vsb->GetBufferSize(), nullptr, &vs_);
  if (SUCCEEDED(hr)) hr = dev->CreatePixelShader(ysb->GetBufferPointer(), ysb->GetBufferSize(), nullptr, &ps_y_);
  if (SUCCEEDED(hr)) hr = dev->CreatePixelShader(uvb->GetBufferPointer(), uvb->GetBufferSize(), nullptr, &ps_uv_);
  D3D11_SAMPLER_DESC sd{};
  sd.Filter = D3D11_FILTER_MIN_MAG_MIP_LINEAR;
  sd.AddressU = sd.AddressV = sd.AddressW = D3D11_TEXTURE_ADDRESS_CLAMP;
  sd.MaxLOD = D3D11_FLOAT32_MAX;
  if (SUCCEEDED(hr)) hr = dev->CreateSamplerState(&sd, &sampler_);
  if (FAILED(hr)) {
    set_msg(message, hr_text("nv12 converter init", hr));
    return false;
  }
  return true;
}

bool Nv12Converter::ensure(int32_t w, int32_t h, std::string* message) {
  if (w == w_ && h == h_ && y_) return true;
  ID3D11Device* dev = ctx_->device();
  const auto make = [&](int32_t tw, int32_t th, DXGI_FORMAT fmt, ComPtr<ID3D11Texture2D>* rt,
                        ComPtr<ID3D11RenderTargetView>* rtv, ComPtr<ID3D11Texture2D>* staging) {
    D3D11_TEXTURE2D_DESC d{};
    d.Width = static_cast<UINT>(tw);
    d.Height = static_cast<UINT>(th);
    d.MipLevels = 1;
    d.ArraySize = 1;
    d.Format = fmt;
    d.SampleDesc.Count = 1;
    d.Usage = D3D11_USAGE_DEFAULT;
    d.BindFlags = D3D11_BIND_RENDER_TARGET;
    HRESULT hr = dev->CreateTexture2D(&d, nullptr, &*rt);
    if (SUCCEEDED(hr)) hr = dev->CreateRenderTargetView(rt->Get(), nullptr, &*rtv);
    d.Usage = D3D11_USAGE_STAGING;
    d.BindFlags = 0;
    d.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
    if (SUCCEEDED(hr)) hr = dev->CreateTexture2D(&d, nullptr, &*staging);
    return hr;
  };
  HRESULT hr = make(w, h, DXGI_FORMAT_R8_UNORM, &y_, &y_rtv_, &y_staging_);
  if (SUCCEEDED(hr)) hr = make(w / 2, h / 2, DXGI_FORMAT_R8G8_UNORM, &uv_, &uv_rtv_, &uv_staging_);
  if (FAILED(hr)) {
    y_.Reset();
    set_msg(message, hr_text("nv12 planes", hr));
    return false;
  }
  w_ = w;
  h_ = h;
  return true;
}

bool Nv12Converter::convert(RenderTarget& src, AVFrame* out, std::string* message) {
  if (!ensure(src.width, src.height, message)) return false;
  ID3D11Device* dev = ctx_->device();
  ID3D11DeviceContext* dc = ctx_->context();
  ComPtr<ID3D11ShaderResourceView> srv;
  HRESULT hr = dev->CreateShaderResourceView(src.texture.Get(), nullptr, &srv);
  if (FAILED(hr)) {
    set_msg(message, hr_text("nv12 source view", hr));
    return false;
  }
  dc->IASetPrimitiveTopology(D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
  dc->IASetInputLayout(nullptr);
  dc->RSSetState(nullptr);
  dc->OMSetBlendState(nullptr, nullptr, 0xffffffff);
  dc->VSSetShader(vs_.Get(), nullptr, 0);
  ID3D11SamplerState* smp = sampler_.Get();
  dc->PSSetSamplers(0, 1, &smp);
  ID3D11ShaderResourceView* view = srv.Get();
  const auto pass = [&](ID3D11RenderTargetView* rtv, ID3D11PixelShader* ps, int32_t w, int32_t h) {
    dc->OMSetRenderTargets(1, &rtv, nullptr);
    D3D11_VIEWPORT vp{0, 0, static_cast<float>(w), static_cast<float>(h), 0, 1};
    dc->RSSetViewports(1, &vp);
    dc->PSSetShader(ps, nullptr, 0);
    dc->PSSetShaderResources(0, 1, &view);
    dc->Draw(3, 0);
  };
  pass(y_rtv_.Get(), ps_y_.Get(), w_, h_);
  pass(uv_rtv_.Get(), ps_uv_.Get(), w_ / 2, h_ / 2);
  ID3D11ShaderResourceView* none = nullptr;
  dc->PSSetShaderResources(0, 1, &none);
  dc->OMSetRenderTargets(0, nullptr, nullptr);
  dc->CopyResource(y_staging_.Get(), y_.Get());
  dc->CopyResource(uv_staging_.Get(), uv_.Get());
  const auto read = [&](ID3D11Texture2D* staging, uint8_t* dst, int dst_stride, int row_bytes, int rows) {
    D3D11_MAPPED_SUBRESOURCE m{};
    const HRESULT r = dc->Map(staging, 0, D3D11_MAP_READ, 0, &m);
    if (FAILED(r)) return r;
    for (int y = 0; y < rows; ++y) {
      std::memcpy(dst + static_cast<ptrdiff_t>(y) * dst_stride,
                  static_cast<const uint8_t*>(m.pData) + static_cast<size_t>(y) * m.RowPitch, static_cast<size_t>(row_bytes));
    }
    dc->Unmap(staging, 0);
    return S_OK;
  };
  hr = read(y_staging_.Get(), out->data[0], out->linesize[0], w_, h_);
  if (SUCCEEDED(hr)) hr = read(uv_staging_.Get(), out->data[1], out->linesize[1], w_, h_ / 2);
  if (FAILED(hr)) {
    set_msg(message, hr_text("Map(nv12)", hr));
    return false;
  }
  return true;
}

}  // namespace ac::gfx

#endif
