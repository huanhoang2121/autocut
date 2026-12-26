#include "model/source_ranges.h"

#include <algorithm>

#include "audio/loop_reader.h"
#include "model/clip_timing.h"
#include "model/music.h"

namespace ac::model {

std::vector<SourceRange> clip_source(const Clip& c, const MediaRef& m) {
  if (!c.has_source_time() || c.src_out_fl <= c.src_in_fl) return {};
  const int64_t period = is_looped(c) ? loop_period_fl(m) : 0;
  if (period <= 0) return {{c.src_in_fl, c.src_out_fl}};
  if (c.src_out_fl - c.src_in_fl >= period) return {{0, m.duration_fl}};
  const int64_t join = audio::sample_to_fl(audio::kLoopJoin);
  const int64_t lap = c.src_in_fl / period, a = c.src_in_fl - lap * period, b = a + (c.src_out_fl - c.src_in_fl);
  if (b > period) return {{0, std::max(b - period, join)}, {a, m.duration_fl}};
  // Later laps start with a mix of the end and the start of the song.
  if (lap > 0 && a < join) return {{0, std::max(b, join)}, {period, m.duration_fl}};
  return {{a, b}};
}

SourceRange first_part(const MediaRef& m) { return m.partial.empty() ? SourceRange{0, m.duration_fl} : m.partial.front(); }

const SourceRange* part_with(const MediaRef& m, int64_t a, int64_t b) {
  const SourceRange* best = nullptr;
  int64_t most = 0;
  for (const SourceRange& r : m.partial) {
    const int64_t shared = std::min(b, r.end_fl) - std::max(a, r.start_fl);
    if (shared <= most) continue;
    most = shared;
    best = &r;
  }
  return best;
}

namespace {
// The part a source range starts in; its end may be too far for the moment.
const SourceRange* part_of(const MediaRef& m, int64_t a, int64_t b) {
  for (const SourceRange& r : m.partial)
    if (a >= r.start_fl - kEdgeSlackFl && a < r.end_fl) return &r;
  return part_with(m, a, b);
}
}  // namespace

SourceRoom source_room(const Clip& c, const MediaRef& m) {
  SourceRoom room;
  const bool looped = is_looped(c);
  if (!looped) room.max_out_fl = m.duration_fl;
  if (m.partial.empty() || !c.has_source_time()) return room;
  const int64_t period = looped ? loop_period_fl(m) : 0;
  const auto is_end = [&](int64_t fl) { return fl >= m.duration_fl - kEdgeSlackFl; };
  if (period > 0) {
    if (m.partial.size() == 1 && m.partial[0].start_fl <= 0 && is_end(m.partial[0].end_fl)) return room;
    // Within the lap it starts in, and into the next one when the parts at
    // both ends of the song are there.
    const int64_t lap = c.src_in_fl / period * period, a = c.src_in_fl - lap;
    const SourceRange* r = part_of(m, a, std::min(a + (c.src_out_fl - c.src_in_fl), m.duration_fl));
    if (r == nullptr) return {c.src_in_fl, c.src_out_fl, true, true};
    room.min_in_fl = lap + r->start_fl;
    room.max_out_fl = lap + std::min(r->end_fl, period);
    const SourceRange& head = m.partial.front();
    if (is_end(r->end_fl) && head.start_fl <= 0) room.max_out_fl = lap + period + std::min(head.end_fl, period);
    room.in_partial = room.min_in_fl > 0;
    room.out_partial = true;
    return room;
  }
  const SourceRange* r = part_of(m, c.src_in_fl, c.src_out_fl);
  if (r == nullptr) return {c.src_in_fl, c.src_out_fl, true, true};
  room.min_in_fl = r->start_fl;
  room.max_out_fl = r->end_fl;
  room.in_partial = r->start_fl > 0;
  room.out_partial = !is_end(r->end_fl);
  return room;
}

bool source_is_there(const Clip& c, const MediaRef& m) {
  if (m.partial.empty()) return true;
  const std::vector<SourceRange> need = clip_source(c, m);
  return std::all_of(need.begin(), need.end(), [&](const SourceRange& n) {
    return std::any_of(m.partial.begin(), m.partial.end(), [&](const SourceRange& r) {
      return r.start_fl <= n.start_fl + kEdgeSlackFl && n.end_fl <= r.end_fl + kEdgeSlackFl;
    });
  });
}

void not_there(const Id& media) {
  throw CommandError(AC_ERR_MEDIA_OFFLINE, kPartialRange, "this part of " + media + " is not in the project");
}

void set_clamped(Json& result) { result["clamped"] = kPartialRange; }

void check_sources(const Document& base, const Document& next) {
  if (std::all_of(next.media.begin(), next.media.end(), [](const MediaPtr& m) { return m->partial.empty(); })) return;
  for (const TrackPtr& t : next.tracks) {
    for (const ClipPtr& c : t->items) {
      const MediaRef* m = c->has_source_time() ? next.find_media(c->media_id) : nullptr;
      if (m == nullptr || source_is_there(*c, *m)) continue;
      const Clip* was = base.clip(c->id);  // not the fault of this command
      if (was != nullptr && was->media_id == c->media_id && was->src_in_fl == c->src_in_fl &&
          was->src_out_fl == c->src_out_fl && is_looped(*was) == is_looped(*c) && base.find_media(m->id) == m)
        continue;
      not_there(m->id);
    }
  }
}

}  // namespace ac::model
