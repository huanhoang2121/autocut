#include "audio/audio_reader.h"

#if defined(AC_HAVE_FFMPEG)

#include <algorithm>
#include <cstring>

extern "C" {
#include <libavutil/channel_layout.h>
#include <libswresample/swresample.h>
}

namespace ac::audio {

namespace {
constexpr int64_t kHistory = kRate / 4;        // kept behind the read position: reads may overlap a little
constexpr int64_t kMaxForwardGap = kRate / 2;  // decode forward up to 0.5 s, else seek
}

FfmpegAudioReader::~FfmpegAudioReader() {
  if (swr_ != nullptr) swr_free(&swr_);
}

ac_result FfmpegAudioReader::open(const std::string& path, std::unique_ptr<FfmpegAudioReader>* out,
                                  std::string* message) {
  out->reset();
  std::unique_ptr<FfmpegAudioReader> r(new FfmpegAudioReader());
  int err = ac::media::open_input(path, nullptr, &r->fmt_);
  if (err >= 0) err = avformat_find_stream_info(r->fmt_.get(), nullptr);
  if (err < 0) {
    if (message != nullptr) *message = "cannot open media: " + ac::media::av_error_text(err);
    return err == AVERROR(ENOENT) ? AC_ERR_NOT_FOUND : AC_ERR_CORRUPT_FILE;
  }
  r->stream_ = av_find_best_stream(r->fmt_.get(), AVMEDIA_TYPE_AUDIO, -1, -1, nullptr, 0);
  const AVCodec* dec = r->stream_ >= 0 ? avcodec_find_decoder(r->fmt_->streams[r->stream_]->codecpar->codec_id) : nullptr;
  if (dec == nullptr) {
    if (message != nullptr) *message = "no decodable audio stream";
    return AC_ERR_UNSUPPORTED_FORMAT;
  }
  for (unsigned i = 0; i < r->fmt_->nb_streams; ++i) {
    r->fmt_->streams[i]->discard = static_cast<int>(i) == r->stream_ ? AVDISCARD_DEFAULT : AVDISCARD_ALL;
  }
  AVStream* st = r->fmt_->streams[r->stream_];
  r->start_pts_ = st->start_time != AV_NOPTS_VALUE ? st->start_time : 0;
  r->codec_.reset(avcodec_alloc_context3(dec));
  if (!r->codec_ || avcodec_parameters_to_context(r->codec_.get(), st->codecpar) < 0) return AC_ERR_NO_MEMORY;
  r->codec_->pkt_timebase = st->time_base;
  if ((err = avcodec_open2(r->codec_.get(), dec, nullptr)) < 0) {
    if (message != nullptr) *message = "cannot open audio decoder: " + ac::media::av_error_text(err);
    return AC_ERR_DECODER;
  }
  if (const ac::media::PartialInfo* info = ac::media::partial_info(r->fmt_.get())) {
    for (const auto& p : info->ranges)
      r->parts_.emplace_back(fl_to_sample(p.start_fl), p.end_fl >= info->duration_fl ? INT64_MAX : fl_to_sample(p.end_fl));
  }
  r->pkt_.reset(av_packet_alloc());
  r->frame_.reset(av_frame_alloc());
  if (!r->pkt_ || !r->frame_ || !r->reset_resampler()) return AC_ERR_NO_MEMORY;
  *out = std::move(r);
  return AC_OK;
}

int64_t FfmpegAudioReader::duration_fl() const {
  const AVRational fl{1, static_cast<int>(core::kFlicksPerSecond)};
  const AVStream* st = fmt_->streams[stream_];
  if (st->duration != AV_NOPTS_VALUE && st->duration > 0) return av_rescale_q(st->duration, st->time_base, fl);
  return fmt_->duration != AV_NOPTS_VALUE && fmt_->duration > 0 ? av_rescale_q(fmt_->duration, AVRational{1, AV_TIME_BASE}, fl) : 0;
}

bool FfmpegAudioReader::reset_resampler() {
  if (swr_ != nullptr) swr_free(&swr_);
  AVChannelLayout stereo = AV_CHANNEL_LAYOUT_STEREO;
  if (swr_alloc_set_opts2(&swr_, &stereo, AV_SAMPLE_FMT_FLT, kRate, &codec_->ch_layout, codec_->sample_fmt,
                          codec_->sample_rate, 0, nullptr) < 0) {
    return false;
  }
  // BUG-001: the default mono->stereo upmix sends the single channel through
  // center_mix_level (-3 dB) to L and R. A mono source must play at its
  // original level on both channels, so map it with unity gain explicitly.
  if (codec_->ch_layout.nb_channels == 1) {
    const double unity[2] = {1.0, 1.0};  // matrix[out * stride + in], stride 1
    if (swr_set_matrix(swr_, unity, 1) < 0) return false;
  }
  return swr_init(swr_) >= 0;
}

bool FfmpegAudioReader::seek_to(int64_t pos) {
  ++seeks_;
  AVStream* st = fmt_->streams[stream_];
  const int64_t ts = start_pts_ + av_rescale_q(std::max<int64_t>(0, pos), AVRational{1, kRate}, st->time_base);
  ac::media::seek_input(fmt_.get(), stream_, ts);
  avcodec_flush_buffers(codec_.get());
  fifo_.clear();
  fifo_start_ = -1;
  eof_ = false;
  drained_ = false;
  return reset_resampler();
}

bool FfmpegAudioReader::decode_more() {
  if (drained_) return false;
  std::vector<float> buf;
  const auto append = [&](const AVFrame* f) {
    const int in = f != nullptr ? f->nb_samples : 0;
    const int cap = swr_get_out_samples(swr_, in);
    if (cap <= 0) return;
    buf.resize(static_cast<size_t>(cap) * kChannels);
    uint8_t* o = reinterpret_cast<uint8_t*>(buf.data());
    const int n = swr_convert(swr_, &o, cap, f != nullptr ? const_cast<const uint8_t**>(f->extended_data) : nullptr, in);
    if (n <= 0) return;
    if (fifo_start_ < 0) {
      const int64_t pts = f != nullptr && f->pts != AV_NOPTS_VALUE ? f->pts : start_pts_;
      fifo_start_ = std::max<int64_t>(0, av_rescale_q(pts - start_pts_, fmt_->streams[stream_]->time_base,
                                                      AVRational{1, kRate}));
    }
    fifo_.insert(fifo_.end(), buf.begin(), buf.begin() + static_cast<ptrdiff_t>(n) * kChannels);
  };
  for (;;) {
    int r = avcodec_receive_frame(codec_.get(), frame_.get());
    if (r >= 0) {
      append(frame_.get());
      av_frame_unref(frame_.get());
      return true;
    }
    if (r == AVERROR_EOF) {
      if (fifo_start_ >= 0) append(nullptr);  // resampler tail
      drained_ = true;
      return false;
    }
    if (r != AVERROR(EAGAIN)) return false;
    if (eof_) return false;
    r = ac::media::read_packet(fmt_.get(), pkt_.get());
    if (r < 0) {
      avcodec_send_packet(codec_.get(), nullptr);
      eof_ = true;
      continue;
    }
    if (pkt_->stream_index == stream_) avcodec_send_packet(codec_.get(), pkt_.get());
    av_packet_unref(pkt_.get());
  }
}

bool FfmpegAudioReader::part_at(int64_t pos, int64_t* start, int64_t* end) const {
  *start = 0;
  *end = INT64_MAX;
  if (parts_.empty()) return true;
  for (const auto& p : parts_) {
    if (pos >= p.second) continue;
    *start = p.first;
    *end = p.second;
    return true;
  }
  return false;
}

bool FfmpegAudioReader::read(int64_t pos, int frames, float* out) {
  std::fill(out, out + static_cast<ptrdiff_t>(frames) * kChannels, 0.0f);
  if (parts_.empty()) return read_part(pos, frames, out);
  for (size_t i = 0; i < parts_.size(); ++i) {
    const int64_t a = std::max(pos, parts_[i].first), b = std::min(pos + frames, parts_[i].second);
    if (a >= b) continue;
    if (i != part_) fifo_start_ = -1;  // never decode through a gap
    part_ = i;
    if (!read_part(a, static_cast<int>(b - a), out + (a - pos) * kChannels)) return false;
  }
  return true;
}

bool FfmpegAudioReader::read_part(int64_t pos, int frames, float* out) {
  const int64_t fifo_end = fifo_start_ < 0 ? -1 : fifo_start_ + static_cast<int64_t>(fifo_.size() / kChannels);
  if (fifo_start_ < 0 || pos < fifo_start_ || pos > fifo_end + kMaxForwardGap) {
    if (!seek_to(pos)) return false;
  }
  const int64_t want_end = pos + frames;
  while (fifo_start_ < 0 || fifo_start_ + static_cast<int64_t>(fifo_.size() / kChannels) < want_end) {
    if (!decode_more()) break;
  }
  if (fifo_start_ < 0) return true;  // no audio at all past this point
  const int64_t have_end = fifo_start_ + static_cast<int64_t>(fifo_.size() / kChannels);
  const int64_t a = std::max(pos, fifo_start_);
  const int64_t b = std::min(want_end, have_end);
  if (b > a) {
    std::memcpy(out + (a - pos) * kChannels, fifo_.data() + (a - fifo_start_) * kChannels,
                static_cast<size_t>(b - a) * kChannels * sizeof(float));
  }
  // Drop what is far behind the read position, in large steps (speed changes
  // step back a few samples between two reads, which must not seek).
  const int64_t drop = std::clamp<int64_t>(b - kHistory - fifo_start_, 0, static_cast<int64_t>(fifo_.size() / kChannels));
  if (drop > kHistory) {
    fifo_.erase(fifo_.begin(), fifo_.begin() + static_cast<ptrdiff_t>(drop) * kChannels);
    fifo_start_ += drop;
  }
  return true;
}

}  // namespace ac::audio

#endif
