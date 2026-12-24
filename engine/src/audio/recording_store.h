// Voice recordings of a project (F-020): "<project>/recordings/<id>.wav", 48 kHz
// mono 16-bit. Everything needed to find a recording again after a crash is in
// the file itself: a chunk "acrc" before the sound holds the timeline position,
// the id and whether the file was closed properly. While recording, the header
// is brought up to date and flushed regularly; a file that was not closed gets
// its length from the file size.
#pragma once

#include <cstdint>
#include <filesystem>
#include <memory>
#include <set>
#include <string>
#include <vector>

#include <nlohmann/json.hpp>

#include "package/byte_io.h"
#include "persist/file_io.h"

namespace ac::audio {

inline constexpr const char* kRecordingsDir = "recordings";
inline constexpr int64_t kMinRecordingFrames = 48000 / 2;  // 0.5 s

// "r_" + hex digits: ids come from outside, they must never form another path.
bool valid_recording_id(const std::string& id);
std::filesystem::path recording_path(const std::filesystem::path& project_dir, const std::string& id);

class WavWriter {
 public:
  // Creates recordings/<new id>.wav with a valid empty header.
  static persist::IoStatus create(const std::filesystem::path& project_dir, int64_t at_fl,
                                  std::unique_ptr<WavWriter>* out);
  const std::string& id() const { return id_; }
  const std::filesystem::path& path() const { return path_; }
  int64_t frames() const { return frames_; }

  persist::IoStatus append(const int16_t* samples, size_t count);
  // Length in the header + flush to the disk.
  persist::IoStatus sync();
  // Marks the file as complete and closes it.
  persist::IoStatus finish();
  // Closes and deletes the file.
  void discard();

 private:
  WavWriter() = default;
  persist::IoStatus write_header(bool closed);

  std::unique_ptr<package::FileSink> sink_;
  std::filesystem::path path_;
  std::string id_;
  int64_t at_fl_ = 0;
  int64_t frames_ = 0;
};

struct RecordingInfo {
  std::string id;
  int64_t at_fl = 0;
  int64_t frames = 0;
  int64_t duration_fl() const;
};

// Reads the header; a file that was not closed is repaired first. False when it
// is not a recording of this app.
bool read_recording(const std::filesystem::path& project_dir, const std::string& id, RecordingInfo* out);
// Recordings of at least 0.5 s whose id is not in `skip`, oldest position first.
std::vector<RecordingInfo> list_recordings(const std::filesystem::path& project_dir, const std::set<std::string>& skip);
// "recording" of the voice.add command (model/music.h); null when missing.
nlohmann::json recording_media(const std::filesystem::path& project_dir, const std::string& id);

}  // namespace ac::audio
