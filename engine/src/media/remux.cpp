#include "media/remux.h"

#if defined(AC_HAVE_FFMPEG)

#include <algorithm>
#include <filesystem>
#include <system_error>

#include <nlohmann/json.hpp>

#include "media/ffmpeg_util.h"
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
[[noreturn]] void fail_write(int err) {
  const bool full = err == AVERROR(ENOSPC);
  fail(full ? AC_ERR_DISK_FULL : AC_ERR_IO, (full ? "disk_full: " : "io_error: ") + av_error_text(err));
}

// One stream on its way from an input to the output.
struct Track {
  int in = -1;             // index in the input
  AVStream* out = nullptr;
  int64_t end_fl = 0;      // where its last packet ends
};

struct Input {
  FormatPtr fmt;
  PacketPtr pkt;
  Track video, audio;
  bool have = false, eof = false;
  int64_t start_fl = 0;  // of the file: the output begins at 0

  Track* track(int index) {
    if (index == video.in) return &video;
    return index == audio.in ? &audio : nullptr;
  }
  // The next packet that goes to the output waits in `pkt`.
  void fill(const core::CancelToken& cancel) {
    while (!have && !eof) {
      const int r = av_read_frame(fmt.get(), pkt.get());
      if (cancel.cancelled()) fail(AC_ERR_CANCELLED, "cancelled");
      if (r == AVERROR_EOF) {
        eof = true;
      } else if (r < 0) {
        fail(r == AVERROR(EIO) ? AC_ERR_IO : AC_ERR_CORRUPT_FILE, "bad_media: " + av_error_text(r));
      } else if (track(pkt->stream_index) != nullptr) {
        have = true;
      } else {
        av_packet_unref(pkt.get());
      }
    }
  }
  int64_t at_fl() const {
    const int64_t ts = pkt->dts != AV_NOPTS_VALUE ? pkt->dts : pkt->pts;
    return ts == AV_NOPTS_VALUE ? INT64_MIN : to_flicks(ts, fmt->streams[pkt->stream_index]->time_base);
  }
};

class Output {
 public:
  explicit Output(fs::path path) : path_(std::move(path)) {
    if (avformat_alloc_output_context2(&fmt_, nullptr, "mp4", persist::to_u8(path_).c_str()) < 0)
      fail(AC_ERR_INTERNAL, "io_error: no container");
  }
  ~Output() { close(); }
  Output(const Output&) = delete;
  Output& operator=(const Output&) = delete;

  AVStream* add(const AVStream* in) {
    AVStream* st = avformat_new_stream(fmt_, nullptr);
    if (st == nullptr || avcodec_parameters_copy(st->codecpar, in->codecpar) < 0) fail(AC_ERR_NO_MEMORY, "out of memory");
    st->codecpar->codec_tag = 0;  // the one of this container
    st->time_base = in->time_base;
    st->avg_frame_rate = in->avg_frame_rate;
    st->r_frame_rate = in->r_frame_rate;
    st->sample_aspect_ratio = in->sample_aspect_ratio;
    return st;
  }
  void begin() {
    int err = avio_open(&fmt_->pb, persist::to_u8(path_).c_str(), AVIO_FLAG_WRITE);
    if (err < 0) fail_write(err);
    err = avformat_write_header(fmt_, nullptr);
    if (err < 0) fail(AC_ERR_UNSUPPORTED_FORMAT, "bad_media: does not fit into MP4: " + av_error_text(err));
  }
  void write(AVPacket* pkt) {
    int err = av_interleaved_write_frame(fmt_, pkt);  // takes the packet
    if (err >= 0 && fmt_->pb->error < 0) err = fmt_->pb->error;
    if (err < 0) fail_write(err);
  }
  void finish() {
    int err = av_write_trailer(fmt_);
    if (err >= 0 && fmt_->pb->error < 0) err = fmt_->pb->error;
    const int closed = close();
    if (err >= 0) err = closed;
    if (err < 0) fail_write(err);
  }

 private:
  int close() {
    if (fmt_ == nullptr) return 0;
    const int err = fmt_->pb != nullptr ? avio_closep(&fmt_->pb) : 0;
    avformat_free_context(fmt_);
    fmt_ = nullptr;
    return err;
  }
  fs::path path_;
  AVFormatContext* fmt_ = nullptr;
};

void open(const std::string& path, const core::CancelToken& cancel, Input* in) {
  int err = open_input(path, &cancel, &in->fmt);
  if (err >= 0) err = avformat_find_stream_info(in->fmt.get(), nullptr);
  if (cancel.cancelled()) fail(AC_ERR_CANCELLED, "cancelled");
  if (err < 0)
    fail(err == AVERROR(ENOENT) ? AC_ERR_NOT_FOUND : AC_ERR_CORRUPT_FILE,
         (err == AVERROR(ENOENT) ? "media_not_found: " : "bad_media: ") + av_error_text(err));
  if (partial_info(in->fmt.get()) != nullptr) fail(AC_ERR_INVALID_ARGUMENT, "bad_media: only a part of a file");
  in->pkt.reset(av_packet_alloc());
  if (!in->pkt) fail(AC_ERR_NO_MEMORY, "out of memory");
}

// The first real stream of a kind; cover pictures are not video.
int find(const AVFormatContext* fmt, AVMediaType type) {
  for (unsigned i = 0; i < fmt->nb_streams; ++i) {
    const AVStream* st = fmt->streams[i];
    if (st->codecpar->codec_type == type && (st->disposition & AV_DISPOSITION_ATTACHED_PIC) == 0) return static_cast<int>(i);
  }
  return -1;
}

std::string run(const RemuxRequest& req, const fs::path& tmp, const core::CancelToken& cancel,
                const std::function<void(double)>& progress) {
  std::vector<Input> in(req.inputs.size());
  Output out(tmp);
  Track *video = nullptr, *audio = nullptr;
  int64_t length = 0;
  for (size_t i = 0; i < in.size(); ++i) {
    open(req.inputs[i], cancel, &in[i]);
    AVFormatContext* fmt = in[i].fmt.get();
    const auto take = [&](AVMediaType type, Track* t, Track** slot) {
      if (*slot != nullptr || (t->in = find(fmt, type)) < 0) return;
      t->out = out.add(fmt->streams[t->in]);
      *slot = t;
    };
    take(AVMEDIA_TYPE_VIDEO, &in[i].video, &video);
    take(AVMEDIA_TYPE_AUDIO, &in[i].audio, &audio);
    if (fmt->start_time != AV_NOPTS_VALUE) in[i].start_fl = to_flicks(fmt->start_time, AVRational{1, AV_TIME_BASE});
    for (unsigned s = 0; s < fmt->nb_streams; ++s)
      fmt->streams[s]->discard = in[i].track(static_cast<int>(s)) != nullptr ? AVDISCARD_DEFAULT : AVDISCARD_ALL;
    length = std::max(length, media_duration_fl(fmt));
  }
  if (video == nullptr && audio == nullptr) fail(AC_ERR_UNSUPPORTED_FORMAT, "bad_media: neither picture nor sound");
  out.begin();
  int steps = 0;
  for (;;) {
    Input* next = nullptr;
    for (Input& i : in) {
      if (i.video.in < 0 && i.audio.in < 0) continue;
      i.fill(cancel);
      if (i.have && (next == nullptr || i.at_fl() < next->at_fl())) next = &i;
    }
    if (next == nullptr) break;
    AVPacket* pkt = next->pkt.get();
    Track* t = next->track(pkt->stream_index);
    const AVRational tb = next->fmt->streams[pkt->stream_index]->time_base;
    const int64_t shift = from_flicks(next->start_fl, tb);
    if (pkt->pts != AV_NOPTS_VALUE) pkt->pts -= shift;
    if (pkt->dts != AV_NOPTS_VALUE) pkt->dts -= shift;
    if (pkt->pts != AV_NOPTS_VALUE) t->end_fl = std::max(t->end_fl, to_flicks(pkt->pts + pkt->duration, tb));
    if (progress && length > 0 && ++steps % 256 == 0)
      progress(std::clamp(static_cast<double>(t->end_fl) / static_cast<double>(length), 0.0, 1.0));
    av_packet_rescale_ts(pkt, tb, t->out->time_base);
    pkt->stream_index = t->out->index;
    pkt->pos = -1;
    out.write(pkt);
    next->have = false;
  }
  const int64_t v = video != nullptr ? video->end_fl : 0, a = audio != nullptr ? audio->end_fl : 0;
  if (std::max(v, a) <= 0) fail(AC_ERR_CORRUPT_FILE, "bad_media: nothing in it");
  out.finish();
  std::error_code ec;
  const auto bytes = static_cast<int64_t>(fs::file_size(tmp, ec));
  return nlohmann::json{{"path", req.out_path}, {"bytes", bytes}, {"durationFl", std::max(v, a)}, {"videoFl", v}, {"audioFl", a}}.dump();
}

}  // namespace

RemuxOutcome remux_media(const RemuxRequest& req, const core::CancelToken& cancel,
                         const std::function<void(double)>& progress) {
  const fs::path target = persist::u8_path(req.out_path);
  const fs::path tmp = persist::u8_path(req.out_path + ".part");
  bool ours = false;
  try {
    std::error_code ec;
    if (fs::exists(target, ec)) fail(AC_ERR_INVALID_ARGUMENT, "target_exists: " + req.out_path);
    ours = true;
    std::string json = run(req, tmp, cancel, progress);
    if (cancel.cancelled()) fail(AC_ERR_CANCELLED, "cancelled");
    const persist::IoStatus st = package::rename_no_replace(tmp, target);
    if (!st.ok()) fail(st.code, st.message);
    return {AC_OK, std::move(json), {}};
  } catch (const Error& e) {
    std::error_code ec;
    if (ours) fs::remove(tmp, ec);
    return {e.code, {}, e.message};
  }
}

}  // namespace ac::media

#endif
