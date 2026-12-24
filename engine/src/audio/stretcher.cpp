#include "audio/stretcher.h"

#include <algorithm>
#include <cmath>

#include "core/flicks.h"

namespace ac::audio {
namespace {

int64_t scale(int64_t v, int64_t num, int64_t den) { return core::mul_div_sat(v, num, den, core::Rounding::Nearest); }

// Rising half of a Hann window; the falling half is 1 - rise.
const std::vector<float>& rise(int n) {
  static const std::vector<float> w = [n] {
    std::vector<float> v(static_cast<size_t>(n));
    for (int i = 0; i < n; ++i) v[static_cast<size_t>(i)] = static_cast<float>(0.5 - 0.5 * std::cos(3.14159265358979 * (i + 0.5) / n));
    return v;
  }();
  return w;
}

}  // namespace

// The middle of the window lies at its exact place, so sound and picture agree.
int64_t Stretcher::nominal(int64_t out_pos) const { return scale(out_pos + kHop, num_, den_) - kHop; }

bool Stretcher::load_until(int64_t end, const Fetch& fetch) {
  const int64_t have = src_start_ + static_cast<int64_t>(mono_.size());
  if (end <= have) return true;
  const auto n = static_cast<size_t>(end - have);
  const size_t old = mono_.size();
  src_.resize((old + n) * 2, 0.0f);
  mono_.resize(old + n, 0.0f);
  const int64_t from = std::max<int64_t>(have, 0);  // silence before the start of the media
  if (end > from && !fetch(from, static_cast<int>(end - from), src_.data() + (from - src_start_) * 2)) return false;
  // Uneven weights: sound in opposite phase on both sides must not cancel out.
  for (size_t i = old; i < mono_.size(); ++i) mono_[i] = 0.6f * src_[2 * i] + 0.4f * src_[2 * i + 1];
  return true;
}

// Start of the window near `around` that carries on best from `follow`.
int64_t Stretcher::best_match(int64_t follow, int64_t around) const {
  const float* want = mono_.data() + (follow - src_start_);
  const auto score = [&](int64_t start, int step) {
    const float* x = mono_.data() + (start - src_start_);
    double dot = 0, energy = 1e-9;
    for (int i = 0; i < kHop; i += step) {
      dot += want[i] * x[i];
      energy += x[i] * x[i];
    }
    return dot / std::sqrt(energy);
  };
  int64_t best = around;
  double top = score(around, 2);
  const auto search = [&](int64_t from, int64_t to, int by, int step) {
    for (int64_t s = from; s <= to; s += by) {
      const double v = score(s, step);
      if (v > top) {
        top = v;
        best = s;
      }
    }
  };
  search(around - kSearch, around + kSearch, 2, 2);
  const int64_t coarse = best;
  top = score(best, 1);
  search(std::max(around - kSearch, coarse - 1), std::min(around + kSearch, coarse + 1), 1, 1);
  return best;
}

bool Stretcher::hop(const Fetch& fetch) {
  const std::vector<float>& up = rise(kHop);
  const int64_t v = out_end();
  int64_t start = 0;
  if (fresh_) {
    start = scale(v, num_, den_);
    src_start_ = std::min(start, nominal(v + kHop) - kSearch);
    src_.clear();
    mono_.clear();
    if (!load_until(start + 2 * kHop, fetch)) return false;
    out_.insert(out_.end(), at(start), at(start) + 2 * kHop);
  } else {
    const int64_t follow = last_ + kHop;
    const int64_t around = nominal(v);
    if (!load_until(std::max(follow + kHop, around + kSearch + 2 * kHop), fetch)) return false;
    start = best_match(follow, around);
    const float* x = at(start);
    for (int i = 0; i < kHop; ++i) {
      const float w = up[static_cast<size_t>(i)];
      for (int ch = 0; ch < 2; ++ch) out_.push_back(tail_[static_cast<size_t>(2 * i + ch)] + w * x[2 * i + ch]);
    }
  }
  fresh_ = false;
  last_ = start;
  tail_.resize(2 * kHop);
  const float* x = at(start + kHop);
  for (int i = 0; i < kHop; ++i) {
    const float w = 1.0f - up[static_cast<size_t>(i)];
    for (int ch = 0; ch < 2; ++ch) tail_[static_cast<size_t>(2 * i + ch)] = w * x[2 * i + ch];
  }
  const int64_t keep = std::min(last_ + kHop, nominal(v + kHop) - kSearch);
  if (keep > src_start_) {
    const auto n = std::min<int64_t>(keep - src_start_, static_cast<int64_t>(mono_.size()));
    src_.erase(src_.begin(), src_.begin() + static_cast<std::ptrdiff_t>(n * 2));
    mono_.erase(mono_.begin(), mono_.begin() + static_cast<std::ptrdiff_t>(n));
    src_start_ += n;
  }
  return true;
}

bool Stretcher::read(int64_t pos, int frames, float* out, const Fetch& fetch) {
  if (pos < out_start_ || pos > out_end() + kHop) fresh_ = true;
  if (fresh_) {
    out_.clear();
    out_start_ = pos;
  }
  while (out_end() < pos + frames) {
    if (!hop(fetch)) {
      fresh_ = true;
      return false;
    }
  }
  const auto first = out_.begin() + static_cast<std::ptrdiff_t>((pos - out_start_) * 2);
  std::copy(first, first + static_cast<std::ptrdiff_t>(frames) * 2, out);
  const int64_t drop = pos + frames - kHistory - out_start_;
  if (drop > 0) {
    out_.erase(out_.begin(), out_.begin() + static_cast<std::ptrdiff_t>(drop * 2));
    out_start_ += drop;
  }
  return true;
}

}  // namespace ac::audio
