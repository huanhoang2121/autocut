#include "media/ffmpeg_util.h"

#if defined(AC_HAVE_FFMPEG)

#include <mutex>

extern "C" {
#include <libavutil/log.h>
#include <libavutil/pixdesc.h>
}

namespace ac::media {

std::string av_error_text(int err) {
  char buf[AV_ERROR_MAX_STRING_SIZE] = {0};
  av_strerror(err, buf, sizeof(buf));
  return buf;
}

void init_ffmpeg_once() {
  static std::once_flag once;
  std::call_once(once, [] { av_log_set_level(AV_LOG_ERROR); });
}

namespace {

int interrupt_cb(void* opaque) {
  const auto* token = static_cast<const ac::core::CancelToken*>(opaque);
  return token != nullptr && token->cancelled() ? 1 : 0;
}

}  // namespace

int open_input(const std::string& path_utf8, const ac::core::CancelToken* cancel, FormatPtr* out) {
  init_ffmpeg_once();
  AVFormatContext* ctx = avformat_alloc_context();
  if (ctx == nullptr) return AVERROR(ENOMEM);
  ctx->interrupt_callback.callback = &interrupt_cb;
  ctx->interrupt_callback.opaque = const_cast<ac::core::CancelToken*>(cancel);
  // FFmpeg's file protocol takes UTF-8 paths on Windows (converted to UTF-16).
  const int err = avformat_open_input(&ctx, path_utf8.c_str(), nullptr, nullptr);
  if (err < 0) return err;  // ctx is freed by avformat_open_input on failure
  out->reset(ctx);
  return 0;
}

AVHWDeviceType platform_hw_device_type() noexcept {
#if defined(_WIN32)
  return AV_HWDEVICE_TYPE_D3D11VA;
#elif defined(__APPLE__)
  return AV_HWDEVICE_TYPE_VIDEOTOOLBOX;
#elif defined(__ANDROID__)
  return AV_HWDEVICE_TYPE_MEDIACODEC;
#else
  return AV_HWDEVICE_TYPE_NONE;
#endif
}

const char* platform_hw_name() noexcept {
  const AVHWDeviceType t = platform_hw_device_type();
  return t == AV_HWDEVICE_TYPE_NONE ? "none" : av_hwdevice_get_type_name(t);
}

AVBufferRef* shared_hw_device() {
  // Created once and intentionally kept for the process lifetime: releasing a
  // D3D11 device from static destructors (DLL unload) is unsafe.
  static AVBufferRef* device = [] {
    init_ffmpeg_once();
    AVBufferRef* d = nullptr;
    const AVHWDeviceType t = platform_hw_device_type();
    if (t == AV_HWDEVICE_TYPE_NONE) return d;
    if (av_hwdevice_ctx_create(&d, t, nullptr, nullptr, 0) < 0) d = nullptr;
    return d;
  }();
  return device;
}

bool hw_decodable(const AVCodecParameters* par) {
  if (par == nullptr || par->codec_type != AVMEDIA_TYPE_VIDEO) return false;
  const AVHWDeviceType type = platform_hw_device_type();
  if (type == AV_HWDEVICE_TYPE_NONE) return false;
  const AVCodec* codec = avcodec_find_decoder(par->codec_id);
  if (codec == nullptr) return false;
  bool has_config = false;
  for (int i = 0;; ++i) {
    const AVCodecHWConfig* cfg = avcodec_get_hw_config(codec, i);
    if (cfg == nullptr) break;
    if ((cfg->methods & AV_CODEC_HW_CONFIG_METHOD_HW_DEVICE_CTX) != 0 && cfg->device_type == type) {
      has_config = true;
      break;
    }
  }
  if (!has_config) return false;
  // Desktop/mobile decoders handle 4:2:0 only; H.264 hardware is 8-bit only.
  const auto fmt = static_cast<AVPixelFormat>(par->format);
  const AVPixFmtDescriptor* d = av_pix_fmt_desc_get(fmt);
  if (d != nullptr) {
    if (d->log2_chroma_w != 1 || d->log2_chroma_h != 1) return false;
    const int depth = d->comp[0].depth;
    if (depth > 10) return false;
    if (depth > 8 && par->codec_id == AV_CODEC_ID_H264) return false;
  }
  return shared_hw_device() != nullptr;
}

}  // namespace ac::media

#endif  // AC_HAVE_FFMPEG
