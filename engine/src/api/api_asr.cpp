// Speech recognition C API (F-036, ADR-004): ac_asr_start, ac_asr_info.
#include <algorithm>
#include <chrono>
#include <cmath>
#include <map>
#include <optional>
#include <set>
#include <stdexcept>
#include <string>
#include <thread>
#include <vector>

#include "api/api_util.h"
#include "api/asr_service.h"
#include "api/engine_impl.h"
#include "api/project_impl.h"
#include "api/project_runtime.h"
#include "asr/profanity.h"
#include "asr/syllables.h"
#include "autocut_engine.h"
#include "model/captions.h"
#include "model/editor.h"
#include "model/music.h"
#include "text/text_layer.h"
#include "text/unicode.h"

#if defined(AC_HAVE_FFMPEG)
#include "audio/audio_reader.h"
#include "audio/loop_reader.h"
#endif

using ac::api::guard;
using ac::api::set_error;
using Json = nlohmann::json;

namespace ac::api {
namespace {

struct Piece {  // one clip to recognise (values at the start of the task)
  model::Clip clip;
  int64_t from_fl = 0, to_fl = 0;  // timeline part wanted
  std::string path;
  std::string fingerprint;
  int64_t media_fl = 0;
};

struct Job {
  std::vector<Piece> pieces;
  int max_words = model::kDefaultPhraseWords;
  std::vector<asr::NameEntry> names;
  std::vector<std::string> false_phrases;
  Json look;
  bool thorough = false;  // listen again with the forbidden words as hints
  std::optional<asr::WordList> bad_words;  // set: look for these instead of making captions
};

#if defined(AC_HAVE_FFMPEG)
// 48 kHz stereo reader -> 16 kHz mono: windowed-sinc low-pass, then every 3rd sample.
class MonoSource {
 public:
  // loop_period > 0: positions on the endless axis of a looped song.
  explicit MonoSource(std::unique_ptr<audio::FfmpegAudioReader> r, int64_t loop_period = 0)
      : file_(std::move(r)), reader_(file_.get()) {
    if (loop_period > 0) {
      loop_ = std::make_unique<audio::LoopReader>(*file_, loop_period);
      reader_ = loop_.get();
    }
    double sum = 0;
    for (int i = 0; i < kTaps; ++i) {
      const double x = i - kHalf;
      const double fc = 7200.0 / audio::kRate;
      const double sinc = x == 0 ? 2 * fc : std::sin(2 * kPi * fc * x) / (kPi * x);
      taps_[i] = static_cast<float>(sinc * (0.54 + 0.46 * std::cos(kPi * x / (kHalf + 1))));
      sum += taps_[i];
    }
    for (float& t : taps_) t = static_cast<float>(t / sum);
  }

  bool read(int64_t pos, int64_t count, float* out, const core::CancelToken& cancel) {
    constexpr int64_t kStep = asr::kSampleRate * 5;
    std::vector<float> in, mono, tail;
    for (int64_t done = 0; done < count && !cancel.cancelled(); done += kStep) {
      const int64_t n = std::min(kStep, count - done);
      const int64_t first = (pos + done) * 3 - kHalf;
      const int64_t frames = n * 3 + kTaps;
      mono.assign(static_cast<size_t>(frames), 0.0f);
      // The filter overlaps the previous step: reuse it, the reader only reads forward.
      std::copy(tail.begin(), tail.end(), mono.begin());
      const int64_t skip = tail.empty() ? std::max<int64_t>(0, -first) : kTaps;
      in.resize(static_cast<size_t>(frames - skip) * 2);
      if (!reader_->read(first + skip, static_cast<int>(frames - skip), in.data())) return false;
      for (int64_t i = skip; i < frames; ++i) {
        const size_t k = static_cast<size_t>(i - skip) * 2;
        mono[static_cast<size_t>(i)] = 0.5f * (in[k] + in[k + 1]);
      }
      tail.assign(mono.end() - kTaps, mono.end());
      for (int64_t i = 0; i < n; ++i) {
        const float* m = mono.data() + i * 3;
        float v = 0;
        for (int t = 0; t < kTaps; ++t) v += m[t] * taps_[t];
        out[done + i] = v;
      }
    }
    return true;
  }

 private:
  static constexpr double kPi = 3.14159265358979323846;
  static constexpr int kHalf = 32;
  static constexpr int kTaps = 2 * kHalf + 1;
  float taps_[kTaps]{};
  std::unique_ptr<audio::FfmpegAudioReader> file_;
  std::unique_ptr<audio::LoopReader> loop_;
  audio::SourceReader* reader_;
};

constexpr int64_t kFlPer16k = core::kFlicksPerSecond / asr::kSampleRate;

// Forbidden words among `words` (source time) with bounds that hug the
// syllables (F-053 item 7). Appends to `matches`.
void scan_bad_words(const model::Clip& c, const std::vector<asr::Word>& words, const asr::WordList& list,
                    MonoSource& source, const core::CancelToken& cancel, Json* matches) {
  const std::vector<asr::BadMatch> found = asr::find_bad_words(words, list, nullptr);
  const auto line = [&](int64_t src) { return c.start_fl + model::to_timeline(c, src - c.src_in_fl); };
  const auto text = [&](size_t a, size_t b) {
    std::string s;
    for (size_t i = a; i < std::min(b, words.size()); ++i) s += (s.empty() ? "" : " ") + words[i].text;
    return s;
  };
  for (size_t i = 0; i < found.size() && !cancel.cancelled();) {
    // Matches side by side are one region.
    size_t j = i + 1, count = found[i].count;
    std::string label = found[i].entry;
    while (j < found.size() && found[j].first == found[j - 1].first + found[j - 1].count &&
           found[j].selected == found[i].selected && count + found[j].count <= 10 &&
           words[found[j].first].start_fl - words[found[j].first - 1].end_fl < 300 * core::kFlicksPerMillisecond) {
      if (found[j].entry != found[j - 1].entry) label += " " + found[j].entry;
      count += found[j].count;
      ++j;
    }
    const size_t first = found[i].first, last = first + count - 1;
    const int64_t a = words[first].start_fl / kFlPer16k, b = words[last].end_fl / kFlPer16k;
    constexpr int64_t kAround = asr::kSampleRate * 7 / 10;
    const int64_t from = std::max<int64_t>(0, a - kAround), n = b + kAround - from;
    std::vector<float> pcm(static_cast<size_t>(n));
    const int64_t limit = last + 1 < words.size() ? words[last + 1].start_fl / kFlPer16k - from : n;
    const auto lead = text::utf8_decode(asr::word_key(words[first].text));
    const bool late = !lead.empty() && (lead[0] == 0x111 || lead[0] == 'd');
    asr::Bounds r;
    if (source.read(from, n, pcm.data(), cancel))
      r = asr::tighten(pcm.data(), n, {a - from, b - from}, static_cast<int>(count), limit, late);
    else
      r = {{a - from, b - from}, true, false};
    const int64_t lo = std::clamp((from + r.span.a) * kFlPer16k, c.src_in_fl, c.src_out_fl);
    const int64_t hi = std::clamp((from + r.span.b) * kFlPer16k, c.src_in_fl, c.src_out_fl);
    std::vector<int64_t> syllables;
    for (size_t k = first; k <= last; ++k) {
      const int64_t t = k == first ? lo : words[k].start_fl;
      if (t < hi && (syllables.empty() || t > syllables.back())) syllables.push_back(std::max(t, lo));
    }
    matches->push_back(Json{{"clipId", c.id}, {"srcStartFl", lo}, {"srcEndFl", hi}, {"startFl", line(lo)},
                            {"endFl", line(hi)}, {"syllables", syllables}, {"text", text(first, last + 1)},
                            {"entry", label}, {"reason", found[i].reason}, {"selected", found[i].selected},
                            {"before", text(first < 3 ? 0 : first - 3, first)}, {"after", text(last + 1, last + 4)},
                            {"estimated", r.estimated}});
    i = j;
  }
}

TaskOutcome run_job(ac_engine* engine, const Job& job, core::TaskContext& ctx, ProgressReporter& progress) {
  std::string message;
  progress.report(0.0, -1, Json{{"stage", "loading"}}.dump());
  const std::shared_ptr<asr::Recognizer> rec = engine->asr->recognizer(&message);
  if (!rec) return {AC_ERR_MODEL_MISSING, std::string(), message};
  if (ctx.cancelled()) return {AC_ERR_CANCELLED, std::string(), "cancelled"};

  // Second pass of a profanity scan: without it the scan still works.
  constexpr int64_t kHintedWork = 3;  // beam search takes about 3 times as long
  std::shared_ptr<asr::Recognizer> hinted;
  if (job.bad_words && job.thorough) hinted = engine->asr->hinted(*rec, asr::hint_phrases(*job.bad_words));
  bool thorough = hinted != nullptr;
  const int64_t work = hinted ? 1 + kHintedWork : 1;

  int64_t total = 0;
  for (const auto& p : job.pieces) total += model::to_source(p.clip, p.to_fl - p.from_fl);
  int64_t before = 0;
  int64_t recognized = 0;
  const auto t0 = std::chrono::steady_clock::now();
  const auto report = [&](int64_t done) {
    const double f = total > 0 ? static_cast<double>(done) / static_cast<double>(total * work) : 1.0;
    const double s = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
    const int64_t eta = f > 0.02 ? static_cast<int64_t>(s * 1000 * (1 - f) / f) : -1;
    progress.report(f, eta, Json{{"stage", "recognizing"}}.dump());
  };
  Json matches = Json::array(), heavy = Json::array();
  Json captions = Json::array(), clips = Json::array(), skipped = Json::array();
  std::string question;
  size_t word_count = 0, removed = 0;

  text::TextStyle style = *text::find_style(text::kPresetKaraoke);
  Json look = job.look;
  if (look.is_object() && look.contains("preset") && look["preset"].is_string()) {
    if (const text::TextStyle* st = text::find_style(look["preset"].get<std::string>())) style = *st;
  }
  std::map<std::string, float> widths;  // a phrase often repeats
  const auto fits = [&](const std::vector<asr::Word>& words) {
    Json t = look.is_object() ? look : Json::object();
    if (!t.contains("preset")) t["preset"] = text::kPresetKaraoke;
    t.erase("words");
    std::string content;
    for (const auto& w : words) content += (content.empty() ? "" : " ") + w.text;
    const auto hit = widths.find(content);
    if (hit != widths.end()) return hit->second <= style.max_text_width_px();
    t["content"] = content;
    float width = 0;
    try {
      const text::TextSpec spec = text::TextSpec::from_json(t);
      const text::ResolvedFont rf = engine->fonts->resolve(spec.font, text::font_chain(style));
      if (rf.font) {
        text::TextStyle one = style;
        one.max_lines = 1;
        for (const auto& l : text::layout_text(spec, one, *rf.font).lines) width = std::max(width, l.width);
      }
    } catch (const std::invalid_argument&) {
    }
    widths[content] = width;
    return width <= style.max_text_width_px();
  };

  for (const auto& p : job.pieces) {
    const model::Clip& c = p.clip;
    std::unique_ptr<audio::FfmpegAudioReader> reader;
    const ac_result rc = p.path.empty() ? AC_ERR_MEDIA_OFFLINE : audio::FfmpegAudioReader::open(p.path, &reader, &message);
    const int64_t src_a = c.src_in_fl + model::to_source(c, p.from_fl - c.start_fl);
    const int64_t src_b = p.to_fl >= c.end_fl() ? c.src_out_fl : c.src_in_fl + model::to_source(c, p.to_fl - c.start_fl);
    if (rc != AC_OK) {
      skipped.push_back(Json{{"clipId", c.id}, {"reason", p.path.empty() ? "media_offline" : "no_audio"}});
      total -= src_b - src_a;
      continue;
    }
    MonoSource source(std::move(reader));
    asr::TranscribeJob tj;
    tj.fingerprint = p.fingerprint;
    tj.start_fl = src_a;
    tj.end_fl = src_b;
    tj.media_fl = p.media_fl;
    asr::TranscribeResult r = asr::transcribe(
        tj, [&](int64_t pos, int64_t n, float* out) { return source.read(pos, n, out, ctx.token()); }, *rec,
        &engine->asr->store(), ctx.token(), [&](int64_t done) { report(before + done); });
    if (r.code != AC_OK) return {r.code, std::string(), r.message};
    before += src_b - src_a;
    recognized += r.recognized_fl;
    removed += asr::drop_false_phrases(&r.words, job.false_phrases);
    asr::apply_names(&r.words, job.names);
    if (job.bad_words) {
      Json rows = Json::array();
      scan_bad_words(c, r.words, *job.bad_words, source, ctx.token(), &rows);
      if (hinted != nullptr) {
        // Not stopped by a failure here: the first pass is still useful.
        asr::TranscribeResult again = asr::transcribe(
            tj, [&](int64_t pos, int64_t n, float* out) { return source.read(pos, n, out, ctx.token()); }, *hinted,
            &engine->asr->store(), ctx.token(), [&](int64_t done) { report(before + done * kHintedWork); });
        before += (src_b - src_a) * kHintedWork;
        if (again.code == AC_OK) {
          Json more = Json::array();
          scan_bad_words(c, again.words, *job.bad_words, source, ctx.token(), &more);
          asr::merge_hinted(&rows, more);
        } else {
          thorough = false;
        }
      }
      std::vector<asr::Word> spans;
      for (Json& m : rows) {
        spans.push_back({"", m["startFl"].get<int64_t>(), m["endFl"].get<int64_t>()});
        matches.push_back(std::move(m));
      }
      for (const auto& h : asr::heavy_ranges(spans))
        heavy.push_back(Json{{"clipId", c.id}, {"startFl", h.start_fl}, {"endFl", h.end_fl}});
    }
    if (ctx.cancelled()) return {AC_ERR_CANCELLED, std::string(), "cancelled"};
    for (auto& w : r.words) {  // source -> timeline
      w.start_fl = c.start_fl + model::to_timeline(c, std::max(w.start_fl, src_a) - c.src_in_fl);
      w.end_fl = c.start_fl + model::to_timeline(c, std::min(w.end_fl, src_b) - c.src_in_fl);
      if (w.end_fl <= w.start_fl) w.end_fl = w.start_fl + 1;
    }
    word_count += r.words.size();
    if (question.empty()) {  // first question asked: a title suggestion (F-074)
      std::string s;
      for (const auto& w : r.words) {
        s += (s.empty() ? "" : " ") + w.text;
        if (!asr::ends_sentence(w.text)) continue;
        if (w.text.find('?') != std::string::npos) {
          question = s;
          break;
        }
        s.clear();
      }
    }
    if (!job.bad_words) for (const auto& phrase : model::split_phrases(r.words, job.max_words, fits))
      captions.push_back(Json{{"clipId", c.id}, {"words", asr::words_to_json(phrase)}});
    clips.push_back(Json{{"clipId", c.id}, {"startFl", c.start_fl}, {"durationFl", c.duration_fl()},
                         {"srcInFl", c.src_in_fl}, {"srcOutFl", c.src_out_fl}, {"fromFl", p.from_fl},
                         {"toFl", p.to_fl}});
  }
  if (clips.empty() && !skipped.empty()) return {AC_ERR_MEDIA_OFFLINE, std::string(), "no clip could be read"};
  Json out{{"captions", std::move(captions)}, {"clips", std::move(clips)},   {"skipped", std::move(skipped)},
           {"wordCount", word_count},         {"falseWordsRemoved", removed}, {"recognizedFl", recognized},
           {"audioFl", total},                {"question", question},         {"modelVersion", rec->version()}};
  if (job.look.is_object()) out["look"] = job.look;
  if (job.bad_words) {
    out.erase("captions");
    out["matches"] = std::move(matches);
    out["heavy"] = std::move(heavy);
    out["thorough"] = thorough;
  }
  return {AC_OK, out.dump(), std::string()};
}
#endif  // AC_HAVE_FFMPEG

bool audible(const model::Track& t, const model::Clip& c, const model::MediaRef* m) {
  return !t.muted && c.has_source_time() && !c.audio.muted && !c.audio.detached && c.audio.volume > 0 &&
         (m == nullptr || m->has_audio);
}

}  // namespace

std::shared_ptr<asr::Recognizer> AsrService::recognizer(std::string* message) {
  std::lock_guard<std::mutex> lock(mutex_);
  if (!recognizer_) {
    const int hw = static_cast<int>(std::thread::hardware_concurrency());
    recognizer_ = asr::load_sherpa(bundle_dir_, std::clamp(hw / 2, 1, 4), message);
  }
  return recognizer_;
}

}  // namespace ac::api

extern "C" {

AC_API ac_result ac_asr_info(ac_engine* engine, int32_t clear_cache, char** out_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_json != nullptr) *out_json = nullptr;
    if (!ac::api::is_live_engine(engine) || out_json == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_asr_info: invalid engine or out_json");
    if (clear_cache != 0) {
      if (engine->asr->busy.load()) return set_error(AC_ERR_BUSY, "ac_asr_info: speech recognition is running");
      engine->asr->store().clear();
    }
    ac::asr::BundleInfo b = ac::asr::check_bundle(engine->asr->bundle_dir());
#if !defined(AC_HAVE_FFMPEG)
    b.available = false;
    b.reason = "engine_without_ffmpeg";
#endif
    char* s = ac::api::dup_cstring(Json{{"available", b.available},
                                        {"reason", b.reason},
                                        {"version", b.version},
                                        {"cacheBytes", engine->asr->store().usage_bytes()}}
                                       .dump());
    if (s == nullptr) return set_error(AC_ERR_NO_MEMORY, "ac_asr_info: out of memory");
    *out_json = s;
    return AC_OK;
  });
}

AC_API ac_result ac_asr_start(ac_project* project, const char* scope_json, ac_task_id* out_task) {
  return guard(__func__, [&]() -> ac_result {
    if (out_task != nullptr) *out_task = 0;
    if (!ac::api::is_live_project(project) || out_task == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_asr_start: invalid project or out_task");
    const Json in = scope_json == nullptr || *scope_json == '\0' ? Json::object() : Json::parse(scope_json, nullptr, false);
    if (!in.is_object()) return set_error(AC_ERR_INVALID_ARGUMENT, "bad_scope: not a JSON object");
    ac::api::Job job;
    std::set<std::string> wanted;
    int64_t from = 0, to = INT64_MAX;
    try {
      job.max_words = in.value("maxWords", ac::model::kDefaultPhraseWords);
      if (in.contains("clipIds") && !in["clipIds"].is_null())
        wanted = in["clipIds"].get<std::set<std::string>>();
      if (in.contains("rangeFl") && !in["rangeFl"].is_null()) {
        from = in["rangeFl"].at("startFl").get<int64_t>();
        to = in["rangeFl"].at("endFl").get<int64_t>();
      }
      job.names = in.contains("names") ? ac::asr::names_from_json(in["names"]) : ac::asr::default_names();
      job.false_phrases = in.contains("falsePhrases") ? in["falsePhrases"].get<std::vector<std::string>>()
                                                      : ac::asr::default_false_phrases();
      if (in.contains("look") && in["look"].is_object()) job.look = in["look"];
      if (in.contains("profanity") && in["profanity"] != false && !in["profanity"].is_null()) {
        job.bad_words = in["profanity"].is_object() ? ac::asr::word_list_from_json(in["profanity"])
                                                    : ac::asr::default_word_list();
        job.thorough = in.value("thorough", true);
        const auto& e = job.bad_words->entries;
        if (std::none_of(e.begin(), e.end(), [](const auto& x) { return x.enabled; }))
          return set_error(AC_ERR_INVALID_STATE, "empty_wordlist: no entry is switched on");
      }
    } catch (const std::invalid_argument& e) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "%s", e.what());
    } catch (const nlohmann::json::exception& e) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_scope: %s", e.what());
    }
    if (job.max_words < 1 || job.max_words > ac::model::kMaxPhraseWords)
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_scope: maxWords must be 1..5");
    if (to <= from) return set_error(AC_ERR_INVALID_ARGUMENT, "bad_scope: empty rangeFl");
#if defined(AC_HAVE_FFMPEG)
    ac_engine* engine = project->engine;
    const ac::asr::BundleInfo bundle = ac::asr::check_bundle(engine->asr->bundle_dir());
    if (!bundle.available) return set_error(AC_ERR_MODEL_MISSING, "%s", bundle.reason.c_str());
    const ac::model::DocumentPtr doc = project->session->snapshot();
    for (const auto& id : wanted)
      if (doc->clip(id) == nullptr) return set_error(AC_ERR_NOT_FOUND, "clip_not_found: %s", id.c_str());
    for (const auto& t : doc->tracks) {
      for (const auto& c : t->items) {
        const ac::model::MediaRef* m = doc->find_media(c->media_id);
        if (m == nullptr || !ac::api::audible(*t, *c, m)) continue;
        // Music is skipped unless asked for (F-018 item 2).
        if (wanted.empty() ? !ac::model::scanned_by_default(*t, *c) : !wanted.count(c->id)) continue;
        ac::api::Piece p;
        p.clip = *c;
        p.from_fl = std::max(from, c->start_fl);
        p.to_fl = std::min(to, c->end_fl());
        if (ac::model::is_looped(*c)) {  // the first lap only: the others say the same
          const int64_t left = std::max<int64_t>(0, m->duration_fl - c->src_in_fl);
          p.to_fl = std::min(p.to_fl, c->start_fl + ac::model::to_timeline(*c, left));
        }
        if (p.to_fl <= p.from_fl) continue;
        const auto st = project->runtime->resolve(m->locator);
        if (st.status == "online") p.path = st.resolved_path;
        p.fingerprint = m->fingerprint;
        p.media_fl = m->duration_fl;
        job.pieces.push_back(std::move(p));
      }
    }
    if (job.pieces.empty()) return set_error(AC_ERR_INVALID_STATE, "no_audio: no clip with sound in this range");
    bool expected = false;
    if (!engine->asr->busy.compare_exchange_strong(expected, true))
      return set_error(AC_ERR_BUSY, "ac_asr_start: speech recognition is already running");
    std::shared_ptr<void> busy(nullptr, [service = engine->asr](void*) { service->busy.store(false); });
    const ac_task_id id = engine->start_task(
        "asr", ac::core::TaskPriority::User,
        [engine, busy, job = std::move(job)](ac::core::TaskContext& ctx, ac::api::ProgressReporter& progress) {
          return ac::api::run_job(engine, job, ctx, progress);
        });
    if (id == 0) return set_error(AC_ERR_INVALID_STATE, "ac_asr_start: engine is shutting down");
    *out_task = id;
    return AC_OK;
#else
    return set_error(AC_ERR_NOT_IMPLEMENTED, "ac_asr_start: engine built without FFmpeg");
#endif
  });
}

AC_API ac_result ac_profanity_match(ac_engine* engine, const char* transcript_json, const char* wordlist_json,
                                    char** out_matches_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_matches_json != nullptr) *out_matches_json = nullptr;
    if (!ac::api::is_live_engine(engine) || out_matches_json == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_profanity_match: invalid engine or out_matches_json");
    ac::asr::WordList list = ac::asr::default_word_list();
    std::vector<ac::asr::Word> words;
    try {
      if (wordlist_json != nullptr && *wordlist_json != '\0')
        list = ac::asr::word_list_from_json(Json::parse(wordlist_json));
      if (transcript_json != nullptr && *transcript_json != '\0')
        words = ac::asr::words_from_json(Json::parse(transcript_json));
    } catch (const nlohmann::json::exception& e) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_entry: %s", e.what());
    } catch (const std::invalid_argument& e) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "%s", e.what());
    }
    std::vector<ac::asr::Word> heavy;
    Json matches = Json::array();
    for (const auto& m : ac::asr::find_bad_words(words, list, &heavy))
      matches.push_back(Json{{"first", m.first}, {"count", m.count}, {"entry", m.entry}, {"reason", m.reason},
                             {"selected", m.selected}});
    char* s = ac::api::dup_cstring(
        Json{{"matches", std::move(matches)}, {"heavy", ac::asr::words_to_json(heavy)}, {"wordlist", ac::asr::to_json(list)}}
            .dump());
    if (s == nullptr) return set_error(AC_ERR_NO_MEMORY, "ac_profanity_match: out of memory");
    *out_matches_json = s;
    return AC_OK;
  });
}

AC_API ac_result ac_audio_find_word_bounds_start(ac_project* project, const char* clip_id, int64_t timeline_time,
                                                 const char* params_json, ac_task_id* out_task) {
  return guard(__func__, [&]() -> ac_result {
    if (out_task != nullptr) *out_task = 0;
    if (!ac::api::is_live_project(project) || clip_id == nullptr || out_task == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_audio_find_word_bounds_start: invalid argument");
    const Json in = params_json == nullptr || *params_json == '\0' ? Json::object() : Json::parse(params_json, nullptr, false);
    if (!in.is_object()) return set_error(AC_ERR_INVALID_ARGUMENT, "bad_params: not a JSON object");
    std::string extend;
    int64_t from_fl = 0, to_fl = 0;
    try {
      extend = in.value("extend", std::string());
      if (!extend.empty()) {
        from_fl = in.at("srcStartFl").get<int64_t>();
        to_fl = in.at("srcEndFl").get<int64_t>();
      }
    } catch (const nlohmann::json::exception& e) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_params: %s", e.what());
    }
    if (!extend.empty() && extend != "left" && extend != "right")
      return set_error(AC_ERR_INVALID_ARGUMENT, "bad_params: extend must be left or right");
#if defined(AC_HAVE_FFMPEG)
    const ac::model::DocumentPtr doc = project->session->snapshot();
    const ac::model::Clip* found = doc->clip(clip_id);
    if (found == nullptr) return set_error(AC_ERR_NOT_FOUND, "clip_not_found: %s", clip_id);
    const ac::model::MediaRef* m = found->has_source_time() ? doc->find_media(found->media_id) : nullptr;
    if (m == nullptr || !m->has_audio || found->audio.detached)
      return set_error(AC_ERR_INVALID_STATE, "no_audio: %s has no sound", clip_id);
    const auto st = project->runtime->resolve(m->locator);
    if (st.status != "online") return set_error(AC_ERR_MEDIA_OFFLINE, "media_offline: %s", clip_id);
    const ac::model::Clip c = *found;
    const int64_t loop_period = ac::model::is_looped(c) ? ac::audio::loop_period(m->duration_fl) : 0;
    if (extend.empty()) {
      if (timeline_time < c.start_fl || timeline_time >= c.end_fl())
        return set_error(AC_ERR_INVALID_ARGUMENT, "outside_clip: the time is not inside the clip");
      from_fl = to_fl = c.src_in_fl + ac::model::to_source(c, timeline_time - c.start_fl);
    }
    const ac_task_id id = project->engine->start_task(
        "word_bounds", ac::core::TaskPriority::Interactive,
        [c, extend, from_fl, to_fl, loop_period, path = st.resolved_path](ac::core::TaskContext& ctx,
                                                             ac::api::ProgressReporter&) -> ac::api::TaskOutcome {
          std::unique_ptr<ac::audio::FfmpegAudioReader> reader;
          std::string message;
          const ac_result rc = ac::audio::FfmpegAudioReader::open(path, &reader, &message);
          if (rc != AC_OK) return {rc, std::string(), message};
          // One second around, inside the part of the source the clip uses.
          constexpr int64_t k = ac::api::kFlPer16k;
          const int64_t a = std::max(c.src_in_fl / k, from_fl / k - ac::asr::kSampleRate);
          const int64_t b = std::min(c.src_out_fl / k, to_fl / k + ac::asr::kSampleRate);
          const int64_t n = std::max<int64_t>(1, b - a);
          std::vector<float> pcm(static_cast<size_t>(n));
          ac::api::MonoSource source(std::move(reader), loop_period);
          if (!source.read(a, n, pcm.data(), ctx.token())) return {AC_ERR_DECODER, std::string(), "cannot read the sound"};
          if (ctx.cancelled()) return {AC_ERR_CANCELLED, std::string(), "cancelled"};
          const ac::asr::Bounds r =
              extend.empty() ? ac::asr::syllable_at(pcm.data(), n, from_fl / k - a)
                             : ac::asr::syllable_beside(pcm.data(), n, {from_fl / k - a, to_fl / k - a}, extend == "right");
          int64_t lo = std::clamp((a + r.span.a) * k, c.src_in_fl, c.src_out_fl);
          int64_t hi = std::clamp((a + r.span.b) * k, c.src_in_fl, c.src_out_fl);
          if (!extend.empty() && !r.silent) {
            lo = std::min(lo, from_fl);
            hi = std::max(hi, to_fl);
          }
          return {AC_OK,
                  Json{{"clipId", c.id}, {"srcStartFl", lo}, {"srcEndFl", hi}, {"noSpeech", r.silent}, {"estimated", r.estimated}}
                      .dump(),
                  std::string()};
        });
    if (id == 0) return set_error(AC_ERR_INVALID_STATE, "ac_audio_find_word_bounds_start: engine is shutting down");
    *out_task = id;
    return AC_OK;
#else
    (void)timeline_time;
    return set_error(AC_ERR_NOT_IMPLEMENTED, "ac_audio_find_word_bounds_start: engine built without FFmpeg");
#endif
  });
}

}  // extern "C"
