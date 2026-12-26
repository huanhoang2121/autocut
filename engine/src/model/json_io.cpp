#include "model/json_io.h"

#include <algorithm>
#include <set>

#include "model/background.h"
#include "model/motion.h"
#include "model/subclips.h"
#include "model/volume_curve.h"

namespace ac::model {
namespace {

// Removes the keys this engine models so that `extra` only keeps unknown ones.
Json strip(const Json& j, std::initializer_list<const char*> keys) {
  Json extra = Json::object();
  if (!j.is_object()) return extra;
  for (auto it = j.begin(); it != j.end(); ++it) {
    bool known = false;
    for (const char* k : keys) {
      if (it.key() == k) {
        known = true;
        break;
      }
    }
    if (!known) extra[it.key()] = it.value();
  }
  return extra;
}

Json with_extra(const Json& extra) { return extra.is_object() ? extra : Json::object(); }

template <class T>
T get_or(const Json& j, const char* key, T def) {
  if (!j.is_object()) return def;
  const auto it = j.find(key);
  if (it == j.end() || it->is_null()) return def;
  try {
    return it->get<T>();
  } catch (const nlohmann::json::exception&) {
    throw SchemaError(std::string("bad type for field '") + key + "'");
  }
}

std::string require_string(const Json& j, const char* key) {
  if (!j.is_object() || !j.contains(key) || !j[key].is_string())
    throw SchemaError(std::string("missing string field '") + key + "'");
  return j[key].get<std::string>();
}

}  // namespace

Json rational_to_json(core::Rational r) { return Json{{"num", r.num}, {"den", r.den}}; }

core::Rational rational_from_json(const Json& j) {
  core::Rational r{get_or<int64_t>(j, "num", 0), get_or<int64_t>(j, "den", 1)};
  return r;
}

Json speed_to_json(const Speed& s) {
  return Json{{"num", s.num}, {"den", s.den}, {"keepPitch", s.keep_pitch}};
}

Json transform_to_json(const Transform& t) {
  Json j{{"fit", to_string(t.fit)}, {"x", t.x},          {"y", t.y},          {"scale", t.scale},
         {"rotationDeg", t.rotation_deg}, {"flipH", t.flip_h}, {"flipV", t.flip_v}};
  if (t.crop) {
    j["crop"] = Json{{"x", t.crop->x}, {"y", t.crop->y}, {"w", t.crop->w}, {"h", t.crop->h}};
  } else {
    j["crop"] = nullptr;
  }
  return j;
}

Json to_json(const Clip& c) {
  Json j = with_extra(c.extra);
  j["id"] = c.id;
  j["type"] = to_string(c.type);
  if (!c.media_id.empty()) j["mediaId"] = c.media_id;
  j["startFl"] = c.start_fl;
  j["srcInFl"] = c.src_in_fl;
  j["srcOutFl"] = c.src_out_fl;
  j["durationFl"] = c.duration_fl();  // derived, for readers; ignored on load
  j["speed"] = speed_to_json(c.speed);
  if (c.is_visual()) j["transform"] = transform_to_json(c.transform);
  j["audio"] = Json{{"volume", c.audio.volume}, {"muted", c.audio.muted}, {"detached", c.audio.detached}};
  if (c.audio.fade_in_fl > 0) j["audio"]["fadeInFl"] = c.audio.fade_in_fl;
  if (c.audio.fade_out_fl > 0) j["audio"]["fadeOutFl"] = c.audio.fade_out_fl;
  if (c.audio.curve) j["audio"]["volumeKeyframes"] = to_json(*c.audio.curve);
  if (!c.detached_from.empty()) j["detachedFrom"] = c.detached_from;
  if (!c.text.is_null()) j["text"] = c.text;
  return j;
}

Clip clip_from_json(const Json& j) {
  if (!j.is_object()) throw SchemaError("clip must be an object");
  Clip c;
  c.id = require_string(j, "id");
  const auto type = clip_type_from_string(require_string(j, "type"));
  if (!type) throw SchemaError("unknown clip type in " + c.id);
  c.type = *type;
  c.media_id = get_or<std::string>(j, "mediaId", "");
  c.start_fl = get_or<int64_t>(j, "startFl", 0);
  c.src_in_fl = get_or<int64_t>(j, "srcInFl", 0);
  c.src_out_fl = get_or<int64_t>(j, "srcOutFl", 0);
  if (j.contains("speed")) {
    const Json& s = j["speed"];
    c.speed.num = get_or<int64_t>(s, "num", 10);
    c.speed.den = get_or<int64_t>(s, "den", 10);
    c.speed.keep_pitch = get_or<bool>(s, "keepPitch", true);
    if (c.speed.num <= 0 || c.speed.den <= 0) throw SchemaError("bad speed in " + c.id);
  }
  if (j.contains("transform") && j["transform"].is_object()) {
    const Json& t = j["transform"];
    const auto fit = fit_from_string(get_or<std::string>(t, "fit", "fit"));
    if (!fit) throw SchemaError("bad fit in " + c.id);
    c.transform.fit = *fit;
    c.transform.x = get_or<double>(t, "x", 0.0);
    c.transform.y = get_or<double>(t, "y", 0.0);
    c.transform.scale = get_or<double>(t, "scale", 1.0);
    c.transform.rotation_deg = get_or<double>(t, "rotationDeg", 0.0);
    c.transform.flip_h = get_or<bool>(t, "flipH", false);
    c.transform.flip_v = get_or<bool>(t, "flipV", false);
    if (t.contains("crop") && t["crop"].is_object()) {
      const Json& r = t["crop"];
      c.transform.crop = CropRect{get_or<double>(r, "x", 0.0), get_or<double>(r, "y", 0.0),
                                  get_or<double>(r, "w", 1.0), get_or<double>(r, "h", 1.0)};
    }
  }
  if (j.contains("audio") && j["audio"].is_object()) {
    const Json& a = j["audio"];
    c.audio.volume = get_or<double>(a, "volume", 1.0);
    c.audio.muted = get_or<bool>(a, "muted", false);
    c.audio.detached = get_or<bool>(a, "detached", false);
    c.audio.fade_in_fl = std::clamp<int64_t>(get_or<int64_t>(a, "fadeInFl", 0), 0, kMaxFadeFl);
    c.audio.fade_out_fl = std::clamp<int64_t>(get_or<int64_t>(a, "fadeOutFl", 0), 0, kMaxFadeFl);
    if (a.contains("volumeKeyframes")) c.audio.curve = curve_from_json(a["volumeKeyframes"]);
  }
  c.detached_from = get_or<std::string>(j, "detachedFrom", "");
  if (j.contains("text") && j["text"].is_object()) c.text = j["text"];
  if (c.src_out_fl < c.src_in_fl) throw SchemaError("srcOutFl < srcInFl in " + c.id);
  c.extra = strip(j, {"id", "type", "mediaId", "startFl", "srcInFl", "srcOutFl", "durationFl", "speed",
                      "transform", "audio", "detachedFrom", "text", "shownText"});
  strip_active_motion(&c.extra);
  return c;
}

Json to_json(const Track& t) {
  Json j = with_extra(t.extra);
  j["id"] = t.id;
  j["type"] = to_string(t.type);
  j["muted"] = t.muted;
  j["hidden"] = t.hidden;
  Json items = Json::array();
  for (const auto& c : t.items) items.push_back(to_json(*c));
  j["items"] = std::move(items);
  return j;
}

Track track_from_json(const Json& j) {
  if (!j.is_object()) throw SchemaError("track must be an object");
  Track t;
  t.id = require_string(j, "id");
  const auto type = track_type_from_string(require_string(j, "type"));
  if (!type) throw SchemaError("unknown track type in " + t.id);
  t.type = *type;
  t.muted = get_or<bool>(j, "muted", false);
  t.hidden = get_or<bool>(j, "hidden", false);
  if (j.contains("items")) {
    if (!j["items"].is_array()) throw SchemaError("items must be an array in " + t.id);
    for (const auto& item : j["items"]) t.items.push_back(std::make_shared<const Clip>(clip_from_json(item)));
  }
  if (t.type != TrackType::Main) {
    std::stable_sort(t.items.begin(), t.items.end(),
                     [](const ClipPtr& a, const ClipPtr& b) { return a->start_fl < b->start_fl; });
  }
  t.extra = strip(j, {"id", "type", "muted", "hidden", "items"});
  return t;
}

Json to_json(const MediaRef& m) {
  Json j = with_extra(m.extra);
  j["id"] = m.id;
  j["kind"] = to_string(m.kind);
  j["locator"] = m.locator;
  j["fingerprint"] = m.fingerprint;
  j["durationFl"] = m.duration_fl;
  j["hasVideo"] = m.has_video;
  j["hasAudio"] = m.has_audio;
  j["probe"] = m.probe;
  if (!m.partial.empty()) j["partial"] = partial_to_json(m);
  return j;
}

Json partial_to_json(const MediaRef& m) {
  Json ranges = Json::array();
  for (const SourceRange& r : m.partial) ranges.push_back(Json::array({r.start_fl, r.end_fl}));
  return Json{{"ranges", std::move(ranges)}, {"originalBytes", m.original_bytes}};
}

void partial_from_json(const Json& j, MediaRef* m) {
  const auto bad = [&]() -> SchemaError { return SchemaError("bad 'partial' of media " + m->id); };
  m->partial.clear();
  m->original_bytes = 0;
  if (j.is_null()) return;
  const auto ranges = j.is_object() ? j.find("ranges") : j.end();
  if (!j.is_object() || ranges == j.end() || !ranges->is_array() || ranges->empty()) throw bad();
  int64_t last = -1;
  for (const Json& r : *ranges) {
    if (!r.is_array() || r.size() != 2 || !r[0].is_number_integer() || !r[1].is_number_integer()) throw bad();
    const SourceRange s{r[0].get<int64_t>(), r[1].get<int64_t>()};
    if (s.start_fl <= last || s.end_fl <= s.start_fl) throw bad();
    last = s.end_fl;
    m->partial.push_back(s);
  }
  m->original_bytes = std::max<int64_t>(0, get_or<int64_t>(j, "originalBytes", 0));
}

MediaRef media_from_json(const Json& j) {
  if (!j.is_object()) throw SchemaError("media must be an object");
  MediaRef m;
  m.id = require_string(j, "id");
  const auto kind = media_kind_from_string(require_string(j, "kind"));
  if (!kind) throw SchemaError("unknown media kind in " + m.id);
  m.kind = *kind;
  m.locator = j.contains("locator") ? j["locator"] : Json::object();
  m.fingerprint = get_or<std::string>(j, "fingerprint", "");
  m.probe = j.contains("probe") ? j["probe"] : Json::object();
  m.duration_fl = get_or<int64_t>(j, "durationFl", get_or<int64_t>(m.probe, "durationFl", 0));
  m.has_video = get_or<bool>(j, "hasVideo", m.kind != MediaKind::Audio);
  m.has_audio = get_or<bool>(j, "hasAudio", m.kind == MediaKind::Audio);
  partial_from_json(j.contains("partial") ? j["partial"] : Json(), &m);
  m.extra = strip(j, {"id", "kind", "locator", "fingerprint", "durationFl", "hasVideo", "hasAudio", "probe", "partial"});
  return m;
}

Json to_json(const Settings& s) {
  return Json{{"aspect", s.aspect},
              {"canvas", Json::array({s.canvas_w, s.canvas_h})},
              {"fps", rational_to_json(s.fps)},
              {"background", s.background}};
}

Settings settings_from_json(const Json& j) {
  Settings s;
  s.aspect = get_or<std::string>(j, "aspect", "9:16");
  if (!canvas_for_aspect(s.aspect, &s.canvas_w, &s.canvas_h)) throw SchemaError("unsupported aspect " + s.aspect);
  if (j.contains("fps")) s.fps = rational_from_json(j["fps"]);
  if (!is_supported_fps(s.fps)) throw SchemaError("unsupported fps");
  if (j.contains("background")) s.background = upgrade_background(j["background"]);
  return s;
}

Json to_json(const Document& d) {
  Json j = with_extra(d.extra);
  j["format"] = "autocut.project";
  j["formatVersion"] = kFormatVersion;
  j["minReaderVersion"] = kMinReaderVersion;
  j["timebase"] = "flicks";
  j["id"] = d.id;
  j["name"] = d.name;
  j["settings"] = to_json(d.settings);
  Json media = Json::array();
  for (const auto& m : d.media) media.push_back(to_json(*m));
  j["media"] = std::move(media);
  Json tracks = Json::array();
  for (const auto& t : d.tracks) tracks.push_back(to_json(*t));
  j["tracks"] = std::move(tracks);
  j["durationFl"] = d.duration_fl();
  if (!d.subclips.empty()) {
    Json subs = Json::array();
    for (const Subclip& s : d.subclips) subs.push_back(to_json(s));
    j["subclips"] = std::move(subs);
  }
  if (!d.highlight.empty()) j["highlight"] = d.highlight;
  return j;
}

Document document_from_json(const Json& j) {
  if (!j.is_object()) throw SchemaError("document must be an object");
  Document d;
  d.id = require_string(j, "id");
  d.name = get_or<std::string>(j, "name", "");
  d.settings = settings_from_json(j.contains("settings") ? j["settings"] : Json::object());
  std::set<std::string> ids;
  auto unique = [&ids](const std::string& id) {
    if (id.empty() || !ids.insert(id).second) throw SchemaError("duplicate or empty id '" + id + "'");
  };
  if (j.contains("media")) {
    for (const auto& m : j["media"]) {
      auto ref = std::make_shared<const MediaRef>(media_from_json(m));
      unique(ref->id);
      d.media.push_back(std::move(ref));
    }
  }
  if (!j.contains("tracks") || !j["tracks"].is_array() || j["tracks"].empty())
    throw SchemaError("document needs a main track");
  for (const auto& tj : j["tracks"]) {
    Track t = track_from_json(tj);
    unique(t.id);
    for (const auto& c : t.items) {
      unique(c->id);
      if (!c->media_id.empty() && d.find_media(c->media_id) == nullptr)
        throw SchemaError("clip " + c->id + " references unknown media " + c->media_id);
    }
    d.tracks.push_back(std::make_shared<const Track>(std::move(t)));
  }
  if (d.tracks.front()->type != TrackType::Main) throw SchemaError("first track must be the main track");
  for (size_t i = 1; i < d.tracks.size(); ++i)
    if (d.tracks[i]->type == TrackType::Main) throw SchemaError("only one main track allowed");
  // Main track is gap-free: positions are derived from durations.
  {
    auto main = std::make_shared<Track>(*d.tracks.front());
    int64_t t = 0;
    for (auto& c : main->items) {
      if (c->start_fl != t) {
        auto fixed = std::make_shared<Clip>(*c);
        fixed->start_fl = t;
        c = std::move(fixed);
      }
      t = c->end_fl();
    }
    d.tracks.front() = std::move(main);
  }
  if (j.contains("subclips") && j["subclips"].is_array()) {
    for (const auto& sj : j["subclips"]) {
      Subclip s = subclip_from_json(sj);
      unique(s.id);
      s.end_fl = std::min(s.end_fl, d.duration_fl());
      if (s.end_fl > s.start_fl) d.subclips.push_back(std::move(s));
    }
    std::sort(d.subclips.begin(), d.subclips.end(),
              [](const Subclip& a, const Subclip& b) { return a.start_fl < b.start_fl; });
  }
  if (j.contains("highlight") && j["highlight"].is_object()) d.highlight = j["highlight"];
  d.extra = strip(j, {"format", "formatVersion", "minReaderVersion", "timebase", "id", "name", "settings",
                      "media", "tracks", "durationFl", "ui", "writer", "savedAt", "subclips", "highlight", "subclipExports",
                      "revision"});
  return d;
}

}  // namespace ac::model
