#include "export/exporter.h"

#if defined(_WIN32) && defined(AC_HAVE_FFMPEG)

#include <algorithm>
#include <cctype>
#include <cstring>
#include <chrono>
#include <filesystem>
#include <memory>
#include <system_error>
#include <vector>

#include <nlohmann/json.hpp>

#include "audio/audio_reader.h"
#include "audio/mixer.h"
#include "export/encoder.h"
#include "gfx/d3d11_compositor.h"
#include "persist/file_io.h"
#include "render/timeline_renderer.h"


namespace ac::exporter {

namespace {

using Clock = std::chrono::steady_clock;
namespace fs = std::filesystem;

void remove_quiet(const fs::path& p) {
  std::error_code ec;
  fs::remove(p, ec);
}

bool ends_with_ci(const std::string& s, const char* suffix) {
  const size_t n = std::strlen(suffix);
  if (s.size() < n) return false;
  for (size_t i = 0; i < n; ++i) {
    if (std::tolower(static_cast<unsigned char>(s[s.size() - n + i])) != suffix[i]) return false;
  }
  return true;
}

}  // namespace

api::TaskOutcome run_export(const ExportJob& job, core::TaskContext& ctx, api::ProgressReporter& progress,
                            const FallbackFn& on_fallback) {
  const auto t_start = Clock::now();
  const Settings& s = job.settings;
  const model::Document& doc = *job.doc;
  int32_t w = 0, h = 0;
  output_size(s, doc.settings.canvas_w, doc.settings.canvas_h, &w, &h);
  int64_t from_fl = 0, to_fl = 0;
  export_range(s, doc.duration_fl(), &from_fl, &to_fl);
  const int64_t frames = frame_count(s, to_fl - from_fl);
  const int64_t first_sample = audio::fl_to_sample(from_fl);
  const int64_t total_samples = audio::fl_to_sample(to_fl - from_fl);
  if (frames <= 0) return {AC_ERR_INVALID_STATE, {}, "the timeline is empty"};

  // GPU.
  std::string msg;
  std::unique_ptr<gfx::D3D11Context> gfx = gfx::D3D11Context::create(0, &msg);
  if (!gfx) return {AC_ERR_GPU, {}, "no D3D11 device: " + msg};
  gfx::Compositor comp;
  if (!comp.init(*gfx, &msg)) return {AC_ERR_GPU, {}, msg};
  std::shared_ptr<gfx::RenderTarget> target = comp.make_target(w, h, false, &msg);
  if (!target) return {AC_ERR_GPU, {}, msg};
  if (ctx.cancelled()) return {AC_ERR_CANCELLED, {}, {}};  // setup is slow (device, encoder): check between steps
  render::TimelineRenderer renderer(*gfx, comp);
  renderer.set_fonts(job.fonts);
  const render::PathResolver resolve = [&job](const model::MediaRef& m) {
    auto it = job.paths.find(m.id);
    return it != job.paths.end() ? it->second : std::string();
  };

  // GPU RGB -> NV12 (BT.709, limited range), planes read back for the encoder.
  gfx::Nv12Converter nv12_conv;
  if (!nv12_conv.init(*gfx, &msg)) return {AC_ERR_GPU, {}, msg};
  media::FramePtr nv12(av_frame_alloc());
  if (!nv12) return {AC_ERR_NO_MEMORY, {}, "frame"};
  nv12->format = AV_PIX_FMT_NV12;
  nv12->width = w;
  nv12->height = h;
  nv12->color_range = AVCOL_RANGE_MPEG;
  nv12->colorspace = AVCOL_SPC_BT709;
  nv12->color_primaries = AVCOL_PRI_BT709;
  nv12->color_trc = AVCOL_TRC_BT709;
  if (av_frame_get_buffer(nv12.get(), 0) < 0) return {AC_ERR_NO_MEMORY, {}, "frame buffer"};

  // Audio graph (same mixer as preview).
  std::map<std::string, std::unique_ptr<audio::FfmpegAudioReader>> readers;
  std::map<std::string, bool> reader_failed;
  const audio::ReaderProvider provider = [&](const model::MediaRef& m) -> audio::SourceReader* {
    auto it = readers.find(m.id);
    if (it != readers.end()) return it->second.get();
    if (reader_failed[m.id]) return nullptr;
    const std::string path = resolve(m);
    std::unique_ptr<audio::FfmpegAudioReader> r;
    std::string e;
    if (path.empty() || audio::FfmpegAudioReader::open(path, &r, &e) != AC_OK) {
      reader_failed[m.id] = true;
      return nullptr;
    }
    return readers.emplace(m.id, std::move(r)).first->second.get();
  };
  audio::Mixer mixer;
  std::vector<float> abuf(static_cast<size_t>(4800) * audio::kChannels);

  const fs::path out_path = persist::u8_path(job.output_path);
  const std::string temp_utf8 = job.output_path + ".part";
  const fs::path temp_path = persist::u8_path(temp_utf8);
  const std::string format = ends_with_ci(job.output_path, ".mov") ? "mov" : "mp4";
  const std::vector<EncoderSpec> cands = encoder_candidates(s);
  if (cands.empty()) return {AC_ERR_ENCODER, {}, "no encoder for these settings"};

  // Time per stage (ms, last attempt) for diagnostics / BE-9.
  double t_render = 0, t_read = 0, t_encode = 0, t_audio = 0;
  const auto lap = [](Clock::time_point& t0) {
    const auto now = Clock::now();
    const double ms = std::chrono::duration<double, std::milli>(now - t0).count();
    t0 = now;
    return ms;
  };
  bool fell_back = false;
  FallbackInfo fb;
  size_t k = 0;
  const auto next_candidate = [&](const std::string& stage, const std::string& reason, const std::string& why) {
    if (k + 1 >= cands.size()) return false;
    if (!fell_back) {
      fb = {encoder_label(s.encoder), cands[k].label, cands[k + 1].label, stage, reason, why};
      fell_back = true;
      if (on_fallback) on_fallback(fb);
    } else {
      fb.used = cands[k + 1].label;
    }
    ++k;
    return true;
  };

  for (;;) {
    Mp4Writer wr;
    bool encoder_failed = false;
    if (ctx.cancelled()) return {AC_ERR_CANCELLED, {}, {}};
    ac_result rc = wr.open(temp_utf8, format, s, w, h, cands[k], &msg, &encoder_failed);
    if (rc == AC_OK && ctx.cancelled()) {
      wr.close();
      remove_quiet(temp_path);
      return {AC_ERR_CANCELLED, {}, {}};
    }
    if (rc != AC_OK) {
      wr.close();
      remove_quiet(temp_path);
      if (encoder_failed && next_candidate("init", "init_failed", msg)) continue;
      return {rc, {}, msg};
    }
    mixer.limiter().reset();
    t_render = t_read = t_encode = t_audio = 0;
    int64_t audio_done = 0;
    bool runtime_failed = false;
    const auto write_audio_until = [&](int64_t end) -> ac_result {
      while (audio_done < end) {
        const int n = static_cast<int>(std::min<int64_t>(4800, end - audio_done));
        mixer.mix(doc, first_sample + audio_done, n, abuf.data(), provider);
        const ac_result r = wr.write_audio(abuf.data(), n, &msg);
        if (r != AC_OK) return r;
        audio_done += n;
      }
      return AC_OK;
    };
    for (int64_t i = 0; i < frames; ++i) {
      if (ctx.cancelled()) {
        wr.close();
        remove_quiet(temp_path);
        return {AC_ERR_CANCELLED, {}, {}};
      }
      auto tl = Clock::now();
      renderer.render(doc, from_fl + frame_time_fl(s, i), *target, resolve, false, nullptr);
      t_render += lap(tl);
      if (av_frame_make_writable(nv12.get()) < 0) return {AC_ERR_NO_MEMORY, {}, "frame"};
      const bool read_ok = nv12_conv.convert(*target, nv12.get(), &msg);
      t_read += lap(tl);
      if (!read_ok) {
        wr.close();
        remove_quiet(temp_path);
        return {AC_ERR_GPU, {}, msg};
      }
      rc = wr.write_video(nv12.get(), i, &msg);
      t_encode += lap(tl);
      if (rc == AC_OK) {
        rc = write_audio_until(std::min(total_samples, audio::fl_to_sample(frame_time_fl(s, i + 1))));
      }
      t_audio += lap(tl);
      if (rc == AC_ERR_ENCODER) {
        runtime_failed = true;
        break;
      }
      if (rc != AC_OK) {
        wr.close();
        remove_quiet(temp_path);
        return {rc, {}, msg};
      }
      const double p = static_cast<double>(i + 1) / static_cast<double>(frames);
      const double elapsed = std::chrono::duration<double, std::milli>(Clock::now() - t_start).count();
      const int64_t eta = p >= 0.05 ? static_cast<int64_t>(elapsed / p * (1.0 - p)) : -1;
      progress.report(p, eta, nlohmann::json{{"frame", i + 1}, {"frames", frames}}.dump());
    }
    if (!runtime_failed) {
      rc = write_audio_until(total_samples);
      if (rc == AC_OK) rc = wr.finish(&msg);
      if (rc == AC_ERR_ENCODER) runtime_failed = true;
      else if (rc != AC_OK) {
        wr.close();
        remove_quiet(temp_path);
        return {rc, {}, msg};
      }
    }
    if (runtime_failed) {
      wr.close();
      remove_quiet(temp_path);
      // SPS/PPS change: start the file again with the next encoder.
      if (next_candidate("runtime", "encode_error", msg)) {
        progress.report(0.0, -1, nlohmann::json{{"frame", 0}, {"frames", frames}}.dump());
        continue;
      }
      return {AC_ERR_ENCODER, {}, msg};
    }
    break;
  }

  std::error_code ec;
  fs::rename(temp_path, out_path, ec);
  if (ec) {
    remove_quiet(temp_path);
    return {AC_ERR_IO, {}, "cannot rename the finished file: " + ec.message()};
  }
  const auto bytes = static_cast<int64_t>(fs::file_size(out_path, ec));
  nlohmann::json enc{{"requested", encoder_label(s.encoder)}, {"used", cands[k].label}, {"fallback", fell_back}};
  if (fell_back) {
    enc["failed"] = fb.failed;
    enc["fallbackStage"] = fb.stage;
    enc["fallbackReason"] = fb.reason;
  }
  nlohmann::json out{{"path", job.output_path},
                     {"bytes", ec ? 0 : bytes},
                     {"durationFl", to_fl - from_fl},
                     {"frames", frames},
                     {"width", w},
                     {"height", h},
                     {"elapsedMs", std::chrono::duration_cast<std::chrono::milliseconds>(Clock::now() - t_start).count()},
                     {"encoder", enc},
                     {"stagesMs", {{"render", std::lround(t_render)}, {"nv12Readback", std::lround(t_read)}, {"encode", std::lround(t_encode)},
                                   {"audio", std::lround(t_audio)}}}};
  return {AC_OK, out.dump(), {}};
}

}  // namespace ac::exporter

#endif
