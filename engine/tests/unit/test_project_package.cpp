// Project packages (F-073): export, inspect, import, the media store and what
// is left behind after failures (docs/03-architecture/m3-project-package.md).
#include <gtest/gtest.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <functional>
#include <map>
#include <random>
#include <string>
#include <thread>
#include <vector>

#include <nlohmann/json.hpp>

#include "autocut_engine.h"
#include "media/probe.h"
#include "package/byte_io.h"
#include "package/hash.h"
#include "package/media_store.h"
#include "package/package_reader.h"
#include "package/package_writer.h"
#include "package/project_package.h"
#include "persist/project_store.h"

#if defined(_WIN32)
#include <windows.h>
#include <psapi.h>
#else
#include <sys/wait.h>
#endif
#if defined(__APPLE__)
#include <mach-o/dyld.h>
#endif
#if defined(_WIN32) && defined(AC_HAVE_FFMPEG)
#include "audio/audio_reader.h"
#include "media/decoder.h"
#include "partial_test_util.h"
#endif

using namespace std::chrono_literals;
namespace fs = std::filesystem;
namespace pkg = ac::package;
using Json = nlohmann::json;

namespace {

constexpr int64_t S = AC_FLICKS_PER_SECOND;

std::string u8s(const fs::path& p) { return p.u8string(); }

std::string slurp(const fs::path& p) {
  std::ifstream f(p, std::ios::binary);
  return {std::istreambuf_iterator<char>(f), std::istreambuf_iterator<char>()};
}
void spit(const fs::path& p, const std::string& data) {
  fs::create_directories(p.parent_path());
  std::ofstream(p, std::ios::binary) << data;
}
std::string noise(size_t n, uint32_t seed) {
  std::mt19937 rng(seed);
  std::string s(n, '\0');
  for (char& c : s) c = static_cast<char>(rng());
  return s;
}

// Every file below `dir` with its content.
std::map<std::string, std::string> snapshot(const fs::path& dir) {
  std::map<std::string, std::string> out;
  if (!fs::exists(dir)) return out;
  for (const auto& e : fs::recursive_directory_iterator(dir))
    if (e.is_regular_file()) out[u8s(e.path().lexically_relative(dir))] = slurp(e.path());
  return out;
}
size_t entries_in(const fs::path& dir) {
  std::error_code ec;
  size_t n = 0;
  for (fs::directory_iterator it(dir, ec), end; !ec && it != end; it.increment(ec)) ++n;
  return n;
}

struct Done {
  int32_t type = 0;
  ac_result code = AC_OK;
  Json json;
  std::vector<Json> progress;
  bool ok() const { return type == AC_EVENT_TASK_COMPLETED; }
};

// One machine: an engine with its own app data.
class Machine {
 public:
  explicit Machine(const fs::path& root) : root_(root) { start(); }
  ~Machine() { stop(); }
  void start() {
    const std::string app = u8s(app_data()), other = u8s(root_ / "cache");
    ac_engine_config c;
    std::memset(&c, 0, sizeof(c));
    c.struct_size = sizeof(c);
    c.app_data_dir = app.c_str();
    c.cache_dir = other.c_str();
    c.temp_dir = other.c_str();
    c.max_worker_threads = 2;
    ASSERT_EQ(ac_engine_create(&c, &engine), AC_OK) << ac_last_error_message();
  }
  void stop() {
    if (engine != nullptr) ac_engine_destroy(engine);
    engine = nullptr;
  }
  fs::path app_data() const { return root_ / "app"; }
  fs::path projects() const { return app_data() / "projects"; }
  fs::path store() const { return app_data() / "media-store"; }
  fs::path staging() const { return app_data() / "staging"; }

  Done wait(ac_task_id task) {
    Done d;
    const auto deadline = std::chrono::steady_clock::now() + 300s;
    while (std::chrono::steady_clock::now() < deadline) {
      ac_event ev;
      if (ac_engine_poll_event(engine, &ev) != 1) {
        std::this_thread::sleep_for(1ms);
        continue;
      }
      const bool mine = ev.task_id == task;
      const int32_t type = ev.type;
      const Json j = ev.json != nullptr ? Json::parse(ev.json, nullptr, false) : Json();
      const ac_result code = ev.error;
      ac_event_dispose(&ev);
      if (!mine) continue;
      if (type == AC_EVENT_TASK_PROGRESS) d.progress.push_back(j);
      if (type == AC_EVENT_TASK_COMPLETED || type == AC_EVENT_TASK_FAILED || type == AC_EVENT_TASK_CANCELLED) {
        d.type = type;
        d.code = code;
        d.json = j;
        return d;
      }
    }
    ADD_FAILURE() << "task timeout";
    return d;
  }
  Done estimate(const fs::path& project, const Json& options = Json::object()) {
    ac_task_id t = 0;
    EXPECT_EQ(ac_package_export_estimate_start(engine, u8s(project).c_str(), options.dump().c_str(), &t), AC_OK)
        << ac_last_error_message();
    return wait(t);
  }
  Done pack(const fs::path& project, const fs::path& out, const Json& options = Json::object()) {
    ac_task_id t = 0;
    EXPECT_EQ(ac_package_export_start(engine, u8s(project).c_str(), options.dump().c_str(), u8s(out).c_str(), &t), AC_OK)
        << ac_last_error_message();
    return wait(t);
  }
  Json with_dir(Json options) {
    if (!options.contains("projectsDir")) options["projectsDir"] = u8s(projects());
    if (!options.contains("reserveBytes")) options["reserveBytes"] = 0;
    return options;
  }
  Done inspect(const fs::path& file, const Json& options = Json::object()) {
    ac_task_id t = 0;
    EXPECT_EQ(ac_package_inspect_start(engine, u8s(file).c_str(), with_dir(options).dump().c_str(), &t), AC_OK)
        << ac_last_error_message();
    return wait(t);
  }
  Done unpack(const fs::path& file, const Json& options = Json::object()) {
    ac_task_id t = 0;
    EXPECT_EQ(ac_package_import_start(engine, u8s(file).c_str(), with_dir(options).dump().c_str(), &t), AC_OK)
        << ac_last_error_message();
    return wait(t);
  }
  Json owned(const fs::path& project) {
    char* out = nullptr;
    EXPECT_EQ(ac_project_query_owned_media(engine, u8s(project).c_str(), &out), AC_OK) << ac_last_error_message();
    const Json j = out != nullptr ? Json::parse(out) : Json();
    ac_string_free(out);
    return j;
  }
  // Nothing of an import or export is left.
  void expect_untouched() {
    EXPECT_EQ(entries_in(projects()), 0u);
    EXPECT_EQ(entries_in(store()), 0u);
    EXPECT_EQ(entries_in(staging()), 0u);
  }

  ac_engine* engine = nullptr;

 private:
  fs::path root_;
};

class ProjectPackage : public ::testing::Test {
 protected:
  void SetUp() override {
    root_ = fs::temp_directory_path() / fs::u8path(u8"autocut_gói_" + std::to_string(std::random_device{}()));
    fs::create_directories(root_);
    a_ = std::make_unique<Machine>(root_ / "a");
    b_ = std::make_unique<Machine>(root_ / "b");
    out_ = root_ / "out";
    fs::create_directories(out_);
  }
  void TearDown() override {
    pkg::set_checkpoint_for_test(nullptr);
    pkg::set_write_limit_for_test(-1);
    a_.reset();
    b_.reset();
    std::error_code ec;
    fs::remove_all(root_, ec);
    EXPECT_FALSE(fs::exists(root_)) << "a file is still open";
  }

  static Json run(ac_project* p, const Json& cmd) {
    char* out = nullptr;
    EXPECT_EQ(ac_project_execute(p, cmd.dump().c_str(), &out), AC_OK) << cmd.dump() << ac_last_error_message();
    Json j = out != nullptr ? Json::parse(out) : Json();
    ac_string_free(out);
    return j;
  }
  static std::string add_media(ac_project* p, const fs::path& file, bool video = true) {
    static int n = 0;  // the same fingerprint would be the same media item
    Json probe{{"fingerprint", "xxh3:" + std::to_string(++n)}, {"durationFl", 60 * S}, {"audio", Json::object()}};
    if (video) probe["video"] = Json::object();
    probe["locator"] = u8s(file);
    return run(p, {{"cmd", "media.add"}, {"locator", u8s(file)}, {"probe", probe}})["mediaId"];
  }

  // Music with points made by scene and by hand, and scenes set by hand (F-071).
  // The videos are muted: nothing has to be listened to.
  static void add_volume_points(Machine& m, ac_project* p, const std::string& music) {
    Json clips = Json::array();
    const Json doc = view(p, "project");
    for (const Json& t : doc["tracks"])
      for (const Json& c : t["items"])
        if (c["type"] == "video") clips.push_back(c["id"]);
    run(p, {{"cmd", "clip.set_muted"}, {"clipIds", clips}, {"muted", true}});
    run(p, {{"cmd", "scene.set_kind"}, {"startFl", S}, {"endFl", 2 * S}, {"kind", "speech"}});
    ac_task_id t = 0;
    ASSERT_EQ(ac_music_scene_analyze_start(p, R"({"mode":"scenes"})", &t), AC_OK) << ac_last_error_message();
    const Done d = m.wait(t);
    ASSERT_TRUE(d.ok()) << d.json.dump();
    Json apply = d.json;
    apply["cmd"] = "music.auto_volume.apply";
    apply["mode"] = "scenes";
    apply["clipIds"] = {music};
    EXPECT_GE(run(p, apply)["points"], 2);
    run(p, {{"cmd", "clip.volume_kf.add"}, {"clipId", music}, {"timelineFl", 2 * S + S / 2}, {"gain", 1.3}, {"curve", "linear"}});
    const Json v = view(p, "music_volume")["clips"];
    ASSERT_EQ(v.size(), 1u);
    EXPECT_EQ(v[0]["stale"], false);
    EXPECT_EQ(v[0]["userPoints"], 1);
  }
  static Json view(ac_project* p, const char* query) {
    char* out = nullptr;
    EXPECT_EQ(ac_project_get_json(p, query, &out), AC_OK) << ac_last_error_message();
    const Json j = out != nullptr ? Json::parse(out) : Json();
    ac_string_free(out);
    return j;
  }

  // Two videos of the same name in different folders, a voice recording in the
  // project folder, an unused picture, the first video twice, and fields and
  // sections this version does not know.
  fs::path make_project(Machine& m, const std::string& name = u8"Talkshow tập 1 🎬") {
    const fs::path dir = m.projects() / "p_source";
    first_ = root_ / fs::u8path(u8"quay/máy A/Cảnh 1 🎥.mp4");
    second_ = root_ / fs::u8path(u8"quay/máy B/Cảnh 1 🎥.mp4");
    spit(first_, noise(300000, 1));
    spit(second_, noise(200000, 2));
    spit(root_ / "quay" / "logo.png", noise(5000, 3));
    ac_project* p = nullptr;
    EXPECT_EQ(ac_project_create(m.engine, u8s(dir).c_str(), Json{{"name", name}, {"aspect", "9:16"}}.dump().c_str(), &p),
              AC_OK)
        << ac_last_error_message();
    spit(dir / "recordings" / "r_0011223344556677.wav", noise(40000, 4));
    ids_ = {add_media(p, first_), add_media(p, second_), add_media(p, dir / "recordings" / "r_0011223344556677.wav", false),
            add_media(p, root_ / "quay" / "logo.png"), add_media(p, first_)};
    for (const size_t i : {0, 1, 0, 4}) run(p, {{"cmd", "clip.insert"}, {"mediaId", ids_[i]}});
    EXPECT_EQ(ac_project_save_now(p), AC_OK);
    EXPECT_EQ(ac_project_close(p), AC_OK);
    Json j = stored(dir);
    j["fromTheFuture"] = {{"list", {1, 2, {{"deep", u8"đậm"}}}}};
    j["media"][0]["futureTag"] = "x";
    j["tracks"][0]["items"][0]["futureClip"] = {{"on", true}};
    j["media"][2]["voice"] = {{"takes", 3}};
    spit(dir / "project.acproj", j.dump(1));
    spit(dir / "thumbnail.jpg", noise(3000, 5));
    fs::create_directory(dir / "thumbnails");
    spit(dir / "thumbnails" / "thumbnails.json", R"({"formatVersion":1})");
    spit(dir / "thumbnails" / "img_a1.png", noise(5000, 6));
    spit(dir / "thumbnails" / "notes.txt", "stays at home");
    return dir;
  }
  static Json stored(const fs::path& dir) { return Json::parse(slurp(dir / "project.acproj")); }

  fs::path packed(const Json& options = Json::object()) {
    source_ = make_project(*a_);
    const Done d = a_->pack(source_, out_ / "x.acpkg", options);
    EXPECT_TRUE(d.ok()) << d.json.dump();
    return out_ / "x.acpkg";
  }

  // The package with other content: `edit` changes the project, `header` and
  // `manifest` the documents around it.
  using Edit = std::function<void(Json&)>;
  fs::path rewrite(const fs::path& from, const Edit& project, const Edit& header = {}, const Edit& manifest = {}) {
    std::unique_ptr<pkg::FileSource> src;
    EXPECT_TRUE(pkg::FileSource::open(from, &src).ok());
    pkg::PackageReader r(*src);
    EXPECT_TRUE(r.open().ok());
    const fs::path to = out_ / ("edited" + std::to_string(++edits_) + ".acpkg");
    std::unique_ptr<pkg::PackageFile> f;
    EXPECT_TRUE(pkg::PackageFile::create(to, {}, &f).ok());
    Json h = r.header(), m = r.manifest();
    if (header) header(h);
    if (manifest) manifest(m);
    EXPECT_TRUE(f->writer().begin(h).ok());
    for (const auto& e : r.entries()) {
      if (e.name == pkg::kMagicEntry || e.name == pkg::kHeaderEntry || e.name == pkg::kManifestEntry) continue;
      std::string data;
      EXPECT_TRUE(r.read_small(e.name, 1 << 28, &data).ok());
      if (e.name == "project/project.acproj" && project) {
        Json j = Json::parse(data);
        project(j);
        data = j.is_string() ? j.get<std::string>() : j.dump();
      }
      pkg::EntryOptions o;
      o.role = e.role;
      EXPECT_TRUE(f->writer().add_bytes(e.name, data, o).ok());
    }
    m.erase("entries");
    EXPECT_TRUE(f->writer().finish(m).ok());
    f->seal();  // complains about versions it cannot read
    EXPECT_TRUE(f->publish(to).ok());
    return to;
  }
  // Flips one byte in the middle of an entry.
  static void damage(const fs::path& file, const std::string& entry) {
    uint64_t at = 0;
    {
      std::unique_ptr<pkg::FileSource> src;
      ASSERT_TRUE(pkg::FileSource::open(file, &src).ok());
      pkg::PackageReader r(*src);
      ASSERT_TRUE(r.open().ok());
      const auto* e = r.find(entry);
      ASSERT_NE(e, nullptr) << entry;
      at = e->data_offset + e->size / 2;
    }
    std::fstream f(file, std::ios::in | std::ios::out | std::ios::binary);
    f.seekg(static_cast<std::streamoff>(at));
    const char c = static_cast<char>(f.get());
    f.seekp(static_cast<std::streamoff>(at));
    f.put(static_cast<char>(c ^ 0x55));
  }
  std::string entry_of(size_t media) const { return "media/" + ids_[media] + "/source.mp4"; }

  fs::path root_, out_, source_, first_, second_;
  std::vector<std::string> ids_;
  std::unique_ptr<Machine> a_, b_;
  int edits_ = 0;
};

pkg::TaskControl no_control() { return {}; }

}  // namespace

// --- round trip -------------------------------------------------------------------
TEST_F(ProjectPackage, RoundTripKeepsEverything) {
  const fs::path src = make_project(*a_);
  const auto before = snapshot(root_ / "a" / "app" / "projects");
  const auto media_before = snapshot(root_ / "quay");

  const Done e = a_->estimate(src, {{"destination", u8s(out_)}});
  ASSERT_TRUE(e.ok()) << e.json.dump();
  EXPECT_EQ(e.json["project"]["mediaCount"], 5);
  EXPECT_EQ(e.json["project"]["clipCount"], 4);
  EXPECT_EQ(e.json["project"]["mediaBytes"], 545000);  // the first video counts once
  EXPECT_TRUE(e.json["project"]["missingMedia"].empty());
  EXPECT_EQ(e.json["kinds"].contains("used_ranges"), ac::media::ffmpeg_available());
  EXPECT_TRUE(e.json["destination"]["fits"]["full"].get<bool>());
  EXPECT_GT(e.json["destination"]["freeBytes"].get<int64_t>(), 0);

  const std::string file_name = e.json["defaultFileName"];
  EXPECT_NE(file_name.find(u8"Talkshow tập 1 🎬_20"), std::string::npos) << file_name;
  const Done x = a_->pack(src, out_ / fs::u8path(file_name));
  ASSERT_TRUE(x.ok()) << x.json.dump();
  EXPECT_EQ(x.json["verified"], "structure");
  EXPECT_EQ(x.json["bytes"], fs::file_size(out_ / fs::u8path(file_name)));
  EXPECT_LE(x.json["bytes"].get<int64_t>(), e.json["kinds"]["full"]["bytes"].get<int64_t>());
  EXPECT_GT(x.json["bytes"].get<int64_t>() * 1.1, e.json["kinds"]["full"]["bytes"].get<double>());
  EXPECT_EQ(entries_in(out_), 1u);
  EXPECT_TRUE(snapshot(root_ / "a" / "app" / "projects") == before);
  EXPECT_TRUE(snapshot(root_ / "quay") == media_before);
  // Nothing about this computer in the package.
  EXPECT_TRUE(slurp(out_ / fs::u8path(file_name)).find("autocut_g") == std::string::npos);

  const Done i = b_->inspect(out_ / fs::u8path(file_name));
  ASSERT_TRUE(i.ok()) << i.json.dump();
  EXPECT_EQ(i.json["project"]["name"], u8"Talkshow tập 1 🎬");
  EXPECT_EQ(i.json["mediaCount"], 5);
  EXPECT_EQ(i.json["missingMedia"], 0);
  EXPECT_EQ(i.json["dedupBytes"], 0);
  EXPECT_GE(i.json["requiredBytes"].get<int64_t>(), 545000);
  EXPECT_EQ(i.json["integrity"], "structure_ok");
  EXPECT_TRUE(i.json["fits"].get<bool>());
  EXPECT_TRUE(i.json["existingProjects"].empty());

  const Done d = b_->unpack(out_ / fs::u8path(file_name));
  ASSERT_TRUE(d.ok()) << d.json.dump();
  EXPECT_EQ(d.json["state"], "done");
  EXPECT_EQ(d.json["name"], u8"Talkshow tập 1 🎬");
  EXPECT_EQ(d.json["importedBytes"], 545000);
  EXPECT_TRUE(d.json["missingMedia"].empty());
  EXPECT_TRUE(d.json["missingFonts"].empty());
  EXPECT_EQ(entries_in(b_->staging()), 0u);
  EXPECT_EQ(entries_in(b_->store()), 4u);

  const fs::path dir = fs::u8path(d.json["projectDir"].get<std::string>());
  EXPECT_EQ(dir, b_->projects() / d.json["projectId"].get<std::string>());
  EXPECT_TRUE(slurp(dir / "thumbnail.jpg") == slurp(src / "thumbnail.jpg"));
  for (const char* name : {"thumbnails.json", "img_a1.png"})
    EXPECT_TRUE(slurp(dir / "thumbnails" / name) == slurp(src / "thumbnails" / name)) << name;
  EXPECT_FALSE(fs::exists(dir / "thumbnails" / "notes.txt"));

  Json was = stored(src), is = stored(dir);
  EXPECT_NE(is["id"], was["id"]);
  EXPECT_EQ(is["id"], d.json["projectId"]);
  EXPECT_EQ(is["lineageId"], was["id"]);
  EXPECT_EQ(is["importedFrom"]["kind"], "full");
  // Every media file has its content, whatever its path was.
  const std::vector<fs::path> files = {first_, second_, src / "recordings" / "r_0011223344556677.wav",
                                       root_ / "quay" / "logo.png", first_};
  for (size_t k = 0; k < files.size(); ++k) {
    const fs::path f = ac::persist::find_media_file(dir, is["media"][k]["locator"]);
    ASSERT_FALSE(f.empty()) << k;
    EXPECT_TRUE(slurp(f) == slurp(files[k])) << k;
    EXPECT_EQ(f.filename(), files[k].filename()) << k;
    EXPECT_TRUE(is["media"][k]["locator"]["relative"].is_string());
    for (Json* j : {&was, &is}) {
      (*j)["media"][k].erase("locator");
      if ((*j)["media"][k].contains("probe")) (*j)["media"][k]["probe"].erase("locator");
    }
  }
  is.erase("id");
  is.erase("lineageId");
  is.erase("importedFrom");
  was.erase("id");
  EXPECT_EQ(is, was);

  // It opens like any other project, and stays complete when it is saved.
  ac_project* p = nullptr;
  char* warnings = nullptr;
  ASSERT_EQ(ac_project_open(b_->engine, u8s(dir).c_str(), &p, &warnings), AC_OK) << ac_last_error_message();
  EXPECT_EQ(Json::parse(warnings), Json::array());
  ac_string_free(warnings);
  run(p, {{"cmd", "project.set_name"}, {"name", "B"}});
  ASSERT_EQ(ac_project_save_now(p), AC_OK);
  ASSERT_EQ(ac_project_close(p), AC_OK);
  const Json saved = stored(dir);
  EXPECT_EQ(saved["name"], "B");
  EXPECT_EQ(saved["fromTheFuture"], is["fromTheFuture"]);
  EXPECT_EQ(saved["media"][0]["futureTag"], "x");
  EXPECT_EQ(saved["importedFrom"]["kind"], "full");
  char* summary = nullptr;
  ASSERT_EQ(ac_project_read_summary(b_->engine, u8s(dir).c_str(), &summary), AC_OK);
  EXPECT_EQ(Json::parse(summary)["importedFrom"]["kind"], "full");
  ac_string_free(summary);
}

TEST_F(ProjectPackage, SecondImportReusesTheStore) {
  const fs::path file = packed();
  const Done one = b_->unpack(file, {{"name", u8"  Bản một  "}});
  ASSERT_TRUE(one.ok()) << one.json.dump();
  EXPECT_EQ(one.json["name"], u8"Bản một");
  const auto store = snapshot(b_->store());

  const Done i = b_->inspect(file);
  EXPECT_EQ(i.json["dedupBytes"], 545000);
  ASSERT_EQ(i.json["existingProjects"].size(), 1u);
  EXPECT_EQ(i.json["existingProjects"][0]["name"], u8"Bản một");

  const Done two = b_->unpack(file);
  ASSERT_TRUE(two.ok()) << two.json.dump();
  EXPECT_EQ(two.json["importedBytes"], 0);
  EXPECT_EQ(two.json["reusedMedia"].size(), 5u);
  EXPECT_NE(two.json["projectId"], one.json["projectId"]);
  EXPECT_TRUE(snapshot(b_->store()) == store);

  // A package made of an import carries on the lineage; a duplicate starts anew.
  const fs::path dir = fs::u8path(two.json["projectDir"].get<std::string>());
  ASSERT_TRUE(b_->pack(dir, out_ / "back.acpkg").ok());
  const Done back = a_->inspect(out_ / "back.acpkg");
  EXPECT_EQ(back.json["project"]["lineageId"], stored(source_)["id"]);
  ASSERT_EQ(back.json["existingProjects"].size(), 1u);
  ASSERT_EQ(ac_project_duplicate(b_->engine, u8s(dir).c_str(), u8s(b_->projects() / "p_dup").c_str(), "dup"), AC_OK);
  EXPECT_FALSE(stored(b_->projects() / "p_dup").contains("lineageId"));
  EXPECT_EQ(b_->inspect(file).json["existingProjects"].size(), 2u);
}

TEST_F(ProjectPackage, PathsOfFontFilesStayAtHome) {
  const fs::path src = make_project(*a_);
  Json j = stored(src);
  const Json font{{"source", "system"}, {"family", "Nowhere Sans"}, {"path", "C:/Users/me/Nowhere.ttf"}};
  j["fromTheFuture"]["text"] = {{"font", font}};
  spit(src / "project.acproj", j.dump());
  ASSERT_TRUE(a_->pack(src, out_ / "x.acpkg").ok());
  EXPECT_TRUE(slurp(out_ / "x.acpkg").find("Nowhere.ttf") == std::string::npos);
  // Nor is one from elsewhere taken over.
  const Done d = b_->unpack(rewrite(out_ / "x.acpkg", [&](Json& p) { p["fromTheFuture"]["text"]["font"] = font; }));
  ASSERT_TRUE(d.ok()) << d.json.dump();
  const Json got = stored(fs::u8path(d.json["projectDir"].get<std::string>()));
  EXPECT_EQ(got["fromTheFuture"]["text"]["font"], (Json{{"source", "system"}, {"family", "Nowhere Sans"}}));
}

TEST_F(ProjectPackage, OrdinaryProjectsAreWrittenAsBefore) {
  const fs::path dir = make_project(*a_);
  const Json j = Json::parse(slurp(dir / "summary.json"));
  EXPECT_FALSE(j.contains("lineageId"));
  EXPECT_FALSE(j.contains("importedFrom"));
  EXPECT_FALSE(stored(dir).contains("lineageId"));
}

// A full package of a project that never changes has the bytes it had in 0.12:
// the second kind (0.13) did not touch the first.
TEST_F(ProjectPackage, FullPackagesAreWrittenAsBefore) {
  const fs::path dir = a_->projects() / "p_fixed";
  fs::create_directories(dir);
  fs::copy_file(fs::u8path(AC_TEST_FIXTURES_DIR) / "projects" / "v1" / "basic" / "project.acproj", dir / "project.acproj");
  Json j = stored(dir);
  uint32_t n = 0;
  for (Json& m : j["media"]) {
    const std::string name = "m" + std::to_string(++n) + ".mp4";
    spit(root_ / name, noise(20000, n));
    m["locator"] = {{"relative", nullptr}, {"absolute", u8s(root_ / name)}, {"platformRef", nullptr}};
    if (m.contains("probe") && m["probe"].contains("locator")) m["probe"]["locator"] = "x";
  }
  spit(dir / "project.acproj", j.dump());
  const Done d = a_->pack(dir, out_ / "x.acpkg", {{"appVersion", "1"}});
  ASSERT_TRUE(d.ok()) << d.json.dump();
  std::unique_ptr<pkg::FileSource> src;
  ASSERT_TRUE(pkg::FileSource::open(out_ / "x.acpkg", &src).ok());
  pkg::PackageReader r(*src);
  ASSERT_TRUE(r.open().ok());
  std::string all;
  for (const auto& e : r.entries()) {
    if (e.name == pkg::kHeaderEntry || e.name == pkg::kManifestEntry) continue;
    std::string data;
    ASSERT_TRUE(r.read_small(e.name, 1 << 20, &data).ok());
    if (e.name == "project/summary.json") {
      Json summary = Json::parse(data);
      summary.erase("modifiedAt");
      data = summary.dump();
    }
    all += e.name + "\n" + data + "\n";
  }
  for (Json doc : {r.header(), r.manifest()}) {
    for (const char* k : {"createdAt", "writer", "entries", "estimate"}) doc.erase(k);  // times, this machine, its paths
    all += doc.dump() + "\n";
  }
  EXPECT_EQ(pkg::xxh3_128_hex(all.data(), all.size()), "c2794cdbe95f05937f475bcf358a8159") << all.substr(0, 3500);
}

// The app: the project is open while it is packed, and goes back into the same list.
TEST_F(ProjectPackage, OpenProjectPackedAndImportedOnOneMachine) {
  const fs::path src = make_project(*a_);
  ac_project* p = nullptr;
  ASSERT_EQ(ac_project_open(a_->engine, u8s(src).c_str(), &p, nullptr), AC_OK) << ac_last_error_message();
  run(p, {{"cmd", "project.set_name"}, {"name", u8"Đang mở"}});
  ASSERT_EQ(ac_project_save_now(p), AC_OK);
  Done d = a_->pack(src, out_ / "goi.acpkg");
  ASSERT_TRUE(d.ok()) << d.json.dump();
  EXPECT_EQ(a_->pack(src, out_ / "goi.acpkg").json["path"], u8s(out_ / "goi (2).acpkg"));
  d = a_->inspect(out_ / "goi.acpkg");
  ASSERT_EQ(d.json["existingProjects"].size(), 1u) << d.json.dump();
  EXPECT_EQ(d.json["existingProjects"][0]["name"], u8"Đang mở");
  d = a_->unpack(out_ / "goi.acpkg");
  ASSERT_TRUE(d.ok()) << d.json.dump();
  ASSERT_EQ(ac_project_close(p), AC_OK);
  fs::remove_all(root_ / "quay");  // the originals are not needed any more
  EXPECT_EQ(a_->owned(fs::u8path(d.json["projectDir"].get<std::string>()))["items"].size(), 4u);
}

TEST_F(ProjectPackage, VolumePointsAreThereAfterReopening) {
  const fs::path dir = make_project(*a_);
  ac_project* p = nullptr;
  ASSERT_EQ(ac_project_open(a_->engine, u8s(dir).c_str(), &p, nullptr), AC_OK) << ac_last_error_message();
  const std::string music = run(p, {{"cmd", "music.add"}, {"mediaIds", {ids_[0]}}, {"atFl", 0}})["clipIds"][0];
  add_volume_points(*a_, p, music);
  if (HasFatalFailure()) return;
  const Json tracks = view(p, "project")["tracks"], volumes = view(p, "music_volume");
  ASSERT_EQ(ac_project_close(p), AC_OK);
  a_->stop();
  a_->start();
  ASSERT_EQ(ac_project_open(a_->engine, u8s(dir).c_str(), &p, nullptr), AC_OK) << ac_last_error_message();
  EXPECT_EQ(view(p, "project")["tracks"], tracks);
  EXPECT_EQ(view(p, "music_volume"), volumes);
  EXPECT_NE(tracks.dump().find("sceneKinds"), std::string::npos);
  EXPECT_NE(tracks.dump().find("volumeKeyframes"), std::string::npos);
  ASSERT_EQ(ac_project_close(p), AC_OK);
}

// --- export: options and failures -----------------------------------------------------
TEST_F(ProjectPackage, ExportArguments) {
  const fs::path src = make_project(*a_);
  ac_task_id t = 0;
  const auto start = [&](const char* options, const fs::path& out) {
    return ac_package_export_start(a_->engine, u8s(src).c_str(), options, u8s(out).c_str(), &t);
  };
  if (!ac::media::ffmpeg_available()) {
    EXPECT_EQ(start(R"({"kind":"used_ranges"})", out_ / "x"), AC_ERR_NOT_IMPLEMENTED);
    EXPECT_NE(std::string(ac_last_error_message()).find("without FFmpeg"), std::string::npos);
  }
  EXPECT_EQ(start(R"({"kind":"other"})", out_ / "x"), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(start("{oops", out_ / "x"), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(start(R"({"verify":1})", out_ / "x"), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_package_export_start(a_->engine, u8s(src).c_str(), nullptr, "fd:3", &t), AC_ERR_NOT_IMPLEMENTED);
  EXPECT_EQ(ac_package_import_start(a_->engine, "x", "{}", &t), AC_ERR_INVALID_ARGUMENT);  // no projectsDir
  EXPECT_EQ(ac_package_inspect_start(a_->engine, "x", nullptr, &t), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_package_inspect_start(nullptr, "x", "{}", &t), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_package_import_finish(a_->engine, "../x", 1, nullptr), AC_ERR_NOT_FOUND);

  // Names: a second one by default, an error when told so.
  ASSERT_TRUE(a_->pack(src, out_ / "x.acpkg").ok());
  EXPECT_EQ(a_->pack(src, out_ / "x.acpkg").json["path"], u8s(out_ / "x (2).acpkg"));
  Done d = a_->pack(src, out_ / "x.acpkg", {{"uniqueName", false}});
  EXPECT_EQ(d.code, AC_ERR_INVALID_ARGUMENT);
  // Never onto a file of the project.
  for (const bool unique : {false, true}) {
    d = a_->pack(src, first_, {{"uniqueName", unique}});
    EXPECT_EQ(d.code, AC_ERR_INVALID_ARGUMENT) << d.json.dump();
  }
  EXPECT_TRUE(slurp(first_) == noise(300000, 1));
  // A .part of somebody else stays.
  spit(out_ / "y.acpkg.part", "mine");
  EXPECT_EQ(a_->pack(src, out_ / "y.acpkg", {{"uniqueName", false}}).code, AC_ERR_BUSY);
  EXPECT_EQ(a_->pack(src, out_ / "y.acpkg").json["path"], u8s(out_ / "y (2).acpkg"));
  EXPECT_TRUE(slurp(out_ / "y.acpkg.part") == "mine");
  EXPECT_EQ(a_->pack(src, root_ / "nowhere" / "x.acpkg").code, AC_ERR_NOT_FOUND);
  EXPECT_EQ(a_->pack(root_ / "nowhere", out_ / "z.acpkg").code, AC_ERR_NOT_FOUND);
}

TEST_F(ProjectPackage, MissingFilesAreListedOrMarked) {
  const fs::path src = make_project(*a_);
  fs::remove(second_);
  fs::remove(root_ / "quay" / "logo.png");  // not used by any clip
  Done d = a_->estimate(src);
  ASSERT_EQ(d.json["project"]["missingMedia"].size(), 1u) << d.json.dump();
  EXPECT_EQ(d.json["project"]["missingMedia"][0],
            (Json{{"mediaId", ids_[1]}, {"name", u8"Cảnh 1 🎥.mp4"}, {"clipCount", 1}}));
  d = a_->pack(src, out_ / "x.acpkg");
  EXPECT_EQ(d.code, AC_ERR_MEDIA_OFFLINE);
  EXPECT_EQ(d.json["missingMedia"].size(), 1u);
  EXPECT_EQ(entries_in(out_), 0u);
  d = a_->pack(src, out_ / "x.acpkg", {{"missingMedia", "mark_missing"}});
  ASSERT_TRUE(d.ok()) << d.json.dump();
  EXPECT_EQ(d.json["missingMedia"], Json::array({ids_[1]}));

  EXPECT_EQ(b_->inspect(out_ / "x.acpkg").json["missingMedia"], 1);
  d = b_->unpack(out_ / "x.acpkg");
  ASSERT_TRUE(d.ok()) << d.json.dump();
  ASSERT_EQ(d.json["missingMedia"].size(), 1u);
  EXPECT_EQ(d.json["missingMedia"][0]["clipCount"], 1);
  EXPECT_EQ(d.json["missingMedia"][0]["name"], u8"Cảnh 1 🎥.mp4");
  const Json j = stored(fs::u8path(d.json["projectDir"].get<std::string>()));
  EXPECT_EQ(j["media"][1]["locator"]["absolute"], u8"Cảnh 1 🎥.mp4");
}

TEST_F(ProjectPackage, SourceChangedWhileCopying) {
  const fs::path src = make_project(*a_);
  pkg::set_checkpoint_for_test([&](const std::string& step, const fs::path& p) {
    if (step == "export.media" && p.filename() == second_.filename() && p != first_)
      std::ofstream(p, std::ios::binary | std::ios::app) << "more";
    return ac::persist::IoStatus{};
  });
  const Done d = a_->pack(src, out_ / "x.acpkg");
  EXPECT_EQ(d.code, AC_ERR_IO);
  EXPECT_EQ(d.json["message"].get<std::string>().rfind("source_changed", 0), 0u) << d.json.dump();
  EXPECT_EQ(entries_in(out_), 0u);
}

TEST_F(ProjectPackage, CancelledExportLeavesNothing) {
  const fs::path src = make_project(*a_);
  for (const char* at : {"export.created", "export.media", "export.finalize"}) {
    std::atomic<bool> stop{false};
    pkg::set_checkpoint_for_test([&](const std::string& step, const fs::path&) {
      if (step == at) stop = true;
      return ac::persist::IoStatus{};
    });
    pkg::ExportOptions o;
    o.app_data = a_->app_data();
    o.output = out_ / "x.acpkg";
    pkg::TaskControl c;
    c.cancelled = [&] { return stop.load(); };
    try {
      pkg::export_package(src, o, c);
      ADD_FAILURE() << at;
    } catch (const pkg::PackageError& e) {
      EXPECT_EQ(e.code(), AC_ERR_CANCELLED) << at << e.what();
    }
    EXPECT_EQ(entries_in(out_), 0u) << at;
  }
  // The note about the .part went with it.
  EXPECT_TRUE(Json::parse(slurp(a_->app_data() / "jobs" / "package-jobs.json"))["parts"].empty());
}

TEST_F(ProjectPackage, CancelThroughTheApi) {
  const fs::path src = make_project(*a_);
  std::atomic<ac_task_id> task{0};
  pkg::set_checkpoint_for_test([&](const std::string& step, const fs::path&) {
    if (step == "export.media") {
      while (task == 0) std::this_thread::sleep_for(1ms);
      ac_task_cancel(a_->engine, task);
    }
    return ac::persist::IoStatus{};
  });
  ac_task_id t = 0;
  ASSERT_EQ(ac_package_export_start(a_->engine, u8s(src).c_str(), nullptr, u8s(out_ / "x.acpkg").c_str(), &t), AC_OK);
  task = t;
  EXPECT_EQ(a_->wait(t).type, AC_EVENT_TASK_CANCELLED);
  EXPECT_EQ(entries_in(out_), 0u);
}

TEST_F(ProjectPackage, ThoroughCheck) {
  const fs::path src = make_project(*a_);
  const Json full{{"verify", "full"}};
  Done d = a_->pack(src, out_ / "ok.acpkg", full);
  ASSERT_TRUE(d.ok()) << d.json.dump();
  EXPECT_EQ(d.json["verified"], "full");

  // Cancelled during the check: the package is good and stays.
  std::atomic<bool> stop{false};
  pkg::set_checkpoint_for_test([&](const std::string& step, const fs::path&) {
    if (step == "export.verify") stop = true;
    return ac::persist::IoStatus{};
  });
  pkg::ExportOptions o;
  o.app_data = a_->app_data();
  o.output = out_ / "skipped.acpkg";
  o.verify_full = true;
  pkg::TaskControl c;
  c.cancelled = [&] { return stop.load(); };
  EXPECT_EQ(pkg::export_package(src, o, c)["verified"], "skipped");
  EXPECT_TRUE(b_->inspect(out_ / "skipped.acpkg").ok());

  // The drive did not keep what was written.
  spit(out_ / "bad_HONG.acpkg", "older");
  pkg::set_checkpoint_for_test([&](const std::string& step, const fs::path& p) {
    if (step == "export.verify") damage(p, entry_of(0));
    return ac::persist::IoStatus{};
  });
  d = a_->pack(src, out_ / "bad.acpkg", full);
  EXPECT_EQ(d.type, AC_EVENT_TASK_FAILED);
  EXPECT_EQ(d.code, AC_ERR_CORRUPT_FILE);
  EXPECT_EQ(d.json["message"].get<std::string>().rfind("verify_mismatch", 0), 0u) << d.json.dump();
  EXPECT_EQ(d.json["path"], u8s(out_ / "bad_HONG (2).acpkg"));
  EXPECT_EQ(d.json["entries"], Json::array({entry_of(0)}));
  EXPECT_FALSE(fs::exists(out_ / "bad.acpkg"));
  EXPECT_TRUE(fs::exists(out_ / "bad_HONG (2).acpkg"));
  EXPECT_TRUE(slurp(out_ / "bad_HONG.acpkg") == "older");
}

TEST_F(ProjectPackage, DiskFull) {
  const fs::path file = packed();
  const auto files = snapshot(out_);
  for (const int64_t room : {0, 5000, 300000, 540000}) {
    pkg::set_write_limit_for_test(room);
    const Done x = a_->pack(source_, out_ / "y.acpkg");
    EXPECT_EQ(x.code, AC_ERR_DISK_FULL) << room << x.json.dump();
    EXPECT_TRUE(x.json.contains("bytesWritten"));
    EXPECT_TRUE(snapshot(out_) == files);
    pkg::set_write_limit_for_test(room);
    const Done i = b_->unpack(file);
    EXPECT_EQ(i.code, AC_ERR_DISK_FULL) << room << i.json.dump();
    b_->expect_untouched();
  }
  pkg::set_write_limit_for_test(-1);
  // Known beforehand.
  const Done i = b_->unpack(file, {{"reserveBytes", int64_t{1} << 60}});
  EXPECT_EQ(i.code, AC_ERR_DISK_FULL);
  EXPECT_TRUE(i.json.contains("requiredBytes"));
  EXPECT_FALSE(b_->inspect(file, {{"reserveBytes", int64_t{1} << 60}}).json["fits"].get<bool>());
  b_->expect_untouched();
  EXPECT_TRUE(b_->unpack(file).ok());
}

// --- damaged packages -------------------------------------------------------------------
TEST_F(ProjectPackage, DamagedMediaAsksFirst) {
  const fs::path file = packed();
  damage(file, entry_of(1));

  Done d = b_->unpack(file, {{"onDamagedMedia", "fail"}});
  EXPECT_EQ(d.code, AC_ERR_CORRUPT_FILE);
  EXPECT_EQ(d.json["damaged"].size(), 1u);
  b_->expect_untouched();

  d = b_->unpack(file);
  ASSERT_TRUE(d.ok()) << d.json.dump();
  ASSERT_EQ(d.json["state"], "awaiting_confirmation");
  EXPECT_EQ(d.json["damaged"][0], (Json{{"mediaId", ids_[1]}, {"name", u8"Cảnh 1 🎥.mp4"}, {"clipCount", 1}}));
  EXPECT_EQ(entries_in(b_->projects()), 0u);
  std::string id = d.json["stagingId"];
  EXPECT_EQ(ac_package_import_finish(b_->engine, id.c_str(), 0, nullptr), AC_OK);
  EXPECT_EQ(ac_package_import_finish(b_->engine, id.c_str(), 1, nullptr), AC_ERR_NOT_FOUND);
  b_->expect_untouched();

  // Asked, package gone meanwhile, accepted; the first try fails half way.
  d = b_->unpack(file);
  id = d.json["stagingId"];
  fs::remove(file);
  pkg::set_checkpoint_for_test([&](const std::string& step, const fs::path&) {
    return step == "import.publish" ? ac::persist::IoStatus{AC_ERR_IO, "io_error: simulated"} : ac::persist::IoStatus{};
  });
  EXPECT_EQ(ac_package_import_finish(b_->engine, id.c_str(), 1, nullptr), AC_ERR_IO);
  EXPECT_EQ(entries_in(b_->projects()), 0u);
  EXPECT_EQ(entries_in(b_->store()), 0u);
  pkg::set_checkpoint_for_test(nullptr);
  char* out = nullptr;
  ASSERT_EQ(ac_package_import_finish(b_->engine, id.c_str(), 1, &out), AC_OK) << ac_last_error_message();
  const Json done = Json::parse(out);
  ac_string_free(out);
  EXPECT_EQ(done["state"], "done");
  ASSERT_EQ(done["missingMedia"].size(), 1u);
  EXPECT_EQ(done["missingMedia"][0]["mediaId"], ids_[1]);
  EXPECT_EQ(entries_in(b_->store()), 3u);
  EXPECT_EQ(entries_in(b_->staging()), 0u);
}

TEST_F(ProjectPackage, WaitingImportEndsWithTheEngine) {
  const fs::path file = packed();
  damage(file, entry_of(0));
  ASSERT_EQ(b_->unpack(file).json["state"], "awaiting_confirmation");
  EXPECT_EQ(entries_in(b_->staging()), 1u);
  b_->stop();
  b_->expect_untouched();
}

TEST_F(ProjectPackage, CutOffPackage) {
  const fs::path file = packed();
  const std::string all = slurp(file);
  uint64_t second_at = 0, project_at = 0;
  {
    std::unique_ptr<pkg::FileSource> src;
    ASSERT_TRUE(pkg::FileSource::open(file, &src).ok());
    pkg::PackageReader r(*src);
    ASSERT_TRUE(r.open().ok());
    second_at = r.find(entry_of(1))->data_offset;
    project_at = r.find("project/project.acproj")->data_offset;
  }
  // Inside the second video: the first one is still there.
  spit(out_ / "cut.acpkg", all.substr(0, second_at + 1000));
  Done d = b_->inspect(out_ / "cut.acpkg");
  ASSERT_TRUE(d.ok()) << d.json.dump();
  EXPECT_EQ(d.json["integrity"], "truncated");
  EXPECT_EQ(d.json["missingMedia"], 3);  // video 2, the recording, the picture
  d = b_->unpack(out_ / "cut.acpkg", {{"onDamagedMedia", "import_rest"}});
  ASSERT_TRUE(d.ok()) << d.json.dump();
  EXPECT_EQ(d.json["missingMedia"].size(), 3u);
  EXPECT_EQ(d.json["importedBytes"], 300000);
  // Only the tables at the end are gone: nothing is missing.
  spit(out_ / "tail.acpkg", all.substr(0, all.size() - 30));
  d = b_->unpack(out_ / "tail.acpkg");
  EXPECT_EQ(d.json["state"], "done") << d.json.dump();
  EXPECT_TRUE(d.json["missingMedia"].empty());
  // Inside the project.
  spit(out_ / "head.acpkg", all.substr(0, project_at + 100));
  for (const Done& x : {b_->inspect(out_ / "head.acpkg"), b_->unpack(out_ / "head.acpkg")}) {
    EXPECT_EQ(x.code, AC_ERR_CORRUPT_FILE);
    EXPECT_EQ(x.json["message"].get<std::string>().rfind("truncated", 0), 0u) << x.json.dump();
  }
}

TEST_F(ProjectPackage, NotAPackageTooNewOrBroken) {
  spit(out_ / "a.acpkg", noise(5000, 9));
  spit(out_ / "b.acpkg", "");
  for (const char* n : {"a.acpkg", "b.acpkg"}) {
    EXPECT_EQ(b_->inspect(out_ / n).code, AC_ERR_UNSUPPORTED_FORMAT);
    EXPECT_EQ(b_->unpack(out_ / n).code, AC_ERR_UNSUPPORTED_FORMAT);
  }
  EXPECT_EQ(b_->unpack(out_ / "none.acpkg").code, AC_ERR_NOT_FOUND);
  const fs::path file = packed();

  const Edit newer = [](Json& h) { h["minReaderVersion"] = 99; };
  const Edit ranges = [](Json& h) { h["kind"] = "used_ranges"; };
  const Edit partial = [](Json& h) { h["partialMedia"] = true; };
  for (const fs::path& p :
       {rewrite(file, {}, newer), rewrite(file, {}, ranges), rewrite(file, {}, {}, partial),
        rewrite(file, [](Json& j) { j["minReaderVersion"] = 99; }),
        rewrite(file, [](Json& j) { j["media"][0]["storage"] = "segments"; })}) {
    const Done d = b_->inspect(p);
    EXPECT_EQ(d.code, AC_ERR_VERSION_TOO_NEW) << d.json.dump();
    EXPECT_TRUE(d.json["writer"].contains("app"));
    EXPECT_EQ(b_->unpack(p).code, AC_ERR_VERSION_TOO_NEW);
  }
  // Features this version does not know are only reported.
  Done d = b_->inspect(rewrite(file, {}, [](Json& h) { h["features"] = {"f099"}; }));
  EXPECT_EQ(d.json["unsupportedFeatures"], Json::array({"f099"}));

  damage(file, "project/project.acproj");
  d = b_->unpack(file);
  EXPECT_EQ(d.code, AC_ERR_CORRUPT_FILE);
  EXPECT_EQ(d.json["message"].get<std::string>().rfind("project_damaged", 0), 0u) << d.json.dump();
  damage(file, pkg::kManifestEntry);
  d = b_->unpack(file);
  EXPECT_EQ(d.code, AC_ERR_CORRUPT_FILE);
  EXPECT_EQ(d.json["message"].get<std::string>().rfind("bad_manifest", 0), 0u) << d.json.dump();
  b_->expect_untouched();
}

TEST_F(ProjectPackage, NothingInAPackageIsTrusted) {
  const fs::path file = packed();
  const std::string secret = u8s(root_ / "quay" / "logo.png");

  // Locators that point outside the package are missing files, not opened ones.
  const std::vector<std::string> bad = {secret,
                                        "pkg:../../../x",
                                        "pkg:project/project.acproj",
                                        "pkg:header.json",
                                        "\\\\server\\share\\x.mp4",
                                        "C:relative",
                                        "/etc/passwd"};
  for (const std::string& locator : bad) {
    const fs::path p = rewrite(file, [&](Json& j) {
      j["media"][0]["locator"] = {{"relative", "../../../quay/logo.png"}, {"absolute", locator}, {"platformRef", locator}};
      j["media"][0]["probe"]["locator"] = secret;
    });
    const Done d = b_->unpack(p, {{"onDamagedMedia", "import_rest"}});
    ASSERT_TRUE(d.ok()) << locator << d.json.dump();
    EXPECT_EQ(d.json["missingMedia"].size(), 1u) << locator;
    const Json m = stored(fs::u8path(d.json["projectDir"].get<std::string>()))["media"][0];
    EXPECT_TRUE(m["locator"]["relative"].is_null());
    EXPECT_TRUE(m["locator"]["platformRef"].is_null());
    const std::string left = m["locator"]["absolute"];
    EXPECT_EQ(left.find_first_of("/\\:"), std::string::npos) << left;
    EXPECT_TRUE(ac::persist::find_media_file(b_->projects(), m["locator"]).empty());
    EXPECT_EQ(m["probe"]["locator"], left);
  }

  // File names that are paths, devices, too long or empty.
  for (const std::string& name : {std::string("../../../../evil.mp4"), std::string("C:\\Windows\\evil.mp4"),
                                  std::string("CON.mp4"), std::string("a:b|c?.mp4"), std::string(5000, 'x') + ".mp4",
                                  std::string(""), std::string("..")}) {
    Machine c(root_ / "c");
    const fs::path p = rewrite(file, [&](Json& j) { j["media"][0]["locator"]["name"] = name; });
    const Done d = c.unpack(p);
    ASSERT_TRUE(d.ok()) << name << d.json.dump();
    EXPECT_TRUE(d.json["missingMedia"].empty());
    const fs::path dir = fs::u8path(d.json["projectDir"].get<std::string>());
    const fs::path f = ac::persist::find_media_file(dir, stored(dir)["media"][0]["locator"]);
    ASSERT_FALSE(f.empty()) << name;
    EXPECT_EQ(f.parent_path().parent_path(), c.store());
    c.stop();
    fs::remove_all(root_ / "c");
  }
  EXPECT_FALSE(fs::exists(root_ / "evil.mp4"));

  // The project itself: values no timeline can have, repeated ids, odd names.
  const std::string deep = std::string(200000, '[') + std::string(200000, ']');
  const std::vector<Edit> broken = {
      [](Json& j) { j["media"][0]["durationFl"] = -5; },
      [](Json& j) { j["media"][0]["durationFl"] = INT64_MAX; },
      [](Json& j) { j["tracks"][0]["items"][0]["srcOutFl"] = INT64_MAX; },
      [](Json& j) { j["tracks"][0]["items"][0]["speed"] = {{"num", 1}, {"den", INT64_MAX}}; },
      [](Json& j) { j["tracks"][0]["items"][0]["speed"] = {{"num", 1}, {"den", 0}}; },
      [](Json& j) { j["media"][1]["id"] = j["media"][0]["id"]; },
      [](Json& j) { j["media"] = 5; },
      [](Json& j) { j["media"][0].erase("id"); },
      [](Json& j) { j["tracks"] = "x"; },
      [](Json& j) { j = Json::array(); },
      [&](Json& j) { j = deep; }};
  const size_t projects = entries_in(b_->projects());
  for (size_t i = 0; i < broken.size(); ++i) {
    const fs::path p = rewrite(file, broken[i]);
    const Done d = b_->unpack(p);
    EXPECT_EQ(d.code, AC_ERR_CORRUPT_FILE) << i << d.json.dump();
    EXPECT_EQ(b_->inspect(p).code, AC_ERR_CORRUPT_FILE) << i;
  }
  EXPECT_EQ(entries_in(b_->projects()), projects);
  EXPECT_EQ(entries_in(b_->staging()), 0u);

  Done d = b_->unpack(rewrite(file, [](Json& j) {
    j["id"] = "../../../escaped";
    j["lineageId"] = "../../x";
    j["name"] = std::string(5000, 'n');
    j["media"][0]["fingerprint"] = 7;
  }));
  if (d.ok()) {
    EXPECT_EQ(fs::u8path(d.json["projectDir"].get<std::string>()).parent_path(), b_->projects());
    EXPECT_EQ(d.json["name"].get<std::string>().size(), 100u);
  } else {
    EXPECT_EQ(d.code, AC_ERR_CORRUPT_FILE);
  }
  EXPECT_FALSE(fs::exists(root_ / "escaped"));
}

// --- import: failures -------------------------------------------------------------------
TEST_F(ProjectPackage, StoppedImportLeavesNothing) {
  const fs::path file = packed();
  for (const char* at : {"import.media", "import.staged", "import.finish", "import.placed", "import.publish"}) {
    for (const bool cancel : {false, true}) {
      std::atomic<ac_task_id> task{0};
      pkg::set_checkpoint_for_test([&](const std::string& step, const fs::path&) {
        if (step != at) return ac::persist::IoStatus{};
        if (!cancel) return ac::persist::IoStatus{AC_ERR_IO, "io_error: simulated"};
        while (task == 0) std::this_thread::sleep_for(1ms);
        ac_task_cancel(b_->engine, task);
        return ac::persist::IoStatus{};
      });
      ac_task_id t = 0;
      ASSERT_EQ(ac_package_import_start(b_->engine, u8s(file).c_str(), b_->with_dir({}).dump().c_str(), &t), AC_OK);
      task = t;
      const Done d = b_->wait(t);
      const bool late = std::string(at) == "import.finish" || std::string(at) == "import.placed" ||
                        std::string(at) == "import.publish";
      if (cancel && late) {  // only renames are left: it is finished instead
        EXPECT_TRUE(d.ok()) << at << d.json.dump();
        ASSERT_EQ(ac_project_delete(b_->engine, d.json["projectDir"].get<std::string>().c_str(), 1), AC_OK)
            << ac_last_error_message();
      } else {
        EXPECT_EQ(d.type, cancel ? AC_EVENT_TASK_CANCELLED : AC_EVENT_TASK_FAILED) << at << d.json.dump();
      }
      b_->expect_untouched();
    }
  }
}

TEST_F(ProjectPackage, MediaChangedInTheStoreIsNotReused) {
  const fs::path file = packed();
  ASSERT_TRUE(b_->unpack(file).ok());
  // Another size: not that file any more. It is left alone.
  const std::string hash = pkg::xxh3_128_hex(noise(300000, 1).data(), 300000);
  fs::path in_store;
  for (const auto& e : fs::directory_iterator(b_->store() / hash)) in_store = e.path();
  spit(in_store, "short");
  const Done d = b_->unpack(file);
  ASSERT_TRUE(d.ok()) << d.json.dump();
  EXPECT_EQ(d.json["importedBytes"], 300000);
  EXPECT_EQ(entries_in(b_->store() / hash), 2u);
  EXPECT_TRUE(slurp(in_store) == "short");
}

// --- deleting projects -------------------------------------------------------------------
TEST_F(ProjectPackage, DeleteKeepsWhatOthersNeed) {
  const fs::path file = packed();
  const fs::path one = fs::u8path(b_->unpack(file).json["projectDir"].get<std::string>());
  const fs::path two = fs::u8path(b_->unpack(file).json["projectDir"].get<std::string>());
  const auto store = snapshot(b_->store());

  Json o = b_->owned(one);
  EXPECT_TRUE(o["complete"].get<bool>());
  EXPECT_TRUE(o["items"].empty());
  ASSERT_EQ(ac_project_delete(b_->engine, u8s(one).c_str(), 1), AC_OK);
  EXPECT_FALSE(fs::exists(one));
  EXPECT_TRUE(snapshot(b_->store()) == store);

  o = b_->owned(two);
  EXPECT_EQ(o["items"].size(), 4u) << o.dump();
  EXPECT_EQ(o["exclusiveBytes"], 545000);
  // A project nobody can read might need any of it.
  spit(b_->projects() / "p_broken" / "project.acproj", "{\"format\":");
  o = b_->owned(two);
  EXPECT_FALSE(o["complete"].get<bool>());
  EXPECT_TRUE(o["items"].empty());
  EXPECT_EQ(o["exclusiveBytes"], 0);
  ASSERT_EQ(ac_project_delete(b_->engine, u8s(two).c_str(), 1), AC_OK);
  EXPECT_FALSE(fs::exists(two));
  EXPECT_TRUE(snapshot(b_->store()) == store);
  EXPECT_TRUE(fs::exists(b_->projects() / "p_broken" / "project.acproj"));

  // With everything readable again the last user takes the media along.
  fs::remove_all(b_->projects() / "p_broken");
  const fs::path three = fs::u8path(b_->unpack(file).json["projectDir"].get<std::string>());
  ASSERT_EQ(ac_project_delete(b_->engine, u8s(three).c_str(), 0), AC_OK);
  EXPECT_EQ(snapshot(b_->store()), store);  // told to leave them
  const fs::path four = fs::u8path(b_->unpack(file).json["projectDir"].get<std::string>());
  ASSERT_EQ(ac_project_delete(b_->engine, u8s(four).c_str(), 1), AC_OK);
  EXPECT_EQ(entries_in(b_->store()), 0u);
  EXPECT_TRUE(slurp(first_) == noise(300000, 1));
}

TEST_F(ProjectPackage, DeleteNeverTouchesOriginals) {
  const fs::path src = make_project(*a_);
  const Json o = a_->owned(src);
  EXPECT_TRUE(o["complete"].get<bool>());
  EXPECT_TRUE(o["items"].empty());
  // A project that claims other files are in the store.
  Json j = stored(src);
  const std::string hash(32, 'a');
  spit(root_ / "elsewhere" / hash / "f.mp4", "x");
  fs::create_directories(a_->store());
  j["media"][0]["locator"] = {{"relative", nullptr}, {"absolute", u8s(root_ / "elsewhere" / hash / "f.mp4")}};
  j["media"][1]["locator"] = {
      {"relative", nullptr},
      {"absolute", u8s(a_->store() / ".." / ".." / ".." / "elsewhere" / hash / "f.mp4")}};
  spit(src / "project.acproj", j.dump());
  ASSERT_EQ(ac_project_delete(a_->engine, u8s(src).c_str(), 1), AC_OK) << ac_last_error_message();
  EXPECT_TRUE(fs::exists(root_ / "elsewhere" / hash / "f.mp4"));
  EXPECT_TRUE(fs::exists(first_) && fs::exists(second_));
}

TEST_F(ProjectPackage, LinkedFoldersInTheStoreAreNotFollowed) {
  const fs::path file = packed();
  const fs::path dir = fs::u8path(b_->unpack(file).json["projectDir"].get<std::string>());
  const std::string hash = pkg::xxh3_128_hex(noise(300000, 1).data(), 300000);
  const fs::path real = root_ / "real";
  fs::rename(b_->store() / hash, real);
#if defined(_WIN32)
  const std::wstring cmd = L"cmd /c mklink /J \"" + (b_->store() / hash).wstring() + L"\" \"" + real.wstring() + L"\" >nul";
  if (_wsystem(cmd.c_str()) != 0) GTEST_SKIP() << "no junctions here";
#else
  fs::create_directory_symlink(real, b_->store() / hash);
#endif
  EXPECT_TRUE(pkg::is_link(b_->store() / hash));
  ASSERT_EQ(ac_project_delete(b_->engine, u8s(dir).c_str(), 1), AC_OK);
  EXPECT_EQ(entries_in(real), 1u);
  // An import must not write through it either.
  const Done d = b_->unpack(file);
  EXPECT_EQ(d.code, AC_ERR_IO) << d.json.dump();
  EXPECT_EQ(entries_in(real), 1u);
  EXPECT_EQ(entries_in(b_->projects()), 0u);
}

TEST_F(ProjectPackage, OpenProjectsKeepWhatUndoNeeds) {
  const fs::path file = packed();
  const fs::path one = fs::u8path(b_->unpack(file).json["projectDir"].get<std::string>());
  const std::string hash = pkg::xxh3_128_hex(noise(300000, 1).data(), 300000);
  fs::path stored_file;
  for (const auto& e : fs::directory_iterator(b_->store() / hash)) stored_file = e.path();
  // Another project used the file; only undo still knows.
  ac_project* p = nullptr;
  ASSERT_EQ(ac_project_create(b_->engine, u8s(b_->projects() / "p_open").c_str(), R"({"name":"o"})", &p), AC_OK);
  add_media(p, stored_file);
  ASSERT_EQ(ac_project_undo(p), AC_OK);
  ASSERT_EQ(ac_project_save_now(p), AC_OK);
  const Json list_i = b_->owned(one)["items"];
  for (const auto& i : list_i) EXPECT_NE(i["bytes"], 300000);
  ASSERT_EQ(ac_project_delete(b_->engine, u8s(one).c_str(), 1), AC_OK);
  EXPECT_TRUE(fs::exists(stored_file));
  EXPECT_EQ(entries_in(b_->store()), 1u);
  ASSERT_EQ(ac_project_close(p), AC_OK);
}

// Imports and deletions of projects that share all their media, at the same time.
TEST_F(ProjectPackage, ImportAndDeleteTogether) {
  const fs::path file = packed();
  pkg::ImportOptions o;
  o.app_data = b_->app_data();
  o.projects_dir = b_->projects();
  o.file = file;
  std::atomic<int> failures{0}, kept{0};
  std::vector<std::thread> threads;
  for (int t = 0; t < 4; ++t)
    threads.emplace_back([&, t] {
      for (int i = 0; i < 12; ++i) {
        try {
          pkg::ImportOptions mine = o;
          mine.project_id = "p_" + std::to_string(t) + "_" + std::to_string(i);
          auto staged = pkg::StagedImport::start(mine, no_control());
          staged->finish();
          staged.reset();
          const fs::path dir = o.projects_dir / mine.project_id;
          const Json j = stored(dir);
          for (const auto& m : j["media"])
            if (ac::persist::find_media_file(dir, m["locator"]).empty()) ++failures;
          if (i == 11 && t == 0) {
            ++kept;
            continue;
          }
          if (ac_project_delete(b_->engine, u8s(dir).c_str(), 1) != AC_OK) ++failures;
        } catch (const std::exception& e) {
          ++failures;
          std::fprintf(stderr, "%s\n", e.what());
        }
      }
    });
  for (auto& t : threads) t.join();
  EXPECT_EQ(failures, 0);
  EXPECT_EQ(kept, 1);
  ASSERT_EQ(entries_in(b_->projects()), 1u);
  EXPECT_EQ(entries_in(b_->store()), 4u);
  EXPECT_EQ(entries_in(b_->staging()), 0u);
  const fs::path last = o.projects_dir / "p_0_11";
  const Json list_m = stored(last)["media"];
  for (const auto& m : list_m) EXPECT_FALSE(ac::persist::find_media_file(last, m["locator"]).empty());
}

// --- after a crash -------------------------------------------------------------------------
// Runs in a process of its own and dies at the given step.
TEST(ProjectPackageCrash, Child) {
  const char* spec = std::getenv("AUTOCUT_TEST_PACKAGE_CRASH");
  if (spec == nullptr) GTEST_SKIP() << "only used by the test below";
  const Json j = Json::parse(slurp(fs::u8path(spec)));
  pkg::set_checkpoint_for_test([at = j["at"].get<std::string>()](const std::string& step, const fs::path&) {
    if (step == at) std::_Exit(77);
    return ac::persist::IoStatus{};
  });
  const fs::path app = fs::u8path(j["app"].get<std::string>());
  if (j["at"].get<std::string>().rfind("export", 0) == 0) {
    pkg::ExportOptions o;
    o.app_data = app;
    o.output = fs::u8path(j["file"].get<std::string>());
    o.verify_full = true;
    pkg::export_package(fs::u8path(j["project"].get<std::string>()), o, no_control());
  } else {
    pkg::ImportOptions o;
    o.app_data = app;
    o.projects_dir = app / "projects";
    o.file = fs::u8path(j["file"].get<std::string>());
    o.project_id = "p_crash";
    pkg::StagedImport::start(o, no_control())->finish();
  }
  std::_Exit(1);  // the step was never reached
}

TEST_F(ProjectPackage, KilledAtAnyStep) {
#if defined(_WIN32)
  wchar_t exe[MAX_PATH];
  ASSERT_NE(GetModuleFileNameW(nullptr, exe, MAX_PATH), 0u);
#elif defined(__linux__)
  const std::string exe = fs::read_symlink("/proc/self/exe").string();
#elif defined(__APPLE__)
  char exe_path[4096];
  uint32_t exe_size = sizeof(exe_path);
  ASSERT_EQ(_NSGetExecutablePath(exe_path, &exe_size), 0);
  const std::string exe = exe_path;
#else
#error "how does this platform name its own program?"
#endif
  const fs::path file = packed();
  const fs::path spec = root_ / "spec.json";
  const auto crash = [&](const std::string& at, const Json& more) {
    Json j{{"at", at}};
    j.update(more);
    spit(spec, j.dump());
#if defined(_WIN32)
    _wputenv_s(L"AUTOCUT_TEST_PACKAGE_CRASH", spec.wstring().c_str());
    // The name has characters outside the console code page, hence the wide calls;
    // the child reads the variable in its own code page, so give it a plain path.
    wchar_t tmp[MAX_PATH];
    GetTempPathW(MAX_PATH, tmp);
    const fs::path plain = fs::path(tmp) / ("autocut_crash_" + std::to_string(GetCurrentProcessId()) + ".json");
    fs::copy_file(spec, plain, fs::copy_options::overwrite_existing);
    _wputenv_s(L"AUTOCUT_TEST_PACKAGE_CRASH", plain.wstring().c_str());
    const std::wstring cmd = L"\"\"" + std::wstring(exe) + L"\" --gtest_filter=ProjectPackageCrash.Child >nul 2>&1\"";
    const int rc = _wsystem(cmd.c_str());
    _wputenv_s(L"AUTOCUT_TEST_PACKAGE_CRASH", L"");
    fs::remove(plain);
#else
    ::setenv("AUTOCUT_TEST_PACKAGE_CRASH", spec.c_str(), 1);
    int rc = std::system(("\"" + exe + "\" --gtest_filter=ProjectPackageCrash.Child >/dev/null 2>&1").c_str());
    rc = WEXITSTATUS(rc);
    ::unsetenv("AUTOCUT_TEST_PACKAGE_CRASH");
#endif
    EXPECT_EQ(rc, 77) << at;
  };
  const auto settle = [](Machine& m) {
    m.start();
    pkg::clean_up(pkg::StorePaths{m.app_data()}, {});  // also done by the engine, in the background
  };

  const auto source = snapshot(source_);
  for (const char* at : {"export.created", "export.media", "export.finalize", "export.verify", "export.publish"}) {
    a_->stop();
    crash(at, {{"app", u8s(a_->app_data())}, {"project", u8s(source_)}, {"file", u8s(out_ / "y.acpkg")}});
    EXPECT_TRUE(fs::exists(out_ / "y.acpkg.part")) << at;
    spit(out_ / "z.acpkg.part", "of somebody else");
    settle(*a_);
    EXPECT_FALSE(fs::exists(out_ / "y.acpkg.part")) << at;
    EXPECT_TRUE(fs::exists(out_ / "z.acpkg.part"));
    EXPECT_FALSE(fs::exists(out_ / "y.acpkg"));
    EXPECT_TRUE(snapshot(source_) == source);
  }

  for (const char* at : {"import.media", "import.staged", "import.finish", "import.placed", "import.publish", "import.done"}) {
    b_->stop();
    fs::remove_all(b_->app_data());
    fs::create_directories(b_->projects());
    crash(at, {{"app", u8s(b_->app_data())}, {"file", u8s(file)}});
    settle(*b_);
    if (std::string(at) != "import.done") {
      b_->expect_untouched();
      continue;
    }
    // The project was there already: it is complete.
    EXPECT_EQ(entries_in(b_->projects()), 1u);
    EXPECT_EQ(entries_in(b_->staging()), 0u);
    const fs::path dir = b_->projects() / "p_crash";
    const Json list_m = stored(dir)["media"];
    for (const auto& m : list_m) EXPECT_FALSE(ac::persist::find_media_file(dir, m["locator"]).empty());
  }
}

// --- pictures ----------------------------------------------------------------------------
#if defined(_WIN32) && defined(AC_HAVE_FFMPEG)
TEST_F(ProjectPackage, SamePicturesAndSoundAfterImport) {
  const fs::path fixture = fs::u8path(AC_TEST_FIXTURES_DIR) / "media" / "h264_aac_320x180_2s.mp4";
  const fs::path src = a_->projects() / "p_film";
  ac_task_id t = 0;
  ASSERT_EQ(ac_media_probe_start(a_->engine, u8s(fixture).c_str(), &t), AC_OK);
  const Json probe = a_->wait(t).json;
  ac_project* p = nullptr;
  ASSERT_EQ(ac_project_create(a_->engine, u8s(src).c_str(), R"({"name":"film","aspect":"16:9"})", &p), AC_OK);
  const Json m = run(p, {{"cmd", "media.add"}, {"locator", u8s(fixture)}, {"probe", probe}});
  run(p, {{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}});
  run(p, {{"cmd", "clip.split"}, {"atFl", S}});
  ASSERT_EQ(ac_project_close(p), AC_OK);
  ASSERT_TRUE(a_->pack(src, out_ / "film.acpkg").ok());
  const Done d = b_->unpack(out_ / "film.acpkg");
  ASSERT_TRUE(d.ok()) << d.json.dump();

  const auto frames = [&](Machine& mach, const fs::path& dir, const char* name) {
    ac_project* q = nullptr;
    EXPECT_EQ(ac_project_open(mach.engine, u8s(dir).c_str(), &q, nullptr), AC_OK);
    ac_task_id task = 0;
    const std::string file = u8s(out_ / name);
    EXPECT_EQ(ac_export_start(q, R"({"shortSide":360,"quality":"low"})", file.c_str(), &task), AC_OK)
        << ac_last_error_message();
    EXPECT_TRUE(mach.wait(task).ok());
    ac_project_close(q);
    std::vector<std::string> hashes;
    std::unique_ptr<ac::media::VideoDecoder> dec;
    std::string msg;
    ac::media::DecoderOptions o;
    o.prefer_hw = false;
    EXPECT_EQ(ac::media::VideoDecoder::open(file, o, &dec, &msg), AC_OK) << msg;
    while (dec && dec->next(&msg) == ac::media::VideoDecoder::Status::Frame) {
      const AVFrame* f = dec->frame();
      std::string all;
      for (int plane = 0; plane < 3 && f->data[plane] != nullptr; ++plane) {
        const int h = plane == 0 ? f->height : f->height / 2, w = f->format == AV_PIX_FMT_NV12 || plane == 0 ? f->width : f->width / 2;
        for (int y = 0; y < h; ++y)
          all.append(reinterpret_cast<const char*>(f->data[plane]) + y * f->linesize[plane], static_cast<size_t>(w));
      }
      hashes.push_back(pkg::xxh3_128_hex(all.data(), all.size()));
    }
    return hashes;
  };
  const auto was = frames(*a_, src, "was.mp4");
  const auto is = frames(*b_, fs::u8path(d.json["projectDir"].get<std::string>()), "is.mp4");
  EXPECT_EQ(was.size(), 60u);
  EXPECT_EQ(was, is);
}

// --- only the parts used --------------------------------------------------------------------

class UsedRanges : public ProjectPackage {
 protected:
  static Json probe_of(Machine& m, const fs::path& file) {
    ac_task_id t = 0;
    EXPECT_EQ(ac_media_probe_start(m.engine, u8s(file).c_str(), &t), AC_OK) << ac_last_error_message();
    const Done d = m.wait(t);
    EXPECT_TRUE(d.ok()) << d.json.dump();
    return d.json;
  }
  static std::string add(Machine& m, ac_project* p, const fs::path& file) {
    return run(p, {{"cmd", "media.add"}, {"locator", u8s(file)}, {"probe", probe_of(m, file)}})["mediaId"];
  }
  static Json insert(ac_project* p, const std::string& media, int64_t a, int64_t b) {
    return run(p, {{"cmd", "clip.insert"}, {"mediaId", media}, {"srcInFl", a}, {"srcOutFl", b}});
  }
  static ac_project* open(Machine& m, const fs::path& dir) {
    ac_project* p = nullptr;
    EXPECT_EQ(ac_project_open(m.engine, u8s(dir).c_str(), &p, nullptr), AC_OK) << ac_last_error_message();
    return p;
  }

  // Three clips of one video on two tracks, looped music from a WAV, a picture,
  // and a video that nothing uses.
  void make() {
    film_ = root_ / fs::u8path(u8"phim dài.mov");
    song_ = root_ / "song.wav";
    const fs::path unused = root_ / "unused.mov", picture = root_ / "logo.png";
    ac::testing::Recipe r;
    ac::testing::synthesize("h264_bframes_2s.mp4", r, film_);
    r.seconds = 10;
    ac::testing::synthesize("hevc_opengop_2s.mp4", r, unused);
    r.seconds = 60;
    r.format = "wav";
    r.video = r.audio = false;
    ac::testing::synthesize("h264_bframes_2s.mp4", r, song_);
    fs::copy_file(fs::u8path(AC_TEST_FIXTURES_DIR) / "media" / "still_64x48.png", picture);
    src_ = a_->projects() / "p_film";
    ac_project* p = nullptr;
    ASSERT_EQ(ac_project_create(a_->engine, u8s(src_).c_str(), R"({"name":"film","aspect":"16:9"})", &p), AC_OK);
    film_id_ = add(*a_, p, film_);
    song_id_ = add(*a_, p, song_);
    add(*a_, p, unused);
    const std::string logo = add(*a_, p, picture);
    insert(p, film_id_, 10 * S, 11 * S + S / 2);
    insert(p, film_id_, 40 * S, 41 * S);
    run(p, {{"cmd", "clip.insert"}, {"mediaId", logo}, {"durationFl", S / 2}});
    run(p, {{"cmd", "overlay.add"}, {"mediaId", film_id_}, {"atFl", 0}, {"durationFl", S}});
    const std::string music = run(p, {{"cmd", "music.add"}, {"mediaIds", {song_id_}}, {"atFl", 0}})["created"][0];
    run(p, {{"cmd", "music.set_loop"}, {"clipId", music}, {"loop", true}});
    ASSERT_EQ(ac_project_close(p), AC_OK);
  }

  // Every picture and all of the sound of the exported video.
  std::vector<std::string> film(Machine& m, const fs::path& dir) {
    ac_project* q = open(m, dir);
    ac_task_id task = 0;
    const std::string file = u8s(out_ / ("film" + std::to_string(++films_) + ".mp4"));
    EXPECT_EQ(ac_export_start(q, R"({"shortSide":360,"quality":"low"})", file.c_str(), &task), AC_OK) << ac_last_error_message();
    const Done d = m.wait(task);
    EXPECT_TRUE(d.ok()) << d.json.dump();
    ac_project_close(q);
    std::vector<std::string> hashes;
    std::unique_ptr<ac::media::VideoDecoder> dec;
    std::string msg;
    ac::media::DecoderOptions o;
    o.prefer_hw = false;
    EXPECT_EQ(ac::media::VideoDecoder::open(file, o, &dec, &msg), AC_OK) << msg;
    while (dec && dec->next(&msg) == ac::media::VideoDecoder::Status::Frame) {
      const AVFrame* f = dec->frame();
      std::string all;
      for (int plane = 0; plane < 3 && f->data[plane] != nullptr; ++plane) {
        const int h = plane == 0 ? f->height : f->height / 2, w = f->format == AV_PIX_FMT_NV12 || plane == 0 ? f->width : f->width / 2;
        for (int y = 0; y < h; ++y)
          all.append(reinterpret_cast<const char*>(f->data[plane]) + y * f->linesize[plane], static_cast<size_t>(w));
      }
      hashes.push_back(pkg::xxh3_128_hex(all.data(), all.size()));
    }
    std::unique_ptr<ac::audio::FfmpegAudioReader> r;
    EXPECT_EQ(ac::audio::FfmpegAudioReader::open(file, &r, &msg), AC_OK) << msg;
    std::vector<float> sound(2 * 48000 * 3);
    EXPECT_TRUE(r && r->read(0, 48000 * 3, sound.data()));
    EXPECT_GT(*std::max_element(sound.begin(), sound.end()), 0.0f);
    hashes.push_back(pkg::xxh3_128_hex(sound.data(), sound.size() * sizeof(float)));
    return hashes;
  }
  static Json media_of(const Json& project, const std::string& id) {
    for (const auto& m : project["media"])
      if (m["id"] == id) return m;
    return {};
  }

  fs::path src_, film_, song_;
  std::string film_id_, song_id_;
  int films_ = 0;
};
const Json kUsed{{"kind", "used_ranges"}};

TEST_F(UsedRanges, RoundTrip) {
  make();
  if (HasFatalFailure()) return;
  const std::string film_was = slurp(film_), project_was = slurp(src_ / "project.acproj");
  const Done e = a_->estimate(src_, {{"destination", u8s(out_)}});
  ASSERT_TRUE(e.ok()) << e.json.dump();
  EXPECT_EQ(e.json["partialMedia"], false);
  const Json kinds = e.json["kinds"];
  EXPECT_LT(kinds["used_ranges"]["bytes"].get<int64_t>(), kinds["full"]["bytes"].get<int64_t>() / 2);
  EXPECT_EQ(kinds["used_ranges"]["wholeMedia"], Json::array());
  EXPECT_EQ(e.json["destination"]["fits"], (Json{{"full", true}, {"used_ranges", true}}));

  const Done d = a_->pack(src_, out_ / "x.acpkg", {{"kind", "used_ranges"}, {"verify", "full"}});
  ASSERT_TRUE(d.ok()) << d.json.dump();
  EXPECT_EQ(d.json["kind"], "used_ranges");
  EXPECT_EQ(d.json["partialMedia"], true);
  const double size = static_cast<double>(fs::file_size(out_ / "x.acpkg"));
  EXPECT_NEAR(size / kinds["used_ranges"]["bytes"].get<double>(), 1.0, 0.02);
  EXPECT_TRUE(slurp(film_) == film_was);
  EXPECT_EQ(slurp(src_ / "project.acproj"), project_was);

  const Done i = b_->inspect(out_ / "x.acpkg");
  ASSERT_TRUE(i.ok()) << i.json.dump();
  EXPECT_EQ(i.json["kind"], "used_ranges");
  EXPECT_EQ(i.json["partialMedia"], true);
  const Done u = b_->unpack(out_ / "x.acpkg");
  ASSERT_TRUE(u.ok()) << u.json.dump();
  EXPECT_EQ(u.json["kind"], "used_ranges");
  EXPECT_EQ(u.json["partialMedia"], true);
  const fs::path dir = fs::u8path(u.json["projectDir"].get<std::string>());
  const Json was = stored(src_), is = stored(dir);
  EXPECT_EQ(is["tracks"], was["tracks"]);
  EXPECT_EQ(was["media"].size(), 4u);
  EXPECT_EQ(is["media"].size(), 3u);  // without the unused one
  const Json m = media_of(is, film_id_);
  ASSERT_TRUE(m.is_object()) << film_id_ << is["media"].dump(1);
  EXPECT_EQ(m["fingerprint"], media_of(was, film_id_)["fingerprint"]);
  EXPECT_EQ(m["durationFl"], media_of(was, film_id_)["durationFl"]);
  Json probe_was = media_of(was, film_id_)["probe"], probe_is = m["probe"];
  EXPECT_NE(probe_is["locator"], probe_was["locator"]);
  probe_was.erase("locator");
  probe_is.erase("locator");
  EXPECT_EQ(probe_is, probe_was);
  EXPECT_EQ(m["partial"]["originalBytes"], fs::file_size(film_));
  EXPECT_EQ(m["partial"]["ranges"], Json::array({{0, 3 * S}, {8 * S, 13 * S + S / 2}, {38 * S, 43 * S}}));
  EXPECT_FALSE(m.contains("storage"));
  EXPECT_EQ(Json::parse(slurp(dir / "summary.json"))["partialMedia"], true);
  // The full files must be gone for this to mean anything.
  fs::rename(film_, root_ / "away.mov");
  fs::rename(song_, root_ / "away.wav");
  const auto copy = film(*b_, dir);
  fs::rename(root_ / "away.mov", film_);
  fs::rename(root_ / "away.wav", song_);
  EXPECT_EQ(copy.size(), 91u);
  EXPECT_EQ(film(*a_, src_), copy);

  // Editing goes on inside of what is there.
  ac_project* p = open(*b_, dir);
  const std::string first = is["tracks"][0]["items"][0]["id"];
  Json r = run(p, {{"cmd", "clip.trim"}, {"clipId", first}, {"edge", "end"}, {"deltaFl", 20 * S}});
  EXPECT_EQ(r["clamped"], "partial_media_range");
  EXPECT_NE(ac_project_execute(p, Json{{"cmd", "clip.insert"}, {"mediaId", film_id_}, {"srcInFl", 20 * S}, {"srcOutFl", 21 * S}}.dump().c_str(), nullptr), AC_OK);
  EXPECT_NE(std::string(ac_last_error_message()).find("partial_media_range"), std::string::npos);
  run(p, {{"cmd", "clip.trim"}, {"clipId", first}, {"edge", "end"}, {"deltaFl", -3 * S}});
  ASSERT_EQ(ac_project_close(p), AC_OK);

  // Packed again: from the bytes that are there.
  const Done e2 = b_->estimate(dir);
  EXPECT_EQ(e2.json["partialMedia"], true);
  EXPECT_FALSE(e2.json["kinds"].contains("full"));
  const Done full = b_->pack(dir, out_ / "no.acpkg");
  EXPECT_EQ(full.code, AC_ERR_INVALID_STATE);
  EXPECT_EQ(full.json["message"].get<std::string>().rfind("partial_media", 0), 0u) << full.json.dump();
  const Done again = b_->pack(dir, out_ / "y.acpkg", kUsed);
  ASSERT_TRUE(again.ok()) << again.json.dump();
  EXPECT_LT(fs::file_size(out_ / "y.acpkg"), fs::file_size(out_ / "x.acpkg"));
  Machine c(root_ / "c");
  const Done v = c.unpack(out_ / "y.acpkg");
  ASSERT_TRUE(v.ok()) << v.json.dump();
  const fs::path third = fs::u8path(v.json["projectDir"].get<std::string>());
  EXPECT_EQ(film(c, third), film(*b_, dir));

  // The original takes the place of the parts.
  p = open(c, third);
  run(p, {{"cmd", "media.relink"}, {"mediaId", film_id_}, {"locator", u8s(film_)}, {"probe", probe_of(c, film_)}});
  r = run(p, {{"cmd", "clip.trim"}, {"clipId", first}, {"edge", "end"}, {"deltaFl", 20 * S}});
  EXPECT_TRUE(r["clamped"].is_null()) << r.dump();
  ASSERT_EQ(ac_project_close(p), AC_OK);
}

// F-071: points and scenes travel with both kinds, and the film stays the same.
TEST_F(UsedRanges, VolumePointsTravelWithThePackage) {
  make();
  if (HasFatalFailure()) return;
  ac_project* p = open(*a_, src_);
  std::string music;
  const Json doc = view(p, "project");
  for (const Json& t : doc["tracks"])
    for (const Json& c : t["items"])
      if (c["type"] == "audio") music = c["id"];
  ASSERT_EQ(ac_project_close(p), AC_OK);
  const std::vector<std::string> plain = film(*a_, src_);
  p = open(*a_, src_);
  add_volume_points(*a_, p, music);
  if (HasFatalFailure()) return;
  const Json volumes = view(p, "music_volume");
  ASSERT_EQ(ac_project_close(p), AC_OK);
  const std::vector<std::string> was = film(*a_, src_);
  EXPECT_NE(was, plain);
  const Json tracks = stored(src_)["tracks"];
  EXPECT_NE(tracks.dump().find("sceneKinds"), std::string::npos);
  for (const char* kind : {"full", "used_ranges"}) {
    const fs::path file = out_ / (std::string(kind) + ".acpkg");
    const Done d = a_->pack(src_, file, {{"kind", kind}});
    ASSERT_TRUE(d.ok()) << kind << d.json.dump();
    EXPECT_EQ(d.json["kind"], kind);
    Machine m(root_ / (std::string("m_") + kind));
    const Done u = m.unpack(file);
    ASSERT_TRUE(u.ok()) << kind << u.json.dump();
    const fs::path dir = fs::u8path(u.json["projectDir"].get<std::string>());
    EXPECT_EQ(stored(dir)["tracks"], tracks) << kind;
    ac_project* q = open(m, dir);
    EXPECT_EQ(view(q, "music_volume"), volumes) << kind;
    ASSERT_EQ(ac_project_close(q), AC_OK);
    EXPECT_EQ(film(m, dir), was) << kind;
  }
}

TEST_F(UsedRanges, WhatStaysWhole) {
  const fs::path src = make_project(*a_);  // noise instead of videos
  const Done e = a_->estimate(src);
  ASSERT_TRUE(e.ok()) << e.json.dump();
  const Json whole = e.json["kinds"]["used_ranges"]["wholeMedia"];
  ASSERT_GE(whole.size(), 2u) << whole.dump();
  for (const auto& m : whole) EXPECT_EQ(m["reason"], "unsupported");
  EXPECT_EQ(whole[0]["name"], u8s(first_.filename()));
  const Done d = a_->pack(src, out_ / "x.acpkg", kUsed);
  ASSERT_TRUE(d.ok()) << d.json.dump();
  EXPECT_EQ(d.json["kind"], "used_ranges");
  EXPECT_EQ(d.json["partialMedia"], false);
  const Done u = b_->unpack(out_ / "x.acpkg");
  ASSERT_TRUE(u.ok()) << u.json.dump();
  EXPECT_EQ(u.json["partialMedia"], false);
  const Json is = stored(fs::u8path(u.json["projectDir"].get<std::string>()));
  EXPECT_EQ(is["fromTheFuture"], stored(src)["fromTheFuture"]);
  for (const auto& m : is["media"]) EXPECT_FALSE(m.contains("partial"));
}

TEST_F(UsedRanges, CancelledAndChanged) {
  make();
  if (HasFatalFailure()) return;
  pkg::ExportOptions o;
  o.kind = pkg::Kind::UsedRanges;
  o.app_data = a_->app_data();
  o.output = out_ / "x.acpkg";
  int steps = 0;
  for (int stop = 0; stop < 200; stop += 7) {
    int left = stop;
    pkg::TaskControl c;
    c.cancelled = [&] { return left-- <= 0; };
    try {
      pkg::export_package(src_, o, c);
      break;
    } catch (const pkg::PackageError& e) {
      EXPECT_EQ(e.code(), AC_ERR_CANCELLED) << e.what();
    }
    EXPECT_EQ(entries_in(out_), 0u);
    ++steps;
  }
  EXPECT_GT(steps, 0);
  for (const auto& f : fs::directory_iterator(out_)) fs::remove(f.path());
  bool once = false;
  pkg::TaskControl c;
  c.progress = [&](const char* phase, uint64_t, uint64_t, const std::string& entry) {
    if (once || std::string(phase) != "copy" || entry.find(film_id_) == std::string::npos) return;
    once = true;
    std::ofstream(film_, std::ios::binary | std::ios::app) << "more";
  };
  try {
    pkg::export_package(src_, o, c);
    ADD_FAILURE() << "not noticed";
  } catch (const pkg::PackageError& e) {
    EXPECT_EQ(std::string(e.what()).rfind("source_changed", 0), 0u) << e.what();
  }
  EXPECT_EQ(entries_in(out_), 0u);
}

TEST_F(UsedRanges, NothingIsTrusted) {
  make();
  if (HasFatalFailure()) return;
  const fs::path file = out_ / "x.acpkg";
  ASSERT_TRUE(a_->pack(src_, file, kUsed).ok());
  const std::string film = film_id_;
  const auto edit_film = [&](const std::function<void(Json&)>& f) {
    return rewrite(file, [&](Json& j) {
      for (Json& m : j["media"])
        if (m["id"] == film) f(m);
    });
  };
  // The project says something else than the file: that media is damaged.
  for (const fs::path& p : {edit_film([](Json& m) { m["partial"]["ranges"][0][1] = 4 * S; }),
                            edit_film([](Json& m) { m["partial"]["originalBytes"] = 5; }),
                            edit_film([](Json& m) { m.erase("partial"); m.erase("storage"); })}) {
    const Done d = b_->unpack(p, {{"onDamagedMedia", "import_rest"}});
    ASSERT_TRUE(d.ok()) << d.json.dump();
    ASSERT_EQ(d.json["missingMedia"].size(), 1u) << d.json.dump();
    EXPECT_EQ(d.json["missingMedia"][0]["mediaId"], film);
    fs::remove_all(fs::u8path(d.json["projectDir"].get<std::string>()));
  }
  // A clip in a gap, ranges that make no sense.
  for (const fs::path& p : {rewrite(file, [](Json& j) {
                              Json& c = j["tracks"][0]["items"][0];
                              const int64_t len = c["srcOutFl"].get<int64_t>() - c["srcInFl"].get<int64_t>();
                              c["srcInFl"] = 20 * S;
                              c["srcOutFl"] = 20 * S + len;
                            }),
                            edit_film([](Json& m) { m["partial"]["ranges"] = Json::array({{5, 1}}); }),
                            edit_film([](Json& m) { m["partial"] = "x"; })}) {
    const Done d = b_->unpack(p);
    EXPECT_EQ(d.code, AC_ERR_CORRUPT_FILE) << d.json.dump();
  }
  EXPECT_EQ(entries_in(b_->projects()), 0u);
  EXPECT_EQ(entries_in(b_->staging()), 0u);
}

// AUTOCUT_USED_BENCH=<a recording>[|<rounds>]: 15 clips spread over it, a sixth of
// its length together (2 minutes each of 3 hours). Both kinds of package.
TEST_F(UsedRanges, BenchLongRecording) {
  const char* spec = std::getenv("AUTOCUT_USED_BENCH");
  if (spec == nullptr) GTEST_SKIP() << "set AUTOCUT_USED_BENCH=<file>[|<rounds>]";
  std::string name = spec;
  int rounds = 1;
  if (const size_t bar = name.find('|'); bar != std::string::npos) {
    rounds = std::atoi(name.c_str() + bar + 1);
    name.resize(bar);
  }
  const fs::path file = fs::u8path(name), src = a_->projects() / "p_long";
  ac_project* p = nullptr;
  ASSERT_EQ(ac_project_create(a_->engine, u8s(src).c_str(), R"({"name":"long"})", &p), AC_OK);
  const Json probe = probe_of(*a_, file);
  const std::string id = run(p, {{"cmd", "media.add"}, {"locator", u8s(file)}, {"probe", probe}})["mediaId"];
  const int64_t d = probe["durationFl"].get<int64_t>();
  for (int i = 0; i < 15; ++i) insert(p, id, d / 15 * i + d / 60, d / 15 * i + d / 60 + d / 90);
  ASSERT_EQ(ac_project_close(p), AC_OK);
  const auto timed = [&](const char* what, const fs::path& reads, const std::function<void()>& f) {
    pkg::drop_file_cache(reads);
    const auto t0 = std::chrono::steady_clock::now();
    f();
    std::printf("[ info ] %-20s %8.3f s\n", what, std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count());
    std::fflush(stdout);
  };
  for (int i = 0; i < rounds; ++i) {
    Done e;
    timed("estimate", file, [&] { e = a_->estimate(src); });
    ASSERT_TRUE(e.ok()) << e.json.dump();
    const fs::path x = out_ / "used.acpkg", y = out_ / "full.acpkg";
    timed("export, used ranges", file, [&] { EXPECT_TRUE(a_->pack(src, x, kUsed).ok()); });
    timed("import, used ranges", x, [&] { EXPECT_TRUE(b_->unpack(x).ok()); });
    const double used = static_cast<double>(fs::file_size(x));
    std::printf("[ info ] used ranges: %.1f MB, estimate %+.2f %%\n", used / 1e6,
                100.0 * (e.json["kinds"]["used_ranges"]["bytes"].get<double>() / used - 1));
    PROCESS_MEMORY_COUNTERS c;
    GetProcessMemoryInfo(GetCurrentProcess(), &c, sizeof(c));
    std::printf("[ info ] memory at most %.0f MB\n", static_cast<double>(c.PeakPagefileUsage) / 1048576.0);
    fs::remove(x);
    timed("export, full", file, [&] { EXPECT_TRUE(a_->pack(src, y).ok()); });
    std::printf("[ info ] full: %.1f MB, used ranges are %.1f %%\n", static_cast<double>(fs::file_size(y)) / 1e6,
                100.0 * used / static_cast<double>(fs::file_size(y)));
    fs::remove(y);
  }
}
#endif

// --- speed ---------------------------------------------------------------------------------
// AUTOCUT_PACKAGE_BENCH=<MB>[,<rounds>]: export and import of one big file, each
// next to a plain copy of the same file. Drives change their speed a lot while
// they are written to, so the rounds alternate and the medians count. Needs three
// times that much space.
TEST_F(ProjectPackage, BenchSpeed) {
  const char* spec = std::getenv("AUTOCUT_PACKAGE_BENCH");
  if (spec == nullptr) GTEST_SKIP() << "set AUTOCUT_PACKAGE_BENCH=<MB>[,<rounds>]";
  const int mb = std::atoi(spec);
  const char* comma = std::strchr(spec, ',');
  const int rounds = comma != nullptr ? std::atoi(comma + 1) : 1;
  const fs::path big = root_ / "big.mp4", file = out_ / "x.acpkg";
  {
    std::ofstream f(big, std::ios::binary);
    std::string block = noise(1 << 20, 1);
    for (int i = 0; i < mb; ++i) {
      std::memcpy(block.data(), &i, sizeof(i));
      f.write(block.data(), static_cast<std::streamsize>(block.size()));
    }
  }
  const auto peak_mb = []() -> double {
#if defined(_WIN32)
    PROCESS_MEMORY_COUNTERS c;
    GetProcessMemoryInfo(GetCurrentProcess(), &c, sizeof(c));
    return static_cast<double>(c.PeakPagefileUsage) / 1048576.0;
#else
    return 0;
#endif
  };
  const double memory_before = peak_mb();
  std::map<std::string, std::vector<double>> times;
  const auto timed = [&](const char* what, const fs::path& reads, const std::function<void()>& f) {
    pkg::drop_file_cache(reads);
    if (std::strcmp(what, "cancel") != 0) std::this_thread::sleep_for(5s);  // lets the drive empty its own cache
    const auto t0 = std::chrono::steady_clock::now();
    f();
    times[what].push_back(std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count());
    std::printf("[ info ] %-16s %7.2f s\n", what, times[what].back());
    std::fflush(stdout);
  };
  const auto copy = [&] {
    timed("plain copy", big, [&] {
      fs::copy_file(big, root_ / "copy.bin");
#if defined(_WIN32)
      const HANDLE h = CreateFileW((root_ / "copy.bin").c_str(), GENERIC_WRITE, 0, nullptr, OPEN_EXISTING, 0, nullptr);
      FlushFileBuffers(h);
      CloseHandle(h);
#endif
    });
    fs::remove(root_ / "copy.bin");
  };
  const fs::path src = a_->projects() / "p_big";
  ac_project* p = nullptr;
  ASSERT_EQ(ac_project_create(a_->engine, u8s(src).c_str(), R"({"name":"big"})", &p), AC_OK);
  run(p, {{"cmd", "clip.insert"}, {"mediaId", add_media(p, big)}});
  ASSERT_EQ(ac_project_close(p), AC_OK);
  for (int i = 0; i < rounds; ++i) {
    copy();
    timed("export", big, [&] { EXPECT_TRUE(a_->pack(src, file).ok()); });
    timed("inspect", file, [&] { EXPECT_TRUE(b_->inspect(file).ok()); });
    Done d;
    timed("import", file, [&] { d = b_->unpack(file); });
    ASSERT_TRUE(d.ok()) << d.json.dump();
    timed("import, in store", file, [&] { EXPECT_TRUE(b_->unpack(file).ok()); });
    fs::remove_all(b_->store());
    fs::remove(file);
    copy();
    timed("export, thorough", big, [&] { EXPECT_TRUE(a_->pack(src, file, {{"verify", "full"}}).ok()); });
    fs::remove(file);
    ac_task_id t = 0;
    ASSERT_EQ(ac_package_export_start(a_->engine, u8s(src).c_str(), nullptr, u8s(file).c_str(), &t), AC_OK);
    std::this_thread::sleep_for(300ms);
    timed("cancel", root_, [&] {
      ac_task_cancel(a_->engine, t);
      a_->wait(t);
    });
    fs::remove(file);
  }
  const auto median = [&](const char* what) {
    auto v = times[what];
    std::sort(v.begin(), v.end());
    return v[v.size() / 2];
  };
  for (const auto& [what, v] : times)
    std::printf("[ info ] median %-16s %7.2f s  %.2f x copy\n", what.c_str(), median(what.c_str()),
                median(what.c_str()) / median("plain copy"));
  std::printf("[ info ] %d MB, %d rounds, memory %.0f MB before, %.0f MB at most\n", mb, rounds, memory_before, peak_mb());
}
