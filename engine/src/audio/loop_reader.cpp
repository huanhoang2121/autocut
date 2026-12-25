#include "audio/loop_reader.h"

#include <algorithm>
#include <cmath>

namespace ac::audio {
namespace {
// After a jump compressed sound needs a few packets before it is exact: they
// are read and dropped, so every lap sounds like the first one.
constexpr int64_t kRunUp = kRate / 10;
constexpr int64_t kOverlap = kRate / 10;  // steps back this small are no jump
}  // namespace

bool LoopReader::read_song(int64_t pos, int frames, float* out) {
  if (next_ < pos || next_ > pos + kOverlap) {
    const int run_up = static_cast<int>(std::min(pos, kRunUp));
    if (run_up > 0) {
      std::vector<float> dropped(static_cast<size_t>(run_up) * kChannels);
      if (!song_->read(pos - run_up, run_up, dropped.data())) return false;
    }
  }
  if (!song_->read(pos, frames, out)) return false;
  next_ = pos + frames;
  return true;
}

bool LoopReader::load_join() {
  if (!join_.empty()) return true;
  constexpr double kHalfPi = 1.57079632679489661923;
  const int n = static_cast<int>(kLoopJoin);
  std::vector<float> tail(static_cast<size_t>(n) * kChannels), head(tail.size());
  // The start comes last: the song goes on from there.
  if (!read_song(period_, n, tail.data()) || !read_song(0, n, head.data())) return false;
  for (int i = 0; i < n; ++i) {
    const double a = kHalfPi * i / n;
    const auto down = static_cast<float>(std::cos(a)), up = static_cast<float>(std::sin(a));
    for (int ch = 0; ch < kChannels; ++ch) {
      const size_t k = static_cast<size_t>(i) * kChannels + static_cast<size_t>(ch);
      tail[k] = tail[k] * down + head[k] * up;
    }
  }
  join_ = std::move(tail);
  return true;
}

bool LoopReader::read(int64_t pos, int frames, float* out) {
  if (pos < 0) {  // before the song
    const int n = static_cast<int>(std::min<int64_t>(frames, -pos));
    std::fill(out, out + static_cast<ptrdiff_t>(n) * kChannels, 0.0f);
    pos += n;
    frames -= n;
    out += static_cast<ptrdiff_t>(n) * kChannels;
  }
  while (frames > 0) {
    const int64_t lap = pos / period_, u = pos % period_;
    int n = 0;
    if (lap > 0 && u < kLoopJoin) {
      n = static_cast<int>(std::min<int64_t>(frames, kLoopJoin - u));
      if (!load_join()) return false;
      std::copy_n(join_.begin() + static_cast<ptrdiff_t>(u) * kChannels, static_cast<size_t>(n) * kChannels, out);
    } else {
      n = static_cast<int>(std::min<int64_t>(frames, period_ - u));
      if (!read_song(u, n, out)) return false;
    }
    pos += n;
    frames -= n;
    out += static_cast<ptrdiff_t>(n) * kChannels;
  }
  return true;
}

}  // namespace ac::audio
