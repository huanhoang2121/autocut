// Takes a part of the sound of a file into a file of its own (F-058 item 1):
// the stream the preview plays, at its own sample rate and channels, without
// loss. FFmpeg only.
//
// The app's FFmpeg has a FLAC encoder but neither a muxer nor a demuxer for bare
// .flac files, so FLAC goes into an MP4 container (".m4a"), which the engine can
// open again. Without the encoder: ".wav" (16 or 24 bit).
#pragma once

#if defined(AC_HAVE_FFMPEG)

#include <cstdint>
#include <functional>
#include <string>

#include "autocut_engine.h"
#include "core/cancel.h"
#include "core/flicks.h"

namespace ac::media {

inline constexpr int64_t kMinExtractFl = core::kFlicksPerSecond;
inline constexpr int64_t kMaxExtractFl = 3600 * core::kFlicksPerSecond;
inline constexpr int64_t kMaxExtractFadeFl = 5 * core::kFlicksPerSecond;

struct ExtractRequest {
  std::string locator;
  int64_t start_fl = 0, end_fl = 0;  // time of the source; past its end = to its end
  int64_t fade_in_fl = 0, fade_out_fl = 0;
  std::string out_path;  // without extension; an existing file is never replaced
  // Tests.
  bool force_wav = false;
  int64_t disk_full_after = -1;  // bytes of sound
};

struct ExtractOutcome {
  ac_result code = AC_OK;
  std::string json;     // {"path","durationFl","sampleRate","channels","bytes","fingerprint","codec"}
  std::string message;  // "<reason>: <detail>"
};

ExtractOutcome extract_audio(const ExtractRequest& req, const core::CancelToken& cancel,
                             const std::function<void(double)>& progress);

}  // namespace ac::media

#endif
