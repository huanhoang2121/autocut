#include "model/mutes.h"

#include <algorithm>
#include <cmath>
#include <map>
#include <set>

#include "asr/words.h"
#include "audio/sounds.h"
#include "text/unicode.h"

namespace ac::model {
namespace {

constexpr int64_t kMs = core::kFlicksPerMillisecond;
constexpr int64_t kMinRegion = 20 * kMs;
constexpr int kMaxCount = 10;
constexpr size_t kMaxPerClip = 2000;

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

// How to treat it: mode, sound, levelDb, percent, scope, label, count.
void read_style(const Json& j, MuteRegion* r) {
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
  if (r->end_fl - r->start_fl < kMinRegion)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "region_too_short", "a mute region is at least 20 ms inside the clip");
}

// Regions that touch `r` become part of it (item 3); its treatment wins.
void add_joined(std::vector<MuteRegion>* list, MuteRegion r) {
  std::vector<MuteRegion> hit;
  for (auto it = list->begin(); it != list->end();) {
    if (it->id != r.id && it->start_fl <= r.end_fl && it->end_fl >= r.start_fl) {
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
  list->push_back(std::move(r));
}

struct Target {
  Id clip, region;
};
// {"all": true} or {"regions": [{"clipId","regionId"}]} or one {"clipId","regionId"}.
std::vector<Target> targets(const Editor& ed, const Json& cmd) {
  std::vector<Target> out;
  if (cmd.value("all", false)) {
    for (const auto& t : ed.doc().tracks)
      for (const auto& c : t->items)
        for (const auto& r : mutes_of(*c)) out.push_back({c->id, r.id});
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
  for (const auto& j : list) {
    if (!j.is_object() || !j.contains("clipId") || !j["clipId"].is_string()) bad("each region needs 'clipId'");
    const Clip& c = audible(ed, j["clipId"].get<std::string>());
    auto it = by_clip.find(c.id);
    if (it == by_clip.end()) it = by_clip.emplace(c.id, mutes_of(c)).first;
    MuteRegion r;
    r.id = ed.new_id("r");
    read_times(j, c, &r);
    // Without syllables: about one per 250 ms (item 4a).
    r.count = std::clamp(static_cast<int>(std::lround(static_cast<double>(r.end_fl - r.start_fl) / (250.0 * kMs))), 1,
                         kMaxCount);
    read_style(cmd, &r);
    read_style(j, &r);
    r.source = j.value("source", cmd.value("source", std::string("manual"))) == "auto" ? "auto" : "manual";
    r.estimated = j.value("estimated", false);
    created.push_back(Json{{"clipId", c.id}, {"regionId", r.id}});
    add_joined(&it->second, std::move(r));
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
}

void cmd_update(Editor& ed, const Json& cmd, Json& result) {
  const std::vector<Target> list = targets(ed, cmd);
  const bool timed = cmd.contains("startFl") || cmd.contains("endFl") || cmd.contains("srcStartFl") || cmd.contains("srcEndFl");
  if (timed && list.size() != 1) bad("times can only change for one region");
  std::map<Id, std::set<Id>> by_clip;
  for (const auto& t : list) by_clip[t.clip].insert(t.region);
  for (const auto& [id, regions] : by_clip) {
    Clip c = ed.clip(id);
    std::vector<MuteRegion> all = mutes_of(c);
    for (auto& r : all)
      if (regions.count(r.id)) read_style(cmd, &r);
    if (timed) {
      const auto it = std::find_if(all.begin(), all.end(), [&](const auto& r) { return r.id == list[0].region; });
      MuteRegion r = *it;
      all.erase(it);
      read_times(cmd, c, &r);
      r.estimated = false;
      add_joined(&all, std::move(r));
    }
    store(c, std::move(all));
    ed.replace_clip(c);
  }
  result["count"] = list.size();
}

void cmd_remove(Editor& ed, const Json& cmd, Json& result) {
  const std::vector<Target> list = targets(ed, cmd);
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

}  // namespace

Json to_json(const MuteRegion& r) {
  Json j{{"id", r.id},           {"srcStartFl", r.start_fl}, {"srcEndFl", r.end_fl}, {"mode", name_of(r.mode)},
         {"sound", r.sound},     {"levelDb", r.level_db},    {"percent", r.percent}, {"count", r.count},
         {"scope", r.scope},     {"source", r.source}};
  if (!r.syllables.empty()) j["syllables"] = r.syllables;
  if (!r.label.empty()) j["label"] = r.label;
  if (r.estimated) j["estimated"] = true;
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
  return cmd == "regions.add" || cmd == "regions.update" || cmd == "regions.remove";
}

void apply_mute_command(Editor& ed, const std::string& cmd, const Json& command, Json& result) {
  if (cmd == "regions.add") cmd_add(ed, command, result);
  else if (cmd == "regions.update") cmd_update(ed, command, result);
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
      for (const auto& r : mutes_of(*c))
        for (const auto& s : mute_slots(*c, r))
          if (s.start_fl < cap.end_fl() && s.end_fl > cap.start_fl) slots.push_back(s);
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
