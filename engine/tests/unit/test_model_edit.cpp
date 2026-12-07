// F-008 split/trim/delete/duplicate, F-013 transform, F-003 aspect/fit, F-014 audio.
#include "model_test_util.h"

using namespace ac::model;
using namespace ac::model::testing;

namespace {
class Edit : public ModelTest {};
}  // namespace

// ----------------------------------------------------------------- F-008 split
TEST_F(Edit, SplitAtPlayheadWithoutSelectionSplitsMainClip) {
  const auto a = append(add_video("a", 10 * S));
  ok({{"cmd", "clip.set_volume"}, {"clipIds", {a}}, {"volume", 0.7}});
  ok({{"cmd", "clip.set_transform"}, {"clipId", a}, {"scale", 1.5}, {"x", 0.1}});
  const Json r = ok({{"cmd", "clip.split"}, {"atFl", 4 * S}});
  ASSERT_EQ(r["created"].size(), 1u);
  const std::string b = r["rightId"];
  EXPECT_EQ(main_order(), (std::vector<std::string>{a, b}));
  expect_main_packed();
  EXPECT_EQ(clip(a).duration_fl(), 4 * S);
  EXPECT_EQ(clip(b).duration_fl(), 6 * S);
  // No lost or repeated frame: right source starts where left ends.
  EXPECT_EQ(clip(a).src_out_fl, clip(b).src_in_fl);
  // Both halves keep every attribute.
  EXPECT_DOUBLE_EQ(clip(b).audio.volume, 0.7);
  EXPECT_DOUBLE_EQ(clip(b).transform.scale, 1.5);
  EXPECT_DOUBLE_EQ(clip(b).transform.x, 0.1);
}

TEST_F(Edit, SplitTooCloseToEdgeIsRejected) {
  const auto a = append(add_video("a", 10 * S));
  fails({{"cmd", "clip.split"}, {"clipId", a}, {"atFl", 2 * F30}}, AC_ERR_INVALID_ARGUMENT, "clip_too_short");
  fails({{"cmd", "clip.split"}, {"clipId", a}, {"atFl", 10 * S - 2 * F30}}, AC_ERR_INVALID_ARGUMENT,
        "clip_too_short");
  ok({{"cmd", "clip.split"}, {"clipId", a}, {"atFl", 3 * F30}});  // exactly 0.1 s at 30 fps is allowed
}

TEST_F(Edit, SplitOnBoundaryIsNoOpWithoutUndoStep) {
  append(add_video("a", 4 * S));
  append(add_video("b", 4 * S));
  const size_t depth = session_.undo_depth();
  const int64_t rev = session_.revision();
  const Json r = ok({{"cmd", "clip.split"}, {"atFl", 4 * S}});
  EXPECT_TRUE(r["created"].empty());
  EXPECT_FALSE(r["changed"].get<bool>());
  EXPECT_EQ(session_.undo_depth(), depth);
  EXPECT_EQ(session_.revision(), rev);
}

TEST_F(Edit, SplitHonoursClipSpeed) {
  // F-008 item 1: 2x clip split 5.0 s into the clip -> source cut 10.0 s after its in point.
  Json j = to_json(*doc());
  j["media"] = Json::array({{{"id", "m_1"}, {"kind", "video"}, {"durationFl", 60 * S}, {"hasAudio", true}}});
  j["tracks"][0]["items"] = Json::array({{{"id", "c_fast"}, {"type", "video"}, {"mediaId", "m_1"},
                                          {"srcInFl", 4 * S}, {"srcOutFl", 24 * S},
                                          {"speed", {{"num", 20}, {"den", 10}}}}});
  Session s(document_from_json(j), 7);
  EXPECT_EQ(s.snapshot()->clip("c_fast")->duration_fl(), 10 * S);
  const ExecResult r = s.execute({{"cmd", "clip.split"}, {"clipId", "c_fast"}, {"atFl", 5 * S}});
  ASSERT_EQ(r.code, AC_OK) << r.error;
  const auto d = s.snapshot();
  EXPECT_EQ(d->clip("c_fast")->src_out_fl, 14 * S);
  const Clip* right = d->clip(r.result["rightId"]);
  ASSERT_NE(right, nullptr);
  EXPECT_EQ(right->src_in_fl, 14 * S);
  EXPECT_EQ(right->duration_fl(), 5 * S);
  EXPECT_EQ(right->speed.num, 20);
}

TEST_F(Edit, SplitImageAndOverlayClip) {
  const auto img = insert(add_image("logo"), S, "overlay");
  const Json r = ok({{"cmd", "clip.split"}, {"clipId", img}, {"atFl", 2 * S}});
  const std::string right = r["rightId"];
  EXPECT_EQ(clip(img).duration_fl(), S);
  EXPECT_EQ(clip(right).start_fl, 2 * S);
  EXPECT_EQ(clip(right).duration_fl(), 2 * S);
  EXPECT_EQ(track_of(right), track_of(img));
}

// ------------------------------------------------------------------ F-008 trim
TEST_F(Edit, TrimStartOnMainRipplesFollowingClips) {
  const auto a = append(add_video("a", 10 * S));
  const auto b = append(add_video("b", 5 * S));
  const Json r = ok({{"cmd", "clip.trim"}, {"clipId", a}, {"edge", "start"}, {"deltaFl", 2 * S}});
  EXPECT_EQ(r["appliedDeltaFl"], 2 * S);
  EXPECT_TRUE(r["clamped"].is_null());
  EXPECT_EQ(clip(a).src_in_fl, 2 * S);
  EXPECT_EQ(clip(a).duration_fl(), 8 * S);
  EXPECT_EQ(clip(a).start_fl, 0);
  EXPECT_EQ(clip(b).start_fl, 8 * S);  // shifted left by 2.0 s
  // Extending back is limited by the source start (non-destructive trim).
  const Json back = ok({{"cmd", "clip.trim"}, {"clipId", a}, {"edge", "start"}, {"deltaFl", -5 * S}});
  EXPECT_EQ(back["appliedDeltaFl"], -2 * S);
  EXPECT_EQ(back["clamped"], "source_start");
  EXPECT_EQ(clip(a).duration_fl(), 10 * S);
}

TEST_F(Edit, TrimEndClampsAtSourceEndAndMinimumDuration) {
  const auto a = append(add_video("a", 10 * S));
  const Json r = ok({{"cmd", "clip.trim"}, {"clipId", a}, {"edge", "end"}, {"deltaFl", 5 * S}});
  EXPECT_EQ(r["appliedDeltaFl"], 0);
  EXPECT_EQ(r["clamped"], "source_end");
  EXPECT_FALSE(r["changed"].get<bool>());
  const Json shrink = ok({{"cmd", "clip.trim"}, {"clipId", a}, {"edge", "end"}, {"deltaFl", -20 * S}});
  EXPECT_EQ(shrink["clamped"], "min_duration");
  EXPECT_EQ(clip(a).duration_fl(), 3 * F30);  // 0.1 s at 30 fps
}

TEST_F(Edit, TrimDeltaIsSnappedToFrames) {
  const auto a = append(add_video("a", 10 * S));
  ok({{"cmd", "clip.trim"}, {"clipId", a}, {"edge", "end"}, {"deltaFl", -(F30 + F30 / 3)}});
  EXPECT_EQ(clip(a).duration_fl(), 10 * S - F30);
}

TEST_F(Edit, TrimImageIsFreeBetweenMinimumAndFourHours) {
  const auto img = append(add_image("pic"));
  ok({{"cmd", "clip.trim"}, {"clipId", img}, {"edge", "end"}, {"deltaFl", 600 * S}});
  EXPECT_EQ(clip(img).duration_fl(), 603 * S);
  const Json r = ok({{"cmd", "clip.trim"}, {"clipId", img}, {"edge", "end"}, {"deltaFl", 5 * 3600 * S}});
  EXPECT_EQ(r["clamped"], "max_duration");
  EXPECT_EQ(clip(img).duration_fl(), kMaxStillDurationFl);
  const Json s = ok({{"cmd", "clip.trim"}, {"clipId", img}, {"edge", "start"}, {"deltaFl", 5 * 3600 * S}});
  EXPECT_EQ(s["clamped"], "min_duration");
  EXPECT_EQ(clip(img).duration_fl(), doc()->min_clip_fl());
}

TEST_F(Edit, TrimOnSecondaryTrackStopsAtNeighbours) {
  const auto m = add_video("cam", 20 * S);
  const auto x = ok({{"cmd", "clip.insert"}, {"mediaId", m}, {"atFl", 0}, {"trackType", "overlay"},
                     {"srcOutFl", 4 * S}})["clipId"];
  const auto y = ok({{"cmd", "clip.insert"}, {"mediaId", m}, {"atFl", 6 * S}, {"trackType", "overlay"},
                     {"srcInFl", 10 * S}, {"srcOutFl", 12 * S}})["clipId"];
  ASSERT_EQ(track_of(x), track_of(y));
  const Json r = ok({{"cmd", "clip.trim"}, {"clipId", x}, {"edge", "end"}, {"deltaFl", 5 * S}});
  EXPECT_EQ(r["clamped"], "neighbor");
  EXPECT_EQ(clip(x).end_fl(), 6 * S);
  const Json l = ok({{"cmd", "clip.trim"}, {"clipId", y}, {"edge", "start"}, {"deltaFl", -3 * S}});
  EXPECT_EQ(l["clamped"], "neighbor");
  EXPECT_EQ(clip(y).start_fl, 6 * S);
  // Start-edge trim on a secondary track keeps the end fixed.
  ok({{"cmd", "clip.trim"}, {"clipId", y}, {"edge", "start"}, {"deltaFl", S}});
  EXPECT_EQ(clip(y).start_fl, 7 * S);
  EXPECT_EQ(clip(y).end_fl(), 8 * S);
  EXPECT_EQ(clip(y).src_in_fl, 11 * S);
}

TEST_F(Edit, MinimumClipLengthFollowsProjectFps) {
  // F-008 m1: ceil(0.1 * fps) frames.
  struct Case {
    int64_t num, den, frames;
  };
  for (const Case& c : {Case{24, 1, 3}, Case{25, 1, 3}, Case{30, 1, 3}, Case{50, 1, 5}, Case{60, 1, 6},
                        Case{30000, 1001, 3}}) {
    Document d = make_empty_document("p", "x");
    d.settings.fps = {c.num, c.den};
    EXPECT_EQ(d.min_clip_fl(), ac::core::frame_to_flicks(c.frames, d.settings.fps)) << c.num << "/" << c.den;
  }
}

// ---------------------------------------------------------- F-008 delete/dup
TEST_F(Edit, DeleteOnMainRipplesOnSecondaryLeavesGap) {
  const auto a = append(add_video("a", 3 * S));
  const auto b = append(add_video("b", 4 * S));
  const auto c = append(add_video("c", 5 * S));
  const auto m = add_video("cam", 2 * S);
  const auto x = insert(m, 0, "overlay");
  const auto y = insert(m, 5 * S, "overlay");
  ok({{"cmd", "clip.delete"}, {"clipIds", {b, x}}});
  EXPECT_EQ(main_order(), (std::vector<std::string>{a, c}));
  expect_main_packed();
  EXPECT_EQ(clip(y).start_fl, 5 * S);  // secondary clip did not move
  // Both deletions are one undo step.
  ASSERT_EQ(session_.undo(nullptr), AC_OK);
  EXPECT_EQ(main_order(), (std::vector<std::string>{a, b, c}));
  EXPECT_NE(doc()->clip(x), nullptr);
  // Unknown id: whole command fails, nothing deleted.
  fails({{"cmd", "clip.delete"}, {"clipIds", {a, "c_missing"}}}, AC_ERR_NOT_FOUND, "clip_not_found");
  EXPECT_EQ(main_order().size(), 3u);
}

TEST_F(Edit, DeletingLastMainClipGivesZeroDuration) {
  const auto a = append(add_video("a", 3 * S));
  insert(add_video("cam", 2 * S), 0, "overlay");
  ok({{"cmd", "clip.delete"}, {"clipId", a}});
  EXPECT_EQ(doc()->duration_fl(), 0);  // F-005: main track defines the duration
}

TEST_F(Edit, DuplicateInsertsRightAfterOriginal) {
  const auto a = append(add_video("a", 3 * S));
  const auto b = append(add_video("b", 4 * S));
  ok({{"cmd", "clip.set_volume"}, {"clipId", a}, {"volume", 2.0}});
  const std::string dup = ok({{"cmd", "clip.duplicate"}, {"clipId", a}})["created"][0];
  EXPECT_EQ(main_order(), (std::vector<std::string>{a, dup, b}));
  expect_main_packed();
  EXPECT_DOUBLE_EQ(clip(dup).audio.volume, 2.0);
  EXPECT_EQ(clip(dup).src_in_fl, clip(a).src_in_fl);

  const auto m = add_video("cam", 2 * S);
  const auto x = insert(m, 0, "overlay");
  const auto y = insert(m, 2 * S, "overlay");  // right after x on the same track
  ASSERT_EQ(track_of(x), track_of(y));
  const Json r = ok({{"cmd", "clip.duplicate"}, {"clipId", x}});  // slot after x is taken -> other track
  EXPECT_EQ(r["startFl"], 2 * S);
  EXPECT_NE(r["trackId"], track_of(x));
  const Json r2 = ok({{"cmd", "clip.duplicate"}, {"clipId", y}});  // free after y -> same track
  EXPECT_EQ(r2["trackId"], track_of(y));
  EXPECT_EQ(r2["startFl"], 4 * S);
}

// --------------------------------------------------------------- F-013 transform
TEST_F(Edit, TransformRangesAndPartialUpdates) {
  const auto a = append(add_video("a", 3 * S));
  ok({{"cmd", "clip.set_transform"}, {"clipId", a}, {"scale", 0.1}, {"rotationDeg", -360}, {"flipH", true}});
  ok({{"cmd", "clip.set_transform"}, {"clipId", a}, {"scale", 5.0}});
  EXPECT_DOUBLE_EQ(clip(a).transform.scale, 5.0);
  EXPECT_DOUBLE_EQ(clip(a).transform.rotation_deg, -360);  // untouched by the partial update
  EXPECT_TRUE(clip(a).transform.flip_h);
  fails({{"cmd", "clip.set_transform"}, {"clipId", a}, {"scale", 0.09}}, AC_ERR_INVALID_ARGUMENT,
        "scale_out_of_range");
  fails({{"cmd", "clip.set_transform"}, {"clipId", a}, {"scale", 5.01}}, AC_ERR_INVALID_ARGUMENT,
        "scale_out_of_range");
  fails({{"cmd", "clip.set_transform"}, {"clipId", a}, {"rotationDeg", 361}}, AC_ERR_INVALID_ARGUMENT,
        "rotation_out_of_range");
  // Off-canvas positions are allowed (F-013 edge case), within a sane bound.
  ok({{"cmd", "clip.set_transform"}, {"clipId", a}, {"x", 1.5}, {"y", -2.0}});
  const auto s = insert(add_audio("s", 3 * S), 0, "audio");
  fails({{"cmd", "clip.set_transform"}, {"clipId", s}, {"x", 0.1}}, AC_ERR_INVALID_ARGUMENT, "not_visual");
  ok({{"cmd", "clip.reset_transform"}, {"clipId", a}});
  EXPECT_DOUBLE_EQ(clip(a).transform.scale, 1.0);
  EXPECT_FALSE(clip(a).transform.flip_h);
  EXPECT_DOUBLE_EQ(clip(a).transform.x, 0.0);
}

TEST_F(Edit, CropMinimumFivePercentAndReset) {
  const auto a = append(add_video("a", 3 * S));
  // Facecam 480x270 out of 1920x1080 (F-013 item 4).
  ok({{"cmd", "clip.set_crop"}, {"clipId", a}, {"rect", {{"x", 0.75}, {"y", 0.75}, {"w", 0.25}, {"h", 0.25}}}});
  ASSERT_TRUE(clip(a).transform.crop.has_value());
  EXPECT_DOUBLE_EQ(clip(a).transform.crop->w, 0.25);
  fails({{"cmd", "clip.set_crop"}, {"clipId", a}, {"rect", {{"x", 0}, {"y", 0}, {"w", 0.04}, {"h", 0.5}}}},
        AC_ERR_INVALID_ARGUMENT, "crop_too_small");
  fails({{"cmd", "clip.set_crop"}, {"clipId", a}, {"rect", {{"x", 0.9}, {"y", 0}, {"w", 0.2}, {"h", 0.5}}}},
        AC_ERR_INVALID_ARGUMENT, "crop_out_of_range");
  ok({{"cmd", "clip.set_crop"}, {"clipId", a}, {"rect", nullptr}});
  EXPECT_FALSE(clip(a).transform.crop.has_value());
}

TEST_F(Edit, ApplyTransformToTrackCopiesAllButCrop) {
  const auto a = append(add_video("a", 3 * S));
  const auto b = append(add_video("b", 3 * S));
  const auto c = append(add_image("c"));
  ok({{"cmd", "clip.set_crop"}, {"clipId", b}, {"rect", {{"x", 0}, {"y", 0}, {"w", 0.5}, {"h", 0.5}}}});
  ok({{"cmd", "clip.set_transform"}, {"clipId", a}, {"x", 0.2}, {"scale", 1.3}, {"rotationDeg", 90},
      {"flipV", true}});
  ok({{"cmd", "clip.set_crop"}, {"clipId", a}, {"rect", {{"x", 0.1}, {"y", 0.1}, {"w", 0.3}, {"h", 0.3}}}});
  const size_t depth = session_.undo_depth();
  ok({{"cmd", "clip.apply_transform_to_track"}, {"fromClipId", a}});
  EXPECT_EQ(session_.undo_depth(), depth + 1);  // one undo step (F-013 item 8)
  for (const auto& id : {b, c}) {
    EXPECT_DOUBLE_EQ(clip(id).transform.x, 0.2);
    EXPECT_DOUBLE_EQ(clip(id).transform.scale, 1.3);
    EXPECT_DOUBLE_EQ(clip(id).transform.rotation_deg, 90);
    EXPECT_TRUE(clip(id).transform.flip_v);
  }
  EXPECT_DOUBLE_EQ(clip(b).transform.crop->w, 0.5);  // own crop kept
  EXPECT_FALSE(clip(c).transform.crop.has_value());
}

// ---------------------------------------------------------- F-003 aspect / fit
TEST_F(Edit, AspectChangeKeepsRelativeLayoutAndUndoesInOneStep) {
  const auto a = append(add_video("a", 3 * S));
  ok({{"cmd", "clip.set_fit"}, {"clipIds", {a}}, {"fit", "fill"}});
  ok({{"cmd", "clip.set_transform"}, {"clipId", a}, {"x", -0.25}, {"scale", 1.2}});
  const Json before = to_json(*doc());
  ok({{"cmd", "project.set_aspect"}, {"aspect", "16:9"}});
  EXPECT_EQ(doc()->settings.canvas_w, 1920);
  EXPECT_EQ(doc()->settings.canvas_h, 1080);
  EXPECT_EQ(clip(a).transform.fit, FitMode::Fill);
  EXPECT_DOUBLE_EQ(clip(a).transform.x, -0.25);
  EXPECT_EQ(clip(a).duration_fl(), 3 * S);
  ASSERT_EQ(session_.undo(nullptr), AC_OK);
  EXPECT_EQ(to_json(*doc()), before);
  fails({{"cmd", "project.set_aspect"}, {"aspect", "21:9"}}, AC_ERR_INVALID_ARGUMENT, "unsupported_aspect");
  for (const auto& [aspect, w, h] : {std::tuple{"9:16", 1080, 1920}, std::tuple{"1:1", 1080, 1080},
                                     std::tuple{"4:5", 1080, 1350}}) {
    ok({{"cmd", "project.set_aspect"}, {"aspect", aspect}});
    EXPECT_EQ(doc()->settings.canvas_w, w);
    EXPECT_EQ(doc()->settings.canvas_h, h);
  }
}

TEST_F(Edit, ProjectNameAndFpsValidation) {
  ok({{"cmd", "project.set_name"}, {"name", u8"Dự án 04-12-2026 10:30"}});
  EXPECT_EQ(doc()->name, u8"Dự án 04-12-2026 10:30");
  fails({{"cmd", "project.set_name"}, {"name", "   "}}, AC_ERR_INVALID_ARGUMENT, "invalid_name");
  std::string hundred;
  for (int i = 0; i < 100; ++i) hundred += u8"ữ";  // 100 characters, 300 bytes
  ok({{"cmd", "project.set_name"}, {"name", hundred}});
  fails({{"cmd", "project.set_name"}, {"name", hundred + "x"}}, AC_ERR_INVALID_ARGUMENT, "invalid_name");
  ok({{"cmd", "project.set_fps"}, {"fps", {{"num", 30000}, {"den", 1001}}}});
  fails({{"cmd", "project.set_fps"}, {"fps", {{"num", 0}, {"den", 1}}}}, AC_ERR_INVALID_ARGUMENT,
        "unsupported_fps");
}

// ----------------------------------------------------------------- F-014 audio
TEST_F(Edit, VolumeRangeAndMuteKeepsVolume) {
  const auto a = append(add_video("a", 3 * S));
  const auto b = append(add_video("b", 3 * S));
  ok({{"cmd", "clip.set_volume"}, {"clipIds", {a, b}}, {"volume", 4.0}});  // 400% (F-014)
  EXPECT_DOUBLE_EQ(clip(b).audio.volume, 4.0);
  ASSERT_EQ(session_.undo(nullptr), AC_OK);  // one step for both clips
  EXPECT_DOUBLE_EQ(clip(a).audio.volume, 1.0);
  EXPECT_DOUBLE_EQ(clip(b).audio.volume, 1.0);
  fails({{"cmd", "clip.set_volume"}, {"clipId", a}, {"volume", 4.01}}, AC_ERR_INVALID_ARGUMENT,
        "volume_out_of_range");
  fails({{"cmd", "clip.set_volume"}, {"clipId", a}, {"volume", -0.1}}, AC_ERR_INVALID_ARGUMENT,
        "volume_out_of_range");
  ok({{"cmd", "clip.set_volume"}, {"clipId", a}, {"volume", 0.7}});
  ok({{"cmd", "clip.set_muted"}, {"clipId", a}, {"muted", true}});
  ok({{"cmd", "clip.set_muted"}, {"clipId", a}, {"muted", false}});
  EXPECT_DOUBLE_EQ(clip(a).audio.volume, 0.7);  // back to 70%
  const auto img = append(add_image("i"));
  fails({{"cmd", "clip.set_volume"}, {"clipId", img}, {"volume", 1.0}}, AC_ERR_INVALID_ARGUMENT, "no_audio");
}

TEST_F(Edit, DetachAudioCreatesSyncedAudioClipAndUndoRestores) {
  const auto pre = append(add_video("pre", 2 * S));
  const auto a = append(add_video("a", 8 * S));
  ok({{"cmd", "clip.trim"}, {"clipId", a}, {"edge", "start"}, {"deltaFl", S}});
  ok({{"cmd", "clip.set_volume"}, {"clipId", a}, {"volume", 1.5}});
  const Json r = ok({{"cmd", "clip.detach_audio"}, {"clipId", a}});
  const std::string au = r["clipId"];
  const Clip& audio = clip(au);
  EXPECT_EQ(audio.type, ClipType::Audio);
  EXPECT_EQ(audio.start_fl, clip(a).start_fl);  // 0 frames offset
  EXPECT_EQ(audio.duration_fl(), clip(a).duration_fl());
  EXPECT_EQ(audio.src_in_fl, clip(a).src_in_fl);
  EXPECT_DOUBLE_EQ(audio.audio.volume, 1.5);
  EXPECT_EQ(audio.detached_from, a);
  EXPECT_TRUE(clip(a).audio.detached);
  const int ti = doc()->find_track_index(r["trackId"]);
  EXPECT_EQ(doc()->tracks[static_cast<size_t>(ti)]->type, TrackType::Audio);
  fails({{"cmd", "clip.detach_audio"}, {"clipId", a}}, AC_ERR_INVALID_STATE, "already_detached");
  // Detached audio is independent: moving the video does not move it (F-005 item 7, MVP).
  ok({{"cmd", "clip.move"}, {"clipId", a}, {"toTrackId", "t_main"}, {"atFl", 0}});
  EXPECT_EQ(clip(au).start_fl, 2 * S);
  ok({{"cmd", "clip.move"}, {"clipId", a}, {"toTrackId", "t_main"}, {"atFl", 10 * S}});
  ASSERT_EQ(session_.undo(nullptr), AC_OK);
  ASSERT_EQ(session_.undo(nullptr), AC_OK);
  ASSERT_EQ(session_.undo(nullptr), AC_OK);  // undo the detach
  EXPECT_EQ(doc()->clip(au), nullptr);
  EXPECT_FALSE(clip(a).audio.detached);
  (void)pre;
  const auto silent = append(add_video("silent", 3 * S, /*audio=*/false));
  fails({{"cmd", "clip.detach_audio"}, {"clipId", silent}}, AC_ERR_INVALID_STATE, "no_audio");
}
