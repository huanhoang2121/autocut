#include "model/motion.h"

#include <algorithm>
#include <cmath>
#include <optional>
#include <set>

namespace ac::model {
namespace {

[[noreturn]] void bad(const std::string& detail) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_command", detail);
}
[[noreturn]] void bad_value(const std::string& detail) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_value", detail);
}

MotionKind kind_of(const std::string& s) {
  if (s == "fade") return MotionKind::Fade;
  if (s == "slide") return MotionKind::Slide;
  if (s == "zoom") return MotionKind::Zoom;
  if (s == "type") return MotionKind::Type;
  return MotionKind::None;
}

std::optional<MotionDir> dir_of(const std::string& s) {
  if (s == "up") return MotionDir::Up;
  if (s == "down") return MotionDir::Down;
  if (s == "left") return MotionDir::Left;
  if (s == "right") return MotionDir::Right;
  return std::nullopt;
}

int64_t default_length(MotionKind k) { return k == MotionKind::Type ? kDefaultTypeFl : kDefaultMotionFl; }

std::string text_at(const Json& j, const char* key) {
  const auto it = j.find(key);
  return it != j.end() && it->is_string() ? it->get<std::string>() : std::string();
}

// The stored object of one side, or null.
const Json* side_json(const Clip& c, const char* side) {
  if (!c.extra.is_object()) return nullptr;
  const auto m = c.extra.find("motion");
  if (m == c.extra.end() || !m->is_object()) return nullptr;
  const auto s = m->find(side);
  return s != m->end() && s->is_object() ? &*s : nullptr;
}

MotionSide read_side(const Clip& c, const char* side) {
  MotionSide out;
  const Json* j = side_json(c, side);
  if (j == nullptr) return out;
  out.kind = kind_of(text_at(*j, "kind"));
  if (out.kind == MotionKind::None) return out;
  out.dir = dir_of(text_at(*j, "dir")).value_or(MotionDir::Up);
  const auto d = j->find("durationFl");
  out.duration_fl = d != j->end() && d->is_number_integer() ? std::clamp(d->get<int64_t>(), kMinMotionFl, kMaxMotionFl)
                                                            : default_length(out.kind);
  return out;
}

void store_side(Clip& c, const char* side, const Json& value) {
  if (!c.extra.is_object()) c.extra = Json::object();
  Json m = c.extra.value("motion", Json::object());
  if (!m.is_object()) m = Json::object();
  if (value.is_null()) m.erase(side);
  else m[side] = value;
  if (m.empty()) c.extra.erase("motion");
  else c.extra["motion"] = std::move(m);
}

// One side of a command: not given, removed (null) or a checked object whose
// "durationFl" may be missing.
struct Asked {
  bool given = false;
  Json value;
};

Asked read_asked(const Json& cmd, const char* side) {
  Asked a;
  const auto it = cmd.find(side);
  if (it == cmd.end()) return a;
  a.given = true;
  if (it->is_null()) return a;
  if (!it->is_object()) bad_value(std::string("'") + side + "' must be an object or null");
  const std::string kind = text_at(*it, "kind");
  if (kind_of(kind) == MotionKind::None) bad_value("kind must be fade, slide, zoom or type");
  a.value = Json{{"kind", kind}};
  const auto dir = it->find("dir");
  const bool has_dir = dir != it->end() && !dir->is_null();
  if (has_dir && (!dir->is_string() || !dir_of(dir->get<std::string>()))) bad_value("dir must be up, down, left or right");
  if (kind == "slide") a.value["dir"] = has_dir ? *dir : Json("up");
  const auto len = it->find("durationFl");
  if (len != it->end() && !len->is_null()) {
    if (!len->is_number_integer()) bad_value("durationFl must be an integer");
    const int64_t want = len->get<int64_t>();
    if (want < 0 || want > 2 * kMaxMotionFl) bad_value("durationFl must be 0.1 .. 2.0 s");
    const int64_t v = (want + kMotionStepFl / 2) / kMotionStepFl * kMotionStepFl;
    if (v < kMinMotionFl || v > kMaxMotionFl) bad_value("durationFl must be 0.1 .. 2.0 s");
    a.value["durationFl"] = v;
  }
  return a;
}

// Puts the asked sides on `c`. A new side that does not fit beside the other
// one is shortened (noted in `limited`).
void apply(Clip& c, const Asked& in, const Asked& out, Json& limited) {
  const int64_t clip = c.duration_fl();
  const auto wanted = [&](const char* side, const Asked& a) -> int64_t {
    const MotionSide now = read_side(c, side);
    if (!a.given) return now.duration_fl;
    if (a.value.is_null()) return 0;
    if (a.value.contains("durationFl")) return a.value["durationFl"].get<int64_t>();
    const MotionKind k = kind_of(text_at(a.value, "kind"));
    return now.kind == k ? now.duration_fl : default_length(k);
  };
  const auto put = [&](const char* side, const Asked& a, int64_t want, int64_t room) {
    if (!a.given) return int64_t{0};
    if (a.value.is_null()) {
      store_side(c, side, nullptr);
      return int64_t{0};
    }
    int64_t v = want;
    if (v > room) {
      v = std::max<int64_t>(0, room) / kMotionStepFl * kMotionStepFl;
      if (v < kMinMotionFl)
        throw CommandError(AC_ERR_INVALID_ARGUMENT, "clip_too_short", c.id + " has no room for this motion");
      limited.push_back(Json{{"clipId", c.id}, {"side", side}, {"durationFl", v}});
    }
    Json value = a.value;
    value["durationFl"] = v;
    store_side(c, side, value);
    return v;
  };
  const int64_t want_in = wanted("in", in), want_out = wanted("out", out);
  // Both new: "in" goes first but leaves the shortest length for "out".
  const int64_t keep_out = !out.given ? want_out : want_out > 0 ? kMinMotionFl : 0;
  const int64_t used_in = in.given ? put("in", in, want_in, clip - keep_out) : want_in;
  put("out", out, want_out, clip - used_in);
}

bool on_text_track(const Editor& ed, const Id& id) {
  return ed.doc().tracks[static_cast<size_t>(ed.track_of(id))]->type == TrackType::Text;
}

[[noreturn]] void not_text(const Id& id) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "not_text", id + " is not on a text track");
}

// How far one side has come at `left` flicks from the edge of the clip.
void add_side(const MotionSide& s, int64_t left, bool leaving, MotionState* st) {
  if (s.active_fl <= 0 || left >= s.active_fl) return;
  const double p = std::clamp(static_cast<double>(left) / static_cast<double>(s.active_fl), 0.0, 1.0);
  const double rest = std::pow(1 - p, 3);  // 1 - e
  if (s.kind == MotionKind::Type) {
    st->typed = std::min(st->typed, p);
    return;
  }
  st->opacity *= p;
  if (s.kind == MotionKind::Zoom) st->scale *= kZoomFrom + (1 - kZoomFrom) * (1 - rest);
  if (s.kind == MotionKind::Slide) {
    const double off = kSlidePx * rest * (leaving ? 1 : -1);  // along the way it travels
    if (s.dir == MotionDir::Up) st->dy -= off;
    if (s.dir == MotionDir::Down) st->dy += off;
    if (s.dir == MotionDir::Left) st->dx -= off;
    if (s.dir == MotionDir::Right) st->dx += off;
  }
}

}  // namespace

Motion motion_of(const Clip& c) {
  Motion m;
  m.in = read_side(c, "in");
  m.out = read_side(c, "out");
  const int64_t dur = c.duration_fl(), sum = m.in.duration_fl + m.out.duration_fl;
  m.in.active_fl = m.in.duration_fl;
  m.out.active_fl = m.out.duration_fl;
  if (sum > dur) {  // like effective_fades()
    m.in.active_fl = core::mul_div_sat(m.in.duration_fl, dur, sum, core::Rounding::Nearest);
    m.out.active_fl = dur - m.in.active_fl;
  }
  return m;
}

MotionState motion_state(const Clip& c, int64_t t) {
  MotionState st;
  if (!c.extra.is_object() || !c.extra.contains("motion")) return st;
  const Motion m = motion_of(c);
  add_side(m.in, t - c.start_fl, false, &st);
  add_side(m.out, c.end_fl() - t, true, &st);
  return st;
}

int typed_count(double typed, int total) {
  return std::clamp(static_cast<int>(std::ceil(typed * total - 1e-6)), 0, total);
}

void drop_motion(Clip& c, const char* side) {
  if (side == nullptr) {
    if (c.extra.is_object()) c.extra.erase("motion");
  } else if (side_json(c, side) != nullptr) {
    store_side(c, side, nullptr);
  }
}

void add_active_motion(const Clip& c, Json* j) {
  if (side_json(c, "in") == nullptr && side_json(c, "out") == nullptr) return;
  const Motion m = motion_of(c);
  if (side_json(c, "in") != nullptr) (*j)["motion"]["in"]["activeFl"] = m.in.active_fl;
  if (side_json(c, "out") != nullptr) (*j)["motion"]["out"]["activeFl"] = m.out.active_fl;
}

void add_active_motions(const Track& t, Json* j) {
  for (size_t i = 0; i < t.items.size(); ++i) add_active_motion(*t.items[i], &(*j)["items"][i]);
}

void strip_active_motion(Json* extra) {
  if (!extra->is_object()) return;
  const auto m = extra->find("motion");
  if (m == extra->end() || !m->is_object()) return;
  for (const char* side : {"in", "out"}) {
    const auto s = m->find(side);
    if (s != m->end() && s->is_object()) s->erase("activeFl");
  }
}

void cmd_set_motion(Editor& ed, const Json& cmd, Json& result) {
  const auto ids = cmd.at("clipIds").get<std::vector<Id>>();
  if (ids.empty() || std::set<Id>(ids.begin(), ids.end()).size() != ids.size())
    bad("'clipIds' is empty or repeats a clip");
  const Asked in = read_asked(cmd, "in"), out = read_asked(cmd, "out");
  if (!in.given && !out.given) bad("missing 'in' or 'out'");
  size_t count = 0, skipped = 0;
  Json limited = Json::array();
  for (const Id& id : ids) {
    Clip c = ed.clip(id);
    if (!on_text_track(ed, id)) {
      ++skipped;
      continue;
    }
    apply(c, in, out, limited);
    ed.replace_clip(c);
    ++count;
  }
  if (count == 0) not_text(ids.front());
  result["count"] = count;
  result["skipped"] = skipped;
  result["limited"] = std::move(limited);
}

void cmd_apply_motion_to_track(Editor& ed, const Json& cmd, Json& result) {
  const Id from = cmd.at("fromClipId").get<Id>();
  const Clip source = ed.clip(from);
  if (!on_text_track(ed, from)) not_text(from);
  Asked in, out;
  in.given = out.given = true;
  if (const Json* j = side_json(source, "in")) in.value = *j;
  if (const Json* j = side_json(source, "out")) out.value = *j;
  std::vector<Clip> targets;
  for (const auto& c : ed.doc().tracks[static_cast<size_t>(ed.track_of(from))]->items)
    if (c->id != from) targets.push_back(*c);
  Json limited = Json::array();
  for (Clip& c : targets) {
    // Sides from a newer version go along untouched.
    const auto known = [](const Asked& a) { return a.value.is_null() || kind_of(text_at(a.value, "kind")) != MotionKind::None; };
    for (const auto& [side, a] : {std::pair<const char*, const Asked*>{"in", &in}, {"out", &out}})
      if (!known(*a)) store_side(c, side, a->value);
    apply(c, known(in) ? in : Asked{}, known(out) ? out : Asked{}, limited);
    ed.replace_clip(c);
  }
  result["count"] = targets.size();
  result["limited"] = std::move(limited);
}

}  // namespace ac::model
