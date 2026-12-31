// Export settings (engine-api sec. 7.2, F-023): parsing, validation, output
// size, rate control and the size estimate. Pure code (no FFmpeg) so it is
// unit-tested on every build.
#pragma once

#include <cstdint>
#include <functional>
#include <string>
#include <vector>

#include "autocut_engine.h"
#include "core/flicks.h"
#include "model/types.h"

namespace ac::exporter {

enum class Codec { H264, Hevc };
enum class EncoderKind { System, X264, X265 };
enum class Preset { Fast, Balanced, Best };
enum class Quality { Low, Recommended, High };

struct Settings {
  int32_t short_side = 1080;
  core::Rational fps{30, 1};
  Codec codec = Codec::H264;
  EncoderKind encoder = EncoderKind::System;
  Preset preset = Preset::Balanced;
  Quality quality = Quality::Recommended;
  bool allow_fallback = true;
  int32_t audio_rate = 48000;
  int32_t audio_channels = 2;
  // Part of the timeline to export ("rangeFl":[start,end], F-074); end < 0 = all.
  int64_t range_start_fl = 0;
  int64_t range_end_fl = -1;
};

// Which encoders this build / device has (FFmpeg encoder present + usable).
struct Availability {
  bool system_h264 = false;
  bool system_hevc = false;
  bool hardware_h264 = false;  // system_h264 without the software fallback
  bool x264 = false;
  bool x265 = false;
  bool desktop = true;  // x265 is desktop-only at MVP
};

// Parses and validates settings_json (null/empty = defaults). On error returns
// the code and sets *reason to the machine-readable reason
// ("encoder_codec_mismatch", "encoder_not_in_build", "desktop_only",
// "codec_unavailable", or "bad_settings: ...").
ac_result parse_settings(const char* json, const Availability& avail, Settings* out, std::string* reason);

// Output frame size for the canvas: the short side = settings.short_side
// (both even), aspect of the canvas kept.
void output_size(const Settings& s, int32_t canvas_w, int32_t canvas_h, int32_t* w, int32_t* h);

// Target video bitrate (bits/s) for system encoders, also the VBV cap base
// for x264/x265 (scaled by pixels and fps from the 1080p30 table).
int64_t video_bitrate(const Settings& s, int32_t w, int32_t h);
int64_t audio_bitrate(const Settings& s);
// x264/x265 CRF for the quality level.
int32_t crf(const Settings& s);
// Exported part of a timeline of `duration_fl` (clamped).
void export_range(const Settings& s, int64_t duration_fl, int64_t* start_fl, int64_t* end_fl);
// Number of output frames for a timeline duration.
int64_t frame_count(const Settings& s, int64_t duration_fl);
// Timeline time of output frame i.
int64_t frame_time_fl(const Settings& s, int64_t i);

const char* encoder_label(EncoderKind k);  // "system" / "x264" / "x265"

// ac_export_estimate JSON for a document.
std::string estimate_json(const Settings& s, const model::Document& doc, const std::string& system_encoder_name);

}  // namespace ac::exporter
