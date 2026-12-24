// Replacement sounds for muted words (F-051 item 4a), made by this engine:
// no recorded samples, no licences. 48 kHz mono, peak 1.
#pragma once

#include <string>
#include <vector>

namespace ac::audio {

// "piu" (toy horn, default), "horn", "duck", "boing", "beep" (1 kHz).
const std::vector<std::string>& sound_ids();
bool is_sound(const std::string& id);
// Unknown ids give the default sound.
const std::vector<float>& sound_samples(const std::string& id);

}  // namespace ac::audio
