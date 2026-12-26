#include "model/overlay.h"

#include <algorithm>
#include <cmath>
#include <optional>
#include <set>

#include "model/region_layout.h"
#include "model/source_ranges.h"
#include "render/layout.h"

namespace ac::model {
namespace {

[[noreturn]] void bad(const std::string& detail) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_command", detail);
}
[[noreturn]] void bad_value(const std::string& detail) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_value", detail);
}
[[noreturn]] void not_overlay(const Id& id) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "not_overlay", id + " is not a picture on an overlay track");
}

std::vector<Id> read_ids(const Json& cmd) {
  const auto ids = cmd.at("clipIds").get<std::vector<Id>>();
  if (ids.empty() || std::set<Id>(ids.begin(), ids.end()).size() != ids.size())
    bad("'clipIds' is empty or repeats a clip");
  return ids;
}

int64_t read_int(const Json& cmd, const char* key) {
  const auto it = cmd.find(key);
  if (it == cmd.end() || !it->is_number_integer()) bad(std::string("missing integer '") + key + "'");
  return it->get<int64_t>();
}

bool given(const Json& cmd, const char* key) { return cmd.contains(key) && !cmd[key].is_null(); }

std::optional<double> read_range(const Json& cmd, const char* key, double max) {
  if (!given(cmd, key)) return std::nullopt;
  const double v = cmd[key].is_number() ? cmd[key].get<double>() : -1;
  if (!(v >= 0 && v <= max)) bad_value(std::string("'") + key + "' must be 0 .. " + std::to_string(static_cast<int>(max)));
  return v;
}

bool is_color(const std::string& s) {
  return s.size() == 7 && s[0] == '#' && s.find_first_not_of("0123456789abcdefABCDEF", 1) == std::string::npos;
}

bool is_picture(const Clip& c) { return c.type == ClipType::Video || c.type == ClipType::Image; }

const Track& track_at(const Editor& ed, int ti) { return *ed.doc().tracks[static_cast<size_t>(ti)]; }
bool is_overlay(const Editor& ed, int ti) { return track_at(ed, ti).type == TrackType::Overlay; }

int overlay_tracks(const Editor& ed) {
  const auto& tracks = ed.doc().tracks;
  return static_cast<int>(std::count_if(tracks.begin(), tracks.end(), [](const TrackPtr& t) { return t->type == TrackType::Overlay; }));
}

// New overlay track at `index`, with the switches of the track `like`.
int insert_track(Editor& ed, int index, const Track& like) {
  const bool muted = like.muted, hidden = like.hidden;
  const int last = ed.add_track(TrackType::Overlay);
  Track& t = ed.track_mut(last);
  t.muted = muted;
  t.hidden = hidden;
  auto& tracks = ed.doc_mut().tracks;
  std::rotate(tracks.begin() + index, tracks.begin() + last, tracks.end());
  return index;
}

struct Size {
  double w = 1920, h = 1080;
  int rotation = 0;
};

Size size_of(const MediaRef& m) {
  Size s;
  const char* key = m.kind == MediaKind::Image ? "image" : "video";
  const Json j = m.probe.is_object() ? m.probe.value(key, Json()) : Json();
  if (!j.is_object()) return s;
  const auto number = [&](const char* k) {
    const Json v = j.value(k, Json());
    return v.is_number() ? v.get<double>() : 0.0;
  };
  if (number("width") > 0 && number("height") > 0) {
    s.w = number("width");
    s.h = number("height");
    s.rotation = static_cast<int>(number("rotation"));
  }
  return s;
}

// Moves the picture so that its bounding box (cropped, turned) sits at the
// anchor, kOverlayMargin from the edges.
void place(const Editor& ed, Clip& c, const std::string& anchor) {
  const Settings& s = ed.doc().settings;
  const Size size = size_of(ed.media(c.media_id));
  Transform t = c.transform;
  t.x = t.y = 0;
  const render::Quad q = render::layout_quad(t, s.canvas_w, s.canvas_h, size.w, size.h, size.rotation);
  double left = q.pos[0].x, right = left, top = q.pos[0].y, bottom = top;
  for (const auto& p : q.pos) {
    left = std::min(left, p.x);
    right = std::max(right, p.x);
    top = std::min(top, p.y);
    bottom = std::max(bottom, p.y);
  }
  const auto has = [&](char k) { return anchor.find(k) != std::string::npos; };
  const double w = s.canvas_w, h = s.canvas_h;
  const double cx = has('l') ? kOverlayMargin + (right - left) / 2 : has('r') ? w - kOverlayMargin - (right - left) / 2 : w / 2;
  const double cy = has('t') ? kOverlayMargin + (bottom - top) / 2 : has('b') ? h - kOverlayMargin - (bottom - top) / 2 : h / 2;
  c.transform.x = (cx - w / 2) / w;
  c.transform.y = (cy - h / 2) / h;
}

}  // namespace

double opacity_of(const Clip& c) {
  if (!c.extra.is_object()) return 1;
  const auto it = c.extra.find("opacity");
  return it != c.extra.end() && it->is_number() && std::isfinite(it->get<double>()) ? std::clamp(it->get<double>(), 0.0, 1.0) : 1;
}

ClipFrame frame_of(const Clip& c) {
  ClipFrame f;
  if (!c.extra.is_object()) return f;
  const auto it = c.extra.find("frame");
  if (it == c.extra.end() || !it->is_object()) return f;
  const auto number = [&](const char* key, double max) {
    const Json v = it->value(key, Json());
    return v.is_number() && std::isfinite(v.get<double>()) ? std::clamp(v.get<double>(), 0.0, max) : 0.0;
  };
  f.radius = number("radius", kMaxCornerRadius);
  f.border = number("border", kMaxBorder);
  const Json color = it->value("borderColor", Json());
  if (color.is_string() && is_color(color.get<std::string>())) f.border_color = color.get<std::string>();
  return f;
}

void cmd_set_opacity(Editor& ed, const Json& cmd, Json& result) {
  const std::vector<Id> ids = read_ids(cmd);
  const auto asked = read_range(cmd, "opacity", 1);
  if (!asked) bad_value("missing 'opacity' (0 .. 1)");
  const double opacity = std::round(*asked * 100) / 100;
  size_t count = 0, skipped = 0;
  for (const Id& id : ids) {
    Clip c = ed.clip(id);
    if (!is_picture(c)) {
      ++skipped;
      continue;
    }
    if (!c.extra.is_object()) c.extra = Json::object();
    if (opacity == 1) c.extra.erase("opacity");
    else c.extra["opacity"] = opacity;
    ed.replace_clip(c);
    ++count;
  }
  if (count == 0) throw CommandError(AC_ERR_INVALID_ARGUMENT, "not_visual", "no clip with a picture");
  result["count"] = count;
  result["skipped"] = skipped;
}

void cmd_set_frame(Editor& ed, const Json& cmd, Json& result) {
  const std::vector<Id> ids = read_ids(cmd);
  const auto radius = read_range(cmd, "radius", kMaxCornerRadius);
  const auto border = read_range(cmd, "border", kMaxBorder);
  std::optional<std::string> color;
  if (given(cmd, "borderColor")) {
    if (!cmd["borderColor"].is_string() || !is_color(cmd["borderColor"].get<std::string>())) bad_value("borderColor must be #RRGGBB");
    color = cmd["borderColor"].get<std::string>();
    std::transform(color->begin(), color->end(), color->begin(),
                   [](char ch) { return ch >= 'a' && ch <= 'f' ? static_cast<char>(ch - 'a' + 'A') : ch; });
  }
  if (!radius && !border && !color) bad("missing 'radius', 'border' or 'borderColor'");
  size_t count = 0, skipped = 0;
  bool any_picture = false;
  for (const Id& id : ids) {
    Clip c = ed.clip(id);
    any_picture = any_picture || is_picture(c);
    if (!is_picture(c) || !is_overlay(ed, ed.track_of(id)) || has_layout(c)) {
      ++skipped;
      continue;
    }
    ClipFrame f = frame_of(c);
    if (radius) f.radius = *radius;
    if (border) f.border = *border;
    if (color) f.border_color = *color;
    if (!c.extra.is_object()) c.extra = Json::object();
    if (f.radius == 0 && f.border == 0 && f.border_color == ClipFrame{}.border_color) c.extra.erase("frame");
    else c.extra["frame"] = Json{{"radius", f.radius}, {"border", f.border}, {"borderColor", f.border_color}};
    ed.replace_clip(c);
    ++count;
  }
  if (!any_picture) throw CommandError(AC_ERR_INVALID_ARGUMENT, "not_visual", "no clip with a picture");
  if (count == 0) not_overlay(ids.front());
  result["count"] = count;
  result["skipped"] = skipped;
}

void cmd_overlay_add(Editor& ed, const Json& cmd, Json& result) {
  const MediaRef m = ed.media(cmd.at("mediaId").get<Id>());
  if (!m.has_video) throw CommandError(AC_ERR_INVALID_ARGUMENT, "media_no_video", m.id + " has no picture");
  const std::optional<int64_t> asked = given(cmd, "durationFl") ? std::optional(ed.snap(read_int(cmd, "durationFl"))) : std::nullopt;
  Clip c;
  c.media_id = m.id;
  c.start_fl = std::max<int64_t>(0, ed.snap(read_int(cmd, "atFl")));
  int64_t dur = 0;
  if (m.kind == MediaKind::Image) {
    c.type = ClipType::Image;
    dur = std::min(asked.value_or(ed.snap(kDefaultImageDurationFl)), kMaxStillDurationFl);
  } else {
    c.type = ClipType::Video;
    const SourceRange part = first_part(m);
    const int64_t whole = ed.floor_frames(part.end_fl - part.start_fl);
    c.src_in_fl = part.start_fl;
    dur = std::min(asked.value_or(whole), whole);
    if (asked.value_or(0) > whole && part.end_fl < m.duration_fl) set_clamped(result);
  }
  if (dur < ed.min_clip()) throw CommandError(AC_ERR_INVALID_ARGUMENT, "clip_too_short", "shorter than 0.1 s");
  set_duration(c, dur);
  c.transform.scale = kOverlayScale;
  place(ed, c, "tr");

  int ti = -1;
  if (given(cmd, "trackId")) {
    const int k = ed.track_index(cmd["trackId"].get<Id>());
    if (!is_overlay(ed, k))
      throw CommandError(AC_ERR_INVALID_ARGUMENT, "track_type_mismatch", "a picture layer needs an overlay track");
    if (ed.is_free(k, c.start_fl, c.end_fl())) ti = k;
  }
  if (ti < 0) {
    int top = -1, highest_free = -1;
    for (int k = 0; k < static_cast<int>(ed.doc().tracks.size()); ++k) {
      if (!is_overlay(ed, k)) continue;
      top = k;
      if (ed.is_free(k, c.start_fl, c.end_fl())) highest_free = k;
    }
    if (top >= 0 && top == highest_free) ti = top;
    else if (overlay_tracks(ed) >= kMaxOverlayTracks && highest_free >= 0) ti = highest_free;
    else ti = ed.add_track(TrackType::Overlay);  // throws track_limit
  }
  c.id = ed.new_id("c");
  result["clipId"] = c.id;
  result["trackId"] = track_at(ed, ti).id;
  result["startFl"] = c.start_fl;
  result["created"] = Json::array({c.id});
  ed.insert_sorted(ti, std::move(c));
}

void cmd_overlay_place(Editor& ed, const Json& cmd, Json& result) {
  const std::vector<Id> ids = read_ids(cmd);
  const std::string anchor = cmd.at("anchor").get<std::string>();
  static const std::set<std::string> kAnchors = {"tl", "t", "tr", "l", "c", "r", "bl", "b", "br"};
  if (kAnchors.count(anchor) == 0) bad_value("anchor must be tl, t, tr, l, c, r, bl, b or br");
  size_t count = 0, skipped = 0;
  for (const Id& id : ids) {
    Clip c = ed.clip(id);
    if (!is_picture(c) || !is_overlay(ed, ed.track_of(id)) || has_layout(c)) {
      ++skipped;
      continue;
    }
    place(ed, c, anchor);
    ed.replace_clip(c);
    ++count;
  }
  if (count == 0) not_overlay(ids.front());
  result["count"] = count;
  result["skipped"] = skipped;
}

void cmd_overlay_reorder(Editor& ed, const Json& cmd, Json& result) {
  const Id id = cmd.at("clipId").get<Id>();
  const std::string to = cmd.at("to").get<std::string>();
  if (to != "up" && to != "down" && to != "top" && to != "bottom") bad_value("to must be up, down, top or bottom");
  const Clip c = ed.clip(id);
  const int from = ed.track_of(id);
  if (!is_overlay(ed, from)) not_overlay(id);

  // Tracks with a clip at the same time as this one, bottom first, and how
  // many such clips each has. Clips of one track never cover each other, so
  // they are passed together.
  std::vector<std::pair<int, int>> levels;
  int total = 0;
  for (int k = 0; k < static_cast<int>(ed.doc().tracks.size()); ++k) {
    if (k == from || !is_overlay(ed, k)) continue;
    const auto& items = track_at(ed, k).items;
    const auto n = std::count_if(items.begin(), items.end(), [&](const ClipPtr& o) { return o->start_fl < c.end_fl() && c.start_fl < o->end_fl(); });
    if (n > 0) levels.push_back({k, static_cast<int>(n)});
    total += static_cast<int>(n);
  }
  const int now = static_cast<int>(std::count_if(levels.begin(), levels.end(), [&](const auto& l) { return l.first < from; }));
  const int last = static_cast<int>(levels.size());
  const int want = to == "top" ? last : to == "bottom" ? 0 : std::clamp(now + (to == "up" ? 1 : -1), 0, last);

  int below = 0;
  for (int i = 0; i < want; ++i) below += levels[static_cast<size_t>(i)].second;
  result["clipId"] = id;
  result["trackId"] = track_at(ed, from).id;
  result["layer"] = below + 1;
  result["layers"] = total + 1;
  if (want == now) return;

  // Any overlay track between the two neighbours is free at that time.
  const int lower = want > 0 ? levels[static_cast<size_t>(want) - 1].first : 0;
  const int upper = want < last ? levels[static_cast<size_t>(want)].first : static_cast<int>(ed.doc().tracks.size());
  const Track home = track_at(ed, from);
  int target = -1;
  for (int k = lower + 1; k < upper; ++k) {
    const Track& t = track_at(ed, k);
    if (t.type != TrackType::Overlay || t.muted != home.muted || t.hidden != home.hidden) continue;
    target = k;
    if (want > now) break;  // nearest to the layer it passed
  }
  auto& tracks = ed.doc_mut().tracks;
  const bool alone = home.items.size() == 1;
  if (target < 0 && alone) {  // the whole track moves
    const TrackPtr t = tracks[static_cast<size_t>(from)];
    const int at = want > now ? lower + 1 : upper;
    tracks.insert(tracks.begin() + at, t);
    tracks.erase(tracks.begin() + (at <= from ? from + 1 : from));
    return;
  }
  if (target < 0) target = insert_track(ed, want > now ? lower + 1 : upper, home);
  const Id target_id = track_at(ed, target).id;
  Clip moved = ed.remove_clip(id);
  ed.insert_sorted(target, std::move(moved));
  if (alone) tracks.erase(tracks.begin() + ed.track_index(home.id));
  result["trackId"] = target_id;
}

void cmd_overlay_cover(Editor& ed, const Json& cmd, Json& result) {
  const Id id = cmd.at("clipId").get<Id>();
  const int from = ed.track_of(id);
  if (!is_overlay(ed, from)) not_overlay(id);
  if (ed.clip(id).type != ClipType::Image) throw CommandError(AC_ERR_INVALID_ARGUMENT, "not_image", id + " is not a picture");
  const int64_t end = ed.doc().duration_fl();
  if (end <= 0) throw CommandError(AC_ERR_INVALID_STATE, "no_main_clip", "the main track is empty");
  int ti = from;
  if (!ed.is_free(from, 0, end, id)) ti = insert_track(ed, from + 1, Track(track_at(ed, from)));
  Clip c = ed.remove_clip(id);
  c.start_fl = 0;
  set_duration(c, end);
  ed.insert_sorted(ti, std::move(c));
  result["clipId"] = id;
  result["trackId"] = track_at(ed, ti).id;
  result["durationFl"] = end;
}

}  // namespace ac::model
