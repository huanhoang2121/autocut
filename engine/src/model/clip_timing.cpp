#include "model/clip_timing.h"

#include <algorithm>
#include <numeric>
#include <optional>
#include <set>

#include "model/music.h"
#include "model/source_ranges.h"

namespace ac::model {
namespace {

[[noreturn]] void bad(const std::string& detail) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_command", detail);
}

std::vector<Id> read_ids(const Json& cmd) {
  std::vector<Id> ids;
  if (cmd.contains("clipIds")) ids = cmd["clipIds"].get<std::vector<Id>>();
  else ids.push_back(cmd.at("clipId").get<Id>());
  if (ids.empty()) bad("no clips");
  if (std::set<Id>(ids.begin(), ids.end()).size() != ids.size()) bad("duplicate clip id");
  return ids;
}

int64_t read_int(const Json& cmd, const char* key) {
  if (!cmd.contains(key) || !cmd[key].is_number_integer()) bad(std::string("missing integer '") + key + "'");
  return cmd[key].get<int64_t>();
}

[[noreturn]] void out_of_range() {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "speed_out_of_range", "speed must be 0.1 .. 100");
}

// Allowed range; ratios that are not whole thousandths are rounded to one.
Speed checked_speed(int64_t num, int64_t den) {
  if (num <= 0 || den <= 0 || num > (int64_t{1} << 40) || den > (int64_t{1} << 40)) out_of_range();
  if (num * 10 < den || num > den * 100) out_of_range();
  Speed s;
  if ((num * kSpeedDen) % den == 0) {
    const int64_t g = den > kSpeedDen ? std::gcd(num, den) : 1;
    s.num = num / g;
    s.den = den / g;
  } else {
    s.num = core::mul_div_sat(num, kSpeedDen, den, core::Rounding::Nearest);
    s.den = kSpeedDen;
  }
  return s;
}

bool is_one(const Speed& s) { return s.num == s.den; }

// End of the source as it was before any speed was set.
int64_t full_src_out(const Clip& c) {
  const auto it = c.extra.is_object() ? c.extra.find("speedSrc") : c.extra.end();
  if (!c.extra.is_object() || it == c.extra.end() || !it->is_object()) return c.src_out_fl;
  const Json set = it->value("set", Json()), full = it->value("full", Json());
  if (!set.is_number_integer() || !full.is_number_integer() || set.get<int64_t>() != c.src_out_fl) return c.src_out_fl;
  return full.get<int64_t>();
}

// Sets the speed of `c`; its length becomes whole frames. Returns false when
// the speed had to be limited so that at least 0.1 s is left. *clamped: the end
// moved because the media is not there beyond it.
bool apply_speed(const Editor& ed, Clip& c, Speed s, bool* clamped) {
  const SourceRoom room = source_room(c, ed.media(c.media_id));
  int64_t full = std::max(full_src_out(c), c.src_in_fl + 1);
  if (room.out_partial && full > room.max_out_fl) {
    full = std::max(room.max_out_fl, c.src_in_fl + 1);
    *clamped = true;
  }
  const int64_t src = full - c.src_in_fl;
  const int64_t limit = std::max(room.max_out_fl, full);
  bool as_asked = true;
  const auto length = [&] {
    Clip probe = c;
    probe.speed = s;
    probe.src_out_fl = full;
    int64_t dur = ed.snap(probe.duration_fl());
    if (c.src_in_fl + to_source(probe, dur) > limit) {
      dur -= ed.frame();
      *clamped = *clamped || room.out_partial;
    }
    return dur;
  };
  int64_t dur = length();
  if (dur < ed.min_clip()) {
    // Largest speed with 0.1x steps that still leaves the minimum length.
    const int64_t tenths = std::max<int64_t>(1, core::mul_div_sat(src, 10, ed.min_clip(), core::Rounding::Floor));
    if (tenths * s.den < s.num * 10) {
      s.num = tenths;
      s.den = 10;
      as_asked = false;
    }
    dur = std::max(length(), ed.min_clip());
  }
  c.speed = s;
  set_duration(c, dur);
  if (!c.extra.is_object()) c.extra = Json::object();
  if (c.src_out_fl == full) c.extra.erase("speedSrc");
  else c.extra["speedSrc"] = Json{{"set", c.src_out_fl}, {"full", full}};
  return as_asked;
}

// Puts the longer or shorter clip back: the main track closes up, a clip that
// now reaches into its neighbour goes to another track of the same type.
void put_back(Editor& ed, const Clip& c) {
  const int ti = ed.track_of(c.id);
  if (ti == 0 || ed.is_free(ti, c.start_fl, c.end_fl(), c.id)) {
    ed.replace_clip(c);
    return;
  }
  ed.remove_clip(c.id);
  const TrackType type = ed.doc().tracks[static_cast<size_t>(ti)]->type;
  ed.insert_sorted(ed.free_track(type, ti, c.start_fl, c.end_fl(), c.id), c);
}

[[noreturn]] void no_speed(const Id& id) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "no_speed", id + " has no speed (picture or text)");
}

}  // namespace

void cmd_set_speed(Editor& ed, const Json& cmd, Json& result) {
  const std::vector<Id> ids = read_ids(cmd);
  const Speed s = checked_speed(read_int(cmd, "num"), read_int(cmd, "den"));
  std::optional<bool> keep;
  if (cmd.contains("keepPitch") && !cmd["keepPitch"].is_null()) keep = cmd["keepPitch"].get<bool>();
  size_t count = 0, skipped = 0, limited = 0;
  bool clamped = false;
  for (const Id& id : ids) {
    Clip c = ed.clip(id);
    if (!c.has_source_time()) {
      ++skipped;
      continue;
    }
    Speed next = s;
    next.keep_pitch = keep.value_or(c.speed.keep_pitch);
    if (!apply_speed(ed, c, next, &clamped)) ++limited;
    put_back(ed, c);
    ++count;
  }
  if (count == 0) no_speed(ids.front());
  if (clamped) set_clamped(result);
  result["count"] = count;
  result["skipped"] = skipped;
  if (limited > 0) result["limited"] = limited;
}

void cmd_fit_duration(Editor& ed, const Json& cmd, Json& result) {
  const Id id = cmd.at("clipId").get<Id>();
  const int64_t asked = read_int(cmd, "durationFl");
  Clip c = ed.clip(id);
  if (!c.has_source_time()) no_speed(id);
  if (asked <= 0) out_of_range();
  const int64_t target = std::max(asked, ed.min_clip());
  const int64_t src = full_src_out(c) - c.src_in_fl;
  const int64_t milli = core::mul_div_sat(src, kSpeedDen, target, core::Rounding::Nearest);
  Speed s = checked_speed(milli, kSpeedDen);
  const int64_t g = std::gcd(s.num, s.den);
  s.num /= g;
  s.den /= g;
  s.keep_pitch = c.speed.keep_pitch;
  bool clamped = false;
  const bool ok = apply_speed(ed, c, s, &clamped) && target == asked;
  if (clamped) set_clamped(result);
  put_back(ed, c);
  result["num"] = c.speed.num;
  result["den"] = c.speed.den;
  result["durationFl"] = c.duration_fl();
  if (!ok) result["limited"] = true;
}

void cmd_set_fade(Editor& ed, const Json& cmd, Json& result) {
  const std::vector<Id> ids = read_ids(cmd);
  const auto read = [&](const char* key) -> std::optional<int64_t> {
    if (!cmd.contains(key) || cmd[key].is_null()) return std::nullopt;
    return read_int(cmd, key);
  };
  const auto in = read("inFl"), out = read("outFl");
  if (!in && !out) bad("missing 'inFl' or 'outFl'");
  size_t count = 0, skipped = 0, limited = 0;
  for (const Id& id : ids) {
    Clip c = ed.clip(id);
    const MediaRef* m = c.has_source_time() ? ed.doc().find_media(c.media_id) : nullptr;
    if (m == nullptr || !m->has_audio || c.audio.detached) {
      ++skipped;
      continue;
    }
    // The end that is not set keeps what is heard now; the new one gets the rest.
    int64_t a = 0, b = 0;
    effective_fades(c, &a, &b);
    const int64_t dur = c.duration_fl();
    bool cut = false;
    const auto limit = [&](int64_t want, int64_t room) {
      const int64_t v = std::clamp<int64_t>(want, 0, std::min(kMaxFadeFl, room));
      cut = cut || v != want;
      return v;
    };
    if (in) a = limit(*in, out ? dur : dur - b);
    if (out) b = limit(*out, dur - a);
    c.audio.fade_in_fl = a;
    c.audio.fade_out_fl = b;
    if (cut) ++limited;
    ed.replace_clip(c);
    ++count;
  }
  if (count == 0) throw CommandError(AC_ERR_INVALID_ARGUMENT, "no_audio", "no clip with sound");
  result["count"] = count;
  result["skipped"] = skipped;
  if (limited > 0) result["limited"] = limited;
}

}  // namespace ac::model
