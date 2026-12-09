// Media probe (engine-api.md §7.1). Always compiled: without FFmpeg every probe
// fails with AC_ERR_NOT_IMPLEMENTED so the engine and its tests still build.
#pragma once

#include <string>

#include "autocut_engine.h"
#include "core/cancel.h"

namespace ac::media {

struct ProbeOutcome {
  ac_result code = AC_OK;
  std::string json;     // §7.1 result on success
  std::string message;  // reason on failure
};

bool ffmpeg_available() noexcept;

// Probes a local file path (UTF-8). Platform locators (content://, ph://) are
// not supported yet and fail with AC_ERR_NOT_FOUND.
ProbeOutcome probe_media(const std::string& locator_utf8, const ac::core::CancelToken& cancel);

// "decode" object of ac_engine_get_capabilities, e.g. {"h264":"hw","vp9":"sw"};
// "{}" without FFmpeg. Cached after the first call.
const std::string& decode_capabilities_json();

}  // namespace ac::media
