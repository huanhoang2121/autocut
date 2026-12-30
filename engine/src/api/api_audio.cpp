// Sound outside the timeline: listening to a file (F-018) and the voice
// recorder (F-020).
#include <algorithm>
#include <filesystem>
#include <map>
#include <memory>
#include <mutex>
#include <set>
#include <string>
#include <system_error>

#include <nlohmann/json.hpp>

#include "api/api_util.h"
#include "api/engine_impl.h"
#include "api/preview_internal.h"
#include "api/project_impl.h"
#include "api/recorder_api.h"
#include "audio/audio_input.h"
#include "audio/mixer.h"
#include "audio/recorder.h"
#include "audio/recording_store.h"
#include "autocut_engine.h"
#include "core/flicks.h"
#include "media/audio_extract.h"
#include "media/remux.h"

using ac::api::guard;
using ac::api::set_error;
using Json = nlohmann::json;
namespace fs = std::filesystem;

struct ac_recorder {
  ac_project* project = nullptr;  // null once the project was closed
  std::shared_ptr<ac::audio::Recorder> impl;
};

namespace {

std::mutex& registry_mutex() {
  static std::mutex m;
  return m;
}
std::set<ac_recorder*>& registry() {
  static std::set<ac_recorder*> s;
  return s;
}

// Checks a handle; `impl` keeps the recorder alive during the call.
ac_result find(const char* fn, ac_recorder* handle, std::shared_ptr<ac::audio::Recorder>* impl, ac_project** project) {
  std::lock_guard<std::mutex> lock(registry_mutex());
  if (handle == nullptr || registry().count(handle) == 0)
    return set_error(AC_ERR_INVALID_ARGUMENT, "%s: invalid recorder handle", fn);
  if (handle->project == nullptr)
    return set_error(AC_ERR_INVALID_STATE, "%s: the project of this recorder was closed", fn);
  *impl = handle->impl;
  if (project != nullptr) *project = handle->project;
  return AC_OK;
}

ac_result store_json(const Json& j, char** out, const char* fn) {
  char* s = ac::api::dup_cstring(j.dump(-1, ' ', false, Json::error_handler_t::replace));
  if (s == nullptr) return set_error(AC_ERR_NO_MEMORY, "%s: out of memory", fn);
  *out = s;
  return AC_OK;
}

fs::path project_dir(const ac_project* project) { return ac::persist::u8_path(project->dir); }

std::string active_recording(const ac_project* project) {
  std::lock_guard<std::mutex> lock(registry_mutex());
  for (ac_recorder* r : registry())
    if (r->project == project && r->impl) return r->impl->active_id();
  return {};
}

bool uses(const ac::model::Document& doc, const std::string& recording_id) {
  for (const auto& m : doc.media)
    if (m->extra.is_object() && m->extra.value("recordingId", Json()) == recording_id) return true;
  return false;
}

}  // namespace

namespace ac::api {

void detach_recorders_of(ac_project* project) {
  std::vector<std::shared_ptr<audio::Recorder>> closing;  // destroyed without the lock
  std::lock_guard<std::mutex> lock(registry_mutex());
  for (ac_recorder* r : registry()) {
    if (r->project != project) continue;
    closing.push_back(std::move(r->impl));
    r->impl.reset();
    r->project = nullptr;
  }
}

Json pending_recordings(ac_project* project) {
  std::set<std::string> skip{active_recording(project)};
  const model::DocumentPtr doc = project->session->snapshot();
  for (const auto& m : doc->media) {
    const Json id = m->extra.is_object() ? m->extra.value("recordingId", Json()) : Json();
    if (id.is_string()) skip.insert(id.get<std::string>());
  }
  Json out = Json::array();
  for (const auto& r : audio::list_recordings(project_dir(project), skip))
    out.push_back(Json{{"recordingId", r.id}, {"atFl", r.at_fl}, {"durationFl", r.duration_fl()}});
  return out;
}

Json recording_for_command(ac_project* project, const std::string& recording_id) {
  if (!audio::valid_recording_id(recording_id) || recording_id == active_recording(project)) return nullptr;
  return audio::recording_media(project_dir(project), recording_id);
}

size_t adopt_recordings(ac_project* project) {
  size_t missing = 0;
  const fs::path dir = project_dir(project);
  const model::DocumentPtr doc = project->session->snapshot();
  for (const auto& m : doc->media) {
    const Json id = m->extra.is_object() ? m->extra.value("recordingId", Json()) : Json();
    if (!id.is_string() || !audio::valid_recording_id(id.get<std::string>())) continue;
    const fs::path to = audio::recording_path(dir, id.get<std::string>());
    std::error_code ec;
    if (fs::exists(to, ec)) continue;
    const Json absolute = m->locator.value("absolute", Json());
    const fs::path from = absolute.is_string() ? persist::u8_path(absolute.get<std::string>()) : fs::path();
    // Only a recording under its own name, never another file of the machine.
    if (from.filename() == to.filename() && fs::is_regular_file(from, ec)) {
      fs::create_directories(to.parent_path(), ec);
      if (fs::copy_file(from, to, ec)) continue;
      std::error_code ignored;
      fs::remove(to, ignored);  // half a copy
    }
    ++missing;
  }
  return missing;
}

audio::Recorder* recorder_of(ac_recorder* recorder) {
  std::lock_guard<std::mutex> lock(registry_mutex());
  return registry().count(recorder) != 0 ? recorder->impl.get() : nullptr;
}

}  // namespace ac::api

extern "C" {

// --- Listening to a file ----------------------------------------------------------

AC_API ac_result ac_audition_play(ac_engine* engine, const char* locator, int64_t start) {
  return guard(__func__, [&]() -> ac_result {
    if (!ac::api::is_live_engine(engine) || locator == nullptr || *locator == '\0' || start < 0)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_audition_play: invalid engine, locator or start");
    std::error_code ec;
    if (!fs::is_regular_file(ac::persist::u8_path(locator), ec))
      return set_error(AC_ERR_NOT_FOUND, "media_not_found: %s", locator);
    if (!engine->audition.play(locator, start))
      return set_error(AC_ERR_NOT_IMPLEMENTED, "ac_audition_play: engine built without FFmpeg");
    return AC_OK;
  });
}

AC_API ac_result ac_audition_stop(ac_engine* engine) {
  return guard(__func__, [&]() -> ac_result {
    if (!ac::api::is_live_engine(engine)) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_audition_stop: invalid engine");
    engine->audition.stop();
    return AC_OK;
  });
}

AC_API ac_result ac_audition_get(ac_engine* engine, char** out_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_json != nullptr) *out_json = nullptr;
    if (!ac::api::is_live_engine(engine) || out_json == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_audition_get: invalid engine or out_json");
    const ac::audio::Audition::State s = engine->audition.state();
    Json j{{"playing", s.playing}, {"positionFl", s.position_fl}, {"durationFl", s.duration_fl}};
    if (!s.error.empty()) j["error"] = s.error;
    return store_json(j, out_json, "ac_audition_get");
  });
}

// --- Sound of a file as a file (F-058) ------------------------------------------------

AC_API ac_result ac_audio_extract_start(ac_engine* engine, const char* params_json, ac_task_id* out_task) {
  return guard(__func__, [&]() -> ac_result {
    if (out_task != nullptr) *out_task = 0;
    if (!ac::api::is_live_engine(engine) || params_json == nullptr || out_task == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_audio_extract_start: invalid engine, params or out_task");
#if defined(AC_HAVE_FFMPEG)
    const Json in = Json::parse(params_json, nullptr, false);
    if (!in.is_object()) return set_error(AC_ERR_INVALID_ARGUMENT, "bad_params: not a JSON object");
    ac::media::ExtractRequest req;
    try {
      req.locator = in.at("locator").get<std::string>();
      req.start_fl = in.at("startFl").get<int64_t>();
      req.end_fl = in.at("endFl").get<int64_t>();
      req.fade_in_fl = in.value("fadeInFl", int64_t{0});
      req.fade_out_fl = in.value("fadeOutFl", int64_t{0});
      req.out_path = in.at("outPath").get<std::string>();
    } catch (const nlohmann::json::exception& e) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_params: %s", e.what());
    }
    if (req.locator.empty() || req.out_path.empty())
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_params: empty locator or outPath");
    if (req.start_fl < 0 || req.end_fl < req.start_fl || req.end_fl - req.start_fl < ac::media::kMinExtractFl ||
        req.end_fl - req.start_fl > ac::media::kMaxExtractFl)
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_range: 1 second to 60 minutes");
    if (std::min(req.fade_in_fl, req.fade_out_fl) < 0 ||
        std::max(req.fade_in_fl, req.fade_out_fl) > ac::media::kMaxExtractFadeFl)
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_range: fades of 0 to 5 seconds");
    const ac_task_id id = engine->start_task(
        "audio.extract", ac::core::TaskPriority::User,
        [req = std::move(req)](ac::core::TaskContext& ctx, ac::api::ProgressReporter& progress) {
          ac::media::ExtractOutcome o =
              ac::media::extract_audio(req, ctx.token(), [&](double p) { progress.report(p); });
          return ac::api::TaskOutcome{o.code, std::move(o.json), std::move(o.message)};
        });
    if (id == 0) return set_error(AC_ERR_INVALID_STATE, "ac_audio_extract_start: engine is shutting down");
    *out_task = id;
    return AC_OK;
#else
    return set_error(AC_ERR_NOT_IMPLEMENTED, "ac_audio_extract_start: engine built without FFmpeg");
#endif
  });
}

// --- Picture and sound of two files in one (F-062) --------------------------------------

AC_API ac_result ac_media_remux_start(ac_engine* engine, const char* inputs_json, const char* output_path,
                                      ac_task_id* out_task) {
  return guard(__func__, [&]() -> ac_result {
    if (out_task != nullptr) *out_task = 0;
    if (!ac::api::is_live_engine(engine) || inputs_json == nullptr || output_path == nullptr || out_task == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_media_remux_start: invalid engine, inputs, output or out_task");
#if defined(AC_HAVE_FFMPEG)
    ac::media::RemuxRequest req;
    req.out_path = output_path;
    const Json in = Json::parse(inputs_json, nullptr, false);
    if (in.is_array())
      for (const Json& i : in)
        if (i.is_string() && !i.get_ref<const std::string&>().empty()) req.inputs.push_back(i.get<std::string>());
    if (!in.is_array() || req.inputs.empty() || req.inputs.size() > 2 || req.inputs.size() != in.size() || req.out_path.empty())
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_params: one or two input files and an output path");
    const ac_task_id id = engine->start_task(
        "media.remux", ac::core::TaskPriority::User,
        [req = std::move(req)](ac::core::TaskContext& ctx, ac::api::ProgressReporter& progress) {
          ac::media::RemuxOutcome o = ac::media::remux_media(req, ctx.token(), [&](double p) { progress.report(p); });
          return ac::api::TaskOutcome{o.code, std::move(o.json), std::move(o.message)};
        });
    if (id == 0) return set_error(AC_ERR_INVALID_STATE, "ac_media_remux_start: engine is shutting down");
    *out_task = id;
    return AC_OK;
#else
    return set_error(AC_ERR_NOT_IMPLEMENTED, "ac_media_remux_start: engine built without FFmpeg");
#endif
  });
}

// --- Voice recorder -----------------------------------------------------------------

AC_API ac_result ac_audio_inputs(ac_engine* engine, char** out_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_json != nullptr) *out_json = nullptr;
    if (!ac::api::is_live_engine(engine) || out_json == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_audio_inputs: invalid engine or out_json");
    const ac::audio::InputList list = ac::audio::list_inputs();
    Json inputs = Json::array();
    for (const auto& i : list.inputs)
      inputs.push_back(Json{{"id", i.id}, {"name", i.name}, {"isDefault", i.is_default}, {"bluetooth", i.bluetooth}});
    return store_json(Json{{"inputs", std::move(inputs)}, {"access", list.access}}, out_json, "ac_audio_inputs");
  });
}

AC_API ac_result ac_recorder_open(ac_project* project, const char* config_json, ac_recorder** out_recorder) {
  return guard(__func__, [&]() -> ac_result {
    if (out_recorder != nullptr) *out_recorder = nullptr;
    if (!ac::api::is_live_project(project) || out_recorder == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_recorder_open: invalid project or out_recorder");
    const Json cfg = config_json == nullptr || *config_json == '\0' ? Json::object() : Json::parse(config_json, nullptr, false);
    const Json device = cfg.is_object() ? cfg.value("deviceId", Json("")) : Json();
    if (!device.is_string()) return set_error(AC_ERR_INVALID_ARGUMENT, "bad_json: config must be {\"deviceId\":\"..\"}");
    {
      // One microphone at a time in the whole app.
      std::lock_guard<std::mutex> lock(registry_mutex());
      for (ac_recorder* r : registry())
        if (r->impl) return set_error(AC_ERR_BUSY, "mic_busy: another recorder is open");
    }
    std::string reason, detail;
    auto handle = std::make_unique<ac_recorder>();
    handle->project = project;
    handle->impl = ac::audio::Recorder::open(project_dir(project), device.get<std::string>(), &reason, &detail);
    if (!handle->impl) {
      const ac_result code = reason == "mic_busy" ? AC_ERR_BUSY : reason == "no_mic" ? AC_ERR_NOT_FOUND : AC_ERR_INVALID_STATE;
      return set_error(code, "%s: %s", reason.c_str(), detail.c_str());
    }
    std::lock_guard<std::mutex> lock(registry_mutex());
    registry().insert(handle.get());
    *out_recorder = handle.release();
    return AC_OK;
  });
}

AC_API void ac_recorder_close(ac_recorder* recorder) {
  ac::api::guard_void(__func__, [&] {
    if (recorder == nullptr) return;
    {
      std::lock_guard<std::mutex> lock(registry_mutex());
      if (registry().erase(recorder) == 0) {
        set_error(AC_ERR_INVALID_ARGUMENT, "ac_recorder_close: invalid recorder handle");
        return;
      }
    }
    delete recorder;
  });
}

AC_API ac_result ac_recorder_start(ac_recorder* recorder, ac_preview* preview, const char* params_json) {
  return guard(__func__, [&]() -> ac_result {
    std::shared_ptr<ac::audio::Recorder> impl;
    ac_project* project = nullptr;
    const ac_result found = find("ac_recorder_start", recorder, &impl, &project);
    if (found != AC_OK) return found;
    const Json in = params_json == nullptr ? Json() : Json::parse(params_json, nullptr, false);
    if (!in.is_object() || !in.value("atFl", Json()).is_number_integer())
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_params: need {\"atFl\":..,\"playProject\":..,\"maxFl\":..}");
    const Json play = in.value("playProject", Json(false)), longest = in.value("maxFl", Json());
    if (!play.is_boolean() || !(longest.is_null() || (longest.is_number_integer() && longest.get<int64_t>() > 0)))
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_params: playProject is true/false, maxFl above 0");

    // On the frame grid, like the clip made from it.
    const ac::model::DocumentPtr doc = project->session->snapshot();
    ac::audio::Recorder::Params p;
    p.at_fl = ac::core::snap_to_frame(std::max<int64_t>(0, in["atFl"].get<int64_t>()), doc->settings.fps,
                                      ac::core::Rounding::Nearest);
    if (!longest.is_null())
      p.max_frames = std::clamp<int64_t>(ac::audio::fl_to_sample(longest.get<int64_t>()), 1, ac::audio::kMaxRecordingFrames);
    ac_result preview_rc = AC_OK;
    if (preview != nullptr) {
      const bool sound = play.get<bool>();
      p.begin = [&preview_rc, preview, project, at = p.at_fl, sound] {
        preview_rc = ac::api::preview_begin_recording(preview, project, at, sound);
      };
      p.origin = [preview](int64_t* ns) { return ac::api::preview_recording_origin(preview, ns); };
      p.ended = [preview] { ac::api::preview_end_recording(preview); };
    }
    const ac::persist::IoStatus st = impl->start(std::move(p));
    if (!st.ok()) return set_error(st.code, "%s", st.message.c_str());
    if (preview_rc != AC_OK) {
      const std::string why = ac::api::last_error();
      ac::audio::Recorder::Result dropped;
      if (impl->stop(&dropped).ok()) {
        std::error_code ec;
        fs::remove(ac::audio::recording_path(project_dir(project), dropped.id), ec);
      }
      return set_error(preview_rc, "%s", why.c_str());
    }
    return AC_OK;
  });
}

AC_API ac_result ac_recorder_stop(ac_recorder* recorder, char** out_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_json != nullptr) *out_json = nullptr;
    std::shared_ptr<ac::audio::Recorder> impl;
    const ac_result found = find("ac_recorder_stop", recorder, &impl, nullptr);
    if (found != AC_OK) return found;
    if (out_json == nullptr) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_recorder_stop: out_json is NULL");
    ac::audio::Recorder::Result r;
    const ac::persist::IoStatus st = impl->stop(&r);
    if (!st.ok()) return set_error(st.code, "%s", st.message.c_str());
    return store_json(Json{{"recordingId", r.id},
                           {"atFl", r.at_fl},
                           {"durationFl", ac::audio::sample_to_fl(r.frames)},
                           {"peakDb", r.peak_db},
                           {"reason", static_cast<int32_t>(r.reason)}},
                      out_json, "ac_recorder_stop");
  });
}

AC_API ac_result ac_recorder_get(ac_recorder* recorder, ac_recorder_status* out) {
  return guard(__func__, [&]() -> ac_result {
    std::shared_ptr<ac::audio::Recorder> impl;
    const ac_result found = find("ac_recorder_get", recorder, &impl, nullptr);
    if (found != AC_OK) return found;
    if (out == nullptr || out->struct_size < sizeof(ac_recorder_status))
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_recorder_get: out (struct_size) required");
    const ac::audio::Recorder::Status s = impl->status();
    out->state = static_cast<int32_t>(s.state);
    out->elapsed = s.elapsed_fl;
    out->peak_db = s.peak_db;
    out->reason = static_cast<int32_t>(s.reason);
    return AC_OK;
  });
}

AC_API ac_result ac_recording_discard(ac_project* project, const char* recording_id) {
  return guard(__func__, [&]() -> ac_result {
    if (!ac::api::is_live_project(project) || recording_id == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_recording_discard: invalid project or recording_id");
    const std::string id = recording_id;
    std::error_code ec;
    if (!ac::audio::valid_recording_id(id) || id == active_recording(project) ||
        !fs::is_regular_file(ac::audio::recording_path(project_dir(project), id), ec))
      return set_error(AC_ERR_NOT_FOUND, "recording_not_found: %s", recording_id);
    if (uses(*project->session->snapshot(), id))
      return set_error(AC_ERR_INVALID_STATE, "recording_in_use: undo voice.add first");
    // Redoing voice.add would bring back a clip without its file.
    project->session->drop_redo_if([&](const ac::model::Document& d) { return uses(d, id); });
    if (!fs::remove(ac::audio::recording_path(project_dir(project), id), ec) || ec)
      return set_error(AC_ERR_IO, "io_error: cannot delete the recording: %s", ac::persist::error_text(ec.value()).c_str());
    return AC_OK;
  });
}

}  // extern "C"
