// Microphone of Windows, opened directly: without the voice processing that
// delays the sound, and with the time the system gives every packet (F-020:
// at most 40 ms between the recording and what was heard).
#pragma once

#include <memory>
#include <string>

#include "audio/audio_input.h"

namespace ac::audio {

// `device` = endpoint id, empty = the system's choice. Fails like open_input.
std::unique_ptr<AudioInput> open_wasapi_input(const std::wstring& device, InputSink* sink, std::string* reason,
                                              std::string* detail);

}  // namespace ac::audio
