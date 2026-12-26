#include "model/volume_curve.h"

#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <functional>
#include <set>
#include <string>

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

bool given(const Json& cmd, const char* key) {
  const auto it = cmd.find(key);
  return it != cmd.end() && !it->is_null();
}

std::optional<double> read_gain(const Json& cmd) {
  if (!given(cmd, "gain")) return std::nullopt;
  const Json& g = cmd["gain"];
  if (!g.is_number() || !(g.get<double>() >= 0.0) || g.get<double>() > kMaxPointGain)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_gain", "gain must be 0 .. 2");
  return g.get<double>();
}

std::optional<bool> read_linear(const Json& cmd) {
  if (!given(cmd, "curve")) return std::nullopt;
  if (cmd["curve"] != "smooth" && cmd["curve"] != "linear") bad("curve must be smooth or linear");
  return cmd["curve"] == "linear";
}

std::optional<int64_t> read_time(const Json& cmd) {
  if (!given(cmd, "timelineFl")) return std::nullopt;
  if (!cmd["timelineFl"].is_number_integer()) bad("'timelineFl' must be an integer");
  return cmd["timelineFl"].get<int64_t>();
}

Clip clip_with_sound(const Editor& ed, const Id& id) {
  const Clip& c = ed.clip(id);
  if (!has_sound(ed.doc(), c)) throw CommandError(AC_ERR_INVALID_ARGUMENT, "no_audio", id + " has no sound");
  return c;
}

void point_result(const Clip& c, const VolumePoint& p, Json& result) {
  result["pointId"] = p.id;
  result["timelineFl"] = timeline_position(c, p.src_fl);
  result["gain"] = p.gain;
}

// Changes a point; an automatic one becomes the user's.
void change_point(VolumePoint& p, std::optional<double> gain, std::optional<bool> linear, std::optional<int64_t> src) {
  const VolumePoint was = p;
  if (gain) p.gain = *gain;
  if (linear) p.linear = *linear;
  if (src) p.src_fl = *src;
  if (p == was || was.user) return;
  p.user = true;
  p.auto_fl = was.src_fl;
}

// What music.auto_volume.apply stored, when it is complete.
Json* span_of(VolumeCurve& curve) {
  if (!curve.applied.is_object() || !curve.applied.contains("span")) return nullptr;
  Json& s = curve.applied["span"];
  if (!s.is_object()) return nullptr;
  for (const char* key : {"fromFl", "toFl", "srcFl", "num", "den"})
    if (!s.contains(key) || !s[key].is_number_integer()) return nullptr;
  return &s;
}

void for_curves(Editor& ed, const Json& cmd, Json& result, const std::function<void(Clip&)>& change) {
  const std::vector<Id> ids = read_ids(cmd, "clipIds");
  size_t count = 0;
  for (const Id& id : ids) {
    Clip c = ed.clip(id);
    if (!c.audio.curve) continue;
    change(c);
    ed.replace_clip(c);
    ++count;
  }
  if (count == 0) throw CommandError(AC_ERR_INVALID_STATE, "no_keyframes", "none of the clips has volume keyframes");
  result["count"] = count;
  result["skipped"] = ids.size() - count;
}

}  // namespace

Json to_json(const VolumeCurve& curve) {
  Json points = Json::array();
  for (const VolumePoint& p : curve.points) {
    Json j{{"id", p.id},
           {"srcFl", p.src_fl},
           {"gain", p.gain},
           {"curve", p.linear ? "linear" : "smooth"},
           {"origin", p.user ? "user" : "auto"}};
    if (p.auto_fl) j["autoFl"] = *p.auto_fl;
    points.push_back(std::move(j));
  }
  Json out{{"enabled", curve.enabled}, {"points", std::move(points)}};
  if (!curve.applied.is_null()) out["auto"] = curve.applied;
  return out;
}

std::optional<VolumeCurve> curve_from_json(const Json& j) {
  if (!j.is_object() || !j.contains("points") || !j["points"].is_array()) return std::nullopt;
  VolumeCurve curve;
  curve.enabled = !j.contains("enabled") || j["enabled"] != false;
  if (j.contains("auto") && j["auto"].is_object()) curve.applied = j["auto"];
  for (const Json& e : j["points"]) {
    if (!e.is_object() || !e.contains("srcFl") || !e["srcFl"].is_number_integer() || !e.contains("gain") || !e["gain"].is_number())
      continue;
    VolumePoint p;
    p.src_fl = e["srcFl"].get<int64_t>();
    const double gain = e["gain"].get<double>();
    if (!std::isfinite(gain)) continue;
    p.gain = std::clamp(gain, 0.0, kMaxPointGain);
    if (e.contains("id") && e["id"].is_string()) p.id = e["id"].get<Id>();
    p.linear = e.contains("curve") && e["curve"] == "linear";
    p.user = !e.contains("origin") || e["origin"] != "auto";
    if (p.user && e.contains("autoFl") && e["autoFl"].is_number_integer()) p.auto_fl = e["autoFl"].get<int64_t>();
    curve.points.push_back(std::move(p));
  }
  tidy_points(&curve.points);
  if (curve.points.empty()) return std::nullopt;
  return curve;
}

int64_t source_position(const Clip& c, int64_t t) noexcept {
  const int64_t rel = t - c.start_fl;
  return c.src_in_fl + (c.speed.num == c.speed.den ? rel : to_source(c, rel));
}

int64_t timeline_position(const Clip& c, int64_t src_fl) noexcept {
  const int64_t rel = src_fl - c.src_in_fl;
  return c.start_fl + (c.speed.num == c.speed.den ? rel : to_timeline(c, rel));
}

bool has_sound(const Document& doc, const Clip& c) {
  const MediaRef* m = c.has_source_time() && !c.audio.detached ? doc.find_media(c.media_id) : nullptr;
  return m != nullptr && m->has_audio;
}

bool point_inside(const Clip& c, const VolumePoint& p) { return p.src_fl >= c.src_in_fl && p.src_fl <= c.src_out_fl; }

double CurveReader::at(int64_t src) noexcept {
  if (points_.empty()) return 1.0;
  while (next_ > 0 && points_[next_ - 1].src_fl > src) --next_;
  while (next_ < points_.size() && points_[next_].src_fl <= src) ++next_;
  if (next_ == 0) return points_.front().gain;
  if (next_ == points_.size()) return points_.back().gain;
  const VolumePoint &a = points_[next_ - 1], &b = points_[next_];
  double u = static_cast<double>(src - a.src_fl) / static_cast<double>(b.src_fl - a.src_fl);
  if (!a.linear) u = u * u * (3.0 - 2.0 * u);
  return a.gain + (b.gain - a.gain) * u;
}

double curve_at(const std::vector<VolumePoint>& points, int64_t src) noexcept { return CurveReader(points).at(src); }

void tidy_points(std::vector<VolumePoint>* points) {
  std::stable_sort(points->begin(), points->end(), [](const auto& a, const auto& b) { return a.src_fl < b.src_fl; });
  points->erase(std::unique(points->begin(), points->end(), [](const auto& a, const auto& b) { return a.src_fl == b.src_fl; }),
                points->end());
  int next = 1;
  for (const VolumePoint& p : *points)
    if (p.id.size() > 1 && p.id.size() < 10 && p.id[0] == 'k') next = std::max(next, std::atoi(p.id.c_str() + 1) + 1);
  std::set<Id> seen;
  for (VolumePoint& p : *points) {
    if (p.id.empty() || !seen.insert(p.id).second) {
      p.id = "k" + std::to_string(next++);
      seen.insert(p.id);
    }
  }
}

void shift_curve(VolumeCurve& curve, int64_t delta) {
  for (VolumePoint& p : curve.points) {
    p.src_fl += delta;
    if (p.auto_fl) *p.auto_fl += delta;
  }
  if (Json* s = span_of(curve)) (*s)["srcFl"] = (*s)["srcFl"].get<int64_t>() + delta;
}

void keep_curve_on_timeline(const Clip& was, Clip& now) {
  if (!now.audio.curve) return;
  const auto moved = [&](int64_t src) { return source_position(now, timeline_position(was, src)); };
  VolumeCurve& curve = *now.audio.curve;
  for (VolumePoint& p : curve.points) {
    p.src_fl = moved(p.src_fl);
    if (p.auto_fl) p.auto_fl = moved(*p.auto_fl);
  }
  tidy_points(&curve.points);
  if (Json* s = span_of(curve)) {
    (*s)["srcFl"] = moved((*s)["srcFl"].get<int64_t>());
    (*s)["num"] = now.speed.num;
    (*s)["den"] = now.speed.den;
  }
}

Json heard_points(const Clip& c, int64_t start_fl, int64_t end_fl) {
  if (!c.audio.curve || !c.audio.curve->enabled) return Json();
  const std::vector<VolumePoint>& pts = c.audio.curve->points;
  const int64_t from = source_position(c, start_fl), to = source_position(c, end_fl);
  Json out = Json::array();
  for (size_t i = 0; i < pts.size(); ++i) {
    const bool before = i + 1 < pts.size() && pts[i + 1].src_fl <= from;
    const bool after = i > 0 && pts[i - 1].src_fl >= to;
    if (!before && !after) out.push_back(Json::array({pts[i].src_fl, pts[i].gain, pts[i].linear}));
  }
  return out;
}

void add_curve_view(const Clip& c, Json* clip_json) {
  if (!c.audio.curve) return;
  Json& points = (*clip_json)["audio"]["volumeKeyframes"]["points"];
  for (size_t i = 0; i < c.audio.curve->points.size(); ++i) {
    const VolumePoint& p = c.audio.curve->points[i];
    points[i]["timelineFl"] = timeline_position(c, p.src_fl);
    points[i]["inside"] = point_inside(c, p);
  }
}

void add_curve_views(const Track& t, Json* track_json) {
  for (size_t i = 0; i < t.items.size(); ++i)
    if (t.items[i]->audio.curve) add_curve_view(*t.items[i], &(*track_json)["items"][i]);
}

void cmd_volume_kf_add(Editor& ed, const Json& cmd, Json& result) {
  Clip c = clip_with_sound(ed, read_string(cmd, "clipId"));
  const auto time = read_time(cmd);
  if (!time) bad("missing integer 'timelineFl'");
  const auto gain = read_gain(cmd);
  const auto linear = read_linear(cmd);
  const int64_t t = std::clamp(*time, c.start_fl, c.end_fl());
  const int64_t src = std::clamp(source_position(c, t), c.src_in_fl, c.src_out_fl);
  if (!c.audio.curve) c.audio.curve.emplace();
  std::vector<VolumePoint>& points = c.audio.curve->points;

  VolumePoint* near = nullptr;
  int64_t best = ed.frame() + 1;
  for (VolumePoint& p : points) {
    const int64_t d = std::abs(timeline_position(c, p.src_fl) - t);
    if (point_inside(c, p) && d < best) {
      best = d;
      near = &p;
    }
  }
  if (near != nullptr) {
    change_point(*near, gain, linear, std::nullopt);
    point_result(c, *near, result);
  } else {
    VolumePoint p;
    p.src_fl = src;
    p.gain = gain ? *gain : curve_at(points, src);
    p.linear = linear.value_or(false);
    points.push_back(p);
    tidy_points(&points);
    for (const VolumePoint& q : points)
      if (q.src_fl == src) point_result(c, q, result);
  }
  ed.replace_clip(c);
}

void cmd_volume_kf_update(Editor& ed, const Json& cmd, Json& result) {
  Clip c = clip_with_sound(ed, read_string(cmd, "clipId"));
  const Id id = read_string(cmd, "pointId");
  const auto gain = read_gain(cmd);
  const auto linear = read_linear(cmd);
  const auto time = read_time(cmd);
  if (!gain && !linear && !time) bad("nothing to change");
  std::vector<VolumePoint> none;
  std::vector<VolumePoint>& points = c.audio.curve ? c.audio.curve->points : none;
  const auto it = std::find_if(points.begin(), points.end(), [&](const auto& p) { return p.id == id; });
  if (it == points.end()) throw CommandError(AC_ERR_NOT_FOUND, "point_not_found", id);
  std::optional<int64_t> src;
  if (time) {
    int64_t lo = c.start_fl, hi = c.end_fl();
    if (it != points.begin()) lo = std::max(lo, timeline_position(c, (it - 1)->src_fl) + ed.frame());
    if (it + 1 != points.end()) hi = std::min(hi, timeline_position(c, (it + 1)->src_fl) - ed.frame());
    if (lo <= hi) {
      const int64_t t = std::clamp(*time, lo, hi);
      if (t != timeline_position(c, it->src_fl)) src = std::clamp(source_position(c, t), c.src_in_fl, c.src_out_fl);
    }
  }
  change_point(*it, gain, linear, src);
  point_result(c, *it, result);
  ed.replace_clip(c);
}

void cmd_volume_kf_delete(Editor& ed, const Json& cmd, Json& result) {
  Clip c = ed.clip(read_string(cmd, "clipId"));
  const std::vector<Id> ids = read_ids(cmd, "pointIds");
  const std::set<Id> gone(ids.begin(), ids.end());
  std::vector<VolumePoint> none;
  std::vector<VolumePoint>& points = c.audio.curve ? c.audio.curve->points : none;
  for (const Id& id : gone)
    if (std::none_of(points.begin(), points.end(), [&](const auto& p) { return p.id == id; }))
      throw CommandError(AC_ERR_NOT_FOUND, "point_not_found", id);
  points.erase(std::remove_if(points.begin(), points.end(), [&](const auto& p) { return gone.count(p.id) > 0; }), points.end());
  if (points.empty()) c.audio.curve.reset();
  ed.replace_clip(c);
  result["count"] = gone.size();
}

void cmd_volume_kf_clear(Editor& ed, const Json& cmd, Json& result) {
  for_curves(ed, cmd, result, [](Clip& c) { c.audio.curve.reset(); });
}

void cmd_volume_kf_set_enabled(Editor& ed, const Json& cmd, Json& result) {
  if (!given(cmd, "enabled") || !cmd["enabled"].is_boolean()) bad("missing boolean 'enabled'");
  const bool on = cmd["enabled"].get<bool>();
  for_curves(ed, cmd, result, [on](Clip& c) { c.audio.curve->enabled = on; });
}

}  // namespace ac::model
