// Video/audio encoding and MP4/MOV muxing for export (BE-8). FFmpeg only.
// Video input: NV12 frames (system memory). Audio input: interleaved float
// stereo 48 kHz from the audio graph, encoded as AAC.
#pragma once

#if defined(AC_HAVE_FFMPEG)

#include <cstdint>
#include <string>
#include <vector>

#include "autocut_engine.h"
#include "export/export_settings.h"
#include "media/ffmpeg_util.h"

namespace ac::exporter {

// One concrete video encoder to try.
struct EncoderSpec {
  std::string ffmpeg_name;  // "h264_mf", "libx264", ...
  bool hw_flag = false;     // MF: hw_encoding=1
  bool system = false;      // counts as the "system" (OS/hardware) encoder
  std::string label;        // reported as encoder.used / failed
};

// Ordered candidates: [0] is what the settings ask for, the rest are the
// software fallbacks (only used when allow_fallback).
std::vector<EncoderSpec> encoder_candidates(const Settings& s);

// Encoders usable in this process (probed once: opening the OS encoder at a
// small size; ~100 ms on first call).
const Availability& encoder_availability();
// Name reported for encoder "system" of a codec ("h264_mf", ...).
std::string system_encoder_name(Codec c);
// capabilities.encode JSON (engine-api sec. 4.4).
std::string encode_capabilities_json();

// Tests: make the first system-encoder attempt fail. 0 = off, 1 = at open
// (stage "init"), 2 = after a few frames (stage "runtime"). Consumed once.
void force_system_encoder_failure(int mode);

class Mp4Writer {
 public:
  Mp4Writer() = default;
  ~Mp4Writer();
  Mp4Writer(const Mp4Writer&) = delete;
  Mp4Writer& operator=(const Mp4Writer&) = delete;

  // Opens the encoders and the output file (container from `format`: "mp4" or
  // "mov"). On failure *reason_code = "init_failed" / "unsupported_params" and
  // *encoder_failed tells whether the video encoder was at fault.
  ac_result open(const std::string& path_utf8, const std::string& format, const Settings& s, int32_t w, int32_t h,
                 const EncoderSpec& spec, std::string* message, bool* encoder_failed);
  // Frame `index` of the output (pts = index at the output fps). NV12, w x h.
  // AC_ERR_ENCODER = the video encoder failed (fallback candidate).
  ac_result write_video(AVFrame* nv12, int64_t index, std::string* message);
  // Interleaved stereo float samples, appended to the audio stream.
  ac_result write_audio(const float* interleaved, int frames, std::string* message);
  // Flushes the encoders and writes the trailer (+faststart for mp4).
  ac_result finish(std::string* message);
  // Closes without a trailer (file left for the caller to delete).
  void close();

 private:
  ac_result send_video(AVFrame* f, std::string* message);
  ac_result send_audio(AVFrame* f, std::string* message);
  ac_result drain(AVCodecContext* c, AVStream* st, std::string* message);

  AVFormatContext* ofmt_ = nullptr;  // output context (closed in close())
  ac::media::CodecPtr venc_;
  ac::media::CodecPtr aenc_;
  AVStream* vst_ = nullptr;
  AVStream* ast_ = nullptr;
  ac::media::PacketPtr pkt_;
  ac::media::FramePtr aframe_;
  std::vector<float> apend_;  // interleaved, waiting for a full AAC frame
  int64_t apts_ = 0;
  bool header_ = false;
  int fail_after_ = -1;  // test hook: fail the video encoder after N frames
  int64_t vframes_ = 0;
};

}  // namespace ac::exporter

#endif
