#include "model/commands.h"

#include <algorithm>
#include <cmath>
#include <functional>
#include <set>
#include <stdexcept>
#include <unordered_map>
#include <vector>

#include "model/auto_volume.h"
#include "model/background.h"
#include "model/captions.h"
#include "model/clip_timing.h"
#include "model/json_io.h"
#include "model/motion.h"
#include "model/music.h"
#include "model/mutes.h"
#include "model/overlay.h"
#include "model/region_layout.h"
#include "model/scenes.h"
#include "model/source_ranges.h"
#include "model/subclips.h"
#include "model/talkshow.h"
#include "model/volume_curve.h"
#include "text/text_layer.h"
#include "text/unicode.h"

namespace ac::model {
namespace {

// ---------------------------------------------------------------------------
// Parameter helpers
// ---------------------------------------------------------------------------
[[noreturn]] void bad(const std::string& detail) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_command", detail);
}

const Json* field(const Json& cmd, const char* key) {
  const auto it = cmd.find(key);
  if (it == cmd.end() || it->is_null()) return nullptr;
  return &*it;
}

std::string req_str(const Json& cmd, const char* key) {
  const Json* v = field(cmd, key);
  if (v == nullptr || !v->is_string()) bad(std::string("missing string '") + key + "'");
  return v->get<std::string>();
}

std::optional<std::string> opt_str(const Json& cmd, const char* key) {
  const Json* v = field(cmd, key);
  if (v == nullptr) return std::nullopt;
  if (!v->is_string()) bad(std::string("'") + key + "' must be a string");
  return v->get<std::string>();
}

std::optional<int64_t> opt_i64(const Json& cmd, const char* key) {
  const Json* v = field(cmd, key);
  if (v == nullptr) return std::nullopt;
  if (!v->is_number_integer()) bad(std::string("'") + key + "' must be an integer");
  return v->get<int64_t>();
}

int64_t req_i64(const Json& cmd, const char* key) {
  const auto v = opt_i64(cmd, key);
  if (!v) bad(std::string("missing integer '") + key + "'");
  return *v;
}

std::optional<double> opt_num(const Json& cmd, const char* key) {
  const Json* v = field(cmd, key);
  if (v == nullptr) return std::nullopt;
  if (!v->is_number()) bad(std::string("'") + key + "' must be a number");
  const double d = v->get<double>();
  if (!std::isfinite(d)) bad(std::string("'") + key + "' must be finite");
  return d;
}

double req_num(const Json& cmd, const char* key) {
  const auto v = opt_num(cmd, key);
  if (!v) bad(std::string("missing number '") + key + "'");
  return *v;
}

std::optional<bool> opt_bool(const Json& cmd, const char* key) {
  const Json* v = field(cmd, key);
  if (v == nullptr) return std::nullopt;
  if (!v->is_boolean()) bad(std::string("'") + key + "' must be a boolean");
  return v->get<bool>();
}

bool req_bool(const Json& cmd, const char* key) {
  const auto v = opt_bool(cmd, key);
  if (!v) bad(std::string("missing boolean '") + key + "'");
  return *v;
}

// Accepts "clipIds":[..] or a single "clipId".
std::vector<Id> id_list(const Json& cmd, const char* many, const char* one) {
  std::vector<Id> ids;
  if (const Json* v = field(cmd, many)) {
    if (!v->is_array()) bad(std::string("'") + many + "' must be an array");
    for (const auto& e : *v) {
      if (!e.is_string()) bad(std::string("'") + many + "' must contain strings");
      ids.push_back(e.get<std::string>());
    }
  } else if (auto s = opt_str(cmd, one)) {
    ids.push_back(*s);
  }
  if (ids.empty()) bad(std::string("missing '") + many + "' or '" + one + "'");
  std::set<Id> seen;
  for (const auto& id : ids)
    if (!seen.insert(id).second) bad("duplicate id " + id);
  return ids;
}

size_t utf8_length(const std::string& s) {
  size_t n = 0;
  for (const unsigned char c : s)
    if ((c & 0xC0) != 0x80) ++n;
  return n;
}

// ---------------------------------------------------------------------------
// Command context
// ---------------------------------------------------------------------------
struct Ctx {
  Editor& ed;
  const Json& cmd;
  Json& result;
};

void add_created(Json& result, const Id& id) {
  if (!result.contains("created")) result["created"] = Json::array();
  result["created"].push_back(id);
}

// Places a clip whose start/duration are set on a secondary track of its type.
// preferred: track index to try first (-1 = none).
int place_secondary(Editor& ed, Clip c, int preferred) {
  const TrackType type = preferred >= 0 ? ed.doc().tracks[static_cast<size_t>(preferred)]->type
                                        : Editor::default_track_for(c.type);
  const int ti = ed.free_track(type, preferred, c.start_fl, c.end_fl(), c.id);
  ed.insert_sorted(ti, std::move(c));
  return ti;
}

// Puts a clip (not currently in the document) onto track `ti` at `at_fl`.
// Returns the final track index.
int put_clip(Editor& ed, Clip c, int ti, int64_t at_fl) {
  const Track& target = *ed.doc().tracks[static_cast<size_t>(ti)];
  if (!Editor::accepts(target.type, c.type)) {
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "track_type_mismatch",
                       std::string(to_string(c.type)) + " clip cannot go on a " + to_string(target.type) + " track");
  }
  if (target.type == TrackType::Main) {
    ed.insert_main(ed.nearest_main_boundary(at_fl), std::move(c));
    return 0;
  }
  c.start_fl = std::max<int64_t>(0, ed.snap(at_fl));
  return place_secondary(ed, std::move(c), ti);
}

Json clip_position(const Editor& ed, const Id& id) {
  const int ti = ed.track_of(id);
  return Json{{"clipId", id}, {"trackId", ed.doc().tracks[static_cast<size_t>(ti)]->id},
              {"startFl", ed.clip(id).start_fl}};
}

// ---------------------------------------------------------------------------
// project.*
// ---------------------------------------------------------------------------
void cmd_project_set_name(Ctx& x) {
  std::string name = req_str(x.cmd, "name");
  // F-001 item 5: leading/trailing whitespace is not part of the name.
  constexpr const char* kSpace = " \t\r\n";
  const size_t first = name.find_first_not_of(kSpace);
  const size_t last = name.find_last_not_of(kSpace);
  name = first == std::string::npos ? std::string() : name.substr(first, last - first + 1);
  const size_t len = utf8_length(name);
  if (len < 1 || len > 100)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "invalid_name", "name must be 1-100 characters");
  x.ed.doc_mut().name = std::move(name);
}

// F-051 item 4c: the creator preset a project uses (profanity handling, etc.).
// Stored at document level as "creatorId" (string, or absent when unset).
void cmd_project_set_creator(Ctx& x) {
  if (!x.cmd.contains("creatorId")) bad("missing 'creatorId' (string or null)");
  const Json* v = &x.cmd["creatorId"];
  Json& extra = x.ed.doc_mut().extra;
  if (v->is_null()) {
    extra.erase("creatorId");
    return;
  }
  if (!v->is_string() || v->get<std::string>().empty() || v->get<std::string>().size() > 200)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "invalid_creator", "creatorId must be a non-empty string or null");
  extra["creatorId"] = *v;
}

void cmd_project_set_aspect(Ctx& x) {
  const std::string aspect = req_str(x.cmd, "aspect");
  Settings& s = x.ed.doc_mut().settings;
  const int32_t old_w = s.canvas_w, old_h = s.canvas_h;
  if (!canvas_for_aspect(aspect, &s.canvas_w, &s.canvas_h))
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "unsupported_aspect", aspect);
  // Transforms are stored relative to the canvas, so every clip keeps its
  // relative position and fit/fill mode without being touched (F-003 item 3).
  s.aspect = aspect;
  refit_layouts(x.ed, old_w, old_h);
}

void cmd_project_set_fps(Ctx& x) {
  const Json* f = field(x.cmd, "fps");
  if (f == nullptr || !f->is_object()) bad("missing object 'fps'");
  const core::Rational fps{req_i64(*f, "num"), req_i64(*f, "den")};
  if (!is_supported_fps(fps)) throw CommandError(AC_ERR_INVALID_ARGUMENT, "unsupported_fps", f->dump());
  x.ed.doc_mut().settings.fps = fps;
}

// ---------------------------------------------------------------------------
// media.*
// ---------------------------------------------------------------------------
Json make_locator(const std::string& locator) {
  const bool platform = locator.rfind("content://", 0) == 0 || locator.rfind("bookmark:", 0) == 0 ||
                        locator.rfind("fd:", 0) == 0;
  return Json{{"relative", nullptr},
              {"absolute", platform ? Json(nullptr) : Json(locator)},
              {"platformRef", platform ? Json(locator) : Json(nullptr)}};
}

// "partial" of the probe goes to the media item, the rest is kept as it is.
void take_probe(MediaRef* m, const Json& probe) {
  try {
    partial_from_json(probe.value("partial", Json()), m);
  } catch (const SchemaError& e) {
    bad(e.what());
  }
  if (!m->partial.empty() && m->partial.back().end_fl > probe.value("durationFl", int64_t{0})) bad("bad 'partial' in the probe");
  m->probe = probe;
  m->probe.erase("partial");
}

void cmd_media_add(Ctx& x) {
  const std::string locator = req_str(x.cmd, "locator");
  const Json* probe = field(x.cmd, "probe");
  if (probe == nullptr || !probe->is_object()) bad("missing object 'probe'");
  const std::string fp = probe->value("fingerprint", std::string());
  if (const MediaRef* existing = x.ed.doc().find_media_by_fingerprint(fp)) {
    if (!existing->partial.empty() && probe->value("partial", Json()).is_null() &&
        existing->duration_fl == probe->value("durationFl", int64_t{0})) {
      // The whole file of which only parts were there: it takes their place.
      MediaRef m = *existing;
      m.locator = make_locator(locator);
      take_probe(&m, *probe);
      for (auto& slot : x.ed.doc_mut().media)
        if (slot->id == m.id) slot = std::make_shared<const MediaRef>(m);
      existing = x.ed.doc().find_media(m.id);
    }
    x.result["mediaId"] = existing->id;
    x.result["existing"] = true;
    return;
  }
  MediaRef m;
  const auto has = [&](const char* k) { return probe->contains(k) && (*probe)[k].is_object(); };
  m.has_video = has("video");
  m.has_audio = has("audio");
  if (m.has_video) {
    m.kind = MediaKind::Video;
  } else if (has("image")) {
    m.kind = MediaKind::Image;
    m.has_video = true;
  } else if (m.has_audio) {
    m.kind = MediaKind::Audio;
  } else {
    throw CommandError(AC_ERR_UNSUPPORTED_FORMAT, "no_streams", "probe has no video, image or audio");
  }
  m.duration_fl = m.kind == MediaKind::Image ? 0 : probe->value("durationFl", int64_t{0});
  if (m.kind != MediaKind::Image && m.duration_fl <= 0)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_duration", "probe durationFl must be > 0");
  m.id = x.ed.new_id("m");
  m.locator = make_locator(locator);
  m.fingerprint = fp;
  take_probe(&m, *probe);
  x.result["mediaId"] = m.id;
  x.result["existing"] = false;
  add_created(x.result, m.id);
  x.ed.doc_mut().media.push_back(std::make_shared<const MediaRef>(std::move(m)));
}

void cmd_media_relink(Ctx& x) {
  const Id id = req_str(x.cmd, "mediaId");
  const std::string locator = req_str(x.cmd, "locator");
  const Json* probe = field(x.cmd, "probe");
  if (probe == nullptr || !probe->is_object()) bad("missing object 'probe'");
  const bool force = opt_bool(x.cmd, "force").value_or(false);
  const MediaRef& old = x.ed.media(id);
  MediaRef m = old;
  int64_t new_dur = old.duration_fl;
  if (old.kind != MediaKind::Image) {
    new_dur = probe->value("durationFl", int64_t{0});
    if (new_dur <= 0) throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_duration", "probe durationFl must be > 0");
    const int64_t diff = new_dur > old.duration_fl ? new_dur - old.duration_fl : old.duration_fl - new_dur;
    if (diff > core::kFlicksPerSecond / 10 && !force) {  // F-001 item 6: +-0.1 s
      throw CommandError(AC_ERR_INVALID_ARGUMENT, "duration_mismatch",
                         "new file duration differs by more than 0.1 s (pass force=true to accept)");
    }
  }
  m.locator = make_locator(locator);
  m.fingerprint = probe->value("fingerprint", old.fingerprint);
  take_probe(&m, *probe);
  m.duration_fl = new_dur;
  for (auto& slot : x.ed.doc_mut().media)
    if (slot->id == id) slot = std::make_shared<const MediaRef>(std::move(m));

  // Forced relink to a shorter file: clips whose source range no longer fits
  // are cut back to the new end and flagged for review (F-001 item 6).
  Json review = Json::array();
  if (old.kind != MediaKind::Image) {
    // Looped music keeps its length and its lap; laps are a little longer or
    // shorter now. A song that became too short stops looping.
    std::vector<Clip> looped;
    for (const auto& t : x.ed.doc().tracks)
      for (const auto& c : t->items)
        if (c->media_id == id && is_looped(*c)) looped.push_back(*c);
    const int64_t lap_was = loop_period_fl(old), lap = loop_period_fl(x.ed.media(id));
    for (Clip& c : looped) {
      if (lap <= 0) {
        c = first_pass(x.ed.doc(), old, c);
      } else if (lap_was > 0) {
        const int64_t k = c.src_in_fl / lap_was;
        shift_source(c, k * lap + std::min(c.src_in_fl - k * lap_was, lap - 1) - c.src_in_fl);
      }
      x.ed.replace_clip(c);
    }
    std::vector<Clip> fixes;
    for (const auto& t : x.ed.doc().tracks)
      for (const auto& c : t->items)
        if (c->media_id == id && c->has_source_time() && c->src_out_fl > new_dur && !is_looped(*c)) fixes.push_back(*c);
    for (Clip& c : fixes) {
      c.src_out_fl = new_dur;
      const int64_t min_src = std::max<int64_t>(1, core::mul_div_sat(x.ed.min_clip(), c.speed.num, c.speed.den, core::Rounding::Ceil));
      if (c.src_out_fl - c.src_in_fl < min_src) c.src_in_fl = std::max<int64_t>(0, c.src_out_fl - min_src);
      c.extra["needsReview"] = true;
      review.push_back(c.id);
      x.ed.replace_clip(c);
    }
    if (!fixes.empty()) x.ed.repack_main();
  }
  x.result["truncatedClips"] = review;
}

// ---------------------------------------------------------------------------
// clip.insert / insert_many
// ---------------------------------------------------------------------------
// Builds a new clip from a media reference according to the insert params.
Clip build_clip(Editor& ed, const Json& p, Json& result) {
  const MediaRef& media = ed.media(req_str(p, "mediaId"));
  const std::string kind = opt_str(p, "kind").value_or("auto");
  Clip c;
  c.id = ed.new_id("c");
  c.media_id = media.id;
  if (kind == "audio") {
    if (!media.has_audio) throw CommandError(AC_ERR_INVALID_ARGUMENT, "no_audio", "media has no audio");
    c.type = ClipType::Audio;
  } else if (kind == "auto" || kind == "video" || kind == "image") {
    c.type = media.kind == MediaKind::Video ? ClipType::Video
             : media.kind == MediaKind::Image ? ClipType::Image
                                              : ClipType::Audio;
  } else {
    bad("unknown kind " + kind);
  }
  c.audio.detached = false;
  if (c.type == ClipType::Image) {
    const int64_t dur = ed.snap(opt_i64(p, "durationFl").value_or(kDefaultImageDurationFl));
    if (dur < ed.min_clip() || dur > kMaxStillDurationFl)
      throw CommandError(AC_ERR_INVALID_ARGUMENT, "clip_too_short", "image duration out of range");
    set_duration(c, dur);
    return c;
  }
  // Source range: whole media (or the first part of it that is there) unless
  // srcInFl/srcOutFl are given; duration is floored to whole project frames so
  // the timeline stays frame-aligned.
  const auto asked_in = opt_i64(p, "srcInFl"), asked_out = opt_i64(p, "srcOutFl");
  int64_t in = std::clamp<int64_t>(asked_in.value_or(0), 0, media.duration_fl);
  int64_t out = std::clamp<int64_t>(asked_out.value_or(media.duration_fl), in, media.duration_fl);
  if (!media.partial.empty()) {
    const bool asked = asked_in.has_value() || asked_out.has_value();
    const SourceRange* part = asked ? part_with(media, in, out) : &media.partial.front();
    if (part == nullptr) not_there(media.id);
    if (asked && (in < part->start_fl || out > part->end_fl)) {
      if (ed.floor_frames(std::min(out, part->end_fl) - std::max(in, part->start_fl)) < ed.min_clip()) not_there(media.id);
      set_clamped(result);
    }
    in = std::max(in, part->start_fl);
    out = std::min(out, part->end_fl);
  }
  c.src_in_fl = in;
  const int64_t dur = ed.floor_frames(out - in);
  if (dur < ed.min_clip()) throw CommandError(AC_ERR_INVALID_ARGUMENT, "clip_too_short", "media shorter than 0.1 s");
  set_duration(c, dur);
  return c;
}

// Resolves the target track for an insert: explicit trackId, or trackType, or default.
int insert_target(Editor& ed, const Json& p, const Clip& c) {
  if (auto tid = opt_str(p, "trackId")) return ed.track_index(*tid);
  TrackType type = Editor::default_track_for(c.type);
  if (auto tt = opt_str(p, "trackType")) {
    const auto parsed = track_type_from_string(*tt);
    if (!parsed) bad("unknown trackType " + *tt);
    type = *parsed;
  }
  if (type == TrackType::Main) return 0;
  // First track of that type (free_track will look further or create one).
  for (size_t i = 0; i < ed.doc().tracks.size(); ++i)
    if (ed.doc().tracks[i]->type == type) return static_cast<int>(i);
  return ed.add_track(type);
}

// Inserts one clip; returns its id. `after` (optional) = clip to follow
// (clip.insert_many keeps the selection order).
Id insert_one(Editor& ed, const Json& p, Json& result, const Id* after) {
  Clip c = build_clip(ed, p, result);
  const Id id = c.id;
  const bool explicit_target = p.contains("trackId") || p.contains("trackType");
  if (after != nullptr && !p.contains("atFl")) {
    const int after_track = ed.track_of(*after);
    int ti = after_track;
    if (explicit_target ||
        !Editor::accepts(ed.doc().tracks[static_cast<size_t>(after_track)]->type, c.type)) {
      ti = insert_target(ed, p, c);
    }
    if (ti == 0 && after_track == 0) {
      int idx = 0;
      ed.doc().find_clip(*after, nullptr, &idx);
      ed.insert_main(static_cast<size_t>(idx) + 1, std::move(c));
    } else {
      put_clip(ed, std::move(c), ti, ed.clip(*after).end_fl());
    }
  } else {
    const int ti = insert_target(ed, p, c);
    int64_t at = 0;
    if (auto a = opt_i64(p, "atFl")) {
      at = *a;
    } else if (ed.doc().tracks[static_cast<size_t>(ti)]->type == TrackType::Main) {
      at = ed.doc().duration_fl();  // append
    }
    put_clip(ed, std::move(c), ti, at);
  }
  add_created(result, id);
  return id;
}

void cmd_clip_insert(Ctx& x) {
  const Id id = insert_one(x.ed, x.cmd, x.result, nullptr);
  x.result["clipId"] = id;
  x.result["trackId"] = x.ed.doc().tracks[static_cast<size_t>(x.ed.track_of(id))]->id;
}

void cmd_clip_insert_many(Ctx& x) {
  const Json* items = field(x.cmd, "items");
  if (items == nullptr || !items->is_array() || items->empty()) bad("missing non-empty array 'items'");
  Id prev;
  for (size_t i = 0; i < items->size(); ++i) {
    const Json& p = (*items)[i];
    if (!p.is_object()) bad("items must be objects");
    // The first item uses the command-level atFl/trackId when it has none.
    Json merged = p;
    if (i == 0) {
      for (const char* k : {"atFl", "trackId", "trackType"})
        if (!merged.contains(k) && x.cmd.contains(k)) merged[k] = x.cmd[k];
    }
    prev = insert_one(x.ed, merged, x.result, i == 0 ? nullptr : &prev);
  }
}

// ---------------------------------------------------------------------------
// clip.move / move_many
// ---------------------------------------------------------------------------
void cmd_clip_move(Ctx& x) {
  const Id id = req_str(x.cmd, "clipId");
  const int from = x.ed.track_of(id);
  const Id to_id = opt_str(x.cmd, "toTrackId").value_or(x.ed.doc().tracks[static_cast<size_t>(from)]->id);
  const int64_t at = req_i64(x.cmd, "atFl");
  const int to = x.ed.track_index(to_id);
  const TrackType to_type = x.ed.doc().tracks[static_cast<size_t>(to)]->type;
  if (!Editor::accepts(to_type, x.ed.clip(id).type)) {
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "track_type_mismatch",
                       std::string(to_string(x.ed.clip(id).type)) + " clip cannot go on a " + to_string(to_type) +
                           " track");
  }
  const Id target_track = x.ed.doc().tracks[static_cast<size_t>(to)]->id;
  Clip c = x.ed.remove_clip(id);  // ids of tracks are stable; indices are too (no track removal)
  put_clip(x.ed, std::move(c), x.ed.track_index(target_track), at);
  x.result.update(clip_position(x.ed, id));
}

void cmd_clip_move_many(Ctx& x) {
  const std::vector<Id> ids = id_list(x.cmd, "clipIds", "clipId");
  int64_t delta = x.ed.snap(opt_i64(x.cmd, "deltaFl").value_or(0));
  const int64_t track_delta = opt_i64(x.cmd, "trackDelta").value_or(0);

  // Split the selection into main-track clips (kept in timeline order) and others.
  std::vector<Id> main_ids;
  std::vector<std::pair<Id, int>> others;  // id, original track index
  for (const auto& item : x.ed.doc().main_track().items)
    if (std::find(ids.begin(), ids.end(), item->id) != ids.end()) main_ids.push_back(item->id);
  for (const auto& id : ids) {
    const int ti = x.ed.track_of(id);
    if (ti != 0) others.emplace_back(id, ti);
  }

  // Secondary clips: never before 0 — clamp the delta for the whole group.
  int64_t min_start = INT64_MAX;
  for (const auto& [id, ti] : others) min_start = std::min(min_start, x.ed.clip(id).start_fl);
  if (!others.empty() && min_start + delta < 0) delta = -min_start;

  const int64_t main_anchor = main_ids.empty() ? 0 : x.ed.clip(main_ids.front()).start_fl + delta;

  // Remove everything first so group members never block each other.
  std::vector<std::pair<Clip, int>> removed_others;
  for (const auto& [id, ti] : others) removed_others.emplace_back(x.ed.remove_clip(id), ti);
  std::vector<Clip> removed_main;
  for (const auto& id : main_ids) removed_main.push_back(x.ed.remove_clip(id));

  if (!removed_main.empty()) {
    size_t idx = x.ed.nearest_main_boundary(main_anchor);
    for (auto& c : removed_main) x.ed.insert_main(idx++, std::move(c));
  }
  for (auto& [c, ti] : removed_others) {
    // Shift by trackDelta among the tracks of the same type.
    const TrackType type = x.ed.doc().tracks[static_cast<size_t>(ti)]->type;
    std::vector<int> same;
    for (size_t i = 0; i < x.ed.doc().tracks.size(); ++i)
      if (x.ed.doc().tracks[i]->type == type) same.push_back(static_cast<int>(i));
    const auto pos = std::find(same.begin(), same.end(), ti) - same.begin();
    const int64_t target_pos = std::clamp<int64_t>(pos + track_delta, 0, static_cast<int64_t>(same.size()) - 1);
    c.start_fl += delta;
    place_secondary(x.ed, std::move(c), same[static_cast<size_t>(target_pos)]);
  }
  x.result["appliedDeltaFl"] = delta;
  Json moved = Json::array();
  for (const auto& id : ids) moved.push_back(clip_position(x.ed, id));
  x.result["clips"] = std::move(moved);
}

// ---------------------------------------------------------------------------
// clip.trim / split / delete / duplicate
// ---------------------------------------------------------------------------
void cmd_clip_trim(Ctx& x) {
  const Id id = req_str(x.cmd, "clipId");
  const std::string edge = req_str(x.cmd, "edge");
  if (edge != "start" && edge != "end") bad("edge must be 'start' or 'end'");
  const int64_t requested = x.ed.snap(req_i64(x.cmd, "deltaFl"));
  const int ti = x.ed.track_of(id);
  const Track& track = *x.ed.doc().tracks[static_cast<size_t>(ti)];
  const bool main = track.type == TrackType::Main;
  Clip c = x.ed.clip(id);
  const int64_t dur = c.duration_fl();
  const int64_t min = x.ed.min_clip();

  // Allowed delta range [lo, hi] in timeline flicks, with the reason for each bound.
  // start edge: +delta shortens from the left; end edge: +delta lengthens to the right.
  int64_t lo = INT64_MIN, hi = INT64_MAX;
  const char* lo_reason = nullptr;
  const char* hi_reason = nullptr;
  auto tighten_lo = [&](int64_t v, const char* why) {
    if (v > lo) { lo = v; lo_reason = why; }
  };
  auto tighten_hi = [&](int64_t v, const char* why) {
    if (v < hi) { hi = v; hi_reason = why; }
  };

  const SourceRoom room = c.has_source_time() ? source_room(c, x.ed.media(c.media_id)) : SourceRoom{};
  if (edge == "start") {
    tighten_hi(dur - min, "min_duration");
    if (c.has_source_time()) {
      tighten_lo(-x.ed.floor_frames(to_timeline(c, c.src_in_fl - room.min_in_fl)), room.in_partial ? kPartialRange : "source_start");
    } else {
      tighten_lo(dur - kMaxStillDurationFl, "max_duration");
    }
    if (!main) {
      tighten_lo(-c.start_fl, "timeline_start");
      int64_t prev_end = 0;
      for (const auto& item : track.items)
        if (item->id != c.id && item->end_fl() <= c.start_fl) prev_end = std::max(prev_end, item->end_fl());
      tighten_lo(prev_end - c.start_fl, "neighbor");
    }
  } else {
    tighten_lo(min - dur, "min_duration");
    if (is_looped(c)) {  // the song never ends
      tighten_hi(std::max(kMaxStillDurationFl, x.ed.doc().duration_fl()) - dur, "max_duration");
      if (room.out_partial) tighten_hi(x.ed.floor_frames(to_timeline(c, room.max_out_fl - c.src_out_fl)), kPartialRange);
    } else if (c.has_source_time()) {
      tighten_hi(x.ed.floor_frames(to_timeline(c, room.max_out_fl - c.src_out_fl)), room.out_partial ? kPartialRange : "source_end");
    } else {
      tighten_hi(kMaxStillDurationFl - dur, "max_duration");
    }
    if (!main) {
      for (const auto& item : track.items)
        if (item->id != c.id && item->start_fl >= c.end_fl()) tighten_hi(item->start_fl - c.end_fl(), "neighbor");
    }
  }
  if (lo > hi) lo = hi = 0;  // inconsistent document; refuse to move
  int64_t applied = requested;
  const char* clamped = nullptr;
  if (applied < lo) { applied = lo; clamped = lo_reason; }
  if (applied > hi) { applied = hi; clamped = hi_reason; }

  if (applied != 0) {
    if (edge == "start") {
      if (c.has_source_time()) {
        c.src_in_fl += to_source(c, applied);
      } else {
        c.src_out_fl -= applied;  // still: [0, duration)
        shift_scene_kinds(c, -applied);
      }
      if (!main) c.start_fl += applied;
    } else {
      set_duration(c, dur + applied);
    }
    x.ed.replace_clip(c);
  }
  x.result["appliedDeltaFl"] = applied;
  x.result["clamped"] = clamped ? Json(clamped) : Json(nullptr);
  x.result["durationFl"] = x.ed.clip(id).duration_fl();
}

void cmd_clip_split(Ctx& x) {
  const int64_t at = x.ed.snap(req_i64(x.cmd, "atFl"));
  Id id;
  if (auto given = opt_str(x.cmd, "clipId")) {
    id = *given;
    const Clip& c = x.ed.clip(id);
    if (at < c.start_fl - kEdgeSlackFl || at > c.end_fl() + kEdgeSlackFl)
      throw CommandError(AC_ERR_INVALID_ARGUMENT, "outside_clip", "atFl is not inside the clip");
  } else {
    for (const auto& item : x.ed.doc().main_track().items) {
      if (item->start_fl < at && at < item->end_fl()) {
        id = item->id;
        break;
      }
    }
  }
  x.result["created"] = Json::array();
  if (id.empty()) return;  // playhead on a boundary or no main clip: nothing to split
  const Clip original = x.ed.clip(id);
  int64_t offset = at - original.start_fl;
  const int64_t dur = original.duration_fl();
  // Slow clips can end a few flicks off the frame grid (rounding in source time).
  if (std::llabs(offset) <= kEdgeSlackFl) offset = 0;
  if (std::llabs(offset - dur) <= kEdgeSlackFl) offset = dur;
  if (offset == 0 || offset == dur) return;  // exactly on an edge: no-op, no undo step
  if (offset < x.ed.min_clip() || dur - offset < x.ed.min_clip())
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "clip_too_short", "split point closer than 0.1 s to an edge");

  Clip left = original;
  Clip right = original;
  right.id = x.ed.new_id("c");
  left.audio.fade_out_fl = 0;  // nothing is heard at the cut (F-021 item 7)
  right.audio.fade_in_fl = 0;
  drop_motion(left, "out");  // nor does the text move there (F-016 item 8)
  drop_motion(right, "in");
  if (original.has_source_time()) {
    left.src_out_fl = original.src_in_fl + to_source(original, offset);
    right.src_in_fl = left.src_out_fl;
  } else {
    left.src_in_fl = 0;
    left.src_out_fl = offset;
    right.src_in_fl = 0;
    right.src_out_fl = dur - offset;
    shift_scene_kinds(right, -offset);
  }
  right.start_fl = at;
  const Id right_id = right.id;
  const int ti = x.ed.track_of(id);
  x.ed.replace_clip(left);
  if (ti == 0) {
    int idx = 0;
    x.ed.doc().find_clip(id, nullptr, &idx);
    x.ed.insert_main(static_cast<size_t>(idx) + 1, std::move(right));
  } else {
    x.ed.insert_sorted(ti, std::move(right));
  }
  x.result["leftId"] = id;
  x.result["rightId"] = right_id;
  x.result["created"].push_back(right_id);
}

void cmd_clip_delete(Ctx& x) {
  const std::vector<Id> ids = id_list(x.cmd, "clipIds", "clipId");
  for (const auto& id : ids) x.ed.clip(id);  // validate all first (atomic command)
  for (const auto& id : ids) x.ed.remove_clip(id);
  x.result["removed"] = ids;
}

void cmd_clip_duplicate(Ctx& x) {
  const Id id = req_str(x.cmd, "clipId");
  const int ti = x.ed.track_of(id);
  Clip copy = x.ed.clip(id);
  copy.id = x.ed.new_id("c");
  drop_music_links(copy, nullptr);  // the replacement music stays with the original (F-055 item 5)
  const Id new_id = copy.id;
  if (ti == 0) {
    int idx = 0;
    x.ed.doc().find_clip(id, nullptr, &idx);
    x.ed.insert_main(static_cast<size_t>(idx) + 1, std::move(copy));
  } else {
    copy.start_fl = x.ed.clip(id).end_fl();
    place_secondary(x.ed, std::move(copy), ti);
  }
  add_created(x.result, new_id);
  x.result.update(clip_position(x.ed, new_id));
}

// ---------------------------------------------------------------------------
// clip transform / crop / fit
// ---------------------------------------------------------------------------
void require_visual(const Clip& c) {
  if (!c.is_visual()) throw CommandError(AC_ERR_INVALID_ARGUMENT, "not_visual", c.id + " has no picture");
}

// The regions of a layout have their own place on the canvas (F-064).
void require_whole(const Clip& c) {
  require_visual(c);
  if (has_layout(c)) throw CommandError(AC_ERR_INVALID_STATE, "clip_has_layout", c.id + " is shown as regions");
}

void cmd_clip_set_transform(Ctx& x) {
  const auto ids = id_list(x.cmd, "clipIds", "clipId");
  const auto px = opt_num(x.cmd, "x");
  const auto py = opt_num(x.cmd, "y");
  const auto scale = opt_num(x.cmd, "scale");
  const auto rot = opt_num(x.cmd, "rotationDeg");
  const auto fh = opt_bool(x.cmd, "flipH");
  const auto fv = opt_bool(x.cmd, "flipV");
  if (scale && (*scale < kMinScale - 1e-9 || *scale > kMaxScale + 1e-9))
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "scale_out_of_range", "scale must be 0.1 .. 5.0");
  if (rot && std::fabs(*rot) > kMaxRotationDeg)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "rotation_out_of_range", "rotationDeg must be -360 .. 360");
  if ((px && std::fabs(*px) > 10.0) || (py && std::fabs(*py) > 10.0))
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "position_out_of_range", "x/y must be within -10 .. 10");
  for (const auto& id : ids) {
    Clip c = x.ed.clip(id);
    require_whole(c);
    if (px) c.transform.x = *px;
    if (py) c.transform.y = *py;
    if (scale) c.transform.scale = *scale;
    if (rot) c.transform.rotation_deg = *rot;
    if (fh) c.transform.flip_h = *fh;
    if (fv) c.transform.flip_v = *fv;
    x.ed.replace_clip(c);
  }
}

void cmd_clip_reset_transform(Ctx& x) {
  for (const auto& id : id_list(x.cmd, "clipIds", "clipId")) {
    Clip c = x.ed.clip(id);
    require_visual(c);
    const FitMode fit = c.transform.fit;
    c.transform = Transform{};
    c.transform.fit = fit;
    x.ed.replace_clip(c);
  }
}

CropRect crop_from_json(const Json& rect) {
  if (!rect.is_object()) bad("the crop must be an object or null");
  const CropRect r{req_num(rect, "x"), req_num(rect, "y"), req_num(rect, "w"), req_num(rect, "h")};
  constexpr double eps = 1e-9;
  if (r.x < -eps || r.y < -eps || r.x + r.w > 1.0 + eps || r.y + r.h > 1.0 + eps)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "crop_out_of_range", "crop must stay inside the source");
  if (r.w < kMinCropFraction - eps || r.h < kMinCropFraction - eps)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "crop_too_small", "crop must keep at least 5% per side");
  return r;
}

void cmd_clip_set_crop(Ctx& x) {
  const Id id = req_str(x.cmd, "clipId");
  Clip c = x.ed.clip(id);
  require_whole(c);
  const Json* rect = field(x.cmd, "rect");
  if (rect == nullptr) {
    c.transform.crop.reset();
  } else {
    c.transform.crop = crop_from_json(*rect);
  }
  x.ed.replace_clip(c);
}

void cmd_clip_set_fit(Ctx& x) {
  const auto fit = fit_from_string(req_str(x.cmd, "fit"));
  if (!fit) bad("fit must be 'fit' or 'fill'");
  for (const auto& id : id_list(x.cmd, "clipIds", "clipId")) {
    Clip c = x.ed.clip(id);
    require_visual(c);
    c.transform.fit = *fit;
    x.ed.replace_clip(c);
  }
}

void cmd_clip_apply_transform_to_track(Ctx& x) {
  const Id from = req_str(x.cmd, "fromClipId");
  const Clip src = x.ed.clip(from);
  require_whole(src);
  const int ti = x.ed.track_of(from);
  std::vector<Id> targets;
  for (const auto& item : x.ed.doc().tracks[static_cast<size_t>(ti)]->items)
    if (item->id != from && item->is_visual() && !has_layout(*item)) targets.push_back(item->id);
  for (const auto& id : targets) {
    Clip c = x.ed.clip(id);
    // Position/scale/rotation/flip only — never the crop (F-013 item 8).
    c.transform.x = src.transform.x;
    c.transform.y = src.transform.y;
    c.transform.scale = src.transform.scale;
    c.transform.rotation_deg = src.transform.rotation_deg;
    c.transform.flip_h = src.transform.flip_h;
    c.transform.flip_v = src.transform.flip_v;
    x.ed.replace_clip(c);
  }
  x.result["updated"] = targets;
}

// ---------------------------------------------------------------------------
// audio
// ---------------------------------------------------------------------------
void require_audio(const Clip& c) {
  if (c.type != ClipType::Video && c.type != ClipType::Audio)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "no_audio", c.id + " has no audio");
}

void cmd_clip_set_volume(Ctx& x) {
  const double v = req_num(x.cmd, "volume");
  if (v < 0.0 || v > kMaxVolume)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "volume_out_of_range", "volume must be 0 .. 4");
  for (const auto& id : id_list(x.cmd, "clipIds", "clipId")) {
    Clip c = x.ed.clip(id);
    require_audio(c);
    c.audio.volume = v;
    x.ed.replace_clip(c);
  }
}

void cmd_clip_set_muted(Ctx& x) {
  const bool muted = req_bool(x.cmd, "muted");
  for (const auto& id : id_list(x.cmd, "clipIds", "clipId")) {
    Clip c = x.ed.clip(id);
    require_audio(c);
    c.audio.muted = muted;
    x.ed.replace_clip(c);
  }
}

void cmd_clip_detach_audio(Ctx& x) {
  const Id id = req_str(x.cmd, "clipId");
  Clip video = x.ed.clip(id);
  if (video.type != ClipType::Video)
    throw CommandError(AC_ERR_INVALID_STATE, "no_audio", "only video clips can detach audio");
  if (video.audio.detached) throw CommandError(AC_ERR_INVALID_STATE, "already_detached", id);
  if (!x.ed.media(video.media_id).has_audio) throw CommandError(AC_ERR_INVALID_STATE, "no_audio", id);

  Clip audio;
  audio.id = x.ed.new_id("c");
  audio.type = ClipType::Audio;
  audio.media_id = video.media_id;
  audio.start_fl = video.start_fl;
  audio.src_in_fl = video.src_in_fl;
  audio.src_out_fl = video.src_out_fl;
  audio.speed = video.speed;
  audio.audio = video.audio;
  audio.audio.detached = false;
  audio.detached_from = video.id;
  // Mute regions live in source time and follow the audio (F-014 / F-051).
  if (video.extra.contains("muteRegions")) {
    audio.extra["muteRegions"] = video.extra["muteRegions"];
    video.extra["muteRegions"] = Json::array();
  }
  video.audio.detached = true;
  video.audio.fade_in_fl = video.audio.fade_out_fl = 0;  // they went with the audio (F-021 item 7)
  video.audio.curve.reset();
  x.ed.replace_clip(video);
  const Id audio_id = audio.id;
  const int ti = place_secondary(x.ed, std::move(audio), -1);
  add_created(x.result, audio_id);
  x.result["clipId"] = audio_id;
  x.result["trackId"] = x.ed.doc().tracks[static_cast<size_t>(ti)]->id;
}

// ---------------------------------------------------------------------------
// text.* (BE-TEXT, F-015, design-system §13)
// ---------------------------------------------------------------------------
// Validates a "text" object; the stored form is the normalised TextSpec JSON.
Json checked_text(const Json& t) {
  try {
    return text::TextSpec::from_json(t).to_json();
  } catch (const std::invalid_argument& e) {
    const std::string m = e.what();
    const size_t colon = m.find(':');
    throw CommandError(AC_ERR_INVALID_ARGUMENT, colon == std::string::npos ? "bad_text" : m.substr(0, colon),
                       colon == std::string::npos ? m : m.substr(colon + 2));
  }
}

Json text_fields(const Json& cmd, Json base) {
  for (const char* k : {"preset", "content", "words", "font"}) {
    if (!cmd.contains(k)) continue;
    if (cmd[k].is_null()) {
      base.erase(k);
    } else {
      base[k] = cmd[k];
    }
  }
  if (cmd.contains("content") && !cmd["content"].is_null()) base.erase("words");
  if (cmd.contains("words") && !cmd["words"].is_null()) base.erase("content");
  return base;
}

void cmd_text_add(Ctx& x) {
  Json t = checked_text(text_fields(x.cmd, Json::object()));
  Clip c;
  c.id = x.ed.new_id("c");
  c.type = ClipType::Text;
  int64_t dur = opt_i64(x.cmd, "durationFl").value_or(kDefaultImageDurationFl);
  if (!x.cmd.contains("durationFl") && t.contains("words") && !t["words"].empty())
    dur = t["words"].back().value("endFl", dur);
  dur = x.ed.snap(dur);
  if (dur < x.ed.min_clip() || dur > kMaxStillDurationFl)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "clip_too_short", "text duration out of range");
  set_duration(c, dur);
  c.text = std::move(t);
  const Id id = c.id;
  int ti = -1;
  if (auto tid = opt_str(x.cmd, "trackId")) {
    ti = x.ed.track_index(*tid);
  } else {
    for (size_t i = 0; i < x.ed.doc().tracks.size() && ti < 0; ++i)
      if (x.ed.doc().tracks[i]->type == TrackType::Text) ti = static_cast<int>(i);
    if (ti < 0) ti = x.ed.add_track(TrackType::Text);
  }
  put_clip(x.ed, std::move(c), ti, opt_i64(x.cmd, "atFl").value_or(0));
  add_created(x.result, id);
  x.result.update(clip_position(x.ed, id));
}

void cmd_text_update(Ctx& x) {
  const Id id = req_str(x.cmd, "clipId");
  Clip c = x.ed.clip(id);
  if (c.type != ClipType::Text) throw CommandError(AC_ERR_INVALID_ARGUMENT, "not_text", id + " is not a text clip");
  c.text = checked_text(text_fields(x.cmd, c.text.is_object() ? c.text : Json::object()));
  x.ed.replace_clip(c);
  x.result["clipId"] = id;
}

// ---------------------------------------------------------------------------
// track.*
// ---------------------------------------------------------------------------
void cmd_track_set_flag(Ctx& x, bool muted_flag) {
  const int ti = x.ed.track_index(req_str(x.cmd, "trackId"));
  const bool value = req_bool(x.cmd, muted_flag ? "muted" : "hidden");
  Track& t = x.ed.track_mut(ti);
  if (muted_flag) {
    t.muted = value;
  } else {
    t.hidden = value;
  }
}

// ---------------------------------------------------------------------------
// subclip.* (F-074)
// ---------------------------------------------------------------------------
Subclip& find_subclip(Ctx& x, const Id& id) {
  for (Subclip& s : x.ed.doc_mut().subclips)
    if (s.id == id) return s;
  throw CommandError(AC_ERR_NOT_FOUND, "subclip_not_found", id);
}

// Snaps to frames and checks the rules: inside the timeline, >= 1 s, no
// overlap with another child clip.
void check_range(Ctx& x, int64_t* start, int64_t* end, const Id& self) {
  const int64_t total = x.ed.doc().duration_fl();
  *start = std::max<int64_t>(0, x.ed.snap(*start));
  *end = *end >= total ? total : x.ed.snap(*end);
  if (*end - *start < kMinSubclipFl)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "subclip_too_short", "a child clip needs at least 1 second");
  for (const Subclip& s : x.ed.doc().subclips) {
    if (s.id != self && s.start_fl < *end && *start < s.end_fl)
      throw CommandError(AC_ERR_INVALID_ARGUMENT, "subclip_overlap", s.id);
  }
}

void sort_subclips(Ctx& x) {
  auto& v = x.ed.doc_mut().subclips;
  std::sort(v.begin(), v.end(), [](const Subclip& a, const Subclip& b) { return a.start_fl < b.start_fl; });
}

// null or blank = follow the title text again.
std::optional<std::string> title_value(const Json& cmd) {
  auto t = opt_str(cmd, "title");
  if (!t) return std::nullopt;
  if (utf8_length(*t) > 500) throw CommandError(AC_ERR_INVALID_ARGUMENT, "title_too_long", "more than 500 characters");
  const bool blank = t->find_first_not_of(" \t\r\n") == std::string::npos;
  if (blank) return std::nullopt;
  return text::nfc(*t);
}

Id add_subclip(Ctx& x, int64_t start, int64_t end) {
  check_range(x, &start, &end, {});
  if (x.ed.doc().subclips.size() >= kMaxSubclips)
    throw CommandError(AC_ERR_INVALID_STATE, "subclip_limit", "at most 200 child clips per project");
  Subclip s;
  s.id = x.ed.new_id("s");
  s.start_fl = start;
  s.end_fl = end;
  const Id id = s.id;
  x.ed.doc_mut().subclips.push_back(std::move(s));
  sort_subclips(x);
  return id;
}

void set_live_date(Ctx& x) {
  const auto d = opt_str(x.cmd, "liveDate");
  if (d && (d->size() != 8 || d->find_first_not_of("0123456789") != std::string::npos))
    bad("'liveDate' must be MMDDYYYY");
  Json h = x.ed.doc().highlight.is_object() ? x.ed.doc().highlight : Json::object();
  if (d) {
    h["liveDate"] = *d;
  } else {
    h.erase("liveDate");
  }
  x.ed.doc_mut().highlight = std::move(h);
}

void cmd_subclip_add(Ctx& x) {
  const Id id = add_subclip(x, req_i64(x.cmd, "startFl"), req_i64(x.cmd, "endFl"));
  find_subclip(x, id).title = title_value(x.cmd);
  x.result["subclipId"] = id;
}

// Cuts the talkshow in two at 'atFl' (F-063 item 14): the first time over the
// whole timeline, then the part that is there.
void cmd_subclip_split_part(Ctx& x) {
  auto& v = x.ed.doc_mut().subclips;
  if (!v.empty() && !has_parts(x.ed.doc()))
    throw CommandError(AC_ERR_INVALID_STATE, "has_subclips", "a project with child clips cannot be divided into parts");
  const int64_t end = x.ed.doc().duration_fl();
  const int64_t at = core::snap_to_frame(req_i64(x.cmd, "atFl"), x.ed.doc().settings.fps, core::Rounding::Nearest);
  if (v.empty() && end > 0) {
    Subclip whole;
    whole.id = x.ed.new_id("s");
    whole.end_fl = end;
    whole.part = true;
    v.push_back(std::move(whole));
  }
  const auto it = std::find_if(v.begin(), v.end(), [&](const Subclip& s) { return s.start_fl <= at && at < s.end_fl; });
  if (it == v.end() || at - it->start_fl < kMinSubclipFl || it->end_fl - at < kMinSubclipFl)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "part_too_short", "both sides need at least 1 s");
  if (v.size() >= kMaxSubclips) throw CommandError(AC_ERR_INVALID_STATE, "subclip_limit", "at most 200 parts per project");
  Subclip right;
  right.id = x.ed.new_id("s");
  right.start_fl = at;
  right.end_fl = it->end_fl;
  right.part = true;
  it->end_fl = at;
  x.result["leftId"] = it->id;
  x.result["subclipId"] = right.id;
  v.insert(it + 1, std::move(right));
  // The day in the file names, unless there is one.
  if (x.cmd.contains("liveDate") && !x.ed.doc().highlight.contains("liveDate")) set_live_date(x);
}

// Moves the borders of a part; its neighbours give or take.
void move_part(Ctx& x, const Id& id) {
  auto& v = x.ed.doc_mut().subclips;
  const size_t i = static_cast<size_t>(
      std::find_if(v.begin(), v.end(), [&](const Subclip& s) { return s.id == id; }) - v.begin());
  const auto snap = [&](int64_t t) {
    return core::snap_to_frame(t, x.ed.doc().settings.fps, core::Rounding::Nearest);
  };
  const auto border = [&](size_t left, int64_t at) {
    if (at - v[left].start_fl < kMinSubclipFl || v[left + 1].end_fl - at < kMinSubclipFl)
      throw CommandError(AC_ERR_INVALID_ARGUMENT, "part_too_short", "both sides need at least 1 s");
    v[left].end_fl = at;
    v[left + 1].start_fl = at;
  };
  const auto from = opt_i64(x.cmd, "startFl");
  const auto to = opt_i64(x.cmd, "endFl");
  // The ends of the talkshow stay where they are.
  if (from && i > 0 && *from != v[i].start_fl) border(i - 1, snap(*from));
  if (to && i + 1 < v.size() && *to != v[i].end_fl) border(i, snap(*to));
}

void cmd_subclip_update(Ctx& x) {
  const Id id = req_str(x.cmd, "subclipId");
  if (find_subclip(x, id).part) {
    move_part(x, id);
    if (x.cmd.contains("title")) find_subclip(x, id).title = title_value(x.cmd);
    x.result["subclipId"] = id;
    return;
  }
  Subclip s = find_subclip(x, id);
  if (x.cmd.contains("startFl") || x.cmd.contains("endFl")) {
    s.start_fl = opt_i64(x.cmd, "startFl").value_or(s.start_fl);
    s.end_fl = opt_i64(x.cmd, "endFl").value_or(s.end_fl);
    check_range(x, &s.start_fl, &s.end_fl, id);
  }
  if (x.cmd.contains("title")) s.title = title_value(x.cmd);
  find_subclip(x, id) = std::move(s);
  sort_subclips(x);
  x.result["subclipId"] = id;
}

void cmd_subclip_remove(Ctx& x) {
  const std::vector<Id> ids = id_list(x.cmd, "subclipIds", "subclipId");
  for (const Id& id : ids) find_subclip(x, id);
  auto& v = x.ed.doc_mut().subclips;
  v.erase(std::remove_if(v.begin(), v.end(),
                         [&](const Subclip& s) { return std::find(ids.begin(), ids.end(), s.id) != ids.end(); }),
          v.end());
  refit_parts(x.ed.doc_mut());
  x.result["removed"] = ids;
}

void cmd_subclip_set_options(Ctx& x) {
  Json h = x.ed.doc().highlight;
  const auto put = [&](const char* key, const Json& v) {
    if (v.is_null()) {
      h.erase(key);
    } else {
      h[key] = v;
    }
  };
  if (x.cmd.contains("startNumber")) {
    const auto n = opt_i64(x.cmd, "startNumber");
    if (n && (*n < 1 || *n > 9999)) bad("'startNumber' must be 1..9999");
    put("startNumber", x.cmd["startNumber"]);
  }
  if (x.cmd.contains("nameTemplate")) {
    const auto t = opt_str(x.cmd, "nameTemplate");
    if (t && utf8_length(*t) > 200) bad("'nameTemplate' is too long");
    put("nameTemplate", x.cmd["nameTemplate"]);
  }
  x.ed.doc_mut().highlight = std::move(h);
  if (x.cmd.contains("liveDate")) set_live_date(x);
}

// "Autocut highlight" without speech recognition: marks the range, puts the
// picture in the highlight layout, keeps one title over the whole range.
void cmd_subclip_autocut(Ctx& x) {
  if (x.ed.doc().settings.aspect != "9:16")
    throw CommandError(AC_ERR_INVALID_STATE, "not_portrait", "the highlight format needs a 9:16 project");
  Id id;
  bool created = false;
  if (auto given = opt_str(x.cmd, "subclipId")) {
    id = *given;
    find_subclip(x, id);
  } else {
    id = add_subclip(x, req_i64(x.cmd, "startFl"), req_i64(x.cmd, "endFl"));
    created = true;
  }
  const int64_t start = find_subclip(x, id).start_fl;
  const int64_t end = find_subclip(x, id).end_fl;

  // Picture: whole width, centred. Clips that also show outside the range are
  // cut at its edges so the rest keeps its own layout.
  const Json plain = transform_to_json(Transform{});
  std::vector<Clip> todo;
  for (const auto& c : x.ed.doc().main_track().items) {
    if (c->is_visual() && c->start_fl < end && c->end_fl() > start && transform_to_json(c->transform) != plain)
      todo.push_back(*c);
  }
  for (const Clip& c : todo) {
    Id target = c.id;
    const auto cut = [&](int64_t at) -> Id {
      Json r = Json::object();
      const Json cmd{{"cmd", "clip.split"}, {"clipId", target}, {"atFl", at}};
      Ctx sub{x.ed, cmd, r};
      cmd_clip_split(sub);
      return r.contains("rightId") ? r["rightId"].get<Id>() : Id();
    };
    const int64_t c_end = c.end_fl();
    if (start - c.start_fl >= x.ed.min_clip() && c_end - start >= x.ed.min_clip()) {
      const Id right = cut(start);
      if (!right.empty()) target = right;
    }
    if (c_end - end >= x.ed.min_clip() && end - x.ed.clip(target).start_fl >= x.ed.min_clip()) cut(end);
    Clip now = x.ed.clip(target);
    now.transform = Transform{};
    x.ed.replace_clip(now);
  }

  // Title.
  const auto content = opt_str(x.cmd, "content");
  const bool has_content = content && content->find_first_not_of(" \t\r\n") != std::string::npos;
  const bool keep = opt_bool(x.cmd, "keepText").value_or(false);
  Id title_id;
  if (const Clip* t = title_clip(x.ed.doc(), start, end)) {
    Clip c = x.ed.remove_clip(Id(t->id));
    if (has_content && !keep) c.text = checked_text(text_fields(Json{{"content", *content}}, c.text));
    drop_motion(c);  // titles of the format stand still (F-016 item 7)
    c.start_fl = start;
    set_duration(c, end - start);
    title_id = c.id;
    int ti = -1;
    for (size_t i = 0; i < x.ed.doc().tracks.size() && ti < 0; ++i)
      if (x.ed.doc().tracks[i]->type == TrackType::Text) ti = static_cast<int>(i);
    place_secondary(x.ed, std::move(c), ti);
  } else if (has_content) {
    Json cmd{{"cmd", "text.add"}, {"preset", text::kPresetTitle}, {"content", *content},
             {"atFl", start},     {"durationFl", end - start}};
    if (x.ed.doc().highlight.contains("titleFont")) cmd["font"] = x.ed.doc().highlight["titleFont"];
    Json r = Json::object();
    Ctx sub{x.ed, cmd, r};
    cmd_text_add(sub);
    title_id = r["clipId"].get<Id>();
  }
  x.result["subclipId"] = id;
  x.result["createdSubclip"] = created;
  x.result["titleClipId"] = title_id.empty() ? Json(nullptr) : Json(title_id);
  if (!title_id.empty()) x.result["clipId"] = title_id;  // adds textLayout to the result
  x.result["flags"] = title_id.empty() ? Json::array({"no_title"}) : Json::array();
}

// Same font for the title of every child clip, now and for later ones.
void cmd_subclip_set_title_font(Ctx& x) {
  const Json* font = field(x.cmd, "font");
  if (font == nullptr) bad("missing object 'font'");
  int updated = 0;
  Json stored;
  for (const Subclip& s : std::vector<Subclip>(x.ed.doc().subclips)) {
    const Clip* t = title_clip(x.ed.doc(), s.start_fl, s.end_fl);
    if (t == nullptr) continue;
    Clip c = *t;
    c.text = checked_text(text_fields(Json{{"font", *font}}, c.text));
    x.ed.replace_clip(c);
    ++updated;
  }
  stored = checked_text(Json{{"content", "a"}, {"font", *font}}).value("font", Json());
  if (!stored.is_null()) x.ed.doc_mut().highlight["titleFont"] = stored;
  x.result["updated"] = updated;
}

// Fills an empty project with a range of another one ("document" = its
// get_json "project"): the highlight project made from a project that is not
// 9:16 (Q-F074-4). Media keep their absolute paths.
void cmd_project_import_range(Ctx& x) {
  for (const auto& t : x.ed.doc().tracks)
    if (!t->items.empty()) throw CommandError(AC_ERR_INVALID_STATE, "project_not_empty", "import needs an empty project");
  const Json* src_json = field(x.cmd, "document");
  if (src_json == nullptr) bad("missing object 'document'");
  const Document src = document_from_json(*src_json);
  const int64_t start = std::max<int64_t>(0, req_i64(x.cmd, "startFl"));
  const int64_t end = std::min(req_i64(x.cmd, "endFl"), src.duration_fl());
  if (end <= start) bad("empty range");
  Document& d = x.ed.doc_mut();
  std::set<Id> used;
  std::vector<TrackPtr> tracks;
  for (const auto& t : src.tracks) {
    auto copy = std::make_shared<Track>(*t);
    copy->items.clear();
    for (const auto& c : t->items) {
      const int64_t lo = std::max(start, c->start_fl);
      const int64_t hi = std::min(end, c->end_fl());
      if (hi <= lo) continue;
      Clip n = *c;
      if (n.has_source_time()) {
        n.src_in_fl = c->src_in_fl + to_source(*c, lo - c->start_fl);
        if (hi < c->end_fl()) n.src_out_fl = c->src_in_fl + to_source(*c, hi - c->start_fl);
      } else {
        set_duration(n, hi - lo);
        shift_scene_kinds(n, c->start_fl - lo);
      }
      if (lo > c->start_fl) n.audio.fade_in_fl = 0;  // the edge with the fade was cut off
      if (hi < c->end_fl()) n.audio.fade_out_fl = 0;
      n.start_fl = lo - start;
      if (!n.media_id.empty()) used.insert(n.media_id);
      const Id image = background_media(clip_background(n));
      if (!image.empty()) used.insert(image);
      copy->items.push_back(std::make_shared<const Clip>(std::move(n)));
    }
    if (t->type == TrackType::Main || !copy->items.empty()) tracks.push_back(std::move(copy));
  }
  d.tracks = std::move(tracks);
  d.media.clear();
  for (const auto& m : src.media) {
    if (!used.count(m->id)) continue;
    auto copy = std::make_shared<MediaRef>(*m);
    // Relative paths start at the other project's folder: use what it resolved.
    const Json resolved = copy->extra.value("resolvedPath", Json());
    if (resolved.is_string()) copy->locator["absolute"] = resolved;
    copy->locator.erase("relative");
    // The caller copies the recording to the same place in this project.
    const Json recording = copy->extra.value("recordingId", Json());
    if (recording.is_string()) copy->locator["relative"] = "recordings/" + recording.get<std::string>() + ".wav";
    copy->extra.erase("resolvedPath");
    copy->extra.erase("status");
    d.media.push_back(std::move(copy));
  }
  // Clips keep their ids; replacement music outside the range did not come along.
  for (TrackPtr& t : d.tracks) {
    auto copy = std::make_shared<Track>(*t);
    for (ClipPtr& c : copy->items) {
      Clip n = *c;
      if (drop_music_links(n, &d)) c = std::make_shared<const Clip>(std::move(n));
    }
    t = std::move(copy);
  }
  x.ed.reset_tracks();
  x.ed.repack_main();
  refit_layouts(x.ed, src.settings.canvas_w, src.settings.canvas_h);
  carry_auto_volume(src, x.ed);
  if (src.extra.contains("creatorId")) d.extra["creatorId"] = src.extra["creatorId"];
  // File names default to the day of the live, not of this copy.
  if (src.extra.contains("createdAt")) d.extra["createdAt"] = src.extra["createdAt"];
  d.highlight = src.highlight;
  d.highlight.erase("startNumber");
  x.result["durationFl"] = d.duration_fl();
}

// Makes a project from a live (F-063): "highlight" = one vertical child clip
// with a title per question, "long" = the talk in 16:9, "source" = all of it.
// "phrases" of a clip (captions, relative to its start on the timeline) come
// from the engine, which has the transcript.
void cmd_talkshow_build(Ctx& x) {
  const std::string mode = req_str(x.cmd, "mode");
  const bool highlight = mode == "highlight";
  if (!highlight && mode != "long" && mode != "source") bad("mode must be highlight, long or source");
  const Json* media_json = field(x.cmd, "media");
  if (media_json == nullptr || !media_json->is_object()) bad("missing object 'media'");
  Document& d = x.ed.doc_mut();
  const bool empty = d.subclips.empty() && std::all_of(d.tracks.begin(), d.tracks.end(), [](const TrackPtr& t) { return t->items.empty(); });
  if (!empty && !opt_bool(x.cmd, "replace").value_or(false))
    throw CommandError(AC_ERR_INVALID_STATE, "project_not_empty", "talkshow.build needs an empty project or \"replace\"");
  if (!empty) {
    // The same live again keeps its media item, so nothing has to be opened anew.
    const Json* probe = field(*media_json, "probe");
    const std::string fp = probe != nullptr && probe->is_object() ? probe->value("fingerprint", std::string()) : std::string();
    d.media.erase(std::remove_if(d.media.begin(), d.media.end(), [&](const MediaPtr& m) { return fp.empty() || m->fingerprint != fp; }),
                  d.media.end());
    d.tracks = make_empty_document(d.id, d.name).tracks;
    d.subclips.clear();
    x.ed.reset_tracks();
  }

  Json added = Json::object();
  Ctx sub{x.ed, *media_json, added};
  cmd_media_add(sub);
  const MediaRef media = x.ed.media(added["mediaId"].get<Id>());
  if (media.kind != MediaKind::Video) throw CommandError(AC_ERR_INVALID_ARGUMENT, "no_video", "a live needs a picture");
  x.result["mediaId"] = media.id;

  Settings& s = d.settings;
  s.aspect = highlight ? "9:16" : "16:9";
  canvas_for_aspect(s.aspect, &s.canvas_w, &s.canvas_h);
  s.background = Settings{}.background;
  if (highlight) s.fps = {30, 1};
  // The frame of the editor is that of the project before: use the new one here.
  const core::Rational fps = s.fps;
  if (auto date = opt_str(x.cmd, "liveDate")) {
    std::string digits;
    for (const char c : *date)
      if (c >= '0' && c <= '9') digits += c;
    if (date->size() == 10 && digits.size() == 8 && (*date)[4] == '-' && (*date)[7] == '-') {
      digits = digits.substr(4) + digits.substr(0, 4);  // 2026-11-28 -> 11282026
    } else if (date->size() != 8 || digits.size() != 8) {
      bad("'liveDate' must be YYYY-MM-DD");
    }
    d.highlight["liveDate"] = digits;
  }
  std::optional<CropRect> crop;
  if (const Json* rect = field(x.cmd, "crop")) crop = crop_from_json(*rect);

  std::vector<LiveClip> clips;
  if (mode == "source") {
    clips.push_back({0, media.duration_fl, {}, {}});
  } else {
    const Json* list = field(x.cmd, "clips");
    clips = live_clips_from_json(list != nullptr ? *list : Json(), media.duration_fl);
  }
  if (highlight && clips.size() > kMaxSubclips)
    throw CommandError(AC_ERR_INVALID_STATE, "subclip_limit", "at most 200 child clips per project");

  Track& main = x.ed.track_mut(0);
  const Id main_id = main.id;
  struct Placed {
    int64_t start = 0, end = 0;
  };
  std::vector<Placed> placed;
  int64_t at = 0;
  for (const LiveClip& live : clips) {
    Placed p{at, at};
    for (SourceRange r : live_pieces(live, fps, media.duration_fl)) {
      // Long version: the next piece starts in the frame where this one ended.
      if (!highlight && !main.items.empty()) {
        const int64_t before = main.items.back()->src_out_fl;
        if (r.start_fl < before && r.start_fl > before - 2 * core::frame_to_flicks(1, fps)) r.start_fl = before;
        if (r.end_fl <= r.start_fl) continue;
      }
      Clip c;
      c.id = x.ed.new_id("c");
      c.media_id = media.id;
      c.type = ClipType::Video;
      c.start_fl = p.end;
      c.src_in_fl = r.start_fl;
      c.src_out_fl = r.end_fl;
      c.transform.crop = crop;
      p.end = c.end_fl();
      main.items.push_back(std::make_shared<const Clip>(std::move(c)));
    }
    if (p.end - p.start < (highlight ? kMinSubclipFl : d.min_clip_fl()))
      throw CommandError(AC_ERR_INVALID_ARGUMENT, highlight ? "subclip_too_short" : "clip_too_short", "clip " + std::to_string(placed.size()));
    at = p.end;
    placed.push_back(p);
  }

  Json ids = Json::array(), rows = Json::array();
  std::vector<CaptionRow> captions;
  std::vector<ClipPtr> titles;
  for (size_t i = 0; i < clips.size(); ++i) {
    const LiveClip& live = clips[i];
    const Placed& p = placed[i];
    Json row{{"startFl", p.start}, {"endFl", p.end}, {"titleClipId", nullptr}, {"flags", Json::array()}};
    if (highlight) {
      if (live.title.find_first_not_of(" \t\r\n") == std::string::npos) {
        row["flags"].push_back("no_title");
      } else {
        Json t{{"preset", text::kPresetTitle}, {"content", live.title}};
        if (d.highlight.contains("titleFont")) t["font"] = d.highlight["titleFont"];
        Clip c;
        c.id = x.ed.new_id("c");
        c.type = ClipType::Text;
        c.start_fl = p.start;
        c.text = checked_text(t);
        set_duration(c, p.end - p.start);
        row["titleClipId"] = c.id;
        titles.push_back(std::make_shared<const Clip>(std::move(c)));
      }
      Subclip child;
      child.id = x.ed.new_id("s");
      child.start_fl = p.start;
      child.end_fl = p.end;
      child.extra["talkshow"] = Json{{"sourceStartFl", live.start_fl}, {"sourceEndFl", live.end_fl}};
      ids.push_back(child.id);
      d.subclips.push_back(std::move(child));
      const Json* list = mode == "highlight" && x.cmd.contains("clips") ? &x.cmd["clips"][i] : nullptr;
      if (list != nullptr && list->contains("phrases"))
        for (const Json& phrase : (*list)["phrases"]) {
          std::vector<asr::Word> words = asr::words_from_json(phrase);
          for (asr::Word& w : words) {
            w.start_fl = std::clamp(w.start_fl + p.start, p.start, p.end - 1);
            w.end_fl = std::clamp(w.end_fl + p.start, w.start_fl + 1, p.end);
          }
          if (!words.empty()) captions.push_back({main_id, std::move(words)});
        }
    }
    rows.push_back(std::move(row));
  }
  if (!titles.empty()) {
    const int ti = x.ed.add_track(TrackType::Text);
    x.ed.track_mut(ti).items = std::move(titles);
  }
  size_t dropped = 0;
  // Captions snap to frames of the finished project, not of the one before.
  Editor finished(d, x.ed.ids());
  const size_t count = place_captions(finished, std::move(captions), Json{{"preset", text::kPresetKaraoke}}, &dropped, x.result);
  x.result.erase("trackId");
  d = finished.release();
  x.ed.reset_tracks();
  x.result["subclipIds"] = std::move(ids);
  x.result["clips"] = std::move(rows);
  x.result["captions"] = count;
}

using Handler = std::function<void(Ctx&)>;

const std::unordered_map<std::string, Handler>& handlers() {
  static const std::unordered_map<std::string, Handler> h = {
      {"project.set_name", cmd_project_set_name},
      {"project.set_creator", cmd_project_set_creator},
      {"project.set_aspect", cmd_project_set_aspect},
      {"project.set_fps", cmd_project_set_fps},
      {"media.add", cmd_media_add},
      {"media.relink", cmd_media_relink},
      {"clip.insert", cmd_clip_insert},
      {"clip.insert_many", cmd_clip_insert_many},
      {"clip.move", cmd_clip_move},
      {"clip.move_many", cmd_clip_move_many},
      {"clip.trim", cmd_clip_trim},
      {"clip.split", cmd_clip_split},
      {"clip.delete", cmd_clip_delete},
      {"clip.duplicate", cmd_clip_duplicate},
      {"clip.set_transform", cmd_clip_set_transform},
      {"clip.reset_transform", cmd_clip_reset_transform},
      {"clip.set_crop", cmd_clip_set_crop},
      {"clip.set_fit", cmd_clip_set_fit},
      {"clip.apply_transform_to_track", cmd_clip_apply_transform_to_track},
      {"clip.set_volume", cmd_clip_set_volume},
      {"clip.set_muted", cmd_clip_set_muted},
      {"clip.detach_audio", cmd_clip_detach_audio},
      {"project.import_range", cmd_project_import_range},
      {"talkshow.build", cmd_talkshow_build},
      {"subclip.add", cmd_subclip_add},
      {"subclip.update", cmd_subclip_update},
      {"subclip.remove", cmd_subclip_remove},
      {"subclip.split_part", cmd_subclip_split_part},
      {"subclip.set_options", cmd_subclip_set_options},
      {"subclip.autocut", cmd_subclip_autocut},
      {"subclip.set_title_font", cmd_subclip_set_title_font},
      {"clip.set_speed", [](Ctx& x) { cmd_set_speed(x.ed, x.cmd, x.result); }},
      {"clip.fit_duration", [](Ctx& x) { cmd_fit_duration(x.ed, x.cmd, x.result); }},
      {"clip.set_fade", [](Ctx& x) { cmd_set_fade(x.ed, x.cmd, x.result); }},
      {"clip.set_role", [](Ctx& x) { cmd_set_role(x.ed, x.cmd, x.result); }},
      {"music.add", [](Ctx& x) { cmd_music_add(x.ed, x.cmd, x.result); }},
      {"music.fit_end", [](Ctx& x) { cmd_music_fit_end(x.ed, x.cmd, x.result); }},
      {"music.replace", [](Ctx& x) { cmd_music_replace(x.ed, x.cmd, x.result); }},
      {"music.set_loop", [](Ctx& x) { cmd_music_set_loop(x.ed, x.cmd, x.result); }},
      {"clip.volume_kf.add", [](Ctx& x) { cmd_volume_kf_add(x.ed, x.cmd, x.result); }},
      {"clip.volume_kf.update", [](Ctx& x) { cmd_volume_kf_update(x.ed, x.cmd, x.result); }},
      {"clip.volume_kf.delete", [](Ctx& x) { cmd_volume_kf_delete(x.ed, x.cmd, x.result); }},
      {"clip.volume_kf.clear", [](Ctx& x) { cmd_volume_kf_clear(x.ed, x.cmd, x.result); }},
      {"clip.volume_kf.set_enabled", [](Ctx& x) { cmd_volume_kf_set_enabled(x.ed, x.cmd, x.result); }},
      {"scene.set_kind", [](Ctx& x) { cmd_scene_set_kind(x.ed, x.cmd, x.result); }},
      {"scene.clear_kind", [](Ctx& x) { cmd_scene_clear_kind(x.ed, x.cmd, x.result); }},
      {"music.auto_volume.apply", [](Ctx& x) { cmd_auto_volume_apply(x.ed, x.cmd, x.result); }},
      {"voice.add", [](Ctx& x) { cmd_voice_add(x.ed, x.cmd, x.result); }},
      {"background.set", [](Ctx& x) { cmd_set_background(x.ed, x.cmd, x.result); }},
      {"text.add", cmd_text_add},
      {"text.update", cmd_text_update},
      {"text.set_motion", [](Ctx& x) { cmd_set_motion(x.ed, x.cmd, x.result); }},
      {"text.apply_motion_to_track", [](Ctx& x) { cmd_apply_motion_to_track(x.ed, x.cmd, x.result); }},
      {"clip.set_opacity", [](Ctx& x) { cmd_set_opacity(x.ed, x.cmd, x.result); }},
      {"clip.set_frame", [](Ctx& x) { cmd_set_frame(x.ed, x.cmd, x.result); }},
      {"overlay.add", [](Ctx& x) { cmd_overlay_add(x.ed, x.cmd, x.result); }},
      {"overlay.place", [](Ctx& x) { cmd_overlay_place(x.ed, x.cmd, x.result); }},
      {"overlay.reorder", [](Ctx& x) { cmd_overlay_reorder(x.ed, x.cmd, x.result); }},
      {"overlay.cover", [](Ctx& x) { cmd_overlay_cover(x.ed, x.cmd, x.result); }},
      {"track.set_muted", [](Ctx& x) { cmd_track_set_flag(x, true); }},
      {"track.set_hidden", [](Ctx& x) { cmd_track_set_flag(x, false); }},
  };
  return h;
}

}  // namespace

bool is_ui_command(const Json& command) {
  return command.is_object() && command.value("cmd", std::string()) == "project.set_ui_state";
}

std::string coalesce_key(const Json& command) {
  if (!command.is_object()) return {};
  std::string key = command.value("cmd", std::string());
  for (const char* k : {"clipId", "clipIds", "trackId", "fromClipId", "mediaId", "edge", "subclipId", "regionId", "pointId"}) {
    if (command.contains(k)) {
      key += '|';
      key += k;
      key += '=';
      key += command[k].dump();
    }
  }
  // Commands that keep what they do not name: another field is another change.
  if (key.rfind("text.set_motion", 0) == 0 || key.rfind("clip.set_frame", 0) == 0 || key.rfind("clip.volume_kf.update", 0) == 0) {
    for (const char* k : {"in", "out", "radius", "border", "borderColor", "gain", "timelineFl", "curve"})
      if (command.contains(k)) key += std::string("|") + k;
  }
  return key;
}

CommandOutcome apply_command(const DocumentPtr& base, const Json& command, IdGenerator& ids) {
  if (!command.is_object()) bad("command must be a JSON object");
  const std::string name = req_str(command, "cmd");
  const auto& table = handlers();
  const auto it = table.find(name);
  const bool on_captions = is_caption_command(name);
  const bool on_mutes = is_mute_command(name);
  const bool on_layout = is_layout_command(name);
  if (it == table.end() && !on_captions && !on_mutes && !on_layout) throw CommandError(AC_ERR_NOT_IMPLEMENTED, "unknown_command", name);

  Editor ed(*base, ids);
  CommandOutcome out;
  Ctx ctx{ed, command, out.result};
  if (on_captions) {
    apply_caption_command(ed, name, command, out.result);
  } else if (on_mutes) {
    apply_mute_command(ed, name, command, out.result);
  } else if (on_layout) {
    apply_layout_command(ed, name, command, out.result);
  } else {
    it->second(ctx);
  }
  Document next = ed.release();
  const bool whole_project = name == "project.import_range" || name == "talkshow.build";
  if (!on_captions && !on_mutes && !on_layout && !whole_project) {
    refit_words(*base, next, name, command, out.result);
    captions_follow(*base, next, name);
  }
  check_sources(*base, next);
  // Child clips follow their content; a split moves nothing.
  if (!next.subclips.empty() && name.rfind("subclip.", 0) != 0 && name != "clip.split" && !whole_project) {
    std::set<Id> moved;
    if (name == "clip.move" || name == "clip.move_many") {
      for (const Id& id : id_list(command, "clipIds", "clipId")) moved.insert(id);
    }
    const std::vector<Id> gone = follow_content(*base, next, moved);
    refit_parts(next);
    if (!gone.empty()) out.result["removedSubclips"] = gone;
  }
  if (same_document(*base, next)) {
    out.doc = base;
    out.changed = false;
  } else {
    out.doc = std::make_shared<const Document>(std::move(next));
    out.changed = true;
  }
  return out;
}

}  // namespace ac::model
