#include "model/music.h"

#include <algorithm>
#include <set>
#include <vector>

#include "audio/loop_reader.h"
#include "model/mutes.h"
#include "model/scenes.h"
#include "model/source_ranges.h"
#include "model/volume_curve.h"

namespace ac::model {
namespace {

[[noreturn]] void bad(const std::string& detail) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_command", detail);
}

std::string read_string(const Json& cmd, const char* key) {
  const auto it = cmd.find(key);
  if (it == cmd.end() || !it->is_string()) bad(std::string("missing string '") + key + "'");
  return it->get<std::string>();
}

std::vector<Id> read_ids(const Json& cmd, const char* key) {
  const auto it = cmd.find(key);
  if (it == cmd.end() || !it->is_array() || it->empty()) bad(std::string("missing non-empty array '") + key + "'");
  std::vector<Id> ids;
  for (const Json& e : *it) {
    if (!e.is_string()) bad(std::string("'") + key + "' must contain strings");
    ids.push_back(e.get<Id>());
  }
  return ids;
}

int64_t read_int(const Json& cmd, const char* key) {
  const auto it = cmd.find(key);
  if (it == cmd.end() || !it->is_number_integer()) bad(std::string("missing integer '") + key + "'");
  return it->get<int64_t>();
}

void set_role(Clip& c, const std::string& role) {
  if (!c.extra.is_object()) c.extra = Json::object();
  if (role == kRoleOther) c.extra.erase("role");
  else c.extra["role"] = role;
}

Clip audio_clip(Editor& ed, const MediaRef& m, int64_t start, int64_t dur, const char* role) {
  Clip c;
  c.id = ed.new_id("c");
  c.type = ClipType::Audio;
  c.media_id = m.id;
  c.start_fl = start;
  c.src_in_fl = first_part(m).start_fl;
  set_duration(c, dur);
  set_role(c, role);
  return c;
}

const Clip& music_clip(const Editor& ed, const Id& id) {
  const Clip& c = ed.clip(id);
  if (!is_music(c)) throw CommandError(AC_ERR_INVALID_ARGUMENT, "no_music", id + " is not a music clip");
  return c;
}

const Clip& last_music(const Editor& ed) {
  const Clip* last = nullptr;
  for (const auto& t : ed.doc().tracks)
    for (const auto& c : t->items)
      if (is_music(*c) && (last == nullptr || c->end_fl() > last->end_fl())) last = c.get();
  if (last == nullptr) throw CommandError(AC_ERR_INVALID_STATE, "no_music", "the project has no music clip");
  return *last;
}

// Free length for a clip that grows to the right on its track.
int64_t room_after(const Editor& ed, const Clip& c) {
  int64_t room = INT64_MAX;
  const Track& track = *ed.doc().tracks[static_cast<size_t>(ed.track_of(c.id))];
  for (const auto& other : track.items)
    if (other->id != c.id && other->start_fl >= c.end_fl()) room = std::min(room, other->start_fl - c.start_fl);
  return room;
}

// Replacement music of a region keeps the fade of its region.
int64_t fade_out_kept(const Editor& ed, const Clip& c, const std::optional<MusicSpan>& span) {
  return span ? span->fade_fl : fade_out_for(ed, c);
}

}  // namespace

int64_t within_room(const Editor& ed, const Clip& c, const MediaRef& m, int64_t dur, Json& result) {
  const SourceRoom room = source_room(c, m);
  if (!room.out_partial) return dur;
  const int64_t have = ed.floor_frames(to_timeline(c, room.max_out_fl - c.src_in_fl));
  if (have >= dur) return dur;
  set_clamped(result);
  return std::max(have, ed.min_clip());
}

const MediaRef& song_media(const Editor& ed, const Id& id) {
  const MediaRef& m = ed.media(id);
  if (!m.has_audio) throw CommandError(AC_ERR_INVALID_ARGUMENT, "no_audio", id + " has no sound");
  return m;
}

int64_t song_length(const Editor& ed, const MediaRef& m) {
  const SourceRange part = first_part(m);
  const int64_t dur = ed.floor_frames(part.end_fl - part.start_fl);
  if (dur < ed.min_clip()) throw CommandError(AC_ERR_INVALID_ARGUMENT, "clip_too_short", "sound shorter than 0.1 s");
  return dur;
}

Clip music_clip_of(Editor& ed, const MediaRef& m, int64_t start_fl, int64_t duration_fl) {
  return audio_clip(ed, m, start_fl, duration_fl, kRoleMusic);
}

// No clip fits in what is left below the minimum length, so that still counts
// as the end of the video.
int64_t fade_out_for(const Editor& ed, const Clip& c) {
  const int64_t end = ed.doc().duration_fl();
  const int64_t gap = end - c.end_fl();
  return end > 0 && gap > -ed.frame() && gap < ed.min_clip() ? kMusicFadeOutAtEndFl : kMusicFadeOutFl;
}

bool is_looped(const Clip& c) {
  if (!is_music(c)) return false;
  const auto it = c.extra.find("loop");
  return it != c.extra.end() && it->is_boolean() && it->get<bool>();
}

int64_t loop_period_fl(const MediaRef& song) { return audio::sample_to_fl(audio::loop_period(song.duration_fl)); }

void shift_source(Clip& c, int64_t delta) {
  if (delta == 0) return;
  c.src_in_fl += delta;
  c.src_out_fl += delta;
  if (c.audio.curve) shift_curve(*c.audio.curve, delta);
  shift_scene_kinds(c, delta);
  if (!c.extra.is_object()) return;
  const auto move = [delta](Json& v) {
    if (v.is_number_integer()) v = v.get<int64_t>() + delta;
  };
  const auto speed = c.extra.find("speedSrc");
  if (speed != c.extra.end() && speed->is_object())
    for (const char* key : {"set", "full"})
      if (speed->contains(key)) move((*speed)[key]);
  const auto regions = c.extra.find("muteRegions");
  if (regions == c.extra.end() || !regions->is_array()) return;
  for (Json& r : *regions) {
    if (!r.is_object()) continue;
    for (const char* key : {"srcStartFl", "srcEndFl"})
      if (r.contains(key)) move(r[key]);
    if (r.contains("syllables") && r["syllables"].is_array())
      for (Json& t : r["syllables"]) move(t);
  }
}

Clip first_pass(const Document& doc, const MediaRef& song, const Clip& looped) {
  Clip c = looped;
  if (c.extra.is_object()) c.extra.erase("loop");
  const int64_t period = loop_period_fl(song);
  if (period > 0 && c.src_in_fl >= period) shift_source(c, -(c.src_in_fl / period) * period);
  const int64_t frame = std::max<int64_t>(1, doc.frame_fl());
  const int64_t old = c.duration_fl();
  int64_t left = to_timeline(c, std::max<int64_t>(0, song.duration_fl - c.src_in_fl));
  left -= left % frame;
  if (left >= old) return c;
  if (left < doc.min_clip_fl()) {  // only the last moment of the song: start a little earlier
    left = std::min(old, doc.min_clip_fl());
    c.src_in_fl = std::clamp<int64_t>(song.duration_fl - to_source(c, left), 0, c.src_in_fl);
  }
  set_duration(c, left);
  return c;
}

void set_loop_flag(Clip& c, const MediaRef& song, bool loop) {
  if (!c.extra.is_object()) c.extra = Json::object();
  if (!loop) {
    c.extra.erase("loop");
    return;
  }
  if (loop_period_fl(song) <= 0)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "too_short_to_loop", "only songs of 1 second or more can be looped");
  c.extra["loop"] = true;
}

void change_song(Clip& c, const MediaRef& m) {
  const Clip was = c;
  const int64_t dur = c.duration_fl();
  c.media_id = m.id;
  c.src_in_fl = first_part(m).start_fl;
  c.speed = Speed{};
  set_duration(c, dur);
  c.detached_from.clear();
  // These describe the old song (source time).
  if (c.extra.is_object())
    for (const char* key : {"speedSrc", "muteRegions", "needsReview", "loop"}) c.extra.erase(key);
  keep_curve_on_timeline(was, c);
}

std::string clip_role(const Clip& c) {
  if (c.type != ClipType::Audio || !c.extra.is_object()) return kRoleOther;
  const auto it = c.extra.find("role");
  if (it == c.extra.end() || !it->is_string()) return kRoleOther;
  const auto role = it->get<std::string>();
  return role == kRoleMusic || role == kRoleVoice ? role : kRoleOther;
}

bool is_music(const Clip& c) { return clip_role(c) == kRoleMusic; }

bool scanned_by_default(const Track& t, const Clip& c) {
  return t.type != TrackType::Overlay && c.has_source_time() && !is_music(c);
}

void cmd_set_role(Editor& ed, const Json& cmd, Json& result) {
  const std::vector<Id> ids = read_ids(cmd, "clipIds");
  if (std::set<Id>(ids.begin(), ids.end()).size() != ids.size()) bad("duplicate clip id");
  const Json role = cmd.value("role", Json());
  if (role != kRoleMusic && role != kRoleVoice && role != kRoleOther)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_role", "role must be music, voice or other");
  size_t count = 0, skipped = 0;
  for (const Id& id : ids) {
    Clip c = ed.clip(id);
    if (c.type != ClipType::Audio) {
      ++skipped;
      continue;
    }
    if (is_looped(c) && role != kRoleMusic)
      throw CommandError(AC_ERR_INVALID_STATE, "loop_needs_music", id + " is looped: turn the loop off first");
    set_role(c, role.get<std::string>());
    ed.replace_clip(c);
    ++count;
  }
  if (count == 0) throw CommandError(AC_ERR_INVALID_ARGUMENT, "not_audio", "only audio clips have a role");
  result["count"] = count;
  result["skipped"] = skipped;
}

void cmd_music_add(Editor& ed, const Json& cmd, Json& result) {
  const std::vector<Id> ids = read_ids(cmd, "mediaIds");
  const int64_t start = std::max<int64_t>(0, ed.snap(read_int(cmd, "atFl")));
  const int64_t end = ed.doc().duration_fl();
  const bool limited = end - start >= ed.min_clip();  // else: past the video, whole songs

  std::vector<Clip> clips;
  size_t skipped = 0, trimmed = 0;
  int64_t at = start;
  for (const Id& id : ids) {
    const MediaRef& m = song_media(ed, id);
    int64_t dur = song_length(ed, m);
    if (limited) {
      const int64_t room = end - at;
      if (room < ed.min_clip()) {
        ++skipped;
        continue;
      }
      if (dur > room) {
        dur = room;
        ++trimmed;
      }
    }
    Clip c = audio_clip(ed, m, at, dur, kRoleMusic);
    c.audio.fade_in_fl = kMusicFadeInFl;
    c.audio.fade_out_fl = fade_out_for(ed, c);
    at = c.end_fl();
    clips.push_back(std::move(c));
  }
  const int ti = ed.free_track(TrackType::Audio, -1, start, at);
  Json created = Json::array();
  for (Clip& c : clips) {
    created.push_back(c.id);
    ed.insert_sorted(ti, std::move(c));
  }
  result["clipIds"] = created;
  result["created"] = std::move(created);
  result["trackId"] = ed.doc().tracks[static_cast<size_t>(ti)]->id;
  result["skipped"] = skipped;
  result["trimmed"] = trimmed;
}

void cmd_music_fit_end(Editor& ed, const Json& cmd, Json& result) {
  const int64_t end = ed.doc().duration_fl();
  if (end <= 0) throw CommandError(AC_ERR_INVALID_STATE, "no_main_clip", "the main track is empty");
  const bool given = cmd.contains("clipId") && !cmd["clipId"].is_null();
  Clip c = given ? music_clip(ed, read_string(cmd, "clipId")) : last_music(ed);
  const int64_t want = end - c.start_fl;
  if (want < ed.min_clip())
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "clip_too_short", c.id + " starts at or after the end of the video");

  const bool looped = is_looped(c);  // never runs out
  int64_t dur = want;
  // What is left of the song; the last part of a frame only when it reaches the end.
  const SourceRoom room = source_room(c, ed.media(c.media_id));
  if (!looped || room.out_partial) {
    const int64_t have = to_timeline(c, room.max_out_fl - c.src_in_fl);
    if (have < want) {
      dur = std::max(c.duration_fl(), ed.floor_frames(have));
      if (room.out_partial) set_clamped(result);
    }
  }
  dur = std::min({dur, want, room_after(ed, c)});
  if (dur != c.duration_fl()) {
    set_duration(c, dur);
    if (!looped) c.src_out_fl = std::min(c.src_out_fl, std::max(room.max_out_fl, c.src_in_fl + 1));
  }
  c.audio.fade_out_fl = fade_out_for(ed, c);
  ed.replace_clip(c);
  result["clipId"] = c.id;
  result["durationFl"] = c.duration_fl();
  result["missingFl"] = std::max<int64_t>(0, want - c.duration_fl());
}

void cmd_music_replace(Editor& ed, const Json& cmd, Json& result) {
  Clip c = music_clip(ed, read_string(cmd, "clipId"));
  const MediaRef& m = song_media(ed, read_string(cmd, "mediaId"));
  const int64_t length = song_length(ed, m);
  const bool loop = is_looped(c) && loop_period_fl(m) > 0;
  int64_t dur = loop ? c.duration_fl() : std::min(c.duration_fl(), length);
  change_song(c, m);
  set_loop_flag(c, m, loop);
  if (loop) dur = within_room(ed, c, m, dur, result);
  set_duration(c, dur);
  c.audio.fade_out_fl = fade_out_kept(ed, c, music_span(ed.doc(), c.id));
  ed.replace_clip(c);
  result["clipId"] = c.id;
  result["durationFl"] = c.duration_fl();
}

void cmd_music_set_loop(Editor& ed, const Json& cmd, Json& result) {
  Clip c = music_clip(ed, read_string(cmd, "clipId"));
  const auto it = cmd.find("loop");
  if (it == cmd.end() || !it->is_boolean()) bad("missing boolean 'loop'");
  const bool loop = it->get<bool>();
  const MediaRef& m = ed.media(c.media_id);
  if (loop != is_looped(c)) {
    const auto span = music_span(ed.doc(), c.id);
    if (loop) {
      set_loop_flag(c, m, true);
      const int64_t end = span ? ed.snap(span->end_fl) : ed.doc().duration_fl();
      const int64_t dur = std::min(end - c.start_fl, room_after(ed, c));
      if (dur > c.duration_fl()) set_duration(c, std::max(c.duration_fl(), within_room(ed, c, m, dur, result)));
    } else {
      c = first_pass(ed.doc(), m, c);
    }
    c.audio.fade_out_fl = fade_out_kept(ed, c, span);
    ed.replace_clip(c);
  }
  result["clipId"] = c.id;
  result["durationFl"] = c.duration_fl();
  result["loop"] = loop;
}

void cmd_voice_add(Editor& ed, const Json& cmd, Json& result) {
  const std::string rec_id = read_string(cmd, "recordingId");
  const int64_t at = std::max<int64_t>(0, ed.snap(read_int(cmd, "atFl")));
  const Json name = cmd.value("name", Json());
  if (!name.is_null() && !name.is_string()) bad("'name' must be a string");
  const Json rec = cmd.value("recording", Json());
  if (!rec.is_object()) throw CommandError(AC_ERR_NOT_FOUND, "recording_not_found", rec_id);

  // A second clip of the same recording shares its media.
  const MediaRef* media = nullptr;
  for (const auto& m : ed.doc().media)
    if (m->extra.is_object() && m->extra.value("recordingId", Json()) == rec_id) media = m.get();
  Id media_id;
  if (media != nullptr) {
    media_id = media->id;
  } else {
    MediaRef m;
    m.id = ed.new_id("m");
    m.kind = MediaKind::Audio;
    m.has_audio = true;
    m.probe = rec.at("probe");
    m.duration_fl = m.probe.at("durationFl").get<int64_t>();
    m.fingerprint = m.probe.value("fingerprint", std::string());
    m.locator = Json{{"relative", rec.at("path")}, {"absolute", rec.at("absolute")}, {"platformRef", nullptr}};
    m.extra["recordingId"] = rec_id;
    if (name.is_string()) m.extra["name"] = name;
    media_id = m.id;
    ed.doc_mut().media.push_back(std::make_shared<const MediaRef>(std::move(m)));
  }
  const MediaRef& ref = ed.media(media_id);
  Clip c = audio_clip(ed, ref, at, song_length(ed, ref), kRoleVoice);
  if (name.is_string()) c.extra["name"] = name;
  const Id id = c.id;
  const int ti = ed.free_track(TrackType::Audio, -1, c.start_fl, c.end_fl());
  ed.insert_sorted(ti, std::move(c));
  result["clipId"] = id;
  result["mediaId"] = media_id;
  result["trackId"] = ed.doc().tracks[static_cast<size_t>(ti)]->id;
  result["created"] = Json::array({id});
}

}  // namespace ac::model
