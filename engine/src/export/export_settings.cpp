#include "export/export_settings.h"

#include <algorithm>
#include <cmath>

#include <nlohmann/json.hpp>

namespace ac::exporter {

namespace {

using Json = nlohmann::json;

ac_result fail(ac_result code, const std::string& why, std::string* reason) {
  if (reason != nullptr) *reason = why;
  return code;
}

template <typename E>
bool pick(const Json& j, const char* key, std::initializer_list<std::pair<const char*, E>> values, E* out,
          std::string* bad) {
  if (!j.contains(key) || j[key].is_null()) return true;
  if (j[key].is_string()) {
    const std::string v = j[key].get<std::string>();
    for (const auto& [name, e] : values) {
      if (v == name) {
        *out = e;
        return true;
      }
    }
  }
  *bad = std::string("bad_settings: ") + key;
  return false;
}

}  // namespace

const char* encoder_label(EncoderKind k) {
  switch (k) {
    case EncoderKind::X264: return "x264";
    case EncoderKind::X265: return "x265";
    default: return "system";
  }
}

ac_result parse_settings(const char* text, const Availability& avail, Settings* out, std::string* reason) {
  Settings s;
  if (text != nullptr && *text != '\0') {
    Json j = Json::parse(text, nullptr, false);
    if (j.is_discarded() || !j.is_object()) return fail(AC_ERR_INVALID_ARGUMENT, "bad_settings: not a JSON object", reason);
    std::string bad;
    if (j.contains("shortSide") && !j["shortSide"].is_null()) {
      if (!j["shortSide"].is_number_integer()) return fail(AC_ERR_INVALID_ARGUMENT, "bad_settings: shortSide", reason);
      s.short_side = j["shortSide"].get<int32_t>();
      if (s.short_side < 144 || s.short_side > 2160) {
        return fail(AC_ERR_INVALID_ARGUMENT, "bad_settings: shortSide must be 144..2160", reason);
      }
    }
    if (j.contains("fps") && !j["fps"].is_null()) {
      const Json& f = j["fps"];
      if (!f.is_object() || !f.value("num", Json()).is_number_integer() || !f.value("den", Json()).is_number_integer()) {
        return fail(AC_ERR_INVALID_ARGUMENT, "bad_settings: fps", reason);
      }
      s.fps = {f["num"].get<int64_t>(), f["den"].get<int64_t>()};
      if (!model::is_supported_fps(s.fps) || s.fps.num > 120 * s.fps.den) {
        return fail(AC_ERR_INVALID_ARGUMENT, "bad_settings: fps", reason);
      }
    }
    if (!pick<Codec>(j, "videoCodec", {{"h264", Codec::H264}, {"hevc", Codec::Hevc}}, &s.codec, &bad) ||
        !pick<EncoderKind>(j, "encoder",
                           {{"system", EncoderKind::System}, {"x264", EncoderKind::X264}, {"x265", EncoderKind::X265}},
                           &s.encoder, &bad) ||
        !pick<Preset>(j, "encoderPreset", {{"fast", Preset::Fast}, {"balanced", Preset::Balanced}, {"best", Preset::Best}},
                      &s.preset, &bad) ||
        !pick<Quality>(j, "quality",
                       {{"low", Quality::Low}, {"recommended", Quality::Recommended}, {"high", Quality::High}},
                       &s.quality, &bad)) {
      return fail(AC_ERR_INVALID_ARGUMENT, bad, reason);
    }
    if (j.contains("allowFallback") && !j["allowFallback"].is_null()) {
      if (!j["allowFallback"].is_boolean()) return fail(AC_ERR_INVALID_ARGUMENT, "bad_settings: allowFallback", reason);
      s.allow_fallback = j["allowFallback"].get<bool>();
    }
    if (j.contains("rangeFl") && !j["rangeFl"].is_null()) {
      const Json& r = j["rangeFl"];
      if (!r.is_array() || r.size() != 2 || !r[0].is_number_integer() || !r[1].is_number_integer() ||
          r[0].get<int64_t>() < 0 || r[1].get<int64_t>() <= r[0].get<int64_t>()) {
        return fail(AC_ERR_INVALID_ARGUMENT, "bad_settings: rangeFl", reason);
      }
      s.range_start_fl = r[0].get<int64_t>();
      s.range_end_fl = r[1].get<int64_t>();
    }
    if (j.contains("audio") && !j["audio"].is_null()) {
      const Json& a = j["audio"];
      if (!a.is_object() || a.value("codec", std::string("aac")) != "aac" || a.value("sampleRate", 48000) != 48000 ||
          a.value("channels", 2) != 2) {
        return fail(AC_ERR_INVALID_ARGUMENT, "bad_settings: audio (aac, 48000 Hz, 2 channels only)", reason);
      }
    }
  }
  if ((s.encoder == EncoderKind::X264 && s.codec != Codec::H264) ||
      (s.encoder == EncoderKind::X265 && s.codec != Codec::Hevc)) {
    return fail(AC_ERR_INVALID_ARGUMENT, "encoder_codec_mismatch", reason);
  }
  if (s.encoder == EncoderKind::X265 && !avail.desktop) return fail(AC_ERR_UNSUPPORTED_ON_DEVICE, "desktop_only", reason);
  if ((s.encoder == EncoderKind::X264 && !avail.x264) || (s.encoder == EncoderKind::X265 && !avail.x265)) {
    return fail(AC_ERR_UNSUPPORTED_ON_DEVICE, "encoder_not_in_build", reason);
  }
  if (s.encoder == EncoderKind::System) {
    const bool sys = s.codec == Codec::H264 ? avail.system_h264 : avail.system_hevc;
    const bool soft = s.codec == Codec::H264 ? avail.x264 : avail.x265;
    if (!sys && !(s.allow_fallback && soft)) return fail(AC_ERR_UNSUPPORTED_ON_DEVICE, "codec_unavailable", reason);
  }
  *out = s;
  return AC_OK;
}

void output_size(const Settings& s, int32_t cw, int32_t ch, int32_t* w, int32_t* h) {
  const auto even = [](double v) { return std::max<int32_t>(2, static_cast<int32_t>(std::lround(v / 2.0)) * 2); };
  if (cw <= ch) {
    *w = even(s.short_side);
    *h = even(static_cast<double>(s.short_side) * ch / cw);
  } else {
    *h = even(s.short_side);
    *w = even(static_cast<double>(s.short_side) * cw / ch);
  }
}

int64_t video_bitrate(const Settings& s, int32_t w, int32_t h) {
  // H.264 at 1080p30 (1920x1080 or 1080x1920).
  double base = s.quality == Quality::Low ? 6e6 : s.quality == Quality::High ? 16e6 : 10e6;
  if (s.codec == Codec::Hevc) base *= 0.65;
  const double pixels = static_cast<double>(w) * h / (1920.0 * 1080.0);
  const double fps = static_cast<double>(s.fps.num) / static_cast<double>(s.fps.den);
  // Bitrate grows sub-linearly with pixels and frame rate.
  const double scale = std::pow(pixels, 0.85) * std::pow(fps / 30.0, 0.6);
  return std::max<int64_t>(300'000, static_cast<int64_t>(base * scale));
}

int64_t audio_bitrate(const Settings&) { return 192'000; }

int32_t crf(const Settings& s) {
  const int32_t c = s.quality == Quality::Low ? 26 : s.quality == Quality::High ? 18 : 21;
  return s.codec == Codec::Hevc ? c + 2 : c;  // x265 CRF scale sits ~2 above x264
}

void export_range(const Settings& s, int64_t duration_fl, int64_t* start_fl, int64_t* end_fl) {
  *end_fl = s.range_end_fl < 0 ? duration_fl : std::min(s.range_end_fl, duration_fl);
  *start_fl = std::min(s.range_start_fl, *end_fl);
}

int64_t frame_count(const Settings& s, int64_t duration_fl) {
  if (duration_fl <= 0) return 0;
  return core::mul_div_sat(duration_fl, s.fps.num, core::kFlicksPerSecond * s.fps.den, core::Rounding::Ceil);
}

int64_t frame_time_fl(const Settings& s, int64_t i) { return core::frame_to_flicks(i, s.fps); }

std::string estimate_json(const Settings& s, const model::Document& doc, const std::string& system_encoder_name) {
  int32_t w = 0, h = 0;
  output_size(s, doc.settings.canvas_w, doc.settings.canvas_h, &w, &h);
  int64_t from = 0, to = 0;
  export_range(s, doc.duration_fl(), &from, &to);
  const double secs = core::flicks_to_seconds(to - from);
  const bool sw = s.encoder != EncoderKind::System;
  // CRF output is usually under the VBV cap: estimate at ~70 % of it.
  const double vbr = static_cast<double>(video_bitrate(s, w, h)) * (sw ? 0.7 : 1.0);
  const double bytes = (vbr + static_cast<double>(audio_bitrate(s))) * secs / 8.0 * 1.01;  // + ~1 % container
  Json j{{"supported", true},
         {"reason", nullptr},
         {"estimatedBytes", static_cast<int64_t>(bytes)},
         {"width", w},
         {"height", h},
         {"frames", frame_count(s, to - from)},
         {"durationFl", to - from},
         {"encoder", sw ? std::string(encoder_label(s.encoder)) : system_encoder_name},
         {"rateControl", sw ? "crf_capped" : "bitrate"},
         {"videoBitrate", video_bitrate(s, w, h)},
         {"estimateConfidence", sw ? "medium" : "high"},
         {"relativeSpeed", s.encoder == EncoderKind::X265 ? "very_slow" : sw ? "slow" : "fast"}};
  return j.dump();
}

}  // namespace ac::exporter
