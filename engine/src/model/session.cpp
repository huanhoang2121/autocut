#include "model/session.h"

#include "model/captions.h"

#include <algorithm>
#include <map>

#include "model/editor.h"
#include "model/json_io.h"
#include "model/motion.h"
#include "model/auto_volume.h"
#include "model/mutes.h"
#include "model/subclips.h"
#include "model/volume_curve.h"

namespace ac::model {

Json ChangeSet::to_json() const {
  return Json{{"changed", changed}, {"removed", removed}, {"structure", structure}};
}

ChangeSet diff_documents(const Document& before, const Document& after) {
  ChangeSet cs;
  if (&before == &after) return cs;
  if (before.name != after.name || to_json(before.settings) != to_json(after.settings) ||
      before.extra != after.extra || before.id != after.id || before.highlight != after.highlight) {
    cs.changed.push_back("project");
  }
  if (to_json(before.settings) != to_json(after.settings)) cs.structure = true;

  // Tracks: structure flag when the id sequence differs.
  std::vector<Id> ids_before, ids_after;
  for (const auto& t : before.tracks) ids_before.push_back(t->id);
  for (const auto& t : after.tracks) ids_after.push_back(t->id);
  if (ids_before != ids_after) cs.structure = true;

  std::map<Id, const void*> old_objects;  // id -> object pointer
  for (const auto& m : before.media) old_objects[m->id] = m.get();
  for (const auto& t : before.tracks) {
    old_objects[t->id] = t.get();
    for (const auto& c : t->items) old_objects[c->id] = c.get();
  }
  std::map<Id, bool> seen;
  auto visit = [&](const Id& id, const void* ptr, const std::function<bool()>& same_as_old) {
    seen[id] = true;
    const auto it = old_objects.find(id);
    if (it == old_objects.end() || (it->second != ptr && !same_as_old())) cs.changed.push_back(id);
  };
  std::map<Id, const MediaRef*> old_media;
  for (const auto& m : before.media) old_media[m->id] = m.get();
  std::map<Id, const Clip*> old_clips;
  std::map<Id, const Track*> old_tracks;
  for (const auto& t : before.tracks) {
    old_tracks[t->id] = t.get();
    for (const auto& c : t->items) old_clips[c->id] = c.get();
  }
  for (const auto& m : after.media) {
    visit(m->id, m.get(), [&] {
      const auto o = old_media.find(m->id);
      return o != old_media.end() && to_json(*o->second) == to_json(*m);
    });
  }
  for (const auto& t : after.tracks) {
    visit(t->id, t.get(), [&] {
      const auto o = old_tracks.find(t->id);
      return o != old_tracks.end() && same_track(*o->second, *t);
    });
    for (const auto& c : t->items) {
      visit(c->id, c.get(), [&] {
        const auto o = old_clips.find(c->id);
        return o != old_clips.end() && same_clip(*o->second, *c);
      });
    }
  }
  for (const Subclip& s : after.subclips) {
    const auto o = std::find_if(before.subclips.begin(), before.subclips.end(), [&](const Subclip& b) { return b.id == s.id; });
    if (o == before.subclips.end() || !same_subclip(*o, s)) cs.changed.push_back(s.id);
  }
  for (const Subclip& s : before.subclips) {
    if (std::none_of(after.subclips.begin(), after.subclips.end(), [&](const Subclip& a) { return a.id == s.id; }))
      cs.removed.push_back(s.id);
  }
  for (const auto& [id, ptr] : old_objects)
    if (!seen.count(id)) cs.removed.push_back(id);
  return cs;
}

Session::Session(Document doc, uint64_t id_seed)
    : current_(std::make_shared<const Document>(std::move(doc))), ids_(id_seed) {}

void Session::set_listener(ChangeListener listener) {
  std::lock_guard<std::mutex> lock(mutex_);
  listener_ = std::move(listener);
}

std::optional<ChangeSet> Session::set_current_locked(DocumentPtr next) {
  if (next == current_) return std::nullopt;
  ChangeSet cs = diff_documents(*current_, *next);
  current_ = std::move(next);
  ++revision_;
  return cs;
}

void Session::publish(const std::optional<ChangeSet>& changes, int64_t revision) {
  if (!changes) return;
  ChangeListener listener;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    listener = listener_;
  }
  if (listener) listener(revision, *changes);
}

void Session::push_step_locked(Step step) {
  undo_.push_back(std::move(step));
  redo_.clear();
  while (undo_.size() > static_cast<size_t>(max_depth_)) undo_.pop_front();
}

ExecResult Session::execute_json(const std::string& command_json) {
  Json cmd;
  try {
    cmd = Json::parse(command_json);
  } catch (const nlohmann::json::parse_error& e) {
    ExecResult r;
    r.code = AC_ERR_INVALID_ARGUMENT;
    r.error = std::string("bad_json: ") + e.what();
    return r;
  }
  return execute(cmd);
}

ExecResult Session::execute(const Json& command) {
  ExecResult r;
  std::optional<ChangeSet> changes;
  int64_t rev = 0;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    if (is_ui_command(command)) {
      // Not part of the document history (F-006): playhead/zoom only.
      try {
        if (command.contains("playheadFl")) ui_.playhead_fl = std::max<int64_t>(0, command.at("playheadFl").get<int64_t>());
        if (command.contains("zoom")) ui_.zoom = command.at("zoom").get<double>();
        ++ui_seq_;
      } catch (const nlohmann::json::exception&) {
        r.code = AC_ERR_INVALID_ARGUMENT;
        r.error = "bad_command: playheadFl must be an integer, zoom a number";
        return r;
      }
      r.result = Json{{"ok", true}, {"revision", revision_}, {"changed", false}};
      return r;
    }

    if (command.is_object() && is_export_record_command(command.value("cmd", std::string()))) {
      try {
        ui_.subclip_exports = apply_export_record(*current_, ui_.subclip_exports, command);
        ++ui_seq_;
      } catch (const CommandError& e) {
        r.code = e.code();
        r.error = e.what();
        return r;
      } catch (const nlohmann::json::exception& e) {
        r.code = AC_ERR_INVALID_ARGUMENT;
        r.error = std::string("bad_command: ") + e.what();
        return r;
      }
      r.result = Json{{"ok", true}, {"revision", revision_}, {"changed", false}};
      return r;
    }

    // Base version for this command: in a coalescing transaction a command with
    // the same key as the previous one replaces it (applies to the state before it).
    DocumentPtr base = current_;
    std::string key;
    bool replacing = false;
    if (tx_ && tx_->coalesce) {
      key = coalesce_key(command);
      if (!tx_->last_key.empty() && key == tx_->last_key) {
        base = tx_->before_last;
        replacing = true;
      }
    }
    CommandOutcome out;
    try {
      out = apply_command(base, command, ids_);
    } catch (const CommandError& e) {
      r.code = e.code();
      r.error = e.what();
      r.result = e.data();
      return r;
    } catch (const nlohmann::json::exception& e) {
      r.code = AC_ERR_INVALID_ARGUMENT;
      r.error = std::string("bad_command: ") + e.what();
      return r;
    } catch (const SchemaError& e) {
      r.code = AC_ERR_INVALID_ARGUMENT;
      r.error = std::string("bad_command: ") + e.what();
      return r;
    }

    if (tx_) {
      if (!replacing) tx_->before_last = current_;
      tx_->last_key = tx_->coalesce ? key : std::string();
      changes = set_current_locked(out.doc);
    } else if (out.changed) {
      const std::string label = command.value("cmd", std::string());
      push_step_locked(Step{label, current_, out.doc});
      changes = set_current_locked(out.doc);
    }
    rev = revision_;
    r.result = out.result;
    r.result["ok"] = true;
    r.result["revision"] = revision_;
    r.result["changed"] = out.changed;
  }
  publish(changes, rev);
  return r;
}

ac_result Session::begin_transaction(const std::string& label, bool coalesce, std::string* error) {
  std::lock_guard<std::mutex> lock(mutex_);
  if (tx_) {
    if (error) *error = "transaction_active: a transaction is already open";
    return AC_ERR_INVALID_STATE;
  }
  tx_ = Transaction{label, coalesce, current_, current_, {}, revision_};
  return AC_OK;
}

ac_result Session::commit_transaction(std::string* error) {
  std::lock_guard<std::mutex> lock(mutex_);
  if (!tx_) {
    if (error) *error = "no_transaction: commit without begin";
    return AC_ERR_INVALID_STATE;
  }
  if (tx_->base != current_ && !same_document(*tx_->base, *current_)) {
    push_step_locked(Step{tx_->label, tx_->base, current_});
  }
  tx_.reset();
  return AC_OK;
}

ac_result Session::rollback_transaction(std::string* error) {
  std::optional<ChangeSet> changes;
  int64_t rev = 0;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    if (!tx_) {
      if (error) *error = "no_transaction: rollback without begin";
      return AC_ERR_INVALID_STATE;
    }
    changes = set_current_locked(tx_->base);
    tx_.reset();
    rev = revision_;
  }
  publish(changes, rev);
  return AC_OK;
}

ac_result Session::undo(std::string* error) {
  std::optional<ChangeSet> changes;
  int64_t rev = 0;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    if (tx_) {
      if (error) *error = "transaction_active: undo is not allowed during a gesture";
      return AC_ERR_INVALID_STATE;
    }
    if (undo_.empty()) {
      if (error) *error = "nothing_to_undo: history is empty";
      return AC_ERR_INVALID_STATE;
    }
    Step step = std::move(undo_.back());
    undo_.pop_back();
    changes = set_current_locked(step.before);
    redo_.push_back(std::move(step));
    rev = revision_;
  }
  publish(changes, rev);
  return AC_OK;
}

ac_result Session::redo(std::string* error) {
  std::optional<ChangeSet> changes;
  int64_t rev = 0;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    if (tx_) {
      if (error) *error = "transaction_active: redo is not allowed during a gesture";
      return AC_ERR_INVALID_STATE;
    }
    if (redo_.empty()) {
      if (error) *error = "nothing_to_redo: redo history is empty";
      return AC_ERR_INVALID_STATE;
    }
    Step step = std::move(redo_.back());
    redo_.pop_back();
    changes = set_current_locked(step.after);
    undo_.push_back(std::move(step));
    rev = revision_;
  }
  publish(changes, rev);
  return AC_OK;
}

Json Session::history_json() const {
  std::lock_guard<std::mutex> lock(mutex_);
  return Json{{"canUndo", !undo_.empty() && !tx_},
              {"canRedo", !redo_.empty() && !tx_},
              {"undoLabel", undo_.empty() ? Json(nullptr) : Json(undo_.back().label)},
              {"redoLabel", redo_.empty() ? Json(nullptr) : Json(redo_.back().label)},
              {"depth", undo_.size()},
              {"redoDepth", redo_.size()},
              {"inTransaction", tx_.has_value()}};
}

int64_t Session::revision() const {
  std::lock_guard<std::mutex> lock(mutex_);
  return revision_;
}

DocumentPtr Session::snapshot() const {
  std::lock_guard<std::mutex> lock(mutex_);
  return current_;
}

void Session::drop_redo_if(const std::function<bool(const Document&)>& needs) {
  std::lock_guard<std::mutex> lock(mutex_);
  if (std::any_of(redo_.begin(), redo_.end(), [&](const Step& s) { return needs(*s.after); })) redo_.clear();
}

bool Session::any_version(const std::function<bool(const Document&)>& matches) const {
  std::lock_guard<std::mutex> lock(mutex_);
  const auto step = [&](const Step& s) { return matches(*s.before) || matches(*s.after); };
  return matches(*current_) || (tx_ && matches(*tx_->base)) || std::any_of(undo_.begin(), undo_.end(), step) ||
         std::any_of(redo_.begin(), redo_.end(), step);
}

UiState Session::ui() const {
  std::lock_guard<std::mutex> lock(mutex_);
  return ui_;
}

void Session::set_ui(const UiState& ui) {
  std::lock_guard<std::mutex> lock(mutex_);
  ui_ = ui;
}

SessionState Session::state() const {
  std::lock_guard<std::mutex> lock(mutex_);
  if (tx_) return SessionState{tx_->base, tx_->base_revision, ui_, ui_seq_};
  return SessionState{current_, revision_, ui_, ui_seq_};
}

bool Session::in_transaction() const {
  std::lock_guard<std::mutex> lock(mutex_);
  return tx_.has_value();
}

size_t Session::undo_depth() const {
  std::lock_guard<std::mutex> lock(mutex_);
  return undo_.size();
}

void Session::set_max_undo_depth(int depth) {
  std::lock_guard<std::mutex> lock(mutex_);
  max_depth_ = std::max(depth, kMinUndoDepth);
  while (undo_.size() > static_cast<size_t>(max_depth_)) undo_.pop_front();
}

bool Session::query(const std::string& q, Json* out, ac_result* code, std::string* error) const {
  DocumentPtr doc;
  UiState ui;
  int64_t rev = 0;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    doc = current_;
    ui = ui_;
    rev = revision_;
  }
  auto fail = [&](ac_result c, const std::string& msg) {
    *code = c;
    *error = msg;
    return false;
  };
  if (q == "project") {
    Json j = to_json(*doc);
    for (size_t ti = 0; ti < doc->tracks.size(); ++ti)
      if (doc->tracks[ti]->type == TrackType::Text) add_active_motions(*doc->tracks[ti], &j["tracks"][ti]);
    for (size_t ti = 0; ti < doc->tracks.size(); ++ti) add_curve_views(*doc->tracks[ti], &j["tracks"][ti]);
    // Captions as shown, where the sound under them is muted (F-036 item 7).
    for (size_t ti = 0; ti < doc->tracks.size(); ++ti) {
      if (doc->tracks[ti]->type != TrackType::Subtitle) continue;
      const auto& items = doc->tracks[ti]->items;
      for (size_t i = 0; i < items.size(); ++i) {
        const Json shown = censored_text(*doc, *items[i]);
        if (!shown.is_null()) j["tracks"][ti]["items"][i]["shownText"] = caption_text(shown);
      }
    }
    j["ui"] = Json{{"playheadFl", ui.playhead_fl}, {"timelineZoom", ui.zoom}};
    j["subclips"] = subclips_view(*doc, ui.subclip_exports);
    j["revision"] = rev;
    *out = std::move(j);
    return true;
  }
  if (q == "summary") {
    *out = Json{{"id", doc->id},
                {"name", doc->name},
                {"aspect", doc->settings.aspect},
                {"fps", rational_to_json(doc->settings.fps)},
                {"durationFl", doc->duration_fl()},
                {"clipCount", doc->clip_count()},
                {"trackCount", doc->tracks.size()},
                {"mediaCount", doc->media.size()},
                {"creatorId", doc->extra.value("creatorId", Json(nullptr))},
                {"revision", rev}};
    if (std::any_of(doc->media.begin(), doc->media.end(), [](const MediaPtr& m) { return !m->partial.empty(); }))
      (*out)["partialMedia"] = true;
    return true;
  }
  if (q == "subclips") {
    *out = subclips_view(*doc, ui.subclip_exports);
    return true;
  }
  if (q == "regions") {
    *out = mutes_view(*doc);
    return true;
  }
  if (q == "music_volume") {
    *out = music_volume_view(*doc);
    return true;
  }
  if (q == "captions") {
    *out = captions_view(*doc);
    return true;
  }
  if (q == "captions.srt") {
    *out = Json{{"srt", captions_srt(*doc)}};
    return true;
  }
  if (q == "media") {
    Json arr = Json::array();
    for (const auto& m : doc->media) arr.push_back(to_json(*m));
    *out = std::move(arr);
    return true;
  }
  if (q.rfind("track:", 0) == 0) {
    const int ti = doc->find_track_index(q.substr(6));
    if (ti < 0) return fail(AC_ERR_NOT_FOUND, "track_not_found: " + q.substr(6));
    *out = to_json(*doc->tracks[static_cast<size_t>(ti)]);
    add_active_motions(*doc->tracks[static_cast<size_t>(ti)], out);
    add_curve_views(*doc->tracks[static_cast<size_t>(ti)], out);
    return true;
  }
  if (q.rfind("object:", 0) == 0) {
    const Id id = q.substr(7);
    if (id == "project" || id == doc->id) {
      *out = Json{{"id", doc->id}, {"name", doc->name}, {"settings", to_json(doc->settings)},
                  {"durationFl", doc->duration_fl()}};
      return true;
    }
    int ti = 0, ii = 0;
    if (doc->find_clip(id, &ti, &ii)) {
      const Clip& c = *doc->tracks[static_cast<size_t>(ti)]->items[static_cast<size_t>(ii)];
      Json j = to_json(c);
      add_active_motion(c, &j);
      add_curve_view(c, &j);
      j["trackId"] = doc->tracks[static_cast<size_t>(ti)]->id;
      *out = std::move(j);
      return true;
    }
    ti = doc->find_track_index(id);
    if (ti >= 0) {
      *out = to_json(*doc->tracks[static_cast<size_t>(ti)]);
      add_active_motions(*doc->tracks[static_cast<size_t>(ti)], out);
      add_curve_views(*doc->tracks[static_cast<size_t>(ti)], out);
      return true;
    }
    if (const MediaRef* m = doc->find_media(id)) {
      *out = to_json(*m);
      return true;
    }
    return fail(AC_ERR_NOT_FOUND, "object_not_found: " + id);
  }
  return fail(AC_ERR_INVALID_ARGUMENT, "bad_query: " + q);
}

}  // namespace ac::model
