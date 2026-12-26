// Audio graph (BE-7, F-014): per clip mute regions, volume 0..4 (linear), speed
// (F-009), replacement sounds, fades (F-021) and volume keyframes (F-071), clip/track mute,
// sum of every audible clip at 48 kHz stereo float, then a peak limiter. Pure
// code: media samples come from SourceReader objects supplied by the caller.
#pragma once

#include <cstdint>
#include <functional>
#include <map>
#include <memory>
#include <string>
#include <vector>

#include "audio/stretcher.h"
#include "model/types.h"

namespace ac::audio {

inline constexpr int kRate = 48000;
inline constexpr int kChannels = 2;
inline constexpr int64_t kFlicksPerSample = 14700;  // 705,600,000 / 48,000

inline int64_t fl_to_sample(int64_t fl) { return fl >= 0 ? fl / kFlicksPerSample : -((-fl + kFlicksPerSample - 1) / kFlicksPerSample); }
inline int64_t sample_to_fl(int64_t s) { return s * kFlicksPerSample; }

// Media audio at 48 kHz stereo interleaved float, addressed by source sample.
class SourceReader {
 public:
  virtual ~SourceReader() = default;
  // Writes `frames` frames starting at source sample `pos` (silence where the
  // media has no audio, e.g. past its end). Returns false on a fatal error.
  virtual bool read(int64_t pos, int frames, float* out) = 0;
};

using ReaderProvider = std::function<SourceReader*(const model::MediaRef& media)>;

// Effective linear gain of a clip (0 when it or its track is muted or it
// carries no audio: images, text, video whose audio was detached, media
// without an audio stream).
float clip_gain(const model::Document& doc, const model::Track& track, const model::Clip& clip);

// F-051: applies the mute regions of `clip` to its sound (before the clip
// volume). `x` holds timeline samples [start, start + frames), stereo.
// sounds_only: the original sound was already treated by mute_source.
void apply_mutes(const model::Clip& clip, int64_t start, int frames, float* x, bool sounds_only = false);
// The same gains on source samples [pos, pos + frames), before a speed change:
// a stretched word never leaks out of its region.
void mute_source(const model::Clip& clip, int64_t pos, int frames, float* x);

// F-021: gain of the clip fades at timeline sample t, clip = [start, end).
float fade_gain(int64_t t, int64_t start, int64_t end, int64_t fade_in, int64_t fade_out);

// Brick-wall peak limiter (instant attack, ~80 ms release), stereo-linked.
class Limiter {
 public:
  explicit Limiter(float ceiling = 0.98f);
  void process(float* interleaved, int frames);
  void reset() { gain_ = 1.0f; }
  float gain() const { return gain_; }

 private:
  float ceiling_;
  float gain_ = 1.0f;
  float release_;
};

class LoopReader;

class Mixer {
 public:
  Mixer();
  ~Mixer();
  // Mixes timeline samples [start, start + frames) into `out` (overwritten).
  void mix(const model::Document& doc, int64_t start, int frames, float* out, const ReaderProvider& readers);
  Limiter& limiter() { return limiter_; }
  // Forgets the sound played so far (jump, new pass).
  void reset();

 private:
  bool read_clip(const model::Track& track, const model::Clip& c, int64_t at, int frames, SourceReader& r);

  struct Stretch {
    Stretcher s;
    uint64_t used = 0;
  };
  std::map<std::string, Stretch> stretch_;  // track, media and speed
  std::map<model::Id, std::unique_ptr<LoopReader>> loops_;  // looped songs by media
  uint64_t passes_ = 0;
  std::vector<float> src_, clip_;
  Limiter limiter_;
};

}  // namespace ac::audio
