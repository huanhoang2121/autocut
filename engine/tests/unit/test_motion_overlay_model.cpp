// F-016 text motion and F-031 overlays: commands, storage and undo (every build).
#include <gtest/gtest.h>

#include "model/motion.h"
#include "model/overlay.h"
#include "model_test_util.h"
#include "render/layout.h"
#include "text/font.h"
#include "text/text_layer.h"
#include "text/unicode.h"

namespace ac::model {
namespace {

using testing::F30;
using testing::S;

int64_t ms(int64_t v) { return S * v / 1000; }

class MotionModel : public testing::ModelTest {
 protected:
  std::string text(int64_t at, int64_t dur, const std::string& content = "Xin chào") {
    return ok({{"cmd", "text.add"}, {"content", content}, {"atFl", at}, {"durationFl", dur}})["clipId"];
  }
  Json object(const std::string& id) const { return query("object:" + id); }
  Json query(const std::string& q) const {
    Json out;
    ac_result code = AC_OK;
    std::string error;
    EXPECT_TRUE(session_.query(q, &out, &code, &error)) << error;
    return out;
  }
  Json stored(const std::string& id) const { return clip(id).extra.value("motion", Json()); }
  Json set(const Json& ids, const Json& fields) {
    Json c{{"cmd", "text.set_motion"}, {"clipIds", ids}};
    c.update(fields);
    return ok(c);
  }
  size_t undo_depth() const { return session_.undo_depth(); }
  void undo() {
    std::string e;
    ASSERT_EQ(session_.undo(&e), AC_OK) << e;
  }
};

TEST_F(MotionModel, DefaultsAndDerivedLength) {
  const std::string t = text(0, 3 * S);
  EXPECT_TRUE(stored(t).is_null());
  EXPECT_FALSE(object(t).contains("motion"));
  Json r = set({t}, {{"in", {{"kind", "slide"}}}, {"out", {{"kind", "type"}}}});
  EXPECT_EQ(r["count"], 1);
  EXPECT_EQ(r["skipped"], 0);
  EXPECT_EQ(r["limited"], Json::array());
  const Json want{{"in", {{"kind", "slide"}, {"dir", "up"}, {"durationFl", ms(300)}}},
                  {"out", {{"kind", "type"}, {"durationFl", S}}}};
  EXPECT_EQ(stored(t), want);  // no "activeFl"
  for (const Json& j : {object(t), query("track:" + track_of(t))["items"][0], query("project")["tracks"][1]["items"][0]}) {
    EXPECT_EQ(j["motion"]["in"]["activeFl"], ms(300));
    EXPECT_EQ(j["motion"]["out"]["activeFl"], S);
    EXPECT_EQ(j["motion"]["out"]["durationFl"], S);
  }
  EXPECT_FALSE(to_json(*doc()).dump().find("activeFl") != std::string::npos);
}

TEST_F(MotionModel, KeepsRemovesAndRounds) {
  const std::string t = text(0, 5 * S);
  set({t}, {{"in", {{"kind", "fade"}, {"durationFl", ms(730)}}}});
  EXPECT_EQ(stored(t)["in"]["durationFl"], ms(750));
  set({t}, {{"in", {{"kind", "fade"}}}});  // same kind: the length stays
  EXPECT_EQ(stored(t)["in"]["durationFl"], ms(750));
  set({t}, {{"out", {{"kind", "zoom"}, {"durationFl", 2 * S}}}});
  EXPECT_EQ(stored(t)["in"]["kind"], "fade");  // the other side stays
  set({t}, {{"in", {{"kind", "slide"}, {"dir", "left"}}}});  // another kind: default
  EXPECT_EQ(stored(t)["in"], (Json{{"kind", "slide"}, {"dir", "left"}, {"durationFl", ms(300)}}));
  set({t}, {{"in", nullptr}});
  EXPECT_FALSE(stored(t).contains("in"));
  const Json r = set({t}, {{"out", nullptr}});
  EXPECT_EQ(r["count"], 1);
  EXPECT_TRUE(stored(t).is_null());
}

TEST_F(MotionModel, TwentyClipsAreOneUndoStep) {
  std::vector<std::string> ids;
  for (int i = 0; i < 20; ++i) ids.push_back(text(i * S, S));
  const size_t before = undo_depth();
  EXPECT_EQ(set(ids, {{"in", {{"kind", "fade"}}}})["count"], 20);
  EXPECT_EQ(undo_depth(), before + 1);
  undo();
  for (const auto& id : ids) EXPECT_TRUE(stored(id).is_null());
  const Json again = [&] {
    std::string e;
    EXPECT_EQ(session_.redo(&e), AC_OK);
    return set(ids, {{"in", {{"kind", "fade"}}}});
  }();
  EXPECT_EQ(again["changed"], false);
}

TEST_F(MotionModel, Errors) {
  const std::string t = text(0, 3 * S);
  const std::string v = append(add_video("v", 3 * S));
  const auto cmd = [&](const Json& ids, const Json& fields) {
    Json c{{"cmd", "text.set_motion"}, {"clipIds", ids}};
    c.update(fields);
    return c;
  };
  const Json fade{{"kind", "fade"}};
  fails(cmd({v}, {{"in", fade}}), AC_ERR_INVALID_ARGUMENT, "not_text");
  fails(cmd({"c_none"}, {{"in", fade}}), AC_ERR_NOT_FOUND, "clip_not_found");
  fails(cmd({t}, Json::object()), AC_ERR_INVALID_ARGUMENT, "bad_command");
  fails(cmd(Json::array(), {{"in", fade}}), AC_ERR_INVALID_ARGUMENT, "bad_command");
  fails(cmd({t, t}, {{"in", fade}}), AC_ERR_INVALID_ARGUMENT, "bad_command");
  for (const Json& m : {Json{{"kind", "spin"}}, Json("fade"), Json::object(), Json{{"kind", "slide"}, {"dir", "in"}},
                        Json{{"kind", "fade"}, {"durationFl", ms(50)}}, Json{{"kind", "fade"}, {"durationFl", ms(2100)}},
                        Json{{"kind", "fade"}, {"durationFl", -S}}, Json{{"kind", "fade"}, {"durationFl", 0.5}}})
    fails(cmd({t}, {{"in", m}}), AC_ERR_INVALID_ARGUMENT, "bad_value");
  fails({{"cmd", "text.apply_motion_to_track"}, {"fromClipId", v}}, AC_ERR_INVALID_ARGUMENT, "not_text");
  fails({{"cmd", "text.apply_motion_to_track"}, {"fromClipId", "c_none"}}, AC_ERR_NOT_FOUND, "clip_not_found");
  // Others in the selection are counted, not refused.
  const Json r = ok(cmd({v, t}, {{"in", fade}}));
  EXPECT_EQ(r["count"], 1);
  EXPECT_EQ(r["skipped"], 1);
  // Captions have no motion in M2.
  const std::string cap = ok({{"cmd", "captions.add"}, {"text", "phụ đề"}, {"startFl", 0}, {"endFl", S}})["clipId"];
  fails(cmd({cap}, {{"in", fade}}), AC_ERR_INVALID_ARGUMENT, "not_text");
}

TEST_F(MotionModel, LimitedByTheClip) {
  const std::string t = text(0, S);
  set({t}, {{"in", {{"kind", "fade"}, {"durationFl", ms(700)}}}});
  Json r = set({t}, {{"out", {{"kind", "fade"}, {"durationFl", ms(500)}}}});
  EXPECT_EQ(r["limited"], Json::array({Json{{"clipId", t}, {"side", "out"}, {"durationFl", ms(300)}}}));
  EXPECT_EQ(stored(t)["in"]["durationFl"], ms(700));
  EXPECT_EQ(stored(t)["out"]["durationFl"], ms(300));
  r = set({t}, {{"in", {{"kind", "type"}, {"durationFl", 2 * S}}}, {"out", {{"kind", "fade"}, {"durationFl", S}}}});
  EXPECT_EQ(r["limited"].size(), 2u);
  EXPECT_EQ(stored(t)["in"]["durationFl"], ms(900));
  EXPECT_EQ(stored(t)["out"]["durationFl"], ms(100));
  set({t}, {{"in", {{"kind", "type"}}}, {"out", nullptr}});
  EXPECT_EQ(stored(t)["in"]["durationFl"], ms(900));
  set({t}, {{"in", {{"kind", "type"}, {"durationFl", S}}}});
  // No room left at all, and nothing changes for the clip that would fit.
  const std::string wide = text(2 * S, 3 * S);
  fails({{"cmd", "text.set_motion"}, {"clipIds", {wide, t}}, {"out", {{"kind", "fade"}}}}, AC_ERR_INVALID_ARGUMENT, "clip_too_short");
  EXPECT_TRUE(stored(wide).is_null());
}

// F-016 AC 7.
TEST_F(MotionModel, ShortClipShrinksBothAndGetsThemBack) {
  const std::string t = text(0, 3 * S);
  set({t}, {{"in", {{"kind", "fade"}}}, {"out", {{"kind", "fade"}}}});
  ok({{"cmd", "clip.trim"}, {"clipId", t}, {"edge", "end"}, {"deltaFl", ms(400) - 3 * S}});
  Json m = object(t)["motion"];
  EXPECT_EQ(m["in"]["activeFl"], ms(200));
  EXPECT_EQ(m["out"]["activeFl"], ms(200));
  EXPECT_EQ(m["in"]["durationFl"], ms(300));
  EXPECT_DOUBLE_EQ(motion_state(clip(t), ms(100)).opacity, 0.5);
  EXPECT_DOUBLE_EQ(motion_state(clip(t), ms(300)).opacity, 0.5);
  ok({{"cmd", "clip.trim"}, {"clipId", t}, {"edge", "end"}, {"deltaFl", 3 * S - ms(400)}});
  m = object(t)["motion"];
  EXPECT_EQ(m["in"]["activeFl"], ms(300));
  EXPECT_EQ(m["out"]["activeFl"], ms(300));
}

// F-016 AC 8.
TEST_F(MotionModel, SplitAndDuplicate) {
  const std::string t = text(0, 4 * S);
  set({t}, {{"in", {{"kind", "slide"}, {"dir", "down"}}}, {"out", {{"kind", "zoom"}}}});
  const Json whole = stored(t);
  const std::string copy = ok({{"cmd", "clip.duplicate"}, {"clipId", t}})["clipId"];
  EXPECT_EQ(stored(copy), whole);
  const std::string right = ok({{"cmd", "clip.split"}, {"clipId", t}, {"atFl", 2 * S}})["rightId"];
  EXPECT_EQ(stored(t), (Json{{"in", whole["in"]}}));
  EXPECT_EQ(stored(right), (Json{{"out", whole["out"]}}));
  for (const auto& [id, at] : {std::pair{t, 2 * S - F30}, std::pair{right, 2 * S}}) {
    const MotionState st = motion_state(clip(id), at);
    EXPECT_EQ(st.opacity, 1);
    EXPECT_FALSE(st.moved());
  }
}

TEST_F(MotionModel, ApplyToTrack) {
  const std::string a = text(0, 2 * S), b = text(2 * S, 2 * S), c = text(4 * S, ms(500));
  const std::string other = text(S, S);  // lands on another track
  ASSERT_NE(track_of(other), track_of(a));
  set({b}, {{"out", {{"kind", "zoom"}}}});
  set({a}, {{"in", {{"kind", "type"}}}});
  const size_t before = undo_depth();
  Json r = ok({{"cmd", "text.apply_motion_to_track"}, {"fromClipId", a}});
  EXPECT_EQ(r["count"], 2);
  EXPECT_EQ(r["limited"], Json::array({Json{{"clipId", c}, {"side", "in"}, {"durationFl", ms(500)}}}));
  EXPECT_EQ(stored(b), stored(a));  // the zoom is gone too
  EXPECT_TRUE(stored(other).is_null());
  EXPECT_EQ(undo_depth(), before + 1);
  set({a}, {{"in", nullptr}});
  ok({{"cmd", "text.apply_motion_to_track"}, {"fromClipId", a}});
  EXPECT_TRUE(stored(b).is_null());
}

TEST_F(MotionModel, SavedImportedAndUnknownKinds) {
  append(add_video("v", 4 * S));
  const std::string t = text(0, 4 * S);
  set({t}, {{"in", {{"kind", "fade"}}}, {"out", {{"kind", "slide"}, {"dir", "right"}}}});
  Json file = to_json(*doc());
  EXPECT_EQ(document_from_json(file).clip(t)->extra["motion"], stored(t));
  // What the app reads back (with activeFl) is not stored.
  Session copy(make_empty_document("p_copy", "Copy"), 7);
  const ExecResult r = copy.execute({{"cmd", "project.import_range"}, {"document", query("project")}, {"startFl", S}, {"endFl", 4 * S}});
  ASSERT_EQ(r.code, AC_OK) << r.error;
  EXPECT_EQ(copy.snapshot()->clip(t)->extra["motion"], stored(t));

  const Json future{{"in", {{"kind", "spin"}, {"turns", 3}, {"durationFl", S}}}, {"out", {{"kind", "fade"}, {"durationFl", ms(300)}}}, {"loop", 1}};
  for (auto& tr : file["tracks"])
    for (auto& item : tr["items"])
      if (item["id"] == t) item["motion"] = future;
  Session s(document_from_json(file), 1);
  EXPECT_EQ(s.snapshot()->clip(t)->extra["motion"], future);
  const MotionState st = motion_state(*s.snapshot()->clip(t), 0);
  EXPECT_EQ(st.opacity, 1);
  EXPECT_FALSE(st.moved());
  EXPECT_DOUBLE_EQ(motion_state(*s.snapshot()->clip(t), 4 * S - ms(150)).opacity, 0.5);
  Json out;
  ac_result code = AC_OK;
  std::string error;
  ASSERT_TRUE(s.query("object:" + t, &out, &code, &error));
  EXPECT_EQ(out["motion"]["in"]["activeFl"], 0);
  EXPECT_EQ(out["motion"]["in"]["turns"], 3);
}

TEST_F(MotionModel, AutocutTitleStandsStill) {
  append(add_video("v", 20 * S));
  const std::string sub = ok({{"cmd", "subclip.autocut"}, {"startFl", 0}, {"endFl", 5 * S}, {"content", "Câu hỏi"}})["subclipId"];
  const std::string title = [&] {
    for (const auto& tr : doc()->tracks)
      if (tr->type == TrackType::Text) return tr->items.front()->id;
    return std::string();
  }();
  ASSERT_FALSE(title.empty());
  EXPECT_TRUE(stored(title).is_null());
  set({title}, {{"in", {{"kind", "fade"}}}});
  ok({{"cmd", "subclip.autocut"}, {"subclipId", sub}, {"content", "Câu hỏi khác"}});
  EXPECT_TRUE(stored(title).is_null());
}

TEST(MotionMath, States) {
  Clip c;
  c.type = ClipType::Text;
  c.start_fl = S;
  c.src_out_fl = 3 * S;
  const auto with = [&](const char* side, const char* kind, const char* dir, int64_t len) {
    c.extra = Json{{"motion", {{side, {{"kind", kind}, {"dir", dir}, {"durationFl", len}}}}}};
  };
  with("in", "slide", "up", ms(400));
  MotionState st = motion_state(c, S + ms(200));
  EXPECT_DOUBLE_EQ(st.opacity, 0.5);
  EXPECT_DOUBLE_EQ(st.dy, 15);  // below its place, on the way up
  EXPECT_DOUBLE_EQ(motion_state(c, S).dy, 120);
  EXPECT_FALSE(motion_state(c, S + ms(400)).moved());
  with("out", "slide", "up", ms(400));
  EXPECT_DOUBLE_EQ(motion_state(c, 4 * S - ms(200)).dy, -15);
  with("in", "slide", "left", ms(400));
  EXPECT_DOUBLE_EQ(motion_state(c, S + ms(200)).dx, 15);
  with("out", "slide", "right", ms(400));
  EXPECT_DOUBLE_EQ(motion_state(c, 4 * S - ms(200)).dx, 15);
  with("in", "zoom", "up", ms(400));
  EXPECT_DOUBLE_EQ(motion_state(c, S + ms(200)).scale, 0.975);
  with("in", "type", "up", S);
  st = motion_state(c, S + ms(500));
  EXPECT_EQ(st.opacity, 1);
  EXPECT_EQ(typed_count(st.typed, 14), 7);
  EXPECT_EQ(typed_count(motion_state(c, S + ms(500) + F30).typed, 14), 8);
  EXPECT_EQ(typed_count(0, 14), 0);
  EXPECT_EQ(typed_count(1, 14), 14);
}

// Typing draws only around the new letters: the same picture as drawing it all.
TEST(TypedText, SameAsDrawingItAll) {
  text::FontLibrary lib(AC_ASSETS_DIR);
  const Json words = {{{"text", "Nguyễn"}, {"startFl", 0}, {"endFl", S}}, {{"text", "Đắk"}, {"startFl", S}, {"endFl", 2 * S}}};
  for (const Json& j : {Json{{"preset", text::kPresetTitle}, {"content", "Mở hộp quà\nđược gì ạ?"}},
                        Json{{"preset", text::kPresetKaraoke}, {"words", words}}}) {
    const text::TextSpec spec = text::TextSpec::from_json(j);
    const text::TextStyle& st = *text::find_style(spec.preset);
    const text::FontPtr f = lib.resolve(spec.font, text::font_chain(st)).font;
    ASSERT_TRUE(f);
    const text::TextLayout l = text::layout_text(spec, st, *f);
    const text::Anchor an = text::default_anchor(1080, 1920);
    const auto whole = [&](int n) { return text::render_text(l, spec, st, *f, an, 0, n); };
    text::TextBitmap b = whole(0);
    int shown = 0, off = 0;
    std::vector<int> steps;
    for (int n = 1; n < l.letters(); ++n) steps.push_back(n);
    for (const int n : {-1, l.letters() / 2, 2, -1, 0, -1}) steps.push_back(n);
    for (const int n : steps) {
      text::retype_text(l, spec, st, *f, an, 0, shown, n, &b);
      shown = n;
      const text::TextBitmap want = whole(n);
      ASSERT_EQ(b.rgba.size(), want.rgba.size());
      for (size_t i = 0; i < b.rgba.size(); i += 4) {
        if (std::max(b.rgba[i + 3], want.rgba[i + 3]) < 8) continue;  // colour means nothing there
        for (size_t c = 0; c < 4; ++c) off = std::max(off, std::abs(int{b.rgba[i + c]} - int{want.rgba[i + c]}));
      }
    }
    EXPECT_LE(off, 1) << spec.preset;
  }
}

TEST(Graphemes, Boundaries) {
  using text::grapheme_starts;
  const auto count = [](const char* s) { return grapheme_starts(s).size(); };
  EXPECT_EQ(count("Nguyễn Đắk Lắk"), 14u);
  EXPECT_EQ(count(text::nfc("ặ").c_str()), 1u);
  EXPECT_EQ(count("a\xCC\x86\xCC\xA3"), 1u);  // a + breve + dot below
  EXPECT_EQ(count(""), 0u);
  EXPECT_EQ(count("\xF0\x9F\x91\xA8\xE2\x80\x8D\xF0\x9F\x91\xA9\xE2\x80\x8D\xF0\x9F\x91\xA7"), 1u);  // family
  EXPECT_EQ(count("\xF0\x9F\x91\x8D\xF0\x9F\x8F\xBD!"), 2u);  // thumbs up + skin tone
  EXPECT_EQ(count("\xF0\x9F\x87\xBB\xF0\x9F\x87\xB3\xF0\x9F\x87\xAF\xF0\x9F\x87\xB5"), 2u);  // two flags
  EXPECT_EQ(count("1\xEF\xB8\x8F\xE2\x83\xA3"), 1u);  // keycap
  EXPECT_EQ(count("\xE2\x9D\xA4\xEF\xB8\x8F"), 1u);  // heart + variation selector
  EXPECT_EQ(grapheme_starts("aặb"), (std::vector<size_t>{0, 1, 4}));
}

// ---------------------------------------------------------------------------
class OverlayModel : public MotionModel {
 protected:
  std::string image(const std::string& fp, int w, int h) {
    return ok({{"cmd", "media.add"}, {"locator", "D:/i/" + fp + ".png"}, {"probe", {{"fingerprint", fp}, {"image", {{"width", w}, {"height", h}}}}}})["mediaId"];
  }
  Json add(const std::string& media, int64_t at, const Json& more = Json::object()) {
    Json c{{"cmd", "overlay.add"}, {"mediaId", media}, {"atFl", at}};
    c.update(more);
    return ok(c);
  }
  Json reorder(const std::string& id, const char* to) { return ok({{"cmd", "overlay.reorder"}, {"clipId", id}, {"to", to}}); }
  struct Box {
    double x0, y0, x1, y1;
  };
  Box box(const std::string& id, double w, double h) const {
    const auto& s = doc()->settings;
    const render::Quad q = render::layout_quad(clip(id).transform, s.canvas_w, s.canvas_h, w, h, 0);
    Box b{1e9, 1e9, -1e9, -1e9};
    for (const auto& p : q.pos) b = {std::min(b.x0, p.x), std::min(b.y0, p.y), std::max(b.x1, p.x), std::max(b.y1, p.y)};
    return b;
  }
  std::vector<std::string> overlay_ids() const {
    std::vector<std::string> out;
    const auto d = doc();
    for (const auto& t : d->tracks)
      if (t->type == TrackType::Overlay) out.push_back(t->id);
    return out;
  }
};

// F-031 AC 1 and 2.
TEST_F(OverlayModel, AddUsesTheCornerDefaults) {
  append(add_video("main", 10 * S));
  const std::string v = add_video("v", 4 * S + 1000);
  const size_t before = undo_depth();
  Json r = add(v, 2 * S + 100);
  EXPECT_EQ(undo_depth(), before + 1);
  EXPECT_EQ(r["startFl"], 2 * S);
  EXPECT_EQ(r["trackId"], track_of(r["clipId"]));
  EXPECT_EQ(clip(r["clipId"]).duration_fl(), 4 * S);
  EXPECT_EQ(clip(r["clipId"]).audio.volume, 1.0);
  Box b = box(r["clipId"], 1920, 1080);
  EXPECT_NEAR(b.x0, 662, 0.01);
  EXPECT_NEAR(b.y0, 40, 0.01);
  EXPECT_NEAR(b.x1 - b.x0, 378, 0.01);
  EXPECT_NEAR(b.y1 - b.y0, 212.6, 0.1);
  ok({{"cmd", "project.set_aspect"}, {"aspect", "16:9"}});
  r = add(image("tall", 1080, 1920), 0);
  EXPECT_EQ(clip(r["clipId"]).duration_fl(), 3 * S);
  b = box(r["clipId"], 1080, 1920);
  EXPECT_NEAR(b.x1 - b.x0, 212.6, 0.1);
  EXPECT_NEAR(b.y1 - b.y0, 378, 0.01);
  EXPECT_NEAR(b.x1, 1880, 0.01);
  EXPECT_NEAR(b.y0, 40, 0.01);
}

TEST_F(OverlayModel, AddPicksTheTrack) {
  const std::string m = image("i", 800, 600);
  const std::string t1 = add(m, 0)["trackId"];
  const std::string t2 = add(m, S)["trackId"];  // blocked: new track on top
  EXPECT_NE(t1, t2);
  EXPECT_EQ(overlay_ids(), (std::vector<std::string>{t1, t2}));
  EXPECT_EQ(add(m, 5 * S)["trackId"], t2);                       // topmost, not the nearest
  EXPECT_EQ(add(m, 5 * S, {{"trackId", t1}})["trackId"], t1);
  const std::string t3 = add(m, 5 * S, {{"trackId", t1}})["trackId"];  // blocked: as if not given
  EXPECT_EQ(overlay_ids().back(), t3);
}

TEST_F(OverlayModel, AddAtTheLimit) {
  const std::string m = image("i", 800, 600);
  std::vector<std::string> tracks;
  for (int i = 0; i < 10; ++i) tracks.push_back(add(m, 0)["trackId"]);
  const std::string gap = doc()->tracks[9]->items[0]->id;  // ninth overlay track
  ok({{"cmd", "clip.delete"}, {"clipIds", {gap}}});
  EXPECT_EQ(add(m, 0)["trackId"], tracks[8]);
  fails({{"cmd", "overlay.add"}, {"mediaId", m}, {"atFl", S}}, AC_ERR_INVALID_STATE, "track_limit");
  EXPECT_EQ(add(m, 3 * S)["trackId"], tracks[9]);
}

TEST_F(OverlayModel, AddErrors) {
  const std::string m = image("i", 800, 600);
  append(m);
  const auto cmd = [&](const Json& more) {
    Json c{{"cmd", "overlay.add"}, {"mediaId", m}, {"atFl", 0}};
    c.update(more);
    return c;
  };
  fails(cmd({{"mediaId", "m_none"}}), AC_ERR_NOT_FOUND, "media_not_found");
  fails(cmd({{"mediaId", add_audio("a", S)}}), AC_ERR_INVALID_ARGUMENT, "media_no_video");
  fails(cmd({{"trackId", "t_none"}}), AC_ERR_NOT_FOUND, "track_not_found");
  fails(cmd({{"trackId", doc()->tracks[0]->id}}), AC_ERR_INVALID_ARGUMENT, "track_type_mismatch");
  fails(cmd({{"durationFl", F30}}), AC_ERR_INVALID_ARGUMENT, "clip_too_short");
  fails({{"cmd", "overlay.add"}, {"mediaId", m}}, AC_ERR_INVALID_ARGUMENT, "bad_command");
  fails({{"cmd", "overlay.add"}, {"atFl", 0}}, AC_ERR_INVALID_ARGUMENT, "bad_command");
}

TEST_F(OverlayModel, PlaceUsesTheTurnedAndCroppedBox) {
  const std::string main = append(add_video("main", 5 * S));
  const std::string id = add(image("i", 1000, 500), 0)["clipId"];
  ok({{"cmd", "clip.set_crop"}, {"clipId", id}, {"rect", {{"x", 0.1}, {"y", 0.2}, {"w", 0.5}, {"h", 0.6}}}});
  ok({{"cmd", "clip.set_transform"}, {"clipId", id}, {"rotationDeg", 30}, {"scale", 0.4}});
  const struct {
    const char* a;
    double x, y;  // -1 near edge, 0 centre, 1 far edge
  } all[] = {{"tl", -1, -1}, {"t", 0, -1}, {"tr", 1, -1}, {"l", -1, 0}, {"c", 0, 0}, {"r", 1, 0}, {"bl", -1, 1}, {"b", 0, 1}, {"br", 1, 1}};
  for (const auto& p : all) {
    const Json r = ok({{"cmd", "overlay.place"}, {"clipIds", {id}}, {"anchor", p.a}});
    EXPECT_EQ(r["count"], 1);
    const Box b = box(id, 1000, 500);
    if (p.x < 0) EXPECT_NEAR(b.x0, 40, 0.01) << p.a;
    if (p.x > 0) EXPECT_NEAR(b.x1, 1040, 0.01) << p.a;
    if (p.x == 0) EXPECT_NEAR((b.x0 + b.x1) / 2, 540, 0.01) << p.a;
    if (p.y < 0) EXPECT_NEAR(b.y0, 40, 0.01) << p.a;
    if (p.y > 0) EXPECT_NEAR(b.y1, 1880, 0.01) << p.a;
    if (p.y == 0) EXPECT_NEAR((b.y0 + b.y1) / 2, 960, 0.01) << p.a;
  }
  EXPECT_EQ(ok({{"cmd", "overlay.place"}, {"clipIds", {main, id}}, {"anchor", "tl"}})["skipped"], 1);
  fails({{"cmd", "overlay.place"}, {"clipIds", {main}}, {"anchor", "tl"}}, AC_ERR_INVALID_ARGUMENT, "not_overlay");
  fails({{"cmd", "overlay.place"}, {"clipIds", {id}}, {"anchor", "x"}}, AC_ERR_INVALID_ARGUMENT, "bad_value");
  fails({{"cmd", "overlay.place"}, {"clipIds", {id}}}, AC_ERR_INVALID_ARGUMENT, "bad_command");
}

// F-031 AC 5.
TEST_F(OverlayModel, ReorderPassesOneLayer) {
  const std::string m = image("i", 800, 600);
  append(m);
  const std::string a = add(m, 0)["clipId"], b = add(m, 0)["clipId"], c = add(m, 0)["clipId"];
  const std::string title = text(0, 3 * S);
  const auto order = [&] {
    std::vector<std::string> out;
    const auto d = doc();
    for (const auto& t : d->tracks)
      if (t->type == TrackType::Overlay)
        for (const auto& i : t->items) out.push_back(i->id);
    return out;
  };
  const size_t before = undo_depth();
  Json r = reorder(a, "up");
  EXPECT_EQ(order(), (std::vector<std::string>{b, a, c}));
  EXPECT_EQ(r["layer"], 2);
  EXPECT_EQ(r["layers"], 3);
  EXPECT_EQ(r["trackId"], track_of(a));
  EXPECT_EQ(undo_depth(), before + 1);
  EXPECT_EQ(clip(a).start_fl, 0);
  r = reorder(a, "top");
  EXPECT_EQ(order(), (std::vector<std::string>{b, c, a}));
  EXPECT_EQ(r["layer"], 3);
  EXPECT_EQ(reorder(a, "up")["changed"], false);
  EXPECT_EQ(undo_depth(), before + 2);
  EXPECT_EQ(reorder(a, "down")["layer"], 2);
  EXPECT_EQ(order(), (std::vector<std::string>{b, a, c}));
  EXPECT_EQ(reorder(c, "bottom")["layer"], 1);
  EXPECT_EQ(order(), (std::vector<std::string>{c, b, a}));
  EXPECT_EQ(reorder(c, "down")["changed"], false);
  EXPECT_EQ(overlay_ids().size(), 3u);
  undo();
  undo();
  undo();
  undo();
  EXPECT_EQ(order(), (std::vector<std::string>{a, b, c}));
  (void)title;
}

TEST_F(OverlayModel, ReorderKeepsEveryOtherPair) {
  const std::string m = image("i", 800, 600);
  // t1: a [0,3) a2 [5,8); t2: b [0,3) b2 [5,8); t3: x [5,8)
  const std::string a = add(m, 0)["clipId"], t1 = track_of(a);
  const std::string a2 = add(m, 5 * S, {{"trackId", t1}})["clipId"];
  const std::string b = add(m, 0)["clipId"], t2 = track_of(b);
  const std::string b2 = add(m, 5 * S, {{"trackId", t2}})["clipId"];
  const std::string x = add(m, 5 * S)["clipId"], t3 = track_of(x);
  // Only what shares time counts; t3 is free there and is used.
  Json r = reorder(a, "up");
  EXPECT_EQ(r["layers"], 2);
  EXPECT_EQ(r["layer"], 2);
  EXPECT_EQ(track_of(a), t3);
  // a2 goes between b2 and x: a new track, nobody else moves.
  r = reorder(a2, "up");
  EXPECT_EQ(r["layer"], 2);
  EXPECT_EQ(r["layers"], 3);
  EXPECT_EQ(track_of(b2), t2);
  EXPECT_EQ(track_of(x), t3);
  const auto ids = overlay_ids();
  EXPECT_EQ(ids.size(), 3u);  // t1 became empty and is gone
  EXPECT_EQ(ids[1], track_of(a2));
  EXPECT_EQ(clip(a2).start_fl, 5 * S);
}

TEST_F(OverlayModel, ReorderAtTheLimitAndErrors) {
  const std::string m = image("i", 800, 600);
  const std::string main = append(m);
  std::vector<std::string> c;
  for (int i = 0; i < 10; ++i) c.push_back(add(m, 0)["clipId"]);
  // Alone on its track: works with all ten in use.
  EXPECT_EQ(reorder(c[0], "top")["layer"], 10);
  EXPECT_EQ(overlay_ids().size(), 10u);
  const std::string more = add(m, 5 * S, {{"trackId", track_of(c[1])}})["clipId"];
  fails({{"cmd", "overlay.reorder"}, {"clipId", c[1]}, {"to", "up"}}, AC_ERR_INVALID_STATE, "track_limit");
  fails({{"cmd", "overlay.reorder"}, {"clipId", main}, {"to", "up"}}, AC_ERR_INVALID_ARGUMENT, "not_overlay");
  fails({{"cmd", "overlay.reorder"}, {"clipId", more}, {"to", "left"}}, AC_ERR_INVALID_ARGUMENT, "bad_value");
  fails({{"cmd", "overlay.reorder"}, {"clipId", "c_none"}, {"to", "up"}}, AC_ERR_NOT_FOUND, "clip_not_found");
}

TEST_F(OverlayModel, ReorderAvoidsAHiddenTrack) {
  const std::string m = image("i", 800, 600);
  const std::string a = add(m, 0)["clipId"], b = add(m, 0)["clipId"];
  const std::string far = add(m, 0)["clipId"], t3 = track_of(far);
  ok({{"cmd", "clip.move"}, {"clipId", far}, {"atFl", 10 * S}});
  ok({{"cmd", "track.set_hidden"}, {"trackId", t3}, {"hidden", true}});
  reorder(a, "up");
  EXPECT_NE(track_of(a), t3);
  EXPECT_GT(doc()->find_track_index(track_of(a)), doc()->find_track_index(track_of(b)));
}

// F-031 AC 8.
TEST_F(OverlayModel, CoverTheWholeVideo) {
  const std::string m = image("logo", 400, 400);
  const std::string id = add(m, 2 * S)["clipId"];
  fails({{"cmd", "overlay.cover"}, {"clipId", id}}, AC_ERR_INVALID_STATE, "no_main_clip");
  const std::string main = append(add_video("main", 75 * S));
  const size_t before = undo_depth();
  Json r = ok({{"cmd", "overlay.cover"}, {"clipId", id}});
  EXPECT_EQ(r["durationFl"], 75 * S);
  EXPECT_EQ(clip(id).start_fl, 0);
  EXPECT_EQ(clip(id).duration_fl(), 75 * S);
  EXPECT_EQ(undo_depth(), before + 1);
  undo();
  // Another clip on its track: new track right above, below the others.
  const std::string t1 = track_of(id);
  add(m, 10 * S, {{"trackId", t1}});
  const std::string above = add(m, 10 * S)["trackId"];
  r = ok({{"cmd", "overlay.cover"}, {"clipId", id}});
  EXPECT_EQ(overlay_ids(), (std::vector<std::string>{t1, r["trackId"], above}));
  // The video gets shorter: the project (and its export) ends with it.
  ok({{"cmd", "clip.trim"}, {"clipId", main}, {"edge", "end"}, {"deltaFl", -15 * S}});
  EXPECT_EQ(doc()->duration_fl(), 60 * S);
  EXPECT_EQ(clip(id).duration_fl(), 75 * S);
  const std::string v = add(add_video("v", S), 0)["clipId"];
  fails({{"cmd", "overlay.cover"}, {"clipId", v}}, AC_ERR_INVALID_ARGUMENT, "not_image");
  fails({{"cmd", "overlay.cover"}, {"clipId", main}}, AC_ERR_INVALID_ARGUMENT, "not_overlay");
}

TEST_F(OverlayModel, OpacityAndFrame) {
  const std::string m = image("i", 800, 600);
  const std::string main = append(m), t = text(0, S);
  std::vector<std::string> five;
  for (int i = 0; i < 5; ++i) five.push_back(add(m, 0)["clipId"]);
  size_t before = undo_depth();
  Json r = ok({{"cmd", "clip.set_opacity"}, {"clipIds", five}, {"opacity", 0.333}});
  EXPECT_EQ(r["count"], 5);
  EXPECT_EQ(undo_depth(), before + 1);
  for (const auto& id : five) EXPECT_EQ(object(id)["opacity"], 0.33);
  undo();
  EXPECT_FALSE(object(five[0]).contains("opacity"));
  r = ok({{"cmd", "clip.set_opacity"}, {"clipIds", {main, t}}, {"opacity", 0}});
  EXPECT_EQ(r["count"], 1);
  EXPECT_EQ(r["skipped"], 1);
  EXPECT_EQ(opacity_of(clip(main)), 0);
  EXPECT_EQ(opacity_of(*document_from_json(to_json(*doc())).clip(main)), 0);
  ok({{"cmd", "clip.set_opacity"}, {"clipIds", {main}}, {"opacity", 1}});
  EXPECT_FALSE(clip(main).extra.contains("opacity"));
  fails({{"cmd", "clip.set_opacity"}, {"clipIds", {t}}, {"opacity", 0.5}}, AC_ERR_INVALID_ARGUMENT, "not_visual");
  for (const Json& v : {Json(1.2), Json(-0.1), Json("1"), Json()})
    fails({{"cmd", "clip.set_opacity"}, {"clipIds", {main}}, {"opacity", v}}, AC_ERR_INVALID_ARGUMENT, "bad_value");

  const std::string id = five[0];
  before = undo_depth();
  r = ok({{"cmd", "clip.set_frame"}, {"clipIds", {id, main}}, {"radius", 60}, {"borderColor", "#ffcc00"}});
  EXPECT_EQ(r["count"], 1);
  EXPECT_EQ(r["skipped"], 1);  // main track
  EXPECT_EQ(undo_depth(), before + 1);
  ok({{"cmd", "clip.set_frame"}, {"clipIds", {id}}, {"border", 8}});
  EXPECT_EQ(object(id)["frame"], (Json{{"radius", 60.0}, {"border", 8.0}, {"borderColor", "#FFCC00"}}));
  EXPECT_EQ(document_from_json(to_json(*doc())).clip(id)->extra["frame"], clip(id).extra["frame"]);
  ok({{"cmd", "clip.set_frame"}, {"clipIds", {id}}, {"border", 0}, {"radius", 0}, {"borderColor", "#FFFFFF"}});
  EXPECT_FALSE(clip(id).extra.contains("frame"));
  fails({{"cmd", "clip.set_frame"}, {"clipIds", {main}}, {"radius", 1}}, AC_ERR_INVALID_ARGUMENT, "not_overlay");
  fails({{"cmd", "clip.set_frame"}, {"clipIds", {t}}, {"radius", 1}}, AC_ERR_INVALID_ARGUMENT, "not_visual");
  fails({{"cmd", "clip.set_frame"}, {"clipIds", {id}}}, AC_ERR_INVALID_ARGUMENT, "bad_command");
  for (const Json& f : {Json{{"radius", 201}}, Json{{"border", 20.5}}, Json{{"border", -1}}, Json{{"borderColor", "red"}}, Json{{"radius", "1"}}}) {
    Json c{{"cmd", "clip.set_frame"}, {"clipIds", {id}}};
    c.update(f);
    fails(c, AC_ERR_INVALID_ARGUMENT, "bad_value");
  }
  // A layout of regions has corners of its own.
  ok({{"cmd", "layout.set"}, {"clipId", id}, {"regions", {{{"src", {{"x", 0}, {"y", 0}, {"w", 1}, {"h", 1}}}, {"box", {{"x", 0}, {"y", 0}, {"w", 0.5}, {"h", 0.5}}}}}}});
  fails({{"cmd", "clip.set_frame"}, {"clipIds", {id}}, {"radius", 1}}, AC_ERR_INVALID_ARGUMENT, "not_overlay");
  EXPECT_EQ(ok({{"cmd", "clip.set_opacity"}, {"clipIds", {id}}, {"opacity", 0.5}})["count"], 1);
}

// F-031 AC 7.
TEST_F(OverlayModel, LiftedFromTheMainTrackKeepsItsPlace) {
  const std::string m = add_video("v", 2 * S);
  append(m);
  const std::string mid = append(m);
  append(m);
  ok({{"cmd", "clip.set_transform"}, {"clipId", mid}, {"scale", 1.2}, {"x", 0.1}});
  const std::string o = add(m, 8 * S)["trackId"];
  ok({{"cmd", "clip.move"}, {"clipId", mid}, {"toTrackId", o}, {"atFl", 2 * S}});
  EXPECT_EQ(clip(mid).transform.scale, 1.2);
  EXPECT_EQ(clip(mid).transform.x, 0.1);
  expect_main_packed();
}

}  // namespace
}  // namespace ac::model
