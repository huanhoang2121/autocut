// Automatic talkshow editing (F-063): ac_talkshow_* and what talkshow.build
// needs from the engine.
#include <algorithm>
#include <chrono>
#include <cmath>
#include <memory>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

#include "api/api_util.h"
#include "api/asr_service.h"
#include "api/engine_impl.h"
#include "api/project_impl.h"
#include "api/talkshow_api.h"
#include "api/text_api.h"
#include "autocut_engine.h"
#include "model/captions.h"
#include "model/editor.h"
#include "model/talkshow.h"
#include "talkshow/analysis.h"
#include "talkshow/rules.h"
#include "text/text_layer.h"

#if defined(AC_HAVE_FFMPEG)
#include "audio/mono_source.h"
#endif

using ac::api::guard;
using ac::api::set_error;
using Json = nlohmann::json;

namespace ac::api {

std::shared_ptr<const talkshow::Known> AsrService::live(const std::string& fingerprint) {
  const std::string version = asr::check_bundle(bundle_dir_).version;
  const auto stamp = [&] {
    std::string s = version + "|" + fingerprint;
    for (const auto& file : {store_.file(version, fingerprint), talkshow::measures_file(store_, version, fingerprint)}) {
      std::error_code ec;
      const auto size = std::filesystem::file_size(file, ec);
      s += ec ? "|-" : "|" + std::to_string(size) + "@" + std::to_string(static_cast<long long>(std::filesystem::last_write_time(file, ec).time_since_epoch().count()));
    }
    return s;
  };
  std::lock_guard<std::mutex> lock(live_mutex_);
  if (!live_ || live_stamp_ != stamp()) {
    live_ = std::make_shared<const talkshow::Known>(talkshow::load_known(store_, version, fingerprint));
    live_stamp_ = stamp();  // reading marks the files as used
  }
  return live_;
}

void AsrService::forget_live() {
  std::lock_guard<std::mutex> lock(live_mutex_);
  live_.reset();
}

namespace {

ac_result give(const Json& j, char** out, const char* who) {
  *out = dup_cstring(j.dump(-1, ' ', false, Json::error_handler_t::replace));
  return *out == nullptr ? set_error(AC_ERR_NO_MEMORY, "%s: out of memory", who) : AC_OK;
}

std::vector<asr::NameEntry> names_of(const Json& params) {
  const Json names = params.value("names", Json());
  if (names.is_null()) return asr::default_names();
  if (!names.is_array()) throw std::invalid_argument("bad_params: names must be a list");
  // On top of what the team always uses; the same name replaces its entry.
  std::vector<asr::NameEntry> out = asr::names_from_json(names);
  for (const asr::NameEntry& d : asr::default_names())
    if (std::none_of(out.begin(), out.end(), [&](const asr::NameEntry& n) { return n.right == d.right; })) out.push_back(d);
  return out;
}

std::string fingerprint_of(const Json& params) {
  if (!params.is_object()) throw std::invalid_argument("bad_params: not a JSON object");
  const Json fp = params.value("fingerprint", Json());
  if (!fp.is_string() || cache::fingerprint_dir_name(fp.get<std::string>()).empty())
    throw std::invalid_argument("bad_params: fingerprint");
  return fp.get<std::string>();
}

int64_t integer(const Json& params, const char* key) {
  const Json v = params.value(key, Json());
  if (!v.is_number_integer()) throw std::invalid_argument(std::string("bad_params: ") + key);
  return v.get<int64_t>();
}

#if defined(AC_HAVE_FFMPEG)
TaskOutcome run_analysis(ac_engine* engine, const std::string& path, talkshow::AnalyzeJob job, core::TaskContext& ctx,
                         ProgressReporter& progress) {
  const asr::BundleInfo bundle = asr::check_bundle(engine->asr->bundle_dir());
  if (!bundle.available) return {AC_ERR_MODEL_MISSING, std::string(), "model_missing: " + bundle.reason};
  job.bundle_version = bundle.version;
  std::unique_ptr<audio::FfmpegAudioReader> reader;
  std::string message;
  const ac_result opened = audio::FfmpegAudioReader::open(path, &reader, &message);
  if (opened == AC_ERR_NOT_FOUND) return {AC_ERR_NOT_FOUND, std::string(), "media_not_found: " + message};
  if (opened != AC_OK) return {opened, std::string(), message};
  audio::MonoSource source(std::move(reader));

  std::shared_ptr<void> busy;  // held while the speech model is in use
  const auto started = std::chrono::steady_clock::now();
  talkshow::AnalyzeIo io;
  io.recognizer = [&](std::shared_ptr<asr::Recognizer>* out, std::string* why) -> ac_result {
    bool expected = false;
    if (!engine->asr->busy.compare_exchange_strong(expected, true)) {
      *why = "busy: speech recognition is already running";
      return AC_ERR_BUSY;
    }
    busy = std::shared_ptr<void>(nullptr, [service = engine->asr](void*) { service->busy.store(false); });
    *out = engine->asr->recognizer(why);
    if (*out) return AC_OK;
    *why = "model_missing: " + *why;
    return AC_ERR_MODEL_MISSING;
  };
  io.audio = [&](int64_t pos, int64_t count, float* out) { return source.read(pos, count, out, ctx.token()); };
  io.measure = [&](talkshow::Measures* out, const talkshow::Stop& stop, const talkshow::Progress& done, std::string* why) {
    return talkshow::measure_media(path, job.duration_fl, out, stop, done, why);
  };
  io.report = [&](const char* stage, double p) {
    const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - started).count();
    progress.report(p, p > 0.01 ? static_cast<int64_t>(ms * (1 - p) / p) : -1, Json{{"stage", stage}}.dump());
  };
  const talkshow::AnalyzeOutcome r = talkshow::analyze(job, io, engine->asr->store(), ctx.token());
  engine->asr->forget_live();
  if (r.code != AC_OK) return {r.code, std::string(), r.message};
  return {AC_OK,
          Json{{"fingerprint", job.fingerprint},
               {"reused", {{"transcript", r.reused_transcript}, {"measures", r.reused_measures}}},
               {"wordCount", r.word_count},
               {"hasSpeech", r.word_count > 0}}
              .dump(),
          std::string()};
}
#endif

}  // namespace

bool add_live_captions(ac_project* project, Json* command) {
  if (!command->is_object()) return true;
  Json& clips = (*command)["clips"];
  if (!clips.is_array()) return true;
  for (Json& c : clips)
    if (c.is_object()) c.erase("phrases");
  const auto is = [&](const char* key, const Json& v) { return command->value(key, Json()) == v; };
  if (!is("mode", "highlight") || is("captions", false)) return true;
  try {
    const Json& probe = command->at("media").at("probe");
    const int64_t media_fl = probe.at("durationFl").get<int64_t>();
    const std::vector<model::LiveClip> list = model::live_clips_from_json(clips, media_fl);
    const auto known = project->engine->asr->live(probe.at("fingerprint").get<std::string>());
    if (known->ranges.empty()) return false;
    const auto fits = caption_fits(project->engine, Json());
    const std::vector<asr::NameEntry> names = names_of(*command);
    for (size_t i = 0; i < list.size(); ++i) {
      Json phrases = Json::array();
      int64_t at = 0;  // on the timeline, from the start of the clip
      for (const model::SourceRange& piece : model::live_pieces(list[i], {30, 1}, media_fl)) {
        std::vector<asr::Word> words;
        auto w = std::lower_bound(known->words.begin(), known->words.end(), piece.start_fl,
                                  [](const asr::Word& x, int64_t t) { return x.end_fl <= t; });
        for (; w != known->words.end() && w->start_fl < piece.end_fl; ++w) {
          const int64_t middle = w->start_fl + (w->end_fl - w->start_fl) / 2;
          if (middle < piece.start_fl || middle >= piece.end_fl) continue;
          words.push_back({w->text, std::max(w->start_fl, piece.start_fl) - piece.start_fl + at,
                           std::min(w->end_fl, piece.end_fl) - piece.start_fl + at});
        }
        asr::apply_names(&words, names);
        for (const auto& phrase : model::split_phrases(words, model::kDefaultPhraseWords, fits))
          phrases.push_back(asr::words_to_json(phrase));
        at += piece.end_fl - piece.start_fl;
      }
      clips[i]["phrases"] = std::move(phrases);
    }
  } catch (const nlohmann::json::exception&) {  // the command itself says what is wrong
  } catch (const model::CommandError&) {
  } catch (const std::invalid_argument&) {
  }
  return true;
}

void add_title_flags(ac_project* project, Json* result) {
  if (!result->contains("clips") || !(*result)["clips"].is_array()) return;
  const model::DocumentPtr doc = project->session->snapshot();
  for (Json& row : (*result)["clips"]) {
    const Json id = row.value("titleClipId", Json());
    const model::Clip* c = id.is_string() ? doc->clip(id.get<std::string>()) : nullptr;
    if (c == nullptr) continue;
    try {
      for (const Json& f : text_layout_json(project->engine, c->text).value("flags", Json::array())) row["flags"].push_back(f);
    } catch (const std::exception&) {  // no font: said when the project is opened
    }
  }
}

}  // namespace ac::api

extern "C" {

AC_API ac_result ac_talkshow_analyze_start(ac_engine* engine, const char* params_json, ac_task_id* out_task) {
  return guard(__func__, [&]() -> ac_result {
    if (out_task != nullptr) *out_task = 0;
    if (!ac::api::is_live_engine(engine) || params_json == nullptr || out_task == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_talkshow_analyze_start: invalid engine, params or out_task");
    const Json in = Json::parse(params_json, nullptr, false);
    ac::talkshow::AnalyzeJob job;
    std::string path;
    try {
      job.fingerprint = ac::api::fingerprint_of(in);
      job.duration_fl = ac::api::integer(in, "durationFl");
      ac::api::names_of(in);
      const Json locator = in.value("locator", Json());
      if (!locator.is_string() || locator.get<std::string>().empty()) throw std::invalid_argument("bad_params: locator");
      if (job.duration_fl <= 0) throw std::invalid_argument("bad_params: durationFl");
      path = locator.get<std::string>();
    } catch (const std::invalid_argument& e) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "%s", e.what());
    }
    if (job.duration_fl > ac::talkshow::kMaxSourceFl)
      return set_error(AC_ERR_INVALID_ARGUMENT, "too_long: a live can have at most 4 hours");
#if defined(AC_HAVE_FFMPEG)
    {
      std::unique_ptr<ac::audio::FfmpegAudioReader> reader;
      std::string message;
      if (ac::audio::FfmpegAudioReader::open(path, &reader, &message) == AC_ERR_UNSUPPORTED_FORMAT)
        return set_error(AC_ERR_INVALID_STATE, "no_audio: the media has no sound");
    }
    const ac_task_id id = engine->start_task(
        "talkshow.analyze", ac::core::TaskPriority::User,
        [engine, path, job](ac::core::TaskContext& ctx, ac::api::ProgressReporter& progress) {
          return ac::api::run_analysis(engine, path, job, ctx, progress);
        });
    if (id == 0) return set_error(AC_ERR_INVALID_STATE, "ac_talkshow_analyze_start: engine is shutting down");
    *out_task = id;
    return AC_OK;
#else
    return set_error(AC_ERR_NOT_IMPLEMENTED, "ac_talkshow_analyze_start: engine built without FFmpeg");
#endif
  });
}

AC_API ac_result ac_talkshow_default_rules(ac_engine* engine, char** out_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_json != nullptr) *out_json = nullptr;
    if (!ac::api::is_live_engine(engine) || out_json == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_talkshow_default_rules: invalid engine or out_json");
    return ac::api::give(ac::talkshow::to_json(ac::talkshow::default_rules()), out_json, "ac_talkshow_default_rules");
  });
}

AC_API ac_result ac_talkshow_propose(ac_engine* engine, const char* params_json, char** out_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_json != nullptr) *out_json = nullptr;
    if (!ac::api::is_live_engine(engine) || params_json == nullptr || out_json == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_talkshow_propose: invalid engine, params or out_json");
    const Json in = Json::parse(params_json, nullptr, false);
    try {
      const std::string fingerprint = ac::api::fingerprint_of(in);
      const ac::talkshow::Rules rules = ac::talkshow::rules_from_json(in.value("rules", Json()));
      ac::talkshow::Input input;
      input.names = ac::api::names_of(in);
      const auto known = engine->asr->live(fingerprint);
      if (!known->complete()) return set_error(AC_ERR_INVALID_STATE, "not_analyzed: run ac_talkshow_analyze_start first");
      input.words = &known->raw;
      input.measures = known->measures.get();
      const ac::text::TextStyle* style = ac::text::find_style(ac::text::kPresetTitle);
      ac::text::TextSpec spec = ac::text::TextSpec::from_json(Json{{"preset", ac::text::kPresetTitle}, {"content", "A"}});
      const ac::text::ResolvedFont font = engine->fonts->resolve(spec.font, ac::text::font_chain(*style));
      input.title_fits = [&](const std::string& title) {
        if (title.empty() || !font.font) return true;
        // Two lines hold about 60 letters. Laying out several times that is slow.
        const auto letters = std::count_if(title.begin(), title.end(), [](char c) { return (c & 0xC0) != 0x80; });
        if (letters > 120) return false;
        spec.content = title;
        const auto flags = ac::text::layout_text(spec, *style, *font.font).flags;
        return std::find(flags.begin(), flags.end(), "title_too_long") == flags.end();
      };
      return ac::api::give(ac::talkshow::to_json(ac::talkshow::propose(input, rules)), out_json, "ac_talkshow_propose");
    } catch (const std::invalid_argument& e) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "%s", e.what());
    }
  });
}

AC_API ac_result ac_talkshow_window(ac_engine* engine, const char* params_json, char** out_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_json != nullptr) *out_json = nullptr;
    if (!ac::api::is_live_engine(engine) || params_json == nullptr || out_json == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_talkshow_window: invalid engine, params or out_json");
    const Json in = Json::parse(params_json, nullptr, false);
    try {
      const std::string fingerprint = ac::api::fingerprint_of(in);
      int64_t a = ac::api::integer(in, "startFl"), b = ac::api::integer(in, "endFl");
      if (a < 0 || b <= a || b - a > 600 * ac::core::kFlicksPerSecond)
        return set_error(AC_ERR_INVALID_ARGUMENT, "bad_range: more than 0 and at most 10 minutes");
      const auto known = engine->asr->live(fingerprint);
      if (!known->complete()) return set_error(AC_ERR_INVALID_STATE, "not_analyzed: run ac_talkshow_analyze_start first");
      const ac::talkshow::Measures& m = *known->measures;
      const int64_t step = ac::talkshow::kLoudStepFl;
      b = std::min(b, m.duration_fl);
      a = std::min(a, b) / step * step;
      Json words = Json::array(), db = Json::array();
      auto w = std::lower_bound(known->words.begin(), known->words.end(), a,
                                [](const ac::asr::Word& x, int64_t t) { return x.end_fl <= t; });
      for (; w != known->words.end() && w->start_fl < b; ++w)
        words.push_back(Json{{"startFl", w->start_fl}, {"endFl", w->end_fl}, {"text", w->text}});
      for (int64_t t = a; t < b; t += step) db.push_back(m.db(t));
      return ac::api::give(Json{{"words", std::move(words)},
                                {"loudness", {{"startFl", a}, {"stepFl", step}, {"db", std::move(db)}}},
                                {"dips", ac::talkshow::dips(m, a, b)}},
                           out_json, "ac_talkshow_window");
    } catch (const std::invalid_argument& e) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "%s", e.what());
    }
  });
}

AC_API ac_result ac_talkshow_overview(ac_engine* engine, const char* fingerprint, int32_t count, char** out_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_json != nullptr) *out_json = nullptr;
    if (!ac::api::is_live_engine(engine) || fingerprint == nullptr || out_json == nullptr || count < 1 || count > 20000)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_talkshow_overview: invalid engine, fingerprint, count (1..20000) or out_json");
    const auto known = engine->asr->live(ac::cache::fingerprint_dir_name(fingerprint).empty() ? std::string() : std::string(fingerprint));
    if (!known->complete()) return set_error(AC_ERR_INVALID_STATE, "not_analyzed: run ac_talkshow_analyze_start first");
    const ac::talkshow::Measures& m = *known->measures;
    // The loudest moment and the mean brightness of `count` equal parts.
    Json loud = Json::array(), bright = Json::array();
    const auto part = [&](size_t n, int32_t i) {
      const size_t a = n * static_cast<size_t>(i) / static_cast<size_t>(count);
      const size_t b = n * static_cast<size_t>(i + 1) / static_cast<size_t>(count);
      return std::pair<size_t, size_t>{std::min(a, n - 1), std::max(std::min(a, n - 1) + 1, b)};
    };
    for (int32_t i = 0; i < count; ++i) {
      if (!m.loud.empty()) {
        const auto [a, b] = part(m.loud.size(), i);
        loud.push_back(-0.5 * *std::min_element(m.loud.begin() + static_cast<std::ptrdiff_t>(a), m.loud.begin() + static_cast<std::ptrdiff_t>(b)));
      }
      if (!m.luma.empty()) {
        const auto [a, b] = part(m.luma.size(), i);
        double sum = 0;
        for (size_t k = a; k < b; ++k) sum += m.luma[k];
        bright.push_back(std::round(sum / static_cast<double>(b - a) * 10) / 10);
      }
    }
    return ac::api::give(Json{{"durationFl", m.duration_fl}, {"loudnessDb", std::move(loud)}, {"brightness", std::move(bright)}},
                         out_json, "ac_talkshow_overview");
  });
}

}  // extern "C"
