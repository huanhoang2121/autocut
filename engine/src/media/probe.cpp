#include "media/probe.h"

#include <cmath>
#include <cstdio>
#include <filesystem>
#include <string_view>

#include <nlohmann/json.hpp>

#include "media/fingerprint.h"
#include "persist/file_io.h"

#if defined(AC_HAVE_FFMPEG)
#include "media/ffmpeg_util.h"
extern "C" {
#include <libavutil/display.h>
#include <libavutil/encryption_info.h>
}
#endif

namespace ac::media {

namespace fs = std::filesystem;
using Json = nlohmann::json;

namespace {

ProbeOutcome fail(ac_result code, std::string message) {
  ProbeOutcome o;
  o.code = code;
  o.message = std::move(message);
  return o;
}

bool is_platform_locator(std::string_view s) {
  const size_t p = s.find("://");
  return p != std::string_view::npos && p > 1 && s.substr(0, p) != "file";
}

std::string strip_file_scheme(const std::string& s) {
  if (s.rfind("file:///", 0) == 0) {
#if defined(_WIN32)
    return s.substr(8);  // file:///C:/x -> C:/x
#else
    return s.substr(7);  // file:///x -> /x
#endif
  }
  return s;
}

#if defined(AC_HAVE_FFMPEG)

int rotation_of(const AVStream* st) {
  const AVPacketSideData* sd =
      av_packet_side_data_get(st->codecpar->coded_side_data, st->codecpar->nb_coded_side_data,
                              AV_PKT_DATA_DISPLAYMATRIX);
  if (sd == nullptr || sd->size < static_cast<size_t>(9 * sizeof(int32_t))) return 0;
  double theta = -std::round(av_display_rotation_get(reinterpret_cast<const int32_t*>(sd->data)));
  if (std::isnan(theta)) return 0;
  theta -= 360.0 * std::floor(theta / 360.0 + 0.9 / 360.0);
  const int r = static_cast<int>(std::lround(theta / 90.0)) * 90;
  return ((r % 360) + 360) % 360;
}

bool is_encrypted(const AVStream* st) {
  const AVCodecParameters* p = st->codecpar;
  if (av_packet_side_data_get(p->coded_side_data, p->nb_coded_side_data,
                              AV_PKT_DATA_ENCRYPTION_INIT_INFO) != nullptr) {
    return true;
  }
  const uint32_t tag = p->codec_tag;
  return tag == MKTAG('e', 'n', 'c', 'v') || tag == MKTAG('e', 'n', 'c', 'a') ||
         tag == MKTAG('d', 'r', 'm', 's') || tag == MKTAG('d', 'r', 'm', 'i');
}

bool is_image_demuxer(const AVInputFormat* f) {
  const std::string_view n = f != nullptr && f->name != nullptr ? f->name : "";
  return n == "image2" || (n.size() > 5 && n.substr(n.size() - 5) == "_pipe");
}

// Open failed with "invalid data": does the header look like a known
// container (then the file is damaged) or like nothing we know (unsupported)?
ac_result classify_unreadable(const fs::path& file) {
  unsigned char head[4096 + AVPROBE_PADDING_SIZE] = {0};
  size_t n = 0;
#if defined(_WIN32)
  if (std::FILE* f = _wfopen(file.c_str(), L"rb")) {
#else
  if (std::FILE* f = std::fopen(file.c_str(), "rb")) {
#endif
    n = std::fread(head, 1, 4096, f);
    std::fclose(f);
  }
  if (n == 0) return AC_ERR_CORRUPT_FILE;  // empty file
  AVProbeData pd{};
  pd.filename = "";
  pd.buf = head;
  pd.buf_size = static_cast<int>(n);
  int score = 0;
  const AVInputFormat* fmt = av_probe_input_format3(&pd, 1, &score);
  return fmt != nullptr && score > AVPROBE_SCORE_EXTENSION ? AC_ERR_CORRUPT_FILE
                                                            : AC_ERR_UNSUPPORTED_FORMAT;
}

Json fps_json(AVRational r) { return Json{{"num", r.num}, {"den", r.den}}; }

ProbeOutcome probe_with_ffmpeg(const std::string& path, const fs::path& file,
                               const ac::core::CancelToken& cancel) {
  FormatPtr fmt;
  int err = open_input(path, &cancel, &fmt);
  if (cancel.cancelled()) return fail(AC_ERR_CANCELLED, "cancelled");
  if (err < 0) {
    if (err == AVERROR(ENOENT)) return fail(AC_ERR_NOT_FOUND, "file not found: " + path);
    if (err == AVERROR(EACCES) || err == AVERROR(EIO)) {
      return fail(AC_ERR_IO, "cannot read file: " + av_error_text(err));
    }
    return fail(classify_unreadable(file), "cannot open media: " + av_error_text(err));
  }
  err = avformat_find_stream_info(fmt.get(), nullptr);
  if (cancel.cancelled()) return fail(AC_ERR_CANCELLED, "cancelled");
  if (err < 0) return fail(AC_ERR_CORRUPT_FILE, "cannot read stream info: " + av_error_text(err));

  Json warnings = Json::array();
  const AVStream* vst = nullptr;
  const AVStream* ast = nullptr;
  int audio_streams = 0;
  bool encrypted = false;
  for (unsigned i = 0; i < fmt->nb_streams; ++i) {
    const AVStream* st = fmt->streams[i];
    encrypted = encrypted || is_encrypted(st);
    const AVMediaType type = st->codecpar->codec_type;
    if (type == AVMEDIA_TYPE_VIDEO) {
      if ((st->disposition & AV_DISPOSITION_ATTACHED_PIC) != 0) continue;  // cover art
      if (vst == nullptr) vst = st;
    } else if (type == AVMEDIA_TYPE_AUDIO) {
      ++audio_streams;
      if (ast == nullptr) ast = st;
    }
  }
  if (encrypted) return fail(AC_ERR_DRM_PROTECTED, "media is encrypted (DRM)");
  if (vst == nullptr && ast == nullptr) {
    return fail(AC_ERR_UNSUPPORTED_FORMAT, "no video or audio stream");
  }
  // Prefer the "best" streams FFmpeg picks (default disposition, resolution).
  if (vst != nullptr) {
    const int b = av_find_best_stream(fmt.get(), AVMEDIA_TYPE_VIDEO, -1, -1, nullptr, 0);
    if (b >= 0 && (fmt->streams[b]->disposition & AV_DISPOSITION_ATTACHED_PIC) == 0) {
      vst = fmt->streams[b];
    }
  }
  if (ast != nullptr) {
    const int b = av_find_best_stream(fmt.get(), AVMEDIA_TYPE_AUDIO, -1, -1, nullptr, 0);
    if (b >= 0) ast = fmt->streams[b];
  }
  if (vst != nullptr && avcodec_find_decoder(vst->codecpar->codec_id) == nullptr) {
    if (ast == nullptr) {
      return fail(AC_ERR_UNSUPPORTED_FORMAT,
                  std::string("unsupported video codec: ") + avcodec_get_name(vst->codecpar->codec_id));
    }
    warnings.push_back("video_codec_unsupported_ignored");
    vst = nullptr;
  }
  if (ast != nullptr && avcodec_find_decoder(ast->codecpar->codec_id) == nullptr) {
    if (vst == nullptr) {
      return fail(AC_ERR_UNSUPPORTED_FORMAT,
                  std::string("unsupported audio codec: ") + avcodec_get_name(ast->codecpar->codec_id));
    }
    warnings.push_back("audio_codec_unsupported_ignored");
    ast = nullptr;
    audio_streams = 0;
  }
  if (audio_streams > 1) warnings.push_back("multiple_audio_streams_using_first");

  const bool image = vst != nullptr && ast == nullptr && is_image_demuxer(fmt->iformat);

  int64_t duration_fl = 0;
  if (!image) {
    if (fmt->duration != AV_NOPTS_VALUE && fmt->duration > 0) {
      duration_fl = to_flicks(fmt->duration, AVRational{1, AV_TIME_BASE});
    } else {
      for (const AVStream* st : {vst, ast}) {
        if (st != nullptr && st->duration != AV_NOPTS_VALUE && st->duration > 0) {
          duration_fl = std::max(duration_fl, to_flicks(st->duration, st->time_base));
        }
      }
    }
    if (duration_fl <= 0) return fail(AC_ERR_CORRUPT_FILE, "media has no duration");
  }

  const FingerprintResult fp = media_fingerprint(file, duration_fl);
  if (fp.code != AC_OK) return fail(fp.code, fp.message);

  Json out;
  out["locator"] = path;
  out["fingerprint"] = fp.value;
  out["container"] = fmt->iformat != nullptr ? fmt->iformat->name : "";
  out["durationFl"] = duration_fl;
  out["video"] = nullptr;
  out["audio"] = nullptr;
  out["image"] = nullptr;
  if (image) {
    const AVCodecParameters* p = vst->codecpar;
    out["image"] = Json{{"codec", avcodec_get_name(p->codec_id)},
                        {"width", p->width},
                        {"height", p->height},
                        {"rotation", rotation_of(vst)}};
  } else if (vst != nullptr) {
    const AVCodecParameters* p = vst->codecpar;
    AVRational avg = vst->avg_frame_rate;
    const AVRational rfr = vst->r_frame_rate;
    if (avg.num <= 0 || avg.den <= 0) avg = rfr;
    if (avg.num <= 0 || avg.den <= 0) {
      avg = AVRational{30, 1};
      warnings.push_back("fps_unknown_assumed_30");
    }
    // VFR heuristic: the average rate differs from the base (tick) rate by > 1%.
    bool vfr = false;
    if (rfr.num > 0 && rfr.den > 0) {
      const double a = av_q2d(avg);
      const double r = av_q2d(rfr);
      vfr = std::fabs(a - r) > 0.01 * r;
    }
    const bool hdr = p->color_trc == AVCOL_TRC_SMPTE2084 || p->color_trc == AVCOL_TRC_ARIB_STD_B67;
    out["video"] = Json{{"codec", avcodec_get_name(p->codec_id)},
                        {"width", p->width},
                        {"height", p->height},
                        {"rotation", rotation_of(vst)},
                        {"fps", fps_json(avg)},
                        {"vfr", vfr},
                        {"hdr", hdr},
                        {"hwDecodable", hw_decodable(p)}};
  }
  if (ast != nullptr) {
    const AVCodecParameters* p = ast->codecpar;
    out["audio"] = Json{{"codec", avcodec_get_name(p->codec_id)},
                        {"channels", p->ch_layout.nb_channels},
                        {"sampleRate", p->sample_rate},
                        {"streamCount", audio_streams}};
  }
  out["warnings"] = std::move(warnings);
  ProbeOutcome o;
  o.json = out.dump();
  return o;
}

#endif  // AC_HAVE_FFMPEG

}  // namespace

bool ffmpeg_available() noexcept {
#if defined(AC_HAVE_FFMPEG)
  return true;
#else
  return false;
#endif
}

ProbeOutcome probe_media(const std::string& locator_utf8, const ac::core::CancelToken& cancel) {
  if (locator_utf8.empty()) return fail(AC_ERR_INVALID_ARGUMENT, "empty locator");
  if (is_platform_locator(locator_utf8)) {
    return fail(AC_ERR_NOT_FOUND, "platform locators are not supported yet: " + locator_utf8);
  }
  const std::string path = strip_file_scheme(locator_utf8);
  const fs::path file = fs::u8path(path);
  std::error_code ec;
  if (!fs::is_regular_file(file, ec)) return fail(AC_ERR_NOT_FOUND, "file not found: " + path);
#if defined(AC_HAVE_FFMPEG)
  return probe_with_ffmpeg(path, file, cancel);
#else
  (void)cancel;
  return fail(AC_ERR_NOT_IMPLEMENTED, "engine built without FFmpeg (BE-2 media)");
#endif
}

const std::string& decode_capabilities_json() {
  static const std::string json = [] {
#if defined(AC_HAVE_FFMPEG)
    Json d = Json::object();
    for (const AVCodecID id : {AV_CODEC_ID_H264, AV_CODEC_ID_HEVC, AV_CODEC_ID_VP9, AV_CODEC_ID_AV1}) {
      if (avcodec_find_decoder(id) == nullptr) continue;
      AVCodecParameters* par = avcodec_parameters_alloc();
      if (par == nullptr) break;
      par->codec_type = AVMEDIA_TYPE_VIDEO;
      par->codec_id = id;
      par->format = AV_PIX_FMT_YUV420P;
      d[avcodec_get_name(id)] = hw_decodable(par) ? "hw" : "sw";
      avcodec_parameters_free(&par);
    }
    return d.dump();
#else
    return std::string("{}");
#endif
  }();
  return json;
}

}  // namespace ac::media
