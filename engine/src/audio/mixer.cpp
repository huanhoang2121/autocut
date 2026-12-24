#include "audio/mixer.h"

#include <algorithm>
#include <cmath>

#include "audio/sounds.h"
#include "model/mutes.h"

namespace ac::audio {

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

void apply_mutes(const model::Clip& c, int64_t start, int frames, float* x) {
  if (!c.extra.is_object() || !c.extra.contains("muteRegions")) return;
  constexpr int64_t kFade = kRate / 100;  // 10 ms outside each edge: nothing of the word is left inside
  const int64_t end = start + frames;
  std::vector<float> gain;  // of the original sound
  std::vector<float> add;   // replacement sounds, mono
  for (const model::MuteRegion& r : model::mutes_of(c)) {
    int64_t af = 0, bf = 0;
    if (!model::mute_on_timeline(c, r, &af, &bf)) continue;
    const int64_t a = fl_to_sample(af), b = std::max(a + 1, fl_to_sample(bf));
    if (b + kFade <= start || a - kFade >= end) continue;
    if (gain.empty()) gain.assign(static_cast<size_t>(frames), 1.0f);
    const float left = r.mode == model::MuteMode::Reduce ? static_cast<float>(r.percent / 100.0) : 0.0f;
    for (int64_t t = std::max(start, a - kFade); t < std::min(end, b + kFade); ++t) {
      const int64_t out = t < a ? a - t : t >= b ? t - b + 1 : 0;
      const float g = left + (1.0f - left) * static_cast<float>(out) / static_cast<float>(kFade);
      float& now = gain[static_cast<size_t>(t - start)];
      now = std::min(now, g);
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
        const float fade = std::min(1.0f, static_cast<float>(slot_end - t) / static_cast<float>(kFade));
        add[static_cast<size_t>(t - start)] += level * fade * snd[static_cast<size_t>(t - p)];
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
      const int64_t a = std::max(start, cs);
      const int64_t b = std::min(end, ce);
      const int n = static_cast<int>(b - a);
      const int64_t num = std::max<int64_t>(1, c.speed.num);
      const int64_t den = std::max<int64_t>(1, c.speed.den);
      const int64_t src_in = fl_to_sample(c.src_in_fl);
      float* o = out + (a - start) * kChannels;
      if (num == den) {
        clip_.resize(static_cast<size_t>(n) * kChannels);
        if (!r->read(src_in + (a - cs), n, clip_.data())) continue;
      } else {
        // Speed change (M2 clip.set_speed): linear interpolation, pitch follows speed.
        const double step = static_cast<double>(num) / static_cast<double>(den);
        const double p0 = static_cast<double>(src_in) + static_cast<double>(a - cs) * step;
        const int64_t first = static_cast<int64_t>(std::floor(p0));
        const int need = static_cast<int>(std::ceil(n * step)) + 2;
        src_.resize(static_cast<size_t>(need) * kChannels);
        if (!r->read(first, need, src_.data())) continue;
        clip_.resize(static_cast<size_t>(n) * kChannels);
        for (int i = 0; i < n; ++i) {
          const double p = p0 + i * step - static_cast<double>(first);
          const int k = std::min(need - 2, static_cast<int>(p));
          const float w = static_cast<float>(p - k);
          for (int ch = 0; ch < kChannels; ++ch) {
            const float s0 = src_[static_cast<size_t>(k) * kChannels + ch];
            const float s1 = src_[static_cast<size_t>(k + 1) * kChannels + ch];
            clip_[static_cast<size_t>(i) * kChannels + ch] = s0 + (s1 - s0) * w;
          }
        }
      }
      apply_mutes(c, a, n, clip_.data());
      for (int i = 0; i < n * kChannels; ++i) o[i] += gain * clip_[static_cast<size_t>(i)];
    }
  }
  limiter_.process(out, frames);
}

}  // namespace ac::audio
