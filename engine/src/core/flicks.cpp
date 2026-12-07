#include "core/flicks.h"

#include <cmath>
#include <limits>

namespace ac::core {
namespace {

constexpr int64_t kMin = std::numeric_limits<int64_t>::min();
constexpr int64_t kMax = std::numeric_limits<int64_t>::max();

uint64_t magnitude(int64_t v) noexcept {
  // Well defined for INT64_MIN as well (2^63).
  return v < 0 ? (~static_cast<uint64_t>(v) + 1u) : static_cast<uint64_t>(v);
}

// Unsigned 64 x 64 -> 128 multiply, then 128 / 64 divide.
// Returns false if the quotient does not fit in 64 bits.
bool umul_udiv(uint64_t a, uint64_t b, uint64_t c, uint64_t* q, uint64_t* r) noexcept {
#if defined(__SIZEOF_INT128__)
  const unsigned __int128 p = static_cast<unsigned __int128>(a) * b;
  const unsigned __int128 qq = p / c;
  if (qq >> 64) return false;
  *q = static_cast<uint64_t>(qq);
  *r = static_cast<uint64_t>(p % c);
  return true;
#else
  // Portable path (MSVC): schoolbook multiply with 32-bit limbs.
  const uint64_t a_lo = a & 0xffffffffu, a_hi = a >> 32;
  const uint64_t b_lo = b & 0xffffffffu, b_hi = b >> 32;
  const uint64_t p0 = a_lo * b_lo;
  const uint64_t p1 = a_lo * b_hi;
  const uint64_t p2 = a_hi * b_lo;
  const uint64_t p3 = a_hi * b_hi;
  const uint64_t mid = (p0 >> 32) + (p1 & 0xffffffffu) + (p2 & 0xffffffffu);
  uint64_t lo = (p0 & 0xffffffffu) | (mid << 32);
  uint64_t hi = p3 + (p1 >> 32) + (p2 >> 32) + (mid >> 32);
  if (hi >= c) return false;  // quotient would need more than 64 bits
  if (hi == 0) {
    *q = lo / c;
    *r = lo % c;
    return true;
  }
  // Restoring long division of (hi:lo) by c; hi < c guarantees a 64-bit quotient.
  uint64_t rem = hi;
  uint64_t quot = 0;
  for (int i = 0; i < 64; ++i) {
    const bool carry = (rem >> 63) != 0;
    rem = (rem << 1) | (lo >> 63);
    lo <<= 1;
    quot <<= 1;
    if (carry || rem >= c) {
      rem -= c;
      quot |= 1u;
    }
  }
  *q = quot;
  *r = rem;
  return true;
#endif
}

}  // namespace

bool is_valid_rate(Rational r) noexcept { return r.num > 0 && r.den > 0; }

bool mul_div(int64_t a, int64_t b, int64_t c, Rounding rounding, int64_t* out) noexcept {
  if (c == 0 || out == nullptr) return false;
  const uint64_t ua = magnitude(a), ub = magnitude(b), uc = magnitude(c);
  uint64_t q = 0, r = 0;
  if (!umul_udiv(ua, ub, uc, &q, &r)) return false;
  const bool negative = ((a < 0) != (b < 0)) != (c < 0) && (ua != 0 && ub != 0);
  if (r != 0) {
    bool round_up_magnitude = false;
    switch (rounding) {
      case Rounding::Floor: round_up_magnitude = negative; break;
      case Rounding::Ceil: round_up_magnitude = !negative; break;
      case Rounding::Nearest: round_up_magnitude = r >= uc - r; break;  // 2r >= c without overflow
      case Rounding::TowardZero: round_up_magnitude = false; break;
    }
    if (round_up_magnitude) {
      if (q == std::numeric_limits<uint64_t>::max()) return false;
      ++q;
    }
  }
  if (negative) {
    if (q > magnitude(kMin)) return false;
    *out = q == magnitude(kMin) ? kMin : -static_cast<int64_t>(q);
  } else {
    if (q > static_cast<uint64_t>(kMax)) return false;
    *out = static_cast<int64_t>(q);
  }
  return true;
}

int64_t mul_div_sat(int64_t a, int64_t b, int64_t c, Rounding rounding) noexcept {
  if (c == 0) return 0;
  int64_t out = 0;
  if (mul_div(a, b, c, rounding, &out)) return out;
  const bool negative = ((a < 0) != (b < 0)) != (c < 0);
  return negative ? kMin : kMax;
}

int64_t seconds_to_flicks(double seconds) noexcept {
  if (std::isnan(seconds)) return 0;
  const double f = std::round(seconds * static_cast<double>(kFlicksPerSecond));
  if (f >= 9.2233720368547758e18) return kMax;
  if (f <= -9.2233720368547758e18) return kMin;
  return static_cast<int64_t>(f);
}

double flicks_to_seconds(int64_t flicks) noexcept {
  // Split to keep precision for large values.
  const int64_t whole = flicks / kFlicksPerSecond;
  const int64_t frac = flicks % kFlicksPerSecond;
  return static_cast<double>(whole) + static_cast<double>(frac) / static_cast<double>(kFlicksPerSecond);
}

int64_t ms_to_flicks(int64_t ms) noexcept {
  return mul_div_sat(ms, kFlicksPerMillisecond, 1, Rounding::TowardZero);
}

int64_t flicks_to_ms(int64_t flicks, Rounding rounding) noexcept {
  return mul_div_sat(flicks, 1, kFlicksPerMillisecond, rounding);
}

int64_t frame_to_flicks(int64_t frame, Rational fps) noexcept {
  if (!is_valid_rate(fps)) return 0;
  // frame * kFlicksPerSecond * den / num, with the constant folded first when
  // it divides exactly (keeps the intermediate small).
  int64_t per_frame_num = 0;
  if (mul_div(kFlicksPerSecond, fps.den, 1, Rounding::TowardZero, &per_frame_num)) {
    return mul_div_sat(frame, per_frame_num, fps.num, Rounding::Nearest);
  }
  return mul_div_sat(frame, kFlicksPerSecond, fps.num, Rounding::Nearest);
}

int64_t flicks_to_frame(int64_t flicks, Rational fps, Rounding rounding) noexcept {
  if (!is_valid_rate(fps)) return 0;
  int64_t per_frame_num = 0;  // flicks * num / (kFlicksPerSecond * den)
  if (!mul_div(kFlicksPerSecond, fps.den, 1, Rounding::TowardZero, &per_frame_num)) return 0;
  return mul_div_sat(flicks, fps.num, per_frame_num, rounding);
}

int64_t snap_to_frame(int64_t flicks, Rational fps, Rounding rounding) noexcept {
  if (!is_valid_rate(fps)) return flicks;
  return frame_to_flicks(flicks_to_frame(flicks, fps, rounding), fps);
}

int64_t frame_duration(Rational fps) noexcept { return frame_to_flicks(1, fps); }

int64_t samples_to_flicks(int64_t samples, int32_t sample_rate) noexcept {
  if (sample_rate <= 0) return 0;
  return mul_div_sat(samples, kFlicksPerSecond, sample_rate, Rounding::Nearest);
}

int64_t flicks_to_samples(int64_t flicks, int32_t sample_rate, Rounding rounding) noexcept {
  if (sample_rate <= 0) return 0;
  return mul_div_sat(flicks, sample_rate, kFlicksPerSecond, rounding);
}

int64_t ticks_to_flicks(int64_t ticks, Rational time_base, Rounding rounding) noexcept {
  if (!is_valid_rate(time_base)) return 0;
  int64_t scaled = 0;  // kFlicksPerSecond * tb.num
  if (!mul_div(kFlicksPerSecond, time_base.num, 1, Rounding::TowardZero, &scaled)) return 0;
  return mul_div_sat(ticks, scaled, time_base.den, rounding);
}

int64_t flicks_to_ticks(int64_t flicks, Rational time_base, Rounding rounding) noexcept {
  if (!is_valid_rate(time_base)) return 0;
  int64_t scaled = 0;  // kFlicksPerSecond * tb.num
  if (!mul_div(kFlicksPerSecond, time_base.num, 1, Rounding::TowardZero, &scaled)) return 0;
  return mul_div_sat(flicks, time_base.den, scaled, rounding);
}

}  // namespace ac::core
