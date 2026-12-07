#include "core/flicks.h"

#include <gtest/gtest.h>

#include <cstdint>
#include <limits>

using namespace ac::core;

namespace {
constexpr int64_t kMax = std::numeric_limits<int64_t>::max();
constexpr int64_t kMin = std::numeric_limits<int64_t>::min();
}  // namespace

TEST(Flicks, ConstantMatchesPublicHeader) {
  EXPECT_EQ(kFlicksPerSecond, 705600000LL);
  EXPECT_EQ(kFlicksPerMillisecond * 1000, kFlicksPerSecond);
}

TEST(Flicks, CommonFrameRatesAreExact) {
  const Rational rates[] = {{24, 1},    {25, 1},       {30, 1},       {48, 1},    {50, 1},
                            {60, 1},    {120, 1},      {24000, 1001}, {30000, 1001},
                            {60000, 1001}};
  for (const Rational& r : rates) {
    // One frame duration times num/den is exactly one second worth of frames.
    int64_t per_frame = 0;
    ASSERT_TRUE(mul_div(kFlicksPerSecond, r.den, r.num, Rounding::TowardZero, &per_frame));
    EXPECT_EQ(per_frame * r.num, kFlicksPerSecond * r.den) << r.num << "/" << r.den;
    EXPECT_EQ(frame_duration(r), per_frame);
    // Accumulating a whole hour of frames does not drift.
    const int64_t frames_per_hour = 3600 * r.num / r.den;
    EXPECT_EQ(frame_to_flicks(frames_per_hour, r), per_frame * frames_per_hour);
  }
}

TEST(Flicks, CommonSampleRatesAreExact) {
  for (int32_t rate : {8000, 16000, 22050, 44100, 48000, 96000}) {
    EXPECT_EQ(kFlicksPerSecond % rate, 0) << rate;
    EXPECT_EQ(samples_to_flicks(rate, rate), kFlicksPerSecond);
    EXPECT_EQ(flicks_to_samples(kFlicksPerSecond * 7, rate), int64_t{rate} * 7);
  }
}

TEST(Flicks, FrameRoundTrip) {
  const Rational ntsc{30000, 1001};
  for (int64_t f : {0LL, 1LL, 29LL, 30LL, 1799LL, 107892LL, 1000000LL}) {
    EXPECT_EQ(flicks_to_frame(frame_to_flicks(f, ntsc), ntsc), f);
  }
  // A time inside frame 10 floors to 10, ceils to 11.
  const int64_t mid = frame_to_flicks(10, ntsc) + frame_duration(ntsc) / 2;
  EXPECT_EQ(flicks_to_frame(mid, ntsc, Rounding::Floor), 10);
  EXPECT_EQ(flicks_to_frame(mid, ntsc, Rounding::Ceil), 11);
  EXPECT_EQ(flicks_to_frame(mid + 1, ntsc, Rounding::Nearest), 11);
}

TEST(Flicks, SnapToFrame) {
  const Rational fps{30, 1};
  const int64_t frame = frame_duration(fps);  // 23,520,000
  EXPECT_EQ(frame, 23520000);
  EXPECT_EQ(snap_to_frame(frame * 3 + 1, fps), frame * 3);
  EXPECT_EQ(snap_to_frame(frame * 3 + frame / 2, fps), frame * 4);  // half rounds away
  EXPECT_EQ(snap_to_frame(frame * 3 + 1, fps, Rounding::Ceil), frame * 4);
  EXPECT_EQ(snap_to_frame(-frame - 1, fps, Rounding::Floor), -2 * frame);
}

TEST(Flicks, SecondsAndMilliseconds) {
  EXPECT_EQ(seconds_to_flicks(1.5), kFlicksPerSecond * 3 / 2);
  EXPECT_DOUBLE_EQ(flicks_to_seconds(kFlicksPerSecond * 4 * 3600), 4.0 * 3600.0);
  EXPECT_EQ(ms_to_flicks(10), 7056000);  // F-051 10 ms edge is exact
  EXPECT_EQ(flicks_to_ms(ms_to_flicks(123456)), 123456);
  EXPECT_EQ(flicks_to_ms(kFlicksPerMillisecond / 2 - 1), 0);
  EXPECT_EQ(flicks_to_ms(kFlicksPerMillisecond / 2), 1);
  EXPECT_EQ(flicks_to_ms(-kFlicksPerMillisecond / 2), -1);  // half away from zero
}

TEST(Flicks, StreamTimeBase) {
  const Rational tb90k{1, 90000};
  EXPECT_EQ(ticks_to_flicks(90000, tb90k), kFlicksPerSecond);
  EXPECT_EQ(ticks_to_flicks(3003, tb90k), frame_duration({30000, 1001}));
  EXPECT_EQ(flicks_to_ticks(frame_duration({30000, 1001}), tb90k), 3003);
  const Rational tb_ms{1, 1000};
  EXPECT_EQ(ticks_to_flicks(250, tb_ms), ms_to_flicks(250));
}

TEST(Flicks, MulDivRoundingModes) {
  int64_t out = 0;
  ASSERT_TRUE(mul_div(7, 1, 2, Rounding::Floor, &out));
  EXPECT_EQ(out, 3);
  ASSERT_TRUE(mul_div(-7, 1, 2, Rounding::Floor, &out));
  EXPECT_EQ(out, -4);
  ASSERT_TRUE(mul_div(7, 1, 2, Rounding::Ceil, &out));
  EXPECT_EQ(out, 4);
  ASSERT_TRUE(mul_div(-7, 1, 2, Rounding::Ceil, &out));
  EXPECT_EQ(out, -3);
  ASSERT_TRUE(mul_div(-7, 1, 2, Rounding::Nearest, &out));
  EXPECT_EQ(out, -4);
  ASSERT_TRUE(mul_div(7, 1, -2, Rounding::TowardZero, &out));
  EXPECT_EQ(out, -3);
  ASSERT_TRUE(mul_div(0, -5, 3, Rounding::Floor, &out));
  EXPECT_EQ(out, 0);
}

TEST(Flicks, MulDivUses128BitIntermediate) {
  int64_t out = 0;
  // (2^62 * 1000) / 1000 overflows 64 bits in the product only.
  ASSERT_TRUE(mul_div(int64_t{1} << 62, 1000, 1000, Rounding::Floor, &out));
  EXPECT_EQ(out, int64_t{1} << 62);
  ASSERT_TRUE(mul_div(kMax, kMax, kMax, Rounding::Floor, &out));
  EXPECT_EQ(out, kMax);
  ASSERT_TRUE(mul_div(kMin, 1, 1, Rounding::Floor, &out));
  EXPECT_EQ(out, kMin);
  ASSERT_TRUE(mul_div(kMin, -1, -1, Rounding::Floor, &out));
  EXPECT_EQ(out, kMin);
  // 4-hour source at 90 kHz ticks.
  ASSERT_TRUE(mul_div(int64_t{4} * 3600 * 90000, kFlicksPerSecond, 90000, Rounding::Nearest, &out));
  EXPECT_EQ(out, int64_t{4} * 3600 * kFlicksPerSecond);
}

TEST(Flicks, MulDivOverflowAndDivisionByZero) {
  int64_t out = 42;
  EXPECT_FALSE(mul_div(kMax, 2, 1, Rounding::Floor, &out));
  EXPECT_FALSE(mul_div(kMin, -1, 1, Rounding::Floor, &out));
  EXPECT_FALSE(mul_div(1, 1, 0, Rounding::Floor, &out));
  EXPECT_EQ(out, 42);
  EXPECT_EQ(mul_div_sat(kMax, 2, 1, Rounding::Floor), kMax);
  EXPECT_EQ(mul_div_sat(kMax, -2, 1, Rounding::Floor), kMin);
  EXPECT_EQ(mul_div_sat(5, 5, 0, Rounding::Floor), 0);
}

TEST(Flicks, InvalidRates) {
  EXPECT_FALSE(is_valid_rate({0, 1}));
  EXPECT_FALSE(is_valid_rate({30, 0}));
  EXPECT_FALSE(is_valid_rate({-30, 1}));
  EXPECT_EQ(frame_to_flicks(10, {0, 1}), 0);
  EXPECT_EQ(flicks_to_frame(10, {30, 0}), 0);
  EXPECT_EQ(snap_to_frame(12345, {0, 0}), 12345);
  EXPECT_EQ(samples_to_flicks(100, 0), 0);
}
