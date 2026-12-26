#include "audio/mixer.h"

#include <algorithm>
#include <cmath>
#include <numeric>
#include <optional>

#include "audio/loop_reader.h"
#include "audio/sounds.h"
#include "model/music.h"
#include "model/mutes.h"
#include "model/volume_curve.h"

namespace ac::audio {
namespace {

constexpr int64_t kWordFade = kRate / 100;  // 10 ms outside each edge: nothing of the word is left inside

int64_t region_fade(const model::MuteRegion& r) { return r.music ? fl_to_sample(r.fade_fl) : kWordFade; }

// Of the original sound, `out` samples outside a region with `fade` (> out).
float region_gain(const model::MuteRegion& r, int64_t out, int64_t fade) {
  const float left = r.mode == model::MuteMode::Reduce ? static_cast<float>(r.percent / 100.0) : 0.0f;
  return out == 0 ? left : left + (1.0f - left) * static_cast<float>(out) / static_cast<float>(fade);
}

}  // namespace

float clip_gain(const model::Document& doc, const model::Track& track, const model::Clip& clip) {
  if (track.muted || clip.audio.muted) return 0.0f;
  if (track.type == model::TrackType::Text || track.type == model::TrackType::Subtitle) return 0.0f;
  if (clip.type == model::ClipType::Video) {
    if (clip.audio.detached) return 0.0f;
  } else if (clip.type != model::ClipType::Audio) {
    return 0.0f;
  }
  const model::MediaRef* m = doc.find_media(clip.media_id);
  if (m == nullptr || !m->has_audio) return 0.0f;
  return static_cast<float>(std::clamp(clip.audio.volume, 0.0, model::kMaxVolume));
}

void mute_source(const model::Clip& c, int64_t pos, int frames, float* x) {
  if (!c.extra.is_object() || !c.extra.contains("muteRegions")) return;
  const int64_t end = pos + frames;
  std::vector<float> gain;
  for (const model::MuteRegion& r : model::mutes_of(c)) {
    const int64_t a = fl_to_sample(r.start_fl), b = std::max(a + 1, fl_to_sample(r.end_fl));
    int64_t fade = region_fade(r) * c.speed.num / std::max<int64_t>(1, c.speed.den);
    if (!r.music) fade = std::max<int64_t>(1, fade);
    if (r.end_fl <= c.src_in_fl || r.start_fl >= c.src_out_fl || b + fade <= pos || a - fade >= end) continue;
    if (gain.empty()) gain.assign(static_cast<size_t>(frames), 1.0f);
    for (int64_t t = std::max(pos, a - fade); t < std::min(end, b + fade); ++t) {
      const int64_t out = t < a ? a - t : t >= b ? t - b + 1 : 0;
      float& now = gain[static_cast<size_t>(t - pos)];
      now = std::min(now, region_gain(r, out, fade));
    }
  }
  for (size_t i = 0; i < gain.size(); ++i)
    for (int ch = 0; ch < kChannels; ++ch) x[i * kChannels + static_cast<size_t>(ch)] *= gain[i];
}

float fade_gain(int64_t t, int64_t start, int64_t end, int64_t fade_in, int64_t fade_out) {
  float g = 1.0f;
  if (t - start < fade_in) g = static_cast<float>(std::max<int64_t>(0, t - start)) / static_cast<float>(fade_in);
  if (end - 1 - t < fade_out) g *= static_cast<float>(std::max<int64_t>(0, end - 1 - t)) / static_cast<float>(fade_out);
  return g;
}

void apply_mutes(const model::Clip& c, int64_t start, int frames, float* x, bool sounds_only) {
  if (!c.extra.is_object() || !c.extra.contains("muteRegions")) return;
  const int64_t end = start + frames;
  std::vector<float> gain;  // of the original sound
  std::vector<float> add;   // replacement sounds, mono
  for (const model::MuteRegion& r : model::mutes_of(c)) {
    int64_t af = 0, bf = 0;
    if (!model::mute_on_timeline(c, r, &af, &bf)) continue;
    const int64_t a = fl_to_sample(af), b = std::max(a + 1, fl_to_sample(bf));
    const int64_t fade = region_fade(r);
    if (b + fade <= start || a - fade >= end) continue;
    if (gain.empty()) gain.assign(static_cast<size_t>(frames), 1.0f);
    for (int64_t t = std::max(start, a - fade); !sounds_only && t < std::min(end, b + fade); ++t) {
      const int64_t out = t < a ? a - t : t >= b ? t - b + 1 : 0;
      float& now = gain[static_cast<size_t>(t - start)];
      now = std::min(now, region_gain(r, out, fade));
    }
    if (r.mode != model::MuteMode::Sound) continue;
    if (add.empty()) add.assign(static_cast<size_t>(frames), 0.0f);
    const std::vector<float>& snd = sound_samples(r.sound);
    const float level = static_cast<float>(std::pow(10.0, r.level_db / 20.0));
    for (const model::MuteSlot& s : model::mute_slots(c, r)) {
      const int64_t p = fl_to_sample(s.start_fl);
      const int64_t slot_end = std::min(b, fl_to_sample(s.end_fl));
      const int64_t q = std::min(slot_end, p + static_cast<int64_t>(snd.size()));
      for (int64_t t = std::max(start, p); t < std::min(end, q); ++t) {
        const float cut = std::min(1.0f, static_cast<float>(slot_end - t) / static_cast<float>(kWordFade));
        add[static_cast<size_t>(t - start)] += level * cut * snd[static_cast<size_t>(t - p)];
      }
    }
  }
  if (gain.empty()) return;
  for (int i = 0; i < frames; ++i) {
    const float extra = add.empty() ? 0.0f : add[static_cast<size_t>(i)];
    for (int ch = 0; ch < kChannels; ++ch) {
      float& v = x[static_cast<ptrdiff_t>(i) * kChannels + ch];
      v = v * gain[static_cast<size_t>(i)] + extra;
    }
  }
}

Limiter::Limiter(float ceiling)
    : ceiling_(ceiling), release_(1.0f - std::exp(-1.0f / (0.080f * static_cast<float>(kRate)))) {}

void Limiter::process(float* x, int frames) {
  for (int i = 0; i < frames; ++i) {
    float* f = x + static_cast<ptrdiff_t>(i) * kChannels;
    const float peak = std::max(std::fabs(f[0]), std::fabs(f[1]));
    const float needed = peak * gain_ > ceiling_ ? ceiling_ / peak : 1.0f;
    if (needed < gain_) {
      gain_ = needed;  // instant attack: never exceed the ceiling
    } else {
      gain_ += (std::min(1.0f, needed) - gain_) * release_;
      if (peak * gain_ > ceiling_) gain_ = ceiling_ / peak;
    }
    f[0] *= gain_;
    f[1] *= gain_;
  }
}

Mixer::Mixer() = default;
Mixer::~Mixer() = default;

void Mixer::reset() {
  limiter_.reset();
  loops_.clear();
  stretch_.clear();
}

// Sound of the clip for timeline samples [at, at + n) into clip_: speed and
// mute regions applied, no volume or fades.
bool Mixer::read_clip(const model::Track& track, const model::Clip& c, int64_t at, int n, SourceReader& r) {
  const int64_t num = std::max<int64_t>(1, c.speed.num);
  const int64_t den = std::max<int64_t>(1, c.speed.den);
  const int64_t src_in = fl_to_sample(c.src_in_fl);
  const int64_t rel = at - fl_to_sample(c.start_fl);
  clip_.resize(static_cast<size_t>(n) * kChannels);
  if (num == den) {
    if (!r.read(src_in + rel, n, clip_.data())) return false;
    apply_mutes(c, at, n, clip_.data());
    return true;
  }
  const bool looped = model::is_looped(c);
  const auto fetch = [&](int64_t pos, int frames, float* out) {
    if (!r.read(pos, frames, out)) return false;
    // The stretcher reads ahead, past a cut inside one take: each sample gets
    // the regions of the clip it belongs to.
    const model::Clip* owner = &c;
    const int64_t end = pos + frames;
    for (int64_t p = pos; p < end;) {
      const auto next = std::find_if(track.items.begin(), track.items.end(), [&](const auto& n) {
        return n->start_fl == owner->end_fl() && n->src_in_fl == owner->src_out_fl && n->media_id == c.media_id && model::is_looped(*n) == looped &&
               n->speed.num * den == num * n->speed.den;
      });
      const int64_t to = next == track.items.end() ? end : std::clamp(fl_to_sample((*next)->src_in_fl), p, end);
      if (to > p) mute_source(*owner, p, static_cast<int>(to - p), out + (p - pos) * kChannels);
      if (next != track.items.end()) owner = next->get();
      p = to;
    }
    return true;
  };
  if (c.speed.keep_pitch && num <= 2 * den && den <= 2 * num) {
    const int64_t g = std::gcd(num, den);
    const std::string key = track.id + '|' + c.media_id + '|' + std::to_string(num / g) + '/' +
                            std::to_string(den / g) + (looped ? "|loop" : "");
    auto it = stretch_.find(key);
    if (it == stretch_.end()) {
      if (stretch_.size() >= 16) {
        stretch_.erase(std::min_element(stretch_.begin(), stretch_.end(), [](const auto& a, const auto& b) {
          return a.second.used < b.second.used;
        }));
      }
      it = stretch_.emplace(key, Stretch{Stretcher(num / g, den / g)}).first;
    }
    it->second.used = ++passes_;
    // Timeline -> output axis of the stretcher (source 0 = 0).
    const int64_t shift = core::mul_div_sat(c.src_in_fl, den, num, core::Rounding::Nearest) - c.start_fl;
    if (!it->second.s.read(fl_to_sample(sample_to_fl(at) + shift), n, clip_.data(), fetch)) return false;
  } else {
    // Pitch follows the speed: interpolate; far above 2x average what is skipped.
    const double step = static_cast<double>(num) / static_cast<double>(den);
    const double p0 = static_cast<double>(src_in) + static_cast<double>(rel) * step;
    const int64_t first = static_cast<int64_t>(std::floor(p0));
    const int width = step > 2.0 ? static_cast<int>(std::lround(step)) : 1;
    const int need = static_cast<int>(std::ceil(n * step)) + width + 1;
    src_.resize(static_cast<size_t>(need) * kChannels);
    if (!fetch(first, need, src_.data())) return false;
    for (int i = 0; i < n; ++i) {
      const double p = p0 + i * step - static_cast<double>(first);
      const int k = std::min(need - width - 1, static_cast<int>(p));
      const float* s = src_.data() + static_cast<ptrdiff_t>(k) * kChannels;
      const float w = static_cast<float>(p - k);
      for (int ch = 0; ch < kChannels; ++ch) {
        float v = 0;
        if (width > 1) {
          for (int j = 0; j < width; ++j) v += s[j * kChannels + ch];
          v /= static_cast<float>(width);
        } else {
          v = s[ch] + (s[kChannels + ch] - s[ch]) * w;
        }
        clip_[static_cast<size_t>(i) * kChannels + static_cast<size_t>(ch)] = v;
      }
    }
  }
  apply_mutes(c, at, n, clip_.data(), true);
  return true;
}

void Mixer::mix(const model::Document& doc, int64_t start, int frames, float* out, const ReaderProvider& readers) {
  std::fill(out, out + static_cast<ptrdiff_t>(frames) * kChannels, 0.0f);
  const int64_t end = start + frames;
  for (const auto& tp : doc.tracks) {
    const model::Track& track = *tp;
    for (const auto& cp : track.items) {
      const model::Clip& c = *cp;
      const int64_t cs = fl_to_sample(c.start_fl);
      const int64_t ce = fl_to_sample(c.end_fl());
      if (ce <= start || cs >= end) continue;
      const float gain = clip_gain(doc, track, c);
      if (gain <= 0.0f) continue;
      const model::MediaRef* m = doc.find_media(c.media_id);
      SourceReader* r = readers ? readers(*m) : nullptr;
      if (r == nullptr) continue;
      const int64_t period = model::is_looped(c) ? loop_period(m->duration_fl) : 0;
      if (period > 0) {
        std::unique_ptr<LoopReader>& loop = loops_[m->id];
        if (loop == nullptr || !loop->wraps(*r, period)) loop = std::make_unique<LoopReader>(*r, period);
        r = loop.get();
      }
      const int64_t a = std::max(start, cs);
      const int64_t b = std::min(end, ce);
      const int n = static_cast<int>(b - a);
      if (!read_clip(track, c, a, n, *r)) continue;
      int64_t in_fl = 0, out_fl = 0;
      model::effective_fades(c, &in_fl, &out_fl);
      const int64_t fade_in = fl_to_sample(in_fl), fade_out = fl_to_sample(out_fl);
      float* o = out + (a - start) * kChannels;
      std::optional<model::CurveReader> curve;
      if (c.audio.curve && c.audio.curve->enabled) curve.emplace(c.audio.curve->points);
      for (int i = 0; i < n; ++i) {
        float g = gain * fade_gain(a + i, cs, ce, fade_in, fade_out);
        if (curve) g *= static_cast<float>(curve->at(model::source_position(c, sample_to_fl(a + i))));
        for (int ch = 0; ch < kChannels; ++ch) o[i * kChannels + ch] += g * clip_[static_cast<size_t>(i * kChannels + ch)];
      }
    }
  }
  limiter_.process(out, frames);
}

}  // namespace ac::audio
