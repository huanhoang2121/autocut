// Export task body (BE-8, F-023): timeline -> D3D11 offscreen render -> NV12 ->
// video encoder, audio graph -> AAC, muxed into MP4/MOV. Windows + FFmpeg.
#pragma once

#if defined(_WIN32) && defined(AC_HAVE_FFMPEG)

#include <functional>
#include <map>
#include <string>

#include "api/engine_impl.h"
#include "export/export_settings.h"
#include "model/types.h"
#include "text/font.h"

namespace ac::exporter {

struct ExportJob {
  model::DocumentPtr doc;
  std::map<std::string, std::string> paths;  // media id -> readable path ("" = offline)
  Settings settings;
  std::string output_path;  // UTF-8
  std::shared_ptr<text::FontLibrary> fonts;  // text clips (BE-TEXT)
};

struct FallbackInfo {
  std::string requested;  // "system"
  std::string failed;     // label of the encoder that failed
  std::string used;       // label of the encoder switched to
  std::string stage;      // "init" | "runtime"
  std::string reason;     // "init_failed" | "encode_error"
  std::string message;    // underlying error text
};
using FallbackFn = std::function<void(const FallbackInfo&)>;

api::TaskOutcome run_export(const ExportJob& job, core::TaskContext& ctx, api::ProgressReporter& progress,
                            const FallbackFn& on_fallback);

}  // namespace ac::exporter

#endif
