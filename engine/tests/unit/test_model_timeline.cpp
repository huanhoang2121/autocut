// F-005 (timeline, tracks, drag/drop), F-002 insert rules, media pool.
#include "model_test_util.h"

using namespace ac::model;
using namespace ac::model::testing;

namespace {
class Timeline : public ModelTest {};
}  // namespace

TEST_F(Timeline, NewProjectHasOnlyMainTrackAndZeroDuration) {
  ASSERT_EQ(doc()->tracks.size(), 1u);
  EXPECT_EQ(doc()->tracks[0]->type, TrackType::Main);
  EXPECT_EQ(doc()->duration_fl(), 0);
  EXPECT_EQ(session_.revision(), 0);
}

TEST_F(Timeline, MediaAddDeduplicatesByFingerprint) {
  const std::string a = add_video("fpA", 10 * S);
  const Json again = ok({{"cmd", "media.add"}, {"locator", "E:/copy.mp4"}, {"probe", video_probe("fpA", 10 * S)}});
  EXPECT_EQ(again["mediaId"], a);
  EXPECT_TRUE(again["existing"].get<bool>());
  EXPECT_FALSE(again["changed"].get<bool>());
  EXPECT_EQ(doc()->media.size(), 1u);
  fails({{"cmd", "media.add"}, {"locator", "x"}, {"probe", Json{{"durationFl", S}}}}, AC_ERR_UNSUPPORTED_FORMAT,
        "no_streams");
}

TEST_F(Timeline, MediaRelinkChecksDurationWithinTenthOfSecond) {
  const std::string m = add_video("fpA", 10 * S);
  ok({{"cmd", "media.relink"}, {"mediaId", m}, {"locator", "F:/moved.mp4"},
      {"probe", video_probe("fpA2", 10 * S + S / 20)}});
  EXPECT_EQ(doc()->find_media(m)->locator["absolute"], "F:/moved.mp4");
  fails({{"cmd", "media.relink"}, {"mediaId", m}, {"locator", "F:/other.mp4"},
         {"probe", video_probe("fpB", 10 * S + S / 5)}},
        AC_ERR_INVALID_ARGUMENT, "duration_mismatch");
}

TEST_F(Timeline, AppendToMainTrackIsGapFreeAndFrameAligned) {
  const auto a = append(add_video("a", 10 * S));
  const auto b = append(add_video("b", 5 * S + 7));  // not frame aligned: floored to whole frames
  const auto c = append(add_video("c", 3 * S));
  EXPECT_EQ(main_order(), (std::vector<std::string>{a, b, c}));
  expect_main_packed();
  EXPECT_EQ(clip(b).duration_fl(), 5 * S);
  EXPECT_EQ(doc()->duration_fl(), 18 * S);
  EXPECT_EQ(clip(a).transform.fit, FitMode::Fit);  // F-003 item 2: default fit
}

TEST_F(Timeline, ImageDefaultsToThreeSecondsAndAudioGoesToAudioTrack) {
  const auto img = append(add_image("img"));
  EXPECT_EQ(clip(img).type, ClipType::Image);
  EXPECT_EQ(clip(img).duration_fl(), 3 * S);
  const auto music = ok({{"cmd", "clip.insert"}, {"mediaId", add_audio("song", 60 * S)}, {"atFl", 0}});
  EXPECT_EQ(clip(music["clipId"]).type, ClipType::Audio);
  const int ti = doc()->find_track_index(music["trackId"]);
  ASSERT_GT(ti, 0);
  EXPECT_EQ(doc()->tracks[static_cast<size_t>(ti)]->type, TrackType::Audio);
  fails({{"cmd", "clip.insert"}, {"mediaId", add_audio("song2", S)}, {"trackId", "t_main"}},
        AC_ERR_INVALID_ARGUMENT, "track_type_mismatch");
}

TEST_F(Timeline, MediaShorterThanMinimumIsRejected) {
  fails({{"cmd", "clip.insert"}, {"mediaId", add_video("tiny", 2 * F30)}}, AC_ERR_INVALID_ARGUMENT,
        "clip_too_short");
}

TEST_F(Timeline, InsertIntoMainSnapsToNearestBoundary) {
  const auto a = append(add_video("a", 10 * S));
  const auto b = append(add_video("b", 5 * S));
  const auto d = ok({{"cmd", "clip.insert"}, {"mediaId", add_video("d", 2 * S)}, {"atFl", 11 * S}})["clipId"];
  EXPECT_EQ(main_order(), (std::vector<std::string>{a, d, b}));
  expect_main_packed();
}

TEST_F(Timeline, InsertManyKeepsSelectionOrder) {
  const auto m1 = add_video("1", 2 * S), m2 = add_video("2", 3 * S), m3 = add_image("3");
  const Json r = ok({{"cmd", "clip.insert_many"},
                     {"items", Json::array({{{"mediaId", m1}}, {{"mediaId", m2}}, {{"mediaId", m3}}})}});
  ASSERT_EQ(r["created"].size(), 3u);
  EXPECT_EQ(main_order(), (std::vector<std::string>{r["created"][0], r["created"][1], r["created"][2]}));
  expect_main_packed();
  // One undo step for the whole batch (F-006 item 6).
  ASSERT_EQ(session_.undo(nullptr), AC_OK);
  EXPECT_TRUE(main_order().empty());
}

TEST_F(Timeline, ReorderMainTrackKeepsTotalDuration) {
  // F-005 item 3: A, B, C -> drag C before A -> C, A, B, no gap, same total.
  const auto a = append(add_video("a", 4 * S));
  const auto b = append(add_video("b", 5 * S));
  const auto c = append(add_video("c", 6 * S));
  const int64_t total = doc()->duration_fl();
  ok({{"cmd", "clip.move"}, {"clipId", c}, {"toTrackId", "t_main"}, {"atFl", 0}});
  EXPECT_EQ(main_order(), (std::vector<std::string>{c, a, b}));
  expect_main_packed();
  EXPECT_EQ(doc()->duration_fl(), total);
  // Moving onto its own place is a no-op (no undo step, no revision).
  const int64_t rev = session_.revision();
  const Json r = ok({{"cmd", "clip.move"}, {"clipId", c}, {"atFl", 0}});
  EXPECT_FALSE(r["changed"].get<bool>());
  EXPECT_EQ(session_.revision(), rev);
}

TEST_F(Timeline, SecondaryTrackMoveKeepsDurationAndCutPoints) {
  const auto m = add_video("cam", 30 * S);
  const auto x = insert(m, 2 * S, "overlay");
  const Clip before = clip(x);
  ok({{"cmd", "clip.move"}, {"clipId", x}, {"atFl", 7 * S + 3}});  // snapped to the frame grid
  EXPECT_EQ(clip(x).start_fl, 7 * S);
  EXPECT_EQ(clip(x).duration_fl(), before.duration_fl());
  EXPECT_EQ(clip(x).src_in_fl, before.src_in_fl);
  ok({{"cmd", "clip.move"}, {"clipId", x}, {"atFl", -5 * S}});  // never before 0
  EXPECT_EQ(clip(x).start_fl, 0);
}

TEST_F(Timeline, OverlappingDropGoesToAnotherTrackNeverOverwrites) {
  const auto m = add_video("cam", 10 * S);
  const auto x = insert(m, 0, "overlay");
  const std::string overlay1 = track_of(x);
  const auto y = insert(m, 2 * S, "overlay");  // would overlap x -> new overlay track
  EXPECT_NE(track_of(y), overlay1);
  EXPECT_EQ(clip(x).start_fl, 0);  // untouched
  // Dragging y onto x's track at an overlapping time keeps it off that track.
  ok({{"cmd", "clip.move"}, {"clipId", y}, {"toTrackId", overlay1}, {"atFl", 5 * S}});
  EXPECT_NE(track_of(y), overlay1);
  // A free slot on that track is accepted.
  ok({{"cmd", "clip.move"}, {"clipId", y}, {"toTrackId", overlay1}, {"atFl", 10 * S}});
  EXPECT_EQ(track_of(y), overlay1);
}

TEST_F(Timeline, OverlayToMainAndBack) {
  const auto a = append(add_video("a", 4 * S));
  const auto b = append(add_video("b", 4 * S));
  const auto x = insert(add_video("x", 2 * S), 0, "overlay");
  ok({{"cmd", "clip.move"}, {"clipId", x}, {"toTrackId", "t_main"}, {"atFl", 4 * S + 10}});
  EXPECT_EQ(main_order(), (std::vector<std::string>{a, x, b}));
  expect_main_packed();
  // Back to an overlay track: main ripples closed.
  const auto ov = ok({{"cmd", "clip.insert"}, {"mediaId", add_video("y", 2 * S)}, {"atFl", 20 * S},
                      {"trackType", "overlay"}})["trackId"];
  ok({{"cmd", "clip.move"}, {"clipId", x}, {"toTrackId", ov}, {"atFl", S}});
  EXPECT_EQ(main_order(), (std::vector<std::string>{a, b}));
  expect_main_packed();
  EXPECT_EQ(clip(x).start_fl, S);
  // Audio clips cannot go to video tracks.
  const auto s = insert(add_audio("s", 5 * S), 0, "audio");
  fails({{"cmd", "clip.move"}, {"clipId", s}, {"toTrackId", "t_main"}, {"atFl", 0}}, AC_ERR_INVALID_ARGUMENT,
        "track_type_mismatch");
}

TEST_F(Timeline, MoveManyKeepsRelativeDistances) {
  const auto m = add_video("cam", 3 * S);
  const auto x = insert(m, 1 * S, "overlay");
  const auto y = insert(m, 5 * S, "overlay");
  ASSERT_EQ(track_of(x), track_of(y));
  ok({{"cmd", "clip.move_many"}, {"clipIds", {x, y}}, {"deltaFl", 2 * S}});
  EXPECT_EQ(clip(x).start_fl, 3 * S);
  EXPECT_EQ(clip(y).start_fl, 7 * S);
  // Delta that would push the group before 0 is clamped for the whole group.
  const Json r = ok({{"cmd", "clip.move_many"}, {"clipIds", {x, y}}, {"deltaFl", -10 * S}});
  EXPECT_EQ(r["appliedDeltaFl"], -3 * S);
  EXPECT_EQ(clip(x).start_fl, 0);
  EXPECT_EQ(clip(y).start_fl, 4 * S);
  ASSERT_EQ(session_.undo(nullptr), AC_OK);
  EXPECT_EQ(clip(x).start_fl, 3 * S);
}

TEST_F(Timeline, MoveManyOnMainTrackMovesBlockInOrder) {
  const auto a = append(add_video("a", 2 * S));
  const auto b = append(add_video("b", 2 * S));
  const auto c = append(add_video("c", 2 * S));
  const auto d = append(add_video("d", 2 * S));
  ok({{"cmd", "clip.move_many"}, {"clipIds", {d, c}}, {"deltaFl", -4 * S}});  // block [c,d] to start 0
  EXPECT_EQ(main_order(), (std::vector<std::string>{c, d, a, b}));
  expect_main_packed();
}

TEST_F(Timeline, OverlayTrackLimitIsTen) {
  const auto m = add_video("cam", 10 * S);
  for (int i = 0; i < kMaxOverlayTracks; ++i) insert(m, 0, "overlay");
  fails({{"cmd", "clip.insert"}, {"mediaId", m}, {"atFl", 0}, {"trackType", "overlay"}}, AC_ERR_INVALID_STATE,
        "track_limit");
  // A free time range still fits on an existing track.
  insert(m, 20 * S, "overlay");
}

TEST_F(Timeline, TrackMuteAndHideAreUndoable) {
  ok({{"cmd", "track.set_muted"}, {"trackId", "t_main"}, {"muted", true}});
  ok({{"cmd", "track.set_hidden"}, {"trackId", "t_main"}, {"hidden", true}});
  EXPECT_TRUE(doc()->main_track().muted);
  EXPECT_TRUE(doc()->main_track().hidden);
  ASSERT_EQ(session_.undo(nullptr), AC_OK);
  EXPECT_FALSE(doc()->main_track().hidden);
  fails({{"cmd", "track.set_muted"}, {"trackId", "t_nope"}, {"muted", true}}, AC_ERR_NOT_FOUND, "track_not_found");
}

TEST_F(Timeline, UnknownAndMalformedCommands) {
  fails({{"cmd", "clip.explode"}}, AC_ERR_NOT_IMPLEMENTED, "unknown_command");
  fails({{"nocmd", 1}}, AC_ERR_INVALID_ARGUMENT, "bad_command");
  fails({{"cmd", "clip.trim"}, {"clipId", "c_x"}, {"edge", "start"}, {"deltaFl", "1"}}, AC_ERR_INVALID_ARGUMENT,
        "bad_command");
  const ExecResult r = session_.execute_json("{not json");
  EXPECT_EQ(r.code, AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(r.error.rfind("bad_json:", 0), 0u);
}
