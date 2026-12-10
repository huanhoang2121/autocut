#include "audio/mixer.h"

#include <algorithm>
#include <cmath>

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
        src_.resize(static_cast<size_t>(n) * kChannels);
        if (!r->read(src_in + (a - cs), n, src_.data())) continue;
        for (int i = 0; i < n * kChannels; ++i) o[i] += gain * src_[static_cast<size_t>(i)];
      } else {
        // Speed change (M2 clip.set_speed): linear interpolation, pitch follows speed.
        const double step = static_cast<double>(num) / static_cast<double>(den);
        const double p0 = static_cast<double>(src_in) + static_cast<double>(a - cs) * step;
        const int64_t first = static_cast<int64_t>(std::floor(p0));
        const int need = static_cast<int>(std::ceil(n * step)) + 2;
        src_.resize(static_cast<size_t>(need) * kChannels);
        if (!r->read(first, need, src_.data())) continue;
        for (int i = 0; i < n; ++i) {
          const double p = p0 + i * step - static_cast<double>(first);
          const int k = std::min(need - 2, static_cast<int>(p));
          const float w = static_cast<float>(p - k);
          for (int ch = 0; ch < kChannels; ++ch) {
            const float s0 = src_[static_cast<size_t>(k) * kChannels + ch];
            const float s1 = src_[static_cast<size_t>(k + 1) * kChannels + ch];
            o[i * kChannels + ch] += gain * (s0 + (s1 - s0) * w);
          }
        }
      }
    }
  }
  limiter_.process(out, frames);
}

}  // namespace ac::audio
