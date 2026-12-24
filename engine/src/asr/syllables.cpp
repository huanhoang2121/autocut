#include "asr/syllables.h"

#include <algorithm>
#include <cmath>

namespace ac::asr {
namespace {

constexpr int64_t kFrame = kSampleRate / 100;  // 10 ms
constexpr int64_t kMs = kSampleRate / 1000;
constexpr double kDip = 3.0;       // dB under the lower of two peaks = a border
constexpr double kSilence = 15.0;  // dB under the peak = quiet
constexpr double kNoise = 20.0;    // dB under the loudest = background
constexpr int64_t kPadBefore = 30 * kMs, kPadAfter = 50 * kMs;

std::vector<double> envelope(const float* s, int64_t n) {
  std::vector<double> raw(static_cast<size_t>(std::max<int64_t>(0, n / kFrame)), 0.0);
  for (size_t i = 0; i < raw.size(); ++i) {
    double e = 0;
    for (int64_t k = 0; k < kFrame; ++k) {
      const double v = s[static_cast<int64_t>(i) * kFrame + k];
      e += v * v;
    }
    raw[i] = e / static_cast<double>(kFrame);
  }
  std::vector<double> out(raw.size());
  for (size_t i = 0; i < raw.size(); ++i) {
    const size_t a = i == 0 ? 0 : i - 1, b = std::min(raw.size() - 1, i + 1);
    double e = 0;
    for (size_t k = a; k <= b; ++k) e += raw[k];
    out[i] = std::max(-90.0, 10.0 * std::log10(e / static_cast<double>(b - a + 1) + 1e-12));
  }
  return out;
}

struct Bump {
  size_t a = 0, b = 0;  // frames [a, b)
  double peak = -90;
};

std::vector<Bump> bumps(const std::vector<double>& env) {
  std::vector<Bump> v;
  if (env.empty()) return v;
  const auto add = [&](size_t a, size_t b) {
    v.push_back({a, b, *std::max_element(env.begin() + static_cast<std::ptrdiff_t>(a),
                                         env.begin() + static_cast<std::ptrdiff_t>(b))});
  };
  size_t from = 0;
  for (size_t i = 1; i + 1 < env.size(); ++i) {
    if (env[i] <= env[i - 1] && env[i] < env[i + 1]) {
      add(from, i);
      from = i;
    }
  }
  add(from, env.size());
  const auto join = [&](size_t i) {  // with i + 1
    v[i].b = v[i + 1].b;
    v[i].peak = std::max(v[i].peak, v[i + 1].peak);
    v.erase(v.begin() + static_cast<std::ptrdiff_t>(i) + 1);
  };
  const auto depth = [&](size_t i) { return std::min(v[i].peak, v[i + 1].peak) - env[v[i + 1].a]; };
  while (v.size() > 1) {  // shallowest dip first
    size_t k = 0;
    for (size_t i = 1; i + 1 < v.size(); ++i)
      if (depth(i) < depth(k)) k = i;
    if (depth(k) >= kDip) break;
    join(k);
  }
  const double top = std::max_element(v.begin(), v.end(), [](const Bump& x, const Bump& y) { return x.peak < y.peak; })->peak;
  for (auto& b : v) {  // quiet edges are not part of the syllable
    while (b.b - b.a > 1 && env[b.a] < b.peak - kSilence) ++b.a;
    while (b.b - b.a > 1 && env[b.b - 1] < b.peak - kSilence) --b.b;
  }
  v.erase(std::remove_if(v.begin(), v.end(), [&](const Bump& b) { return b.peak < top - kNoise || b.peak < -50; }), v.end());
  for (size_t i = 0; i < v.size();) {  // under 60 ms: part of a neighbour that touches it
    if (v[i].b - v[i].a >= 6 || v.size() == 1) {
      ++i;
      continue;
    }
    const bool left = i > 0 && v[i].a - v[i - 1].b <= 2;
    const bool right = i + 1 < v.size() && v[i + 1].a - v[i].b <= 2;
    if (left) {
      join(i - 1);
    } else if (right) {
      join(i);
    } else {
      v.erase(v.begin() + static_cast<std::ptrdiff_t>(i));
    }
  }
  return v;
}

Bounds padded(int64_t a, int64_t b, int64_t count, bool estimated) {
  return {{std::max<int64_t>(0, a - kPadBefore), std::min(count, b + kPadAfter)}, estimated, false};
}

int64_t overlap(Span x, Span y) { return std::min(x.b, y.b) - std::max(x.a, y.a); }

Bounds one(const Bump& hit, int64_t count, int64_t at) {
  int64_t a = static_cast<int64_t>(hit.a) * kFrame, b = static_cast<int64_t>(hit.b) * kFrame;
  if (b - a > 600 * kMs) {  // several syllables without a dip, or a shout
    const int64_t half = 225 * kMs;
    const int64_t mid = std::clamp(at, a + half, b - half);
    return padded(mid - half, mid + half, count, true);
  }
  return padded(a, b, count, false);
}

}  // namespace

std::vector<Span> find_syllables(const float* s, int64_t n) {
  std::vector<Span> out;
  for (const auto& b : bumps(envelope(s, n)))
    out.push_back({static_cast<int64_t>(b.a) * kFrame, static_cast<int64_t>(b.b) * kFrame});
  return out;
}

Bounds syllable_at(const float* s, int64_t n, int64_t at) {
  const std::vector<double> env = envelope(s, n);
  if (env.empty()) return {{at, at}, false, true};
  const double top = *std::max_element(env.begin(), env.end());
  const int64_t f = std::clamp<int64_t>(at / kFrame, 0, static_cast<int64_t>(env.size()) - 1);
  double near = -90;
  for (int64_t i = std::max<int64_t>(0, f - 5); i <= std::min<int64_t>(static_cast<int64_t>(env.size()) - 1, f + 5); ++i)
    near = std::max(near, env[static_cast<size_t>(i)]);
  if (top < -50 || near < top - kSilence) return {{at, at}, false, true};
  const Bump* best = nullptr;
  int64_t dist = 6;  // frames
  const std::vector<Bump> all = bumps(env);
  for (const auto& b : all) {
    const int64_t d = std::max<int64_t>({0, static_cast<int64_t>(b.a) - f, f - static_cast<int64_t>(b.b) + 1});
    if (d < dist) {
      dist = d;
      best = &b;
    }
  }
  if (best == nullptr) return {{std::max<int64_t>(0, at - 150 * kMs), std::min(n, at + 150 * kMs)}, true, false};
  return one(*best, n, at);
}

Bounds syllable_beside(const float* s, int64_t n, Span from, bool right) {
  const std::vector<Bump> all = bumps(envelope(s, n));
  const Bump* best = nullptr;
  for (const auto& b : all) {
    const int64_t mid = static_cast<int64_t>(b.a + b.b) * kFrame / 2;
    if (right ? mid <= from.b : mid >= from.a) continue;
    const int64_t gap = right ? static_cast<int64_t>(b.a) * kFrame - from.b : from.a - static_cast<int64_t>(b.b) * kFrame;
    if (gap > 1000 * kMs) continue;
    if (best == nullptr || !right) best = &b;  // nearest: first on the right, last on the left
  }
  if (best == nullptr) return {{from.a, from.a}, false, true};
  return one(*best, n, right ? static_cast<int64_t>(best->a) * kFrame : static_cast<int64_t>(best->b) * kFrame);
}

Bounds tighten(const float* s, int64_t n, Span phrase, int syllables, int64_t limit, bool late) {
  const int64_t max_len = 350 * kMs * std::max(1, syllables);
  Span seek = phrase;
  if (late) seek.a = std::min(seek.a + 100 * kMs, seek.b - 20 * kMs);
  seek.b = std::max(seek.a + 20 * kMs, std::min(seek.b, limit));
  int64_t a = -1, b = -1;
  for (const Span& x : find_syllables(s, n)) {
    if (overlap(x, seek) * 2 < std::min(x.b - x.a, seek.b - seek.a)) continue;
    if (a < 0) a = x.a;
    b = x.b;
  }
  // Too far from what was heard: other speech was taken in.
  const bool ok = a >= 0 && a >= phrase.a - 150 * kMs && a <= phrase.a + 250 * kMs && b >= phrase.b - 400 * kMs &&
                  b <= phrase.b + 150 * kMs && b <= limit + 60 * kMs && b - a >= 60 * kMs;
  if (!ok) return padded(phrase.a, std::min({phrase.b, phrase.a + max_len, std::max(limit, phrase.a + 80 * kMs)}), n, true);
  Bounds r = padded(a, b, n, false);
  // The padding may not reach into the next word.
  r.span.b = std::min(r.span.b, std::max(b, limit + 20 * kMs));
  return r;
}

}  // namespace ac::asr
