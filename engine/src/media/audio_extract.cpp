#include "media/audio_extract.h"

#if defined(AC_HAVE_FFMPEG)

#include <algorithm>
#include <cmath>
#include <cstring>
#include <filesystem>
#include <memory>
#include <system_error>
#include <vector>

#include <nlohmann/json.hpp>

extern "C" {
#include <libavutil/channel_layout.h>
#include <libavutil/opt.h>
#include <libswresample/swresample.h>
}

#include "media/ffmpeg_util.h"
#include "media/probe.h"
#include "package/byte_io.h"
#include "persist/file_io.h"

namespace ac::media {
namespace {
namespace fs = std::filesystem;

struct Error {
  ac_result code;
  std::string message;
};
[[noreturn]] void fail(ac_result code, const std::string& message) { throw Error{code, message}; }

struct SwrFree {
  void operator()(SwrContext* s) const noexcept { swr_free(&s); }
};
using SwrPtr = std::unique_ptr<SwrContext, SwrFree>;

ac_result io_code(int err) { return err == AVERROR(ENOSPC) ? AC_ERR_DISK_FULL : AC_ERR_IO; }
[[noreturn]] void fail_write(int err) {
  fail(io_code(err), (err == AVERROR(ENOSPC) ? "disk_full: " : "io_error: ") + av_error_text(err));
}

int64_t to_samples(int64_t fl, int rate) {
  return core::mul_div_sat(fl, rate, core::kFlicksPerSecond, core::Rounding::Nearest);
}

// FLAC in MP4, or PCM in WAV. Deletes its file unless it was finished.
class Writer {
 public:
  Writer(fs::path path, int64_t disk_full_after) : path_(std::move(path)), limit_(disk_full_after) {}
  ~Writer() {
    if (fmt_ == nullptr) return;
    close();
    std::error_code ec;
    if (!finished_) fs::remove(path_, ec);
  }
  Writer(const Writer&) = delete;
  Writer& operator=(const Writer&) = delete;

  // Samples come as S16, or as S32 with 24 bits that count.
  void open(bool flac, AVSampleFormat sf, int rate, const AVChannelLayout& layout) {
    const std::string path = persist::to_u8(path_);
    if (avformat_alloc_output_context2(&fmt_, nullptr, flac ? "mp4" : "wav", path.c_str()) < 0)
      fail(AC_ERR_INTERNAL, "io_error: no container");
    st_ = avformat_new_stream(fmt_, nullptr);
    pkt_.reset(av_packet_alloc());
    frame_.reset(av_frame_alloc());
    if (st_ == nullptr || !pkt_ || !frame_) fail(AC_ERR_NO_MEMORY, "out of memory");
    st_->time_base = tb_ = AVRational{1, rate};
    channels_ = layout.nb_channels;
    if (flac) {
      enc_.reset(avcodec_alloc_context3(avcodec_find_encoder(AV_CODEC_ID_FLAC)));
      if (!enc_) fail(AC_ERR_NO_MEMORY, "out of memory");
      enc_->sample_fmt = sf;
      enc_->sample_rate = rate;
      enc_->bits_per_raw_sample = sf == AV_SAMPLE_FMT_S16 ? 16 : 24;
      enc_->time_base = tb_;
      enc_->flags |= AV_CODEC_FLAG_GLOBAL_HEADER;
      av_channel_layout_copy(&enc_->ch_layout, &layout);
      const int err = avcodec_open2(enc_.get(), nullptr, nullptr);
      if (err < 0) fail(AC_ERR_ENCODER, "encoder_failed: " + av_error_text(err));
      if (avcodec_parameters_from_context(st_->codecpar, enc_.get()) < 0) fail(AC_ERR_NO_MEMORY, "out of memory");
      frame_->format = sf;
      frame_->sample_rate = rate;
      frame_->nb_samples = enc_->frame_size;
      av_channel_layout_copy(&frame_->ch_layout, &layout);
      if (av_frame_get_buffer(frame_.get(), 0) < 0) fail(AC_ERR_NO_MEMORY, "out of memory");
      block_ = enc_->frame_size;
    } else {
      AVCodecParameters* p = st_->codecpar;
      wide_ = sf != AV_SAMPLE_FMT_S16;
      const int bytes = wide_ ? 3 : 2;
      p->codec_type = AVMEDIA_TYPE_AUDIO;
      p->codec_id = wide_ ? AV_CODEC_ID_PCM_S24LE : AV_CODEC_ID_PCM_S16LE;
      p->sample_rate = rate;
      p->bits_per_coded_sample = bytes * 8;
      p->block_align = bytes * channels_;
      p->bit_rate = int64_t{8} * p->block_align * rate;
      av_channel_layout_copy(&p->ch_layout, &layout);
      block_ = 4096;
    }
    int err = avio_open(&fmt_->pb, path.c_str(), AVIO_FLAG_WRITE);
    if (err < 0) fail_write(err);
    AVDictionary* opts = nullptr;
    if (flac) {
      av_dict_set_int(&opts, "movie_timescale", rate, 0);  // the length to the sample
      fmt_->strict_std_compliance = FF_COMPLIANCE_EXPERIMENTAL;
    } else {
      av_dict_set(&opts, "rf64", "auto", 0);  // may pass 4 GB
    }
    err = avformat_write_header(fmt_, &opts);
    av_dict_free(&opts);
    if (err < 0) fail_write(err);
    s16_ = sf == AV_SAMPLE_FMT_S16;
  }

  // Interleaved, `sample` bytes each (2 or 4).
  void write(const uint8_t* data, int64_t frames) {
    const size_t size = static_cast<size_t>(channels_) * (s16_ ? 2 : 4);
    pending_.insert(pending_.end(), data, data + static_cast<size_t>(frames) * size);
    size_t used = 0;
    while (pending_.size() - used >= static_cast<size_t>(block_) * size) {
      put(pending_.data() + used, block_);
      used += static_cast<size_t>(block_) * size;
    }
    pending_.erase(pending_.begin(), pending_.begin() + static_cast<std::ptrdiff_t>(used));
  }

  void finish() {
    const size_t size = static_cast<size_t>(channels_) * (s16_ ? 2 : 4);
    if (!pending_.empty()) put(pending_.data(), static_cast<int>(pending_.size() / size));
    if (enc_) encode(nullptr);
    int err = av_write_trailer(fmt_);
    if (err >= 0 && fmt_->pb->error < 0) err = fmt_->pb->error;
    const int closed = close();
    if (err >= 0) err = closed;
    if (err < 0) {
      std::error_code ec;
      fs::remove(path_, ec);
      fail_write(err);
    }
    finished_ = true;
  }

 private:
  int close() {
    if (fmt_ == nullptr) return 0;
    const int err = fmt_->pb != nullptr ? avio_closep(&fmt_->pb) : 0;
    avformat_free_context(fmt_);
    fmt_ = nullptr;
    return err;
  }

  void put(const uint8_t* data, int frames) {
    if (enc_) {
      if (av_frame_make_writable(frame_.get()) < 0) fail(AC_ERR_NO_MEMORY, "out of memory");
      std::memcpy(frame_->data[0], data, static_cast<size_t>(frames) * static_cast<size_t>(channels_) * (s16_ ? 2 : 4));
      frame_->nb_samples = frames;
      frame_->pts = pts_;
      encode(frame_.get());
    } else {
      const int n = frames * channels_;
      if (av_new_packet(pkt_.get(), n * (wide_ ? 3 : 2)) < 0) fail(AC_ERR_NO_MEMORY, "out of memory");
      if (wide_) {  // the upper three bytes, little endian
        for (int i = 0; i < n; ++i) std::memcpy(pkt_->data + 3 * i, data + 4 * i + 1, 3);
      } else {
        std::memcpy(pkt_->data, data, static_cast<size_t>(n) * 2);
      }
      pkt_->pts = pkt_->dts = pts_;
      pkt_->duration = frames;
      send();
    }
    pts_ += frames;
  }

  void encode(const AVFrame* f) {
    int err = avcodec_send_frame(enc_.get(), f);
    while (err >= 0) {
      err = avcodec_receive_packet(enc_.get(), pkt_.get());
      if (err == AVERROR(EAGAIN) || err == AVERROR_EOF) return;
      if (err >= 0) send();
    }
    fail(AC_ERR_ENCODER, "encoder_failed: " + av_error_text(err));
  }

  void send() {
    written_ += pkt_->size;
    av_packet_rescale_ts(pkt_.get(), tb_, st_->time_base);
    pkt_->stream_index = 0;
    int err = av_write_frame(fmt_, pkt_.get());
    av_packet_unref(pkt_.get());
    if (err >= 0 && fmt_->pb->error < 0) err = fmt_->pb->error;
    if (limit_ >= 0 && written_ > limit_) err = AVERROR(ENOSPC);
    if (err < 0) fail_write(err);
  }

  fs::path path_;
  int64_t limit_;
  int64_t written_ = 0;
  AVFormatContext* fmt_ = nullptr;
  AVStream* st_ = nullptr;
  CodecPtr enc_;
  PacketPtr pkt_;
  FramePtr frame_;
  AVRational tb_{1, 1};
  int channels_ = 0;
  int block_ = 0;
  bool s16_ = true, wide_ = false;
  bool finished_ = false;
  int64_t pts_ = 0;
  std::vector<uint8_t> pending_;
};

class Source {
 public:
  Source(const std::string& path, const core::CancelToken& cancel) : cancel_(cancel) {
    int err = open_input(path, &cancel_, &fmt_);
    if (err >= 0) err = avformat_find_stream_info(fmt_.get(), nullptr);
    if (cancel_.cancelled()) fail(AC_ERR_CANCELLED, "cancelled");
    if (err < 0)
      fail(err == AVERROR(ENOENT) ? AC_ERR_NOT_FOUND : AC_ERR_CORRUPT_FILE,
           (err == AVERROR(ENOENT) ? "media_not_found: " : "bad_media: ") + av_error_text(err));
    index_ = av_find_best_stream(fmt_.get(), AVMEDIA_TYPE_AUDIO, -1, -1, nullptr, 0);  // as audio_reader
    if (index_ < 0) fail(AC_ERR_INVALID_STATE, "no_audio: the file has no sound");
    AVStream* st = stream();
    for (unsigned i = 0; i < fmt_->nb_streams; ++i)
      fmt_->streams[i]->discard = static_cast<int>(i) == index_ ? AVDISCARD_DEFAULT : AVDISCARD_ALL;
    const AVCodec* dec = avcodec_find_decoder(st->codecpar->codec_id);
    if (dec == nullptr) fail(AC_ERR_UNSUPPORTED_FORMAT, "no_audio: no decoder for this sound");
    codec_.reset(avcodec_alloc_context3(dec));
    pkt_.reset(av_packet_alloc());
    frame_.reset(av_frame_alloc());
    if (!codec_ || !pkt_ || !frame_ || avcodec_parameters_to_context(codec_.get(), st->codecpar) < 0)
      fail(AC_ERR_NO_MEMORY, "out of memory");
    codec_->pkt_timebase = st->time_base;
    if ((err = avcodec_open2(codec_.get(), dec, nullptr)) < 0) fail(AC_ERR_DECODER, "bad_media: " + av_error_text(err));
    start_pts_ = st->start_time != AV_NOPTS_VALUE ? st->start_time : 0;
    // Recordings in Matroska and FLV index their video only: a jump by the sound
    // would read the whole file.
    const std::string container = fmt_->iformat->name;
    const int video = av_find_best_stream(fmt_.get(), AVMEDIA_TYPE_VIDEO, -1, -1, nullptr, 0);
    const bool video_index = container.rfind("matroska", 0) == 0 || container == "flv" || container == "live_flv";
    seek_index_ = video >= 0 && video_index ? video : index_;
  }

  // Next frames come from at or before `fl` when the container allows it.
  void seek(int64_t fl) {
    const AVRational tb = fmt_->streams[seek_index_]->time_base;
    const int64_t start = av_rescale_q(start_pts_, stream()->time_base, tb);
    av_seek_frame(fmt_.get(), seek_index_, start + from_flicks(fl, tb), AVSEEK_FLAG_BACKWARD);
    avcodec_flush_buffers(codec_.get());
    eof_ = false;
  }

  // Null at the end.
  AVFrame* next() {
    av_frame_unref(frame_.get());
    for (;;) {
      if (cancel_.cancelled()) fail(AC_ERR_CANCELLED, "cancelled");
      int r = avcodec_receive_frame(codec_.get(), frame_.get());
      if (r >= 0) return frame_.get();
      if (r != AVERROR(EAGAIN) || eof_) return nullptr;
      r = av_read_frame(fmt_.get(), pkt_.get());
      if (r < 0) {
        if (cancel_.cancelled()) fail(AC_ERR_CANCELLED, "cancelled");
        if (r == AVERROR(EIO)) fail(AC_ERR_IO, "io_error: " + av_error_text(r));
        avcodec_send_packet(codec_.get(), nullptr);
        eof_ = true;
        continue;
      }
      if (pkt_->stream_index == index_) avcodec_send_packet(codec_.get(), pkt_.get());  // a damaged packet is skipped
      av_packet_unref(pkt_.get());
    }
  }

  // Position of a frame in samples at `rate`; INT64_MIN = not said.
  int64_t position(const AVFrame* f, int rate) const {
    const int64_t pts = f->pts != AV_NOPTS_VALUE ? f->pts : f->best_effort_timestamp;
    if (pts == AV_NOPTS_VALUE) return INT64_MIN;
    return av_rescale_q(pts - start_pts_, fmt_->streams[index_]->time_base, AVRational{1, rate});
  }
  int64_t duration_fl() const {
    const AVStream* st = fmt_->streams[index_];
    if (st->duration != AV_NOPTS_VALUE && st->duration > 0) return to_flicks(st->duration, st->time_base);
    return media_duration_fl(fmt_.get());
  }

 private:
  AVStream* stream() { return fmt_->streams[index_]; }
  core::CancelToken cancel_;
  FormatPtr fmt_;
  CodecPtr codec_;
  PacketPtr pkt_;
  FramePtr frame_;
  int index_ = -1, seek_index_ = -1;
  int64_t start_pts_ = 0;
  bool eof_ = false;
};

// One sound format from first to last sample, whatever the decoder gives.
class Extractor {
 public:
  Extractor(const ExtractRequest& req, const fs::path& tmp) : req_(req), out_(tmp, req.disk_full_after) {}

  void run(Source& src, const std::function<void(double)>& progress) {
    // Far from the start: jump, with a run-up for the decoder.
    constexpr int64_t kRunUp = core::kFlicksPerSecond / 5;
    if (src.duration_fl() > 0 && req_.start_fl >= src.duration_fl())
      fail(AC_ERR_INVALID_ARGUMENT, "bad_range: it starts after the end of the sound");
    bool jumped = req_.start_fl > core::kFlicksPerSecond;
    if (jumped) src.seek(req_.start_fl - kRunUp);
    int64_t at = INT64_MIN;  // position of the next sample
    while (AVFrame* f = src.next()) {
      if (f->nb_samples <= 0) continue;
      if (rate_ == 0) begin(f, src.duration_fl());
      const int64_t said = src.position(f, rate_);
      if (at == INT64_MIN) {
        if (jumped && (said == INT64_MIN || said > first_)) {  // landed too late: from the start then
          jumped = false;
          src.seek(0);
          continue;
        }
        at = said == INT64_MIN ? 0 : said;
        silence(std::min(at, last_) - first_);
      } else if (said != INT64_MIN && said - at > rate_ / 10) {
        // A hole in the recording stays one; small steps are rounding of the container.
        silence(std::min(said, last_) - std::max(at, first_));
        at = said;
      }
      const int64_t n = convert(f);
      const int64_t a = std::max(at, first_), b = std::min(at + n, last_);
      if (b > a) take(buf_.data() + static_cast<size_t>(a - at) * frame_size_, b - a);
      at += n;
      if (progress && last_ > first_)
        progress(std::clamp(static_cast<double>(at - first_) / static_cast<double>(last_ - first_), 0.0, 1.0));
      if (at >= last_) break;
    }
    if (rate_ == 0) fail(AC_ERR_INVALID_STATE, "no_audio: the file has no sound");
    // Sound may end a little before the file does.
    if (taken_ + static_cast<int64_t>(held_.size() / frame_size_) < rate_ * int64_t{9} / 10)
      fail(AC_ERR_INVALID_ARGUMENT, "bad_range: less than one second of sound there");
    end();
  }
  int rate() const { return rate_; }
  int channels() const { return channels_; }
  static bool flac_for(const ExtractRequest& req) {
    return !req.force_wav && avcodec_find_encoder(AV_CODEC_ID_FLAC) != nullptr &&
           av_guess_format("mp4", nullptr, nullptr) != nullptr;
  }

 private:
  void begin(const AVFrame* f, int64_t source_fl) {
    rate_ = f->sample_rate;
    channels_ = f->ch_layout.nb_channels;
    if (rate_ <= 0 || channels_ <= 0) fail(AC_ERR_DECODER, "bad_media: unknown sound format");
    if (f->ch_layout.order == AV_CHANNEL_ORDER_UNSPEC) av_channel_layout_default(&layout_, channels_);
    else av_channel_layout_copy(&layout_, &f->ch_layout);
    const AVSampleFormat in = av_get_packed_sample_fmt(static_cast<AVSampleFormat>(f->format));
    fmt_ = in == AV_SAMPLE_FMT_S16 || in == AV_SAMPLE_FMT_U8 ? AV_SAMPLE_FMT_S16 : AV_SAMPLE_FMT_S32;
    frame_size_ = static_cast<size_t>(channels_) * (fmt_ == AV_SAMPLE_FMT_S16 ? 2 : 4);
    first_ = to_samples(req_.start_fl, rate_);
    last_ = to_samples(req_.end_fl, rate_);
    int64_t planned = last_ - first_;
    if (source_fl > 0) planned = std::clamp<int64_t>(to_samples(source_fl, rate_) - first_, 0, planned);
    fade_in_ = to_samples(req_.fade_in_fl, rate_);
    fade_out_ = to_samples(req_.fade_out_fl, rate_);
    if (fade_in_ + fade_out_ > planned) {  // as the fades of a clip (F-021)
      fade_in_ = core::mul_div_sat(fade_in_, planned, fade_in_ + fade_out_, core::Rounding::Nearest);
      fade_out_ = planned - fade_in_;
    }
    out_.open(flac_for(req_), fmt_, rate_, layout_);
  }

  int64_t convert(const AVFrame* f) {
    if (!swr_ || f->sample_rate != in_rate_ || f->format != in_fmt_ || av_channel_layout_compare(&f->ch_layout, &in_layout_) != 0) {
      // Also when a stream changes its format on the way.
      AVChannelLayout in{};
      if (f->ch_layout.order == AV_CHANNEL_ORDER_UNSPEC) av_channel_layout_default(&in, f->ch_layout.nb_channels);
      else av_channel_layout_copy(&in, &f->ch_layout);
      SwrContext* s = nullptr;
      const int err = swr_alloc_set_opts2(&s, &layout_, fmt_, rate_, &in, static_cast<AVSampleFormat>(f->format), f->sample_rate, 0, nullptr);
      av_channel_layout_uninit(&in);
      swr_.reset(s);
      if (err < 0 || swr_init(s) < 0) fail(AC_ERR_DECODER, "bad_media: cannot convert the sound");
      in_rate_ = f->sample_rate;
      in_fmt_ = f->format;
      av_channel_layout_copy(&in_layout_, &f->ch_layout);
    }
    const int cap = std::max(1, swr_get_out_samples(swr_.get(), f->nb_samples));
    buf_.resize(static_cast<size_t>(cap) * frame_size_);
    uint8_t* o = buf_.data();
    const int n = swr_convert(swr_.get(), &o, cap, const_cast<const uint8_t**>(f->extended_data), f->nb_samples);
    if (n < 0) fail(AC_ERR_DECODER, "bad_media: cannot convert the sound");
    return n;
  }

  void silence(int64_t n) {
    std::vector<uint8_t> zero;
    for (; n > 0; n -= rate_) {
      const int64_t k = std::min<int64_t>(n, rate_);
      zero.assign(static_cast<size_t>(k) * frame_size_, 0);
      take(zero.data(), k);
    }
  }

  void scale(uint8_t* frame, double gain) const {
    for (int ch = 0; ch < channels_; ++ch) {
      if (fmt_ == AV_SAMPLE_FMT_S16) {
        auto* v = reinterpret_cast<int16_t*>(frame) + ch;
        *v = static_cast<int16_t>(std::lround(*v * gain));
      } else {
        auto* v = reinterpret_cast<int32_t*>(frame) + ch;
        *v = static_cast<int32_t>(std::llround(*v * gain));
      }
    }
  }

  // The last fade_out_ frames wait: only the end of the sound says where it fades.
  void take(uint8_t* data, int64_t n) {
    for (int64_t i = 0; i < n && taken_ + held() + i < fade_in_; ++i)
      scale(data + static_cast<size_t>(i) * frame_size_, static_cast<double>(taken_ + held() + i) / static_cast<double>(fade_in_));
    if (fade_out_ == 0) {
      out_.write(data, n);
      taken_ += n;
      return;
    }
    held_.insert(held_.end(), data, data + static_cast<size_t>(n) * frame_size_);
    const int64_t ready = held() - fade_out_;
    if (ready < std::max<int64_t>(1, rate_ / 4)) return;  // in larger steps
    out_.write(held_.data(), ready);
    held_.erase(held_.begin(), held_.begin() + static_cast<std::ptrdiff_t>(static_cast<size_t>(ready) * frame_size_));
    taken_ += ready;
  }

  void end() {
    const int64_t n = held();
    const int64_t fade = std::min(n, fade_out_);
    for (int64_t i = n - fade; i < n; ++i)
      scale(held_.data() + static_cast<size_t>(i) * frame_size_, static_cast<double>(n - 1 - i) / static_cast<double>(fade));
    if (n > 0) out_.write(held_.data(), n);
    out_.finish();
  }
  int64_t held() const { return static_cast<int64_t>(held_.size() / frame_size_); }

  const ExtractRequest& req_;
  Writer out_;
  SwrPtr swr_;
  AVChannelLayout layout_{}, in_layout_{};
  int in_rate_ = 0, in_fmt_ = -1;
  int rate_ = 0, channels_ = 0;
  AVSampleFormat fmt_ = AV_SAMPLE_FMT_S16;
  size_t frame_size_ = 1;
  int64_t first_ = 0, last_ = 0;
  int64_t fade_in_ = 0, fade_out_ = 0;
  int64_t taken_ = 0;
  std::vector<uint8_t> buf_, held_;

 public:
  ~Extractor() {
    av_channel_layout_uninit(&layout_);
    av_channel_layout_uninit(&in_layout_);
  }
  Extractor(const Extractor&) = delete;
  Extractor& operator=(const Extractor&) = delete;
};

}  // namespace

ExtractOutcome extract_audio(const ExtractRequest& req, const core::CancelToken& cancel,
                             const std::function<void(double)>& progress) {
  const bool flac = Extractor::flac_for(req);
  const std::string path = req.out_path + (flac ? ".m4a" : ".wav");
  const fs::path target = persist::u8_path(path);
  const fs::path tmp = persist::u8_path(path + ".part");
  try {
    std::error_code ec;
    if (fs::exists(target, ec)) fail(AC_ERR_INVALID_ARGUMENT, "target_exists: " + path);
    int rate = 0, channels = 0;
    {
      Source src(req.locator, cancel);
      Extractor x(req, tmp);
      x.run(src, progress);
      rate = x.rate();
      channels = x.channels();
    }
    struct Cleanup {  // until it has its name
      const fs::path& p;
      ~Cleanup() {
        std::error_code e;
        fs::remove(p, e);
      }
    } cleanup{tmp};
    if (cancel.cancelled()) fail(AC_ERR_CANCELLED, "cancelled");
    // The same numbers media.add gets from a probe of the new file.
    const ProbeOutcome probe = probe_media(persist::to_u8(tmp), cancel);
    if (probe.code != AC_OK) fail(probe.code, "bad_output: " + probe.message);
    const auto p = nlohmann::json::parse(probe.json);
    const auto bytes = static_cast<int64_t>(fs::file_size(tmp, ec));
    const persist::IoStatus st = package::rename_no_replace(tmp, target);
    if (!st.ok()) fail(st.code, st.message);
    return {AC_OK,
            nlohmann::json{{"path", path}, {"durationFl", p.at("durationFl")}, {"sampleRate", rate}, {"channels", channels},
                           {"bytes", bytes}, {"fingerprint", p.at("fingerprint")}, {"codec", p.at("audio").at("codec")}}
                .dump(),
            {}};
  } catch (const Error& e) {
    return {e.code, {}, e.message};
  }
}

}  // namespace ac::media

#endif
