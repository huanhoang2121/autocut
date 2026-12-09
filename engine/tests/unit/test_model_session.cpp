// F-006 undo/redo + transactions, revisions, change sets, JSON round-trip.
#include "model_test_util.h"

#include <chrono>
#include <tuple>

using namespace ac::model;
using namespace ac::model::testing;

namespace {
class History : public ModelTest {};
}  // namespace

TEST_F(History, UndoRestoresExactStateAndRedoReappliesIt) {
  const auto a = append(add_video("a", 10 * S));
  const Json before = to_json(*doc());
  ok({{"cmd", "clip.split"}, {"atFl", 4 * S}});
  const Json after = to_json(*doc());
  ASSERT_EQ(session_.undo(nullptr), AC_OK);
  EXPECT_EQ(to_json(*doc()), before);
  ASSERT_EQ(session_.redo(nullptr), AC_OK);
  EXPECT_EQ(to_json(*doc()), after);
  (void)a;
}

TEST_F(History, NewEditClearsRedo) {
  const auto a = append(add_video("a", 10 * S));
  ok({{"cmd", "clip.set_volume"}, {"clipId", a}, {"volume", 0.5}});
  ASSERT_EQ(session_.undo(nullptr), AC_OK);
  EXPECT_TRUE(session_.history_json()["canRedo"].get<bool>());
  ok({{"cmd", "clip.set_volume"}, {"clipId", a}, {"volume", 0.2}});
  EXPECT_FALSE(session_.history_json()["canRedo"].get<bool>());
  std::string err;
  EXPECT_EQ(session_.redo(&err), AC_ERR_INVALID_STATE);
  EXPECT_EQ(err.rfind("nothing_to_redo:", 0), 0u);
}

TEST_F(History, HistoryJsonAndEmptyStacks) {
  Json h = session_.history_json();
  EXPECT_FALSE(h["canUndo"].get<bool>());
  EXPECT_FALSE(h["canRedo"].get<bool>());
  EXPECT_TRUE(h["undoLabel"].is_null());
  EXPECT_EQ(session_.undo(nullptr), AC_ERR_INVALID_STATE);
  append(add_video("a", S));
  h = session_.history_json();
  EXPECT_TRUE(h["canUndo"].get<bool>());
  EXPECT_EQ(h["undoLabel"], "clip.insert");
  EXPECT_EQ(h["depth"], 2);  // media.add + clip.insert
}

TEST_F(History, AtLeastOneHundredStepsAfterOneHundredFiftyEdits) {
  const auto a = append(add_video("a", 10 * S));
  for (int i = 1; i <= 150; ++i) ok({{"cmd", "clip.set_volume"}, {"clipId", a}, {"volume", i / 100.0}});
  EXPECT_GE(session_.undo_depth(), 100u);
  for (int i = 0; i < 100; ++i) ASSERT_EQ(session_.undo(nullptr), AC_OK) << i;
  EXPECT_DOUBLE_EQ(clip(a).audio.volume, 0.50);
  // Memory pressure may shrink the history, never below 30 steps.
  session_.set_max_undo_depth(5);
  EXPECT_GE(session_.undo_depth(), 30u);
}

TEST_F(History, ContinuousGestureIsOneUndoStep) {
  // F-006 item 5: dragging a slider 100% -> 40% creates ONE undo step.
  const auto a = append(add_video("a", 10 * S));
  const size_t depth = session_.undo_depth();
  ASSERT_EQ(session_.begin_transaction(u8"Âm lượng", true, nullptr), AC_OK);
  for (int v = 99; v >= 40; --v) ok({{"cmd", "clip.set_volume"}, {"clipIds", {a}}, {"volume", v / 100.0}});
  EXPECT_DOUBLE_EQ(clip(a).audio.volume, 0.40);  // live value during the gesture
  ASSERT_EQ(session_.commit_transaction(nullptr), AC_OK);
  EXPECT_EQ(session_.undo_depth(), depth + 1);
  EXPECT_EQ(session_.history_json()["undoLabel"], u8"Âm lượng");
  ASSERT_EQ(session_.undo(nullptr), AC_OK);
  EXPECT_DOUBLE_EQ(clip(a).audio.volume, 1.0);
}

TEST_F(History, EmptyTransactionCreatesNoUndoStep) {
  append(add_video("a", 10 * S));
  const size_t depth = session_.undo_depth();
  const int64_t rev = session_.revision();
  ASSERT_EQ(session_.begin_transaction("nothing", true, nullptr), AC_OK);
  ASSERT_EQ(session_.commit_transaction(nullptr), AC_OK);
  EXPECT_EQ(session_.undo_depth(), depth);
  EXPECT_EQ(session_.revision(), rev);
  // A transaction whose commands end where they started is empty too.
  const auto a = session_.snapshot()->main_track().items[0]->id;
  ASSERT_EQ(session_.begin_transaction("there and back", true, nullptr), AC_OK);
  ok({{"cmd", "clip.set_volume"}, {"clipIds", {a}}, {"volume", 0.5}});
  ok({{"cmd", "clip.set_volume"}, {"clipIds", {a}}, {"volume", 1.0}});
  ASSERT_EQ(session_.commit_transaction(nullptr), AC_OK);
  EXPECT_EQ(session_.undo_depth(), depth);
  EXPECT_NE(session_.history_json()["undoLabel"], "there and back");
}

TEST_F(History, PersistedStateInsideTransactionIsTheStartingPoint) {
  const auto a = append(add_video("a", 10 * S));
  const ac::model::SessionState before = session_.state();
  ASSERT_EQ(session_.begin_transaction("gesture", true, nullptr), AC_OK);
  ok({{"cmd", "clip.set_volume"}, {"clipIds", {a}}, {"volume", 0.3}});
  ok({{"cmd", "clip.set_volume"}, {"clipIds", {a}}, {"volume", 0.2}});
  const ac::model::SessionState mid = session_.state();
  EXPECT_EQ(mid.doc, before.doc);  // autosave never sees a half-done gesture
  EXPECT_EQ(mid.revision, before.revision);
  EXPECT_GT(session_.revision(), before.revision);  // while the UI sees the live value
  ASSERT_EQ(session_.commit_transaction(nullptr), AC_OK);
  const ac::model::SessionState after = session_.state();
  EXPECT_EQ(after.revision, session_.revision());
  EXPECT_DOUBLE_EQ(after.doc->main_track().items[0]->audio.volume, 0.2);
}

TEST_F(History, CoalescedDragReplacesPreviousCommand) {
  const auto a = append(add_video("a", 2 * S));
  const auto b = append(add_video("b", 2 * S));
  const auto c = append(add_video("c", 2 * S));
  ASSERT_EQ(session_.begin_transaction("drag", true, nullptr), AC_OK);
  // Absolute positions while dragging C to the left, then back to where it was.
  ok({{"cmd", "clip.move"}, {"clipId", c}, {"atFl", 2 * S}});
  EXPECT_EQ(main_order(), (std::vector<std::string>{a, c, b}));
  ok({{"cmd", "clip.move"}, {"clipId", c}, {"atFl", 0}});
  EXPECT_EQ(main_order(), (std::vector<std::string>{c, a, b}));
  ok({{"cmd", "clip.move"}, {"clipId", c}, {"atFl", 4 * S}});
  EXPECT_EQ(main_order(), (std::vector<std::string>{a, b, c}));
  const size_t depth = session_.undo_depth();
  ASSERT_EQ(session_.commit_transaction(nullptr), AC_OK);
  EXPECT_EQ(session_.undo_depth(), depth);  // ended where it started: no step
}

TEST_F(History, CoalescedTrimUsesCumulativeDelta) {
  const auto a = append(add_video("a", 10 * S));
  ASSERT_EQ(session_.begin_transaction("trim", true, nullptr), AC_OK);
  for (int i = 1; i <= 5; ++i)
    ok({{"cmd", "clip.trim"}, {"clipId", a}, {"edge", "end"}, {"deltaFl", -i * S}});
  ASSERT_EQ(session_.commit_transaction(nullptr), AC_OK);
  EXPECT_EQ(clip(a).duration_fl(), 5 * S);  // replaced, not accumulated (would be -15 s)
}

TEST_F(History, BatchTransactionOfDifferentCommandsIsOneStep) {
  const auto a = append(add_video("a", 10 * S));
  const size_t depth = session_.undo_depth();
  const Json before = to_json(*doc());
  ASSERT_EQ(session_.begin_transaction("batch", false, nullptr), AC_OK);
  ok({{"cmd", "clip.set_volume"}, {"clipId", a}, {"volume", 2.0}});
  ok({{"cmd", "clip.split"}, {"atFl", 5 * S}});
  ok({{"cmd", "project.set_aspect"}, {"aspect", "1:1"}});
  ASSERT_EQ(session_.commit_transaction(nullptr), AC_OK);
  EXPECT_EQ(session_.undo_depth(), depth + 1);
  ASSERT_EQ(session_.undo(nullptr), AC_OK);
  EXPECT_EQ(to_json(*doc()), before);
}

TEST_F(History, RollbackRestoresStateAndUndoIsBlockedDuringGesture) {
  const auto a = append(add_video("a", 10 * S));
  const Json before = to_json(*doc());
  const int64_t rev = session_.revision();
  ASSERT_EQ(session_.begin_transaction("drag", true, nullptr), AC_OK);
  ok({{"cmd", "clip.trim"}, {"clipId", a}, {"edge", "end"}, {"deltaFl", -3 * S}});
  std::string err;
  EXPECT_EQ(session_.undo(&err), AC_ERR_INVALID_STATE);
  EXPECT_EQ(err.rfind("transaction_active:", 0), 0u);
  EXPECT_EQ(session_.begin_transaction("again", false, nullptr), AC_ERR_INVALID_STATE);
  ASSERT_EQ(session_.rollback_transaction(nullptr), AC_OK);  // e.g. drag interrupted by a call
  EXPECT_EQ(to_json(*doc()), before);
  EXPECT_GT(session_.revision(), rev);  // two changes: trim + rollback
  EXPECT_EQ(session_.commit_transaction(nullptr), AC_ERR_INVALID_STATE);
  EXPECT_EQ(session_.rollback_transaction(nullptr), AC_ERR_INVALID_STATE);
}

TEST_F(History, UiStateIsNotUndoableAndDoesNotBumpRevision) {
  append(add_video("a", 10 * S));
  const int64_t rev = session_.revision();
  const size_t depth = session_.undo_depth();
  ok({{"cmd", "project.set_ui_state"}, {"playheadFl", 3 * S}, {"zoom", 2.5}});
  EXPECT_EQ(session_.ui().playhead_fl, 3 * S);
  EXPECT_DOUBLE_EQ(session_.ui().zoom, 2.5);
  EXPECT_EQ(session_.revision(), rev);
  EXPECT_EQ(session_.undo_depth(), depth);
}

TEST_F(History, SnapshotsAreImmutableAndShareUntouchedClips) {
  const auto a = append(add_video("a", 10 * S));
  const auto b = append(add_video("b", 10 * S));
  const DocumentPtr snap = doc();
  ok({{"cmd", "clip.set_volume"}, {"clipId", b}, {"volume", 0.1}});
  EXPECT_DOUBLE_EQ(snap->clip(b)->audio.volume, 1.0);  // export snapshot unaffected (F-006 edge)
  EXPECT_EQ(snap->clip(a), doc()->clip(a));            // structural sharing
  EXPECT_NE(snap->clip(b), doc()->clip(b));
}

TEST_F(History, ListenerReceivesRevisionAndChangedIds) {
  std::vector<std::pair<int64_t, ChangeSet>> events;
  session_.set_listener([&](int64_t rev, const ChangeSet& cs) { events.emplace_back(rev, cs); });
  const auto a = append(add_video("a", 10 * S));
  const auto b = append(add_video("b", 10 * S));
  events.clear();
  ok({{"cmd", "clip.set_volume"}, {"clipId", b}, {"volume", 0.3}});
  ASSERT_EQ(events.size(), 1u);
  EXPECT_EQ(events[0].first, session_.revision());
  const auto& changed = events[0].second.changed;
  EXPECT_NE(std::find(changed.begin(), changed.end(), b), changed.end());
  EXPECT_EQ(std::find(changed.begin(), changed.end(), a), changed.end());
  EXPECT_FALSE(events[0].second.structure);
  events.clear();
  ok({{"cmd", "clip.delete"}, {"clipId", a}});
  ASSERT_EQ(events.size(), 1u);
  EXPECT_EQ(events[0].second.removed, std::vector<std::string>{a});
  // b moved to 0: it is reported as changed.
  const auto& ch2 = events[0].second.changed;
  EXPECT_NE(std::find(ch2.begin(), ch2.end(), b), ch2.end());
  events.clear();
  ok({{"cmd", "project.set_aspect"}, {"aspect", "16:9"}});
  ASSERT_EQ(events.size(), 1u);
  EXPECT_TRUE(events[0].second.structure);
  EXPECT_EQ(events[0].second.changed, std::vector<std::string>{"project"});
  events.clear();
  ok({{"cmd", "clip.set_volume"}, {"clipId", b}, {"volume", 0.3}});  // same value: no event
  EXPECT_TRUE(events.empty());
}

TEST_F(History, QueriesReturnObjectsAndErrors) {
  const auto a = append(add_video("a", 10 * S));
  Json out;
  ac_result code = AC_OK;
  std::string err;
  ASSERT_TRUE(session_.query("object:" + a, &out, &code, &err));
  EXPECT_EQ(out["id"], a);
  EXPECT_EQ(out["trackId"], "t_main");
  EXPECT_EQ(out["durationFl"], 10 * S);
  ASSERT_TRUE(session_.query("summary", &out, &code, &err));
  EXPECT_EQ(out["clipCount"], 1);
  EXPECT_EQ(out["durationFl"], 10 * S);
  ASSERT_TRUE(session_.query("track:t_main", &out, &code, &err));
  EXPECT_EQ(out["items"].size(), 1u);
  ASSERT_TRUE(session_.query("media", &out, &code, &err));
  EXPECT_EQ(out.size(), 1u);
  ASSERT_TRUE(session_.query("project", &out, &code, &err));
  EXPECT_EQ(out["format"], "autocut.project");
  EXPECT_TRUE(out.contains("ui"));
  EXPECT_FALSE(session_.query("object:c_nope", &out, &code, &err));
  EXPECT_EQ(code, AC_ERR_NOT_FOUND);
  EXPECT_FALSE(session_.query("everything", &out, &code, &err));
  EXPECT_EQ(code, AC_ERR_INVALID_ARGUMENT);
}

TEST_F(History, DocumentJsonRoundTripPreservesUnknownFields) {
  const auto a = append(add_video("a", 10 * S));
  ok({{"cmd", "clip.set_crop"}, {"clipId", a}, {"rect", {{"x", 0.1}, {"y", 0.2}, {"w", 0.3}, {"h", 0.4}}}});
  Json j = to_json(*doc());
  j["futureField"] = {{"k", 1}};
  j["tracks"][0]["items"][0]["muteRegions"] = Json::array({{{"srcStartFl", 1}, {"srcEndFl", 2}}});
  j["tracks"][0]["items"][0]["layout"] = {{"preset", "split"}};
  const Document d = document_from_json(j);
  const Json again = to_json(d);
  EXPECT_EQ(again, j);
}

TEST_F(History, DocumentFromJsonValidates) {
  Json base = to_json(*doc());
  Json j = base;
  j["tracks"] = Json::array();
  EXPECT_THROW(document_from_json(j), SchemaError);
  j = base;
  j["tracks"][0]["type"] = "overlay";
  EXPECT_THROW(document_from_json(j), SchemaError);
  j = base;
  j["tracks"][0]["items"] = Json::array({{{"id", "c_1"}, {"type", "video"}, {"mediaId", "m_missing"}}});
  EXPECT_THROW(document_from_json(j), SchemaError);
  j = base;
  j["settings"]["aspect"] = "2:3";
  EXPECT_THROW(document_from_json(j), SchemaError);
  // Main track positions are normalised (gap-free) on load.
  j = base;
  j["media"] = Json::array({{{"id", "m_1"}, {"kind", "video"}, {"durationFl", 10 * S}}});
  j["tracks"][0]["items"] = Json::array(
      {{{"id", "c_1"}, {"type", "video"}, {"mediaId", "m_1"}, {"startFl", 5 * S}, {"srcOutFl", 2 * S}},
       {{"id", "c_2"}, {"type", "video"}, {"mediaId", "m_1"}, {"startFl", 99 * S}, {"srcOutFl", 3 * S}}});
  const Document d = document_from_json(j);
  EXPECT_EQ(d.clip("c_1")->start_fl, 0);
  EXPECT_EQ(d.clip("c_2")->start_fl, 2 * S);
}

TEST_F(History, TwoHundredClipEditsStayFast) {
  // F-008 item 5 budget is 300 ms end-to-end; the model must be a small part.
  const auto m = add_video("a", 4 * 3600 * S);
  for (int i = 0; i < 200; ++i) {
    ok({{"cmd", "clip.insert"}, {"mediaId", m}, {"srcInFl", i * 10 * S}, {"srcOutFl", i * 10 * S + 5 * S}});
  }
  ASSERT_EQ(doc()->main_track().items.size(), 200u);
  const auto t0 = std::chrono::steady_clock::now();
  constexpr int kOps = 100;
  for (int i = 0; i < kOps; ++i) {
    const std::string id = doc()->main_track().items[100]->id;
    ok({{"cmd", "clip.trim"}, {"clipId", id}, {"edge", "end"}, {"deltaFl", (i % 2 ? 1 : -1) * S}});
  }
  const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
  std::cout << "[ perf     ] 200-clip project: " << ms / kOps << " ms per trim (incl. ripple + diff)\n";
  EXPECT_LT(ms / kOps, 50.0);
}
