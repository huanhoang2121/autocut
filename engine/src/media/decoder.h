// Video decoding (BE-2 spike S1): software decode and platform hardware decode
// (D3D11VA on Windows, VideoToolbox on Apple, MediaCodec on Android) with
// automatic fallback to software, plus a keyframe (random access point) index.
// Internal API, FFmpeg builds only; callers own one decoder per thread.
#pragma once

#if defined(AC_HAVE_FFMPEG)

#include <cstdint>
#include <memory>
#include <string>
#include <vector>

#include "autocut_engine.h"
#include "core/cancel.h"
#include "media/ffmpeg_util.h"

namespace ac::media {

struct KeyframeEntry {
  int64_t time_fl = 0;  // relative to the stream start (0 = first frame)
  int64_t pos = -1;     // byte offset in the file, -1 if unknown
};

struct KeyframeIndex {
  std::vector<KeyframeEntry> entries;  // ascending time
  // true: read from the container's sample table / cues without touching media
  // data (MP4/MOV moov, MKV cues); times are then decode timestamps.
  // false: built by scanning the video packets (pts).
  bool from_container_index = false;
};

// force_scan: ignore the container index and scan packets (testing/diagnostics).
ac_result build_keyframe_index(const std::string& path_utf8, const ac::core::CancelToken& cancel,
                               KeyframeIndex* out, std::string* message, bool force_scan = false);

struct DecoderOptions {
  bool prefer_hw = true;
  int threads = 0;  // software decode threads, 0 = auto
  // Hardware device to decode on (e.g. the compositor's D3D11 device, for
  // zero-copy). Null = the process-wide shared device. Not owned.
  AVBufferRef* hw_device = nullptr;
};

class VideoDecoder {
 public:
  enum class Status { Frame, End, Error };

  ~VideoDecoder();
  VideoDecoder(const VideoDecoder&) = delete;
  VideoDecoder& operator=(const VideoDecoder&) = delete;

  static ac_result open(const std::string& path_utf8, const DecoderOptions& options,
                        std::unique_ptr<VideoDecoder>* out, std::string* message);

  // Decodes the next frame in presentation order.
  Status next(std::string* message);
  // Seeks to the keyframe at or before `time_fl` (stream-relative); the next
  // frames returned start there.
  ac_result seek(int64_t time_fl, std::string* message);
  // Leave out frames no other frame depends on (timelapse, F-009): cheaper, the
  // frame shown can be a few source frames early.
  void set_sparse(bool on) noexcept { codec_->skip_frame = on ? AVDISCARD_NONREF : AVDISCARD_DEFAULT; }

  const AVFrame* frame() const noexcept { return frame_.get(); }  // hw surface when hw_active()
  int64_t frame_time_fl() const noexcept { return frame_time_fl_; }
  bool hw_active() const noexcept { return hw_active_; }  // the last frame came from hardware
  bool hw_fell_back() const noexcept { return hw_fell_back_; }
  const char* hw_name() const noexcept;
  int width() const noexcept;
  int height() const noexcept;
  int64_t frames_decoded() const noexcept { return frames_; }
  const AVFormatContext* format_context() const noexcept { return fmt_.get(); }
  const AVStream* stream() const noexcept { return fmt_->streams[stream_]; }

 private:
  VideoDecoder() = default;
  ac_result open_codec(bool hw, std::string* message);
  static AVPixelFormat get_format(AVCodecContext* ctx, const AVPixelFormat* fmts);

  FormatPtr fmt_;
  CodecPtr codec_;
  FramePtr frame_;
  PacketPtr packet_;
  int stream_ = -1;
  int64_t start_pts_ = 0;
  AVPixelFormat hw_pix_fmt_ = AV_PIX_FMT_NONE;
  bool hw_requested_ = false;
  bool hw_active_ = false;
  bool hw_fell_back_ = false;
  bool hw_format_rejected_ = false;
  bool eof_sent_ = false;
  int64_t frame_time_fl_ = 0;
  int64_t frames_ = 0;
  DecoderOptions options_;
  ac::core::CancelToken no_cancel_;
};

}  // namespace ac::media

#endif  // AC_HAVE_FFMPEG
