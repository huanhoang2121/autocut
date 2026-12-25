// Looped music (F-018 item 10, F-055 item 5): one song read as an endless one.
//
// A looped clip addresses its source on an axis that goes on past the end of the
// song. With a song of D samples and a crossfade of X = 100 ms, lap k starts at
// k * P, P = D - X. At position v, k = floor(v / P) and u = v - k * P: the first X
// samples of every lap but the first mix the end of the song (P + u, cos) with its
// start (u, sin); everything else is sample u. The app draws the same axis.
#pragma once

#include <cstdint>
#include <vector>

#include "audio/mixer.h"

namespace ac::audio {

inline constexpr int64_t kLoopJoin = kRate / 10;  // X
inline constexpr int64_t kMinLoopFl = core::kFlicksPerSecond;  // shorter songs cannot be looped

// P of a song, in samples; 0 when it is too short to be looped.
inline int64_t loop_period(int64_t song_fl) {
  return song_fl < kMinLoopFl ? 0 : fl_to_sample(song_fl) - kLoopJoin;
}

// Wraps the reader of the song. Not thread-safe, like every reader.
class LoopReader final : public SourceReader {
 public:
  // period: loop_period(), > 0.
  LoopReader(SourceReader& song, int64_t period) : song_(&song), period_(period) {}
  bool read(int64_t pos, int frames, float* out) override;
  bool wraps(const SourceReader& song, int64_t period) const { return song_ == &song && period_ == period; }

 private:
  bool read_song(int64_t pos, int frames, float* out);
  bool load_join();

  SourceReader* song_;
  int64_t period_;
  int64_t next_ = -1;        // where the last read of the song ended
  std::vector<float> join_;  // the mixed crossfade: the same in every lap
};

}  // namespace ac::audio
