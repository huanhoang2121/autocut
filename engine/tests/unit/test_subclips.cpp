// F-074: child clips — rules, following their content, HL numbers, export
// status, Autocut highlight, persistence, import into a new project.
#include <gtest/gtest.h>

#include "model/subclips.h"
#include "model_test_util.h"
#include "persist/project_store.h"

namespace ac::model {
namespace {

using testing::F30;
using testing::S;

class Subclips : public testing::ModelTest {
 protected:
  // Main track: A [0,10) B [10,20) C [20,30), three different sources.
  void SetUp() override {
    a_ = append(add_video("a", 60 * S));
    b_ = append(add_video("b", 60 * S));
    c_ = append(add_video("c", 60 * S));
    for (const auto& id : {a_, b_, c_})
      ok({{"cmd", "clip.trim"}, {"clipId", id}, {"edge", "end"}, {"deltaFl", -50 * S}});
  }
  std::string add(int64_t from, int64_t to) {
    return ok({{"cmd", "subclip.add"}, {"startFl", from}, {"endFl", to}})["subclipId"];
  }
  Json view() const {
    Json out;
    ac_result code = AC_OK;
    std::string err;
    EXPECT_TRUE(session_.query("subclips", &out, &code, &err)) << err;
    return out;
  }
  Json one(const std::string& id) const {
    for (const Json& s : view())
      if (s["id"] == id) return s;
    return Json();
  }
  void expect_range(const std::string& id, int64_t from, int64_t to) const {
    const Json s = one(id);
    ASSERT_TRUE(s.is_object()) << id;
    EXPECT_EQ(s["startFl"], from) << s.dump();
    EXPECT_EQ(s["endFl"], to) << s.dump();
  }
  void exported(const std::string& id, const std::string& file = "x.mp4") {
    const Json s = one(id);
    ok({{"cmd", "subclip.set_export"}, {"subclipId", id}, {"status", "exported"}, {"file", file},
        {"number", s["number"]}, {"contentHash", s["contentHash"]}, {"at", "2026-12-23T10:00:00Z"}});
  }
  std::string a_, b_, c_;
};

TEST_F(Subclips, RulesAndUndo) {
  const std::string s = add(2 * S, 5 * S);
  expect_range(s, 2 * S, 5 * S);
  fails({{"cmd", "subclip.add"}, {"startFl", 4 * S}, {"endFl", 8 * S}}, AC_ERR_INVALID_ARGUMENT, "subclip_overlap");
  fails({{"cmd", "subclip.add"}, {"startFl", 6 * S}, {"endFl", 6 * S + S / 2}}, AC_ERR_INVALID_ARGUMENT,
        "subclip_too_short");
  fails({{"cmd", "subclip.update"}, {"subclipId", "nope"}, {"title", "x"}}, AC_ERR_NOT_FOUND, "subclip_not_found");
  add(5 * S, 8 * S);  // touching is fine
  // The end is clamped to the timeline.
  const std::string last = add(25 * S, 99 * S);
  expect_range(last, 25 * S, 30 * S);
  EXPECT_EQ(view().size(), 3u);
  std::string err;
  EXPECT_EQ(session_.undo(&err), AC_OK);
  EXPECT_EQ(view().size(), 2u);
  EXPECT_EQ(session_.redo(&err), AC_OK);
  expect_range(last, 25 * S, 30 * S);
  ok({{"cmd", "subclip.remove"}, {"subclipIds", {s, last}}});
  EXPECT_EQ(view().size(), 1u);
}

TEST_F(Subclips, LayoutAndMutesCountAsEdits) {
  const std::string s = add(12 * S, 18 * S);
  exported(s);
  std::string err;
  // Outside the range.
  ok({{"cmd", "regions.add"}, {"clipId", b_}, {"startFl", 10 * S}, {"endFl", 11 * S}});
  EXPECT_EQ(one(s)["status"], "exported");
  // Mutes: added, then another way of masking.
  ok({{"cmd", "regions.add"}, {"clipId", b_}, {"startFl", 14 * S}, {"endFl", 15 * S}});
  EXPECT_EQ(one(s)["status"], "modified");
  exported(s);
  ok({{"cmd", "clip.split"}, {"atFl", 14 * S + S / 2}});  // through the region
  EXPECT_EQ(one(s)["status"], "exported");
  EXPECT_EQ(session_.undo(&err), AC_OK);
  ok({{"cmd", "regions.update"}, {"all", true}, {"mode", "mute"}});
  EXPECT_EQ(one(s)["status"], "modified");
  exported(s);
  // Layout: set, then the same one under another name.
  const Json half{{"x", 0}, {"y", 0}, {"w", 1}, {"h", 0.5}};
  const auto layout = [&](const char* name) {
    ok({{"cmd", "layout.set"}, {"clipId", b_}, {"regions", {{{"src", half}, {"box", half}, {"name", name}}}}});
  };
  layout("A");
  EXPECT_EQ(one(s)["status"], "modified");
  exported(s);
  layout("B");
  EXPECT_EQ(one(s)["status"], "exported");
}

TEST_F(Subclips, LimitOfTwoHundred) {
  ok({{"cmd", "clip.trim"}, {"clipId", c_}, {"edge", "end"}, {"deltaFl", 50 * S}});
  ok({{"cmd", "clip.insert"}, {"mediaId", add_video("long", 300 * S)}});
  for (int i = 0; i < 200; ++i) add(i * S, (i + 1) * S);
  fails({{"cmd", "subclip.add"}, {"startFl", 201 * S}, {"endFl", 202 * S}}, AC_ERR_INVALID_STATE, "subclip_limit");
  EXPECT_EQ(view()[98]["code"], "HL99");
  EXPECT_EQ(view()[99]["code"], "HL100");
}

TEST_F(Subclips, FollowsEditsBeforeAndInside) {
  const std::string s = add(12 * S, 18 * S);
  // Shorter clip before: moves left.
  ok({{"cmd", "clip.trim"}, {"clipId", a_}, {"edge", "end"}, {"deltaFl", -4 * S}});
  expect_range(s, 8 * S, 14 * S);
  // Insert before and undo.
  ok({{"cmd", "clip.insert"}, {"mediaId", add_video("d", 5 * S)}, {"atFl", 0}});
  expect_range(s, 13 * S, 19 * S);
  std::string err;
  EXPECT_EQ(session_.undo(&err), AC_OK);
  expect_range(s, 8 * S, 14 * S);
  // Trimming away the first 4 s of B removes the edge frame (2 s into B):
  // the edge moves to the nearest frame left inside.
  ok({{"cmd", "clip.trim"}, {"clipId", b_}, {"edge", "start"}, {"deltaFl", 4 * S}});
  expect_range(s, 6 * S, 10 * S);
  // Getting shorter than 1 s keeps the child clip, flagged.
  ok({{"cmd", "clip.trim"}, {"clipId", b_}, {"edge", "end"}, {"deltaFl", -5 * S - S / 2}});
  EXPECT_EQ(one(s)["tooShort"], true);
  expect_range(s, 6 * S, 6 * S + S / 2);
  // Splitting changes nothing; deleting all content removes it.
  const Json r = ok({{"cmd", "clip.delete"}, {"clipId", b_}});
  EXPECT_EQ(r["removedSubclips"], Json::array({s}));
  EXPECT_TRUE(view().empty());
  EXPECT_EQ(session_.undo(&err), AC_OK);
  EXPECT_EQ(view().size(), 1u);
}

TEST_F(Subclips, InsertAndSplitInside) {
  const std::string s = add(5 * S, 25 * S);
  ok({{"cmd", "clip.insert"}, {"mediaId", add_video("d", 5 * S)}, {"atFl", 10 * S}});
  expect_range(s, 5 * S, 30 * S);
  ok({{"cmd", "clip.split"}, {"atFl", 7 * S}});
  expect_range(s, 5 * S, 30 * S);
  // Deleting the first half up to 7 s: the edge falls on what is left.
  ok({{"cmd", "clip.delete"}, {"clipId", a_}});
  expect_range(s, 0, 23 * S);
}

TEST_F(Subclips, FollowsMovedClips) {
  const std::string s = add(10 * S, 20 * S);  // exactly B
  ok({{"cmd", "clip.move"}, {"clipId", b_}, {"toTrackId", "t_main"}, {"atFl", 0}});
  expect_range(s, 0, 10 * S);
  // A content clip dragged out of a longer child clip leaves it.
  ok({{"cmd", "subclip.update"}, {"subclipId", s}, {"endFl", 20 * S}});  // B A
  ok({{"cmd", "clip.move"}, {"clipId", b_}, {"toTrackId", "t_main"}, {"atFl", 30 * S}});  // A C B
  expect_range(s, 0, 10 * S);
}

TEST_F(Subclips, RangesNeverOverlapAfterMoves) {
  add(0, 20 * S);              // A B
  add(20 * S, 30 * S);         // C
  ok({{"cmd", "clip.move"}, {"clipId", c_}, {"toTrackId", "t_main"}, {"atFl", 10 * S}});  // A C B
  const Json v = view();
  for (size_t i = 0; i + 1 < v.size(); ++i) EXPECT_LE(v[i]["endFl"].get<int64_t>(), v[i + 1]["startFl"].get<int64_t>());
  EXPECT_EQ(v.size(), 2u);
}

TEST_F(Subclips, NumbersLockAfterExport) {
  const std::string s1 = add(0, 5 * S), s2 = add(5 * S, 10 * S), s3 = add(10 * S, 15 * S);
  EXPECT_EQ(one(s3)["code"], "HL03");
  ok({{"cmd", "subclip.set_options"}, {"startNumber", 5}});
  EXPECT_EQ(one(s1)["code"], "HL05");
  ok({{"cmd", "subclip.set_options"}, {"startNumber", nullptr}});
  exported(s2);
  EXPECT_EQ(one(s2)["code"], "HL02");
  EXPECT_EQ(one(s2)["codeLocked"], true);
  // The others are numbered after the largest locked one (A15).
  EXPECT_EQ(one(s1)["code"], "HL03");
  EXPECT_EQ(one(s3)["code"], "HL04");
  ok({{"cmd", "subclip.renumber"}});
  EXPECT_EQ(one(s1)["code"], "HL01");
  EXPECT_EQ(one(s2)["code"], "HL02");
  EXPECT_EQ(one(s2)["status"], "exported");
}

TEST_F(Subclips, StatusFollowsPictureAndSoundOnly) {
  const std::string s = add(12 * S, 18 * S);
  EXPECT_EQ(one(s)["status"], "never");
  exported(s);
  EXPECT_EQ(one(s)["status"], "exported");
  EXPECT_EQ(one(s)["lastExport"]["file"], "x.mp4");
  // Not edits: title, options, clips outside, a split.
  ok({{"cmd", "subclip.update"}, {"subclipId", s}, {"title", "Tên"}});
  ok({{"cmd", "clip.set_volume"}, {"clipId", a_}, {"volume", 0.2}});
  ok({{"cmd", "clip.trim"}, {"clipId", a_}, {"edge", "end"}, {"deltaFl", -2 * S}});
  ok({{"cmd", "clip.split"}, {"atFl", 13 * S}});
  EXPECT_EQ(one(s)["status"], "exported");
  // Edits.
  ok({{"cmd", "clip.set_volume"}, {"clipId", b_}, {"volume", 0.5}});
  EXPECT_EQ(one(s)["status"], "modified");
  std::string err;
  EXPECT_EQ(session_.undo(&err), AC_OK);
  EXPECT_EQ(one(s)["status"], "exported");  // undo never undoes the export record
  ok({{"cmd", "text.add"}, {"content", "Hi"}, {"atFl", 11 * S}});
  EXPECT_EQ(one(s)["status"], "modified");
  ok({{"cmd", "subclip.set_export"}, {"subclipId", s}, {"status", "failed"}, {"error", "disk_full"}});
  EXPECT_EQ(one(s)["status"], "failed");
  EXPECT_EQ(one(s)["error"], "disk_full");
  EXPECT_EQ(one(s)["lastExport"]["file"], "x.mp4");
  fails({{"cmd", "subclip.set_export"}, {"subclipId", "nope"}, {"status", "failed"}}, AC_ERR_NOT_FOUND,
        "subclip_not_found");
}

TEST_F(Subclips, AutocutIsOneStep) {
  ok({{"cmd", "clip.set_transform"}, {"clipIds", {b_}}, {"scale", 2.0}});
  const size_t depth = session_.undo_depth();
  const Json r = ok({{"cmd", "subclip.autocut"}, {"startFl", 12 * S}, {"endFl", 18 * S}, {"content", "Câu hỏi\nđây?"}});
  EXPECT_EQ(session_.undo_depth(), depth + 1);
  EXPECT_EQ(r["createdSubclip"], true);
  EXPECT_TRUE(r["flags"].empty());
  const std::string s = r["subclipId"];
  const Clip t = clip(r["titleClipId"]);
  EXPECT_EQ(t.start_fl, 12 * S);
  EXPECT_EQ(t.end_fl(), 18 * S);
  EXPECT_EQ(one(s)["titleText"], "Câu hỏi đây?");
  // Only the part inside the range gets the highlight layout.
  const auto d = doc();
  ASSERT_EQ(d->main_track().items.size(), 5u);
  EXPECT_EQ(d->main_track().items[1]->transform.scale, 2.0);
  EXPECT_EQ(d->main_track().items[2]->transform.scale, 1.0);
  EXPECT_EQ(d->main_track().items[3]->transform.scale, 2.0);
  // Again: keeps the text only when told to, stays in place.
  const Json r2 = ok({{"cmd", "subclip.autocut"}, {"subclipId", s}, {"content", "Khác"}, {"keepText", true}});
  EXPECT_EQ(r2["changed"], false);
  ok({{"cmd", "subclip.autocut"}, {"subclipId", s}, {"content", "Khác"}});
  EXPECT_EQ(one(s)["titleText"], "Khác");
  ok({{"cmd", "subclip.update"}, {"subclipId", s}, {"title", "Của anh"}});
  EXPECT_EQ(one(s)["titleText"], "Của anh");
  ok({{"cmd", "subclip.update"}, {"subclipId", s}, {"title", " "}});
  EXPECT_EQ(one(s)["titleText"], "Khác");
  // No text: flagged. Partial overlap: refused.
  EXPECT_EQ(ok({{"cmd", "subclip.autocut"}, {"startFl", 0}, {"endFl", 5 * S}})["flags"], Json::array({"no_title"}));
  fails({{"cmd", "subclip.autocut"}, {"startFl", 4 * S}, {"endFl", 8 * S}}, AC_ERR_INVALID_ARGUMENT, "subclip_overlap");
  // Same font for all titles and for later ones.
  EXPECT_EQ(ok({{"cmd", "subclip.set_title_font"}, {"font", {{"family", "Anton"}, {"weight", 400}}}})["updated"], 1);
  const Json r3 = ok({{"cmd", "subclip.autocut"}, {"startFl", 5 * S}, {"endFl", 8 * S}, {"content", "Mới"}});
  EXPECT_EQ(clip(r3["titleClipId"]).text["font"]["family"], "Anton");
  ok({{"cmd", "project.set_aspect"}, {"aspect", "16:9"}});
  fails({{"cmd", "subclip.autocut"}, {"subclipId", s}}, AC_ERR_INVALID_STATE, "not_portrait");
}

TEST_F(Subclips, SavedWithTheProject) {
  const std::string s = add(12 * S, 18 * S);
  ok({{"cmd", "subclip.update"}, {"subclipId", s}, {"title", "Tiêu đề"}});
  ok({{"cmd", "subclip.set_options"}, {"nameTemplate", "{HL}"}, {"liveDate", "12132026"}});
  exported(s, "a.mp4");
  const Json before = view();
  const SessionState st = session_.state();
  const Json file = Json::parse(persist::serialize_project(*st.doc, st.ui, "C:/p"));
  EXPECT_FALSE(file["subclips"][0].contains("status"));
  Session again(document_from_json(file), 1);
  UiState ui;
  ui.subclip_exports = file["subclipExports"];
  again.set_ui(ui);
  Json after;
  ac_result code = AC_OK;
  std::string err;
  ASSERT_TRUE(again.query("subclips", &after, &code, &err));
  EXPECT_EQ(after, before);
  EXPECT_EQ(again.snapshot()->highlight["liveDate"], "12132026");
  EXPECT_FALSE(again.snapshot()->extra.contains("subclipExports"));
}

TEST_F(Subclips, ImportRangeIntoNewProject) {
  ok({{"cmd", "text.add"}, {"content", "Chữ"}, {"atFl", 14 * S}, {"durationFl", 10 * S}});
  Json src;
  ac_result code = AC_OK;
  std::string err;
  ASSERT_TRUE(session_.query("project", &src, &code, &err));
  Session dst(make_empty_document("p_new", "New"), 7);
  const ExecResult r = dst.execute({{"cmd", "project.import_range"}, {"document", src}, {"startFl", 5 * S}, {"endFl", 18 * S}});
  ASSERT_EQ(r.code, AC_OK) << r.error;
  const auto d = dst.snapshot();
  EXPECT_EQ(d->id, "p_new");
  EXPECT_EQ(d->duration_fl(), 13 * S);
  ASSERT_EQ(d->main_track().items.size(), 2u);
  EXPECT_EQ(d->main_track().items[0]->src_in_fl, 5 * S);
  EXPECT_EQ(d->main_track().items[1]->src_out_fl, 8 * S);
  EXPECT_EQ(d->media.size(), 2u);
  EXPECT_EQ(d->tracks[1]->items[0]->start_fl, 9 * S);
  EXPECT_EQ(d->tracks[1]->items[0]->duration_fl(), 4 * S);
  EXPECT_EQ(dst.execute({{"cmd", "project.import_range"}, {"document", src}, {"startFl", 0}, {"endFl", S}}).code,
            AC_ERR_INVALID_STATE);
}

// F-063 item 14: parts of a long talkshow.
class Parts : public Subclips {
 protected:
  std::string split(int64_t at) { return ok({{"cmd", "subclip.split_part"}, {"atFl", at}})["subclipId"]; }
  // Every part as [start, end) in seconds with its code; checks the chain.
  std::string chain() const {
    std::string out;
    int64_t at = 0;
    for (const Json& p : view()) {
      EXPECT_TRUE(p.value("part", false)) << p.dump();
      EXPECT_EQ(p["startFl"], at);
      at = p["endFl"].get<int64_t>();
      out += p["code"].get<std::string>() + ":" + std::to_string(p["startFl"].get<int64_t>() / S) + "-" +
             std::to_string(at / S) + " ";
    }
    if (!out.empty()) EXPECT_EQ(at, session_.snapshot()->duration_fl());
    return out;
  }
};

TEST_F(Parts, SplitMoveMergeUndo) {
  const std::string two = split(12 * S);
  EXPECT_EQ(chain(), "01:0-12 02:12-30 ");
  const std::string three = split(20 * S);
  EXPECT_EQ(chain(), "01:0-12 02:12-20 03:20-30 ");
  fails({{"cmd", "subclip.split_part"}, {"atFl", 20 * S}}, AC_ERR_INVALID_ARGUMENT, "part_too_short");
  fails({{"cmd", "subclip.split_part"}, {"atFl", 12 * S + S / 2}}, AC_ERR_INVALID_ARGUMENT, "part_too_short");
  fails({{"cmd", "subclip.split_part"}, {"atFl", 30 * S}}, AC_ERR_INVALID_ARGUMENT, "part_too_short");
  fails({{"cmd", "subclip.add"}, {"startFl", 2 * S}, {"endFl", 5 * S}}, AC_ERR_INVALID_ARGUMENT, "subclip_overlap");

  // A border is shared: the neighbour gives or takes. The ends stay.
  ok({{"cmd", "subclip.update"}, {"subclipId", two}, {"startFl", 9 * S}, {"endFl", 22 * S}});
  EXPECT_EQ(chain(), "01:0-9 02:9-22 03:22-30 ");
  ok({{"cmd", "subclip.update"}, {"subclipId", three}, {"startFl", 22 * S}, {"endFl", 25 * S}});
  EXPECT_EQ(chain(), "01:0-9 02:9-22 03:22-30 ");
  fails({{"cmd", "subclip.update"}, {"subclipId", two}, {"startFl", 0}}, AC_ERR_INVALID_ARGUMENT, "part_too_short");

  // Taking a part away joins it to the one before; the first to the next.
  ok({{"cmd", "subclip.remove"}, {"subclipIds", {three}}});
  EXPECT_EQ(chain(), "01:0-9 02:9-30 ");
  std::string err;
  ASSERT_EQ(session_.undo(&err), AC_OK);
  EXPECT_EQ(chain(), "01:0-9 02:9-22 03:22-30 ");
  ok({{"cmd", "subclip.remove"}, {"subclipIds", {view()[0]["id"]}}});
  EXPECT_EQ(chain(), "01:0-22 02:22-30 ");
  ok({{"cmd", "subclip.remove"}, {"subclipIds", {two}}});
  EXPECT_TRUE(view().empty());  // one part is no parts
  add(2 * S, 5 * S);
  fails({{"cmd", "subclip.split_part"}, {"atFl", 12 * S}}, AC_ERR_INVALID_STATE, "has_subclips");
}

TEST_F(Parts, StayWholeWhileTheTimelineChanges) {
  split(12 * S);
  split(20 * S);
  // Shorter inside the first part.
  ok({{"cmd", "clip.trim"}, {"clipId", a_}, {"edge", "end"}, {"deltaFl", -4 * S}});
  EXPECT_EQ(chain(), "01:0-8 02:8-16 03:16-26 ");
  // Something new at the end.
  const std::string d = append(add_video("d", 5 * S));
  EXPECT_EQ(chain(), "01:0-8 02:8-16 03:16-31 ");
  // A clip that is all of a part, and more.
  ok({{"cmd", "clip.delete"}, {"clipIds", {b_}}});
  EXPECT_EQ(chain(), "01:0-6 02:6-21 ");
  ok({{"cmd", "clip.delete"}, {"clipIds", {c_, d}}});
  EXPECT_TRUE(view().empty());
}

TEST_F(Parts, NumbersFollowThePlaceAndExportsNoticeIt) {
  const std::string two = split(12 * S);
  const std::string one_id = view()[0]["id"];
  exported(one_id, "12242026Talkshow_01.mp4");
  exported(two, "12242026Talkshow_02.mp4");
  EXPECT_EQ(one(two)["status"], "exported");
  EXPECT_EQ(one(two)["codeLocked"], false);
  const std::string mid = split(6 * S);
  EXPECT_EQ(chain(), "01:0-6 02:6-12 03:12-30 ");
  EXPECT_EQ(one(mid)["status"], "never");
  EXPECT_EQ(one(one_id)["status"], "modified");  // shorter now
  EXPECT_EQ(one(two)["status"], "modified");     // the same content, another number
}

TEST_F(Parts, DayAndFile) {
  ok({{"cmd", "subclip.split_part"}, {"atFl", 12 * S}, {"liveDate", "12242026"}});
  EXPECT_EQ(session_.snapshot()->highlight["liveDate"], "12242026");
  ok({{"cmd", "subclip.split_part"}, {"atFl", 20 * S}, {"liveDate", "12252026"}});
  EXPECT_EQ(session_.snapshot()->highlight["liveDate"], "12242026");  // the first stays
  const Json saved = to_json(*session_.snapshot());
  const Document back = document_from_json(saved);
  ASSERT_EQ(back.subclips.size(), 3u);
  EXPECT_TRUE(has_parts(back));
  // Ordinary child clips are written as before.
  for (const Json& s : saved["subclips"]) EXPECT_TRUE(s["part"]);
  ok({{"cmd", "subclip.remove"}, {"subclipIds", {view()[1]["id"], view()[2]["id"]}}});
  add(0, 5 * S);
  EXPECT_FALSE(to_json(*session_.snapshot())["subclips"][0].contains("part"));
}

}  // namespace
}  // namespace ac::model
