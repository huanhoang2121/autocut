// Internal FFmpeg helpers: RAII owners, error text, time conversion, cancel hook.
// Only compiled when the engine is built with FFmpeg (AC_HAVE_FFMPEG).
#pragma once

#if defined(AC_HAVE_FFMPEG)

#include <memory>
#include <string>
#include <vector>

extern "C" {
#include <libavcodec/avcodec.h>
#include <libavformat/avformat.h>
#include <libavutil/buffer.h>
#include <libavutil/frame.h>
#include <libavutil/hwcontext.h>
}

#include "core/cancel.h"
#include "core/flicks.h"
#include "media/partial_file.h"

namespace ac::media {

// Also frees the reader of a partial file (open_input).
struct FormatCloser {
  void operator()(AVFormatContext* c) const noexcept;
};
struct CodecCloser {
  void operator()(AVCodecContext* c) const noexcept { avcodec_free_context(&c); }
};
struct FrameFree {
  void operator()(AVFrame* f) const noexcept { av_frame_free(&f); }
};
struct PacketFree {
  void operator()(AVPacket* p) const noexcept { av_packet_free(&p); }
};
struct BufferUnref {
  void operator()(AVBufferRef* b) const noexcept { av_buffer_unref(&b); }
};

using FormatPtr = std::unique_ptr<AVFormatContext, FormatCloser>;
using CodecPtr = std::unique_ptr<AVCodecContext, CodecCloser>;
using FramePtr = std::unique_ptr<AVFrame, FrameFree>;
using PacketPtr = std::unique_ptr<AVPacket, PacketFree>;
using BufferPtr = std::unique_ptr<AVBufferRef, BufferUnref>;

std::string av_error_text(int err);

// Timestamp in `tb` units -> flicks (rounded to nearest).
inline int64_t to_flicks(int64_t ts, AVRational tb) {
  return av_rescale_q_rnd(ts, tb, AVRational{1, static_cast<int>(ac::core::kFlicksPerSecond)},
                          static_cast<AVRounding>(AV_ROUND_NEAR_INF | AV_ROUND_PASS_MINMAX));
}
inline int64_t from_flicks(int64_t fl, AVRational tb) {
  return av_rescale_q_rnd(fl, AVRational{1, static_cast<int>(ac::core::kFlicksPerSecond)}, tb,
                          static_cast<AVRounding>(AV_ROUND_NEAR_INF | AV_ROUND_PASS_MINMAX));
}

// Quiet FFmpeg's own stderr logging (once per process).
void init_ffmpeg_once();

// Opens `path_utf8` for demuxing. `cancel` (may be null) is polled by FFmpeg's
// interrupt callback and must outlive the returned context.
// Partial files (media/partial_file.h) read like the original with gaps.
// `log` (may be null) gets the bytes read through the context from now on.
int open_input(const std::string& path_utf8, const ac::core::CancelToken* cancel, FormatPtr* out,
               std::vector<ByteRange>* log = nullptr);

// What an open partial file has; null for a whole file. Valid while fmt is open.
const PartialInfo* partial_info(const AVFormatContext* fmt);

// av_read_frame() for everything that decodes: a gap of a partial file is the
// end of the data (AVERROR_EOF), until the next seek_input().
int read_packet(AVFormatContext* fmt, AVPacket* pkt);
// av_seek_frame(AVSEEK_FLAG_BACKWARD) to `ts` of `stream`. Containers that
// index only their video are entered through the video, a little earlier for sound.
int seek_input(AVFormatContext* fmt, int stream, int64_t ts);
// The stream whose index leads to the packets of `stream`.
int index_stream(AVFormatContext* fmt, int stream);

// Platform hardware decode device type: D3D11VA (Windows), VideoToolbox (Apple),
// MediaCodec (Android), NONE elsewhere.
AVHWDeviceType platform_hw_device_type() noexcept;
const char* platform_hw_name() noexcept;

// Shared hardware device for the process (created on first use; null when the
// platform has no usable device, e.g. no GPU / remote desktop without D3D11).
AVBufferRef* shared_hw_device();

// Can `codec` decode streams of this pixel format with the platform device?
bool hw_decodable(const AVCodecParameters* par);

// Display rotation of a stream in degrees clockwise: 0, 90, 180 or 270.
int stream_rotation(const AVStream* st);

// True for still-image demuxers (image2, *_pipe).
bool is_image_demuxer(const AVInputFormat* f);

// Media duration in flicks as reported by probe (container duration, else the
// longest stream). 0 for still images (image demuxer without audio) and when unknown.
int64_t media_duration_fl(const AVFormatContext* fmt);

}  // namespace ac::media

#endif  // AC_HAVE_FFMPEG
