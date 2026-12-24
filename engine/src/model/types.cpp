#include "model/types.h"

#include <algorithm>

namespace ac::model {

const char* to_string(TrackType t) noexcept {
  switch (t) {
    case TrackType::Main: return "main";
    case TrackType::Overlay: return "overlay";
    case TrackType::Audio: return "audio";
    case TrackType::Text: return "text";
    case TrackType::Subtitle: return "subtitle";
  }
  return "overlay";
}

const char* to_string(ClipType t) noexcept {
  switch (t) {
    case ClipType::Video: return "video";
    case ClipType::Image: return "image";
    case ClipType::Audio: return "audio";
    case ClipType::Text: return "text";
  }
  return "video";
}

const char* to_string(MediaKind k) noexcept {
  switch (k) {
    case MediaKind::Video: return "video";
    case MediaKind::Image: return "image";
    case MediaKind::Audio: return "audio";
  }
  return "video";
}

const char* to_string(FitMode f) noexcept { return f == FitMode::Fill ? "fill" : "fit"; }

std::optional<TrackType> track_type_from_string(const std::string& s) {
  if (s == "main") return TrackType::Main;
  if (s == "overlay") return TrackType::Overlay;
  if (s == "audio") return TrackType::Audio;
  if (s == "text") return TrackType::Text;
  if (s == "subtitle") return TrackType::Subtitle;
  return std::nullopt;
}

std::optional<ClipType> clip_type_from_string(const std::string& s) {
  if (s == "video") return ClipType::Video;
  if (s == "image") return ClipType::Image;
  if (s == "audio") return ClipType::Audio;
  if (s == "text") return ClipType::Text;
  return std::nullopt;
}

std::optional<MediaKind> media_kind_from_string(const std::string& s) {
  if (s == "video") return MediaKind::Video;
  if (s == "image") return MediaKind::Image;
  if (s == "audio") return MediaKind::Audio;
  return std::nullopt;
}

std::optional<FitMode> fit_from_string(const std::string& s) {
  if (s == "fit") return FitMode::Fit;
  if (s == "fill") return FitMode::Fill;
  return std::nullopt;
}

int64_t Clip::duration_fl() const noexcept {
  const int64_t src = src_out_fl - src_in_fl;
  if (!has_source_time() || speed.num == speed.den) return src;
  return core::mul_div_sat(src, speed.den, speed.num, core::Rounding::Nearest);
}

void effective_fades(const Clip& c, int64_t* in_fl, int64_t* out_fl) noexcept {
  int64_t in = std::max<int64_t>(0, c.audio.fade_in_fl);
  int64_t out = std::max<int64_t>(0, c.audio.fade_out_fl);
  const int64_t dur = c.duration_fl();
  if (in + out > dur) {
    in = core::mul_div_sat(in, dur, in + out, core::Rounding::Nearest);
    out = dur - in;
  }
  *in_fl = in;
  *out_fl = out;
}

int64_t Track::end_fl() const noexcept {
  int64_t end = 0;
  for (const auto& c : items) end = std::max(end, c->end_fl());
  return end;
}

bool canvas_for_aspect(const std::string& aspect, int32_t* w, int32_t* h) noexcept {
  struct Entry {
    const char* name;
    int32_t w, h;
  };
  static const Entry kEntries[] = {
      {"9:16", 1080, 1920}, {"16:9", 1920, 1080}, {"1:1", 1080, 1080}, {"4:5", 1080, 1350}};
  for (const auto& e : kEntries) {
    if (aspect == e.name) {
      *w = e.w;
      *h = e.h;
      return true;
    }
  }
  return false;
}

bool is_supported_fps(core::Rational fps) noexcept {
  if (!core::is_valid_rate(fps)) return false;
  // 1..240 fps, and the frame duration must be an exact number of flicks.
  if (fps.num > 240 * fps.den || fps.num < fps.den) return false;
  int64_t per_frame = 0;
  if (!core::mul_div(core::kFlicksPerSecond, fps.den, 1, core::Rounding::TowardZero, &per_frame)) return false;
  return per_frame % fps.num == 0;
}

int64_t Document::duration_fl() const noexcept { return tracks.empty() ? 0 : main_track().end_fl(); }

int64_t Document::frame_fl() const noexcept { return core::frame_duration(settings.fps); }

int64_t Document::min_clip_fl() const noexcept {
  // ceil(0.1 * fps) frames == ceil(num / (10 * den)).
  const int64_t frames = core::mul_div_sat(settings.fps.num, 1, 10 * settings.fps.den, core::Rounding::Ceil);
  return core::frame_to_flicks(std::max<int64_t>(frames, 1), settings.fps);
}

const MediaRef* Document::find_media(const Id& key) const noexcept {
  for (const auto& m : media)
    if (m->id == key) return m.get();
  return nullptr;
}

const MediaRef* Document::find_media_by_fingerprint(const std::string& fp) const noexcept {
  if (fp.empty()) return nullptr;
  for (const auto& m : media)
    if (m->fingerprint == fp) return m.get();
  return nullptr;
}

int Document::find_track_index(const Id& key) const noexcept {
  for (size_t i = 0; i < tracks.size(); ++i)
    if (tracks[i]->id == key) return static_cast<int>(i);
  return -1;
}

bool Document::find_clip(const Id& key, int* track_index, int* item_index) const noexcept {
  for (size_t t = 0; t < tracks.size(); ++t) {
    const auto& items = tracks[t]->items;
    for (size_t i = 0; i < items.size(); ++i) {
      if (items[i]->id == key) {
        if (track_index) *track_index = static_cast<int>(t);
        if (item_index) *item_index = static_cast<int>(i);
        return true;
      }
    }
  }
  return false;
}

const Clip* Document::clip(const Id& key) const noexcept {
  int t = 0, i = 0;
  if (!find_clip(key, &t, &i)) return nullptr;
  return tracks[static_cast<size_t>(t)]->items[static_cast<size_t>(i)].get();
}

size_t Document::clip_count() const noexcept {
  size_t n = 0;
  for (const auto& t : tracks) n += t->items.size();
  return n;
}

Document make_empty_document(const Id& id, const std::string& name) {
  Document d;
  d.id = id;
  d.name = name;
  auto main = std::make_shared<Track>();
  main->id = "t_main";
  main->type = TrackType::Main;
  d.tracks.push_back(std::move(main));
  return d;
}

}  // namespace ac::model
