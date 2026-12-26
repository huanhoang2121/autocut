// Multi-level waveform (ADR-008 part 1): mono peak pyramid of a media's first
// audio stream at 48 kHz. Level 0 = 64 samples/bucket (peak + rms), level k =
// 4^k * 64 samples (peak = max of 4 children). Generated per tile of 8192
// level-0 buckets (~10.9 s); a tile is marked valid in waveform.acwf only after
// its data is written, so a cancelled/partial generation is still usable.
// Shared by every handle opened on the same media fingerprint.
#pragma once

#include <atomic>
#include <cstdint>
#include <cstdio>
#include <filesystem>
#include <functional>
#include <map>
#include <memory>
#include <mutex>
#include <string>
#include <vector>

#include "autocut_engine.h"
#include "core/cancel.h"
#include "media/partial_file.h"

namespace ac::media {

inline constexpr int32_t kWaveSampleRate = 48000;
inline constexpr int32_t kWaveBaseSamples = 64;
inline constexpr int32_t kWaveLevels = 8;
inline constexpr int64_t kWaveTileBuckets = 8192;

int64_t wave_bucket_count(int64_t bucket_count0, int32_t level) noexcept;
int64_t wave_samples_for(int64_t duration_fl) noexcept;  // ceil(duration * 48000)

class WaveformData {
 public:
  // key: of the registry and the cache folder, the fingerprint when empty.
  // parts: what is there of a partial file; the rest stays silent.
  WaveformData(std::string fingerprint, std::string locator, int64_t duration_fl, std::string key = {},
               std::vector<TimeRange> parts = {});
  ~WaveformData();
  WaveformData(const WaveformData&) = delete;
  WaveformData& operator=(const WaveformData&) = delete;

  const std::string& fingerprint() const noexcept { return fingerprint_; }
  const std::string& key() const noexcept { return key_; }
  const std::vector<TimeRange>& parts() const noexcept { return parts_; }
  const std::string& locator() const noexcept { return locator_; }
  int64_t duration_fl() const noexcept { return duration_fl_; }
  int64_t bucket_count0() const noexcept { return count0_; }
  int64_t tile_count() const noexcept { return tile_count_; }

  // Loads `file` if it matches (same layout and duration) else creates it.
  // An empty path or an unwritable cache keeps the data in memory only.
  void attach_file(const std::filesystem::path& file);

  ac_result read(int32_t level, int64_t first, int32_t count, uint16_t* peaks, uint8_t* ready) const;
  double ready_fraction() const;
  bool complete() const;
  bool tile_done(int64_t tile) const;

  // Commits one level-0 tile (peaks/rms of its buckets, possibly shorter for
  // the last tile): updates every level, persists, marks the tile valid.
  void commit_tile(int64_t tile, const std::vector<uint16_t>& peak, const std::vector<uint16_t>& rms);
  // Marks tiles [first, tile_count) done with silence (audio ended early).
  void finish_from(int64_t first_tile);

  // Viewport priority (source flicks) -> tiles generated first.
  void prioritize(int64_t start_fl, int64_t end_fl);
  // Next tile to generate: first undone tile of the priority range, else the
  // first undone tile at or after `cursor` (wrapping). -1 when complete.
  int64_t next_tile(int64_t cursor) const;

  // Generation bookkeeping (engine side).
  std::atomic<int32_t> handles{0};
  std::atomic<bool> generating{false};

 private:
  void recompute_levels(int64_t b0, int64_t b1);  // level-0 bucket range [b0, b1)
  void persist_tile(int64_t tile);

  const std::string fingerprint_;
  const std::string locator_;
  const int64_t duration_fl_;
  const std::string key_;
  const std::vector<TimeRange> parts_;
  const int64_t count0_;
  const int64_t tile_count_;

  mutable std::mutex mutex_;
  std::vector<std::vector<uint16_t>> peaks_;  // per level
  std::vector<uint16_t> rms0_;
  std::vector<uint8_t> done_;
  int64_t done_count_ = 0;
  int64_t prio_first_ = -1;
  int64_t prio_last_ = -1;
  std::FILE* file_ = nullptr;
  int64_t data_offset_ = 0;
};

// Engine-wide map key -> live WaveformData (weak).
class WaveformRegistry {
 public:
  std::shared_ptr<WaveformData> find_or_create(const std::string& key,
                                               const std::function<std::shared_ptr<WaveformData>()>& make);

 private:
  std::mutex mutex_;
  std::map<std::string, std::weak_ptr<WaveformData>> map_;
};

struct WaveformSource {
  ac_result code = AC_OK;
  std::string message;
  std::string fingerprint;
  std::string key;               // cache_key()
  std::vector<TimeRange> parts;  // partial files only
  int64_t duration_fl = 0;
};

// Opens the media header: checks there is an audio stream and computes the
// fingerprint (same as probe). Without FFmpeg: AC_ERR_NOT_IMPLEMENTED.
WaveformSource identify_waveform_source(const std::string& locator);

// Generates missing tiles until complete, cancelled or `keep_going()` is false.
// `on_tiles` receives batches of committed level-0 tile indices (throttled).
ac_result generate_waveform(WaveformData& data, const ac::core::CancelToken& cancel,
                            const std::function<bool()>& keep_going,
                            const std::function<void(const std::vector<int64_t>&)>& on_tiles,
                            std::string* message);

}  // namespace ac::media
