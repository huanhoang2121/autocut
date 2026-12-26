#include "model/auto_volume.h"

#include <algorithm>
#include <cstdlib>
#include <optional>
#include <set>

#include "model/music.h"
#include "model/mutes.h"
#include "model/volume_curve.h"

namespace ac::model {
namespace {

struct Applied {  // VolumeCurve::applied
  std::string mode, signature;
  Json levels;
  bool has_span = false;
  int64_t from_fl = 0, to_fl = 0, src_fl = 0, num = 1, den = 1;
};

std::optional<Applied> applied_of(const VolumeCurve& curve) {
  const Json& j = curve.applied;
  if (!j.is_object() || !j.contains("mode") || !j["mode"].is_string()) return std::nullopt;
  Applied a;
  a.mode = j["mode"].get<std::string>();
  if (j.contains("signature") && j["signature"].is_string()) a.signature = j["signature"].get<std::string>();
  a.levels = j.contains("levels") ? j["levels"] : Json();
  const Json span = j.contains("span") ? j["span"] : Json();
  if (!span.is_object()) return a;
  const std::pair<const char*, int64_t*> fields[] = {
      {"fromFl", &a.from_fl}, {"toFl", &a.to_fl}, {"srcFl", &a.src_fl}, {"num", &a.num}, {"den", &a.den}};
  for (const auto& [key, value] : fields) {
    if (!span.contains(key) || !span[key].is_number_integer()) return a;
    *value = span[key].get<int64_t>();
  }
  a.has_span = a.num > 0 && a.den > 0;
  return a;
}

// The clip still plays the same part of the song at the same time, inside of
// what the points were made for.
bool in_place(const Document& doc, const Clip& c, const Applied& a) {
  const int64_t frame = std::max<int64_t>(1, doc.frame_fl());
  if (!a.has_span || a.num * c.speed.den != a.den * c.speed.num) return false;
  if (c.start_fl < a.from_fl - frame / 2 || c.end_fl() > a.to_fl + frame / 2) return false;
  return std::abs(source_position(c, a.from_fl) - a.src_fl) <= to_source(c, frame / 2) + 1;
}

class Signatures {  // each mode once, when it is needed
 public:
  explicit Signatures(const Document& doc) : doc_(doc) {}
  const std::string& of(SceneMode mode) {
    std::string& s = text_[mode == SceneMode::Voice ? 0 : 1];
    if (s.empty()) s = scene_signature(doc_, mode);
    return s;
  }

 private:
  const Document& doc_;
  std::string text_[2];
};

bool is_stale(const Document& doc, const Clip& c, const Applied& a, Signatures& now) {
  SceneMode mode{};
  return !scene_mode_from(a.mode, &mode) || a.signature != now.of(mode) || !in_place(doc, c, a);
}

// b goes on with the song where a stops: a split, not another clip.
bool continues(const Clip& a, const Clip& b) {
  return is_music(a) && is_music(b) && a.media_id == b.media_id && is_looped(a) == is_looped(b) && a.end_fl() == b.start_fl &&
         a.speed.num * b.speed.den == b.speed.num * a.speed.den && std::abs(a.src_out_fl - b.src_in_fl) <= core::kFlicksPerMillisecond;
}

struct MusicClip {
  Id id;
  bool joined_before = false, joined_after = false;  // by a clip that goes on with the song
  int64_t from_fl = 0, to_fl = 0;                    // the whole joined piece that is treated
};

[[noreturn]] void bad(const std::string& reason, const std::string& detail) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, reason, detail);
}

int64_t int_at(const Json& j, const char* key, const char* reason) {
  const auto it = j.find(key);
  if (it == j.end() || !it->is_number_integer()) bad(reason, std::string("missing integer '") + key + "'");
  return it->get<int64_t>();
}

bool given(const Json& cmd, const char* key) {
  const auto it = cmd.find(key);
  return it != cmd.end() && !it->is_null();
}

std::vector<MusicClip> wanted_clips(const Editor& ed, const Json& cmd, size_t* skipped) {
  std::set<Id> ids;
  const bool named = given(cmd, "clipIds");
  if (named) {
    if (!cmd["clipIds"].is_array() || cmd["clipIds"].empty()) bad("bad_command", "'clipIds' must be a non-empty array");
    for (const Json& e : cmd["clipIds"]) {
      if (!e.is_string()) bad("bad_command", "'clipIds' must contain strings");
      const Id id = e.get<Id>();
      if (!is_music(ed.clip(id))) bad("no_music", id + " is not a music clip");
      ids.insert(id);
    }
  }
  const Document& doc = ed.doc();
  std::vector<MusicClip> out;
  for (const auto& t : doc.tracks) {
    const size_t first = out.size();
    for (size_t i = 0; i < t->items.size(); ++i) {
      const Clip& c = *t->items[i];
      if (!is_music(c) || (named && ids.count(c.id) == 0)) continue;
      if (!named && music_span(doc, c.id)) {  // follows its region, not the scenes
        ++*skipped;
        continue;
      }
      MusicClip m;
      m.id = c.id;
      m.joined_before = i > 0 && continues(*t->items[i - 1], c);
      m.joined_after = i + 1 < t->items.size() && continues(c, *t->items[i + 1]);
      m.from_fl = c.start_fl;
      m.to_fl = c.end_fl();
      if (m.joined_before && out.size() > first && out.back().id == t->items[i - 1]->id) {
        m.from_fl = out.back().from_fl;
        for (size_t k = out.size(); k-- > first && out[k].from_fl == m.from_fl;) out[k].to_fl = m.to_fl;
      }
      out.push_back(std::move(m));
    }
  }
  if (out.empty()) throw CommandError(AC_ERR_INVALID_STATE, "no_music", "the project has no background music");
  return out;
}

std::map<std::string, double> read_levels(const Json& cmd, SceneMode mode, bool* clamped) {
  std::map<std::string, double> levels = default_levels(mode);
  if (given(cmd, "levels")) {
    if (!cmd["levels"].is_object()) bad("bad_command", "'levels' must be an object");
    for (const auto& [kind, v] : cmd["levels"].items()) {
      if (!is_scene_kind(kind)) bad("bad_kind", kind);
      if (!v.is_number() || !(v.get<double>() >= 0.0) || v.get<double>() > kMaxPointGain) bad("bad_gain", kind + ": levels are 0 .. 2");
      levels[kind] = v.get<double>();
    }
  }
  *clamped = levels[kSceneSpeech] < kMinSpeechLevel;
  if (*clamped) levels[kSceneSpeech] = kMinSpeechLevel;
  return levels;
}

std::vector<LevelSpan> read_scenes(const Json& cmd, std::map<std::string, double>& levels) {
  if (!given(cmd, "scenes") || !cmd["scenes"].is_array() || cmd["scenes"].empty()) bad("bad_range", "missing 'scenes'");
  std::vector<LevelSpan> spans;
  for (const Json& e : cmd["scenes"]) {
    if (!e.is_object()) bad("bad_range", "'scenes' must contain objects");
    const auto kind = e.find("kind");
    if (kind == e.end() || !kind->is_string() || !is_scene_kind(kind->get<std::string>())) bad("bad_kind", "unknown kind of scene");
    const LevelSpan s{int_at(e, "startFl", "bad_range"), int_at(e, "endFl", "bad_range"), levels[kind->get<std::string>()]};
    if (s.end_fl <= s.start_fl || (!spans.empty() && s.start_fl < spans.back().end_fl)) bad("bad_range", "scenes must be in order");
    spans.push_back(s);
  }
  return spans;
}

std::vector<int64_t> read_cuts(const Json& cmd) {
  std::vector<int64_t> cuts;
  if (!given(cmd, "cutsFl")) return cuts;
  if (!cmd["cutsFl"].is_array()) bad("bad_command", "'cutsFl' must be an array");
  for (const Json& e : cmd["cutsFl"]) {
    if (!e.is_number_integer()) bad("bad_command", "'cutsFl' must contain integers");
    cuts.push_back(e.get<int64_t>());
  }
  std::sort(cuts.begin(), cuts.end());
  return cuts;
}

// Points of the user on the joined piece the clip belongs to. The halves of a
// split may have been edited apart: each one decides about its own part.
std::vector<VolumePoint> user_points(const Document& doc, const std::vector<MusicClip>& clips, const MusicClip& of) {
  std::vector<VolumePoint> out;
  const Clip* self = doc.clip(of.id);
  for (const MusicClip& m : clips) {
    const Clip* c = doc.clip(m.id);
    if (c == nullptr || !c->audio.curve || c->media_id != self->media_id || m.from_fl != of.from_fl || m.to_fl != of.to_fl) continue;
    for (const VolumePoint& p : c->audio.curve->points) {
      const int64_t t = timeline_position(*c, p.src_fl);
      const bool outside = t < m.from_fl || t > m.to_fl;
      if (p.user && (point_inside(*c, p) || (m.id == of.id && outside))) out.push_back(p);
    }
  }
  tidy_points(&out);
  return out;
}

}  // namespace

std::map<std::string, double> default_levels(SceneMode mode) {
  std::map<std::string, double> levels;
  for (const char* kind : {kSceneSpeech, kSceneBroll, kSceneTimelapse, "teaser", "montage", "magic", "film"}) levels[kind] = 1.0;
  levels[kSceneSpeech] = 0.2;
  if (mode == SceneMode::Scenes) {
    levels[kSceneBroll] = 0.7;
    levels["film"] = 0.15;
  }
  return levels;
}

std::vector<LevelPoint> level_points(const std::vector<LevelSpan>& spans, const std::vector<int64_t>& cuts, int64_t start, int64_t end) {
  // Pieces of different levels that cover [start, end) without gaps.
  std::vector<LevelSpan> s;
  for (const LevelSpan& span : spans) {
    if (s.empty()) {
      s.push_back({start, end, span.level});
      continue;
    }
    if (span.start_fl <= start) s.back().level = span.level;
    else if (end - span.start_fl < kMinSceneFl) break;
    else if (span.start_fl - s.back().start_fl < kMinSceneFl) s.back().level = span.level;
    else if (span.level != s.back().level) {
      s.back().end_fl = span.start_fl;
      s.push_back({span.start_fl, end, span.level});
    }
    if (s.size() > 1 && s[s.size() - 2].level == s.back().level) {  // a sliver between two equal ones
      s.pop_back();
      s.back().end_fl = end;
    }
  }
  if (s.size() < 2) return {{start, s.empty() ? 1.0 : s.front().level}};

  const size_t n = s.size();
  const auto rises = [&](size_t i) { return i > 0 && i < n && s[i].level > s[i - 1].level; };
  const auto falls = [&](size_t i) { return i > 0 && i < n && s[i].level < s[i - 1].level; };
  // Where the rise into piece i starts: at a cut only when the level still
  // gets up in time.
  std::vector<int64_t> rise(n + 1, end);
  for (size_t i = 1; i < n; ++i) {
    rise[i] = s[i].start_fl;
    if (!rises(i)) continue;
    const auto cut = std::lower_bound(cuts.begin(), cuts.end(), s[i].start_fl);
    if (cut == cuts.end() || *cut > s[i].start_fl + kCutSearchFl) continue;
    if (*cut + kLevelRampFl + (falls(i + 1) ? kLevelRampFl : 0) <= s[i].end_fl) rise[i] = *cut;
  }

  std::vector<LevelPoint> out;
  const auto put = [&out](int64_t t, double gain) {
    if (!out.empty() && t <= out.back().at_fl) return;
    out.push_back({t, gain});
  };
  for (size_t i = 0; i < n; ++i) {
    const bool up_in = rises(i), last = i + 1 == n;
    int64_t from = up_in ? rise[i] + kLevelRampFl : s[i].start_fl;
    int64_t to = last ? end : falls(i + 1) ? s[i].end_fl - kLevelRampFl : rise[i + 1];
    if (up_in && last && from > end) {  // no time to get all the way up
      const double part = static_cast<double>(end - rise[i]) / static_cast<double>(kLevelRampFl);
      put(end, s[i - 1].level + (s[i].level - s[i - 1].level) * part);
      continue;
    }
    if (up_in && !last && from > to) {
      if (falls(i + 1)) {  // too short for both: up to a lower peak in the middle
        const double base = std::max(s[i - 1].level, s[i + 1].level);
        const double part = static_cast<double>(s[i].end_fl - rise[i]) / static_cast<double>(2 * kLevelRampFl);
        put(rise[i] + (s[i].end_fl - rise[i]) / 2, base + (s[i].level - base) * std::min(1.0, part));
        continue;
      }
      from = to;  // stairs: on to the next step
    }
    to = std::max(to, s[i].start_fl);
    if (i > 0) put(from, s[i].level);
    if (!last) put(to, s[i].level);
  }
  return out;
}

void cmd_auto_volume_apply(Editor& ed, const Json& cmd, Json& result) {
  SceneMode mode{};
  if (!given(cmd, "mode") || !cmd["mode"].is_string() || !scene_mode_from(cmd["mode"].get<std::string>(), &mode))
    bad("bad_command", "mode must be voice or scenes");
  const Json how = given(cmd, "userPoints") ? cmd["userPoints"] : Json();
  if (!how.is_null() && how != "keep" && how != "overwrite") bad("bad_command", "userPoints must be keep or overwrite");
  if (given(cmd, "resetVolume") && !cmd["resetVolume"].is_boolean()) bad("bad_command", "'resetVolume' must be a boolean");
  const bool reset = given(cmd, "resetVolume") && cmd["resetVolume"].get<bool>();
  if (!given(cmd, "signature") || !cmd["signature"].is_string()) bad("bad_command", "missing string 'signature'");
  bool clamped = false;
  std::map<std::string, double> levels = read_levels(cmd, mode, &clamped);
  const std::vector<LevelSpan> spans = read_scenes(cmd, levels);
  const std::vector<int64_t> cuts = read_cuts(cmd);
  const std::string signature = cmd["signature"].get<std::string>();
  if (signature != scene_signature(ed.doc(), mode))
    throw CommandError(AC_ERR_INVALID_STATE, "scenes_outdated", "the project changed after it was analysed");

  size_t skipped = 0;
  const std::vector<MusicClip> clips = wanted_clips(ed, cmd, &skipped);
  size_t by_user = 0;
  for (const MusicClip& m : clips) {
    const Clip& c = ed.clip(m.id);
    if (!c.audio.curve) continue;
    for (const VolumePoint& p : c.audio.curve->points) by_user += p.user && point_inside(c, p) ? 1 : 0;
  }
  if (by_user > 0 && how.is_null())
    throw CommandError(AC_ERR_INVALID_STATE, "user_points_exist", std::to_string(by_user) + " points were set by hand",
                       Json{{"userPoints", by_user}});

  const Document before = ed.doc();
  size_t points = 0, kept = 0;
  for (const MusicClip& m : clips) {
    Clip c = ed.clip(m.id);
    VolumeCurve curve;
    if (how == "keep") curve.points = user_points(before, clips, m);
    const std::vector<VolumePoint> user = curve.points;
    const int64_t room = to_source(c, kUserPointRoomFl);
    for (const LevelPoint& p : level_points(spans, cuts, m.from_fl, m.to_fl)) {
      VolumePoint v;
      v.src_fl = source_position(c, p.at_fl);
      v.gain = p.gain;
      v.user = false;
      const auto near = [&](int64_t src) { return std::abs(src - v.src_fl) <= room; };
      if (std::any_of(user.begin(), user.end(), [&](const auto& u) { return near(u.src_fl) || (u.auto_fl && near(*u.auto_fl)); }))
        continue;
      curve.points.push_back(std::move(v));
    }
    tidy_points(&curve.points);
    curve.applied = Json{{"mode", cmd["mode"]},
                         {"levels", levels},
                         {"signature", signature},
                         {"span", Json{{"fromFl", m.from_fl},
                                       {"toFl", m.to_fl},
                                       {"srcFl", source_position(c, m.from_fl)},
                                       {"num", c.speed.num},
                                       {"den", c.speed.den}}}};
    for (const VolumePoint& p : curve.points) {
      if (!point_inside(c, p)) continue;
      ++points;
      kept += p.user ? 1 : 0;
    }
    c.audio.curve = std::move(curve);
    if (c.audio.fade_in_fl == 0 && !m.joined_before) c.audio.fade_in_fl = kMusicFadeInFl;
    if (c.audio.fade_out_fl == 0 && !m.joined_after) c.audio.fade_out_fl = fade_out_for(ed, c);
    if (reset) c.audio.volume = 1.0;
    ed.replace_clip(c);
  }
  result["count"] = clips.size();
  result["points"] = points;
  result["keptUserPoints"] = kept;
  result["clamped"] = clamped;
  result["skipped"] = skipped;
}

Json music_volume_view(const Document& doc) {
  Json clips = Json::array();
  Signatures now(doc);
  for (const auto& t : doc.tracks) {
    for (const auto& c : t->items) {
      if (!c->audio.curve || !is_music(*c)) continue;
      size_t points = 0, user = 0;
      for (const VolumePoint& p : c->audio.curve->points) {
        if (!point_inside(*c, p)) continue;
        ++points;
        user += p.user ? 1 : 0;
      }
      const auto a = applied_of(*c->audio.curve);
      clips.push_back(Json{{"clipId", c->id},
                           {"enabled", c->audio.curve->enabled},
                           {"points", points},
                           {"userPoints", user},
                           {"mode", a ? Json(a->mode) : Json()},
                           {"levels", a ? a->levels : Json()},
                           {"stale", a && is_stale(doc, *c, *a, now)}});
    }
  }
  return Json{{"clips", std::move(clips)}};
}

void carry_auto_volume(const Document& src, Editor& ed) {
  Signatures old(src), now(ed.doc());
  std::vector<Clip> changed;
  for (const auto& t : ed.doc().tracks) {
    for (const auto& c : t->items) {
      if (!is_music(*c) || !c->audio.curve) continue;
      const auto a = applied_of(*c->audio.curve);
      SceneMode mode{};
      if (!a || !a->has_span || !scene_mode_from(a->mode, &mode)) continue;
      bool fresh = false;
      for (const auto& st : src.tracks)
        for (const auto& s : st->items)
          fresh = fresh || (is_music(*s) && s->audio.curve == c->audio.curve && !is_stale(src, *s, *a, old));
      if (!fresh) continue;
      Clip n = *c;
      Json& applied = n.audio.curve->applied;
      const int64_t from = timeline_position(n, a->src_fl);
      applied["signature"] = now.of(mode);
      applied["span"]["fromFl"] = from;
      applied["span"]["toFl"] = from + (a->to_fl - a->from_fl);
      changed.push_back(std::move(n));
    }
  }
  for (const Clip& c : changed) ed.replace_clip(c);
}

}  // namespace ac::model
