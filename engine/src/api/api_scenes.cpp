// Volume keyframes and music level by scene (F-071): ac_music_scene_analyze_start,
// ac_clip_sample_volume_keyframes.
#include <algorithm>
#include <chrono>
#include <functional>
#include <map>
#include <memory>
#include <string>
#include <thread>
#include <utility>
#include <vector>

#include "api/api_util.h"
#include "api/asr_service.h"
#include "api/engine_impl.h"
#include "api/project_impl.h"
#include "asr/speech.h"
#include "autocut_engine.h"
#include "model/scenes.h"
#include "model/volume_curve.h"

#if defined(AC_HAVE_FFMPEG)
#include "audio/mono_source.h"
#endif

using ac::api::guard;
using ac::api::set_error;
using Json = nlohmann::json;

namespace ac::api {
namespace {

struct MediaJob {  // one file and what is wanted of it
  std::string path;  // empty: offline
  std::string fingerprint;
  int64_t media_fl = 0;
  std::vector<asr::TimeRange> wanted;
  std::vector<asr::TimeRange> there;  // F-073: parts of the media in the project; empty = all
  asr::KnownSpeech known;
};

struct SceneJob {
  model::DocumentPtr doc;  // keeps the clips of `parts` alive
  model::SceneMode mode = model::SceneMode::Voice;
  std::string signature;
  std::vector<model::SpeechPart> parts;
  std::map<model::Id, MediaJob> media;
};

// Listens to what is not known yet of one file.
TaskOutcome scan_media(ac_engine* engine, MediaJob& m, const std::string& bundle_version, asr::SpeechDetector& detector,
                       const core::CancelToken& cancel, const std::function<void(int64_t)>& done, std::string* skipped) {
#if defined(AC_HAVE_FFMPEG)
  std::unique_ptr<audio::FfmpegAudioReader> reader;
  std::string message;
  if (audio::FfmpegAudioReader::open(m.path, &reader, &message) != AC_OK) {
    *skipped = "unreadable";
    return {};
  }
  // A partial file is silent where the media is missing: that is no answer.
  std::vector<asr::TimeRange> there;
  int64_t a = 0, b = 0;
  for (int64_t pos = 0; reader->part_at(pos, &a, &b); pos = b) {
    const bool open_end = b >= INT64_MAX / audio::kFlicksPerSample;
    there.push_back({audio::sample_to_fl(a), open_end ? INT64_MAX : audio::sample_to_fl(b)});
    if (open_end) break;
  }
  const std::vector<asr::TimeRange> todo = asr::intersection(m.known.missing, asr::joined(std::move(there)));
  audio::MonoSource source(std::move(reader));
  const asr::SpeechScan scan = asr::scan_speech(
      todo, m.media_fl,
      [&](int64_t pos, int64_t count, float* out) { return source.read(pos, count, out, cancel); }, detector,
      &engine->asr->store(), bundle_version, m.fingerprint, cancel, done,
      std::clamp(static_cast<int>(std::thread::hardware_concurrency()) / 2, 1, 4));
  if (scan.code == AC_ERR_DECODER) {
    *skipped = "unreadable";
    return {};
  }
  if (scan.code != AC_OK) return {scan.code, std::string(), scan.message};
  m.known.speech.insert(m.known.speech.end(), scan.speech.begin(), scan.speech.end());
  m.known.speech = asr::joined(std::move(m.known.speech));
  m.known.activity = m.known.activity || !todo.empty();
  return {};
#else
  (void)engine, (void)m, (void)bundle_version, (void)detector, (void)cancel, (void)done, (void)skipped;
  return {AC_ERR_NOT_IMPLEMENTED, std::string(), "engine built without FFmpeg"};
#endif
}

TaskOutcome analyze(ac_engine* engine, SceneJob& job, core::TaskContext& ctx, ProgressReporter& progress) {
  const asr::BundleInfo bundle = asr::check_bundle(engine->asr->bundle_dir());
  int64_t total = 0;
  std::map<model::Id, std::string> skipped;
  for (auto& [id, m] : job.media) {
    if (ctx.cancelled()) return {AC_ERR_CANCELLED, std::string(), "cancelled"};
    m.wanted = asr::joined(std::move(m.wanted));
    if (!m.there.empty()) m.wanted = asr::intersection(m.wanted, asr::joined(m.there));
    m.known = asr::known_speech(engine->asr->store(), bundle.version, m.fingerprint, m.wanted);
    if (m.known.missing.empty()) continue;
    if (m.path.empty()) {
      skipped[id] = "offline";
      continue;
    }
    for (const asr::TimeRange& r : m.known.missing) total += r.b - r.a;
  }
  if (total > 0) {
    std::string message = bundle.reason;
    std::shared_ptr<asr::SpeechDetector> detector;
    if (bundle.available) detector = engine->asr->detector(&message);
    if (!detector) return {AC_ERR_MODEL_MISSING, std::string(), "model_missing: " + message};
    const std::string stage = Json{{"stage", "scanning"}}.dump();
    const auto started = std::chrono::steady_clock::now();
    progress.report(0.0, -1, stage);
    int64_t before = 0;
    for (auto& [id, m] : job.media) {
      if (m.known.missing.empty() || m.path.empty()) continue;
      int64_t here = 0;
      for (const asr::TimeRange& r : m.known.missing) here += r.b - r.a;
      std::string why;
      const TaskOutcome out = scan_media(
          engine, m, bundle.version, *detector, ctx.token(),
          [&](int64_t fl) {
            const double part = static_cast<double>(before + fl) / static_cast<double>(total);
            const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - started).count();
            progress.report(part, part > 0 ? static_cast<int64_t>(ms * (1 - part) / part) : -1, stage);
          },
          &why);
      if (ctx.cancelled()) return {AC_ERR_CANCELLED, std::string(), "cancelled"};
      if (out.code != AC_OK) return out;
      if (!why.empty()) skipped[id] = why;
      before += here;
    }
  }

  std::vector<model::SourceRange> speech;
  bool transcript = false, activity = false;
  for (const auto& [id, m] : job.media) {
    transcript = transcript || m.known.transcript;
    activity = activity || m.known.activity;
  }
  Json not_heard = Json::array();
  std::string last;
  for (const model::SpeechPart& p : job.parts) {
    const MediaJob& m = job.media.at(p.media->id);
    for (const asr::TimeRange& r : asr::intersection(m.known.speech, {{p.source.start_fl, p.source.end_fl}}))
      speech.push_back({model::timeline_position(*p.clip, r.a), model::timeline_position(*p.clip, r.b)});
    const auto why = skipped.find(p.media->id);
    if (why == skipped.end() || p.clip->id == last) continue;
    last = p.clip->id;
    not_heard.push_back(Json{{"clipId", p.clip->id}, {"reason", why->second}});
  }
  Json scenes = Json::array();
  for (const model::Scene& s : model::build_scenes(*job.doc, job.mode, std::move(speech)))
    scenes.push_back(Json{{"startFl", s.start_fl}, {"endFl", s.end_fl}, {"kind", s.kind}, {"source", s.user ? "user" : "auto"}});
  const char* from = transcript && activity ? "mixed" : transcript ? "transcript" : activity ? "vad" : "none";
  return {AC_OK,
          Json{{"signature", job.signature},
               {"speechSource", from},
               {"scenes", std::move(scenes)},
               {"cutsFl", model::scene_cuts(*job.doc)},
               {"skipped", std::move(not_heard)}}
              .dump(),
          std::string()};
}

}  // namespace
}  // namespace ac::api

extern "C" {

AC_API ac_result ac_music_scene_analyze_start(ac_project* project, const char* params_json, ac_task_id* out_task) {
  return guard(__func__, [&]() -> ac_result {
    if (out_task != nullptr) *out_task = 0;
    if (!ac::api::is_live_project(project) || out_task == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_music_scene_analyze_start: invalid project or out_task");
    const Json in = params_json == nullptr ? Json() : Json::parse(params_json, nullptr, false);
    auto job = std::make_shared<ac::api::SceneJob>();
    if (!in.is_object() || !in.contains("mode") || !in["mode"].is_string() ||
        !ac::model::scene_mode_from(in["mode"].get<std::string>(), &job->mode))
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_params: mode must be voice or scenes");
    job->doc = project->session->snapshot();
    if (job->doc->main_track().items.empty()) return set_error(AC_ERR_INVALID_STATE, "no_main_clip: the main track is empty");
    job->signature = ac::model::scene_signature(*job->doc, job->mode);
    job->parts = ac::model::speech_parts(*job->doc);
    for (const ac::model::SpeechPart& p : job->parts) {
      const auto [it, fresh] = job->media.try_emplace(p.media->id);
      ac::api::MediaJob& m = it->second;
      m.wanted.push_back({p.source.start_fl, p.source.end_fl});
      if (!fresh) continue;
      const auto status = project->runtime->resolve(p.media->locator);
      if (status.status == "online") m.path = status.resolved_path;
      m.fingerprint = p.media->fingerprint;
      m.media_fl = p.media->duration_fl;
      for (const ac::model::SourceRange& r : p.media->partial) m.there.push_back({r.start_fl, r.end_fl});
    }
    ac_engine* engine = project->engine;
    const ac_task_id id = engine->start_task(
        "scenes", ac::core::TaskPriority::User,
        [engine, job](ac::core::TaskContext& ctx, ac::api::ProgressReporter& progress) {
          return ac::api::analyze(engine, *job, ctx, progress);
        });
    if (id == 0) return set_error(AC_ERR_INVALID_STATE, "ac_music_scene_analyze_start: engine is shutting down");
    *out_task = id;
    return AC_OK;
  });
}

AC_API ac_result ac_clip_sample_volume_keyframes(ac_project* project, const char* clip_id, int64_t t0, int64_t t1, int32_t count,
                                                 float* gains_out) {
  return guard(__func__, [&]() -> ac_result {
    if (!ac::api::is_live_project(project) || clip_id == nullptr || gains_out == nullptr || count < 1 || t1 < t0)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_clip_sample_volume_keyframes: invalid argument");
    const ac::model::DocumentPtr doc = project->session->snapshot();
    const ac::model::Clip* c = doc->clip(clip_id);
    if (c == nullptr) return set_error(AC_ERR_NOT_FOUND, "clip_not_found: %s", clip_id);
    if (!ac::model::has_sound(*doc, *c)) return set_error(AC_ERR_INVALID_ARGUMENT, "no_audio: %s has no sound", clip_id);
    if (!c->audio.curve || !c->audio.curve->enabled) {
      std::fill(gains_out, gains_out + count, 1.0f);
      return AC_OK;
    }
    ac::model::CurveReader curve(c->audio.curve->points);
    const double step = count > 1 ? static_cast<double>(t1 - t0) / (count - 1) : 0.0;
    for (int32_t i = 0; i < count; ++i) {
      const int64_t t = t0 + static_cast<int64_t>(step * i);
      gains_out[i] = static_cast<float>(curve.at(ac::model::source_position(*c, t)));
    }
    return AC_OK;
  });
}

}  // extern "C"
