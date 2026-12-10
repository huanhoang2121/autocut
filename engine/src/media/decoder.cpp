#include "media/decoder.h"

#if defined(AC_HAVE_FFMPEG)

#include <algorithm>

extern "C" {
#include <libavutil/pixdesc.h>
}

namespace ac::media {

namespace {

int64_t stream_start(const AVStream* st) {
  return st->start_time != AV_NOPTS_VALUE ? st->start_time : 0;
}

ac_result open_error(int err, const std::string& path, std::string* message) {
  if (message != nullptr) *message = "cannot open " + path + ": " + av_error_text(err);
  return err == AVERROR(ENOENT) ? AC_ERR_NOT_FOUND : AC_ERR_DECODER;
}

int find_video_stream(AVFormatContext* fmt) {
  if (avformat_find_stream_info(fmt, nullptr) < 0) return -1;
  return av_find_best_stream(fmt, AVMEDIA_TYPE_VIDEO, -1, -1, nullptr, 0);
}

}  // namespace

// --- Keyframe index ------------------------------------------------------------

ac_result build_keyframe_index(const std::string& path, const ac::core::CancelToken& cancel,
                               KeyframeIndex* out, std::string* message, bool force_scan) {
  *out = KeyframeIndex{};
  FormatPtr fmt;
  const int err = open_input(path, &cancel, &fmt);
  if (err < 0) return open_error(err, path, message);
  const int si = find_video_stream(fmt.get());
  if (si < 0) {
    if (message != nullptr) *message = "no video stream";
    return AC_ERR_UNSUPPORTED_FORMAT;
  }
  AVStream* st = fmt->streams[si];
  const int64_t start = stream_start(st);

  if (!force_scan) {
    const int n = avformat_index_get_entries_count(st);
    for (int i = 0; i < n; ++i) {
      const AVIndexEntry* e = avformat_index_get_entry(st, i);
      if (e == nullptr || (e->flags & AVINDEX_KEYFRAME) == 0 || (e->flags & AVINDEX_DISCARD_FRAME) != 0) continue;
      out->entries.push_back(KeyframeEntry{to_flicks(e->timestamp - start, st->time_base), e->pos});
    }
    if (!out->entries.empty()) {
      out->from_container_index = true;
      return AC_OK;
    }
  }

  for (unsigned i = 0; i < fmt->nb_streams; ++i) {
    fmt->streams[i]->discard = static_cast<int>(i) == si ? AVDISCARD_DEFAULT : AVDISCARD_ALL;
  }
  PacketPtr pkt(av_packet_alloc());
  if (!pkt) return AC_ERR_NO_MEMORY;
  for (;;) {
    if (cancel.cancelled()) return AC_ERR_CANCELLED;
    const int r = av_read_frame(fmt.get(), pkt.get());
    if (r == AVERROR_EOF) break;
    if (r < 0) {
      if (cancel.cancelled()) return AC_ERR_CANCELLED;
      if (message != nullptr) *message = "read failed: " + av_error_text(r);
      return AC_ERR_CORRUPT_FILE;
    }
    if (pkt->stream_index == si && (pkt->flags & AV_PKT_FLAG_KEY) != 0) {
      const int64_t ts = pkt->pts != AV_NOPTS_VALUE ? pkt->pts : pkt->dts;
      if (ts != AV_NOPTS_VALUE) {
        out->entries.push_back(KeyframeEntry{to_flicks(ts - start, st->time_base), pkt->pos});
      }
    }
    av_packet_unref(pkt.get());
  }
  std::sort(out->entries.begin(), out->entries.end(),
            [](const KeyframeEntry& a, const KeyframeEntry& b) { return a.time_fl < b.time_fl; });
  return AC_OK;
}

// --- VideoDecoder --------------------------------------------------------------

VideoDecoder::~VideoDecoder() = default;

const char* VideoDecoder::hw_name() const noexcept { return hw_active_ ? platform_hw_name() : "none"; }
int VideoDecoder::width() const noexcept { return codec_ ? codec_->width : 0; }
int VideoDecoder::height() const noexcept { return codec_ ? codec_->height : 0; }

AVPixelFormat VideoDecoder::get_format(AVCodecContext* ctx, const AVPixelFormat* fmts) {
  auto* self = static_cast<VideoDecoder*>(ctx->opaque);
  for (const AVPixelFormat* p = fmts; *p != AV_PIX_FMT_NONE; ++p) {
    if (self->hw_requested_ && *p == self->hw_pix_fmt_) return *p;
  }
  // Hardware not offered for this stream (profile/size): first software format.
  if (self->hw_requested_) self->hw_format_rejected_ = true;
  for (const AVPixelFormat* p = fmts; *p != AV_PIX_FMT_NONE; ++p) {
    const AVPixFmtDescriptor* d = av_pix_fmt_desc_get(*p);
    if (d != nullptr && (d->flags & AV_PIX_FMT_FLAG_HWACCEL) == 0) return *p;
  }
  return AV_PIX_FMT_NONE;
}

ac_result VideoDecoder::open_codec(bool hw, std::string* message) {
  const AVStream* st = fmt_->streams[stream_];
  const AVCodec* dec = avcodec_find_decoder(st->codecpar->codec_id);
  if (dec == nullptr) {
    if (message != nullptr) *message = std::string("no decoder for ") + avcodec_get_name(st->codecpar->codec_id);
    return AC_ERR_UNSUPPORTED_FORMAT;
  }
  codec_.reset(avcodec_alloc_context3(dec));
  if (!codec_) return AC_ERR_NO_MEMORY;
  int err = avcodec_parameters_to_context(codec_.get(), st->codecpar);
  if (err < 0) {
    if (message != nullptr) *message = "bad codec parameters: " + av_error_text(err);
    return AC_ERR_DECODER;
  }
  codec_->pkt_timebase = st->time_base;
  codec_->opaque = this;
  hw_requested_ = false;
  hw_pix_fmt_ = AV_PIX_FMT_NONE;
  hw_format_rejected_ = false;
  if (hw) {
    for (int i = 0;; ++i) {
      const AVCodecHWConfig* cfg = avcodec_get_hw_config(dec, i);
      if (cfg == nullptr) break;
      if ((cfg->methods & AV_CODEC_HW_CONFIG_METHOD_HW_DEVICE_CTX) != 0 &&
          cfg->device_type == platform_hw_device_type()) {
        hw_pix_fmt_ = cfg->pix_fmt;
        break;
      }
    }
    AVBufferRef* dev = options_.hw_device != nullptr ? options_.hw_device : shared_hw_device();
    if (hw_pix_fmt_ != AV_PIX_FMT_NONE && dev != nullptr) {
      codec_->hw_device_ctx = av_buffer_ref(dev);
      if (codec_->hw_device_ctx == nullptr) return AC_ERR_NO_MEMORY;
      codec_->get_format = &VideoDecoder::get_format;
      codec_->thread_count = 1;  // hwaccel decodes on the GPU; frame threads only add latency
      codec_->extra_hw_frames = 4;  // callers may hold a few decoded surfaces (preview)
      hw_requested_ = true;
    }
  }
  if (!hw_requested_) codec_->thread_count = options_.threads;
  err = avcodec_open2(codec_.get(), dec, nullptr);
  if (err < 0) {
    if (message != nullptr) *message = "cannot open decoder: " + av_error_text(err);
    return AC_ERR_DECODER;
  }
  eof_sent_ = false;
  return AC_OK;
}

ac_result VideoDecoder::open(const std::string& path, const DecoderOptions& options,
                             std::unique_ptr<VideoDecoder>* out, std::string* message) {
  out->reset();
  std::unique_ptr<VideoDecoder> d(new VideoDecoder());
  d->options_ = options;
  const int err = open_input(path, &d->no_cancel_, &d->fmt_);
  if (err < 0) return open_error(err, path, message);
  d->stream_ = find_video_stream(d->fmt_.get());
  if (d->stream_ < 0) {
    if (message != nullptr) *message = "no video stream";
    return AC_ERR_UNSUPPORTED_FORMAT;
  }
  for (unsigned i = 0; i < d->fmt_->nb_streams; ++i) {
    d->fmt_->streams[i]->discard = static_cast<int>(i) == d->stream_ ? AVDISCARD_DEFAULT : AVDISCARD_ALL;
  }
  d->start_pts_ = stream_start(d->fmt_->streams[d->stream_]);
  d->frame_.reset(av_frame_alloc());
  d->packet_.reset(av_packet_alloc());
  if (!d->frame_ || !d->packet_) return AC_ERR_NO_MEMORY;
  const bool want_hw = options.prefer_hw && hw_decodable(d->fmt_->streams[d->stream_]->codecpar);
  ac_result rc = d->open_codec(want_hw, message);
  if (rc != AC_OK && want_hw) {
    d->hw_fell_back_ = true;
    rc = d->open_codec(false, message);
  }
  if (rc != AC_OK) return rc;
  *out = std::move(d);
  return AC_OK;
}

VideoDecoder::Status VideoDecoder::next(std::string* message) {
  for (;;) {
    int r = avcodec_receive_frame(codec_.get(), frame_.get());
    if (r >= 0) {
      hw_active_ = hw_requested_ && frame_->format == hw_pix_fmt_;
      if (hw_requested_ && !hw_active_) hw_fell_back_ = true;
      const int64_t ts = frame_->best_effort_timestamp != AV_NOPTS_VALUE ? frame_->best_effort_timestamp
                                                                          : frame_->pts;
      frame_time_fl_ = ts != AV_NOPTS_VALUE
                           ? to_flicks(ts - start_pts_, fmt_->streams[stream_]->time_base)
                           : frame_time_fl_;
      ++frames_;
      return Status::Frame;
    }
    if (r == AVERROR_EOF) return Status::End;
    if (r != AVERROR(EAGAIN)) {
      // A hardware decoder that fails before producing anything falls back to software.
      if (hw_requested_ && frames_ == 0) {
        hw_fell_back_ = true;
        if (open_codec(false, message) != AC_OK) return Status::Error;
        av_seek_frame(fmt_.get(), stream_, start_pts_, AVSEEK_FLAG_BACKWARD);
        continue;
      }
      if (message != nullptr) *message = "decode failed: " + av_error_text(r);
      return Status::Error;
    }
    if (eof_sent_) return Status::End;
    r = av_read_frame(fmt_.get(), packet_.get());
    if (r == AVERROR_EOF) {
      avcodec_send_packet(codec_.get(), nullptr);  // drain
      eof_sent_ = true;
      continue;
    }
    if (r < 0) {
      if (message != nullptr) *message = "read failed: " + av_error_text(r);
      return Status::Error;
    }
    if (packet_->stream_index == stream_) {
      r = avcodec_send_packet(codec_.get(), packet_.get());
      if (r < 0 && r != AVERROR(EAGAIN) && r != AVERROR_INVALIDDATA) {
        av_packet_unref(packet_.get());
        if (message != nullptr) *message = "decode failed: " + av_error_text(r);
        return Status::Error;
      }
    }
    av_packet_unref(packet_.get());
  }
}

ac_result VideoDecoder::seek(int64_t time_fl, std::string* message) {
  const AVStream* st = fmt_->streams[stream_];
  const int64_t ts = start_pts_ + from_flicks(std::max<int64_t>(0, time_fl), st->time_base);
  const int r = av_seek_frame(fmt_.get(), stream_, ts, AVSEEK_FLAG_BACKWARD);
  if (r < 0) {
    if (message != nullptr) *message = "seek failed: " + av_error_text(r);
    return AC_ERR_DECODER;
  }
  avcodec_flush_buffers(codec_.get());
  eof_sent_ = false;
  return AC_OK;
}

}  // namespace ac::media

#endif  // AC_HAVE_FFMPEG
