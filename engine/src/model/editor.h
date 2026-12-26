// Copy-on-write working copy of a Document used by commands. Only tracks and
// clips that are actually modified are copied; everything else keeps sharing
// the base version's objects.
#pragma once

#include <cstdint>
#include <map>
#include <random>
#include <stdexcept>
#include <string>

#include "autocut_engine.h"
#include "model/types.h"

namespace ac::model {

// Business-rule or argument error raised by a command. `reason` is a stable
// machine code ("clip_too_short", "track_limit", ...) that the FE maps to
// user text; ac_last_error_message is "<reason>: <detail>".
class CommandError : public std::runtime_error {
 public:
  // data: goes to the caller as the result JSON of the failed command.
  CommandError(ac_result code, std::string reason, const std::string& detail, Json data = Json())
      : std::runtime_error(reason + ": " + detail), code_(code), reason_(std::move(reason)), data_(std::move(data)) {}
  ac_result code() const noexcept { return code_; }
  const std::string& reason() const noexcept { return reason_; }
  const Json& data() const noexcept { return data_; }

 private:
  ac_result code_;
  std::string reason_;
  Json data_;
};

// Generates short random ids ("c_1f3a9b2e"). Seedable for deterministic tests.
class IdGenerator {
 public:
  explicit IdGenerator(uint64_t seed) : rng_(seed) {}
  Id next(const char* prefix);

 private:
  std::mt19937_64 rng_;
};

class Editor {
 public:
  Editor(const Document& base, IdGenerator& ids);

  const Document& doc() const noexcept { return doc_; }
  Document& doc_mut() noexcept { return doc_; }
  Document release() { return std::move(doc_); }

  // --- time helpers (project fps grid) ---
  int64_t frame() const noexcept { return frame_; }
  int64_t snap(int64_t t) const noexcept;        // nearest frame
  int64_t floor_frames(int64_t t) const noexcept;  // toward -inf to a frame multiple
  int64_t min_clip() const noexcept { return min_clip_; }

  // --- lookups (throw CommandError NOT_FOUND) ---
  const Clip& clip(const Id& id) const;
  int track_of(const Id& clip_id) const;
  int track_index(const Id& track_id) const;
  const MediaRef& media(const Id& id) const;

  // --- mutation ---
  Track& track_mut(int track_index);
  // Replaces a clip (same id) in place; the track is copied on write.
  void replace_clip(const Clip& c);
  // Removes a clip and returns it. Main track is repacked.
  Clip remove_clip(const Id& id);
  // Inserts into the main track at item index (repacks).
  void insert_main(size_t index, Clip c);
  // Inserts into a secondary track keeping items sorted; caller checked it is free.
  void insert_sorted(int track_index, Clip c);
  // After doc_mut().tracks was replaced as a whole.
  void reset_tracks() { owned_.clear(); }
  // Main track positions = running sum of durations from 0.
  void repack_main();

  // Index of the main-track boundary nearest to t (0..items.size()).
  size_t nearest_main_boundary(int64_t t) const;
  // True if [start, end) does not overlap any clip of the track except `exclude`.
  bool is_free(int track_index, int64_t start, int64_t end, const Id& exclude = {}) const;
  // Preferred track if free, else the nearest free track of the same type, else a
  // new track of that type (throws track_limit).
  int free_track(TrackType type, int preferred, int64_t start, int64_t end, const Id& exclude = {});
  int add_track(TrackType type);
  static bool accepts(TrackType track, ClipType clip) noexcept;
  static TrackType default_track_for(ClipType clip) noexcept;

  Id new_id(const char* prefix);
  IdGenerator& ids() noexcept { return ids_; }

 private:
  Document doc_;
  IdGenerator& ids_;
  std::map<const Track*, std::shared_ptr<Track>> owned_;  // tracks copied in this edit
  int64_t frame_ = 1;
  int64_t min_clip_ = 1;
};

// Sets a clip's timeline duration, keeping its source start (or still duration).
void set_duration(Clip& c, int64_t duration_fl);
// Timeline flicks -> source flicks for a clip (speed applied).
int64_t to_source(const Clip& c, int64_t timeline_fl);
int64_t to_timeline(const Clip& c, int64_t source_fl);

// Content equality (pointer shortcut first).
bool same_clip(const Clip& a, const Clip& b);
bool same_track(const Track& a, const Track& b);
bool same_document(const Document& a, const Document& b);

}  // namespace ac::model
