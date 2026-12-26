// An open project document: current version, undo/redo history,
// transactions (with coalescing for continuous gestures) and revision counter.
// Thread-safe: every public method locks the session.
#pragma once

#include <cstdint>
#include <deque>
#include <functional>
#include <mutex>
#include <optional>
#include <string>
#include <vector>

#include "model/commands.h"
#include "model/types.h"

namespace ac::model {

// What changed between two versions (engine-api §6.1 PROJECT_CHANGED json).
struct ChangeSet {
  std::vector<Id> changed;  // clips/tracks/media created or modified; "project" for name/settings
  std::vector<Id> removed;
  bool structure = false;   // tracks added/removed/reordered or settings changed
  Json to_json() const;
};
ChangeSet diff_documents(const Document& before, const Document& after);

struct UiState {
  int64_t playhead_fl = 0;
  double zoom = 1.0;
  // Export records of child clips by id (F-074): saved with the project but,
  // like the playhead, never undone. See model/subclips.h.
  Json subclip_exports = Json::object();
};

// Consistent view of everything persisted (BE-4 autosave).
struct SessionState {
  DocumentPtr doc;
  int64_t revision = 0;
  UiState ui;
  int64_t ui_sequence = 0;  // bumped by project.set_ui_state (not a revision)
};

struct ExecResult {
  ac_result code = AC_OK;
  std::string error;       // "<reason>: <detail>" when code != AC_OK
  Json result;             // {"ok":true,"revision":..,"changed":..,...}; on an error usually null
};

class Session {
 public:
  // Called (outside the session lock) after every document change.
  using ChangeListener = std::function<void(int64_t revision, const ChangeSet& changes)>;

  static constexpr int kDefaultUndoDepth = 200;  // F-006: >= 100
  static constexpr int kMinUndoDepth = 30;        // F-006: never below 30 under memory pressure

  Session(Document doc, uint64_t id_seed);

  void set_listener(ChangeListener listener);

  ExecResult execute(const Json& command);
  ExecResult execute_json(const std::string& command_json);

  ac_result begin_transaction(const std::string& label, bool coalesce, std::string* error);
  ac_result commit_transaction(std::string* error);
  ac_result rollback_transaction(std::string* error);
  ac_result undo(std::string* error);
  ac_result redo(std::string* error);

  Json history_json() const;
  int64_t revision() const;
  DocumentPtr snapshot() const;
  // Empties the redo history when one of its versions matches: used before a
  // file those versions need is deleted (F-020).
  void drop_redo_if(const std::function<bool(const Document&)>& needs);
  // Whether any version undo and redo can go to, or the current one, matches.
  bool any_version(const std::function<bool(const Document&)>& matches) const;
  UiState ui() const;
  void set_ui(const UiState& ui);  // restore after open; does not bump ui_sequence
  // What autosave persists. Inside an open transaction this is the document
  // as it was when the transaction began (never a half-done gesture/batch).
  SessionState state() const;
  bool in_transaction() const;
  size_t undo_depth() const;
  void set_max_undo_depth(int depth);  // clamped to >= kMinUndoDepth

  // Read queries: "project", "summary", "media", "object:<id>", "track:<id>",
  // "regions", "captions", "music_volume", ...
  // Returns false with *error set when the query or id is unknown.
  bool query(const std::string& q, Json* out, ac_result* code, std::string* error) const;

 private:
  struct Step {
    std::string label;
    DocumentPtr before;
    DocumentPtr after;
  };
  struct Transaction {
    std::string label;
    bool coalesce = false;
    DocumentPtr base;
    DocumentPtr before_last;  // state before the last command (coalescing)
    std::string last_key;
    int64_t base_revision = 0;  // revision of `base` (what autosave writes meanwhile)
  };

  // Sets current_ (lock held); returns the change set to publish.
  std::optional<ChangeSet> set_current_locked(DocumentPtr next);
  void publish(const std::optional<ChangeSet>& changes, int64_t revision);
  void push_step_locked(Step step);

  mutable std::mutex mutex_;
  DocumentPtr current_;
  UiState ui_;
  int64_t ui_seq_ = 0;
  IdGenerator ids_;
  std::deque<Step> undo_;
  std::vector<Step> redo_;
  std::optional<Transaction> tx_;
  int64_t revision_ = 0;
  int max_depth_ = kDefaultUndoDepth;
  ChangeListener listener_;
};

}  // namespace ac::model
