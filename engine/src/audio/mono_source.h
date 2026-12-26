// Sound of a media file at 16 kHz mono, as the speech models want it.
#pragma once

#if defined(AC_HAVE_FFMPEG)

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <memory>
#include <utility>
#include <vector>

#include "asr/words.h"
#include "audio/audio_reader.h"
#include "audio/loop_reader.h"
#include "core/cancel.h"

namespace ac::audio {

// 48 kHz stereo reader -> 16 kHz mono: windowed-sinc low-pass, then every 3rd sample.
class MonoSource {
 public:
  // loop_period > 0: positions on the endless axis of a looped song.
  explicit MonoSource(std::unique_ptr<FfmpegAudioReader> r, int64_t loop_period = 0)
      : file_(std::move(r)), reader_(file_.get()) {
    if (loop_period > 0) {
      loop_ = std::make_unique<LoopReader>(*file_, loop_period);
      reader_ = loop_.get();
    }
    double sum = 0;
    for (int i = 0; i < kTaps; ++i) {
      const double x = i - kHalf;
      const double fc = 7200.0 / kRate;
      const double sinc = x == 0 ? 2 * fc : std::sin(2 * kPi * fc * x) / (kPi * x);
      taps_[i] = static_cast<float>(sinc * (0.54 + 0.46 * std::cos(kPi * x / (kHalf + 1))));
      sum += taps_[i];
    }
    for (float& t : taps_) t = static_cast<float>(t / sum);
  }

  bool read(int64_t pos, int64_t count, float* out, const core::CancelToken& cancel) {
    constexpr int64_t kStep = asr::kSampleRate * 5;
    std::vector<float> in, mono, tail;
    for (int64_t done = 0; done < count && !cancel.cancelled(); done += kStep) {
      const int64_t n = std::min(kStep, count - done);
      const int64_t first = (pos + done) * 3 - kHalf;
      const int64_t frames = n * 3 + kTaps;
      mono.assign(static_cast<size_t>(frames), 0.0f);
      // The filter overlaps the previous step: reuse it, the reader only reads forward.
      std::copy(tail.begin(), tail.end(), mono.begin());
      const int64_t skip = tail.empty() ? std::max<int64_t>(0, -first) : kTaps;
      in.resize(static_cast<size_t>(frames - skip) * 2);
      if (!reader_->read(first + skip, static_cast<int>(frames - skip), in.data())) return false;
      for (int64_t i = skip; i < frames; ++i) {
        const size_t k = static_cast<size_t>(i - skip) * 2;
        mono[static_cast<size_t>(i)] = 0.5f * (in[k] + in[k + 1]);
      }
      tail.assign(mono.end() - kTaps, mono.end());
      for (int64_t i = 0; i < n; ++i) {
        const float* m = mono.data() + i * 3;
        float v = 0;
        for (int t = 0; t < kTaps; ++t) v += m[t] * taps_[t];
        out[done + i] = v;
      }
    }
    return true;
  }

  const FfmpegAudioReader& file() const { return *file_; }

 private:
  static constexpr double kPi = 3.14159265358979323846;
  static constexpr int kHalf = 32;
  static constexpr int kTaps = 2 * kHalf + 1;
  float taps_[kTaps]{};
  std::unique_ptr<FfmpegAudioReader> file_;
  std::unique_ptr<LoopReader> loop_;
  SourceReader* reader_;
};

}  // namespace ac::audio

#endif
