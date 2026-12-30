// Project persistence (BE-4, F-001): file format, atomic save with backup,
// recovery, migration, lock, autosave, summary, duplicate, delete, relink.
#include <gtest/gtest.h>

#include <chrono>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <map>
#include <random>
#include <string>
#include <thread>
#include <vector>

#include <nlohmann/json.hpp>

#include "autocut_engine.h"
#include "model/json_io.h"
#include "persist/file_io.h"
#include "persist/project_store.h"

namespace fs = std::filesystem;
using Json = nlohmann::json;
using Clock = std::chrono::steady_clock;

namespace {

constexpr int64_t S = AC_FLICKS_PER_SECOND;

fs::path unique_root() {
  std::random_device rd;
  return fs::temp_directory_path() / fs::u8path("autocut_persist_" + std::to_string(rd()));
}

std::string slurp(const fs::path& p) {
  std::ifstream f(p, std::ios::binary);
  return std::string((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
}

void spit(const fs::path& p, const std::string& s) {
  std::ofstream f(p, std::ios::binary | std::ios::trunc);
  f << s;
}

Json probe(const std::string& fp, int64_t dur) {
  return Json{{"fingerprint", fp}, {"durationFl", dur}, {"video", Json::object()}, {"audio", Json::object()}};
}

// ---------------------------------------------------------------------------
// Store level (pure functions over a folder)
// ---------------------------------------------------------------------------
class Store : public ::testing::Test {
 protected:
  void SetUp() override {
    root_ = unique_root();
    dir_ = root_ / fs::u8path(u8"Dự án lưu");
    fs::create_directories(dir_);
  }
  void TearDown() override {
    std::error_code ec;
    fs::remove_all(root_, ec);
  }
  static ac::model::Document doc_named(const std::string& name) {
    ac::model::Document d = ac::model::make_empty_document("p_store", name);
    return d;
  }
  fs::path root_, dir_;
};

TEST_F(Store, SaveThenLoadRoundTripsDocumentAndUi) {
  ac::model::Document d = doc_named(u8"Talkshow 07-12 — tiếng Việt");
  d.extra["futureField"] = Json{{"x", 1}};
  ac::model::UiState ui{5 * S, 3.0};
  const auto sr = ac::persist::save_project(dir_, d, ui);
  ASSERT_TRUE(sr.status.ok()) << sr.status.message;
  EXPECT_TRUE(fs::exists(dir_ / "project.acproj"));
  EXPECT_TRUE(fs::exists(dir_ / "summary.json"));
  EXPECT_FALSE(fs::exists(dir_ / "project.acproj.tmp"));
  EXPECT_FALSE(fs::exists(dir_ / "project.acproj.prev"));  // first save has nothing to back up

  const Json file = Json::parse(slurp(dir_ / "project.acproj"));
  EXPECT_EQ(file["format"], "autocut.project");
  EXPECT_EQ(file["formatVersion"], ac::model::kFormatVersion);
  EXPECT_TRUE(file["writer"].contains("engine"));
  EXPECT_EQ(file["ui"]["playheadFl"], 5 * S);

  const auto lr = ac::persist::load_project(dir_);
  ASSERT_EQ(lr.code, AC_OK) << lr.message;
  EXPECT_TRUE(lr.warnings.empty());
  EXPECT_EQ(lr.doc.name, d.name);
  EXPECT_EQ(lr.ui.playhead_fl, 5 * S);
  EXPECT_DOUBLE_EQ(lr.ui.zoom, 3.0);
  EXPECT_EQ(lr.doc.extra["futureField"]["x"], 1);  // unknown fields survive (overview §5.4)
  EXPECT_FALSE(lr.doc.extra.contains("savedAt"));
}

TEST_F(Store, SecondSaveKeepsPreviousAsBackup) {
  ASSERT_TRUE(ac::persist::save_project(dir_, doc_named("v1"), {}).status.ok());
  ASSERT_TRUE(ac::persist::save_project(dir_, doc_named("v2"), {}).status.ok());
  EXPECT_EQ(Json::parse(slurp(dir_ / "project.acproj"))["name"], "v2");
  EXPECT_EQ(Json::parse(slurp(dir_ / "project.acproj.prev"))["name"], "v1");
}

TEST_F(Store, CorruptMainFileRecoversFromBackup) {
  ASSERT_TRUE(ac::persist::save_project(dir_, doc_named("v1"), {}).status.ok());
  ASSERT_TRUE(ac::persist::save_project(dir_, doc_named("v2"), {}).status.ok());
  const std::string good = slurp(dir_ / "project.acproj");
  spit(dir_ / "project.acproj", good.substr(0, good.size() / 2));  // torn write / power loss
  const auto lr = ac::persist::load_project(dir_);
  ASSERT_EQ(lr.code, AC_OK) << lr.message;
  EXPECT_EQ(lr.doc.name, "v1");
  ASSERT_EQ(lr.warnings.size(), 1u);
  EXPECT_EQ(lr.warnings[0]["code"], "recovered_from_backup");
}

TEST_F(Store, CompleteTempFileWinsOverBackup) {
  ASSERT_TRUE(ac::persist::save_project(dir_, doc_named("v1"), {}).status.ok());
  ASSERT_TRUE(ac::persist::save_project(dir_, doc_named("v2"), {}).status.ok());
  // Crash after the new copy was flushed but before the swap, main damaged.
  spit(dir_ / "project.acproj.tmp", ac::persist::serialize_project(doc_named("v3"), {}, dir_));
  spit(dir_ / "project.acproj", "{\"format\":\"autocut.proj");
  const auto lr = ac::persist::load_project(dir_);
  ASSERT_EQ(lr.code, AC_OK) << lr.message;
  EXPECT_EQ(lr.doc.name, "v3");
  EXPECT_EQ(lr.warnings[0]["code"], "recovered_from_temp");
}

TEST_F(Store, NothingReadableIsCorruptAndEmptyFolderIsNotFound) {
  EXPECT_EQ(ac::persist::load_project(dir_).code, AC_ERR_NOT_FOUND);
  spit(dir_ / "project.acproj", "garbage");
  spit(dir_ / "project.acproj.prev", "{\"format\":\"something.else\"}");
  const auto lr = ac::persist::load_project(dir_);
  EXPECT_EQ(lr.code, AC_ERR_CORRUPT_FILE);
  EXPECT_EQ(lr.message.rfind("corrupt_file:", 0), 0u) << lr.message;
}

TEST_F(Store, NewerFormatIsRefused) {
  Json j = Json::parse(ac::persist::serialize_project(doc_named("future"), {}, dir_));
  j["formatVersion"] = 7;
  j["minReaderVersion"] = ac::model::kFormatVersion + 1;
  spit(dir_ / "project.acproj", j.dump());
  const auto lr = ac::persist::load_project(dir_);
  EXPECT_EQ(lr.code, AC_ERR_VERSION_TOO_NEW);
  EXPECT_EQ(lr.message.rfind("version_too_new:", 0), 0u);
  // A newer writer that still allows v1 readers opens fine (unknown fields kept).
  j["minReaderVersion"] = 1;
  j["addedInV7"] = "kept";
  spit(dir_ / "project.acproj", j.dump());
  const auto ok = ac::persist::load_project(dir_);
  ASSERT_EQ(ok.code, AC_OK) << ok.message;
  EXPECT_EQ(ok.doc.extra["addedInV7"], "kept");
}

TEST_F(Store, MigrationChainRunsAndKeepsOriginal) {
  // Pretend an older "v0" format stored the name under "title".
  Json old = Json::parse(ac::persist::serialize_project(doc_named(""), {}, dir_));
  old["formatVersion"] = 0;
  old.erase("name");
  old["title"] = u8"Dự án cũ";
  spit(dir_ / "project.acproj", old.dump());
  std::map<int, ac::persist::MigrationStep> steps;
  steps[0] = [](const Json& in) {
    Json out = in;
    out["name"] = in["title"];
    out.erase("title");
    return out;
  };
  steps[1] = ac::persist::default_migrations().at(1);
  const auto lr = ac::persist::load_project(dir_, steps);
  ASSERT_EQ(lr.code, AC_OK) << lr.message;
  EXPECT_EQ(lr.doc.name, u8"Dự án cũ");
  EXPECT_FALSE(lr.doc.extra.contains("title"));
  ASSERT_EQ(lr.warnings.size(), 1u);
  EXPECT_EQ(lr.warnings[0]["code"], "migrated");
  EXPECT_EQ(lr.warnings[0]["from"], 0);
  ASSERT_TRUE(fs::exists(dir_ / "project.acproj.v0.bak"));
  EXPECT_EQ(Json::parse(slurp(dir_ / "project.acproj.v0.bak"))["title"], u8"Dự án cũ");
  // No path from v0 -> unreadable.
  EXPECT_EQ(ac::persist::load_project(dir_, {}).code, AC_ERR_CORRUPT_FILE);
}

TEST_F(Store, CommittedV1FixtureLoads) {
  // Work on a copy: loading a v1 file migrates it and writes project.acproj.v1.bak
  // next to it, which must not land in the source tree.
  const fs::path source = fs::path(AC_TEST_FIXTURES_DIR) / "projects" / "v1" / "basic";
  const fs::path fixture = dir_ / "fixture_copy";
  fs::create_directories(fixture);
  fs::copy_file(source / "project.acproj", fixture / "project.acproj");
  const auto lr = ac::persist::load_project(fixture);
  ASSERT_EQ(lr.code, AC_OK) << lr.message;
  ASSERT_EQ(lr.warnings.size(), 1u);
  EXPECT_EQ(lr.warnings[0]["code"], "migrated");
  EXPECT_EQ(lr.warnings[0]["to"], ac::model::kFormatVersion);
  EXPECT_TRUE(fs::exists(fixture / "project.acproj.v1.bak"));
  EXPECT_FALSE(fs::exists(source / "project.acproj.v1.bak"));
  EXPECT_EQ(lr.doc.id, "p_fixture_v1");
  EXPECT_EQ(lr.doc.name, u8"Talkshow mẫu v1");
  EXPECT_EQ(lr.doc.clip_count(), 2u);
  EXPECT_EQ(lr.doc.duration_fl(), 10 * S + 5 * S);  // 10 s at 1x + 10 s at 2x
  EXPECT_EQ(lr.ui.playhead_fl, 5 * S);
  EXPECT_EQ(lr.doc.extra["futureTopLevel"]["keep"], true);
  // Re-serialising keeps the stored relative locator.
  const Json again = Json::parse(ac::persist::serialize_project(lr.doc, lr.ui, fixture));
  EXPECT_EQ(again["media"][0]["locator"]["relative"], "media/stream.mkv");
}

TEST_F(Store, FailedSaveLeavesPreviousFileUntouched) {
  ASSERT_TRUE(ac::persist::save_project(dir_, doc_named("good"), {}).status.ok());
  fs::create_directory(dir_ / "project.acproj.tmp");  // the temp file cannot be written
  const auto sr = ac::persist::save_project(dir_, doc_named("lost"), {});
  EXPECT_FALSE(sr.status.ok());
  EXPECT_EQ(sr.status.code, AC_ERR_IO);
  EXPECT_EQ(Json::parse(slurp(dir_ / "project.acproj"))["name"], "good");
  fs::remove(dir_ / "project.acproj.tmp");
}

TEST_F(Store, RelativeLocatorComputedOnceAgainstProjectFolder) {
  ac::model::Document d = doc_named("media");
  ac::model::MediaRef m;
  m.id = "m_1";
  m.locator = Json{{"relative", nullptr}, {"absolute", ac::persist::to_u8(root_ / "media" / fs::u8path(u8"clip một.mp4"))},
                   {"platformRef", nullptr}};
  m.duration_fl = 10 * S;
  d.media.push_back(std::make_shared<const ac::model::MediaRef>(m));
  const Json j = Json::parse(ac::persist::serialize_project(d, {}, dir_));
  EXPECT_EQ(j["media"][0]["locator"]["relative"], u8"../media/clip một.mp4");
}

TEST_F(Store, SummaryIsWrittenAndDerivedWhenMissing) {
  ASSERT_TRUE(ac::persist::save_project(dir_, doc_named(u8"Tóm tắt"), {}).status.ok());
  Json s;
  std::string msg;
  ASSERT_EQ(ac::persist::read_summary(dir_, &s, &msg), AC_OK) << msg;
  EXPECT_EQ(s["name"], u8"Tóm tắt");
  EXPECT_EQ(s["aspect"], "9:16");
  EXPECT_TRUE(s["modifiedAt"].is_string());
  EXPECT_FALSE(s.contains("derived"));
  fs::remove(dir_ / "summary.json");
  ASSERT_EQ(ac::persist::read_summary(dir_, &s, &msg), AC_OK) << msg;
  EXPECT_EQ(s["name"], u8"Tóm tắt");
  EXPECT_EQ(s["derived"], true);
}

TEST(FileLockTest, SecondAcquireIsLockedUntilReleased) {
  const fs::path root = unique_root();
  fs::create_directories(root);
  {
    ac::persist::FileLock a, b;
    ASSERT_TRUE(a.acquire(root / ".lock", "a").ok());
    const auto st = b.acquire(root / ".lock", "b");
    EXPECT_EQ(st.code, AC_ERR_PROJECT_LOCKED) << st.message;
    a.release();
    EXPECT_TRUE(b.acquire(root / ".lock", "b").ok());
  }
  std::error_code ec;
  fs::remove_all(root, ec);
}

// ---------------------------------------------------------------------------
// C API level
// ---------------------------------------------------------------------------
class PersistApi : public ::testing::Test {
 protected:
  void SetUp() override {
    root_ = unique_root();
    app_ = (root_ / "app").u8string();
    ac_engine_config c;
    std::memset(&c, 0, sizeof(c));
    c.struct_size = sizeof(c);
    c.app_data_dir = app_.c_str();
    c.cache_dir = app_.c_str();
    c.temp_dir = app_.c_str();
    c.max_worker_threads = 1;
    ASSERT_EQ(ac_engine_create(&c, &engine_), AC_OK) << ac_last_error_message();
    dir_ = (root_ / fs::u8path(u8"Dự án 1")).u8string();
  }
  void TearDown() override {
    if (project_ != nullptr) ac_project_close(project_);
    ac_engine_destroy(engine_);
    std::error_code ec;
    fs::remove_all(root_, ec);
  }

  void create(const std::string& dir, ac_project** out, const char* name = "Talkshow") {
    const std::string init = Json{{"name", name}, {"aspect", "9:16"}, {"fps", {{"num", 30}, {"den", 1}}}}.dump();
    ASSERT_EQ(ac_project_create(engine_, dir.c_str(), init.c_str(), out), AC_OK) << ac_last_error_message();
  }

  Json exec(const Json& cmd, ac_result expected = AC_OK, ac_project* p = nullptr) {
    char* out = nullptr;
    const ac_result rc = ac_project_execute(p ? p : project_, cmd.dump().c_str(), &out);
    EXPECT_EQ(rc, expected) << cmd.dump() << " -> " << ac_last_error_message();
    Json j = out ? Json::parse(out) : Json();
    ac_string_free(out);
    return j;
  }

  Json get(const char* query, ac_project* p = nullptr) {
    char* out = nullptr;
    EXPECT_EQ(ac_project_get_json(p ? p : project_, query, &out), AC_OK) << ac_last_error_message();
    Json j = out ? Json::parse(out) : Json();
    ac_string_free(out);
    return j;
  }

  struct Ev {
    int32_t type;
    ac_result error;
    int64_t value;
    std::string object_id;
    Json json;
    Clock::time_point at;
  };
  // Collects events until `type` arrives (returns true) or the timeout expires.
  bool wait_for(int32_t type, std::chrono::milliseconds timeout, std::vector<Ev>* seen = nullptr,
                int count = 1) {
    const auto end = Clock::now() + timeout;
    int got = 0;
    while (Clock::now() < end) {
      ac_event ev;
      while (ac_engine_poll_event(engine_, &ev) == 1) {
        Ev e{ev.type, ev.error, ev.value_i64, ev.object_id ? ev.object_id : "",
             ev.json ? Json::parse(ev.json) : Json(), Clock::now()};
        ac_event_dispose(&ev);
        if (seen) seen->push_back(e);
        if (e.type == type && ++got >= count) return true;
      }
      std::this_thread::sleep_for(std::chrono::milliseconds(5));
    }
    return false;
  }
  void drain() {
    ac_event ev;
    while (ac_engine_poll_event(engine_, &ev) == 1) ac_event_dispose(&ev);
  }

  Json add_media(const std::string& locator, int64_t dur, const std::string& fp, ac_project* p = nullptr) {
    return exec({{"cmd", "media.add"}, {"locator", locator}, {"probe", probe(fp, dur)}}, AC_OK, p);
  }

  fs::path root_;
  std::string app_, dir_;
  ac_engine* engine_ = nullptr;
  ac_project* project_ = nullptr;
};

TEST_F(PersistApi, CreateWritesProjectFolderImmediately) {
  create(dir_, &project_);
  const fs::path d = fs::u8path(dir_);
  EXPECT_TRUE(fs::exists(d / "project.acproj"));
  EXPECT_TRUE(fs::exists(d / "summary.json"));
  EXPECT_TRUE(fs::exists(d / ".lock"));
  char* s = nullptr;
  ASSERT_EQ(ac_project_read_summary(engine_, dir_.c_str(), &s), AC_OK) << ac_last_error_message();
  const Json summary = Json::parse(s);
  ac_string_free(s);
  EXPECT_EQ(summary["name"], "Talkshow");
  EXPECT_EQ(summary["clipCount"], 0);
}

TEST_F(PersistApi, CreatorIdIsStoredAndSummarised) {
  const std::string init = R"({"name":"PewPew 07-12","creatorId":"cr_pewpew"})";
  ASSERT_EQ(ac_project_create(engine_, dir_.c_str(), init.c_str(), &project_), AC_OK) << ac_last_error_message();
  EXPECT_EQ(get("summary")["creatorId"], "cr_pewpew");
  char* s = nullptr;
  ASSERT_EQ(ac_project_read_summary(engine_, dir_.c_str(), &s), AC_OK);
  EXPECT_EQ(Json::parse(s)["creatorId"], "cr_pewpew");
  ac_string_free(s);
  exec({{"cmd", "project.set_creator"}, {"creatorId", "cr_mixi"}});
  EXPECT_EQ(get("summary")["creatorId"], "cr_mixi");
  ASSERT_EQ(ac_project_undo(project_), AC_OK);  // a normal undoable edit
  EXPECT_EQ(get("summary")["creatorId"], "cr_pewpew");
  exec({{"cmd", "project.set_creator"}, {"creatorId", nullptr}});
  EXPECT_TRUE(get("summary")["creatorId"].is_null());
  exec({{"cmd", "project.set_creator"}, {"creatorId", 5}}, AC_ERR_INVALID_ARGUMENT);
  ASSERT_EQ(ac_project_close(project_), AC_OK);
  project_ = nullptr;
  ASSERT_EQ(ac_project_open(engine_, dir_.c_str(), &project_, nullptr), AC_OK);
  EXPECT_TRUE(get("summary")["creatorId"].is_null());
  EXPECT_FALSE(get("project").contains("creatorId"));
}

TEST_F(PersistApi, CloseSavesAndOpenRestoresEverything) {
  create(dir_, &project_);
  ASSERT_EQ(ac_project_set_autosave_delay(project_, 5000), AC_OK);
  const Json m = add_media("D:/Videos/stream.mkv", 60 * S, "xxh3:1");
  exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}});
  exec({{"cmd", "clip.split"}, {"atFl", 20 * S}});
  exec({{"cmd", "project.set_ui_state"}, {"playheadFl", 7 * S}, {"zoom", 4.0}});
  const Json before = get("project");
  ASSERT_EQ(ac_project_close(project_), AC_OK) << ac_last_error_message();  // saves pending changes
  project_ = nullptr;

  char* warnings = nullptr;
  ASSERT_EQ(ac_project_open(engine_, dir_.c_str(), &project_, &warnings), AC_OK) << ac_last_error_message();
  EXPECT_EQ(Json::parse(warnings), Json::array());
  ac_string_free(warnings);
  Json after = get("project");
  EXPECT_EQ(after["tracks"], before["tracks"]);
  EXPECT_EQ(after["media"][0]["id"], before["media"][0]["id"]);
  EXPECT_EQ(after["ui"]["playheadFl"], 7 * S);
  EXPECT_EQ(after["ui"]["timelineZoom"], 4.0);
  EXPECT_EQ(after["revision"], 0);  // history is not saved (Q-F001-1)
  char* hist = nullptr;
  ASSERT_EQ(ac_project_get_history(project_, &hist), AC_OK);
  EXPECT_FALSE(Json::parse(hist)["canUndo"].get<bool>());
  ac_string_free(hist);
}

TEST_F(PersistApi, SecondOpenIsLockedAndDeleteRefused) {
  create(dir_, &project_);
  ac_project* other = reinterpret_cast<ac_project*>(0x1);
  EXPECT_EQ(ac_project_open(engine_, dir_.c_str(), &other, nullptr), AC_ERR_PROJECT_LOCKED);
  EXPECT_EQ(other, nullptr);
  EXPECT_EQ(ac_project_delete(engine_, dir_.c_str(), 0), AC_ERR_PROJECT_LOCKED);
  EXPECT_TRUE(fs::exists(fs::u8path(dir_) / "project.acproj"));
  ASSERT_EQ(ac_project_close(project_), AC_OK);
  project_ = nullptr;
  // Lock released on close: open works again.
  ASSERT_EQ(ac_project_open(engine_, dir_.c_str(), &project_, nullptr), AC_OK) << ac_last_error_message();
}

TEST_F(PersistApi, AutosaveAfterDebounceWithoutClose) {
  create(dir_, &project_);
  ASSERT_EQ(ac_project_set_autosave_delay(project_, 200), AC_OK);
  drain();
  const auto t0 = Clock::now();
  const Json m = add_media("D:/a.mp4", 30 * S, "f1");
  const std::string clip = exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}})["clipId"];
  std::vector<Ev> seen;
  ASSERT_TRUE(wait_for(AC_EVENT_PROJECT_SAVED, std::chrono::seconds(5), &seen));
  const auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(seen.back().at - t0).count();
  EXPECT_EQ(seen.back().value, 2);  // revision saved
  EXPECT_LE(ms, 1000);
  std::printf("[ perf ] autosave landed %lld ms after the edit (debounce 200 ms)\n", static_cast<long long>(ms));
  // "Kill": read the folder as a fresh process would, while the project is still open.
  const auto lr = ac::persist::load_project(fs::u8path(dir_));
  ASSERT_EQ(lr.code, AC_OK) << lr.message;
  int ti = 0, ii = 0;
  EXPECT_TRUE(lr.doc.find_clip(clip, &ti, &ii));
}

TEST_F(PersistApi, AutosaveInsideTransactionWritesTheStateBeforeIt) {
  create(dir_, &project_);
  ASSERT_EQ(ac_project_set_autosave_delay(project_, 100), AC_OK);
  const Json m = add_media("D:/a.mp4", 30 * S, "f1");
  const std::string clip = exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}})["clipId"];
  ASSERT_TRUE(wait_for(AC_EVENT_PROJECT_SAVED, std::chrono::seconds(5)));
  drain();
  const fs::path file = fs::u8path(dir_) / "project.acproj";
  auto saved_volume = [&] {
    const Json j = Json::parse(slurp(file));
    return j["tracks"][0]["items"][0]["audio"]["volume"].get<double>();
  };
  ASSERT_EQ(ac_project_begin_transaction(project_, "drag", 1), AC_OK);
  exec({{"cmd", "clip.set_volume"}, {"clipIds", {clip}}, {"volume", 0.5}});
  exec({{"cmd", "project.set_ui_state"}, {"playheadFl", 3 * S}});  // UI change: forces a save mid-gesture
  std::vector<Ev> seen;
  ASSERT_TRUE(wait_for(AC_EVENT_PROJECT_SAVED, std::chrono::seconds(5), &seen));
  EXPECT_EQ(seen.back().value, 2);              // revision at the start of the transaction
  EXPECT_DOUBLE_EQ(saved_volume(), 1.0);        // not the half-done gesture
  ASSERT_EQ(ac_project_save_now(project_), AC_OK);  // explicit save in a transaction: same rule
  EXPECT_DOUBLE_EQ(saved_volume(), 1.0);
  ASSERT_EQ(ac_project_commit_transaction(project_), AC_OK);
  seen.clear();
  ASSERT_TRUE(wait_for(AC_EVENT_PROJECT_SAVED, std::chrono::seconds(5), &seen));
  EXPECT_DOUBLE_EQ(saved_volume(), 0.5);
  EXPECT_EQ(seen.back().value, ac_project_get_revision(project_));
}

TEST_F(PersistApi, ContinuousEditingStillSavesWithinFiveSeconds) {
  create(dir_, &project_);
  ASSERT_EQ(ac_project_set_autosave_delay(project_, 5000), AC_OK);  // worst case debounce
  const Json m = add_media("D:/a.mp4", 600 * S, "f1");
  const std::string clip = exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}})["clipId"];
  drain();
  // Edit every 150 ms: the debounce alone would never fire; the 5 s cap must.
  const auto t0 = Clock::now();
  std::vector<Ev> seen;
  bool saved = false;
  int edits = 0;
  while (!saved && Clock::now() - t0 < std::chrono::milliseconds(6500)) {
    exec({{"cmd", "clip.set_volume"}, {"clipIds", {clip}}, {"volume", (edits++ % 4) / 2.0}});
    saved = wait_for(AC_EVENT_PROJECT_SAVED, std::chrono::milliseconds(150), &seen);
  }
  ASSERT_TRUE(saved);
  const auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(seen.back().at - t0).count();
  // Save starts at 4.5 s; the event is observed after the write and our 150 ms polling.
  EXPECT_LE(ms, 5000);
  EXPECT_GE(ms, 4400);
  std::printf("[ perf ] continuous editing: first autosave after %lld ms (%d edits)\n", static_cast<long long>(ms),
              edits);
}

TEST_F(PersistApi, SaveNowIsNoOpWhenClean) {
  create(dir_, &project_);
  drain();
  ASSERT_EQ(ac_project_save_now(project_), AC_OK);
  EXPECT_FALSE(wait_for(AC_EVENT_PROJECT_SAVED, std::chrono::milliseconds(50)));
  exec({{"cmd", "project.set_name"}, {"name", u8"  Tên mới  "}});
  ASSERT_EQ(ac_project_save_now(project_), AC_OK);
  EXPECT_TRUE(wait_for(AC_EVENT_PROJECT_SAVED, std::chrono::milliseconds(500)));
  EXPECT_EQ(Json::parse(slurp(fs::u8path(dir_) / "project.acproj"))["name"], u8"Tên mới");  // trimmed (F-001 m5)
  EXPECT_EQ(ac_project_set_autosave_delay(project_, -1), AC_ERR_INVALID_ARGUMENT);
}

TEST_F(PersistApi, OpenRecoversFromDamagedMainFile) {
  create(dir_, &project_);
  exec({{"cmd", "project.set_name"}, {"name", "Good"}});
  ASSERT_EQ(ac_project_save_now(project_), AC_OK);
  exec({{"cmd", "project.set_name"}, {"name", "Newest"}});
  ASSERT_EQ(ac_project_close(project_), AC_OK);
  project_ = nullptr;
  const fs::path d = fs::u8path(dir_);
  spit(d / "project.acproj", "{\"format\":\"autocut.project\",\"id\":");  // torn
  char* w = nullptr;
  ASSERT_EQ(ac_project_open(engine_, dir_.c_str(), &project_, &w), AC_OK) << ac_last_error_message();
  const Json warnings = Json::parse(w);
  ac_string_free(w);
  ASSERT_EQ(warnings.size(), 1u);
  EXPECT_EQ(warnings[0]["code"], "recovered_from_backup");
  EXPECT_EQ(get("summary")["name"], "Good");
  EXPECT_TRUE(fs::exists(d / "project.acproj.corrupt"));
  // The recovered state is written back (autosave) and the good backup survives.
  ASSERT_EQ(ac_project_save_now(project_), AC_OK);
  EXPECT_EQ(Json::parse(slurp(d / "project.acproj"))["name"], "Good");
  EXPECT_EQ(Json::parse(slurp(d / "project.acproj.prev"))["name"], "Good");
}

TEST_F(PersistApi, OpenErrors) {
  ac_project* p = nullptr;
  EXPECT_EQ(ac_project_open(engine_, (root_ / "missing").u8string().c_str(), &p, nullptr), AC_ERR_NOT_FOUND);
  create(dir_, &project_);
  ASSERT_EQ(ac_project_close(project_), AC_OK);
  project_ = nullptr;
  Json j = Json::parse(slurp(fs::u8path(dir_) / "project.acproj"));
  j["minReaderVersion"] = 3;
  spit(fs::u8path(dir_) / "project.acproj", j.dump());
  EXPECT_EQ(ac_project_open(engine_, dir_.c_str(), &p, nullptr), AC_ERR_VERSION_TOO_NEW);
  EXPECT_EQ(std::string(ac_last_error_message()).rfind("version_too_new:", 0), 0u);
  EXPECT_EQ(p, nullptr);
  // The lock taken during the failed open was released.
  ac::persist::FileLock probe_lock;
  EXPECT_TRUE(probe_lock.acquire(fs::u8path(dir_) / ".lock", "x").ok());
}

TEST_F(PersistApi, DuplicateUsesLastSavedStateWithNewIdentity) {
  create(dir_, &project_);
  const Json m = add_media("D:/a.mp4", 30 * S, "f1");
  exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}});
  ASSERT_EQ(ac_project_save_now(project_), AC_OK);
  exec({{"cmd", "clip.split"}, {"atFl", 10 * S}});  // unsaved: not part of the copy
  fs::create_directory(fs::u8path(dir_) / "thumbnails");
  spit(fs::u8path(dir_) / "thumbnails" / "thumbnails.json", "{}");
  spit(fs::u8path(dir_) / "thumbnails" / "img_1.png", "picture");
  const std::string copy_dir = (root_ / fs::u8path(u8"Bản sao")).u8string();
  EXPECT_EQ(ac_project_duplicate(engine_, dir_.c_str(), copy_dir.c_str(), "   "), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_project_duplicate(engine_, dir_.c_str(), dir_.c_str(), "x"), AC_ERR_INVALID_ARGUMENT);
  ASSERT_EQ(ac_project_duplicate(engine_, dir_.c_str(), copy_dir.c_str(), u8"Talkshow (bản sao)"), AC_OK)
      << ac_last_error_message();
  ac_project* copy = nullptr;
  ASSERT_EQ(ac_project_open(engine_, copy_dir.c_str(), &copy, nullptr), AC_OK) << ac_last_error_message();
  const Json cs = get("summary", copy);
  EXPECT_EQ(cs["name"], u8"Talkshow (bản sao)");
  EXPECT_NE(cs["id"], get("summary")["id"]);
  EXPECT_EQ(cs["clipCount"], 1);  // last saved state
  EXPECT_EQ(slurp(fs::u8path(copy_dir) / "thumbnails" / "img_1.png"), "picture");
  EXPECT_TRUE(fs::exists(fs::u8path(copy_dir) / "thumbnails" / "thumbnails.json"));
  exec({{"cmd", "project.set_name"}, {"name", "Changed copy"}}, AC_OK, copy);
  EXPECT_EQ(get("summary")["name"], "Talkshow");  // independent
  ASSERT_EQ(ac_project_close(copy), AC_OK);
}

TEST_F(PersistApi, DeleteOnlyRemovesClosedProjectFolders) {
  const fs::path stranger = root_ / "not a project";
  fs::create_directories(stranger);
  spit(stranger / "keep.txt", "x");
  EXPECT_EQ(ac_project_delete(engine_, stranger.u8string().c_str(), 0), AC_ERR_NOT_FOUND);
  EXPECT_TRUE(fs::exists(stranger / "keep.txt"));
  create(dir_, &project_);
  ASSERT_EQ(ac_project_close(project_), AC_OK);
  project_ = nullptr;
  ASSERT_EQ(ac_project_delete(engine_, dir_.c_str(), 1), AC_OK) << ac_last_error_message();
  EXPECT_FALSE(fs::exists(fs::u8path(dir_)));
}

TEST_F(PersistApi, MediaStatusAndRelink) {
  const fs::path media_dir = root_ / fs::u8path(u8"Video gốc");
  fs::create_directories(media_dir);
  const fs::path present = media_dir / "present.mp4";
  spit(present, "data");
  create(dir_, &project_);
  drain();
  const std::string online_id = add_media(present.u8string(), 30 * S, "fa")["mediaId"];
  const std::string missing_id =
      add_media((media_dir / "missing.mp4").u8string(), 30 * S, "fb")["mediaId"];
  const std::string clip = exec({{"cmd", "clip.insert"}, {"mediaId", missing_id}})["clipId"];
  std::vector<Ev> seen;
  ASSERT_TRUE(wait_for(AC_EVENT_MEDIA_STATUS, std::chrono::seconds(2), &seen, 2));
  std::map<std::string, std::string> status;
  for (const auto& e : seen)
    if (e.type == AC_EVENT_MEDIA_STATUS) status[e.json["mediaId"]] = e.json["status"];
  EXPECT_EQ(status[online_id], "online");
  EXPECT_EQ(status[missing_id], "offline");
  const Json media = get("media");
  EXPECT_EQ(media[1]["status"], "offline");
  EXPECT_EQ(get(("object:" + online_id).c_str())["status"], "online");

  // Relink to a file 2 s shorter: refused without force (F-001 m6) ...
  const fs::path replacement = media_dir / fs::u8path(u8"bản mới.mp4");
  spit(replacement, "data");
  const Json relink = {{"cmd", "media.relink"},
                       {"mediaId", missing_id},
                       {"locator", replacement.u8string()},
                       {"probe", probe("fc", 28 * S)}};
  exec(relink, AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(std::string(ac_last_error_message()).rfind("duration_mismatch:", 0), 0u);
  // ... accepted with force: the clip is cut back and flagged for review.
  Json forced = relink;
  forced["force"] = true;
  const Json r = exec(forced);
  ASSERT_EQ(r["truncatedClips"].size(), 1u);
  EXPECT_EQ(r["truncatedClips"][0], clip);
  const Json c = get(("object:" + clip).c_str());
  EXPECT_EQ(c["srcOutFl"], 28 * S);
  EXPECT_EQ(c["needsReview"], true);
  seen.clear();
  ASSERT_TRUE(wait_for(AC_EVENT_MEDIA_STATUS, std::chrono::seconds(2), &seen));
  EXPECT_EQ(seen.back().json["mediaId"], missing_id);
  EXPECT_EQ(seen.back().json["status"], "online");
  // Within 0.1 s no force is needed.
  exec({{"cmd", "media.relink"},
        {"mediaId", online_id},
        {"locator", present.u8string()},
        {"probe", probe("fa", 30 * S + S / 20)}});
}

TEST_F(PersistApi, MovedFolderResolvesMediaThroughRelativeLocator) {
  // Project and media live side by side; the whole tree is moved.
  const fs::path tree = root_ / "tree";
  const fs::path proj = tree / "proj";
  fs::create_directories(tree / "media");
  spit(tree / "media" / "a.mp4", "data");
  ac_project* p = nullptr;
  create(proj.u8string(), &p);
  const std::string id = add_media((tree / "media" / "a.mp4").u8string(), 10 * S, "fa", p)["mediaId"];
  ASSERT_EQ(ac_project_close(p), AC_OK);
  const fs::path moved = root_ / "moved";
  fs::rename(tree, moved);
  drain();  // events of the first session
  ASSERT_EQ(ac_project_open(engine_, (moved / "proj").u8string().c_str(), &project_, nullptr), AC_OK);
  std::vector<Ev> seen;
  ASSERT_TRUE(wait_for(AC_EVENT_MEDIA_STATUS, std::chrono::seconds(2), &seen));
  EXPECT_EQ(seen.back().json["status"], "online");
  EXPECT_EQ(fs::u8path(seen.back().json["resolvedPath"].get<std::string>()), (moved / "media" / "a.mp4").lexically_normal());
  EXPECT_EQ(get("media")[0]["locator"]["relative"], "../media/a.mp4");
}

TEST_F(PersistApi, SaveAndOpenTimingFor200Clips) {
  create(dir_, &project_);
  const Json m = add_media("D:/long.mp4", 4000 * S, "f");
  Json many = Json::array();
  for (int i = 0; i < 200; ++i)
    many.push_back(Json{{"mediaId", m["mediaId"]}, {"srcInFl", i * 10 * S}, {"srcOutFl", i * 10 * S + 5 * S}});
  exec({{"cmd", "clip.insert_many"}, {"items", many}});
  ASSERT_EQ(get("summary")["clipCount"], 200);
  const auto t0 = Clock::now();
  ASSERT_EQ(ac_project_save_now(project_), AC_OK);
  const double save_ms = std::chrono::duration<double, std::milli>(Clock::now() - t0).count();
  ASSERT_EQ(ac_project_close(project_), AC_OK);
  project_ = nullptr;
  const auto t1 = Clock::now();
  ASSERT_EQ(ac_project_open(engine_, dir_.c_str(), &project_, nullptr), AC_OK);
  const double open_ms = std::chrono::duration<double, std::milli>(Clock::now() - t1).count();
  const auto bytes = fs::file_size(fs::u8path(dir_) / "project.acproj");
  std::printf("[ perf ] 200-clip project: save_now %.1f ms, open %.1f ms, file %llu bytes\n", save_ms, open_ms,
              static_cast<unsigned long long>(bytes));
  EXPECT_EQ(get("summary")["clipCount"], 200);
}

}  // namespace
