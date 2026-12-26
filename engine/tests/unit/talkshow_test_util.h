// A made-up live for the talkshow tests (F-063): what is said, sung and shown,
// with the words and measures the engine would get from it.
#pragma once

#include <cstdint>
#include <sstream>
#include <string>
#include <vector>

#include "core/flicks.h"
#include "talkshow/rules.h"

namespace ac::testing {

class Live {
 public:
  static constexpr int64_t S = core::kFlicksPerSecond;
  static constexpr int64_t kStep = talkshow::kLoudStepFl;

  // Speech, by default four words a second with short dips between them.
  Live& say(const std::string& text, double word_sec = 0.22, double gap_sec = 0.03) {
    std::istringstream in(text);
    for (std::string word; in >> word;) {
      const int64_t a = now();
      sound(word_sec, 40);  // -20 dB
      words.push_back({word, a, now()});
      sound(gap_sec, 76);   // -38 dB
    }
    return *this;
  }
  // Fills `sec` seconds with sentences about nothing, a short pause after each.
  // In turns: one sentence over and over is what recognisers invent.
  Live& chat(double sec, const std::string& sentence = "Mình kể tiếp chuyện hồi xưa đi làm rất vui.") {
    const int64_t end = now() + static_cast<int64_t>(sec * S);
    for (int i = 0; now() < end; ++i) say(i % 2 == 0 ? sentence : "Hồi đó ngày nào cũng mệt mà vẫn vui.").pause(0.4);
    return *this;
  }
  Live& pause(double sec) { return sound(sec, 130); }  // -65 dB
  Live& music(double sec) { return sound(sec, 44); }   // -22 dB, no words
  // Lyrics the recogniser took for speech: long notes, no silence.
  Live& sing(const std::string& text, double word_sec = 0.9) { return say(text, word_sec, 0); }
  Live& layout(double luma) {  // from here on
    luma_ = luma;
    return *this;
  }
  int64_t now() const { return static_cast<int64_t>(measures.loud.size()) * kStep; }

  talkshow::Result propose(const talkshow::Rules& rules = talkshow::default_rules()) {
    finish();
    talkshow::Input in;
    in.words = &words;
    in.measures = &measures;
    in.title_fits = title_fits;
    return talkshow::propose(in, rules);
  }
  const talkshow::Measures& finish() {
    measures.duration_fl = now();
    measures.luma.resize((bright_.size() + 499) / 500);
    for (size_t i = 0; i < measures.luma.size(); ++i) measures.luma[i] = bright_[i * 500];
    return measures;
  }

  std::vector<asr::Word> words;
  talkshow::Measures measures;
  std::function<bool(const std::string&)> title_fits;

 private:
  Live& sound(double sec, uint8_t level) {
    const auto n = static_cast<size_t>(sec * 100 + 0.5);
    measures.loud.insert(measures.loud.end(), n, level);
    bright_.insert(bright_.end(), n, static_cast<float>(luma_));
    return *this;
  }
  std::vector<float> bright_;  // per loudness step
  double luma_ = 5;
};

}  // namespace ac::testing
