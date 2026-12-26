#include "model/scenes.h"

#include <algorithm>
#include <array>
#include <cstdio>
#include <numeric>
#include <optional>

#include "audio/mixer.h"
#include "model/clip_timing.h"
#include "model/music.h"
#include "model/mutes.h"
#include "model/volume_curve.h"

namespace ac::model {
namespace {

struct KindRange {
  int64_t a = 0, b = 0;  // source time
  std::string kind;
};

bool is_fast(const Clip& c) { return c.speed.num * 2 > c.speed.den * 3; }

std::vector<KindRange> kinds_of(const Clip& c) {
  std::vector<KindRange> out;
  if (!c.extra.is_object() || !c.extra.contains("sceneKinds") || !c.extra["sceneKinds"].is_array()) return out;
  for (const Json& e : c.extra["sceneKinds"]) {
    if (!e.is_object() || !e.contains("srcInFl") || !e["srcInFl"].is_number_integer() || !e.contains("srcOutFl") ||
        !e["srcOutFl"].is_number_integer() || !e.contains("kind") || !e["kind"].is_string())
      continue;
    KindRange k{e["srcInFl"].get<int64_t>(), e["srcOutFl"].get<int64_t>(), e["kind"].get<std::string>()};
    if (k.b > k.a && is_scene_kind(k.kind)) out.push_back(std::move(k));
  }
  std::sort(out.begin(), out.end(), [](const auto& x, const auto& y) { return x.a < y.a; });
  return out;
}

void store_kinds(Clip& c, const std::vector<KindRange>& list) {
  if (!c.extra.is_object()) c.extra = Json::object();
  if (list.empty()) {
    c.extra.erase("sceneKinds");
    return;
  }
  Json j = Json::array();
  for (const KindRange& k : list) j.push_back(Json{{"srcInFl", k.a}, {"srcOutFl", k.b}, {"kind", k.kind}});
  c.extra["sceneKinds"] = std::move(j);
}

// Replaces [a, b) of the list by `kind`, or by nothing.
std::vector<KindRange> with_kind(const std::vector<KindRange>& list, int64_t a, int64_t b, const std::string& kind) {
  std::vector<KindRange> cut;
  for (const KindRange& k : list) {
    if (k.a < a) cut.push_back({k.a, std::min(k.b, a), k.kind});
    if (k.b > b) cut.push_back({std::max(k.a, b), k.b, k.kind});
  }
  if (!kind.empty()) cut.push_back({a, b, kind});
  std::sort(cut.begin(), cut.end(), [](const auto& x, const auto& y) { return x.a < y.a; });
  std::vector<KindRange> out;
  for (KindRange& k : cut) {
    if (!out.empty() && out.back().kind == k.kind && k.a - out.back().b <= kEdgeSlackFl) out.back().b = std::max(out.back().b, k.b);
    else out.push_back(std::move(k));
  }
  return out;
}

// Kinds set by hand, on the timeline.
std::vector<Scene> kinds_on_timeline(const Document& doc) {
  std::vector<Scene> out;
  for (const auto& c : doc.main_track().items) {
    for (const KindRange& k : kinds_of(*c)) {
      Scene s;
      s.start_fl = k.a <= c->src_in_fl + kEdgeSlackFl ? c->start_fl : timeline_position(*c, k.a);
      s.end_fl = k.b >= c->src_out_fl - kEdgeSlackFl ? c->end_fl() : timeline_position(*c, k.b);
      s.kind = k.kind;
      s.user = true;
      s.start_fl = std::max(s.start_fl, c->start_fl);
      s.end_fl = std::min(s.end_fl, c->end_fl());
      if (s.end_fl > s.start_fl) out.push_back(std::move(s));
    }
  }
  return out;
}

void set_kinds(Editor& ed, const Json& cmd, const std::string& kind, Json& result) {
  std::array<int64_t, 2> range{};
  const char* keys[] = {"startFl", "endFl"};
  for (size_t i = 0; i < range.size(); ++i) {
    const auto it = cmd.find(keys[i]);
    if (it == cmd.end() || !it->is_number_integer())
      throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_range", std::string("missing integer '") + keys[i] + "'");
    range[i] = it->get<int64_t>();
  }
  const auto [start, end] = range;
  if (ed.doc().main_track().items.empty())
    throw CommandError(AC_ERR_INVALID_STATE, "no_main_clip", "the main track is empty");
  if (start < 0 || end <= start || start >= ed.doc().duration_fl())
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_range", "startFl must be before endFl, inside the video");
  size_t count = 0;
  const std::vector<ClipPtr> items = ed.doc().main_track().items;
  for (const auto& item : items) {
    if (item->end_fl() <= start || item->start_fl >= end) continue;
    const int64_t a = start <= item->start_fl ? item->src_in_fl : source_position(*item, start);
    const int64_t b = end >= item->end_fl() ? item->src_out_fl : source_position(*item, end);
    if (b <= a) continue;
    Clip c = *item;
    store_kinds(c, with_kind(kinds_of(c), a, b, kind));
    if (same_clip(c, *item)) continue;
    ed.replace_clip(c);
    ++count;
  }
  result["count"] = count;
}

class Hash {
 public:
  void add(int64_t v) {
    for (int i = 0; i < 8; ++i) byte(static_cast<unsigned char>(static_cast<uint64_t>(v) >> (8 * i)));
  }
  void add(const std::string& s) {
    add(static_cast<int64_t>(s.size()));
    for (const char c : s) byte(static_cast<unsigned char>(c));
  }
  uint64_t value() const { return h_; }

 private:
  void byte(unsigned char b) { h_ = (h_ ^ b) * 1099511628211ull; }
  uint64_t h_ = 14695981039346656037ull;
};

}  // namespace

bool scene_mode_from(const std::string& s, SceneMode* out) {
  if (s != "voice" && s != "scenes") return false;
  *out = s == "voice" ? SceneMode::Voice : SceneMode::Scenes;
  return true;
}

bool is_scene_kind(const std::string& s) {
  static const std::array<const char*, 7> kinds{kSceneSpeech, kSceneBroll, kSceneTimelapse, "teaser", "montage", "magic", "film"};
  return std::any_of(kinds.begin(), kinds.end(), [&](const char* k) { return s == k; });
}

std::vector<SpeechPart> speech_parts(const Document& doc) {
  std::vector<SpeechPart> out;
  for (const auto& t : doc.tracks) {
    for (const auto& c : t->items) {
      if (!c->has_source_time() || is_music(*c) || is_fast(*c) || !(audio::clip_gain(doc, *t, *c) > 0.0f)) continue;
      const MediaRef* m = doc.find_media(c->media_id);
      if (m == nullptr) continue;
      int64_t pos = c->src_in_fl;
      for (const MuteRegion& r : mutes_of(*c)) {  // sorted; music regions never overlap
        if (!r.music) continue;
        if (r.start_fl > pos) out.push_back({c.get(), m, {pos, std::min(r.start_fl, c->src_out_fl)}});
        pos = std::max(pos, r.end_fl);
        if (pos >= c->src_out_fl) break;
      }
      if (pos < c->src_out_fl) out.push_back({c.get(), m, {pos, c->src_out_fl}});
    }
  }
  out.erase(std::remove_if(out.begin(), out.end(), [](const SpeechPart& p) { return p.source.end_fl <= p.source.start_fl; }), out.end());
  return out;
}

std::string scene_signature(const Document& doc, SceneMode mode) {
  const bool scenes = mode == SceneMode::Scenes;
  std::vector<uint64_t> clips;  // in any order: tracks do not matter
  for (const SpeechPart& p : speech_parts(doc)) {
    Hash h;
    h.add(p.media->fingerprint.empty() ? p.media->id : p.media->fingerprint);
    const Speed& speed = p.clip->speed;
    const int64_t unit = std::max<int64_t>(1, std::gcd(speed.num, speed.den));
    for (const int64_t v : {p.source.start_fl, p.source.end_fl, timeline_position(*p.clip, p.source.start_fl), speed.num / unit,
                            speed.den / unit})
      h.add(v);
    clips.push_back(h.value());
  }
  std::sort(clips.begin(), clips.end());
  Hash h;
  h.add(scenes ? 2 : 1);
  for (const uint64_t c : clips) h.add(static_cast<int64_t>(c));
  for (const auto& c : doc.main_track().items) {
    h.add(c->end_fl());
    if (scenes) h.add(c->has_source_time() && is_fast(*c) ? 1 : 0);
  }
  if (scenes) {
    for (const Scene& s : kinds_on_timeline(doc)) {
      h.add(s.start_fl);
      h.add(s.end_fl);
      h.add(s.kind);
    }
  }
  char text[24];
  std::snprintf(text, sizeof(text), "%016llx", static_cast<unsigned long long>(h.value()));
  return text;
}

std::vector<int64_t> scene_cuts(const Document& doc) {
  std::vector<int64_t> cuts;
  const auto& items = doc.main_track().items;
  for (size_t i = 1; i < items.size(); ++i) cuts.push_back(items[i]->start_fl);
  return cuts;
}

std::vector<Scene> build_scenes(const Document& doc, SceneMode mode, std::vector<SourceRange> speech) {
  const int64_t end = doc.duration_fl();
  if (end <= 0) return {};
  std::vector<Scene> layers{{0, end, kSceneBroll, false}};  // later ones win
  if (mode == SceneMode::Scenes)
    for (const auto& c : doc.main_track().items)
      if (c->has_source_time() && is_fast(*c)) layers.push_back({c->start_fl, c->end_fl(), kSceneTimelapse, false});

  for (SourceRange& s : speech) s = {std::max<int64_t>(0, s.start_fl), std::min(end, s.end_fl)};
  std::sort(speech.begin(), speech.end(), [](const auto& a, const auto& b) { return a.start_fl < b.start_fl; });
  std::vector<SourceRange> joined;
  for (const SourceRange& s : speech) {
    if (s.end_fl <= s.start_fl) continue;
    if (!joined.empty() && s.start_fl - joined.back().end_fl < kSpeechGapFl) joined.back().end_fl = std::max(joined.back().end_fl, s.end_fl);
    else joined.push_back(s);
  }
  for (const SourceRange& s : joined)
    if (s.end_fl - s.start_fl >= kMinSpeechFl) layers.push_back({s.start_fl, s.end_fl, kSceneSpeech, false});
  if (mode == SceneMode::Scenes)
    for (Scene& s : kinds_on_timeline(doc)) layers.push_back(std::move(s));

  // Every layer starts and ends at an edge; the last one that covers a piece wins.
  std::vector<int64_t> edges;
  for (const Scene& s : layers) {
    edges.push_back(s.start_fl);
    edges.push_back(s.end_fl);
  }
  std::sort(edges.begin(), edges.end());
  edges.erase(std::unique(edges.begin(), edges.end()), edges.end());
  std::vector<const Scene*> top(edges.size(), nullptr);
  for (const Scene& s : layers)
    for (auto i = static_cast<size_t>(std::lower_bound(edges.begin(), edges.end(), s.start_fl) - edges.begin()); edges[i] < s.end_fl; ++i)
      top[i] = &s;
  std::vector<Scene> out;
  for (size_t i = 0; i + 1 < edges.size(); ++i) {
    if (!out.empty() && out.back().kind == top[i]->kind && out.back().user == top[i]->user) out.back().end_fl = edges[i + 1];
    else out.push_back({edges[i], edges[i + 1], top[i]->kind, top[i]->user});
  }
  return out;
}

void shift_scene_kinds(Clip& c, int64_t delta) {
  std::vector<KindRange> list = kinds_of(c);
  if (list.empty() || delta == 0) return;
  for (KindRange& k : list) {
    k.a += delta;
    k.b += delta;
  }
  store_kinds(c, list);
}

void cmd_scene_set_kind(Editor& ed, const Json& cmd, Json& result) {
  const auto it = cmd.find("kind");
  if (it == cmd.end() || !it->is_string() || !is_scene_kind(it->get<std::string>()))
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_kind",
                       "kind must be speech, broll, timelapse, teaser, montage, magic or film");
  set_kinds(ed, cmd, it->get<std::string>(), result);
}

void cmd_scene_clear_kind(Editor& ed, const Json& cmd, Json& result) { set_kinds(ed, cmd, std::string(), result); }

}  // namespace ac::model
