#include "export/encoder.h"

#if defined(AC_HAVE_FFMPEG)

#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstring>

#include <nlohmann/json.hpp>

#if defined(__APPLE__)
#include <TargetConditionals.h>
#endif

extern "C" {
#include <libavcodec/avcodec.h>
#include <libavformat/avformat.h>
#include <libavutil/channel_layout.h>
#include <libavutil/opt.h>
}

namespace ac::exporter {

namespace {

std::atomic<int> g_force_failure{0};

const char* preset_x264(Preset p) { return p == Preset::Fast ? "veryfast" : p == Preset::Best ? "slow" : "medium"; }
const char* preset_x265(Preset p) { return p == Preset::Fast ? "fast" : p == Preset::Best ? "slow" : "medium"; }
int mf_quality(Preset p) { return p == Preset::Fast ? 33 : p == Preset::Best ? 100 : 66; }  // QualityVsSpeed

bool has_encoder(const char* name) { return avcodec_find_encoder_by_name(name) != nullptr; }

// Configures an encoder context for `spec`; does not open it.
void configure_video(AVCodecContext* c, const Settings& s, int32_t w, int32_t h, const EncoderSpec& spec,
                     AVDictionary** opts) {
  c->width = w;
  c->height = h;
  c->pix_fmt = AV_PIX_FMT_NV12;
  c->time_base = AVRational{static_cast<int>(s.fps.den), static_cast<int>(s.fps.num)};
  c->framerate = AVRational{static_cast<int>(s.fps.num), static_cast<int>(s.fps.den)};
  c->sample_aspect_ratio = AVRational{1, 1};
  c->gop_size = std::max(1, static_cast<int>(std::lround(2.0 * s.fps.num / s.fps.den)));  // 2 s
  c->color_range = AVCOL_RANGE_MPEG;
  c->colorspace = AVCOL_SPC_BT709;
  c->color_primaries = AVCOL_PRI_BT709;
  c->color_trc = AVCOL_TRC_BT709;
  const int64_t rate = video_bitrate(s, w, h);
  if (spec.ffmpeg_name == "libx264" || spec.ffmpeg_name == "libx265") {
    const bool x264 = spec.ffmpeg_name == "libx264";
    av_dict_set(opts, "preset", x264 ? preset_x264(s.preset) : preset_x265(s.preset), 0);
    av_dict_set_int(opts, "crf", crf(s), 0);
    c->rc_max_rate = rate * 3 / 2;
    c->rc_buffer_size = static_cast<int>(std::min<int64_t>(INT32_MAX, rate * 2));
    if (x264) c->profile = AV_PROFILE_H264_HIGH;
  } else {
    // OS encoders (Media Foundation, VideoToolbox, later MediaCodec): VBR at the table bitrate.
    c->bit_rate = rate;
    c->rc_max_rate = rate * 3 / 2;
    c->max_b_frames = 0;
    if (s.codec == Codec::H264) c->profile = AV_PROFILE_H264_HIGH;
    if (spec.ffmpeg_name.find("_mf") != std::string::npos) {
      av_dict_set(opts, "hw_encoding", spec.hw_flag ? "1" : "0", 0);
      av_dict_set(opts, "rate_control", "u_vbr", 0);
      av_dict_set(opts, "scenario", "archive", 0);
      av_dict_set_int(opts, "quality", mf_quality(s.preset), 0);
    } else if (spec.ffmpeg_name.find("_videotoolbox") != std::string::npos) {
      // Without either flag VideoToolbox must use the hardware or refuse.
      if (!spec.hw_flag) av_dict_set(opts, "require_sw", "1", 0);
      if (s.preset == Preset::Fast) av_dict_set(opts, "prio_speed", "1", 0);
      if (s.codec == Codec::Hevc) c->rc_max_rate = 0;  // not every HEVC encoder has a limit
    }
  }
}

// Opens `spec` at w x h; returns the error text ("" = ok).
std::string try_open(const Settings& s, int32_t w, int32_t h, const EncoderSpec& spec, ac::media::CodecPtr* out,
                     int global_header) {
  const AVCodec* codec = avcodec_find_encoder_by_name(spec.ffmpeg_name.c_str());
  if (codec == nullptr) return "encoder not in this build: " + spec.ffmpeg_name;
  ac::media::CodecPtr c(avcodec_alloc_context3(codec));
  if (!c) return "out of memory";
  AVDictionary* opts = nullptr;
  configure_video(c.get(), s, w, h, spec, &opts);
  if (global_header != 0) c->flags |= AV_CODEC_FLAG_GLOBAL_HEADER;
  const int err = avcodec_open2(c.get(), codec, &opts);
  av_dict_free(&opts);
  if (err < 0) return "cannot open " + spec.label + ": " + ac::media::av_error_text(err);
  if (out != nullptr) *out = std::move(c);
  return std::string();
}

}  // namespace

void force_system_encoder_failure(int mode) { g_force_failure.store(mode); }

std::string system_encoder_name(Codec c) {
#if defined(_WIN32)
  return c == Codec::H264 ? "h264_mf" : "hevc_mf";
#elif defined(__APPLE__)
  return c == Codec::H264 ? "h264_videotoolbox" : "hevc_videotoolbox";
#elif defined(__ANDROID__)
  return c == Codec::H264 ? "h264_mediacodec" : "hevc_mediacodec";
#else
  return c == Codec::H264 ? "h264_vaapi" : "hevc_vaapi";
#endif
}

std::vector<EncoderSpec> encoder_candidates(const Settings& s) {
  std::vector<EncoderSpec> v;
  const bool h264 = s.codec == Codec::H264;
  if (s.encoder == EncoderKind::System) {
    const std::string sys = system_encoder_name(s.codec);
    v.push_back({sys, true, true, sys});
    if (!s.allow_fallback) return v;
  }
  if (h264 && has_encoder("libx264") && s.encoder != EncoderKind::X265) v.push_back({"libx264", false, false, "x264"});
  if (!h264 && has_encoder("libx265") && s.encoder != EncoderKind::X264) v.push_back({"libx265", false, false, "x265"});
#if defined(_WIN32)
  // LGPL builds: the Media Foundation software MFT is the software fallback for H.264.
  if (h264 && s.encoder == EncoderKind::System) v.push_back({"h264_mf", false, false, "h264_mf_software"});
#elif defined(__APPLE__)
  // The same on Apple: VideoToolbox has a software H.264 encoder.
  if (h264 && s.encoder == EncoderKind::System) v.push_back({"h264_videotoolbox", false, false, "h264_videotoolbox_software"});
#endif
  return v;
}

const Availability& encoder_availability() {
  static const Availability a = [] {
    Availability r;
    Settings s;
    s.short_side = 360;
    for (const Codec c : {Codec::H264, Codec::Hevc}) {
      s.codec = c;
      const std::string name = system_encoder_name(c);
      const bool ok = has_encoder(name.c_str()) && try_open(s, 640, 360, {name, true, true, name}, nullptr, 0).empty();
      (c == Codec::H264 ? r.system_h264 : r.system_hevc) = ok;
    }
    r.hardware_h264 = r.system_h264;
    r.x264 = has_encoder("libx264");
    r.x265 = has_encoder("libx265");
#if defined(_WIN32) || defined(__APPLE__)
    // Windows and macOS bring a software H.264 encoder: "system" h264 stays usable via fallback.
    if (!r.system_h264) {
      s.codec = Codec::H264;
      r.system_h264 = try_open(s, 640, 360, {system_encoder_name(Codec::H264), false, false, "software"}, nullptr, 0).empty();
    }
#endif
#if defined(__ANDROID__) || (defined(__APPLE__) && TARGET_OS_IPHONE)
    r.desktop = false;
#endif
    return r;
  }();
  return a;
}

std::string encode_capabilities_json() {
  const Availability& a = encoder_availability();
  using Json = nlohmann::json;
  const auto sys = [](bool ok, bool hw, Codec c) {
    Json j{{"available", ok}, {"hw", hw}, {"name", system_encoder_name(c)}};
    if (!ok) j["reason"] = "init_failed";
    return j;
  };
  const auto soft = [&](bool ok, const char* hint, bool desktop_only) {
    Json j{{"available", ok && (!desktop_only || a.desktop)}, {"hw", false}, {"speedHint", hint}};
    if (!ok) j["reason"] = "encoder_not_in_build";
    else if (desktop_only && !a.desktop) j["reason"] = "desktop_only";
    return j;
  };
  Json e{{"h264", {{"encoders", {{"system", sys(a.system_h264, a.hardware_h264, Codec::H264)}, {"x264", soft(a.x264, "slow", false)}}}}},
         {"hevc", {{"encoders", {{"system", sys(a.system_hevc, a.system_hevc, Codec::Hevc)}, {"x265", soft(a.x265, "very_slow", true)}}}}}};
  return e.dump();
}

Mp4Writer::~Mp4Writer() { close(); }

void Mp4Writer::close() {
  venc_.reset();
  aenc_.reset();
  if (ofmt_ != nullptr) {
    if (ofmt_->pb != nullptr && !(ofmt_->oformat->flags & AVFMT_NOFILE)) avio_closep(&ofmt_->pb);
    avformat_free_context(ofmt_);
    ofmt_ = nullptr;
  }
  header_ = false;
}

ac_result Mp4Writer::open(const std::string& path, const std::string& format, const Settings& s, int32_t w, int32_t h,
                          const EncoderSpec& spec, std::string* message, bool* encoder_failed) {
  *encoder_failed = false;
  close();
  int err = avformat_alloc_output_context2(&ofmt_, nullptr, format.c_str(), path.c_str());
  if (err < 0 || ofmt_ == nullptr) {
    if (message != nullptr) *message = "cannot create container: " + ac::media::av_error_text(err);
    return AC_ERR_IO;
  }
  const int global = (ofmt_->oformat->flags & AVFMT_GLOBALHEADER) != 0 ? 1 : 0;
  // Video.
  int mode = 0;
  if (spec.system) mode = g_force_failure.exchange(0);
  std::string why = mode == 1 ? std::string("forced failure (test)") : try_open(s, w, h, spec, &venc_, global);
  if (!why.empty()) {
    *encoder_failed = true;
    if (message != nullptr) *message = why;
    close();
    return AC_ERR_ENCODER;
  }
  fail_after_ = mode == 2 ? 5 : -1;
  vst_ = avformat_new_stream(ofmt_, nullptr);
  if (vst_ == nullptr || avcodec_parameters_from_context(vst_->codecpar, venc_.get()) < 0) return AC_ERR_NO_MEMORY;
  vst_->time_base = venc_->time_base;
  vst_->avg_frame_rate = venc_->framerate;
  // Audio: AAC LC 48 kHz stereo.
  const AVCodec* aac = avcodec_find_encoder(AV_CODEC_ID_AAC);
  if (aac == nullptr) {
    if (message != nullptr) *message = "AAC encoder missing";
    return AC_ERR_ENCODER;
  }
  aenc_.reset(avcodec_alloc_context3(aac));
  if (!aenc_) return AC_ERR_NO_MEMORY;
  aenc_->sample_fmt = AV_SAMPLE_FMT_FLTP;
  aenc_->sample_rate = s.audio_rate;
  aenc_->ch_layout = AV_CHANNEL_LAYOUT_STEREO;
  aenc_->bit_rate = audio_bitrate(s);
  aenc_->time_base = AVRational{1, s.audio_rate};
  if (global != 0) aenc_->flags |= AV_CODEC_FLAG_GLOBAL_HEADER;
  if ((err = avcodec_open2(aenc_.get(), aac, nullptr)) < 0) {
    if (message != nullptr) *message = "cannot open AAC encoder: " + ac::media::av_error_text(err);
    return AC_ERR_ENCODER;
  }
  ast_ = avformat_new_stream(ofmt_, nullptr);
  if (ast_ == nullptr || avcodec_parameters_from_context(ast_->codecpar, aenc_.get()) < 0) return AC_ERR_NO_MEMORY;
  ast_->time_base = aenc_->time_base;
  aframe_.reset(av_frame_alloc());
  pkt_.reset(av_packet_alloc());
  if (!aframe_ || !pkt_) return AC_ERR_NO_MEMORY;
  aframe_->format = AV_SAMPLE_FMT_FLTP;
  aframe_->sample_rate = s.audio_rate;
  aframe_->nb_samples = aenc_->frame_size > 0 ? aenc_->frame_size : 1024;
  av_channel_layout_copy(&aframe_->ch_layout, &aenc_->ch_layout);
  if (av_frame_get_buffer(aframe_.get(), 0) < 0) return AC_ERR_NO_MEMORY;
  // File.
  if ((err = avio_open(&ofmt_->pb, path.c_str(), AVIO_FLAG_WRITE)) < 0) {
    if (message != nullptr) *message = "cannot create output file: " + ac::media::av_error_text(err);
    return err == AVERROR(ENOSPC) ? AC_ERR_DISK_FULL : AC_ERR_IO;
  }
  AVDictionary* mux = nullptr;
  av_dict_set(&mux, "movflags", "+faststart", 0);
  err = avformat_write_header(ofmt_, &mux);
  av_dict_free(&mux);
  if (err < 0) {
    if (message != nullptr) *message = "cannot write header: " + ac::media::av_error_text(err);
    return AC_ERR_IO;
  }
  header_ = true;
  apend_.clear();
  apts_ = 0;
  vframes_ = 0;
  return AC_OK;
}

ac_result Mp4Writer::drain(AVCodecContext* c, AVStream* st, std::string* message) {
  for (;;) {
    const int r = avcodec_receive_packet(c, pkt_.get());
    if (r == AVERROR(EAGAIN) || r == AVERROR_EOF) return AC_OK;
    if (r < 0) {
      if (message != nullptr) *message = "encoder error: " + ac::media::av_error_text(r);
      return c == venc_.get() ? AC_ERR_ENCODER : AC_ERR_INTERNAL;
    }
    av_packet_rescale_ts(pkt_.get(), c->time_base, st->time_base);
    pkt_->stream_index = st->index;
    const int w = av_interleaved_write_frame(ofmt_, pkt_.get());
    if (w < 0) {
      if (message != nullptr) *message = "write failed: " + ac::media::av_error_text(w);
      return w == AVERROR(ENOSPC) ? AC_ERR_DISK_FULL : AC_ERR_IO;
    }
  }
}

ac_result Mp4Writer::send_video(AVFrame* f, std::string* message) {
  const int r = avcodec_send_frame(venc_.get(), f);
  if (r < 0 && r != AVERROR_EOF) {
    if (message != nullptr) *message = "video encoder error: " + ac::media::av_error_text(r);
    return AC_ERR_ENCODER;
  }
  return drain(venc_.get(), vst_, message);
}

ac_result Mp4Writer::send_audio(AVFrame* f, std::string* message) {
  const int r = avcodec_send_frame(aenc_.get(), f);
  if (r < 0 && r != AVERROR_EOF) {
    if (message != nullptr) *message = "audio encoder error: " + ac::media::av_error_text(r);
    return AC_ERR_INTERNAL;
  }
  return drain(aenc_.get(), ast_, message);
}

ac_result Mp4Writer::write_video(AVFrame* nv12, int64_t index, std::string* message) {
  if (fail_after_ >= 0 && vframes_ >= fail_after_) {
    if (message != nullptr) *message = "forced runtime failure (test)";
    return AC_ERR_ENCODER;
  }
  nv12->pts = index;
  ++vframes_;
  return send_video(nv12, message);
}

ac_result Mp4Writer::write_audio(const float* in, int frames, std::string* message) {
  apend_.insert(apend_.end(), in, in + static_cast<ptrdiff_t>(frames) * 2);
  const int n = aframe_->nb_samples;
  size_t used = 0;
  while (apend_.size() - used >= static_cast<size_t>(n) * 2) {
    if (av_frame_make_writable(aframe_.get()) < 0) return AC_ERR_NO_MEMORY;
    auto* l = reinterpret_cast<float*>(aframe_->data[0]);
    auto* r = reinterpret_cast<float*>(aframe_->data[1]);
    for (int i = 0; i < n; ++i) {
      l[i] = apend_[used + static_cast<size_t>(i) * 2];
      r[i] = apend_[used + static_cast<size_t>(i) * 2 + 1];
    }
    used += static_cast<size_t>(n) * 2;
    aframe_->pts = apts_;
    apts_ += n;
    const ac_result rc = send_audio(aframe_.get(), message);
    if (rc != AC_OK) return rc;
  }
  apend_.erase(apend_.begin(), apend_.begin() + static_cast<ptrdiff_t>(used));
  return AC_OK;
}

ac_result Mp4Writer::finish(std::string* message) {
  // Last partial AAC frame, zero padded.
  if (!apend_.empty()) {
    std::vector<float> pad(static_cast<size_t>(aframe_->nb_samples) * 2 - apend_.size(), 0.0f);
    const int frames = static_cast<int>(pad.size() / 2);
    ac_result rc = write_audio(pad.data(), frames, message);
    if (rc != AC_OK) return rc;
  }
  ac_result rc = send_video(nullptr, message);
  if (rc != AC_OK) return rc;
  if ((rc = send_audio(nullptr, message)) != AC_OK) return rc;
  const int err = av_write_trailer(ofmt_);
  if (err < 0) {
    if (message != nullptr) *message = "cannot finish file: " + ac::media::av_error_text(err);
    return err == AVERROR(ENOSPC) ? AC_ERR_DISK_FULL : AC_ERR_IO;
  }
  close();
  return AC_OK;
}

}  // namespace ac::exporter

#endif
