// Talkshow analysis, store, C API and the command talkshow.build (F-063).
#include <gtest/gtest.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <functional>
#include <iostream>
#include <map>
#include <memory>
#include <random>
#include <string>
#include <thread>
#include <vector>

#include "asr/sherpa_recognizer.h"
#include "asr/transcriber.h"
#include "autocut_engine.h"
#include "model/talkshow.h"
#include "model_test_util.h"
#include "persist/file_io.h"
#include "talkshow/analysis.h"
#include "talkshow_test_util.h"

#if defined(AC_HAVE_FFMPEG)
#include "audio/audio_reader.h"
#include "media/decoder.h"
#include "partial_test_util.h"
#endif

using namespace std::chrono_literals;
using namespace ac::model::testing;
using ac::testing::Live;
using ac::talkshow::Measures;
using Json = nlohmann::json;
namespace fs = std::filesystem;
namespace asr = ac::asr;
namespace ts = ac::talkshow;

namespace {

constexpr int64_t kMinute = 60 * S;

class TempDir {
 public:
  TempDir() : path_(fs::temp_directory_path() / ("autocut_talk_" + std::to_string(std::random_device{}()))) { fs::create_directories(path_); }
  ~TempDir() {
    std::error_code ec;
    fs::remove_all(path_, ec);
  }
  const fs::path& path() const { return path_; }

 private:
  fs::path path_;
};

// Hears a word every second.
class OneRecognizer : public asr::Recognizer {
 public:
  std::string version() const override { return "fake-1"; }
  std::vector<asr::Span> detect_speech(const float*, int64_t n) override { return {{0, n}}; }
  bool recognize(const float*, int64_t n, std::vector<asr::Token>* out) override {
    ++calls;
    if (calls > fail_after) return false;
    static const char* const kWords[] = {" one", " two", " three", " four", " five", " six", " seven"};
    for (int64_t s = 0; s < n / asr::kSampleRate; ++s) out->push_back({kWords[heard++ % 7], static_cast<double>(s) + 0.2});
    if (on_call) on_call();
    return true;
  }
  int calls = 0, fail_after = 1 << 30;
  size_t heard = 0;
  std::function<void()> on_call;
};

struct Fake {
  std::shared_ptr<OneRecognizer> rec = std::make_shared<OneRecognizer>();
  std::atomic<int> measured{0};
  bool endless = false;  // measures until it is told to stop
  std::vector<std::pair<std::string, double>> reports;
  ts::AnalyzeIo io() {
    ts::AnalyzeIo i;
    i.recognizer = [this](std::shared_ptr<asr::Recognizer>* r, std::string*) {
      *r = rec;
      return AC_OK;
    };
    i.audio = [](int64_t, int64_t n, float* out) {
      std::fill(out, out + n, 0.1f);
      return true;
    };
    i.measure = [this](Measures* m, const ts::Stop& stop, const ts::Progress& progress, std::string*) {
      ++measured;
      while (endless && !stop()) std::this_thread::sleep_for(1ms);
      if (stop()) return AC_ERR_CANCELLED;
      m->loud.assign(static_cast<size_t>(m->duration_fl / ts::kLoudStepFl), 40);
      m->luma.assign(static_cast<size_t>(m->duration_fl / ts::kLumaStepFl), 12.5f);
      progress(1);
      return AC_OK;
    };
    i.report = [this](const char* stage, double p) { reports.emplace_back(stage, p); };
    return i;
  }
};

}  // namespace

TEST(TalkshowStore, MeasuresRoundTrip) {
  Measures m;
  m.duration_fl = 20 * S;
  m.loud = {0, 40, 255};
  m.luma = {0.0f, 24.99f, 25.0f, 255.0f};
  const std::string data = ts::encode(m);
  Measures back;
  ASSERT_TRUE(ts::decode(data, &back));
  EXPECT_EQ(back.duration_fl, m.duration_fl);
  EXPECT_EQ(back.loud, m.loud);
  for (size_t i = 0; i < 4; ++i) EXPECT_NEAR(back.luma[i], m.luma[i], 0.006);
  for (size_t cut = 0; cut < data.size(); ++cut) EXPECT_FALSE(ts::decode(data.substr(0, cut), &back)) << cut;
  EXPECT_FALSE(ts::decode(data + "x", &back));
}

TEST(TalkshowAnalyze, OnceThenReused) {  // TC-F-063-06
  TempDir dir;
  const asr::TranscriptStore store(dir.path());
  const ts::AnalyzeJob job{"xxh3:aa01", "fake-1", 12 * kMinute};
  Fake f;
  const ts::AnalyzeOutcome a = ts::analyze(job, f.io(), store, {});
  ASSERT_EQ(a.code, AC_OK) << a.message;
  EXPECT_FALSE(a.reused_transcript || a.reused_measures);
  EXPECT_GT(a.word_count, 600u);
  EXPECT_EQ(f.reports.front().first, "transcribing");
  EXPECT_EQ(f.reports.back().first, "saving");
  EXPECT_EQ(f.reports.back().second, 1);
  EXPECT_TRUE(std::is_sorted(f.reports.begin(), f.reports.end(), [](const auto& x, const auto& y) { return x.second < y.second; }));
  const ts::Known known = ts::load_known(store, "fake-1", job.fingerprint);
  EXPECT_TRUE(known.complete());
  EXPECT_EQ(known.words.size(), a.word_count);
  EXPECT_GT(store.usage_bytes(), static_cast<int64_t>(known.measures->loud.size()));

  Fake again;
  const ts::AnalyzeOutcome b = ts::analyze(job, again.io(), store, {});
  EXPECT_EQ(b.code, AC_OK);
  EXPECT_TRUE(b.reused_transcript && b.reused_measures);
  EXPECT_EQ(again.rec->calls + again.measured.load(), 0);
  // Only what is missing: the transcript of another feature is used.
  fs::remove(ts::measures_file(store, "fake-1", job.fingerprint));
  EXPECT_FALSE(ts::load_known(store, "fake-1", job.fingerprint).complete());
  Fake third;
  const ts::AnalyzeOutcome c = ts::analyze(job, third.io(), store, {});
  EXPECT_TRUE(c.reused_transcript && !c.reused_measures);
  EXPECT_EQ(third.rec->calls, 0);
  store.clear();
  EXPECT_FALSE(ts::load_known(store, "fake-1", job.fingerprint).complete());
  EXPECT_EQ(store.usage_bytes(), 0);
}

TEST(TalkshowAnalyze, CancelKeepsBlocksButNoHalfResult) {  // TC-F-063-05
  TempDir dir;
  const asr::TranscriptStore store(dir.path());
  const ts::AnalyzeJob job{"xxh3:aa02", "fake-1", 30 * kMinute};
  Fake f;
  f.endless = true;
  ac::core::CancelSource cancel;
  f.rec->on_call = [&] {
    if (f.rec->calls == 40) cancel.cancel();  // in the third block of five minutes
  };
  const ts::AnalyzeOutcome a = ts::analyze(job, f.io(), store, cancel.token());
  EXPECT_EQ(a.code, AC_ERR_CANCELLED);
  ts::Known known = ts::load_known(store, "fake-1", job.fingerprint);
  EXPECT_FALSE(known.complete());
  EXPECT_EQ(known.measures, nullptr);
  ASSERT_EQ(known.ranges.size(), 1u);
  EXPECT_GT(known.ranges[0].b, 8 * kMinute);
  const int before = f.rec->calls;
  for (const auto& e : fs::recursive_directory_iterator(dir.path())) EXPECT_NE(e.path().extension(), ".tmp");

  Fake rest;
  EXPECT_EQ(ts::analyze(job, rest.io(), store, {}).code, AC_OK);
  EXPECT_LT(rest.rec->calls, 30 * 60 / 25);  // not from the start
  EXPECT_GT(rest.rec->calls + before, 60);
  EXPECT_TRUE(ts::load_known(store, "fake-1", job.fingerprint).complete());

  // Cancelled while only the measures are missing.
  fs::remove(ts::measures_file(store, "fake-1", job.fingerprint));
  Fake late;
  late.endless = true;
  ac::core::CancelSource soon;
  std::thread stop([&] {
    while (late.measured == 0) std::this_thread::sleep_for(1ms);
    soon.cancel();
  });
  EXPECT_EQ(ts::analyze(job, late.io(), store, soon.token()).code, AC_ERR_CANCELLED);
  stop.join();
  EXPECT_FALSE(fs::exists(ts::measures_file(store, "fake-1", job.fingerprint)));
}

TEST(TalkshowAnalyze, FailuresEndTheOtherHalf) {
  TempDir dir;
  const ts::AnalyzeJob job{"xxh3:aa03", "fake-1", 12 * kMinute};
  {
    const asr::TranscriptStore store(dir.path() / "a");
    Fake f;
    f.endless = true;  // would never end by itself
    f.rec->fail_after = 3;
    EXPECT_EQ(ts::analyze(job, f.io(), store, {}).code, AC_ERR_INTERNAL);
    ts::AnalyzeIo io = f.io();
    io.recognizer = [](std::shared_ptr<asr::Recognizer>*, std::string* why) {
      *why = "busy";
      return AC_ERR_BUSY;
    };
    EXPECT_EQ(ts::analyze(job, io, store, {}).code, AC_ERR_BUSY);
  }
  {
    // A store that cannot be written: said, not swallowed.
    ASSERT_TRUE(ac::persist::write_file_durable(dir.path() / "file", "x").ok());
    const asr::TranscriptStore store(dir.path() / "file");
    Fake f;
    EXPECT_NE(ts::analyze(job, f.io(), store, {}).code, AC_OK);
  }
}

// --- talkshow.build, in the model -----------------------------------------------------
namespace {

class TalkshowBuildTest : public ModelTest {
 protected:
  static Json media(int64_t dur = 600 * S, const std::string& fp = "live") {
    return {{"locator", "D:/v/live.mp4"}, {"probe", video_probe(fp, dur)}};
  }
  static Json build(const char* mode, const Json& clips) {
    return {{"cmd", "talkshow.build"}, {"mode", mode}, {"media", media()}, {"clips", clips}};
  }
  std::string document() { return ac::model::to_json(*doc()).dump(); }
};

int64_t at(double sec) { return static_cast<int64_t>(sec * static_cast<double>(S)); }
Json range(double a, double b) { return {{"startFl", at(a)}, {"endFl", at(b)}}; }

}  // namespace

TEST_F(TalkshowBuildTest, Highlight) {  // TC-F-063-17, 24, 27
  Json one = range(10.01, 40.02), two = range(100, 130);
  one["cuts"] = {range(20.005, 25.003), range(30, 31)};
  one["title"] = "Em nên học gì?";
  two["title"] = "";
  one["phrases"] = {{{{"text", "Em"}, {"startFl", at(0.5)}, {"endFl", at(0.7)}}, {{"text", "nên"}, {"startFl", at(0.7)}, {"endFl", at(1)}}}};
  Json cmd = build("highlight", Json::array({one, two}));
  cmd["liveDate"] = "2026-11-28";
  cmd["crop"] = {{"x", 0.0899}, {"y", 0}, {"w", 0.8202}, {"h", 1}};
  const std::string before = document();
  const Json r = ok(cmd);
  const auto d = doc();
  EXPECT_EQ(d->settings.aspect, "9:16");
  EXPECT_EQ(d->settings.canvas_h, 1920);
  EXPECT_EQ(d->settings.fps.num, 30);
  EXPECT_EQ(d->highlight["liveDate"], "11282026");
  expect_main_packed();
  const auto& main = d->main_track().items;
  ASSERT_EQ(main.size(), 4u);
  // Outwards to whole frames: never later than the start, never earlier than the end.
  const double want[4][2] = {{10.01, 20.005}, {25.003, 30}, {31, 40.02}, {100, 130}};
  for (size_t i = 0; i < 4; ++i) {
    EXPECT_LE(main[i]->src_in_fl, at(want[i][0]));
    EXPECT_GT(main[i]->src_in_fl, at(want[i][0]) - F30);
    EXPECT_GE(main[i]->src_out_fl, at(want[i][1]));
    EXPECT_LT(main[i]->src_out_fl, at(want[i][1]) + F30);
    EXPECT_EQ(main[i]->src_in_fl % F30, 0);
    EXPECT_EQ(main[i]->duration_fl() % F30, 0);
    ASSERT_TRUE(main[i]->transform.crop.has_value());
    EXPECT_EQ(main[i]->transform.crop->w, 0.8202);
  }
  ASSERT_EQ(d->subclips.size(), 2u);
  EXPECT_EQ(r["subclipIds"], Json({d->subclips[0].id, d->subclips[1].id}));
  EXPECT_EQ(d->subclips[0].start_fl, 0);
  EXPECT_EQ(d->subclips[0].end_fl, main[2]->end_fl());
  EXPECT_EQ(d->subclips[1].start_fl, main[3]->start_fl);
  EXPECT_EQ(d->subclips[0].extra["talkshow"], Json({{"sourceStartFl", at(10.01)}, {"sourceEndFl", at(40.02)}}));
  // One title over the joins of the whole clip.
  const std::string title = r["clips"][0]["titleClipId"];
  EXPECT_EQ(clip(title).start_fl, 0);
  EXPECT_EQ(clip(title).end_fl(), d->subclips[0].end_fl);
  EXPECT_EQ(clip(title).text["content"], "Em nên học gì?");
  EXPECT_EQ(r["clips"][0]["flags"], Json::array());
  EXPECT_EQ(r["clips"][1]["titleClipId"], nullptr);
  EXPECT_EQ(r["clips"][1]["flags"], Json::array({"no_title"}));
  EXPECT_EQ(r["captions"], 1);
  // It survives a save, and is one step to undo.
  EXPECT_EQ(ac::model::document_from_json(Json::parse(document())).subclips[0].extra, d->subclips[0].extra);
  std::string err;
  const std::string built = document();
  EXPECT_EQ(session_.undo(&err), AC_OK);
  EXPECT_EQ(document(), before);
  EXPECT_NE(session_.undo(&err), AC_OK);
  EXPECT_EQ(session_.redo(&err), AC_OK);
  EXPECT_EQ(document(), built);
}

TEST_F(TalkshowBuildTest, LongAndSource) {  // TC-F-063-27
  const Json r = ok(build("long", Json::array({range(10.01, 100.01), range(100.02, 200), range(300, 400)})));
  auto d = doc();
  EXPECT_EQ(d->settings.aspect, "16:9");
  EXPECT_EQ(d->settings.canvas_w, 1920);
  EXPECT_EQ(d->tracks.size(), 1u);
  EXPECT_TRUE(d->subclips.empty());
  EXPECT_EQ(r["subclipIds"], Json::array());
  EXPECT_EQ(r["clips"].size(), 3u);
  EXPECT_EQ(r["captions"], 0);
  expect_main_packed();
  // Rounding never shows the same frame twice.
  for (size_t i = 1; i < 3; ++i) EXPECT_GE(d->main_track().items[i]->src_in_fl, d->main_track().items[i - 1]->src_out_fl);
  Json cmd = build("source", nullptr);
  cmd["replace"] = true;
  ok(cmd);
  d = doc();
  ASSERT_EQ(d->main_track().items.size(), 1u);
  EXPECT_EQ(d->main_track().items[0]->duration_fl(), 600 * S);
  EXPECT_EQ(d->settings.aspect, "16:9");
}

TEST_F(TalkshowBuildTest, ReplaceIsAskedFor) {
  Json one = range(10, 40);
  one["title"] = "Một";
  const Json first = ok(build("highlight", Json::array({one})));
  const std::string built = document();
  fails(build("highlight", Json::array({one})), AC_ERR_INVALID_STATE, "project_not_empty");
  EXPECT_EQ(document(), built);
  Json cmd = build("highlight", Json::array({range(50, 90)}));
  cmd["replace"] = true;
  const Json second = ok(cmd);
  const auto d = doc();
  EXPECT_EQ(second["mediaId"], first["mediaId"]);
  EXPECT_EQ(d->media.size(), 1u);
  EXPECT_EQ(d->subclips.size(), 1u);
  EXPECT_EQ(d->clip_count(), 1u);
  EXPECT_FALSE(second.contains("removedSubclips"));
  cmd["media"] = media(100 * S, "other");
  EXPECT_NE(ok(cmd)["mediaId"], first["mediaId"]);
  EXPECT_EQ(doc()->media.size(), 1u);
  std::string err;
  EXPECT_EQ(session_.undo(&err), AC_OK);
  EXPECT_EQ(session_.undo(&err), AC_OK);
  EXPECT_EQ(document(), built);
}

TEST_F(TalkshowBuildTest, AllOrNothing) {
  const std::string empty = document();
  fails(build("highlight", Json::array()), AC_ERR_INVALID_ARGUMENT, "bad_command");
  fails(build("other", Json::array({range(1, 40)})), AC_ERR_INVALID_ARGUMENT, "bad_command");
  fails(build("highlight", Json::array({range(1, 40), range(590, 601)})), AC_ERR_INVALID_ARGUMENT, "bad_command");
  fails(build("highlight", Json::array({range(1, 40), range(40, 30)})), AC_ERR_INVALID_ARGUMENT, "bad_command");
  fails(build("highlight", Json::array({range(1, 40), range(50, 50.5)})), AC_ERR_INVALID_ARGUMENT, "subclip_too_short");
  fails(build("highlight", Json(201, range(1, 40))), AC_ERR_INVALID_STATE, "subclip_limit");
  Json cmd = build("highlight", Json::array({range(1, 40)}));
  cmd["liveDate"] = "28/11/2026";
  fails(cmd, AC_ERR_INVALID_ARGUMENT, "bad_command");
  cmd.erase("liveDate");
  cmd["crop"] = {{"x", 0.5}, {"y", 0}, {"w", 0.8}, {"h", 1}};
  fails(cmd, AC_ERR_INVALID_ARGUMENT, "crop_out_of_range");
  cmd.erase("crop");
  cmd["media"] = {{"locator", "D:/a.m4a"}, {"probe", audio_probe("a", 100 * S)}};
  fails(cmd, AC_ERR_INVALID_ARGUMENT, "no_video");
  EXPECT_EQ(document(), empty);
}

TEST(TalkshowPieces, RandomCutsNeverLoseWhatIsKept) {
  std::mt19937_64 random(7);
  const auto pick = [&](int64_t n) { return static_cast<int64_t>(random() % static_cast<uint64_t>(n)); };
  for (int round = 0; round < 2000; ++round) {
    const int64_t media = 100 * S + pick(S);
    ac::model::LiveClip c;
    c.start_fl = pick(50 * S);
    c.end_fl = c.start_fl + 1 + pick(media - c.start_fl - 1);
    Json cuts = Json::array();
    for (int i = 0; i < 4; ++i) {
      const int64_t a = pick(media - 1);
      cuts.push_back({{"startFl", a}, {"endFl", a + 1 + pick(round % 2 == 0 ? F30 * 2 : 20 * S)}});
    }
    const auto list = ac::model::live_clips_from_json(Json::array({Json{{"startFl", c.start_fl}, {"endFl", c.end_fl}, {"cuts", cuts}}}), media);
    const auto pieces = ac::model::live_pieces(list[0], {30, 1}, media);
    for (size_t i = 0; i < pieces.size(); ++i) {
      EXPECT_EQ((pieces[i].end_fl - pieces[i].start_fl) % F30, 0);
      EXPECT_LE(pieces[i].end_fl, media);
      if (i > 0) {
        EXPECT_GT(pieces[i].start_fl, pieces[i - 1].end_fl);
      }
    }
    for (int k = 0; k < 50; ++k) {
      const int64_t t = c.start_fl + pick(c.end_fl - c.start_fl);
      const bool cut = std::any_of(list[0].cuts.begin(), list[0].cuts.end(), [&](const auto& r) { return t >= r.start_fl && t < r.end_fl; });
      const bool there = std::any_of(pieces.begin(), pieces.end(), [&](const auto& r) { return t >= r.start_fl && t < r.end_fl; });
      if (!cut && t < media / F30 * F30) {
        EXPECT_TRUE(there) << round;
      }
    }
  }
}

// --- C API ------------------------------------------------------------------------------
namespace {

class TalkshowApiTest : public ::testing::Test {
 protected:
  void SetUp() override {
    root_ = dir_.path();
    // A speech model in name only: it gives the store a version.
    const fs::path res = root_ / "resources";
    fs::create_directories(res / "asr");
#if defined(_WIN32)
    const char* library = "sherpa-onnx-c-api.dll";
#elif defined(__APPLE__)
    const char* library = "libsherpa-onnx-c-api.dylib";
#else
    const char* library = "libsherpa-onnx-c-api.so";
#endif
    ASSERT_TRUE(ac::persist::write_file_durable(res / "asr" / library, "x").ok());
    write_bundle(library);
    fs::copy(fs::u8path(AC_ASSETS_DIR) / "fonts", res / "fonts", fs::copy_options::recursive);
    open(res.u8string());
  }
  void write_bundle(const char* library) {
    const Json bundle{{"version", "fake-1"}, {"files", {{{"name", library}, {"size", 1}}}}};
    ASSERT_TRUE(ac::persist::write_file_durable(root_ / "resources" / "asr" / "bundle.json", bundle.dump()).ok());
  }
  void open(const std::string& resources) {
    const std::string app = (root_ / "app").u8string(), cache = (root_ / "cache").u8string(), temp = (root_ / "temp").u8string();
    ac_engine_config c;
    std::memset(&c, 0, sizeof(c));
    c.struct_size = sizeof(c);
    c.app_data_dir = app.c_str();
    c.cache_dir = cache.c_str();
    c.temp_dir = temp.c_str();
    c.resources_dir = resources.c_str();
    c.log_level = AC_LOG_WARN;
    c.max_worker_threads = 2;
    ASSERT_EQ(ac_engine_create(&c, &engine_), AC_OK) << ac_last_error_message();
  }
  void close() {
    if (project_ != nullptr) ac_project_close(project_);
    if (engine_ != nullptr) ac_engine_destroy(engine_);
    project_ = nullptr;
    engine_ = nullptr;
  }
  void TearDown() override { close(); }

  void project() {
    ASSERT_EQ(ac_project_create(engine_, (root_ / "proj").u8string().c_str(), "{\"name\":\"p\"}", &project_), AC_OK)
        << ac_last_error_message();
  }
  asr::TranscriptStore store() const { return asr::TranscriptStore(root_ / "app" / "transcripts"); }
  // As if the live had been analysed.
  void remember(const std::string& fp, Live& l) {
    const Measures& m = l.finish();
    store().save("fake-1", fp, {{0, m.duration_fl, l.words}});
    ASSERT_TRUE(store().write(ts::measures_file(store(), "fake-1", fp), ts::encode(m)).ok());
  }
  using Call = ac_result (*)(ac_engine*, const char*, char**);
  Json call(Call fn, const Json& params, ac_result want = AC_OK, const std::string& why = {}) {
    char* out = nullptr;
    const ac_result code = fn(engine_, params.dump().c_str(), &out);
    EXPECT_EQ(code, want) << ac_last_error_message();
    if (!why.empty()) {
      EXPECT_EQ(std::string(ac_last_error_message()).rfind(why, 0), 0u) << ac_last_error_message();
    }
    Json j = out != nullptr ? Json::parse(out) : Json();
    ac_string_free(out);
    return j;
  }
  Json exec(const Json& cmd) {
    char* out = nullptr;
    EXPECT_EQ(ac_project_execute(project_, cmd.dump().c_str(), &out), AC_OK) << ac_last_error_message();
    Json j = out != nullptr ? Json::parse(out) : Json();
    ac_string_free(out);
    return j;
  }
  Json document() {
    char* out = nullptr;
    EXPECT_EQ(ac_project_get_json(project_, "project", &out), AC_OK) << ac_last_error_message();
    Json j = Json::parse(out);
    ac_string_free(out);
    return j;
  }
  struct Done {
    int32_t type = 0;
    ac_result error = AC_OK;
    Json json;
    std::vector<Json> progress;
    double seconds = 0;
  };
  Done wait(ac_task_id task, std::chrono::seconds timeout = 120s, const std::function<void(const Json&)>& seen = {}) {
    Done d;
    const auto t0 = std::chrono::steady_clock::now();
    while (std::chrono::steady_clock::now() - t0 < timeout) {
      ac_event ev;
      if (ac_engine_poll_event(engine_, &ev) != 1) {
        std::this_thread::sleep_for(2ms);
        continue;
      }
      const bool mine = ev.task_id == task;
      const int32_t type = ev.type;
      const Json j = ev.json != nullptr ? Json::parse(ev.json, nullptr, false) : Json();
      const ac_result err = ev.error;
      ac_event_dispose(&ev);
      if (!mine) continue;
      if (type == AC_EVENT_TASK_PROGRESS) {
        d.progress.push_back(j);
        if (seen) seen(j);
      }
      if (type == AC_EVENT_TASK_COMPLETED || type == AC_EVENT_TASK_FAILED || type == AC_EVENT_TASK_CANCELLED) {
        d.type = type;
        d.error = err;
        d.json = j;
        d.seconds = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
        return d;
      }
    }
    ADD_FAILURE() << "task timeout";
    return d;
  }

  TempDir dir_;
  fs::path root_;
  ac_engine* engine_ = nullptr;
  ac_project* project_ = nullptr;
};

const char* const kFp = "xxh3:00000000000000000000000000000a11";

Live two_questions() {
  Live l;
  l.pause(1).say("Tèo đã donate 50k.").pause(0.4).say("Em nên học nghề gì ạ?").pause(1).chat(40).pause(2);
  l.say("Tí đã donate 20k.").pause(0.4).say("Mua xe máy cũ có được không ạ?").pause(1).chat(40).pause(2);
  return l;
}

}  // namespace

TEST_F(TalkshowApiTest, ProposeWindowOverview) {
  call(ac_talkshow_propose, {{"fingerprint", kFp}}, AC_ERR_INVALID_STATE, "not_analyzed");
  call(ac_talkshow_window, {{"fingerprint", kFp}, {"startFl", 0}, {"endFl", S}}, AC_ERR_INVALID_STATE, "not_analyzed");
  Live l = two_questions();
  remember(kFp, l);
  const Json r = call(ac_talkshow_propose, {{"fingerprint", kFp}});
  ASSERT_EQ(r["proposals"].size(), 2u);
  const Json& p = r["proposals"][0];
  EXPECT_EQ(p["list"], "main");
  EXPECT_EQ(p["title"], "Em nên học nghề gì?");
  EXPECT_EQ(p["notSelected"], nullptr);
  for (const char* k : {"id", "selected", "startFl", "endFl", "cuts", "durationFl", "question", "flags", "reason"}) EXPECT_TRUE(p.contains(k)) << k;
  EXPECT_FALSE(p.contains("score"));
  // The title is measured with the real template.
  const Json none = call(ac_talkshow_propose, {{"fingerprint", kFp}, {"rules", {{"maxSelected", 1}}}});
  EXPECT_EQ(none["proposals"][1]["notSelected"], "limit");
  call(ac_talkshow_propose, {{"fingerprint", kFp}, {"rules", {{"maxSelected", 0}}}}, AC_ERR_INVALID_ARGUMENT, "bad_rules");
  call(ac_talkshow_propose, {{"rules", nullptr}}, AC_ERR_INVALID_ARGUMENT, "bad_params");
  char* def = nullptr;
  ASSERT_EQ(ac_talkshow_default_rules(engine_, &def), AC_OK);
  EXPECT_EQ(call(ac_talkshow_propose, {{"fingerprint", kFp}, {"rules", Json::parse(def)}}), r);
  ac_string_free(def);

  const Json w = call(ac_talkshow_window, {{"fingerprint", kFp}, {"startFl", S}, {"endFl", 4 * S}});
  EXPECT_EQ(w["words"][0]["text"], "Tèo");
  EXPECT_EQ(w["loudness"]["db"].size(), 300u);
  EXPECT_EQ(w["loudness"]["db"][0], -20.0);
  EXPECT_EQ(w["loudness"]["stepFl"], S / 100);
  EXPECT_GE(w["dips"].size(), 3u);
  for (const Json& d : w["dips"]) EXPECT_TRUE(d >= S && d <= 4 * S);
  call(ac_talkshow_window, {{"fingerprint", kFp}, {"startFl", 0}, {"endFl", 601 * S}}, AC_ERR_INVALID_ARGUMENT, "bad_range");
  EXPECT_TRUE(call(ac_talkshow_window, {{"fingerprint", kFp}, {"startFl", 500 * S}, {"endFl", 501 * S}})["words"].empty());

  char* o = nullptr;
  ASSERT_EQ(ac_talkshow_overview(engine_, kFp, 50, &o), AC_OK) << ac_last_error_message();
  const Json ov = Json::parse(o);
  ac_string_free(o);
  EXPECT_EQ(ov["loudnessDb"].size(), 50u);
  EXPECT_EQ(ov["brightness"], Json(std::vector<double>(50, 5.0)));
  EXPECT_EQ(ac_talkshow_overview(engine_, kFp, 0, &o), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_talkshow_overview(engine_, "no", 5, &o), AC_ERR_INVALID_STATE);

  // Deleting the store deletes this too.
  char* info = nullptr;
  ASSERT_EQ(ac_asr_info(engine_, 1, &info), AC_OK);
  EXPECT_EQ(Json::parse(info)["cacheBytes"], 0);
  ac_string_free(info);
  call(ac_talkshow_propose, {{"fingerprint", kFp}}, AC_ERR_INVALID_STATE, "not_analyzed");
}

// The names of the user come on top of those the team always uses.
TEST_F(TalkshowApiTest, NamesAreAddedToTheDefaultOnes) {
  Live l;
  l.pause(1).say("Tèo đã donate 50k.").pause(0.4).say("Em nên hỏi Pew Noi hay Mi Đa ạ?").pause(1).chat(40).pause(2);
  remember(kFp, l);
  const auto question = [&](const Json& names) {
    return call(ac_talkshow_propose, {{"fingerprint", kFp}, {"names", names}})["proposals"][0]["question"]["text"].get<std::string>();
  };
  EXPECT_EQ(question(nullptr), "Em nên hỏi Pewnoy hay Mi Đa ạ?");
  EXPECT_EQ(question(Json::array({{{"right", "Mida"}, {"heard", {"Mi Đa"}}}})), "Em nên hỏi Pewnoy hay Mida ạ?");
  // The same name again replaces its entry.
  EXPECT_EQ(question(Json::array({{{"right", "Pewnoy"}, {"heard", {"Mi Đa"}}}})), "Em nên hỏi Pew Noi hay Pewnoy ạ?");
}

TEST_F(TalkshowApiTest, AnalyzeChecksItsParameters) {  // TC-F-063-02
  const auto start = [&](const Json& p, ac_task_id* id) { return ac_talkshow_analyze_start(engine_, p.dump().c_str(), id); };
  ac_task_id id = 0;
  Json p{{"locator", (root_ / "gone.mp4").u8string()}, {"fingerprint", kFp}, {"durationFl", 4 * 3600 * S + 1}};
  EXPECT_EQ(start(p, &id), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(std::string(ac_last_error_message()).rfind("too_long", 0), 0u);
  for (const char* key : {"locator", "fingerprint", "durationFl"}) {
    Json bad = p;
    bad["durationFl"] = S;
    bad.erase(key);
    EXPECT_EQ(start(bad, &id), AC_ERR_INVALID_ARGUMENT) << key;
    EXPECT_EQ(std::string(ac_last_error_message()).rfind("bad_params", 0), 0u) << ac_last_error_message();
  }
  p["durationFl"] = 4 * 3600 * S;  // exactly four hours is fine
#if defined(AC_HAVE_FFMPEG)
  ASSERT_EQ(start(p, &id), AC_OK) << ac_last_error_message();
  const Done d = wait(id);
  EXPECT_EQ(d.type, AC_EVENT_TASK_FAILED);
  EXPECT_EQ(d.error, AC_ERR_NOT_FOUND);
  EXPECT_NE(d.json.dump().find("media_not_found"), std::string::npos) << d.json;
  p["locator"] = std::string(AC_TEST_FIXTURES_DIR) + "/media/still_64x48.png";
  EXPECT_EQ(start(p, &id), AC_ERR_INVALID_STATE);
  EXPECT_EQ(std::string(ac_last_error_message()).rfind("no_audio", 0), 0u);
#else
  EXPECT_EQ(start(p, &id), AC_ERR_NOT_IMPLEMENTED);
#endif
}

TEST_F(TalkshowApiTest, BuildWithCaptions) {
  Live l = two_questions();
  remember(kFp, l);
  project();
  const Json r = call(ac_talkshow_propose, {{"fingerprint", kFp}});
  Json clips = Json::array();
  for (const Json& p : r["proposals"]) clips.push_back({{"startFl", p["startFl"]}, {"endFl", p["endFl"]}, {"cuts", p["cuts"]}, {"title", p["title"]}});
  const int64_t cut = clips[0]["startFl"].get<int64_t>() + 20 * S;
  clips[0]["cuts"] = {{{"startFl", cut}, {"endFl", cut + 10 * S}}};
  clips[0]["phrases"] = {{{{"text", "KHÔNG"}, {"startFl", 0}, {"endFl", S}}}};  // never taken from outside
  clips[1]["title"] = "Một câu hỏi rất là dài mà không thể nào nằm gọn trong hai dòng chữ của tiêu đề được đâu nhé các bạn ơi";
  Json cmd{{"cmd", "talkshow.build"}, {"mode", "highlight"}, {"clips", clips},
           {"media", {{"locator", "D:/live.mp4"}, {"probe", video_probe(kFp, l.now())}}}};
  const Json b = exec(cmd);
  EXPECT_EQ(b["warnings"], Json::array());
  EXPECT_GT(b["captions"].get<int>(), 50);
  EXPECT_EQ(b["clips"][0]["flags"], Json::array());
  EXPECT_EQ(b["clips"][1]["flags"], Json::array({"title_too_long"}));
  const Json doc = document();
  const int64_t edge = b["clips"][0]["endFl"];
  std::string said;
  int captions = 0;
  for (const Json& t : doc["tracks"]) {
    if (t["type"] != "subtitle") continue;
    for (const Json& c : t["items"]) {
      ++captions;
      EXPECT_EQ(c["caption"]["source"], "auto");
      EXPECT_LE(c["text"]["words"].size(), 3u);
      const int64_t a = c["startFl"];
      for (const Json& w : c["text"]["words"])
        if (a < edge) said += w["text"].get<std::string>() + " ";
      EXPECT_EQ(doc["tracks"][0]["id"], c["caption"]["trackId"]);
    }
  }
  EXPECT_EQ(captions, b["captions"]);
  EXPECT_EQ(said.rfind("Em nên học nghề gì ạ? ", 0), 0u) << said;
  EXPECT_EQ(said.find("KHÔNG"), std::string::npos);
  // Every word outside of the cut is there once.
  size_t want = 0, got = static_cast<size_t>(std::count(said.begin(), said.end(), ' '));
  for (const auto& w : l.words) {
    const int64_t m = (w.start_fl + w.end_fl) / 2;
    if (m >= clips[0]["startFl"] && m < clips[0]["endFl"] && !(m >= cut && m < cut + 10 * S)) ++want;
  }
  EXPECT_NEAR(static_cast<double>(got), static_cast<double>(want), 1);

  cmd["replace"] = true;
  cmd["captions"] = false;
  EXPECT_EQ(exec(cmd)["captions"], 0);
  cmd["captions"] = true;
  cmd["media"]["probe"]["fingerprint"] = "xxh3:00000000000000000000000000000b22";
  const Json unknown = exec(cmd);
  EXPECT_EQ(unknown["warnings"], Json::array({"no_transcript"}));
  EXPECT_EQ(unknown["captions"], 0);
}

// AC_BENCH_TALKSHOW=1: 4 hours of transcript; 40 clips.
TEST_F(TalkshowApiTest, BenchFourHours) {
  if (std::getenv("AC_BENCH_TALKSHOW") == nullptr) GTEST_SKIP() << "set AC_BENCH_TALKSHOW=1";
  Live l;
  int i = 0;
  while (l.now() < 14300 * S)
    l.say("Tèo đã donate 50k.").pause(0.4).say(i++ % 2 == 0 ? "Em nên học nghề gì ạ?" : "Mua xe máy cũ có được không ạ?").pause(1).chat(75).pause(2);
  remember(kFp, l);
  project();
  const auto timed = [](const char* what, const std::function<void()>& run) {
    const auto t0 = std::chrono::steady_clock::now();
    run();
    std::cout << "[ bench ] " << what << ": " << std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count() << " ms\n";
  };
  Json r;
  std::cout << "[ bench ] " << l.words.size() << " words\n";
  timed("propose, first time", [&] { r = call(ac_talkshow_propose, {{"fingerprint", kFp}}); });
  timed("propose again", [&] { r = call(ac_talkshow_propose, {{"fingerprint", kFp}}); });
  const auto window = [&](int64_t length) {
    char* o = nullptr;
    const std::string p = Json{{"fingerprint", kFp}, {"startFl", 7000 * S}, {"endFl", 7000 * S + length}}.dump();
    EXPECT_EQ(ac_talkshow_window(engine_, p.c_str(), &o), AC_OK);
    ac_string_free(o);
  };
  timed("window 30 s", [&] { window(30 * S); });
  timed("window 10 min", [&] { window(600 * S); });
  timed("overview 2000", [&] {
    char* o = nullptr;
    EXPECT_EQ(ac_talkshow_overview(engine_, kFp, 2000, &o), AC_OK);
    ac_string_free(o);
  });
  Json clips = Json::array();
  for (const Json& p : r["proposals"])
    if (p["list"] == "main" && clips.size() < 40) clips.push_back({{"startFl", p["startFl"]}, {"endFl", p["endFl"]}, {"cuts", p["cuts"]}, {"title", p["title"]}});
  Json cmd{{"cmd", "talkshow.build"}, {"mode", "highlight"}, {"clips", clips}, {"media", {{"locator", "D:/live.mp4"}, {"probe", video_probe(kFp, l.now())}}}};
  Json b;
  timed("build 40 clips", [&] { b = exec(cmd); });
  std::cout << "[ bench ] clips " << clips.size() << ", captions " << b["captions"] << "\n";
  Json one = cmd;
  one["replace"] = true;
  one["clips"] = Json::array({clips[5]});
  timed("build 1 clip, replace", [&] { exec(one); });
}

#if defined(AC_HAVE_FFMPEG)
namespace {

// A live on disk: the picture of a fixture over and over, and `sound(t)`.
void write_live(const char* fixture, int seconds, const std::function<double(double)>& sound, const fs::path& out) {
  using namespace ac::media;
  const std::string in = std::string(AC_TEST_FIXTURES_DIR) + "/media/" + fixture, to = ac::persist::to_u8(out);
  FormatPtr src;
  ASSERT_GE(open_input(in, nullptr, &src), 0);
  ASSERT_GE(avformat_find_stream_info(src.get(), nullptr), 0);
  const int si = av_find_best_stream(src.get(), AVMEDIA_TYPE_VIDEO, -1, -1, nullptr, 0);
  ASSERT_GE(si, 0);
  AVFormatContext* dst = nullptr;
  ASSERT_GE(avformat_alloc_output_context2(&dst, nullptr, "mov", to.c_str()), 0);
  AVStream* v = avformat_new_stream(dst, nullptr);
  avcodec_parameters_copy(v->codecpar, src->streams[si]->codecpar);
  v->codecpar->codec_tag = 0;
  v->time_base = src->streams[si]->time_base;
  AVStream* a = avformat_new_stream(dst, nullptr);
  a->codecpar->codec_type = AVMEDIA_TYPE_AUDIO;
  a->codecpar->codec_id = AV_CODEC_ID_PCM_S16LE;
  a->codecpar->format = AV_SAMPLE_FMT_S16;
  a->codecpar->sample_rate = 48000;
  av_channel_layout_default(&a->codecpar->ch_layout, 1);
  a->codecpar->bits_per_coded_sample = 16;
  a->codecpar->block_align = 2;
  a->time_base = AVRational{1, 48000};
  ASSERT_GE(avio_open(&dst->pb, to.c_str(), AVIO_FLAG_WRITE), 0);
  ASSERT_GE(avformat_write_header(dst, nullptr), 0);
  std::vector<AVPacket*> lap;
  PacketPtr pkt(av_packet_alloc());
  while (av_read_frame(src.get(), pkt.get()) >= 0) {
    if (pkt->stream_index == si) lap.push_back(av_packet_clone(pkt.get()));
    av_packet_unref(pkt.get());
  }
  const AVRational tb = src->streams[si]->time_base;
  for (int t = 0; t < seconds; t += 2) {
    for (const AVPacket* p : lap) {
      AVPacket* c = av_packet_clone(p);
      const int64_t shift = av_rescale_q(t, AVRational{1, 1}, tb);
      c->pts += shift;
      c->dts += shift;
      c->stream_index = 0;
      av_packet_rescale_ts(c, tb, v->time_base);
      EXPECT_GE(av_write_frame(dst, c), 0);
      av_packet_free(&c);
    }
    AVPacket* c = av_packet_alloc();
    av_new_packet(c, 96000 * 2);
    for (int i = 0; i < 96000; ++i) {
      const auto s = static_cast<int16_t>(std::lround(32000 * sound(t + i / 48000.0)));
      std::memcpy(c->data + i * 2, &s, 2);
    }
    c->stream_index = 1;
    c->pts = c->dts = av_rescale_q(static_cast<int64_t>(t) * 48000, AVRational{1, 48000}, a->time_base);
    c->duration = av_rescale_q(96000, AVRational{1, 48000}, a->time_base);
    c->flags = AV_PKT_FLAG_KEY;
    EXPECT_GE(av_write_frame(dst, c), 0);
    av_packet_free(&c);
  }
  for (AVPacket* p : lap) av_packet_free(&p);
  EXPECT_GE(av_write_trailer(dst), 0);
  avio_closep(&dst->pb);
  avformat_free_context(dst);
}

}  // namespace

TEST(TalkshowMeasure, LoudnessAndBrightness) {  // TC-F-063-09
  TempDir dir;
  const fs::path file = dir.path() / "live.mov";
  // Sound of -20 dBFS in every even second.
  write_live("h264_bframes_2s.mp4", 24, [](double t) { return static_cast<int>(t) % 2 == 0 ? 0.1 * std::sqrt(2.0) * std::sin(2 * 3.14159265358979 * 1000 * t) * 32768 / 32000 : 0.0; }, file);
  Measures m;
  std::string why;
  std::vector<double> progress;
  ASSERT_EQ(ts::measure_media(ac::persist::to_u8(file), 24 * S, &m, [] { return false; }, [&](double p) { progress.push_back(p); }, &why), AC_OK) << why;
  ASSERT_EQ(m.loud.size(), 2400u);
  for (size_t i = 0; i < m.loud.size(); ++i) {
    const size_t in = i % 200;
    if (in < 2 || (in > 96 && in < 104) || in > 196) continue;
    if (in < 100) {
      EXPECT_NEAR(m.loud[i], 40, 1) << i;
    } else {
      EXPECT_GT(m.loud[i], 200) << i;
    }
  }
  ASSERT_EQ(m.luma.size(), 5u);
  // Against the first frame, decoded in the usual way.
  std::unique_ptr<ac::media::VideoDecoder> d;
  ac::media::DecoderOptions o;
  o.prefer_hw = false;
  ASSERT_EQ(ac::media::VideoDecoder::open(ac::persist::to_u8(file), o, &d, &why), AC_OK);
  ASSERT_EQ(d->next(&why), ac::media::VideoDecoder::Status::Frame);
  const AVFrame* f = d->frame();
  double sum = 0;
  for (int y = 0; y < f->height; ++y)
    for (int x = 0; x < f->width; ++x) sum += std::clamp((f->data[0][y * f->linesize[0] + x] - 16) * 255.0 / 219, 0.0, 255.0);
  for (const float v : m.luma) EXPECT_NEAR(v, sum / (f->width * f->height), 6);
  EXPECT_FALSE(progress.empty());
  Measures half;
  EXPECT_EQ(ts::measure_media(ac::persist::to_u8(file), 24 * S, &half, [] { return true; }, [](double) {}, &why), AC_ERR_CANCELLED);
  // Sound without a picture is all talk.
  Measures sound;
  ASSERT_EQ(ts::measure_media(std::string(AC_TEST_FIXTURES_DIR) + "/media/tone_mono_m12dbfs_2s.wav", 2 * S, &sound, [] { return false; }, [](double) {}, &why), AC_OK);
  EXPECT_TRUE(sound.luma.empty());
  EXPECT_NEAR(sound.db(S), -12, 3.5);
}

// Words are beeps. Every beep of what is kept is in the exported file from its
// first to its last moment, nothing of what is cut is.
TEST_F(TalkshowApiTest, ExportKeepsEveryWord) {  // TC-F-063-12
  Live l;
  l.pause(1).say("Tèo đã donate 50k.").pause(0.5).say("Em nên học lái máy cày không ạ?").pause(1).chat(20).pause(1);
  l.say("Anh ơi mấy giờ rồi ạ?").pause(0.6).say("Chín giờ nhé.").pause(1).say("Quay lại câu chuyện máy cày.").pause(0.5).chat(18).pause(2);
  l.say("Tí đã donate 10k.").pause(0.4).say("Mua xe cũ có được không ạ?").pause(1).chat(32).pause(2);
  const fs::path file = root_ / "live.mov";
  const std::vector<asr::Word> words = l.words;
  const auto beep = [&](double t) {
    const auto fl = static_cast<int64_t>(t * static_cast<double>(S));
    const auto w = std::upper_bound(words.begin(), words.end(), fl, [](int64_t x, const asr::Word& k) { return x < k.start_fl; });
    return w != words.begin() && fl < std::prev(w)->end_fl ? 0.4 * std::sin(2 * 3.14159265358979 * 1000 * t) : 0.0;
  };
  const int seconds = static_cast<int>(l.now() / S) / 2 * 2 + 2;
  l.pause(static_cast<double>(seconds) - static_cast<double>(l.now()) / static_cast<double>(S));
  write_live("h264_bframes_2s.mp4", seconds, beep, file);
  ac_task_id id = 0;
  const std::string path = ac::persist::to_u8(file);
  ASSERT_EQ(ac_media_probe_start(engine_, path.c_str(), &id), AC_OK);
  const Json probe = wait(id).json;
  const std::string fp = probe["fingerprint"];
  // Loudness of the real file, words of the made-up one.
  Live heard = l;
  Measures m;
  std::string why;
  ASSERT_EQ(ts::measure_media(path, probe["durationFl"], &m, [] { return false; }, [](double) {}, &why), AC_OK);
  store().save("fake-1", fp, {{0, m.duration_fl, words}});
  ASSERT_TRUE(store().write(ts::measures_file(store(), "fake-1", fp), ts::encode(m)).ok());
  Json rules{{"useBrightness", false}};
  const Json r = call(ac_talkshow_propose, {{"fingerprint", fp}, {"rules", rules}});
  ASSERT_EQ(r["proposals"].size(), 2u) << r.dump(1);
  ASSERT_EQ(r["proposals"][0]["cuts"].size(), 1u) << r.dump(1);
  Json clips = Json::array();
  for (const Json& p : r["proposals"]) clips.push_back({{"startFl", p["startFl"]}, {"endFl", p["endFl"]}, {"cuts", p["cuts"]}, {"title", p["title"]}});
  project();
  const Json b = exec({{"cmd", "talkshow.build"}, {"mode", "highlight"}, {"clips", clips}, {"media", {{"locator", path}, {"probe", probe}}}});
  const Json doc = document();
  for (size_t i = 0; i < 2; ++i) {
    const int64_t a = b["clips"][i]["startFl"], e = b["clips"][i]["endFl"];
    const std::string out = (root_ / ("hl" + std::to_string(i) + ".mp4")).u8string();
    ASSERT_EQ(ac_export_start(project_, Json{{"shortSide", 180}, {"rangeFl", Json::array({a, e})}}.dump().c_str(), out.c_str(), &id), AC_OK)
        << ac_last_error_message();
    const Done d = wait(id);
    ASSERT_EQ(d.type, AC_EVENT_TASK_COMPLETED) << d.json;
    std::unique_ptr<ac::audio::FfmpegAudioReader> reader;
    ASSERT_EQ(ac::audio::FfmpegAudioReader::open(out, &reader, &why), AC_OK) << why;
    const auto frames = static_cast<int>((e - a) / ac::audio::kFlicksPerSample);
    std::vector<float> pcm(static_cast<size_t>(frames) * 2);
    ASSERT_TRUE(reader->read(0, frames, pcm.data()));
    // Expected loudness at every 5 ms from the pieces on the timeline.
    size_t beeps = 0;
    for (const Json& c : doc["tracks"][0]["items"]) {
      const int64_t t0 = c["startFl"], in = c["srcInFl"], len = c["srcOutFl"].get<int64_t>() - in;
      if (t0 < a || t0 >= e) continue;
      for (const asr::Word& w : words) {
        if (w.end_fl <= in || w.start_fl >= in + len) continue;
        ++beeps;
        EXPECT_GE(w.start_fl, in) << w.text;  // whole words only
        EXPECT_LE(w.end_fl, in + len) << w.text;
        for (int64_t t = w.start_fl + S / 100; t < w.end_fl - S / 100; t += S / 200) {
          const auto at = static_cast<size_t>((t - in + t0 - a) / ac::audio::kFlicksPerSample) * 2;
          double sum = 0;
          for (size_t k = at; k < std::min(pcm.size(), at + 480); ++k) sum += static_cast<double>(pcm[k]) * pcm[k];
          EXPECT_GT(std::sqrt(sum / 480), 0.15) << w.text << " at " << static_cast<double>(t) / static_cast<double>(S);
        }
      }
    }
    size_t want = 0;
    for (const asr::Word& w : words) {
      const Json& p = clips[i];
      bool in = w.start_fl >= p["startFl"] && w.end_fl <= p["endFl"];
      for (const Json& c : p["cuts"]) in = in && !(w.start_fl >= c["startFl"] && w.end_fl <= c["endFl"]);
      want += in ? 1 : 0;
    }
    EXPECT_EQ(beeps, want);
    EXPECT_GT(beeps, 60u);
  }
}

// A real live, never part of the repository: AC_BENCH_TALKSHOW_LIVE = the file,
// AC_BENCH_TALKSHOW_DATA = folder that keeps the transcript. Prints numbers only.
TEST_F(TalkshowApiTest, BenchRealLive) {
  const char* live = std::getenv("AC_BENCH_TALKSHOW_LIVE");
  const char* data = std::getenv("AC_BENCH_TALKSHOW_DATA");
  if (live == nullptr || data == nullptr) GTEST_SKIP() << "set AC_BENCH_TALKSHOW_LIVE and AC_BENCH_TALKSHOW_DATA";
  close();
  root_ = fs::u8path(data);
  open(AC_ASSETS_DIR);
  ac_task_id id = 0;
  ASSERT_EQ(ac_media_probe_start(engine_, live, &id), AC_OK);
  const Json probe = wait(id).json;
  const Json p{{"locator", live}, {"fingerprint", probe["fingerprint"]}, {"durationFl", probe["durationFl"]}};
  for (int run = 0; run < 2; ++run) {
    ASSERT_EQ(ac_talkshow_analyze_start(engine_, p.dump().c_str(), &id), AC_OK) << ac_last_error_message();
    const Done d = wait(id, 7200s);
    ASSERT_EQ(d.type, AC_EVENT_TASK_COMPLETED) << d.json;
    std::cout << "[ bench ] analyze: " << d.seconds << " s, reused " << d.json["reused"] << ", words " << d.json["wordCount"] << "\n";
  }
  Json r;
  for (int run = 0; run < 2; ++run) {
    const auto t0 = std::chrono::steady_clock::now();
    r = call(ac_talkshow_propose, {{"fingerprint", probe["fingerprint"]}});
    std::cout << "[ bench ] propose: " << std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count() << " ms\n";
  }
  const auto sec = [](const Json& v) { return static_cast<double>(v.get<int64_t>() / (S / 10)) / 10; };
  for (const Json& s : r["sections"]) std::cout << "  " << s["kind"] << " " << sec(s["startFl"]) << " - " << sec(s["endFl"]) << "\n";
  std::cout << "  talk " << sec(r["talk"]["startFl"]) << " - " << sec(r["talk"]["endFl"]) << ", warnings " << r["warnings"] << "\n";
  std::map<std::string, int> count;
  for (const Json& x : r["proposals"]) {
    ++count["list " + x["list"].get<std::string>()];
    if (x["selected"]) ++count["selected"];
    if (x["reason"].is_string()) ++count["dropped " + x["reason"].get<std::string>()];
    for (const Json& f : x["flags"])
      if (x["list"] != "dropped") ++count["flag " + f.get<std::string>()];
    for (const Json& c : x["cuts"]) ++count["cut " + c["reason"].get<std::string>()];
    if (x["list"] != "dropped") std::cout << "  " << x["list"] << " " << sec(x["startFl"]) << " +" << sec(x["durationFl"]) << " " << x["flags"] << "\n";
  }
  for (const auto& [k, n] : count) std::cout << "  " << k << ": " << n << "\n";
  double kept = 0;
  for (const Json& x : r["longRanges"]) kept += sec(x["endFl"]) - sec(x["startFl"]);
  std::cout << "  long version: " << r["longRanges"].size() << " ranges, " << kept << " s\n";
}

// With the real speech model, when it is installed.
TEST_F(TalkshowApiTest, AnalyzeARealFile) {  // TC-F-063-05, 06
  close();
  if (!asr::check_bundle(std::string(AC_ASSETS_DIR) + "/asr").available) GTEST_SKIP() << "no speech model";
  open(AC_ASSETS_DIR);
  const fs::path file = root_ / "live.mov";
  const char* minutes = std::getenv("AC_BENCH_TALKSHOW_MIN");  // length of the live
  const char* voice = std::getenv("AC_BENCH_TALKSHOW_WAV");    // a file with speech, repeated
  const int seconds = minutes != nullptr ? std::atoi(minutes) * 60 : 40;
  std::vector<float> pcm;
  if (voice != nullptr) {
    std::unique_ptr<ac::audio::FfmpegAudioReader> r;
    std::string why;
    ASSERT_EQ(ac::audio::FfmpegAudioReader::open(voice, &r, &why), AC_OK) << why;
    std::vector<float> stereo(static_cast<size_t>(r->duration_fl() / ac::audio::kFlicksPerSample) * 2);
    ASSERT_TRUE(r->read(0, static_cast<int>(stereo.size() / 2), stereo.data()));
    for (size_t i = 0; i < stereo.size(); i += 2) pcm.push_back(stereo[i]);
  }
  write_live("h264_bframes_2s.mp4", seconds,
             [&](double t) {
               if (!pcm.empty()) return static_cast<double>(pcm[static_cast<size_t>(t * 48000) % pcm.size()]);
               return 0.2 * std::sin(2 * 3.14159265358979 * 300 * t);
             },
             file);
  const Json p{{"locator", ac::persist::to_u8(file)}, {"fingerprint", kFp}, {"durationFl", seconds * S}};
  ac_task_id id = 0;
  // Cancelled at the start: nothing to propose from.
  ASSERT_EQ(ac_talkshow_analyze_start(engine_, p.dump().c_str(), &id), AC_OK) << ac_last_error_message();
  EXPECT_EQ(ac_task_cancel(engine_, id), AC_OK);
  EXPECT_EQ(wait(id).type, AC_EVENT_TASK_CANCELLED);
  call(ac_talkshow_propose, {{"fingerprint", kFp}}, AC_ERR_INVALID_STATE, "not_analyzed");

  ASSERT_EQ(ac_talkshow_analyze_start(engine_, p.dump().c_str(), &id), AC_OK) << ac_last_error_message();
  const Done d = wait(id, 3600s);
  ASSERT_EQ(d.type, AC_EVENT_TASK_COMPLETED) << d.json;
  EXPECT_EQ(d.json["reused"], Json({{"transcript", false}, {"measures", false}}));
  EXPECT_FALSE(d.progress.empty());
  ASSERT_EQ(ac_talkshow_analyze_start(engine_, p.dump().c_str(), &id), AC_OK);
  const Done again = wait(id);
  EXPECT_EQ(again.json["reused"], Json({{"transcript", true}, {"measures", true}}));
  EXPECT_LT(again.seconds, 2);
  EXPECT_EQ(call(ac_talkshow_propose, {{"fingerprint", kFp}})["durationFl"], seconds * S);
  if (minutes != nullptr)
    std::cout << "[ bench ] analyze " << minutes << " min: " << d.seconds << " s, words " << d.json["wordCount"] << "; again " << again.seconds << " s\n";
}
#endif  // AC_HAVE_FFMPEG
