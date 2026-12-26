#include "model/mutes.h"

#include <algorithm>
#include <cmath>
#include <map>
#include <set>

#include "asr/words.h"
#include "audio/sounds.h"
#include "model/music.h"
#include "text/unicode.h"

namespace ac::model {
namespace {

constexpr int64_t kMs = core::kFlicksPerMillisecond;
constexpr int64_t kMinRegion = 20 * kMs;
constexpr int kMaxCount = 10;
constexpr size_t kMaxPerClip = 2000;
constexpr int64_t kFadeStep = 50 * kMs;

[[noreturn]] void bad(const std::string& detail) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_command", detail);
}

const char* name_of(MuteMode m) {
  return m == MuteMode::Mute ? "mute" : m == MuteMode::Reduce ? "reduce" : "sound";
}

void store(Clip& c, std::vector<MuteRegion> list) {
  std::sort(list.begin(), list.end(), [](const auto& a, const auto& b) { return a.start_fl < b.start_fl; });
  if (!c.extra.is_object()) c.extra = Json::object();
  if (list.empty()) {
    c.extra.erase("muteRegions");
    return;
  }
  Json j = Json::array();
  for (const auto& r : list) j.push_back(to_json(r));
  c.extra["muteRegions"] = std::move(j);
}

const Clip& audible(Editor& ed, const Id& id) {
  const Clip& c = ed.clip(id);
  const MediaRef* m = c.has_source_time() ? ed.doc().find_media(c.media_id) : nullptr;
  if (m == nullptr || !m->has_audio || c.audio.detached)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "no_audio", id + " has no sound");
  return c;
}

int64_t source_at(const Clip& c, int64_t timeline_fl) {
  return c.src_in_fl + to_source(c, std::clamp(timeline_fl, c.start_fl, c.end_fl()) - c.start_fl);
}

// Music regions: mode, percent, fadeFl, label. The rest is about words.
void read_music_style(const Json& j, MuteRegion* r) {
  if (j.contains("mode")) {
    const Json& m = j["mode"];
    if (m != "mute" && m != "reduce")
      throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_mode", "music regions are muted or reduced");
    r->mode = m == "mute" ? MuteMode::Mute : MuteMode::Reduce;
  }
  try {
    if (j.contains("percent")) r->percent = std::clamp(5.0 * std::round(j["percent"].get<double>() / 5.0), 0.0, 50.0);
    if (j.contains("label")) r->label = j["label"].get<std::string>();
    if (j.contains("fadeFl")) {
      const int64_t f = std::clamp<int64_t>(j["fadeFl"].get<int64_t>(), 0, kMaxMusicRegionFadeFl);
      r->fade_fl = (f + kFadeStep / 2) / kFadeStep * kFadeStep;
    }
  } catch (const nlohmann::json::exception& e) {
    bad(std::string("region: ") + e.what());
  }
}

// About one syllable per 250 ms (item 4a).
int guessed_count(const MuteRegion& r) {
  return std::clamp(static_cast<int>(std::lround(static_cast<double>(r.end_fl - r.start_fl) / (250.0 * kMs))), 1, kMaxCount);
}

// "purpose" of the command: true = music.
std::optional<bool> read_purpose(const Json& j) {
  const auto it = j.find("purpose");
  if (it == j.end() || it->is_null()) return std::nullopt;
  if (*it != "word" && *it != "music") bad("purpose must be word or music");
  return *it == "music";
}

void make_music(MuteRegion* r) {
  r->music = true;
  if (r->mode == MuteMode::Sound) r->mode = MuteMode::Mute;
  r->percent = 5.0 * std::round(r->percent / 5.0);
  r->scope = "all";
  r->fade_fl = kMusicRegionFadeFl;
  r->count = 1;
  r->syllables.clear();
}

void make_word(MuteRegion* r) {
  r->music = false;
  r->scope = "voice";
  r->fade_fl = 0;
  r->music_clip.clear();
  r->count = guessed_count(*r);
}

// At least 0.5 s of the timeline (F-055 item 2): grows on both sides, inwards at
// an edge of the clip. True when the region changed.
bool widen(const Clip& c, MuteRegion* r) {
  int64_t a = 0, b = 0;
  if (!mute_on_timeline(c, *r, &a, &b)) return false;
  const int64_t want = std::min(kMinMusicRegionFl, c.duration_fl());
  if (b - a >= want - kMs / 100) return false;  // rounding of other speeds
  a = std::clamp(a - (want - (b - a)) / 2, c.start_fl, c.end_fl() - want);
  b = a + want;
  r->start_fl = std::min(r->start_fl, source_at(c, a));
  r->end_fl = std::max(r->end_fl, b >= c.end_fl() ? c.src_out_fl : source_at(c, b));
  return true;
}

// How to treat it: mode, sound, levelDb, percent, scope, label, count.
void read_style(const Json& j, MuteRegion* r) {
  if (r->music) return read_music_style(j, r);
  try {
    if (j.contains("mode")) {
      const std::string m = j["mode"].get<std::string>();
      if (m != "sound" && m != "mute" && m != "reduce") bad("mode must be sound, mute or reduce");
      r->mode = m == "mute" ? MuteMode::Mute : m == "reduce" ? MuteMode::Reduce : MuteMode::Sound;
    }
    if (j.contains("sound")) {
      r->sound = j["sound"].get<std::string>();
      if (!audio::is_sound(r->sound)) throw CommandError(AC_ERR_INVALID_ARGUMENT, "unknown_sound", r->sound);
    }
    if (j.contains("levelDb")) r->level_db = std::clamp(j["levelDb"].get<double>(), -40.0, -6.0);
    if (j.contains("percent")) r->percent = std::clamp(j["percent"].get<double>(), 0.0, 50.0);
    if (j.contains("scope")) r->scope = j["scope"].get<std::string>() == "all" ? "all" : "voice";
    if (j.contains("label")) r->label = j["label"].get<std::string>();
    if (j.contains("count")) {
      const int n = j["count"].get<int>();
      if (n < 1 || n > kMaxCount) bad("count must be 1..10");
      if (n != r->count) r->syllables.clear();
      r->count = n;
    }
    if (j.contains("syllables")) {
      r->syllables = j["syllables"].get<std::vector<int64_t>>();
      if (r->syllables.size() > kMaxCount) r->syllables.resize(kMaxCount);
      std::sort(r->syllables.begin(), r->syllables.end());
      if (!r->syllables.empty()) r->count = static_cast<int>(r->syllables.size());
    }
  } catch (const nlohmann::json::exception& e) {
    bad(std::string("region: ") + e.what());
  }
}

// Start and end from srcStartFl/srcEndFl, or startFl/endFl on the timeline.
void read_times(const Json& j, const Clip& c, MuteRegion* r) {
  const auto get = [&](const char* k, int64_t* out) {
    const auto it = j.find(k);
    if (it == j.end() || it->is_null()) return false;
    if (!it->is_number_integer()) bad(std::string("'") + k + "' must be an integer");
    *out = it->get<int64_t>();
    return true;
  };
  int64_t v = 0;
  if (get("srcStartFl", &v)) r->start_fl = v;
  else if (get("startFl", &v)) r->start_fl = source_at(c, v);
  if (get("srcEndFl", &v)) r->end_fl = v;
  else if (get("endFl", &v)) r->end_fl = source_at(c, v);
  r->start_fl = std::clamp(r->start_fl, c.src_in_fl, c.src_out_fl);
  r->end_fl = std::clamp(r->end_fl, c.src_in_fl, c.src_out_fl);
  if (r->end_fl - r->start_fl < (r->music ? 1 : kMinRegion))
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "region_too_short", "a mute region is at least 20 ms inside the clip");
}

// The replacement music a region names, if it is still there.
const Clip* linked_music(const Document& doc, const MuteRegion& r) {
  const Clip* c = r.music_clip.empty() ? nullptr : doc.clip(r.music_clip);
  return c != nullptr && is_music(*c) ? c : nullptr;
}

// Regions of the same purpose that touch `r` become part of it (item 3); its
// treatment wins. Replacement music: its own, else that of the earliest joined
// region that has some; no clip is moved or deleted. Returns the ids joined.
std::vector<Id> add_joined(const Document& doc, std::vector<MuteRegion>* list, MuteRegion r) {
  std::vector<MuteRegion> hit;
  for (auto it = list->begin(); it != list->end();) {
    if (it->id != r.id && it->music == r.music && it->start_fl <= r.end_fl && it->end_fl >= r.start_fl) {
      hit.push_back(*it);
      it = list->erase(it);
    } else {
      ++it;
    }
  }
  if (!hit.empty()) {
    hit.push_back(r);
    std::sort(hit.begin(), hit.end(), [](const auto& a, const auto& b) { return a.start_fl < b.start_fl; });
    std::vector<int64_t> syl;
    std::string label;
    int count = 0;
    bool timed = true;
    for (const auto& h : hit) {
      // The same word found twice is still one word.
      const bool inside = h.id != r.id && h.start_fl >= r.start_fl && h.end_fl <= r.end_fl;
      r.start_fl = std::min(r.start_fl, h.start_fl);
      r.end_fl = std::max(r.end_fl, h.end_fl);
      if (inside) continue;
      count += h.count;
      timed = timed && !h.syllables.empty();
      syl.insert(syl.end(), h.syllables.begin(), h.syllables.end());
      if (!h.label.empty() && label.find(h.label) == std::string::npos) label += (label.empty() ? "" : " ") + h.label;
    }
    r.count = std::clamp(count, 1, kMaxCount);
    r.syllables = timed && syl.size() <= kMaxCount ? syl : std::vector<int64_t>{};
    r.label = label;
  }
  std::vector<Id> joined;
  for (const auto& h : hit) {
    if (h.id == r.id) continue;
    joined.push_back(h.id);
    if (linked_music(doc, r) == nullptr && linked_music(doc, h) != nullptr) r.music_clip = h.music_clip;
  }
  if (r.music) {
    r.count = 1;
    r.syllables.clear();
  }
  list->push_back(std::move(r));
  return joined;
}

struct Target {
  Id clip, region;
};
// "all" = every word region, or every music region with "purpose":"music" in
// regions.remove: "remove all" on one panel never touches the regions of the other.
// {"all": true} or {"regions": [{"clipId","regionId"}]} or one {"clipId","regionId"}.
std::vector<Target> targets(const Editor& ed, const Json& cmd, bool all_music = false) {
  std::vector<Target> out;
  if (cmd.value("all", false)) {
    for (const auto& t : ed.doc().tracks)
      for (const auto& c : t->items)
        for (const auto& r : mutes_of(*c))
          if (r.music == all_music) out.push_back({c->id, r.id});
    return out;
  }
  const auto one = [&](const Json& j) {
    if (!j.is_object() || !j.contains("clipId") || !j.contains("regionId") || !j["clipId"].is_string() ||
        !j["regionId"].is_string())
      bad("regions need 'clipId' and 'regionId'");
    out.push_back({j["clipId"].get<std::string>(), j["regionId"].get<std::string>()});
  };
  if (cmd.contains("regions") && cmd["regions"].is_array()) {
    for (const auto& j : cmd["regions"]) one(j);
  } else {
    one(cmd);
  }
  for (const auto& t : out) {
    const auto list = mutes_of(ed.clip(t.clip));
    if (std::none_of(list.begin(), list.end(), [&](const auto& r) { return r.id == t.region; }))
      throw CommandError(AC_ERR_NOT_FOUND, "region_not_found", t.region);
  }
  return out;
}

// {"regions":[{"clipId", times, style..}], style..}: the style outside is the default.
void cmd_add(Editor& ed, const Json& cmd, Json& result) {
  const Json list = cmd.contains("regions") ? cmd["regions"] : Json::array({cmd});
  if (!list.is_array()) bad("'regions' must be an array");
  Json created = Json::array();
  std::map<Id, std::vector<MuteRegion>> by_clip;
  std::set<Id> mine;
  size_t widened = 0, merged = 0;
  for (const auto& j : list) {
    if (!j.is_object() || !j.contains("clipId") || !j["clipId"].is_string()) bad("each region needs 'clipId'");
    const Clip& c = audible(ed, j["clipId"].get<std::string>());
    auto it = by_clip.find(c.id);
    if (it == by_clip.end()) it = by_clip.emplace(c.id, mutes_of(c)).first;
    MuteRegion r;
    r.id = ed.new_id("r");
    if (read_purpose(j).value_or(read_purpose(cmd).value_or(false))) make_music(&r);
    read_times(j, c, &r);
    if (r.music && widen(c, &r)) ++widened;
    if (!r.music) r.count = guessed_count(r);
    read_style(cmd, &r);
    read_style(j, &r);
    r.source = j.value("source", cmd.value("source", std::string("manual"))) == "auto" ? "auto" : "manual";
    r.estimated = j.value("estimated", false);
    created.push_back(Json{{"clipId", c.id}, {"regionId", r.id}});
    mine.insert(r.id);
    for (const Id& id : add_joined(ed.doc(), &it->second, std::move(r))) merged += mine.count(id) == 0 ? 1 : 0;
    if (it->second.size() > kMaxPerClip) bad("too many regions in one clip");
  }
  for (auto& [id, regions] : by_clip) {
    Clip c = ed.clip(id);
    store(c, std::move(regions));
    ed.replace_clip(c);
  }
  result["count"] = created.size();
  // Regions added later may have taken in earlier ones.
  Json left = Json::array();
  for (const auto& j : created) {
    const auto now = mutes_of(ed.clip(j["clipId"].get<std::string>()));
    if (std::any_of(now.begin(), now.end(), [&](const auto& r) { return r.id == j["regionId"].get<std::string>(); }))
      left.push_back(j);
  }
  result["regions"] = std::move(left);
  result["widened"] = widened;
  result["merged"] = merged;
}

void cmd_update(Editor& ed, const Json& cmd, Json& result) {
  const std::vector<Target> list = targets(ed, cmd);
  const bool timed = cmd.contains("startFl") || cmd.contains("endFl") || cmd.contains("srcStartFl") || cmd.contains("srcEndFl");
  if (timed && list.size() != 1) bad("times can only change for one region");
  const std::optional<bool> purpose = read_purpose(cmd);
  size_t widened = 0, merged = 0, muted = 0;
  std::map<Id, std::set<Id>> by_clip;
  for (const auto& t : list) by_clip[t.clip].insert(t.region);
  for (const auto& [id, regions] : by_clip) {
    Clip c = ed.clip(id);
    std::vector<MuteRegion> all = mutes_of(c);
    std::vector<Id> placed;  // may touch others now
    for (auto& r : all) {
      if (!regions.count(r.id)) continue;
      if (timed) placed.push_back(r.id);
      if (purpose && *purpose != r.music) {
        if (*purpose && r.mode == MuteMode::Sound && !cmd.contains("mode")) ++muted;
        if (*purpose) make_music(&r);
        else make_word(&r);
        if (!timed) placed.push_back(r.id);
      }
      read_style(cmd, &r);
    }
    for (const Id& rid : placed) {
      const auto it = std::find_if(all.begin(), all.end(), [&](const auto& r) { return r.id == rid; });
      if (it == all.end()) continue;  // joined by the one before
      MuteRegion r = *it;
      all.erase(it);
      if (timed) {
        read_times(cmd, c, &r);
        r.estimated = false;
      }
      if (r.music && widen(c, &r)) ++widened;
      merged += add_joined(ed.doc(), &all, std::move(r)).size();
    }
    store(c, std::move(all));
    ed.replace_clip(c);
  }
  result["count"] = list.size();
  result["widened"] = widened;
  result["merged"] = merged;
  result["muted"] = muted;
}

void cmd_remove(Editor& ed, const Json& cmd, Json& result) {
  const std::vector<Target> list = targets(ed, cmd, read_purpose(cmd).value_or(false));
  std::map<Id, std::set<Id>> by_clip;
  for (const auto& t : list) by_clip[t.clip].insert(t.region);
  for (const auto& [id, regions] : by_clip) {
    Clip c = ed.clip(id);
    std::vector<MuteRegion> all = mutes_of(c);
    const std::set<Id>& gone = regions;
    all.erase(std::remove_if(all.begin(), all.end(), [&](const auto& r) { return gone.count(r.id) > 0; }), all.end());
    store(c, std::move(all));
    ed.replace_clip(c);
  }
  result["count"] = list.size();
}

// --- Replacement music (F-055 item 5) -----------------------------------------------

MuteRegion music_region(const Editor& ed, const Json& cmd, Id* clip_id) {
  const Target t = targets(ed, Json{{"clipId", cmd.value("clipId", Json())}, {"regionId", cmd.value("regionId", Json())}})[0];
  *clip_id = t.clip;
  for (auto& r : mutes_of(ed.clip(t.clip))) {
    if (r.id != t.region) continue;
    if (!r.music) throw CommandError(AC_ERR_INVALID_STATE, "not_music_region", t.region + " hides a word");
    return r;
  }
  throw CommandError(AC_ERR_NOT_FOUND, "region_not_found", t.region);
}

MusicSpan span_of(const Editor& ed, const Id& music, const MuteRegion& r) {
  auto span = music_span(ed.doc(), music);
  if (!span) throw CommandError(AC_ERR_NOT_FOUND, "region_not_found", r.id + " was trimmed away");
  span->fade_fl = r.fade_fl;
  return *span;
}

// Moves the music to its region, as long as the song allows.
void put_music(Editor& ed, Clip c, const MusicSpan& span, bool exists, Json& result) {
  const int64_t start = std::max<int64_t>(0, ed.snap(span.start_fl));
  int64_t dur = std::max(ed.min_clip(), ed.snap(span.end_fl) - start);
  const MediaRef& song = ed.media(c.media_id);
  if (!is_looped(c)) {
    const int64_t have = ed.floor_frames(to_timeline(c, song.duration_fl - c.src_in_fl));
    dur = std::min(dur, std::max(have, ed.min_clip()));
  }
  dur = within_room(ed, c, song, dur, result);
  c.start_fl = start;
  set_duration(c, dur);
  c.audio.fade_in_fl = c.audio.fade_out_fl = span.fade_fl;
  const Id id = c.id;
  int at = -1;
  if (exists) {
    const Id track = ed.doc().tracks[static_cast<size_t>(ed.track_of(id))]->id;
    ed.remove_clip(id);
    at = ed.track_index(track);
  } else {
    result["created"] = Json::array({id});
  }
  const int ti = ed.free_track(TrackType::Audio, at, start, start + dur);
  ed.insert_sorted(ti, std::move(c));
  result["musicClipId"] = id;
  result["trackId"] = ed.doc().tracks[static_cast<size_t>(ti)]->id;
  result["startFl"] = start;
  result["durationFl"] = dur;
}

void cmd_set_music(Editor& ed, const Json& cmd, Json& result) {
  Id clip_id;
  const MuteRegion r = music_region(ed, cmd, &clip_id);
  if (!cmd.contains("mediaId") || !cmd["mediaId"].is_string()) bad("missing string 'mediaId'");
  const Json loop = cmd.value("loop", Json());
  if (!loop.is_null() && !loop.is_boolean()) bad("'loop' must be a boolean");
  const MediaRef& m = song_media(ed, cmd["mediaId"].get<std::string>());
  const int64_t length = song_length(ed, m);

  MusicSpan span;
  Clip music;
  const Clip* now = linked_music(ed.doc(), r);
  const bool exists = now != nullptr;
  if (exists) {  // another song in the same clip; not said: it stays looped if it can
    span = span_of(ed, now->id, r);
    music = *now;
    const bool keep = is_looped(music) && loop_period_fl(m) > 0;
    change_song(music, m);
    set_loop_flag(music, m, loop.is_null() ? keep : loop.get<bool>());
  } else {
    Clip source = ed.clip(clip_id);
    if (!mute_on_timeline(source, r, &span.start_fl, &span.end_fl))
      throw CommandError(AC_ERR_NOT_FOUND, "region_not_found", r.id + " was trimmed away");
    span.fade_fl = r.fade_fl;
    music = music_clip_of(ed, m, span.start_fl, length);
    set_loop_flag(music, m, loop == true);
    std::vector<MuteRegion> all = mutes_of(source);
    for (auto& x : all)
      if (x.id == r.id) x.music_clip = music.id;
    store(source, std::move(all));
    ed.replace_clip(source);
  }
  put_music(ed, std::move(music), span, exists, result);
}

const Clip& music_of_region(const Editor& ed, const Json& cmd, MuteRegion* r) {
  Id clip_id;
  *r = music_region(ed, cmd, &clip_id);
  const Clip* c = linked_music(ed.doc(), *r);
  if (c == nullptr) throw CommandError(AC_ERR_INVALID_STATE, "no_region_music", r->id + " has no replacement music");
  return *c;
}

void cmd_realign_music(Editor& ed, const Json& cmd, Json& result) {
  MuteRegion r;
  const Clip c = music_of_region(ed, cmd, &r);
  put_music(ed, c, span_of(ed, c.id, r), true, result);
}

void cmd_clear_music(Editor& ed, const Json& cmd, Json& result) {
  MuteRegion r;
  const Id gone = music_of_region(ed, cmd, &r).id;
  std::vector<Clip> users;
  for (const auto& t : ed.doc().tracks) {
    for (const auto& c : t->items) {
      std::vector<MuteRegion> all = mutes_of(*c);
      bool uses = false;
      for (auto& x : all) {
        if (x.music_clip != gone) continue;
        x.music_clip.clear();
        uses = true;
      }
      if (!uses) continue;
      Clip n = *c;
      store(n, std::move(all));
      users.push_back(std::move(n));
    }
  }
  for (const Clip& c : users) ed.replace_clip(c);
  ed.remove_clip(gone);
  result["removed"] = Json::array({gone});
}

Json music_view(const Document& doc, const Clip& c, const MusicSpan& span) {
  const int64_t frame = std::max<int64_t>(1, doc.frame_fl());
  const MediaRef* m = doc.find_media(c.media_id);
  const bool looped = is_looped(c);
  const int64_t song_end = c.start_fl + to_timeline(c, std::max<int64_t>(0, (m != nullptr ? m->duration_fl : 0) - c.src_in_fl));
  const bool too_short = !looped && song_end < span.end_fl - frame;
  const int64_t end = too_short ? song_end : span.end_fl;
  const bool drift = std::abs(c.start_fl - span.start_fl) > frame || std::abs(c.end_fl() - end) > frame;
  return Json{{"clipId", c.id},   {"mediaId", c.media_id}, {"startFl", c.start_fl}, {"endFl", c.end_fl()},
              {"loop", looped},   {"short", too_short},    {"drift", drift}};
}

}  // namespace

std::optional<MusicSpan> music_span(const Document& doc, const Id& music_clip) {
  std::optional<MusicSpan> out;
  for (const auto& t : doc.tracks) {
    for (const auto& c : t->items) {
      if (!c->extra.is_object() || !c->extra.contains("muteRegions")) continue;
      for (const auto& r : mutes_of(*c)) {
        int64_t a = 0, b = 0;
        if (!r.music || r.music_clip != music_clip || !mute_on_timeline(*c, r, &a, &b)) continue;
        if (!out) out = MusicSpan{a, b, r.fade_fl};
        out->start_fl = std::min(out->start_fl, a);
        out->end_fl = std::max(out->end_fl, b);
      }
    }
  }
  return out;
}

bool drop_music_links(Clip& c, const Document* doc) {
  if (!c.extra.is_object()) return false;
  const auto it = c.extra.find("muteRegions");
  if (it == c.extra.end() || !it->is_array()) return false;
  bool changed = false;
  for (Json& r : *it) {
    if (!r.is_object() || !r.contains("musicClipId")) continue;
    const Json& id = r["musicClipId"];
    if (doc != nullptr && id.is_string() && doc->clip(id.get<std::string>()) != nullptr) continue;
    r.erase("musicClipId");
    changed = true;
  }
  return changed;
}

Json to_json(const MuteRegion& r) {
  Json j{{"id", r.id},           {"srcStartFl", r.start_fl}, {"srcEndFl", r.end_fl}, {"mode", name_of(r.mode)},
         {"sound", r.sound},     {"levelDb", r.level_db},    {"percent", r.percent}, {"count", r.count},
         {"scope", r.scope},     {"source", r.source}};
  if (!r.syllables.empty()) j["syllables"] = r.syllables;
  if (!r.label.empty()) j["label"] = r.label;
  if (r.estimated) j["estimated"] = true;
  if (r.music) {
    j["purpose"] = "music";
    j["fadeFl"] = r.fade_fl;
    if (!r.music_clip.empty()) j["musicClipId"] = r.music_clip;
  }
  return j;
}

std::vector<MuteRegion> mutes_of(const Clip& c) {
  std::vector<MuteRegion> out;
  if (!c.extra.is_object()) return out;
  const auto it = c.extra.find("muteRegions");
  if (it == c.extra.end() || !it->is_array()) return out;
  for (const auto& j : *it) {
    try {  // a file from another version: skip what is not understood
      MuteRegion r;
      r.id = j.at("id").get<std::string>();
      r.start_fl = j.at("srcStartFl").get<int64_t>();
      r.end_fl = j.at("srcEndFl").get<int64_t>();
      if (r.end_fl <= r.start_fl) continue;
      const std::string m = j.value("mode", std::string("sound"));
      r.mode = m == "mute" ? MuteMode::Mute : m == "reduce" ? MuteMode::Reduce : MuteMode::Sound;
      r.sound = j.value("sound", std::string("piu"));
      r.level_db = std::clamp(j.value("levelDb", -18.0), -40.0, -6.0);
      r.percent = std::clamp(j.value("percent", 10.0), 0.0, 50.0);
      r.count = std::clamp(j.value("count", 1), 1, kMaxCount);
      if (j.contains("syllables")) r.syllables = j["syllables"].get<std::vector<int64_t>>();
      r.scope = j.value("scope", std::string("voice"));
      r.source = j.value("source", std::string("manual"));
      r.label = j.value("label", std::string());
      r.estimated = j.value("estimated", false);
      r.music = j.value("purpose", std::string("word")) == "music";
      if (r.music) {
        if (r.mode == MuteMode::Sound) r.mode = MuteMode::Mute;
        r.fade_fl = std::clamp<int64_t>(j.value("fadeFl", kMusicRegionFadeFl), 0, kMaxMusicRegionFadeFl);
        r.music_clip = j.value("musicClipId", std::string());
      }
      out.push_back(std::move(r));
    } catch (const nlohmann::json::exception&) {
    }
  }
  return out;
}

bool mute_on_timeline(const Clip& c, const MuteRegion& r, int64_t* start, int64_t* end) {
  const int64_t a = std::max(r.start_fl, c.src_in_fl), b = std::min(r.end_fl, c.src_out_fl);
  if (b <= a) return false;
  *start = c.start_fl + to_timeline(c, a - c.src_in_fl);
  *end = b >= c.src_out_fl ? c.end_fl() : c.start_fl + to_timeline(c, b - c.src_in_fl);
  return *end > *start;
}

std::vector<MuteSlot> mute_slots(const Clip& c, const MuteRegion& r) {
  std::vector<MuteSlot> out;
  int64_t a = 0, b = 0;
  if (!mute_on_timeline(c, r, &a, &b)) return out;
  std::vector<int64_t> at = r.syllables;  // source
  if (at.empty())
    for (int i = 0; i < r.count; ++i) at.push_back(r.start_fl + (r.end_fl - r.start_fl) * i / r.count);
  for (const int64_t s : at) {
    if (s >= std::min(r.end_fl, c.src_out_fl)) continue;
    // A sound cut off by the start of the clip is not played, unless it is the only one.
    if (s < c.src_in_fl && s >= r.start_fl) continue;
    const int64_t t = std::max(a, c.start_fl + to_timeline(c, std::max(s, c.src_in_fl) - c.src_in_fl));
    if (!out.empty()) {
      if (t <= out.back().start_fl) continue;
      out.back().end_fl = t;
    }
    out.push_back({t, b});
  }
  if (out.empty()) out.push_back({a, b});
  return out;
}

bool is_mute_command(const std::string& cmd) {
  return cmd == "regions.add" || cmd == "regions.update" || cmd == "regions.remove" ||
         cmd == "regions.set_music" || cmd == "regions.realign_music" || cmd == "regions.clear_music";
}

void apply_mute_command(Editor& ed, const std::string& cmd, const Json& command, Json& result) {
  if (cmd == "regions.add") cmd_add(ed, command, result);
  else if (cmd == "regions.update") cmd_update(ed, command, result);
  else if (cmd == "regions.set_music") cmd_set_music(ed, command, result);
  else if (cmd == "regions.realign_music") cmd_realign_music(ed, command, result);
  else if (cmd == "regions.clear_music") cmd_clear_music(ed, command, result);
  else cmd_remove(ed, command, result);
}

Json mutes_view(const Document& doc) {
  std::vector<Json> rows;
  for (const auto& t : doc.tracks) {
    for (const auto& c : t->items) {
      for (const auto& r : mutes_of(*c)) {
        int64_t a = 0, b = 0;
        if (!mute_on_timeline(*c, r, &a, &b)) continue;
        Json j = to_json(r);
        j["clipId"] = c->id;
        j["trackId"] = t->id;
        j["startFl"] = a;
        j["endFl"] = b;
        if (const Clip* music = r.music ? linked_music(doc, r) : nullptr)
          j["music"] = music_view(doc, *music, *music_span(doc, music->id));
        rows.push_back(std::move(j));
      }
    }
  }
  std::stable_sort(rows.begin(), rows.end(), [](const Json& x, const Json& y) {
    return x["startFl"].get<int64_t>() < y["startFl"].get<int64_t>();
  });
  return Json(rows);
}

Json censored_text(const Document& doc, const Clip& cap) {
  if (cap.type != ClipType::Text || !cap.text.is_object()) return nullptr;
  const auto it = cap.text.find("words");
  if (it == cap.text.end() || !it->is_array() || it->empty()) return nullptr;
  std::vector<MuteSlot> slots;
  for (const auto& t : doc.tracks) {
    if (t->type == TrackType::Text || t->type == TrackType::Subtitle) continue;
    for (const auto& c : t->items) {
      if (c->start_fl >= cap.end_fl() || c->end_fl() <= cap.start_fl) continue;
      if (!c->extra.is_object() || !c->extra.contains("muteRegions")) continue;
      for (const auto& r : mutes_of(*c)) {
        if (r.music) continue;  // hides no word
        for (const auto& s : mute_slots(*c, r))
          if (s.start_fl < cap.end_fl() && s.end_fl > cap.start_fl) slots.push_back(s);
      }
    }
  }
  if (slots.empty()) return nullptr;
  std::vector<asr::Word> words = asr::words_from_json(*it);
  bool changed = false;
  for (size_t i = 0; i < words.size(); ++i) {
    asr::Word& w = words[i];
    const int64_t a = cap.start_fl + w.start_fl, b = cap.start_fl + w.end_fl;
    int64_t covered = 0;
    bool hit = false;
    for (const auto& s : slots) {
      const int64_t both = std::min(b, s.end_fl) - std::max(a, s.start_fl);
      if (both <= 0) continue;
      covered += both;
      // Half of the word, or half of one muted syllable: word ends are stretched over pauses.
      if (both * 2 >= s.end_fl - s.start_fl) hit = true;
    }
    if (!hit && covered * 2 < b - a) continue;
    // Keep the case of the first letter and the marks behind the word.
    const auto cps = text::utf8_decode(w.text);
    size_t end = cps.size();
    while (end > 0 && asr::word_key(text::utf8_encode({cps[end - 1]})).empty()) --end;
    if (end == 0) continue;
    const bool upper = i == 0 && asr::lower_cp(cps[0]) != cps[0];
    w.text = (upper ? "Piu" : "piu") + text::utf8_encode({cps.begin() + static_cast<std::ptrdiff_t>(end), cps.end()});
    changed = true;
  }
  if (!changed) return nullptr;
  Json out = cap.text;
  out["words"] = asr::words_to_json(words);
  return out;
}

}  // namespace ac::model
