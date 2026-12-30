// Puts the picture of one file and the sound of another (or either alone) into
// one MP4 without encoding again (F-062: YouTube serves them apart). FFmpeg only.
#pragma once

#if defined(AC_HAVE_FFMPEG)

#include <cstdint>
#include <functional>
#include <string>
#include <vector>

#include "autocut_engine.h"
#include "core/cancel.h"

namespace ac::media {

struct RemuxRequest {
  // One or two files. The first video and the first sound found are taken.
  std::vector<std::string> inputs;
  std::string out_path;  // an existing file is never replaced
};

struct RemuxOutcome {
  ac_result code = AC_OK;
  std::string json;     // {"path","bytes","durationFl","videoFl","audioFl"}
  std::string message;  // "<reason>: <detail>"
};

RemuxOutcome remux_media(const RemuxRequest& req, const core::CancelToken& cancel,
                         const std::function<void(double)>& progress);

}  // namespace ac::media

#endif
