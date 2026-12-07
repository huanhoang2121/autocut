// C API for project editing (as used through dart:ffi).
#include <gtest/gtest.h>

#include <cstring>
#include <filesystem>
#include <random>
#include <string>

#include <nlohmann/json.hpp>

#include "autocut_engine.h"

namespace fs = std::filesystem;
using Json = nlohmann::json;

namespace {

constexpr int64_t S = AC_FLICKS_PER_SECOND;

class ProjectApi : public ::testing::Test {
 protected:
  void SetUp() override {
    std::random_device rd;
    root_ = fs::temp_directory_path() / fs::u8path("autocut_proj_test_" + std::to_string(rd()));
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

  void create(const char* init = R"({"name":"Talkshow 01-12","aspect":"9:16","fps":{"num":30,"den":1}})") {
    ASSERT_EQ(ac_project_create(engine_, dir_.c_str(), init, &project_), AC_OK) << ac_last_error_message();
  }

  Json exec(const Json& cmd, ac_result expected = AC_OK) {
    char* out = nullptr;
    const ac_result rc = ac_project_execute(project_, cmd.dump().c_str(), &out);
    EXPECT_EQ(rc, expected) << cmd.dump() << " -> " << ac_last_error_message();
    Json j = out ? Json::parse(out) : Json();
    ac_string_free(out);
    return j;
  }

  Json get(const char* query) {
    char* out = nullptr;
    EXPECT_EQ(ac_project_get_json(project_, query, &out), AC_OK) << ac_last_error_message();
    Json j = out ? Json::parse(out) : Json();
    ac_string_free(out);
    return j;
  }

  std::vector<Json> drain_changes() {
    std::vector<Json> out;
    ac_event ev;
    while (ac_engine_poll_event(engine_, &ev) == 1) {
      if (ev.type == AC_EVENT_PROJECT_CHANGED) {
        Json j = Json::parse(ev.json);
        j["_rev"] = ev.value_i64;
        j["_project"] = ev.object_id;
        out.push_back(j);
      }
      ac_event_dispose(&ev);
    }
    return out;
  }

  fs::path root_;
  std::string app_, dir_;
  ac_engine* engine_ = nullptr;
  ac_project* project_ = nullptr;
};

}  // namespace

TEST_F(ProjectApi, CreateValidatesInputAndDirectory) {
  ac_project* p = reinterpret_cast<ac_project*>(0x1);
  EXPECT_EQ(ac_project_create(engine_, dir_.c_str(), R"({"aspect":"9:16"})", &p), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(p, nullptr);
  EXPECT_EQ(std::string(ac_last_error_message()).rfind("invalid_name:", 0), 0u) << ac_last_error_message();
  EXPECT_EQ(ac_project_create(engine_, dir_.c_str(), "{oops", &p), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_project_create(engine_, dir_.c_str(), R"({"name":"x","aspect":"3:2"})", &p),
            AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_project_create(nullptr, dir_.c_str(), "{}", &p), AC_ERR_INVALID_ARGUMENT);
  create();
  EXPECT_TRUE(fs::is_directory(fs::u8path(dir_)));
  ac_project* second = nullptr;
  EXPECT_EQ(ac_project_create(engine_, dir_.c_str(), R"({"name":"x"})", &second), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(std::string(ac_last_error_message()).rfind("project_dir_exists:", 0), 0u);
}

TEST_F(ProjectApi, EditUndoRedoThroughCApi) {
  create();
  const Json summary = get("summary");
  EXPECT_EQ(summary["name"], "Talkshow 01-12");
  EXPECT_EQ(summary["aspect"], "9:16");
  EXPECT_EQ(ac_project_get_revision(project_), 0);

  const Json m = exec({{"cmd", "media.add"},
                       {"locator", "D:/Videos/stream.mkv"},
                       {"probe", {{"fingerprint", "xxh3:1"}, {"durationFl", 60 * S}, {"video", Json::object()},
                                  {"audio", Json::object()}}}});
  ASSERT_TRUE(m["ok"].get<bool>());
  const Json ins = exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}});
  const std::string clip = ins["clipId"];
  EXPECT_EQ(ins["revision"], 2);
  EXPECT_EQ(ac_project_get_revision(project_), 2);

  // Events: one PROJECT_CHANGED per change, tagged with the project id.
  const auto changes = drain_changes();
  ASSERT_EQ(changes.size(), 2u);
  EXPECT_EQ(changes[1]["_rev"], 2);
  EXPECT_EQ(changes[1]["_project"], summary["id"]);
  EXPECT_NE(std::find(changes[1]["changed"].begin(), changes[1]["changed"].end(), clip),
            changes[1]["changed"].end());

  const Json split = exec({{"cmd", "clip.split"}, {"atFl", 20 * S}});
  EXPECT_EQ(split["created"].size(), 1u);
  EXPECT_EQ(get("track:t_main")["items"].size(), 2u);

  ASSERT_EQ(ac_project_undo(project_), AC_OK);
  EXPECT_EQ(get("track:t_main")["items"].size(), 1u);
  ASSERT_EQ(ac_project_redo(project_), AC_OK);
  EXPECT_EQ(get("track:t_main")["items"].size(), 2u);

  char* hist = nullptr;
  ASSERT_EQ(ac_project_get_history(project_, &hist), AC_OK);
  const Json h = Json::parse(hist);
  ac_string_free(hist);
  EXPECT_TRUE(h["canUndo"].get<bool>());
  EXPECT_EQ(h["undoLabel"], "clip.split");

  const Json obj = get(("object:" + clip).c_str());
  EXPECT_EQ(obj["durationFl"], 20 * S);
}

TEST_F(ProjectApi, ErrorsCarryMachineReadableReason) {
  create();
  char* out = reinterpret_cast<char*>(0x1);
  EXPECT_EQ(ac_project_execute(project_, R"({"cmd":"clip.trim","clipId":"c_x","edge":"end","deltaFl":1})", &out),
            AC_ERR_NOT_FOUND);
  EXPECT_EQ(out, nullptr);
  EXPECT_EQ(std::string(ac_last_error_message()).rfind("clip_not_found:", 0), 0u);
  EXPECT_EQ(ac_project_execute(project_, "[1,2", nullptr), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(std::string(ac_last_error_message()).rfind("bad_json:", 0), 0u);
  EXPECT_EQ(ac_project_execute(project_, nullptr, nullptr), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_project_undo(project_), AC_ERR_INVALID_STATE);
  EXPECT_EQ(ac_project_commit_transaction(project_), AC_ERR_INVALID_STATE);
  char* j = nullptr;
  EXPECT_EQ(ac_project_get_json(project_, "object:nope", &j), AC_ERR_NOT_FOUND);
  EXPECT_EQ(j, nullptr);
}

TEST_F(ProjectApi, TransactionsThroughCApi) {
  create();
  const Json m = exec({{"cmd", "media.add"},
                       {"locator", "D:/a.mp4"},
                       {"probe", {{"fingerprint", "f"}, {"durationFl", 10 * S}, {"video", Json::object()},
                                  {"audio", Json::object()}}}});
  const std::string clip = exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}})["clipId"];
  ASSERT_EQ(ac_project_begin_transaction(project_, u8"Kéo âm lượng", 1), AC_OK);
  for (int v = 100; v >= 40; v -= 10) exec({{"cmd", "clip.set_volume"}, {"clipIds", {clip}}, {"volume", v / 100.0}});
  ASSERT_EQ(ac_project_commit_transaction(project_), AC_OK);
  ASSERT_EQ(ac_project_undo(project_), AC_OK);
  EXPECT_DOUBLE_EQ(get(("object:" + clip).c_str())["audio"]["volume"].get<double>(), 1.0);
  ASSERT_EQ(ac_project_undo(project_), AC_OK);  // the insert
  EXPECT_TRUE(get("track:t_main")["items"].empty());
}

TEST_F(ProjectApi, InvalidHandlesAndCloseLifecycle) {
  auto* bogus = reinterpret_cast<ac_project*>(&root_);
  EXPECT_EQ(ac_project_undo(bogus), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_project_get_revision(bogus), -1);
  EXPECT_EQ(ac_project_close(nullptr), AC_ERR_INVALID_ARGUMENT);
  create();
  ac_project* p = project_;
  EXPECT_EQ(ac_project_close(p), AC_OK);
  project_ = nullptr;
  EXPECT_EQ(ac_project_undo(p), AC_ERR_INVALID_ARGUMENT);  // stale handle rejected
  EXPECT_EQ(ac_project_close(p), AC_ERR_INVALID_ARGUMENT);
}

TEST_F(ProjectApi, EngineDestroyClosesOpenProjects) {
  create();
  project_ = nullptr;  // leaked on purpose: engine destroy must free it (checked by ASan/leak tools)
  SUCCEED();
}
