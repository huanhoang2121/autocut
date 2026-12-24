#include "model/music.h"

#include <algorithm>
#include <set>
#include <vector>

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

const MediaRef& song(const Editor& ed, const Id& id) {
  const MediaRef& m = ed.media(id);
  if (!m.has_audio) throw CommandError(AC_ERR_INVALID_ARGUMENT, "no_audio", id + " has no sound");
  return m;
}

// Whole frames of a file played from its start at 1x.
int64_t full_length(const Editor& ed, const MediaRef& m) {
  const int64_t dur = ed.floor_frames(m.duration_fl);
  if (dur < ed.min_clip()) throw CommandError(AC_ERR_INVALID_ARGUMENT, "clip_too_short", "sound shorter than 0.1 s");
  return dur;
}

Clip audio_clip(Editor& ed, const MediaRef& m, int64_t start, int64_t dur, const char* role) {
  Clip c;
  c.id = ed.new_id("c");
  c.type = ClipType::Audio;
  c.media_id = m.id;
  c.start_fl = start;
  set_duration(c, dur);
  set_role(c, role);
  return c;
}

// Fade out by where the clip ends (F-018 item 4). No clip fits in what is left
// below the minimum length, so that still counts as the end of the video.
int64_t fade_out_for(const Editor& ed, const Clip& c) {
  const int64_t end = ed.doc().duration_fl();
  const int64_t gap = end - c.end_fl();
  return end > 0 && gap > -ed.frame() && gap < ed.min_clip() ? kMusicFadeOutAtEndFl : kMusicFadeOutFl;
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

}  // namespace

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
    const MediaRef& m = song(ed, id);
    int64_t dur = full_length(ed, m);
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

  int64_t dur = want;
  // What is left of the song; the last part of a frame only when it reaches the end.
  const int64_t have = to_timeline(c, ed.media(c.media_id).duration_fl - c.src_in_fl);
  if (have < want) dur = std::max(c.duration_fl(), ed.floor_frames(have));
  const Track& track = *ed.doc().tracks[static_cast<size_t>(ed.track_of(c.id))];
  for (const auto& other : track.items)
    if (other->id != c.id && other->start_fl >= c.end_fl()) dur = std::min(dur, other->start_fl - c.start_fl);
  dur = std::min(dur, want);
  if (dur != c.duration_fl()) {
    set_duration(c, dur);
    c.src_out_fl = std::min(c.src_out_fl, std::max(ed.media(c.media_id).duration_fl, c.src_in_fl + 1));
  }
  c.audio.fade_out_fl = fade_out_for(ed, c);
  ed.replace_clip(c);
  result["clipId"] = c.id;
  result["durationFl"] = c.duration_fl();
  result["missingFl"] = std::max<int64_t>(0, want - c.duration_fl());
}

void cmd_music_replace(Editor& ed, const Json& cmd, Json& result) {
  Clip c = music_clip(ed, read_string(cmd, "clipId"));
  const MediaRef& m = song(ed, read_string(cmd, "mediaId"));
  const int64_t dur = std::min(c.duration_fl(), full_length(ed, m));
  c.media_id = m.id;
  c.src_in_fl = 0;
  c.speed = Speed{};
  set_duration(c, dur);
  c.detached_from.clear();
  // These describe the old song (source time).
  for (const char* key : {"speedSrc", "muteRegions", "needsReview"}) c.extra.erase(key);
  c.audio.fade_out_fl = fade_out_for(ed, c);
  ed.replace_clip(c);
  result["clipId"] = c.id;
  result["durationFl"] = c.duration_fl();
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
  Clip c = audio_clip(ed, ref, at, full_length(ed, ref), kRoleVoice);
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
