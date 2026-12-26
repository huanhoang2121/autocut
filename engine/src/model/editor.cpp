#include "model/editor.h"

#include <algorithm>
#include <cstdio>

#include "model/json_io.h"
#include "model/subclips.h"

namespace ac::model {

Id IdGenerator::next(const char* prefix) {
  char buf[32];
  std::snprintf(buf, sizeof(buf), "%s_%08llx", prefix,
                static_cast<unsigned long long>(rng_() & 0xffffffffull));
  return buf;
}

Editor::Editor(const Document& base, IdGenerator& ids) : doc_(base), ids_(ids) {
  frame_ = std::max<int64_t>(1, doc_.frame_fl());
  min_clip_ = doc_.min_clip_fl();
}

int64_t Editor::snap(int64_t t) const noexcept {
  return core::snap_to_frame(t, doc_.settings.fps, core::Rounding::Nearest);
}

int64_t Editor::floor_frames(int64_t t) const noexcept {
  int64_t q = t / frame_;
  if (t % frame_ != 0 && t < 0) --q;
  return q * frame_;
}

const Clip& Editor::clip(const Id& id) const {
  int t = 0, i = 0;
  if (!doc_.find_clip(id, &t, &i)) throw CommandError(AC_ERR_NOT_FOUND, "clip_not_found", id);
  return *doc_.tracks[static_cast<size_t>(t)]->items[static_cast<size_t>(i)];
}

int Editor::track_of(const Id& clip_id) const {
  int t = 0;
  if (!doc_.find_clip(clip_id, &t, nullptr)) throw CommandError(AC_ERR_NOT_FOUND, "clip_not_found", clip_id);
  return t;
}

int Editor::track_index(const Id& track_id) const {
  const int t = doc_.find_track_index(track_id);
  if (t < 0) throw CommandError(AC_ERR_NOT_FOUND, "track_not_found", track_id);
  return t;
}

const MediaRef& Editor::media(const Id& id) const {
  const MediaRef* m = doc_.find_media(id);
  if (m == nullptr) throw CommandError(AC_ERR_NOT_FOUND, "media_not_found", id);
  return *m;
}

Track& Editor::track_mut(int track_index) {
  auto& slot = doc_.tracks.at(static_cast<size_t>(track_index));
  const auto it = owned_.find(slot.get());
  if (it != owned_.end()) return *it->second;
  auto copy = std::make_shared<Track>(*slot);
  Track* raw = copy.get();
  owned_.emplace(raw, copy);
  slot = copy;
  return *raw;
}

void Editor::replace_clip(const Clip& c) {
  int t = 0, i = 0;
  if (!doc_.find_clip(c.id, &t, &i)) throw CommandError(AC_ERR_NOT_FOUND, "clip_not_found", c.id);
  Track& tr = track_mut(t);
  tr.items[static_cast<size_t>(i)] = std::make_shared<const Clip>(c);
  if (tr.type == TrackType::Main) repack_main();
}

Clip Editor::remove_clip(const Id& id) {
  int t = 0, i = 0;
  if (!doc_.find_clip(id, &t, &i)) throw CommandError(AC_ERR_NOT_FOUND, "clip_not_found", id);
  Track& tr = track_mut(t);
  Clip c = *tr.items[static_cast<size_t>(i)];
  tr.items.erase(tr.items.begin() + i);
  if (tr.type == TrackType::Main) repack_main();
  return c;
}

void Editor::insert_main(size_t index, Clip c) {
  Track& main = track_mut(0);
  index = std::min(index, main.items.size());
  main.items.insert(main.items.begin() + static_cast<std::ptrdiff_t>(index), std::make_shared<const Clip>(std::move(c)));
  repack_main();
}

void Editor::insert_sorted(int track_index, Clip c) {
  Track& tr = track_mut(track_index);
  const auto pos = std::upper_bound(tr.items.begin(), tr.items.end(), c.start_fl,
                                    [](int64_t s, const ClipPtr& item) { return s < item->start_fl; });
  tr.items.insert(pos, std::make_shared<const Clip>(std::move(c)));
}

void Editor::repack_main() {
  Track& main = track_mut(0);
  int64_t t = 0;
  for (auto& item : main.items) {
    if (item->start_fl != t) {
      auto moved = std::make_shared<Clip>(*item);
      moved->start_fl = t;
      item = std::move(moved);
    }
    t = item->end_fl();
  }
}

size_t Editor::nearest_main_boundary(int64_t t) const {
  const auto& items = doc_.main_track().items;
  size_t best = 0;
  int64_t best_dist = t < 0 ? -t : t;  // boundary 0
  for (size_t i = 0; i < items.size(); ++i) {
    const int64_t b = items[i]->end_fl();
    const int64_t d = b > t ? b - t : t - b;
    if (d < best_dist) {
      best_dist = d;
      best = i + 1;
    }
  }
  return best;
}

bool Editor::is_free(int track_index, int64_t start, int64_t end, const Id& exclude) const {
  for (const auto& item : doc_.tracks.at(static_cast<size_t>(track_index))->items) {
    if (item->id == exclude) continue;
    if (item->start_fl < end && start < item->end_fl()) return false;
  }
  return true;
}

int Editor::add_track(TrackType type) {
  int count = 0;
  for (const auto& t : doc_.tracks)
    if (t->type == type) ++count;
  int limit = 0;
  switch (type) {
    case TrackType::Main: throw CommandError(AC_ERR_INVALID_STATE, "track_limit", "only one main track");
    case TrackType::Overlay: limit = kMaxOverlayTracks; break;
    case TrackType::Audio: limit = kMaxAudioTracks; break;
    case TrackType::Text: limit = kMaxTextTracks; break;
    case TrackType::Subtitle: limit = kMaxSubtitleTracks; break;
  }
  if (count >= limit) {
    throw CommandError(AC_ERR_INVALID_STATE, "track_limit",
                       std::string("maximum number of ") + to_string(type) + " tracks reached");
  }
  auto t = std::make_shared<Track>();
  t->id = new_id("t");
  t->type = type;
  Track* raw = t.get();
  owned_.emplace(raw, t);
  doc_.tracks.push_back(std::move(t));
  return static_cast<int>(doc_.tracks.size()) - 1;
}

int Editor::free_track(TrackType type, int preferred, int64_t start, int64_t end, const Id& exclude) {
  if (preferred >= 0 && doc_.tracks[static_cast<size_t>(preferred)]->type == type &&
      is_free(preferred, start, end, exclude)) {
    return preferred;
  }
  int best = -1;
  int best_dist = 0;
  for (size_t i = 0; i < doc_.tracks.size(); ++i) {
    if (doc_.tracks[i]->type != type) continue;
    const int idx = static_cast<int>(i);
    if (!is_free(idx, start, end, exclude)) continue;
    const int dist = preferred >= 0 ? std::abs(idx - preferred) : idx;
    if (best < 0 || dist < best_dist) {
      best = idx;
      best_dist = dist;
    }
  }
  if (best >= 0) return best;
  return add_track(type);
}

bool Editor::accepts(TrackType track, ClipType clip) noexcept {
  switch (track) {
    case TrackType::Main:
    case TrackType::Overlay: return clip == ClipType::Video || clip == ClipType::Image;
    case TrackType::Audio: return clip == ClipType::Audio;
    case TrackType::Text:
    case TrackType::Subtitle: return clip == ClipType::Text;
  }
  return false;
}

TrackType Editor::default_track_for(ClipType clip) noexcept {
  switch (clip) {
    case ClipType::Video:
    case ClipType::Image: return TrackType::Main;
    case ClipType::Audio: return TrackType::Audio;
    case ClipType::Text: return TrackType::Text;
  }
  return TrackType::Main;
}

Id Editor::new_id(const char* prefix) {
  for (;;) {
    Id id = ids_.next(prefix);
    if (doc_.find_track_index(id) < 0 && doc_.clip(id) == nullptr && doc_.find_media(id) == nullptr &&
        std::none_of(doc_.subclips.begin(), doc_.subclips.end(), [&](const Subclip& s) { return s.id == id; }))
      return id;
  }
}

int64_t to_source(const Clip& c, int64_t timeline_fl) {
  if (!c.has_source_time() || c.speed.num == c.speed.den) return timeline_fl;
  return core::mul_div_sat(timeline_fl, c.speed.num, c.speed.den, core::Rounding::Nearest);
}

int64_t to_timeline(const Clip& c, int64_t source_fl) {
  if (!c.has_source_time() || c.speed.num == c.speed.den) return source_fl;
  return core::mul_div_sat(source_fl, c.speed.den, c.speed.num, core::Rounding::Floor);
}

void set_duration(Clip& c, int64_t duration_fl) {
  if (c.has_source_time()) {
    c.src_out_fl = c.src_in_fl + to_source(c, duration_fl);
  } else {
    c.src_in_fl = 0;
    c.src_out_fl = duration_fl;
  }
}

bool same_clip(const Clip& a, const Clip& b) {
  if (&a == &b) return true;
  const Transform& ta = a.transform;
  const Transform& tb = b.transform;
  return a.id == b.id && a.type == b.type && a.media_id == b.media_id && a.start_fl == b.start_fl &&
         a.src_in_fl == b.src_in_fl && a.src_out_fl == b.src_out_fl && a.speed.num == b.speed.num &&
         a.speed.den == b.speed.den && a.speed.keep_pitch == b.speed.keep_pitch && ta.fit == tb.fit &&
         ta.x == tb.x && ta.y == tb.y && ta.scale == tb.scale && ta.rotation_deg == tb.rotation_deg &&
         ta.flip_h == tb.flip_h && ta.flip_v == tb.flip_v && ta.crop == tb.crop &&
         a.audio.volume == b.audio.volume && a.audio.muted == b.audio.muted &&
         a.audio.detached == b.audio.detached && a.audio.fade_in_fl == b.audio.fade_in_fl &&
         a.audio.fade_out_fl == b.audio.fade_out_fl && a.audio.curve == b.audio.curve && a.detached_from == b.detached_from && a.text == b.text && a.extra == b.extra;
}

bool same_track(const Track& a, const Track& b) {
  if (&a == &b) return true;
  if (a.id != b.id || a.type != b.type || a.muted != b.muted || a.hidden != b.hidden || a.extra != b.extra ||
      a.items.size() != b.items.size()) {
    return false;
  }
  for (size_t i = 0; i < a.items.size(); ++i)
    if (!same_clip(*a.items[i], *b.items[i])) return false;
  return true;
}

bool same_document(const Document& a, const Document& b) {
  if (&a == &b) return true;
  const Settings& sa = a.settings;
  const Settings& sb = b.settings;
  const bool same_settings = sa.aspect == sb.aspect && sa.canvas_w == sb.canvas_w && sa.canvas_h == sb.canvas_h &&
                             sa.fps.num == sb.fps.num && sa.fps.den == sb.fps.den && sa.background == sb.background;
  if (a.id != b.id || a.name != b.name || !same_settings || a.extra != b.extra ||
      a.highlight != b.highlight || a.subclips.size() != b.subclips.size() || a.tracks.size() != b.tracks.size() || a.media.size() != b.media.size()) {
    return false;
  }
  for (size_t i = 0; i < a.subclips.size(); ++i)
    if (!same_subclip(a.subclips[i], b.subclips[i])) return false;
  for (size_t i = 0; i < a.media.size(); ++i)
    if (a.media[i] != b.media[i] && to_json(*a.media[i]) != to_json(*b.media[i])) return false;
  for (size_t i = 0; i < a.tracks.size(); ++i)
    if (a.tracks[i] != b.tracks[i] && !same_track(*a.tracks[i], *b.tracks[i])) return false;
  return true;
}

}  // namespace ac::model
