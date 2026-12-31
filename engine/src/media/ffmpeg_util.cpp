#include "media/ffmpeg_util.h"

#if defined(AC_HAVE_FFMPEG)

#include <algorithm>
#include <cerrno>
#include <cmath>
#include <cstdio>
#include <filesystem>
#include <memory>
#include <mutex>
#include <string_view>

#include "persist/file_io.h"

#if defined(__APPLE__)
#include <VideoToolbox/VideoToolbox.h>
#endif

extern "C" {
#include <libavformat/avio.h>
#include <libavutil/display.h>
#include <libavutil/log.h>
#include <libavutil/mem.h>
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

// Reads a partial file, or any file of which the bytes read are to be noted.
struct MediaIo {
  std::unique_ptr<MediaBytes> bytes;
  const ac::core::CancelToken* cancel = nullptr;
  std::vector<ByteRange>* log = nullptr;
  uint64_t pos = 0;
  bool gap = false;  // a read ended in a gap since the last seek_input()

  static int read(void* opaque, uint8_t* buf, int len) {
    auto* io = static_cast<MediaIo*>(opaque);
    if (interrupt_cb(const_cast<ac::core::CancelToken*>(io->cancel)) != 0) return AVERROR_EXIT;
    size_t got = 0;
    if (!io->bytes->read(io->pos, buf, static_cast<size_t>(std::max(0, len)), &got).ok()) return AVERROR(EIO);
    if (got == 0) {
      io->gap = io->gap || io->pos < io->bytes->size();
      return AVERROR_EOF;
    }
    if (io->log != nullptr) {
      auto& log = *io->log;
      if (!log.empty() && log.back().offset + log.back().length == io->pos) log.back().length += got;
      else log.push_back({io->pos, got});
    }
    io->pos += got;
    return static_cast<int>(got);
  }

  static int64_t seek(void* opaque, int64_t offset, int whence) {
    auto* io = static_cast<MediaIo*>(opaque);
    const auto size = static_cast<int64_t>(io->bytes->size());
    if ((whence & AVSEEK_SIZE) != 0) return size;
    whence &= ~AVSEEK_FORCE;
    const int64_t base = whence == SEEK_SET ? 0 : whence == SEEK_CUR ? static_cast<int64_t>(io->pos) : whence == SEEK_END ? size : -1;
    if (base < 0 || offset < -base || offset > INT64_MAX - base) return AVERROR(EINVAL);
    io->pos = static_cast<uint64_t>(base + offset);
    return static_cast<int64_t>(io->pos);
  }
};

void free_io(AVIOContext* pb) {
  if (pb == nullptr) return;
  delete static_cast<MediaIo*>(pb->opaque);
  av_freep(&pb->buffer);
  avio_context_free(&pb);
}

MediaIo* partial_io(const AVFormatContext* fmt) {
  if ((fmt->flags & AVFMT_FLAG_CUSTOM_IO) == 0 || fmt->pb == nullptr || fmt->pb->read_packet != &MediaIo::read) return nullptr;
  return static_cast<MediaIo*>(fmt->pb->opaque);
}

}  // namespace

void FormatCloser::operator()(AVFormatContext* c) const noexcept {
  AVIOContext* pb = c != nullptr && partial_io(c) != nullptr ? c->pb : nullptr;
  avformat_close_input(&c);
  free_io(pb);
}

int open_input(const std::string& path_utf8, const ac::core::CancelToken* cancel, FormatPtr* out,
               std::vector<ByteRange>* log) {
  init_ffmpeg_once();
  const std::filesystem::path file = ac::persist::u8_path(path_utf8);
  std::string name = path_utf8;
  AVIOContext* pb = nullptr;
  if (log != nullptr || is_partial_file(file)) {
    auto io = std::make_unique<MediaIo>();
    const auto st = MediaBytes::open(file, &io->bytes);
    if (!st.ok()) return st.code == AC_ERR_NOT_FOUND ? AVERROR(ENOENT) : st.code == AC_ERR_IO ? AVERROR(EIO) : AVERROR_INVALIDDATA;
    io->cancel = cancel;
    io->log = log;
    if (io->bytes->partial()) name = "media." + io->bytes->info().extension;  // demuxers look at it
    constexpr int kBuffer = 32768;
    auto* buffer = static_cast<uint8_t*>(av_malloc(kBuffer));
    if (buffer != nullptr) pb = avio_alloc_context(buffer, kBuffer, 0, io.get(), &MediaIo::read, nullptr, &MediaIo::seek);
    if (pb == nullptr) {
      av_free(buffer);
      return AVERROR(ENOMEM);
    }
    io.release();  // free_io()
  }
  AVFormatContext* ctx = avformat_alloc_context();
  if (ctx == nullptr) {
    free_io(pb);
    return AVERROR(ENOMEM);
  }
  ctx->interrupt_callback.callback = &interrupt_cb;
  ctx->interrupt_callback.opaque = const_cast<ac::core::CancelToken*>(cancel);
  if (pb != nullptr) {
    ctx->pb = pb;
    ctx->flags |= AVFMT_FLAG_CUSTOM_IO;
  }
  // FFmpeg's file protocol takes UTF-8 paths on Windows (converted to UTF-16).
  const int err = avformat_open_input(&ctx, name.c_str(), nullptr, nullptr);
  if (err < 0) {  // ctx is freed by avformat_open_input on failure, pb is not
    free_io(pb);
    return err;
  }
  out->reset(ctx);
  return 0;
}

const PartialInfo* partial_info(const AVFormatContext* fmt) {
  const MediaIo* io = partial_io(fmt);
  return io != nullptr && io->bytes->partial() ? &io->bytes->info() : nullptr;
}

int read_packet(AVFormatContext* fmt, AVPacket* pkt) {
  const int r = av_read_frame(fmt, pkt);
  const MediaIo* io = partial_io(fmt);
  if (io == nullptr || !io->gap) return r;
  if (r >= 0 && (pkt->flags & AV_PKT_FLAG_CORRUPT) == 0) return r;  // was in the buffer already
  if (r >= 0) av_packet_unref(pkt);                                 // cut off by the gap
  return r == AVERROR_EXIT ? r : AVERROR_EOF;
}

int index_stream(AVFormatContext* fmt, int stream) {
  const std::string_view name = fmt->iformat->name;
  if (name.rfind("matroska", 0) != 0 && name != "flv" && name != "live_flv") return stream;
  const int video = av_find_best_stream(fmt, AVMEDIA_TYPE_VIDEO, -1, -1, nullptr, 0);
  if (video < 0 || (fmt->streams[video]->disposition & AV_DISPOSITION_ATTACHED_PIC) != 0) return stream;
  return video;
}

int seek_input(AVFormatContext* fmt, int stream, int64_t ts) {
  if (MediaIo* io = partial_io(fmt)) io->gap = false;
  const int by = index_stream(fmt, stream);
  if (by != stream) {
    const AVStream* v = fmt->streams[by];
    // The first packets after the jump may start later than the picture.
    ts = av_rescale_q(ts, fmt->streams[stream]->time_base, v->time_base) - av_rescale_q(1, AVRational{1, 5}, v->time_base);
  }
  return av_seek_frame(fmt, by, ts, AVSEEK_FLAG_BACKWARD);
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
#if defined(__APPLE__)
  // VideoToolbox opens on every Mac; what the chip can decode differs.
  CMVideoCodecType apple = 0;
  switch (par->codec_id) {
    case AV_CODEC_ID_H264: apple = kCMVideoCodecType_H264; break;
    case AV_CODEC_ID_HEVC: apple = kCMVideoCodecType_HEVC; break;
    case AV_CODEC_ID_VP9: apple = kCMVideoCodecType_VP9; break;
    case AV_CODEC_ID_AV1: apple = kCMVideoCodecType_AV1; break;
    default: return false;
  }
  if (!VTIsHardwareDecodeSupported(apple)) return false;
#endif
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
