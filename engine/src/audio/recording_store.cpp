#include "audio/recording_store.h"

#include <algorithm>
#include <array>
#include <cstring>
#include <fstream>
#include <random>
#include <system_error>

#include "audio/mixer.h"
#include "media/fingerprint.h"

namespace ac::audio {
namespace fs = std::filesystem;
using persist::IoStatus;

namespace {

// RIFF(12) + "fmt "(8+16) + "acrc"(8+40) + "data"(8)
constexpr size_t kInfoAt = 44;    // contents of "acrc": flags, reserved, position, id
constexpr size_t kInfoSize = 40;
constexpr size_t kIdSize = 24;
constexpr size_t kHeaderSize = kInfoAt + kInfoSize + 8;
constexpr uint32_t kClosed = 1;
constexpr int64_t kMaxFrames = (int64_t{1} << 31) / 2 - 4096;

using Header = std::array<uint8_t, kHeaderSize>;

template <class T>
void put(Header& h, size_t at, T v) {
  for (size_t i = 0; i < sizeof(T); ++i) h[at + i] = static_cast<uint8_t>(static_cast<uint64_t>(v) >> (8 * i));
}
template <class T>
T get(const Header& h, size_t at) {
  uint64_t v = 0;
  for (size_t i = 0; i < sizeof(T); ++i) v |= static_cast<uint64_t>(h[at + i]) << (8 * i);
  return static_cast<T>(v);
}
void tag(Header& h, size_t at, const char* four) { std::memcpy(h.data() + at, four, 4); }
bool is_tag(const Header& h, size_t at, const char* four) { return std::memcmp(h.data() + at, four, 4) == 0; }

Header make_header(const std::string& id, int64_t at_fl, int64_t frames, bool closed) {
  Header h{};
  const uint32_t bytes = static_cast<uint32_t>(frames * 2);
  tag(h, 0, "RIFF");
  put<uint32_t>(h, 4, static_cast<uint32_t>(kHeaderSize - 8) + bytes);
  tag(h, 8, "WAVE");
  tag(h, 12, "fmt ");
  put<uint32_t>(h, 16, 16);
  put<uint16_t>(h, 20, 1);  // PCM
  put<uint16_t>(h, 22, 1);  // mono
  put<uint32_t>(h, 24, kRate);
  put<uint32_t>(h, 28, kRate * 2);
  put<uint16_t>(h, 32, 2);
  put<uint16_t>(h, 34, 16);
  tag(h, 36, "acrc");
  put<uint32_t>(h, 40, kInfoSize);
  put<uint32_t>(h, kInfoAt, closed ? kClosed : 0);
  put<int64_t>(h, kInfoAt + 8, at_fl);
  std::memcpy(h.data() + kInfoAt + 16, id.data(), std::min(id.size(), kIdSize));
  tag(h, kInfoAt + kInfoSize, "data");
  put<uint32_t>(h, kInfoAt + kInfoSize + 4, bytes);
  return h;
}

std::string new_id() {
  static constexpr char kHex[] = "0123456789abcdef";
  std::random_device rd;
  std::string id = "r_";
  for (int k = 0; k < 2; ++k) {
    uint32_t v = rd();
    for (int i = 0; i < 8; ++i, v >>= 4) id += kHex[v & 15];
  }
  return id;
}

}  // namespace

int64_t RecordingInfo::duration_fl() const { return sample_to_fl(frames); }

bool valid_recording_id(const std::string& id) {
  return id.size() > 2 && id.size() <= kIdSize && id.rfind("r_", 0) == 0 &&
         id.find_first_not_of("0123456789abcdef", 2) == std::string::npos;
}

fs::path recording_path(const fs::path& project_dir, const std::string& id) {
  return project_dir / kRecordingsDir / (id + ".wav");
}

IoStatus WavWriter::create(const fs::path& project_dir, int64_t at_fl, std::unique_ptr<WavWriter>* out) {
  std::error_code ec;
  fs::create_directories(project_dir / kRecordingsDir, ec);
  if (ec) return {AC_ERR_IO, "io_error: cannot create the recordings folder: " + persist::error_text(ec.value())};
  std::unique_ptr<WavWriter> w(new WavWriter());
  do {
    w->id_ = new_id();
    w->path_ = recording_path(project_dir, w->id_);
  } while (fs::exists(w->path_, ec));
  w->at_fl_ = at_fl;
  IoStatus st = package::FileSink::create(w->path_, &w->sink_);
  if (st.ok()) st = w->sync();
  if (!st.ok()) {
    w->discard();
    return st;
  }
  *out = std::move(w);
  return {};
}

IoStatus WavWriter::write_header(bool closed) {
  const Header h = make_header(id_, at_fl_, frames_, closed);
  return sink_->write_at(0, h.data(), h.size());
}

IoStatus WavWriter::append(const int16_t* samples, size_t count) {
  if (!sink_) return {AC_ERR_INVALID_STATE, "bad_state: the recording is closed"};
  if (frames_ + static_cast<int64_t>(count) > kMaxFrames) return {AC_ERR_FILE_TOO_LARGE, "file_too_large: WAV limit"};
  // Little endian on every platform we build for.
  const IoStatus st = sink_->write_at(kHeaderSize + static_cast<uint64_t>(frames_) * 2, samples, count * 2);
  if (st.ok()) frames_ += static_cast<int64_t>(count);
  return st;
}

IoStatus WavWriter::sync() {
  if (!sink_) return {};
  const IoStatus st = write_header(false);
  return st.ok() ? sink_->flush() : st;
}

IoStatus WavWriter::finish() {
  if (!sink_) return {};
  IoStatus st = write_header(true);
  if (st.ok()) st = sink_->flush();
  sink_->close();
  sink_.reset();
  return st;
}

void WavWriter::discard() {
  if (sink_) sink_->close();
  sink_.reset();
  std::error_code ec;
  fs::remove(path_, ec);
}

bool read_recording(const fs::path& project_dir, const std::string& id, RecordingInfo* out) {
  if (!valid_recording_id(id)) return false;
  const fs::path path = recording_path(project_dir, id);
  std::error_code ec;
  const auto size = fs::file_size(path, ec);
  if (ec || size < kHeaderSize) return false;
  Header h{};
  {
    std::ifstream in(path, std::ios::binary);
    if (!in.read(reinterpret_cast<char*>(h.data()), static_cast<std::streamsize>(h.size()))) return false;
  }
  if (!is_tag(h, 0, "RIFF") || !is_tag(h, 36, "acrc") || !is_tag(h, kInfoAt + kInfoSize, "data")) return false;
  const int64_t in_file = std::min<int64_t>(static_cast<int64_t>(size - kHeaderSize) / 2, kMaxFrames);
  const int64_t in_header = get<uint32_t>(h, kInfoAt + kInfoSize + 4) / 2;
  const bool closed = (get<uint32_t>(h, kInfoAt) & kClosed) != 0;
  out->id = id;
  out->at_fl = std::max<int64_t>(0, get<int64_t>(h, kInfoAt + 8));
  out->frames = closed ? std::min(in_header, in_file) : in_file;
  if (closed && in_header <= in_file) return true;
  // The app went away while recording: the sound after the last header update is there.
  const Header fixed = make_header(id, out->at_fl, out->frames, true);
  std::fstream f(path, std::ios::binary | std::ios::in | std::ios::out);
  f.write(reinterpret_cast<const char*>(fixed.data()), static_cast<std::streamsize>(fixed.size()));
  f.flush();
  return static_cast<bool>(f);
}

std::vector<RecordingInfo> list_recordings(const fs::path& project_dir, const std::set<std::string>& skip) {
  std::vector<RecordingInfo> all;
  std::error_code ec;
  for (fs::directory_iterator it(project_dir / kRecordingsDir, ec), end; !ec && it != end; it.increment(ec)) {
    if (it->path().extension() != ".wav") continue;
    const std::string id = persist::to_u8(it->path().stem());
    RecordingInfo r;
    if (skip.count(id) == 0 && read_recording(project_dir, id, &r) && r.frames >= kMinRecordingFrames) all.push_back(r);
  }
  std::sort(all.begin(), all.end(), [](const RecordingInfo& a, const RecordingInfo& b) {
    return a.at_fl != b.at_fl ? a.at_fl < b.at_fl : a.id < b.id;
  });
  return all;
}

nlohmann::json recording_media(const fs::path& project_dir, const std::string& id) {
  RecordingInfo r;
  if (!read_recording(project_dir, id, &r) || r.frames < kMinRecordingFrames) return nullptr;
  const fs::path path = recording_path(project_dir, id);
  const std::string absolute = persist::to_u8(path);
  // Same fields as ac_media_probe_start gives for this file.
  nlohmann::json probe{{"locator", absolute},
                       {"fingerprint", media::media_fingerprint(path, r.duration_fl()).value},
                       {"container", "wav"},
                       {"durationFl", r.duration_fl()},
                       {"video", nullptr},
                       {"image", nullptr},
                       {"audio", {{"codec", "pcm_s16le"}, {"channels", 1}, {"sampleRate", kRate}, {"streamCount", 1}}},
                       {"warnings", nlohmann::json::array()}};
  return {{"path", std::string(kRecordingsDir) + "/" + id + ".wav"}, {"absolute", absolute}, {"probe", std::move(probe)}};
}

}  // namespace ac::audio
