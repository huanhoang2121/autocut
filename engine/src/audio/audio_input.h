// Microphone access (F-020). The device is behind an interface so that nothing
// but the app ever opens a real one: tests give their own factory, and with the
// environment variable AUTOCUT_MIC=null the engine uses miniaudio's null device
// (silence at real-time pace) and never looks at the system's microphones.
#pragma once

#include <cstdint>
#include <functional>
#include <memory>
#include <string>
#include <vector>

namespace ac::audio {

struct InputInfo {
  std::string id;  // opaque, stable for a device
  std::string name;
  bool is_default = false;
  bool bluetooth = false;
};

struct InputList {
  std::vector<InputInfo> inputs;
  std::string access = "unknown";  // "granted" | "denied" | "unknown"
};

// Lists the microphones without opening one.
InputList list_inputs();

class InputSink {
 public:
  virtual ~InputSink() = default;
  // Device thread. 48 kHz mono; now_ns = steady clock at the call, when the last
  // of these samples has just been captured.
  virtual void on_input(const float* mono, uint32_t frames, int64_t now_ns) = 0;
  // The device stopped by itself (unplugged, taken away by the system).
  virtual void on_input_lost() = 0;
};

// An open microphone; destroying it closes the device and waits for the last
// call of the sink.
class AudioInput {
 public:
  virtual ~AudioInput() = default;
};

// Opens and starts a device ("" = the system's choice). On failure returns null
// and sets *reason to "mic_denied", "mic_busy" or "no_mic", *detail to a log text.
using InputFactory = std::function<std::unique_ptr<AudioInput>(const std::string& device_id, InputSink* sink,
                                                               std::string* reason, std::string* detail)>;
std::unique_ptr<AudioInput> open_input(const std::string& device_id, InputSink* sink, std::string* reason,
                                       std::string* detail);
// Tests: used by open_input from now on; an empty function restores the default.
void set_input_factory(InputFactory factory);

int64_t steady_now_ns();

}  // namespace ac::audio
