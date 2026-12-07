// Time base of the engine: int64 "flicks", 1 s = 705,600,000 flicks.
// A flick divides evenly every common frame rate (24, 25, 30, 48, 50, 60, 120,
// 23.976, 29.97, 59.94) and the 44.1/48 kHz sample rates, so frame and sample
// positions are exact integers and never drift when accumulated.
#pragma once

#include <cstdint>

namespace ac::core {

inline constexpr int64_t kFlicksPerSecond = 705'600'000;
inline constexpr int64_t kFlicksPerMillisecond = kFlicksPerSecond / 1000;  // 705,600 (exact)

// A rate or ratio stored as a fraction, e.g. fps 30000/1001 or clip speed 20/10.
struct Rational {
  int64_t num = 0;
  int64_t den = 1;
};

// Positive num and den.
bool is_valid_rate(Rational r) noexcept;

enum class Rounding {
  Floor,       // toward -infinity
  Ceil,        // toward +infinity
  Nearest,     // half away from zero
  TowardZero,  // truncate
};

// Computes a * b / c with a 128-bit intermediate product, rounded as requested.
// Returns false (and leaves *out untouched) if c == 0 or the result does not fit
// in int64.
bool mul_div(int64_t a, int64_t b, int64_t c, Rounding rounding, int64_t* out) noexcept;

// Same as mul_div but saturates to INT64_MIN/INT64_MAX on overflow and returns
// 0 when c == 0. For call sites where inputs are already validated.
int64_t mul_div_sat(int64_t a, int64_t b, int64_t c, Rounding rounding) noexcept;

// Seconds <-> flicks (double, rounded to nearest flick, saturating).
int64_t seconds_to_flicks(double seconds) noexcept;
double flicks_to_seconds(int64_t flicks) noexcept;

// Milliseconds <-> flicks. ms -> flicks is exact.
int64_t ms_to_flicks(int64_t ms) noexcept;
int64_t flicks_to_ms(int64_t flicks, Rounding rounding = Rounding::Nearest) noexcept;

// Frame index <-> flicks at a frame rate (frames per second as a fraction).
// Frame n starts at n * den / num seconds. Invalid rates yield 0.
int64_t frame_to_flicks(int64_t frame, Rational fps) noexcept;
int64_t flicks_to_frame(int64_t flicks, Rational fps, Rounding rounding = Rounding::Floor) noexcept;
// Snaps a time to a frame boundary.
int64_t snap_to_frame(int64_t flicks, Rational fps, Rounding rounding = Rounding::Nearest) noexcept;
// Duration of one frame in flicks, rounded to nearest (exact for common rates).
int64_t frame_duration(Rational fps) noexcept;

// Sample index <-> flicks at an audio sample rate (Hz).
int64_t samples_to_flicks(int64_t samples, int32_t sample_rate) noexcept;
int64_t flicks_to_samples(int64_t flicks, int32_t sample_rate,
                          Rounding rounding = Rounding::Floor) noexcept;

// Converts between flicks and a stream time base (e.g. FFmpeg AVRational
// {1, 90000}): ticks * tb.num / tb.den seconds.
int64_t ticks_to_flicks(int64_t ticks, Rational time_base,
                        Rounding rounding = Rounding::Nearest) noexcept;
int64_t flicks_to_ticks(int64_t flicks, Rational time_base,
                        Rounding rounding = Rounding::Nearest) noexcept;

}  // namespace ac::core
