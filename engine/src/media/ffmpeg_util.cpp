#include "media/ffmpeg_util.h"

#if defined(AC_HAVE_FFMPEG)

#include <algorithm>
#include <cmath>
#include <mutex>
#include <string_view>

extern "C" {
#include <libavutil/display.h>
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

int stream_rotation(const AVStream* st) {
  const AVPacketSideData* sd =
      av_packet_side_data_get(st->codecpar->coded_side_data, st->codecpar->nb_coded_side_data,
                              AV_PKT_DATA_DISPLAYMATRIX);
  if (sd == nullptr || sd->size < static_cast<size_t>(9 * sizeof(int32_t))) return 0;
  double theta = -std::round(av_display_rotation_get(reinterpret_cast<const int32_t*>(sd->data)));
  if (std::isnan(theta)) return 0;
  theta -= 360.0 * std::floor(theta / 360.0 + 0.9 / 360.0);
  const int r = static_cast<int>(std::lround(theta / 90.0)) * 90;
  return ((r % 360) + 360) % 360;
}

bool is_image_demuxer(const AVInputFormat* f) {
  const std::string_view n = f != nullptr && f->name != nullptr ? f->name : "";
  return n == "image2" || (n.size() > 5 && n.substr(n.size() - 5) == "_pipe");
}

int64_t media_duration_fl(const AVFormatContext* fmt) {
  bool has_audio = false;
  for (unsigned i = 0; i < fmt->nb_streams; ++i) {
    has_audio = has_audio || fmt->streams[i]->codecpar->codec_type == AVMEDIA_TYPE_AUDIO;
  }
  if (!has_audio && is_image_demuxer(fmt->iformat)) return 0;
  if (fmt->duration != AV_NOPTS_VALUE && fmt->duration > 0) {
    return to_flicks(fmt->duration, AVRational{1, AV_TIME_BASE});
  }
  int64_t d = 0;
  for (unsigned i = 0; i < fmt->nb_streams; ++i) {
    const AVStream* st = fmt->streams[i];
    const AVMediaType t = st->codecpar->codec_type;
    if ((t == AVMEDIA_TYPE_VIDEO || t == AVMEDIA_TYPE_AUDIO) && st->duration != AV_NOPTS_VALUE && st->duration > 0) {
      d = std::max(d, to_flicks(st->duration, st->time_base));
    }
  }
  return d;
}

}  // namespace ac::media

#endif  // AC_HAVE_FFMPEG
