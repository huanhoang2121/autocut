#include "talkshow/analysis.h"

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cmath>
#include <cstring>
#include <exception>
#include <future>
#include <thread>
#include <utility>

#include "asr/words.h"
#include "persist/file_io.h"

#if defined(AC_HAVE_FFMPEG)
extern "C" {
#include <libavutil/pixdesc.h>
}

#include "audio/audio_reader.h"
#include "media/ffmpeg_util.h"
#endif

namespace ac::talkshow {
namespace {

constexpr char kMagic[8] = {'A', 'C', 'T', 'A', 'L', 'K', '1', '\n'};
constexpr double kLumaUnit = 100;  // stored as 1/100

template <typename T>
void put(std::string* out, T v) {
  char b[sizeof(T)];
  std::memcpy(b, &v, sizeof(T));
  out->append(b, sizeof(T));
}

template <typename T>
T take(const std::string& in, size_t at) {
  T v{};
  std::memcpy(&v, in.data() + at, sizeof(T));
  return v;
}

int64_t steps(int64_t duration, int64_t step) { return (duration + step - 1) / step; }

}  // namespace

std::string encode(const Measures& m) {
  std::string out(kMagic, sizeof(kMagic));
  put<int64_t>(&out, m.duration_fl);
  put<uint32_t>(&out, static_cast<uint32_t>(m.loud.size()));
  put<uint32_t>(&out, static_cast<uint32_t>(m.luma.size()));
  out.append(reinterpret_cast<const char*>(m.loud.data()), m.loud.size());
  for (const float v : m.luma) put<uint16_t>(&out, static_cast<uint16_t>(std::lround(std::clamp(static_cast<double>(v), 0.0, 255.0) * kLumaUnit)));
  return out;
}

bool decode(const std::string& data, Measures* out) {
  constexpr size_t kHead = sizeof(kMagic) + 16;
  if (data.size() < kHead || std::memcmp(data.data(), kMagic, sizeof(kMagic)) != 0) return false;
  const auto loud = take<uint32_t>(data, sizeof(kMagic) + 8), luma = take<uint32_t>(data, sizeof(kMagic) + 12);
  if (data.size() != kHead + size_t{loud} + size_t{luma} * 2) return false;
  out->duration_fl = take<int64_t>(data, sizeof(kMagic));
  const auto* p = reinterpret_cast<const uint8_t*>(data.data() + kHead);
  out->loud.assign(p, p + loud);
  out->luma.resize(luma);
  for (size_t i = 0; i < luma; ++i)
    out->luma[i] = static_cast<float>(take<uint16_t>(data, kHead + loud + i * 2) / kLumaUnit);
  return out->duration_fl > 0;
}

std::filesystem::path measures_file(const asr::TranscriptStore& store, const std::string& bundle_version,
                                    const std::string& fingerprint) {
  return store.file(bundle_version + "-talk1", fingerprint, ".bin");
}

bool Known::complete() const {
  return measures != nullptr && asr::missing_ranges(ranges, 0, measures->duration_fl).empty();
}

Known load_known(const asr::TranscriptStore& store, const std::string& bundle_version, const std::string& fingerprint) {
  Known out;
  if (bundle_version.empty()) return out;
  out.ranges = store.load(bundle_version, fingerprint);
  for (asr::Covered& r : out.ranges) {
    out.raw.insert(out.raw.end(), std::make_move_iterator(r.words.begin()), std::make_move_iterator(r.words.end()));
    r.words.clear();
  }
  out.words = out.raw;
  asr::drop_false_phrases(&out.words, asr::default_false_phrases());
  const std::filesystem::path file = measures_file(store, bundle_version, fingerprint);
  std::string data;
  auto m = std::make_shared<Measures>();
  if (!file.empty() && persist::read_file(file, &data).ok() && decode(data, m.get())) {
    out.measures = std::move(m);
    std::error_code ec;
    std::filesystem::last_write_time(file, std::filesystem::file_time_type::clock::now(), ec);  // "last used" for the limit
  }
  return out;
}

AnalyzeOutcome analyze(const AnalyzeJob& job, const AnalyzeIo& io, const asr::TranscriptStore& store,
                       const core::CancelToken& cancel) {
  AnalyzeOutcome out;
  const auto fail = [&](ac_result code, std::string message) {
    out.code = cancel.cancelled() ? AC_ERR_CANCELLED : code;
    out.message = cancel.cancelled() ? "cancelled" : std::move(message);
    return out;
  };
  Known known = load_known(store, job.bundle_version, job.fingerprint);
  out.reused_transcript = asr::missing_ranges(known.ranges, 0, job.duration_fl).empty();
  out.reused_measures = known.measures != nullptr && known.measures->duration_fl == job.duration_fl;

  std::shared_ptr<asr::Recognizer> recognizer;
  if (!out.reused_transcript) {
    std::string message;
    const ac_result code = io.recognizer(&recognizer, &message);
    if (code != AC_OK) return fail(code, message);
  }
  if (cancel.cancelled()) return fail(AC_ERR_CANCELLED, {});

  struct Measured {
    ac_result code = AC_OK;
    std::string message;
    Measures data;
  };
  std::atomic<double> measured{0.0};
  std::atomic<bool> give_up{false};
  std::future<Measured> measuring;  // its destructor waits for the thread
  struct Stopper {                  // .. which ends soon when this function does early
    std::atomic<bool>* flag;
    ~Stopper() { flag->store(true); }
  } stopper{&give_up};
  if (!out.reused_measures)
    measuring = std::async(std::launch::async, [&] {
      Measured m;
      m.data.duration_fl = job.duration_fl;
      m.code = io.measure(&m.data, [&] { return give_up.load() || cancel.cancelled(); }, [&](double p) { measured.store(p); }, &m.message);
      return m;
    });

  // Recognition takes nearly all of the time.
  const double share = out.reused_transcript ? 0.0 : out.reused_measures ? 0.99 : 0.95;
  const auto report = [&](const char* stage, double recognised) {
    io.report(stage, 0.99 * (share * recognised + (1 - share) * (out.reused_measures ? 1.0 : measured.load())));
  };
  if (!out.reused_transcript) {
    report("transcribing", 0);
    asr::TranscribeJob tj;
    tj.fingerprint = job.fingerprint;
    tj.end_fl = tj.media_fl = job.duration_fl;
    const asr::TranscribeResult r = asr::transcribe(tj, io.audio, *recognizer, &store, cancel, [&](int64_t done) {
      report("transcribing", static_cast<double>(done) / static_cast<double>(job.duration_fl));
    });
    if (r.code != AC_OK) return fail(r.code, r.message);
    // Blocks that could not be saved are lost: the rules read the store.
    known = load_known(store, job.bundle_version, job.fingerprint);
    if (!asr::missing_ranges(known.ranges, 0, job.duration_fl).empty())
      return fail(AC_ERR_DISK_FULL, "disk_full: the transcript could not be saved");
  }
  if (measuring.valid()) {
    while (measuring.wait_for(std::chrono::milliseconds(50)) != std::future_status::ready) report("measuring", 1);
    Measured m = measuring.get();
    if (m.code != AC_OK || cancel.cancelled()) return fail(m.code, m.message);
    io.report("saving", 0.99);
    const persist::IoStatus status = store.write(measures_file(store, job.bundle_version, job.fingerprint), encode(m.data));
    if (!status.ok()) return fail(status.code, (status.code == AC_ERR_DISK_FULL ? "disk_full: " : "io: ") + status.message);
  }
  if (cancel.cancelled()) return fail(AC_ERR_CANCELLED, {});
  out.word_count = known.words.size();
  io.report("saving", 1);
  return out;
}

#if defined(AC_HAVE_FFMPEG)
namespace {

ac_result measure_loudness(const std::string& path, Measures* out, const Stop& stop, const Progress& progress,
                           std::string* message) {
  std::unique_ptr<audio::FfmpegAudioReader> reader;
  const ac_result code = audio::FfmpegAudioReader::open(path, &reader, message);
  if (code != AC_OK) return code;
  constexpr int kFrames = 480;  // 10 ms at 48 kHz
  constexpr int kBlock = 100;
  static_assert(kLoudStepFl == audio::kFlicksPerSample * kFrames);
  const int64_t n = steps(out->duration_fl, kLoudStepFl);
  out->loud.assign(static_cast<size_t>(n), 255);
  std::vector<float> pcm(size_t{kFrames} * kBlock * 2);
  for (int64_t at = 0; at < n; at += kBlock) {
    if (stop()) return AC_ERR_CANCELLED;
    if (!reader->read(at * kFrames, kFrames * kBlock, pcm.data())) {
      *message = "cannot read the audio";
      return AC_ERR_DECODER;
    }
    for (int64_t i = 0; i < std::min<int64_t>(kBlock, n - at); ++i) {
      const float* s = pcm.data() + i * kFrames * 2;
      double sum = 0;
      for (int k = 0; k < kFrames * 2; ++k) sum += static_cast<double>(s[k]) * s[k];
      const double db = 10 * std::log10(sum / (kFrames * 2) + 1e-13);
      out->loud[static_cast<size_t>(at + i)] = static_cast<uint8_t>(std::clamp<long>(std::lround(-2 * db), 0, 255));
    }
    progress(static_cast<double>(at) / static_cast<double>(n));
  }
  return AC_OK;
}

// Mean luma of a decoded picture, 0..255 full range. Every 4th pixel both ways
// is as good as the 32x18 picture of the requirement: only the mean counts.
bool mean_luma(const AVFrame& f, float* out) {
  const auto* desc = av_pix_fmt_desc_get(static_cast<AVPixelFormat>(f.format));
  if (desc == nullptr || (desc->flags & (AV_PIX_FMT_FLAG_HWACCEL | AV_PIX_FMT_FLAG_BITSTREAM | AV_PIX_FMT_FLAG_PAL)) != 0) return false;
  const bool rgb = (desc->flags & AV_PIX_FMT_FLAG_RGB) != 0;
  const bool full = rgb || f.color_range == AVCOL_RANGE_JPEG || f.format == AV_PIX_FMT_YUVJ420P ||
                    f.format == AV_PIX_FMT_YUVJ422P || f.format == AV_PIX_FMT_YUVJ444P;
  const double weights[3] = {rgb ? 0.2126 : 1.0, rgb ? 0.7152 : 0.0, rgb ? 0.0722 : 0.0};
  double mean = 0;
  for (int c = 0; c < (rgb ? 3 : 1); ++c) {
    const AVComponentDescriptor& d = desc->comp[c];
    const double top = static_cast<double>((1 << d.depth) - 1);
    double sum = 0;
    int64_t count = 0;
    for (int y = 0; y < f.height; y += 4) {
      const uint8_t* row = f.data[d.plane] + static_cast<ptrdiff_t>(y) * f.linesize[d.plane] + d.offset;
      for (int x = 0; x < f.width; x += 4, ++count) {
        const uint8_t* p = row + static_cast<ptrdiff_t>(x) * d.step;
        const unsigned v = d.depth > 8 ? static_cast<unsigned>(p[0] | (p[1] << 8)) >> d.shift : static_cast<unsigned>(p[0]) >> d.shift;
        double q = (v & ((1u << d.depth) - 1)) * 255.0 / top;
        if (!full) q = std::clamp((q - 16.0) * 255.0 / 219.0, 0.0, 255.0);
        sum += q;
      }
    }
    mean += count > 0 ? weights[c] * sum / static_cast<double>(count) : 0;
  }
  *out = static_cast<float>(mean);
  return true;
}

// Brightness of the key frame at or before every step of [first, last): the
// file is entered through its index and one packet is decoded each time.
void measure_part(const std::string& path, int64_t first, int64_t last, std::vector<float>* luma, const Stop& stop,
                  std::atomic<int64_t>* done) {
  using namespace media;
  FormatPtr fmt;
  if (open_input(path, nullptr, &fmt) < 0 || avformat_find_stream_info(fmt.get(), nullptr) < 0) return;
  const int si = av_find_best_stream(fmt.get(), AVMEDIA_TYPE_VIDEO, -1, -1, nullptr, 0);
  if (si < 0) return;
  const AVStream* st = fmt->streams[si];
  for (unsigned i = 0; i < fmt->nb_streams; ++i) fmt->streams[i]->discard = static_cast<int>(i) == si ? AVDISCARD_DEFAULT : AVDISCARD_ALL;
  const AVCodec* dec = avcodec_find_decoder(st->codecpar->codec_id);
  if (dec == nullptr) return;
  CodecPtr codec(avcodec_alloc_context3(dec));
  if (!codec || avcodec_parameters_to_context(codec.get(), st->codecpar) < 0) return;
  codec->thread_count = 1;
  if (avcodec_open2(codec.get(), dec, nullptr) < 0) return;
  PacketPtr pkt(av_packet_alloc());
  FramePtr frame(av_frame_alloc());
  if (!pkt || !frame) return;
  const int64_t start = st->start_time != AV_NOPTS_VALUE ? st->start_time : 0;
  int64_t shown = AV_NOPTS_VALUE;
  float value = -1;
  for (int64_t i = first; i < last && !stop(); ++i, done->fetch_add(1)) {
    if (seek_input(fmt.get(), si, start + from_flicks(i * kLumaStepFl, st->time_base)) >= 0) {
      while (read_packet(fmt.get(), pkt.get()) >= 0) {
        const bool key = pkt->stream_index == si && (pkt->flags & AV_PKT_FLAG_KEY) != 0;
        if (!key) {
          av_packet_unref(pkt.get());
          continue;
        }
        if (pkt->dts == AV_NOPTS_VALUE || pkt->dts != shown) {
          shown = pkt->dts;
          avcodec_flush_buffers(codec.get());
          if (avcodec_send_packet(codec.get(), pkt.get()) >= 0) {
            avcodec_send_packet(codec.get(), nullptr);  // nothing to wait for: give the picture out
            if (avcodec_receive_frame(codec.get(), frame.get()) >= 0) mean_luma(*frame, &value);
          }
        }
        av_packet_unref(pkt.get());
        break;
      }
    }
    (*luma)[static_cast<size_t>(i)] = value;
  }
}

}  // namespace

ac_result measure_media(const std::string& path_utf8, int64_t duration_fl, Measures* out, const Stop& stop,
                        const Progress& progress, std::string* message) {
  out->duration_fl = duration_fl;
  bool video = false;
  {
    media::FormatPtr fmt;
    const int err = media::open_input(path_utf8, nullptr, &fmt);
    if (err < 0 || avformat_find_stream_info(fmt.get(), nullptr) < 0) {
      *message = "cannot open media";
      return err == AVERROR(ENOENT) ? AC_ERR_NOT_FOUND : AC_ERR_CORRUPT_FILE;
    }
    const int si = av_find_best_stream(fmt.get(), AVMEDIA_TYPE_VIDEO, -1, -1, nullptr, 0);
    video = si >= 0 && (fmt->streams[si]->disposition & AV_DISPOSITION_ATTACHED_PIC) == 0 && !media::is_image_demuxer(fmt->iformat);
  }
  // Pictures on their own threads next to the sound.
  std::vector<float> luma;
  std::atomic<int64_t> done{0};
  std::atomic<bool> give_up{false};
  const Stop any = [&] { return give_up.load() || stop(); };
  std::vector<std::future<void>> parts;
  struct Stopper {
    std::atomic<bool>* flag;
    ~Stopper() { flag->store(true); }
  } stopper{&give_up};
  if (video) {
    const int64_t n = steps(duration_fl, kLumaStepFl);
    luma.assign(static_cast<size_t>(n), -1.0f);
    const int64_t threads = std::clamp<int64_t>(std::thread::hardware_concurrency() / 4, 1, 3);
    for (int64_t t = 0; t < threads; ++t)
      parts.push_back(std::async(std::launch::async, [&, a = n * t / threads, b = n * (t + 1) / threads] {
        measure_part(path_utf8, a, b, &luma, any, &done);
      }));
  }
  const auto pictures = [&] { return luma.empty() ? 1.0 : static_cast<double>(done.load()) / static_cast<double>(luma.size()); };
  const ac_result code = measure_loudness(path_utf8, out, stop, [&](double p) { progress((p + pictures()) / 2); }, message);
  if (code != AC_OK) return code;
  for (auto& p : parts) {
    while (p.wait_for(std::chrono::milliseconds(50)) != std::future_status::ready) progress((1 + pictures()) / 2);
    p.get();
  }
  if (stop()) return AC_ERR_CANCELLED;
  // A picture that could not be read is like its neighbour.
  float last = -1;
  for (const float v : luma)
    if (v >= 0) {
      last = v;
      break;
    }
  if (last >= 0) {
    for (float& v : luma) {
      if (v < 0) v = last;
      last = v;
    }
    out->luma = std::move(luma);
  }
  return AC_OK;
}
#endif  // AC_HAVE_FFMPEG

}  // namespace ac::talkshow
