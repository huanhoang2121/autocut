#include "audio/sounds.h"

#include <algorithm>
#include <cmath>
#include <functional>
#include <map>

namespace ac::audio {
namespace {

constexpr double kPi = 3.14159265358979323846;
constexpr double kRateHz = 48000.0;

// pitch(t) in Hz, tone(phase, t) = wave, loud(t) = envelope; t in 0..1 of the sound.
std::vector<float> make(double seconds, const std::function<double(double)>& pitch,
                        const std::function<double(double, double)>& tone, const std::function<double(double)>& loud) {
  const int n = static_cast<int>(seconds * kRateHz);
  std::vector<float> out(static_cast<size_t>(n));
  double phase = 0, peak = 1e-9;
  for (int i = 0; i < n; ++i) {
    const double t = static_cast<double>(i) / n;
    phase += 2 * kPi * pitch(t) / kRateHz;
    const double s = i / kRateHz, left = (n - i) / kRateHz;
    const double edge = std::min({1.0, s / 0.004, left / 0.012});
    const double v = tone(phase, t) * loud(t) * edge;
    out[static_cast<size_t>(i)] = static_cast<float>(v);
    peak = std::max(peak, std::fabs(v));
  }
  for (float& v : out) v = static_cast<float>(v / peak);
  return out;
}

// First `n` harmonics, each `fall` times as loud as the one before.
double harmonics(double p, int n, double fall) {
  double v = 0, a = 1;
  for (int k = 1; k <= n; ++k, a *= fall) v += a * std::sin(k * p);
  return v;
}

const std::map<std::string, std::vector<float>>& bank() {
  static const std::map<std::string, std::vector<float>> b = [] {
    std::map<std::string, std::vector<float>> m;
    // "pi-u": jumps up, then slides down like a toy horn running out of air.
    m["piu"] = make(
        0.24, [](double t) { return t < 0.12 ? 1250 + 3500 * t : 1670 * std::pow(0.36, (t - 0.12) / 0.88); },
        [](double p, double) { return harmonics(p, 6, 0.55); }, [](double t) { return 1.0 - 0.55 * t; });
    m["horn"] = make(
        0.28, [](double t) { return 392 * (1 + 0.012 * std::sin(2 * kPi * 7 * t)); },
        [](double p, double) { return harmonics(p, 10, 0.8) + 0.6 * harmonics(p * 1.26, 8, 0.75); },
        [](double) { return 1.0; });
    m["duck"] = make(
        0.22, [](double t) { return 330 - 130 * t; },
        [](double p, double t) { return harmonics(p, 14, 0.9) * (0.6 + 0.4 * std::sin(2 * kPi * 9 * t)); },
        [](double t) { return std::sin(kPi * std::min(1.0, 0.15 + t)); });
    m["boing"] = make(
        0.30, [](double t) { return 180 + 260 * t + 70 * std::sin(2 * kPi * 5 * t); },
        [](double p, double) { return harmonics(p, 4, 0.45); }, [](double t) { return std::exp(-2.2 * t); });
    m["beep"] = make(
        2.0, [](double) { return 1000.0; }, [](double p, double) { return std::sin(p); }, [](double) { return 1.0; });
    return m;
  }();
  return b;
}

}  // namespace

const std::vector<std::string>& sound_ids() {
  static const std::vector<std::string> v{"piu", "horn", "duck", "boing", "beep"};
  return v;
}

bool is_sound(const std::string& id) { return bank().count(id) > 0; }

const std::vector<float>& sound_samples(const std::string& id) {
  const auto it = bank().find(id);
  return it == bank().end() ? bank().at("piu") : it->second;
}

}  // namespace ac::audio
