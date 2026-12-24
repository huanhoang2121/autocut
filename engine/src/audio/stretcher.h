// Time stretch that keeps the pitch (F-009 item 4): WSOLA at 48 kHz stereo.
// The output is addressed by sample on an axis that starts at source 0
// (output = source / speed), not at the clip: both halves of a split clip read
// one continuous sound. Reading on from the last position continues; any other
// position starts anew there.
#pragma once

#include <cstdint>
#include <functional>
#include <vector>

namespace ac::audio {

class Stretcher {
 public:
  // Reads `frames` source frames from `pos` (>= 0), always forward.
  using Fetch = std::function<bool(int64_t pos, int frames, float* out)>;

  Stretcher(int64_t num, int64_t den) : num_(num), den_(den) {}
  // Writes output frames [pos, pos + frames). False when the source failed.
  bool read(int64_t pos, int frames, float* out, const Fetch& fetch);

 private:
  static constexpr int kHop = 720;     // 15 ms; windows are twice as long
  static constexpr int kSearch = 480;  // +-10 ms: covers one period of a low voice
  static constexpr int kHistory = 64;  // output kept for reads that overlap a little

  int64_t nominal(int64_t out_pos) const;  // source start of the window placed at out_pos
  bool hop(const Fetch& fetch);
  bool load_until(int64_t end, const Fetch& fetch);
  int64_t best_match(int64_t follow, int64_t around) const;
  const float* at(int64_t source) const { return src_.data() + (source - src_start_) * 2; }
  int64_t out_end() const { return out_start_ + static_cast<int64_t>(out_.size() / 2); }

  const int64_t num_, den_;
  bool fresh_ = true;
  int64_t last_ = 0;  // source start of the last window
  std::vector<float> src_, tail_, out_;  // interleaved stereo
  std::vector<float> mono_;              // of src_, for the search
  int64_t src_start_ = 0, out_start_ = 0;
};

}  // namespace ac::audio
