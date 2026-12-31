// F-020 voice recorder and F-018 audition. No test here, or anywhere in this
// program, opens a real microphone: see NoRealMicrophone.
#include <gtest/gtest.h>

#include <atomic>
#include <chrono>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <random>
#include <string>
#include <thread>
#include <vector>

#include <nlohmann/json.hpp>

#include "api/preview_internal.h"
#include "api/recorder_api.h"
#include "audio/audio_input.h"
#include "audio/audio_output.h"
#include "audio/mixer.h"
#include "audio/recorder.h"
#include "audio/recording_store.h"
#include "autocut_engine.h"

using namespace std::chrono_literals;
namespace fs = std::filesystem;
using Json = nlohmann::json;
using namespace ac::audio;

namespace {

constexpr int64_t S = AC_FLICKS_PER_SECOND;
constexpr int64_t kPeriod = 30000;  // the fake sound counts its samples up to here (0.625 s)

std::unique_ptr<AudioInput> no_microphone(const std::string&, InputSink*, std::string* reason, std::string* detail) {
  *reason = "no_mic";
  *detail = "tests have no microphone";
  return nullptr;
}

// Before any test runs: the null backend for the device list and a factory that
// opens nothing.
struct NoRealMicrophone {
  NoRealMicrophone() {
#if defined(_WIN32)
    _putenv_s("AUTOCUT_MIC", "null");
#else
    setenv("AUTOCUT_MIC", "null", 1);
#endif
    set_input_factory(&no_microphone);
  }
} g_no_real_microphone;

struct FakeControl {
  std::atomic<int64_t> origin_ns{0};  // time of sample 0
  std::atomic<bool> silent_stop{false};  // no more data, no notification
  std::atomic<bool> unplug{false};
  std::atomic<int> open{0};
};

// Real-time pace in 10 ms blocks with uneven delays; sample k has the value k % kPeriod.
class FakeInput final : public AudioInput {
 public:
  FakeInput(InputSink* sink, FakeControl* control) : control_(control) {
    control_->open.fetch_add(1);
    thread_ = std::thread([this, sink] {
      const int64_t origin = steady_now_ns();
      control_->origin_ns.store(origin);
      std::vector<float> block(480);
      for (int64_t n = 0; !quit_.load();) {
        const int64_t due = origin + (n + 480) * 1'000'000'000 / kRate + (n / 480 % 5) * 1'000'000;
        if (steady_now_ns() < due) {
          std::this_thread::sleep_for(500us);
          continue;
        }
        if (control_->unplug.load()) {
          sink->on_input_lost();
          return;
        }
        if (control_->silent_stop.load()) return;
        for (float& v : block) v = static_cast<float>(n++ % kPeriod) / 32767.0f;
        sink->on_input(block.data(), 480, steady_now_ns());
      }
    });
  }
  ~FakeInput() override {
    quit_.store(true);
    thread_.join();
    control_->open.fetch_sub(1);
  }

 private:
  FakeControl* control_;
  std::atomic<bool> quit_{false};
  std::thread thread_;
};

std::vector<int16_t> read_samples(const fs::path& wav) {
  std::ifstream in(wav, std::ios::binary);
  const std::vector<char> all((std::istreambuf_iterator<char>(in)), {});
  constexpr size_t header = 92;
  if (all.size() < header || std::memcmp(all.data() + 84, "data", 4) != 0) return {};
  std::vector<int16_t> out((all.size() - header) / 2);
  std::memcpy(out.data(), all.data() + header, out.size() * 2);
  return out;
}

// How far the first sample of the file is from the one captured at t_ns (ms).
double offset_ms(int16_t first, int64_t t_ns, int64_t origin_ns) {
  const double expected = static_cast<double>(t_ns - origin_ns) * kRate / 1e9;
  return std::remainder(static_cast<double>(first) - expected, static_cast<double>(kPeriod)) / kRate * 1000.0;
}

class RecorderTest : public ::testing::Test {
 protected:
  void SetUp() override {
    std::random_device rd;
    root_ = fs::temp_directory_path() / fs::u8path("autocut_rec_test_" + std::to_string(rd()));
    fs::create_directories(root_);
    set_input_factory([this](const std::string&, InputSink* sink, std::string*, std::string*) {
      return std::make_unique<FakeInput>(sink, &mic_);
    });
  }
  void TearDown() override {
    set_input_factory(&no_microphone);
    std::error_code ec;
    fs::remove_all(root_, ec);
  }
  std::unique_ptr<Recorder> open() {
    std::string reason, detail;
    auto r = Recorder::open(root_, "", &reason, &detail);
    EXPECT_NE(r, nullptr) << reason << ": " << detail;
    std::this_thread::sleep_for(60ms);
    return r;
  }
  static bool wait_stopped(Recorder& r, std::chrono::milliseconds limit) {
    const auto until = std::chrono::steady_clock::now() + limit;
    while (std::chrono::steady_clock::now() < until) {
      if (r.status().state == RecorderState::Stopped) return true;
      std::this_thread::sleep_for(5ms);
    }
    return false;
  }

  fs::path root_;
  FakeControl mic_;
};

}  // namespace

// --- Files ----------------------------------------------------------------------

TEST(RecordingStore, IdsCannotLeaveTheFolder) {
  EXPECT_TRUE(valid_recording_id("r_0123456789abcdef"));
  for (const char* bad : {"", "r_", "x_12", "r_../a", "r_12.wav", "r_AB", "../r_12", "r_0123456789abcdef0123456789"})
    EXPECT_FALSE(valid_recording_id(bad)) << bad;
}

TEST_F(RecorderTest, FileCutOffIsRecovered) {
  std::unique_ptr<WavWriter> w;
  ASSERT_TRUE(WavWriter::create(root_, 3 * S, &w).ok());
  std::vector<int16_t> second(48000);
  for (size_t i = 0; i < second.size(); ++i) second[i] = static_cast<int16_t>(i % 1000);
  ASSERT_TRUE(w->append(second.data(), second.size()).ok());
  ASSERT_TRUE(w->sync().ok());
  ASSERT_TRUE(w->append(second.data(), 24000).ok());  // after the last header update
  // What a killed app leaves: the file as it is now, plus half a sample.
  const std::string id = "r_dead";
  const fs::path cut = recording_path(root_, id);
  fs::copy_file(w->path(), cut);
  std::ofstream(cut, std::ios::binary | std::ios::app).put('\x7f');
  ASSERT_TRUE(w->finish().ok());

  const auto all = list_recordings(root_, {w->id()});
  ASSERT_EQ(all.size(), 1u);
  EXPECT_EQ(all[0].id, id);
  EXPECT_EQ(all[0].at_fl, 3 * S);
  EXPECT_EQ(all[0].frames, 72000);
  EXPECT_EQ(all[0].duration_fl(), S * 3 / 2);
  // The header now says so too, for every other program.
  uint32_t bytes = 0;
  std::ifstream in(cut, std::ios::binary);
  in.seekg(88);
  in.read(reinterpret_cast<char*>(&bytes), 4);
  EXPECT_EQ(bytes, 144000u);
  in.close();
  const Json media = recording_media(root_, id);
  EXPECT_EQ(media["path"], "recordings/r_dead.wav");
  EXPECT_EQ(media["probe"]["durationFl"], S * 3 / 2);
  EXPECT_NE(media["probe"]["fingerprint"], recording_media(root_, w->id())["probe"]["fingerprint"]);

  // Not ours, too short, broken: never offered, never touched.
  std::ofstream(recording_path(root_, "r_00"), std::ios::binary) << "not a wav file";
  std::ofstream(root_ / "recordings" / "song.wav", std::ios::binary) << "RIFF";
  std::unique_ptr<WavWriter> brief;
  ASSERT_TRUE(WavWriter::create(root_, 0, &brief).ok());
  ASSERT_TRUE(brief->append(second.data(), 1000).ok());
  ASSERT_TRUE(brief->finish().ok());
  EXPECT_EQ(list_recordings(root_, {}).size(), 2u);
  EXPECT_TRUE(recording_media(root_, "r_00").is_null());
  EXPECT_TRUE(recording_media(root_, brief->id()).is_null());
}

// --- Recorder ----------------------------------------------------------------------

TEST_F(RecorderTest, StartsAtTheMomentThePositionIsHeard) {
  auto r = open();
  // A busy machine delays the made-up microphone now and then. A recorder that
  // starts at the wrong moment does so in every round.
  int on_time = 0;
  for (int round = 0; round < 3; ++round) {
    const int64_t heard = steady_now_ns() + 130'000'000 + round * 37'000'000;
    Recorder::Params p;
    p.at_fl = 5 * S;
    std::atomic<int> ended{0};
    p.origin = [&](int64_t* ns) {
      if (steady_now_ns() < heard + 50'000'000) return false;  // known only a while later
      *ns = heard;
      return true;
    };
    p.ended = [&] { ended.fetch_add(1); };
    ASSERT_TRUE(r->start(p).ok());
    EXPECT_EQ(r->status().state, RecorderState::Recording);
    EXPECT_EQ(r->start(p).code, AC_ERR_INVALID_STATE);
    std::this_thread::sleep_for(900ms);
    const Recorder::Status live = r->status();
    EXPECT_GT(live.elapsed_fl, S / 3);
    EXPECT_GT(live.peak_db, -20.0);
    const int64_t stopped = steady_now_ns();
    Recorder::Result out;
    ASSERT_TRUE(r->stop(&out).ok());
    EXPECT_LT(steady_now_ns() - stopped, 500'000'000);
    EXPECT_EQ(ended.load(), 1);
    EXPECT_EQ(out.at_fl, 5 * S);
    EXPECT_EQ(out.reason, RecordEnd::User);
    const auto samples = read_samples(recording_path(root_, out.id));
    ASSERT_EQ(static_cast<int64_t>(samples.size()), out.frames);
    const double off = offset_ms(samples[0], heard, mic_.origin_ns.load());
    std::printf("[ info ] start off by %.3f ms\n", off);
    const double length_off = static_cast<double>(out.frames) / kRate - static_cast<double>(stopped - heard) / 1e9;
    on_time += std::fabs(off) < 5.0 && std::fabs(length_off) <= 0.01 ? 1 : 0;
    for (size_t i = 1; i < samples.size(); ++i)  // no hole, no repeat
      ASSERT_EQ((samples[i] - samples[i - 1] + kPeriod) % kPeriod, 1) << i;
    EXPECT_EQ(r->status().state, RecorderState::Stopped);
  }
  Recorder::Result none;
  EXPECT_EQ(r->stop(&none).message.rfind("not_recording:", 0), 0u);
  EXPECT_GE(on_time, 1);
}

TEST_F(RecorderTest, TooShortLeavesNoFile) {
  auto r = open();
  ASSERT_TRUE(r->start({}).ok());
  std::this_thread::sleep_for(200ms);
  Recorder::Result out;
  const auto st = r->stop(&out);
  EXPECT_EQ(st.code, AC_ERR_INVALID_STATE);
  EXPECT_EQ(st.message.rfind("too_short:", 0), 0u) << st.message;
  EXPECT_TRUE(fs::is_empty(root_ / "recordings"));
}

TEST_F(RecorderTest, StopsByItselfAtTheLongestLength) {
  auto r = open();
  Recorder::Params p;
  p.max_frames = 30000;
  ASSERT_TRUE(r->start(p).ok());
  ASSERT_TRUE(wait_stopped(*r, 3000ms));
  EXPECT_EQ(r->status().reason, RecordEnd::Length);
  Recorder::Result out;
  ASSERT_TRUE(r->stop(&out).ok());
  EXPECT_EQ(out.frames, 30000);
  EXPECT_EQ(out.reason, RecordEnd::Length);
}

TEST_F(RecorderTest, MicrophoneLostKeepsWhatWasSaid) {
  int in_time = 0;
  // A busy machine may wake the threads late: one of two tries must be on time.
  for (const bool notified : {true, false, true, false}) {
    mic_.unplug.store(false);
    mic_.silent_stop.store(false);
    auto r = open();
    ASSERT_TRUE(r->start({}).ok());
    std::this_thread::sleep_for(700ms);
    const int64_t gone = steady_now_ns();
    (notified ? mic_.unplug : mic_.silent_stop).store(true);
    ASSERT_TRUE(wait_stopped(*r, 3000ms));
    const double ms = static_cast<double>(steady_now_ns() - gone) / 1e6;
    std::printf("[ info ] %s: stopped after %.0f ms\n", notified ? "notified" : "no data", ms);
    if (ms <= 1000.0) in_time |= notified ? 1 : 2;
    EXPECT_EQ(r->status().reason, RecordEnd::MicLost);
    Recorder::Result out;
    ASSERT_TRUE(r->stop(&out).ok());
    EXPECT_GE(out.frames, 30000);
    EXPECT_EQ(r->start({}).message.rfind("no_mic:", 0), 0u);
  }
  EXPECT_EQ(in_time, 3);
}

TEST_F(RecorderTest, DiskFullAndWriteErrors) {
  auto r = open();
  r->set_limits({[] { return int64_t{1000}; }, {}});
  EXPECT_EQ(r->start({}).code, AC_ERR_DISK_FULL);
  for (const ac_result code : {AC_ERR_DISK_FULL, AC_ERR_IO}) {
    r->set_limits({{}, [code](int64_t written) {
                     return written >= 26400 ? ac::persist::IoStatus{code, "x"} : ac::persist::IoStatus{};
                   }});
    ASSERT_TRUE(r->start({}).ok());
    ASSERT_TRUE(wait_stopped(*r, 3000ms));
    Recorder::Result out;
    ASSERT_TRUE(r->stop(&out).ok());
    EXPECT_EQ(out.reason, code == AC_ERR_DISK_FULL ? RecordEnd::DiskFull : RecordEnd::WriteError);
    EXPECT_GE(out.frames, 26400);
    RecordingInfo info;
    ASSERT_TRUE(read_recording(root_, out.id, &info));
    EXPECT_EQ(info.frames, out.frames);
  }
}

TEST_F(RecorderTest, ClosingKeepsARunningRecording) {
  auto r = open();
  ASSERT_TRUE(r->start({}).ok());
  std::this_thread::sleep_for(700ms);
  r.reset();
  EXPECT_EQ(mic_.open.load(), 0);
  ASSERT_EQ(list_recordings(root_, {}).size(), 1u);
}

TEST_F(RecorderTest, NullDeviceOfMiniaudio) {
  set_input_factory({});  // the real code path, on miniaudio's null backend (AUTOCUT_MIC=null)
  const InputList list = list_inputs();
  ASSERT_FALSE(list.inputs.empty());
  EXPECT_NE(list.inputs[0].name.find("NULL"), std::string::npos) << list.inputs[0].name;
  if (list.inputs[0].name.find("NULL") == std::string::npos) return;  // never go on with a real one
  std::string reason, detail;
  EXPECT_EQ(Recorder::open(root_, "ffff", &reason, &detail), nullptr);
  EXPECT_EQ(reason, "no_mic");
  auto r = open();
  ASSERT_TRUE(r->start({}).ok());
  std::this_thread::sleep_for(900ms);
  Recorder::Result out;
  ASSERT_TRUE(r->stop(&out).ok());
  EXPECT_NEAR(static_cast<double>(out.frames) / kRate, 0.9, 0.15);
  EXPECT_DOUBLE_EQ(out.peak_db, kSilenceDb);
}

// --- C API ---------------------------------------------------------------------------

namespace {

class RecorderApi : public RecorderTest {
 protected:
  void SetUp() override {
    RecorderTest::SetUp();
    const std::string app = (root_ / "app").u8string();
    ac_engine_config c;
    std::memset(&c, 0, sizeof(c));
    c.struct_size = sizeof(c);
    c.app_data_dir = c.cache_dir = c.temp_dir = app.c_str();
    c.log_level = AC_LOG_WARN;
    c.max_worker_threads = 1;
    ASSERT_EQ(ac_engine_create(&c, &engine_), AC_OK) << ac_last_error_message();
    dir_ = (root_ / fs::u8path(u8"Dự án thu")).u8string();
    ASSERT_EQ(ac_project_create(engine_, dir_.c_str(), R"({"name":"p","aspect":"16:9","fps":{"num":30,"den":1}})", &project_),
              AC_OK);
  }
  void TearDown() override {
    ac_recorder_close(rec_);
    if (project_ != nullptr) ac_project_close(project_);
    ac_engine_destroy(engine_);
    RecorderTest::TearDown();
  }
  Json take(char* s) {
    Json j = s != nullptr ? Json::parse(s) : Json();
    ac_string_free(s);
    return j;
  }
  Json exec(const Json& cmd, ac_result expected = AC_OK) {
    char* out = nullptr;
    EXPECT_EQ(ac_project_execute(project_, cmd.dump().c_str(), &out), expected) << cmd << ac_last_error_message();
    return take(out);
  }
  Json get(const char* query) {
    char* out = nullptr;
    EXPECT_EQ(ac_project_get_json(project_, query, &out), AC_OK) << ac_last_error_message();
    return take(out);
  }
  ac_recorder_status status() {
    ac_recorder_status s;
    std::memset(&s, 0, sizeof(s));
    s.struct_size = sizeof(s);
    EXPECT_EQ(ac_recorder_get(rec_, &s), AC_OK) << ac_last_error_message();
    return s;
  }
  static std::string reason() {
    const std::string m = ac_last_error_message();
    return m.substr(0, m.find(':'));
  }
  Json record(std::chrono::milliseconds length, const Json& params, ac_preview* preview = nullptr) {
    EXPECT_EQ(ac_recorder_start(rec_, preview, params.dump().c_str()), AC_OK) << ac_last_error_message();
    std::this_thread::sleep_for(length);
    char* out = nullptr;
    EXPECT_EQ(ac_recorder_stop(rec_, &out), AC_OK) << ac_last_error_message();
    return take(out);
  }

  std::string dir_;
  ac_engine* engine_ = nullptr;
  ac_project* project_ = nullptr;
  ac_recorder* rec_ = nullptr;
};

}  // namespace

TEST_F(RecorderApi, RecordPlaceUndoDiscard) {
  char* listed = nullptr;
  ASSERT_EQ(ac_audio_inputs(engine_, &listed), AC_OK);
  const Json inputs = take(listed);
  ASSERT_TRUE(inputs["inputs"].is_array());
  EXPECT_EQ(inputs["access"], "granted");
  EXPECT_EQ(mic_.open.load(), 0);  // listing opens nothing

  ASSERT_EQ(ac_recorder_open(project_, R"({"deviceId":""})", &rec_), AC_OK) << ac_last_error_message();
  ac_recorder* second = nullptr;
  EXPECT_EQ(ac_recorder_open(project_, nullptr, &second), AC_ERR_BUSY);
  EXPECT_EQ(reason(), "mic_busy");
  std::this_thread::sleep_for(700ms);
  EXPECT_EQ(status().state, AC_RECORDER_METERING);
  EXPECT_GT(status().peak_db, -40.0);
  EXPECT_EQ(ac_recorder_start(rec_, nullptr, R"({"atFl":1.5})"), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_recorder_start(rec_, nullptr, R"({"atFl":0,"maxFl":0})"), AC_ERR_INVALID_ARGUMENT);

  ASSERT_EQ(ac_recorder_start(rec_, nullptr, Json{{"atFl", 2 * S + 5}}.dump().c_str()), AC_OK) << ac_last_error_message();
  std::this_thread::sleep_for(700ms);
  EXPECT_TRUE(get("recordings").empty());  // still running
  char* out = nullptr;
  ASSERT_EQ(ac_recorder_stop(rec_, &out), AC_OK);
  const Json r = take(out);
  EXPECT_EQ(r["atFl"], 2 * S);  // on the frame grid
  EXPECT_EQ(r["reason"], AC_RECORD_END_USER);
  EXPECT_GT(r["peakDb"].get<double>(), -20.0);
  const std::string id = r["recordingId"];
  ASSERT_EQ(get("recordings").size(), 1u);
  EXPECT_EQ(get("recordings")[0], (Json{{"recordingId", id}, {"atFl", 2 * S}, {"durationFl", r["durationFl"]}}));

  // A file named by the caller is ignored.
  const Json add{{"cmd", "voice.add"}, {"recordingId", id}, {"atFl", 2 * S}, {"name", "Voice"}, {"recording", {{"absolute", "C:/x"}}}};
  const Json placed = exec(add);
  EXPECT_TRUE(get("recordings").empty());
  const Json media = get("media");
  EXPECT_NE(media.dump().find("recordings/" + id + ".wav"), std::string::npos) << media;
  EXPECT_EQ(media.dump().find("C:/x"), std::string::npos);
  EXPECT_EQ(ac_recording_discard(project_, id.c_str()), AC_ERR_INVALID_STATE);
  EXPECT_EQ(reason(), "recording_in_use");

  // "Discard and record again".
  ASSERT_EQ(ac_project_undo(project_), AC_OK);
  EXPECT_EQ(get("recordings").size(), 1u);
  ASSERT_EQ(ac_recording_discard(project_, id.c_str()), AC_OK) << ac_last_error_message();
  EXPECT_FALSE(fs::exists(recording_path(fs::u8path(dir_), id)));
  EXPECT_NE(ac_project_redo(project_), AC_OK);  // nothing brings the clip back without its file
  EXPECT_EQ(ac_recording_discard(project_, id.c_str()), AC_ERR_NOT_FOUND);
  EXPECT_EQ(ac_recording_discard(project_, "../project"), AC_ERR_NOT_FOUND);
  exec(add, AC_ERR_NOT_FOUND);
  EXPECT_EQ(reason(), "recording_not_found");
  record(700ms, {{"atFl", 0}});  // the same recorder goes on
}

TEST_F(RecorderApi, SurvivesReopenAndDuplicate) {
  ASSERT_EQ(ac_recorder_open(project_, nullptr, &rec_), AC_OK);
  const Json a = record(700ms, {{"atFl", 0}}), b = record(700ms, {{"atFl", S}});
  const std::string placed = exec({{"cmd", "voice.add"}, {"recordingId", a["recordingId"]}, {"atFl", 0}, {"name", "A"}})["clipId"];
  // Closing the project closes the microphone and keeps a running recording.
  ASSERT_EQ(ac_recorder_start(rec_, nullptr, R"({"atFl":0})"), AC_OK);
  std::this_thread::sleep_for(700ms);
  ac_project_close(project_);
  project_ = nullptr;
  EXPECT_EQ(mic_.open.load(), 0);
  ac_recorder_status s;
  std::memset(&s, 0, sizeof(s));
  s.struct_size = sizeof(s);
  EXPECT_EQ(ac_recorder_get(rec_, &s), AC_ERR_INVALID_STATE);

  const std::string copy = (root_ / "copy").u8string();
  ASSERT_EQ(ac_project_duplicate(engine_, dir_.c_str(), copy.c_str(), "copy"), AC_OK) << ac_last_error_message();
  EXPECT_TRUE(fs::exists(recording_path(fs::u8path(copy), a["recordingId"])));
  EXPECT_FALSE(fs::exists(recording_path(fs::u8path(copy), b["recordingId"])));  // on no timeline
  char* warnings = nullptr;
  ASSERT_EQ(ac_project_open(engine_, copy.c_str(), &project_, &warnings), AC_OK) << ac_last_error_message();
  ac_string_free(warnings);
  EXPECT_EQ(get(("object:" + placed).c_str())["role"], "voice");
  EXPECT_NE(get("media").dump().find("copy"), std::string::npos);
  ac_project_close(project_);
  project_ = nullptr;
  ASSERT_EQ(ac_project_open(engine_, dir_.c_str(), &project_, &warnings), AC_OK);
  ac_string_free(warnings);
  EXPECT_EQ(get("recordings").size(), 2u);  // b and the one cut off by the close
}

// A highlight project made from this one keeps the sound when this one is gone.
TEST_F(RecorderApi, ImportedRangeBringsItsRecording) {
  const Json video{{"locator", "x.mp4"}, {"durationFl", 10 * S}, {"container", "mp4"}, {"fingerprint", "x"},
                   {"video", {{"width", 1920}, {"height", 1080}, {"rotation", 0}, {"fps", {{"num", 30}, {"den", 1}}}}},
                   {"audio", nullptr}, {"image", nullptr}, {"warnings", Json::array()}};
  const std::string m = exec({{"cmd", "media.add"}, {"locator", "x.mp4"}, {"probe", video}})["mediaId"];
  exec({{"cmd", "clip.insert"}, {"mediaId", m}});
  ASSERT_EQ(ac_recorder_open(project_, nullptr, &rec_), AC_OK);
  const std::string id = record(700ms, {{"atFl", 0}})["recordingId"];
  exec({{"cmd", "voice.add"}, {"recordingId", id}, {"atFl", 0}, {"name", "A"}});
  const Json document = get("project");
  ac_project_close(project_);
  project_ = nullptr;

  const std::string made = (root_ / "highlight").u8string();
  ASSERT_EQ(ac_project_create(engine_, made.c_str(), R"({"name":"h","aspect":"9:16"})", &project_), AC_OK);
  const Json r = exec({{"cmd", "project.import_range"}, {"document", document}, {"startFl", 0}, {"endFl", 5 * S}});
  EXPECT_FALSE(r.contains("recordingsMissing")) << r.dump();
  EXPECT_TRUE(fs::exists(recording_path(fs::u8path(made), id)));
  EXPECT_TRUE(get("recordings").empty());
  ASSERT_EQ(ac_project_delete(engine_, dir_.c_str(), 0), AC_OK) << ac_last_error_message();
  ac_project_close(project_);
  project_ = nullptr;
  char* warnings = nullptr;
  ASSERT_EQ(ac_project_open(engine_, made.c_str(), &project_, &warnings), AC_OK);
  ac_string_free(warnings);
  std::string status = "none";  // files are looked up in the background
  for (int i = 0; i < 100 && (status == "none" || status == "probing"); ++i) {
    std::this_thread::sleep_for(20ms);
    for (const Json& x : get("media"))
      if (x.value("recordingId", "") == id) status = x.value("status", "");
  }
  EXPECT_EQ(status, "online");
}

TEST_F(RecorderApi, OpenErrors) {
  const std::pair<const char*, ac_result> cases[] = {
      {"mic_denied", AC_ERR_INVALID_STATE}, {"mic_busy", AC_ERR_BUSY}, {"no_mic", AC_ERR_NOT_FOUND}};
  for (const auto& [why, code] : cases) {
    set_input_factory([w = why](const std::string&, InputSink*, std::string* r, std::string* d) {
      *r = w;
      *d = "x";
      return std::unique_ptr<AudioInput>();
    });
    EXPECT_EQ(ac_recorder_open(project_, nullptr, &rec_), code);
    EXPECT_EQ(reason(), why);
    EXPECT_EQ(rec_, nullptr);
  }
  EXPECT_EQ(ac_recorder_open(project_, "{oops", &rec_), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_recorder_open(nullptr, nullptr, &rec_), AC_ERR_INVALID_ARGUMENT);
  ac_recorder_close(nullptr);
}

TEST_F(RecorderApi, AuditionArguments) {
  const std::string none = (root_ / "none.mp3").u8string();
  EXPECT_EQ(ac_audition_play(engine_, none.c_str(), 0), AC_ERR_NOT_FOUND);
  EXPECT_EQ(reason(), "media_not_found");
  EXPECT_EQ(ac_audition_play(engine_, nullptr, 0), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_audition_stop(engine_), AC_OK);
  char* out = nullptr;
  ASSERT_EQ(ac_audition_get(engine_, &out), AC_OK);
  EXPECT_EQ(take(out), (Json{{"playing", false}, {"positionFl", 0}, {"durationFl", 0}}));
}

#if defined(AC_HAVE_FFMPEG)
TEST_F(RecorderApi, AuditionPlaysToTheEnd) {
  AudioOutput::use_null_device(true);
  const auto state = [&] {
    char* out = nullptr;
    EXPECT_EQ(ac_audition_get(engine_, &out), AC_OK);
    return take(out);
  };
  const auto wait = [&](auto done) {
    for (int i = 0; i < 800; ++i) {
      if (done(state())) return true;
      std::this_thread::sleep_for(5ms);
    }
    return false;
  };
  const std::string file = (fs::u8path(AC_TEST_FIXTURES_DIR) / "media" / "h264_aac_320x180_2s.mp4").u8string();
  const auto t0 = std::chrono::steady_clock::now();
  ASSERT_EQ(ac_audition_play(engine_, file.c_str(), S), AC_OK) << ac_last_error_message();
  EXPECT_TRUE(wait([](const Json& j) { return j["positionFl"].get<int64_t>() > S; }));
  std::printf("[ info ] sound after %.0f ms\n",
              std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count());
  EXPECT_NEAR(state()["durationFl"].get<double>() / S, 2.0, 0.1);
  EXPECT_TRUE(wait([](const Json& j) { return !j["playing"].get<bool>(); }));
  EXPECT_EQ(state()["positionFl"], state()["durationFl"]);
  ASSERT_EQ(ac_audition_play(engine_, file.c_str(), 0), AC_OK);
  ASSERT_EQ(ac_audition_play(engine_, file.c_str(), 0), AC_OK);  // replaces the first
  EXPECT_TRUE(state()["playing"].get<bool>());
  ASSERT_EQ(ac_audition_stop(engine_), AC_OK);
  EXPECT_FALSE(state()["playing"].get<bool>());
  const fs::path text = root_ / "text.mp3";
  std::ofstream(text) << "no sound here";
  ASSERT_EQ(ac_audition_play(engine_, text.u8string().c_str(), 0), AC_OK);
  EXPECT_TRUE(wait([](const Json& j) { return j.value("error", "") == "no_audio" && !j["playing"].get<bool>(); }));
  ASSERT_EQ(ac_audition_play(engine_, file.c_str(), 0), AC_OK);  // left playing: engine destroy stops it
  AudioOutput::use_null_device(false);
}
#endif

#if defined(AC_HAVE_GPU)
TEST_F(RecorderApi, LinedUpWithThePreview) {
  const std::string file = (fs::u8path(AC_TEST_FIXTURES_DIR) / "media" / "h264_aac_320x180_2s.mp4").u8string();
  const Json probe{{"fingerprint", "x"}, {"durationFl", 2 * S}, {"video", {{"width", 320}, {"height", 180}}}, {"audio", {{"channels", 2}}}};
  const Json m = exec({{"cmd", "media.add"}, {"locator", file}, {"probe", probe}});
  exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}});
  const int64_t end = get("summary")["durationFl"];
  for (const int32_t sound : {1, 0}) {
    ac::api::preview_use_null_audio_device(true);
    ac_preview_config cfg;
    std::memset(&cfg, 0, sizeof(cfg));
    cfg.struct_size = sizeof(cfg);
    cfg.enable_audio = sound;
    ac_preview* p = nullptr;
    ASSERT_EQ(ac_preview_create(project_, &cfg, &p), AC_OK) << ac_last_error_message();
    ac::api::preview_use_null_audio_device(false);
    ac_output_target t;
    std::memset(&t, 0, sizeof(t));
    t.struct_size = sizeof(t);
    t.kind = AC_OUTPUT_CPU_RGBA;
    t.width = 160;
    t.height = 90;
    ASSERT_EQ(ac_preview_set_output(p, &t), AC_OK);
    ASSERT_EQ(ac_recorder_open(project_, nullptr, &rec_), AC_OK) << ac_last_error_message();
    std::this_thread::sleep_for(100ms);
    for (const bool play : {false, true}) {
      ASSERT_EQ(ac_recorder_start(rec_, p, Json{{"atFl", S / 2}, {"playProject", play}}.dump().c_str()), AC_OK)
          << ac_last_error_message();
      std::this_thread::sleep_for(700ms);
      // The position is refreshed now and then: take the time when it changes.
      const int64_t last = ac_preview_get_position(p);
      int64_t pos = last, now = steady_now_ns();
      for (const int64_t until = now + 3'000'000'000; pos == last && now < until; now = steady_now_ns())
        pos = ac_preview_get_position(p);
      ASSERT_GT(pos, S / 2);
      std::this_thread::sleep_for(200ms);
      char* out = nullptr;
      ASSERT_EQ(ac_recorder_stop(rec_, &out), AC_OK) << ac_last_error_message();
      const Json r = take(out);
      EXPECT_EQ(ac_preview_get_state(p), AC_PLAYBACK_PAUSED);
      const auto samples = read_samples(recording_path(fs::u8path(dir_), r["recordingId"]));
      ASSERT_FALSE(samples.empty());
      const int64_t heard = now - static_cast<int64_t>(static_cast<double>(pos - S / 2) / S * 1e9);
      const double off = offset_ms(samples[0], heard, mic_.origin_ns.load());
      std::printf("[ info ] audio device %d, project sound %d: off by %.1f ms\n", sound, play, off);
      EXPECT_LT(std::fabs(off), 40.0);
    }
    // Past the end of the video: the last frame stays, the recording goes on.
    const Json past = record(700ms, {{"atFl", end - S / 5}, {"playProject", true}}, p);
    EXPECT_GT(past["durationFl"].get<int64_t>(), S * 2 / 5);
    EXPECT_EQ(ac_preview_get_position(p), end);
    const Json beyond = record(700ms, {{"atFl", end + S}, {"playProject", false}}, p);
    EXPECT_EQ(beyond["atFl"], end + S);
    EXPECT_GT(beyond["durationFl"].get<int64_t>(), S / 2);
    ac_recorder_close(rec_);
    rec_ = nullptr;
    ac_preview_destroy(p);
  }
}
#endif
