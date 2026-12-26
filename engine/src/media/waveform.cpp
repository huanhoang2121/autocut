#include "media/waveform.h"

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstring>

#include "core/flicks.h"
#include "media/fingerprint.h"

#if defined(AC_HAVE_FFMPEG)
#include "media/ffmpeg_util.h"
extern "C" {
#include <libswresample/swresample.h>
}
#endif

namespace ac::media {

namespace fs = std::filesystem;

namespace {

constexpr uint32_t kMagic = 0x46574341;  // "ACWF"
constexpr uint32_t kVersion = 1;
constexpr int64_t kHeaderBytes = 64;
constexpr int64_t kFlicksPerSample = ac::core::kFlicksPerSecond / kWaveSampleRate;  // 14700, exact
constexpr int64_t kTileSamples = kWaveTileBuckets * kWaveBaseSamples;
static_assert(ac::core::kFlicksPerSecond % kWaveSampleRate == 0, "48 kHz must divide flicks");

void put_le(uint8_t* p, uint64_t v, int n) {
  for (int i = 0; i < n; ++i) p[i] = static_cast<uint8_t>(v >> (8 * i));
}
uint64_t get_le(const uint8_t* p, int n) {
  uint64_t v = 0;
  for (int i = n - 1; i >= 0; --i) v = (v << 8) | p[i];
  return v;
}

std::FILE* open_file(const fs::path& p, const char* mode) {
#if defined(_WIN32)
  std::wstring m(mode, mode + std::strlen(mode));
  return _wfopen(p.c_str(), m.c_str());
#else
  return std::fopen(p.c_str(), mode);
#endif
}

bool seek_file(std::FILE* f, int64_t off) {
#if defined(_WIN32)
  return _fseeki64(f, off, SEEK_SET) == 0;
#else
  return fseeko(f, static_cast<off_t>(off), SEEK_SET) == 0;
#endif
}

}  // namespace

int64_t wave_bucket_count(int64_t c0, int32_t level) noexcept {
  if (c0 <= 0 || level < 0) return 0;
  const int64_t span = int64_t{1} << (2 * level);
  return (c0 + span - 1) / span;
}

int64_t wave_samples_for(int64_t duration_fl) noexcept {
  return duration_fl <= 0 ? 0 : (duration_fl + kFlicksPerSample - 1) / kFlicksPerSample;
}

WaveformData::WaveformData(std::string fingerprint, std::string locator, int64_t duration_fl, std::string key,
                           std::vector<TimeRange> parts)
    : fingerprint_(std::move(fingerprint)),
      locator_(std::move(locator)),
      duration_fl_(duration_fl),
      key_(key.empty() ? fingerprint_ : std::move(key)),
      parts_(std::move(parts)),
      count0_((wave_samples_for(duration_fl) + kWaveBaseSamples - 1) / kWaveBaseSamples),
      tile_count_((count0_ + kWaveTileBuckets - 1) / kWaveTileBuckets) {
  peaks_.resize(kWaveLevels);
  for (int32_t k = 0; k < kWaveLevels; ++k) peaks_[k].assign(static_cast<size_t>(wave_bucket_count(count0_, k)), 0);
  rms0_.assign(static_cast<size_t>(count0_), 0);
  done_.assign(static_cast<size_t>(tile_count_), 0);
}

WaveformData::~WaveformData() {
  if (file_ != nullptr) std::fclose(file_);
}

void WaveformData::attach_file(const fs::path& file) {
  if (file.empty() || count0_ == 0) return;
  std::lock_guard<std::mutex> lock(mutex_);
  data_offset_ = (kHeaderBytes + tile_count_ + 7) / 8 * 8;
  const int64_t expected = data_offset_ + count0_ * 4;
  std::error_code ec;
  const auto size = fs::file_size(file, ec);
  if (!ec && static_cast<int64_t>(size) == expected) {
    if (std::FILE* f = open_file(file, "r+b")) {
      uint8_t h[kHeaderBytes];
      const bool header_ok =
          std::fread(h, 1, sizeof(h), f) == sizeof(h) && get_le(h, 4) == kMagic && get_le(h + 4, 4) == kVersion &&
          get_le(h + 8, 4) == static_cast<uint64_t>(kWaveSampleRate) && get_le(h + 12, 4) == kWaveBaseSamples &&
          get_le(h + 16, 4) == kWaveLevels && get_le(h + 20, 4) == kWaveTileBuckets &&
          static_cast<int64_t>(get_le(h + 24, 8)) == count0_ && static_cast<int64_t>(get_le(h + 32, 8)) == duration_fl_;
      std::vector<uint8_t> done(static_cast<size_t>(tile_count_));
      std::vector<uint8_t> raw(static_cast<size_t>(count0_) * 4);
      if (header_ok && std::fread(done.data(), 1, done.size(), f) == done.size() && seek_file(f, data_offset_) &&
          std::fread(raw.data(), 1, raw.size(), f) == raw.size()) {
        for (int64_t b = 0; b < count0_; ++b) {
          peaks_[0][b] = static_cast<uint16_t>(get_le(raw.data() + b * 2, 2));
          rms0_[b] = static_cast<uint16_t>(get_le(raw.data() + (count0_ + b) * 2, 2));
        }
        done_count_ = 0;
        for (int64_t t = 0; t < tile_count_; ++t) {
          done_[t] = done[t] != 0 ? 1 : 0;
          done_count_ += done_[t];
        }
        recompute_levels(0, count0_);
        file_ = f;
        return;
      }
      std::fclose(f);
    }
  }
  // (Re)create: header + zeroed tile table and data.
  std::FILE* f = open_file(file, "wb");
  if (f == nullptr) return;
  uint8_t h[kHeaderBytes] = {0};
  put_le(h, kMagic, 4);
  put_le(h + 4, kVersion, 4);
  put_le(h + 8, kWaveSampleRate, 4);
  put_le(h + 12, kWaveBaseSamples, 4);
  put_le(h + 16, kWaveLevels, 4);
  put_le(h + 20, kWaveTileBuckets, 4);
  put_le(h + 24, static_cast<uint64_t>(count0_), 8);
  put_le(h + 32, static_cast<uint64_t>(duration_fl_), 8);
  put_le(h + 40, static_cast<uint64_t>(tile_count_), 8);
  const bool ok = std::fwrite(h, 1, sizeof(h), f) == sizeof(h);
  std::fclose(f);
  if (!ok) return;
  fs::resize_file(file, static_cast<uintmax_t>(expected), ec);
  if (ec) return;
  file_ = open_file(file, "r+b");
  // Tiles already generated in memory (none in practice) are rewritten lazily.
}

void WaveformData::recompute_levels(int64_t b0, int64_t b1) {
  int64_t lo = b0;
  int64_t hi = b1;
  for (int32_t k = 1; k < kWaveLevels; ++k) {
    const auto& below = peaks_[k - 1];
    auto& level = peaks_[k];
    lo /= 4;
    hi = (hi + 3) / 4;
    hi = std::min<int64_t>(hi, static_cast<int64_t>(level.size()));
    for (int64_t b = lo; b < hi; ++b) {
      uint16_t m = 0;
      const int64_t c1 = std::min<int64_t>(b * 4 + 4, static_cast<int64_t>(below.size()));
      for (int64_t c = b * 4; c < c1; ++c) m = std::max(m, below[c]);
      level[b] = m;
    }
  }
}

bool WaveformData::tile_done(int64_t tile) const {
  std::lock_guard<std::mutex> lock(mutex_);
  return tile >= 0 && tile < tile_count_ && done_[tile] != 0;
}

bool WaveformData::complete() const {
  std::lock_guard<std::mutex> lock(mutex_);
  return done_count_ == tile_count_;
}

double WaveformData::ready_fraction() const {
  std::lock_guard<std::mutex> lock(mutex_);
  return tile_count_ == 0 ? 1.0 : static_cast<double>(done_count_) / static_cast<double>(tile_count_);
}

ac_result WaveformData::read(int32_t level, int64_t first, int32_t count, uint16_t* peaks, uint8_t* ready) const {
  if (level < 0 || level >= kWaveLevels || first < 0 || count < 0 || (count > 0 && peaks == nullptr)) {
    return AC_ERR_INVALID_ARGUMENT;
  }
  const int64_t n = wave_bucket_count(count0_, level);
  if (first + count > n) return AC_ERR_INVALID_ARGUMENT;
  const int64_t span = int64_t{1} << (2 * level);
  std::lock_guard<std::mutex> lock(mutex_);
  for (int32_t i = 0; i < count; ++i) {
    const int64_t b = first + i;
    const int64_t lo0 = b * span;
    const int64_t hi0 = std::min(count0_, lo0 + span);
    bool ok = true;
    for (int64_t t = lo0 / kWaveTileBuckets; t <= (hi0 - 1) / kWaveTileBuckets; ++t) ok = ok && done_[t] != 0;
    peaks[i] = ok ? peaks_[level][b] : 0;
    if (ready != nullptr) ready[i] = ok ? 1 : 0;
  }
  return AC_OK;
}

void WaveformData::commit_tile(int64_t tile, const std::vector<uint16_t>& peak, const std::vector<uint16_t>& rms) {
  if (tile < 0 || tile >= tile_count_) return;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    const int64_t b0 = tile * kWaveTileBuckets;
    const int64_t b1 = std::min(count0_, b0 + kWaveTileBuckets);
    for (int64_t b = b0; b < b1; ++b) {
      const size_t i = static_cast<size_t>(b - b0);
      peaks_[0][b] = i < peak.size() ? peak[i] : 0;
      rms0_[b] = i < rms.size() ? rms[i] : 0;
    }
    recompute_levels(b0, b1);
    if (done_[tile] == 0) {
      done_[tile] = 1;
      ++done_count_;
    }
  }
  persist_tile(tile);
}

void WaveformData::finish_from(int64_t first_tile) {
  std::vector<int64_t> newly;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    for (int64_t t = std::max<int64_t>(0, first_tile); t < tile_count_; ++t) {
      if (done_[t] == 0) {
        done_[t] = 1;
        ++done_count_;
        newly.push_back(t);
      }
    }
  }
  for (const int64_t t : newly) persist_tile(t);
}

void WaveformData::persist_tile(int64_t tile) {
  // Only the generator thread writes; readers use the in-memory copy.
  std::vector<uint8_t> peak_bytes, rms_bytes;
  int64_t b0 = 0;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    if (file_ == nullptr) return;
    b0 = tile * kWaveTileBuckets;
    const int64_t b1 = std::min(count0_, b0 + kWaveTileBuckets);
    peak_bytes.resize(static_cast<size_t>(b1 - b0) * 2);
    rms_bytes.resize(peak_bytes.size());
    for (int64_t b = b0; b < b1; ++b) {
      put_le(peak_bytes.data() + (b - b0) * 2, peaks_[0][b], 2);
      put_le(rms_bytes.data() + (b - b0) * 2, rms0_[b], 2);
    }
  }
  std::FILE* f = file_;
  // Data first, then the tile flag: a crash in between leaves the tile invalid.
  const uint8_t one = 1;
  if (!seek_file(f, data_offset_ + b0 * 2) || std::fwrite(peak_bytes.data(), 1, peak_bytes.size(), f) != peak_bytes.size() ||
      !seek_file(f, data_offset_ + (count0_ + b0) * 2) ||
      std::fwrite(rms_bytes.data(), 1, rms_bytes.size(), f) != rms_bytes.size() || std::fflush(f) != 0 ||
      !seek_file(f, kHeaderBytes + tile) || std::fwrite(&one, 1, 1, f) != 1 || std::fflush(f) != 0) {
    std::lock_guard<std::mutex> lock(mutex_);
    std::fclose(file_);
    file_ = nullptr;  // disk full / removed: continue in memory
  }
}

void WaveformData::prioritize(int64_t start_fl, int64_t end_fl) {
  std::lock_guard<std::mutex> lock(mutex_);
  if (end_fl <= start_fl || tile_count_ == 0) {
    prio_first_ = prio_last_ = -1;
    return;
  }
  const auto tile_of = [&](int64_t fl) {
    const int64_t t = std::max<int64_t>(0, fl) / kFlicksPerSample / kTileSamples;
    return std::min(t, tile_count_ - 1);
  };
  prio_first_ = tile_of(start_fl);
  prio_last_ = tile_of(end_fl - 1);
}

int64_t WaveformData::next_tile(int64_t cursor) const {
  std::lock_guard<std::mutex> lock(mutex_);
  if (done_count_ == tile_count_) return -1;
  if (prio_first_ >= 0) {
    for (int64_t t = prio_first_; t <= prio_last_; ++t) {
      if (done_[t] == 0) return t;
    }
  }
  cursor = std::clamp<int64_t>(cursor, 0, tile_count_);
  for (int64_t t = cursor; t < tile_count_; ++t) {
    if (done_[t] == 0) return t;
  }
  for (int64_t t = 0; t < cursor; ++t) {
    if (done_[t] == 0) return t;
  }
  return -1;
}

std::shared_ptr<WaveformData> WaveformRegistry::find_or_create(
    const std::string& key, const std::function<std::shared_ptr<WaveformData>()>& make) {
  std::lock_guard<std::mutex> lock(mutex_);
  auto it = map_.find(key);
  if (it != map_.end()) {
    if (auto live = it->second.lock()) return live;
  }
  std::shared_ptr<WaveformData> d = make();
  if (d) map_[key] = d;
  for (auto i = map_.begin(); i != map_.end();) i = i->second.expired() ? map_.erase(i) : std::next(i);
  return d;
}

#if defined(AC_HAVE_FFMPEG)

namespace {

struct SwrFree {
  void operator()(SwrContext* s) const noexcept { swr_free(&s); }
};

int find_audio_stream(AVFormatContext* fmt) {
  const int i = av_find_best_stream(fmt, AVMEDIA_TYPE_AUDIO, -1, -1, nullptr, 0);
  if (i < 0) return -1;
  return avcodec_find_decoder(fmt->streams[i]->codecpar->codec_id) != nullptr ? i : -1;
}

// Accumulates mono samples of one level-0 tile into buckets.
class TileAccumulator {
 public:
  void start(int64_t tile, int64_t total_samples) {
    tile_ = tile;
    first_ = tile * kTileSamples;
    end_ = std::min(first_ + kTileSamples, total_samples);
    const size_t n = static_cast<size_t>((end_ - first_ + kWaveBaseSamples - 1) / kWaveBaseSamples);
    peak_.assign(n, 0.0f);
    sumsq_.assign(n, 0.0);
    count_.assign(n, 0);
  }
  int64_t tile() const { return tile_; }
  int64_t first() const { return first_; }
  int64_t end() const { return end_; }
  // s must be in [first_, end_).
  void add(int64_t s, float x) {
    const size_t b = static_cast<size_t>((s - first_) >> 6);
    const float a = std::fabs(x);
    if (a > peak_[b]) peak_[b] = a;
    sumsq_[b] += static_cast<double>(x) * x;
    ++count_[b];
  }
  void finish(std::vector<uint16_t>* peak, std::vector<uint16_t>* rms) const {
    peak->resize(peak_.size());
    rms->resize(peak_.size());
    for (size_t b = 0; b < peak_.size(); ++b) {
      (*peak)[b] = static_cast<uint16_t>(std::lround(std::min(1.0f, peak_[b]) * 65535.0f));
      const double r = count_[b] > 0 ? std::sqrt(sumsq_[b] / count_[b]) : 0.0;
      (*rms)[b] = static_cast<uint16_t>(std::lround(std::min(1.0, r) * 65535.0));
    }
  }

 private:
  int64_t tile_ = -1;
  int64_t first_ = 0;
  int64_t end_ = 0;
  std::vector<float> peak_;
  std::vector<double> sumsq_;
  std::vector<int32_t> count_;
};

}  // namespace

WaveformSource identify_waveform_source(const std::string& locator) {
  WaveformSource r;
  const fs::path file = fs::u8path(locator);
  std::error_code ec;
  if (!fs::is_regular_file(file, ec)) {
    r.code = AC_ERR_NOT_FOUND;
    r.message = "file not found: " + locator;
    return r;
  }
  FormatPtr fmt;
  int err = open_input(locator, nullptr, &fmt);
  if (err >= 0) err = avformat_find_stream_info(fmt.get(), nullptr);
  if (err < 0) {
    r.code = err == AVERROR(ENOENT) ? AC_ERR_NOT_FOUND : AC_ERR_CORRUPT_FILE;
    r.message = "cannot open media: " + av_error_text(err);
    return r;
  }
  if (find_audio_stream(fmt.get()) < 0) {
    r.code = AC_ERR_UNSUPPORTED_FORMAT;
    r.message = "no_audio_stream: media has no decodable audio";
    return r;
  }
  r.duration_fl = media_duration_fl(fmt.get());
  if (r.duration_fl <= 0) {
    r.code = AC_ERR_CORRUPT_FILE;
    r.message = "media has no duration";
    return r;
  }
  const FingerprintResult fp = media_fingerprint(file, r.duration_fl);
  if (fp.code != AC_OK) {
    r.code = fp.code;
    r.message = fp.message;
    return r;
  }
  r.fingerprint = r.key = fp.value;
  bool partial = false;
  PartialInfo info;
  if (is_partial_file(file) && read_partial_info(file, &partial, &info).ok() && partial) {
    r.key = cache_key(file, fp.value);
    r.parts = info.ranges;
  }
  return r;
}

ac_result generate_waveform(WaveformData& data, const ac::core::CancelToken& cancel,
                            const std::function<bool()>& keep_going,
                            const std::function<void(const std::vector<int64_t>&)>& on_tiles, std::string* message) {
  const auto set_msg = [&](std::string m) {
    if (message != nullptr) *message = std::move(m);
  };
  if (data.complete()) return AC_OK;
  FormatPtr fmt;
  int err = open_input(data.locator(), &cancel, &fmt);
  if (err >= 0) err = avformat_find_stream_info(fmt.get(), nullptr);
  if (err < 0) {
    set_msg("cannot open media: " + av_error_text(err));
    return cancel.cancelled() ? AC_ERR_CANCELLED : AC_ERR_CORRUPT_FILE;
  }
  const int ai = find_audio_stream(fmt.get());
  if (ai < 0) {
    set_msg("no audio stream");
    return AC_ERR_UNSUPPORTED_FORMAT;
  }
  for (unsigned i = 0; i < fmt->nb_streams; ++i) {
    fmt->streams[i]->discard = static_cast<int>(i) == ai ? AVDISCARD_DEFAULT : AVDISCARD_ALL;
  }
  AVStream* st = fmt->streams[ai];
  const AVCodec* dec = avcodec_find_decoder(st->codecpar->codec_id);
  CodecPtr codec(avcodec_alloc_context3(dec));
  if (!codec || avcodec_parameters_to_context(codec.get(), st->codecpar) < 0) return AC_ERR_NO_MEMORY;
  codec->pkt_timebase = st->time_base;
  if ((err = avcodec_open2(codec.get(), dec, nullptr)) < 0) {
    set_msg("cannot open audio decoder: " + av_error_text(err));
    return AC_ERR_DECODER;
  }
  const int channels = std::max(1, codec->ch_layout.nb_channels);
  std::unique_ptr<SwrContext, SwrFree> swr;
  const auto reset_swr = [&]() -> bool {
    SwrContext* s = nullptr;
    if (swr_alloc_set_opts2(&s, &codec->ch_layout, AV_SAMPLE_FMT_FLT, kWaveSampleRate, &codec->ch_layout,
                            codec->sample_fmt, codec->sample_rate, 0, nullptr) < 0) {
      return false;
    }
    swr.reset(s);
    return swr_init(s) >= 0;
  };
  if (!reset_swr()) {
    set_msg("cannot create resampler");
    return AC_ERR_DECODER;
  }

  const int64_t start = st->start_time != AV_NOPTS_VALUE ? st->start_time : 0;
  const int64_t total = data.bucket_count0() * kWaveBaseSamples;
  const AVRational sample_tb{1, kWaveSampleRate};
  PacketPtr pkt(av_packet_alloc());
  FramePtr frame(av_frame_alloc());
  if (!pkt || !frame) return AC_ERR_NO_MEMORY;
  std::vector<float> buf;
  TileAccumulator acc;
  std::vector<uint16_t> peak, rms;
  std::vector<int64_t> pending;
  auto last_flush = std::chrono::steady_clock::now();
  const auto flush = [&](bool force) {
    const auto now = std::chrono::steady_clock::now();
    if (pending.empty() || (!force && now - last_flush < std::chrono::milliseconds(100))) return;
    on_tiles(pending);
    pending.clear();
    last_flush = now;
  };
  const auto commit = [&]() {
    acc.finish(&peak, &rms);
    data.commit_tile(acc.tile(), peak, rms);
    pending.push_back(acc.tile());
    flush(false);
  };

  int64_t cursor = 0;
  if (!data.parts().empty()) {
    // A partial file: every tile on its own, only from what is there.
    const auto read_part = [&](int64_t from, int64_t to, int64_t lead) {
      seek_input(fmt.get(), ai, start + av_rescale_q(from - lead, sample_tb, st->time_base));
      avcodec_flush_buffers(codec.get());
      if (!reset_swr()) return;
      int64_t pos = -1;
      const auto take = [&](const AVFrame* f) {
        const int cap = swr_get_out_samples(swr.get(), f != nullptr ? f->nb_samples : 0);
        if (cap <= 0) return;
        buf.resize(static_cast<size_t>(cap) * channels);
        uint8_t* out = reinterpret_cast<uint8_t*>(buf.data());
        const int n = swr_convert(swr.get(), &out, cap, f != nullptr ? const_cast<const uint8_t**>(f->extended_data) : nullptr,
                                  f != nullptr ? f->nb_samples : 0);
        if (pos < 0 && f != nullptr)
          pos = f->pts != AV_NOPTS_VALUE ? std::max<int64_t>(0, av_rescale_q(f->pts - start, st->time_base, sample_tb)) : 0;
        for (int i = 0; i < n; ++i, ++pos) {
          if (pos < from || pos >= to) continue;
          float m = 0.0f;
          for (int c = 0; c < channels; ++c) m += buf[static_cast<size_t>(i) * channels + c];
          acc.add(pos, m / static_cast<float>(channels));
        }
      };
      while (pos < to && !cancel.cancelled()) {
        const int got = read_packet(fmt.get(), pkt.get());
        avcodec_send_packet(codec.get(), got < 0 ? nullptr : pkt.get());
        if (got >= 0) av_packet_unref(pkt.get());
        while (avcodec_receive_frame(codec.get(), frame.get()) >= 0) {
          take(frame.get());
          av_frame_unref(frame.get());
        }
        if (got >= 0) continue;
        if (pos >= 0) take(nullptr);  // the rest in the resampler
        break;
      }
    };
    while (!cancel.cancelled() && keep_going()) {
      const int64_t tile = data.next_tile(cursor);
      if (tile < 0) break;
      acc.start(tile, total);
      for (const TimeRange& p : data.parts()) {
        const int64_t p0 = p.start_fl / kFlicksPerSample;
        const int64_t a = std::max(acc.first(), p0), b = std::min(acc.end(), p.end_fl / kFlicksPerSample);
        // The run-up of the decoder is there, too: see media/partial_plan.cpp.
        if (a < b) read_part(a, b, std::min<int64_t>(a, kWaveSampleRate / 10));
      }
      if (cancel.cancelled()) break;
      commit();
      cursor = tile + 1;
    }
    flush(true);
    return cancel.cancelled() ? AC_ERR_CANCELLED : AC_OK;
  }
  for (;;) {
    if (cancel.cancelled()) {
      flush(true);
      return AC_ERR_CANCELLED;
    }
    if (!keep_going()) break;
    const int64_t tile = data.next_tile(cursor);
    if (tile < 0) break;

    // Position the demuxer at the tile start.
    const int64_t ts = start + av_rescale_q(tile * kTileSamples, sample_tb, st->time_base);
    if (seek_input(fmt.get(), ai, ts) < 0 && tile != 0) {
      // Unseekable input: decode from where we are (sequential order still completes).
    }
    avcodec_flush_buffers(codec.get());
    if (!reset_swr()) return AC_ERR_DECODER;
    acc.start(tile, total);
    int64_t pos = -1;      // absolute index of the next output sample
    bool reselect = false;  // leave the decode loop to seek elsewhere
    bool eof = false;

    // Feeds converted samples; returns false when the decode loop must stop.
    const auto feed = [&](int n) -> bool {
      for (int i = 0; i < n; ++i) {
        const int64_t s = pos + i;
        if (s < acc.first()) continue;  // before the tile (seek landed earlier)
        if (s >= acc.end()) {
          commit();
          cursor = acc.tile() + 1;
          const int64_t next = data.next_tile(cursor);
          if (next != acc.tile() + 1 || cancel.cancelled() || !keep_going()) {
            reselect = true;
            return false;
          }
          acc.start(next, total);
          if (s >= acc.end()) continue;
        }
        float m = 0.0f;
        const float* frame_samples = buf.data() + static_cast<size_t>(i) * channels;
        for (int c = 0; c < channels; ++c) m += frame_samples[c];
        acc.add(s, m / static_cast<float>(channels));
      }
      pos += n;
      return true;
    };
    const auto convert = [&](const AVFrame* f) -> bool {
      const int in = f != nullptr ? f->nb_samples : 0;
      const int cap = swr_get_out_samples(swr.get(), in);
      if (cap <= 0) return true;
      buf.resize(static_cast<size_t>(cap) * channels);
      uint8_t* out = reinterpret_cast<uint8_t*>(buf.data());
      const int n = swr_convert(swr.get(), &out, cap, f != nullptr ? const_cast<const uint8_t**>(f->extended_data) : nullptr, in);
      if (n <= 0) return true;
      if (pos < 0) {
        const int64_t pts = f != nullptr && f->pts != AV_NOPTS_VALUE ? f->pts : start;
        pos = std::max<int64_t>(0, av_rescale_q(pts - start, st->time_base, sample_tb));
      }
      return feed(n);
    };

    while (!reselect && !eof) {
      if (cancel.cancelled()) {
        flush(true);
        return AC_ERR_CANCELLED;
      }
      err = read_packet(fmt.get(), pkt.get());
      if (err == AVERROR_EOF) {
        avcodec_send_packet(codec.get(), nullptr);
        eof = true;
      } else if (err < 0) {
        set_msg("read failed: " + av_error_text(err));
        flush(true);
        return cancel.cancelled() ? AC_ERR_CANCELLED : AC_ERR_CORRUPT_FILE;
      } else {
        const int r = pkt->stream_index == ai ? avcodec_send_packet(codec.get(), pkt.get()) : 0;
        av_packet_unref(pkt.get());
        if (r < 0 && r != AVERROR_INVALIDDATA) continue;
      }
      while (!reselect) {
        const int r = avcodec_receive_frame(codec.get(), frame.get());
        if (r < 0) break;  // EAGAIN / EOF / skip a damaged frame
        const bool go = convert(frame.get());
        av_frame_unref(frame.get());
        if (!go) break;
      }
    }
    if (eof && !reselect) {
      if (pos >= 0) convert(nullptr);  // drain the resampler
      if (!reselect) {
        // The audio ends here: this tile and every later one hold what was decoded / silence.
        commit();
        data.finish_from(acc.tile() + 1);
        for (int64_t t = acc.tile() + 1; t < data.tile_count(); ++t) pending.push_back(t);
        cursor = 0;
      }
    }
  }
  flush(true);
  return AC_OK;
}

#else  // !AC_HAVE_FFMPEG

WaveformSource identify_waveform_source(const std::string&) {
  WaveformSource r;
  r.code = AC_ERR_NOT_IMPLEMENTED;
  r.message = "engine built without FFmpeg";
  return r;
}

ac_result generate_waveform(WaveformData&, const ac::core::CancelToken&, const std::function<bool()>&,
                            const std::function<void(const std::vector<int64_t>&)>&, std::string* message) {
  if (message != nullptr) *message = "engine built without FFmpeg";
  return AC_ERR_NOT_IMPLEMENTED;
}

#endif

}  // namespace ac::media
