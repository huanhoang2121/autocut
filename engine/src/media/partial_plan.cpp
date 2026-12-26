#include "media/partial_plan.h"

#include <algorithm>
#include <cctype>
#include <cstring>

#include "media/fingerprint.h"
#include "persist/file_io.h"

#if defined(AC_HAVE_FFMPEG)
#include "media/ffmpeg_util.h"
#endif

namespace ac::media {

std::vector<TimeRange> padded_ranges(std::vector<TimeRange> used, int64_t duration_fl) {
  for (TimeRange& t : used) {
    t.start_fl = std::max<int64_t>(0, std::min(t.start_fl, duration_fl) - kPartialPadFl);
    t.end_fl = std::min(duration_fl, std::max<int64_t>(0, std::min(t.end_fl, duration_fl)) + kPartialPadFl);
  }
  join_ranges(&used);
  return used;
}

#if defined(AC_HAVE_FFMPEG)

namespace {

// Smaller gaps are not worth a jump, and FFmpeg reads through gaps of up to
// two of its buffers instead of jumping over them.
constexpr uint64_t kJoinGap = 256 * 1024;
constexpr int64_t kAudioLead = core::kFlicksPerSecond / 2;  // run-up of the sound decoder
constexpr int64_t kClusterTail = core::kFlicksPerSecond;
constexpr int64_t kMaxIndexStep = 20 * core::kFlicksPerSecond;

struct Whole {  // keep the file as it is
  const char* reason;
};
struct Failed {
  ac_result code;
  std::string message;
};

std::string extension_of(const std::filesystem::path& file) {
  std::string e = persist::to_u8(file.extension());
  if (e.size() < 2 || e.size() > 9) return {};
  e.erase(0, 1);
  for (char& c : e) {
    const auto u = static_cast<unsigned char>(c);
    if (u >= 0x80 || std::isalnum(u) == 0) return {};
    c = static_cast<char>(std::tolower(u));
  }
  return e;
}

uint64_t be(const uint8_t* p, int n) {
  uint64_t v = 0;
  for (int i = 0; i < n; ++i) v = v << 8 | p[i];
  return v;
}

// MP4/MOV whose samples are not all listed in "moov".
bool is_fragmented(MediaBytes& bytes) {
  struct Level {
    uint64_t at, end;
  };
  Level l{0, bytes.size()};
  bool in_moov = false, seen_moov = false;
  for (int guard = 0; guard < 100000 && l.at + 8 <= l.end; ++guard) {
    uint8_t h[16] = {};
    size_t got = 0;
    if (!bytes.read(l.at, h, sizeof(h), &got).ok() || got < 8) break;
    uint64_t size = be(h, 4), head = 8;
    if (size == 1) {
      if (got < 16) break;
      size = be(h + 8, 8);
      head = 16;
    }
    if (size == 0) size = l.end - l.at;
    if (size < head || size > l.end - l.at) break;
    const auto is = [&](const char* name) { return std::memcmp(h + 4, name, 4) == 0; };
    if (is("moof") || is("sidx") || (in_moov && is("mvex"))) return true;
    if (!in_moov && is("moov")) {
      seen_moov = in_moov = true;
      // The top level goes on after it: "moof" may only follow with "mvex" in here.
      l = {l.at + head, l.at + size};
      continue;
    }
    l.at += size;
  }
  return !seen_moov;
}

struct IndexEntry {
  int64_t ts = 0;
  uint64_t pos = 0, size = 0;
  bool key = false;
};

std::vector<IndexEntry> index_of(AVStream* st) {
  std::vector<IndexEntry> out;
  const int n = avformat_index_get_entries_count(st);
  out.reserve(static_cast<size_t>(std::max(0, n)));
  for (int i = 0; i < n; ++i) {
    const AVIndexEntry* e = avformat_index_get_entry(st, i);
    if (e == nullptr || e->pos < 0) continue;
    out.push_back({e->timestamp, static_cast<uint64_t>(e->pos), static_cast<uint64_t>(std::max(0, e->size)),
                   (e->flags & AVINDEX_KEYFRAME) != 0});
  }
  return out;
}

// First entry after `ts`.
size_t after(const std::vector<IndexEntry>& index, int64_t ts) {
  return static_cast<size_t>(std::upper_bound(index.begin(), index.end(), ts,
                                              [](int64_t t, const IndexEntry& e) { return t < e.ts; }) -
                             index.begin());
}

class Planner {
 public:
  Planner(const std::string& path, MediaBytes& bytes, const core::CancelToken& cancel)
      : path_(path), bytes_(bytes), cancel_(cancel) {}

  // Bytes for `ranges`, and everything read to open the file: opening the
  // partial file then sees exactly what opening the original does.
  std::vector<ByteRange> run(const std::vector<TimeRange>& ranges, int64_t* duration_fl) {
    open();
    for (unsigned i = 0; i < fmt_->nb_streams; ++i) fmt_->streams[i]->discard = AVDISCARD_ALL;
    const std::string name = fmt_->iformat->name;
    const int video = av_find_best_stream(fmt_.get(), AVMEDIA_TYPE_VIDEO, -1, -1, nullptr, 0);
    const int audio = av_find_best_stream(fmt_.get(), AVMEDIA_TYPE_AUDIO, -1, -1, nullptr, 0);
    const bool moving = video >= 0 && (fmt_->streams[video]->disposition & AV_DISPOSITION_ATTACHED_PIC) == 0;
    if (is_image_demuxer(fmt_->iformat) || (!moving && audio < 0)) throw Whole{"unsupported"};
    *duration_fl = media_duration_fl(fmt_.get());
    if (*duration_fl <= 0) throw Whole{"no_index"};
    if (name.rfind("mov", 0) == 0) {
      if (!bytes_.partial() && is_fragmented(bytes_)) throw Whole{"no_index"};
      if (moving) add_video(fmt_->streams[video], ranges);
      if (audio >= 0) add_audio(fmt_->streams[audio], ranges);
    } else if (name.rfind("matroska", 0) == 0) {
      add_clusters(fmt_->streams[moving ? video : audio], ranges, *duration_fl);
    } else if (name == "wav" && audio >= 0) {
      add_linear(fmt_->streams[audio], ranges);
    } else {
      throw Whole{"no_index"};
    }
    fmt_.reset();
    return std::move(out_);
  }

 private:
  void check(int err) const {
    if (cancel_.cancelled()) throw Failed{AC_ERR_CANCELLED, "cancelled"};
    if (err == AVERROR(ENOENT)) throw Failed{AC_ERR_NOT_FOUND, "not_found: the media is gone"};
    if (err == AVERROR(EIO)) throw Failed{AC_ERR_IO, "io_error: cannot read the media"};
  }

  void open() {
    int err = open_input(path_, &cancel_, &fmt_, &out_);
    if (err >= 0) err = avformat_find_stream_info(fmt_.get(), nullptr);
    if (err < 0) {
      check(err);
      throw Whole{"unsupported"};
    }
  }

  static int64_t start_of(const AVStream* st) { return st->start_time != AV_NOPTS_VALUE ? st->start_time : 0; }

  void add(uint64_t offset, uint64_t length) { out_.push_back({offset, length}); }
  void add_entries(const std::vector<IndexEntry>& index, size_t from, size_t to) {
    for (size_t i = from; i < std::min(to, index.size()); ++i) add(index[i].pos, index[i].size);
  }

  // The entry the decoder starts at for `ts`, asked from the demuxer itself.
  size_t entry_point(AVStream* st, const std::vector<IndexEntry>& index, int64_t ts) {
    PacketPtr pkt(av_packet_alloc());
    if (!pkt) throw Failed{AC_ERR_NO_MEMORY, "out of memory"};
    if (seek_input(fmt_.get(), st->index, ts) < 0) return 0;
    const int r = read_packet(fmt_.get(), pkt.get());
    if (r < 0) {
      check(r);
      return 0;
    }
    size_t i = after(index, pkt->dts);
    while (i > 0 && index[i - 1].pos != static_cast<uint64_t>(pkt->pos)) --i;
    if (i == 0) return 0;
    --i;
    // Open GOP: frames shown before this key frame need the GOP before it.
    if (pkt->pts == AV_NOPTS_VALUE || pkt->pts > ts) {
      while (i > 0 && !index[--i].key) {
      }
    }
    return i;
  }

  void add_video(AVStream* st, const std::vector<TimeRange>& ranges) {
    const std::vector<IndexEntry> index = index_of(st);
    if (index.empty()) throw Whole{"no_index"};
    st->discard = AVDISCARD_DEFAULT;
    for (const TimeRange& t : ranges) {
      check(0);
      const size_t from = entry_point(st, index, start_of(st) + from_flicks(t.start_fl, st->time_base));
      // Never shown before it is decoded: every frame up to the end is before
      // the first one that is decoded after it. One more, to know how long it stays.
      add_entries(index, from, after(index, start_of(st) + from_flicks(t.end_fl, st->time_base)) + 2);
    }
    st->discard = AVDISCARD_ALL;
  }

  void add_audio(AVStream* st, const std::vector<TimeRange>& ranges) {
    const std::vector<IndexEntry> index = index_of(st);
    if (index.empty()) throw Whole{"no_index"};
    const AVCodecParameters* par = st->codecpar;
    const int64_t frame =
        par->frame_size > 1 && par->sample_rate > 0 ? av_rescale_q(par->frame_size, AVRational{1, par->sample_rate}, st->time_base) : 0;
    for (const TimeRange& t : ranges) {
      const size_t from = after(index, start_of(st) + from_flicks(t.start_fl - kAudioLead, st->time_base));
      const int64_t end = start_of(st) + from_flicks(t.end_fl, st->time_base);
      size_t to = after(index, end);
      // The reader plays packets one after the other: where some are missing in
      // the recording it gets to later ones before the end.
      int64_t missing = 0;
      for (size_t i = from; frame > 0 && i + 1 < std::min(to + 1, index.size()); ++i) {
        const int64_t gap = index[i + 1].ts - index[i].ts - frame;
        if (gap <= frame / 2) continue;
        missing += gap;
        to = std::max(to, after(index, end + missing));
      }
      add_entries(index, from > 3 ? from - 3 : 0, to + 3);
    }
  }

  // Matroska: whole clusters from cue to cue.
  void add_clusters(AVStream* st, const std::vector<TimeRange>& ranges, int64_t duration_fl) {
    if (!bytes_.partial() && !has_cues(st->index)) throw Whole{"no_index"};
    seek_input(fmt_.get(), st->index, 0);  // reads the cues, also when they are at the end
    const std::vector<IndexEntry> index = index_of(st);
    if (index.empty()) throw Whole{"no_index"};
    int64_t last = 0;
    for (size_t i = 0; i <= index.size(); ++i) {
      const int64_t fl = i < index.size() ? to_flicks(index[i].ts - start_of(st), st->time_base) : duration_fl;
      if (fl - last > kMaxIndexStep) throw Whole{"no_index"};
      last = fl;
    }
    for (const TimeRange& t : ranges) {
      check(0);
      size_t from = after(index, start_of(st) + from_flicks(t.start_fl - kAudioLead, st->time_base));
      if (from > 0) --from;
      // Cues say when a key frame is shown. What is written after it but heard
      // or shown before it (sound, B-frames of an open GOP) is less than this away.
      size_t to = after(index, start_of(st) + from_flicks(t.end_fl + kClusterTail, st->time_base));
      while (to < index.size() && index[to].pos <= index[from].pos) ++to;
      const uint64_t end = to < index.size() ? index[to].pos : bytes_.size();
      add(index[from].pos, end - index[from].pos);
    }
  }

  // Cues, not just what was read while opening. A context of its own: this
  // reads in another order than everybody else does.
  bool has_cues(int stream) const {
    FormatPtr fmt;
    if (open_input(path_, &cancel_, &fmt) < 0 || stream >= static_cast<int>(fmt->nb_streams)) return false;
    AVStream* st = fmt->streams[stream];
    return av_seek_frame(fmt.get(), stream, st->start_time != AV_NOPTS_VALUE ? st->start_time : 0, AVSEEK_FLAG_BACKWARD) >= 0 &&
           avformat_index_get_entries_count(st) > 0;
  }

  // WAV: the position follows from the time.
  void add_linear(AVStream* st, const std::vector<TimeRange>& ranges) {
    const auto position = [&](int64_t fl) {
      const int64_t ts = start_of(st) + from_flicks(std::max<int64_t>(0, fl), st->time_base);
      if (av_seek_frame(fmt_.get(), st->index, ts, AVSEEK_FLAG_BACKWARD) < 0) throw Whole{"no_index"};
      const int64_t p = avio_tell(fmt_->pb);
      if (p < 0) throw Whole{"no_index"};
      return static_cast<uint64_t>(p);
    };
    for (const TimeRange& t : ranges) {
      check(0);
      const uint64_t a = position(t.start_fl - kAudioLead);
      const uint64_t b = std::max(a, position(t.end_fl + kAudioLead));
      add(a, b - a);
    }
  }

  const std::string path_;
  MediaBytes& bytes_;
  const core::CancelToken& cancel_;
  FormatPtr fmt_;
  std::vector<ByteRange> out_;
};

// What of `wanted` is there.
std::vector<ByteRange> present_part(const std::vector<ByteRange>& wanted, const std::vector<ByteRange>& present) {
  std::vector<ByteRange> out;
  size_t k = 0;
  for (const ByteRange& w : wanted) {
    const uint64_t end = w.offset + w.length;
    while (k < present.size() && present[k].offset + present[k].length <= w.offset) ++k;
    for (size_t i = k; i < present.size() && present[i].offset < end; ++i) {
      const uint64_t a = std::max(w.offset, present[i].offset), b = std::min(end, present[i].offset + present[i].length);
      if (b > a) out.push_back({a, b - a});
    }
  }
  return out;
}

std::vector<TimeRange> within(const std::vector<TimeRange>& ranges, const std::vector<TimeRange>& available) {
  std::vector<TimeRange> out;
  for (const auto& r : ranges)
    for (const auto& a : available)
      if (r.start_fl < a.end_fl && a.start_fl < r.end_fl)
        out.push_back({std::max(r.start_fl, a.start_fl), std::min(r.end_fl, a.end_fl)});
  join_ranges(&out);
  return out;
}

}  // namespace

PartialPlan plan_partial(const std::filesystem::path& file, const std::vector<TimeRange>& used,
                         const core::CancelToken& cancel) {
  PartialPlan p;
  try {
    std::unique_ptr<MediaBytes> bytes;
    if (const auto st = MediaBytes::open(file, &bytes); !st.ok()) throw Failed{st.code, st.message};
    const std::string path = persist::to_u8(file);
    PartialInfo& info = p.info;
    info.original_bytes = bytes->size();
    if (bytes->partial()) {
      info.duration_fl = bytes->info().duration_fl;
      info.extension = bytes->info().extension;
      info.fingerprint = bytes->info().fingerprint;
      info.ranges = within(padded_ranges(used, info.duration_fl), bytes->info().ranges);
    } else {
      FormatPtr fmt;
      const int err = open_input(path, &cancel, &fmt);
      if (cancel.cancelled()) throw Failed{AC_ERR_CANCELLED, "cancelled"};
      if (err == AVERROR(EIO)) throw Failed{AC_ERR_IO, "io_error: cannot read the media"};
      if (err < 0 || is_image_demuxer(fmt->iformat)) throw Whole{"unsupported"};
      const std::string name = fmt->iformat->name;
      if (name.rfind("mov", 0) != 0 && name.rfind("matroska", 0) != 0 && name != "wav") throw Whole{"no_index"};
      if (avformat_find_stream_info(fmt.get(), nullptr) < 0) throw Whole{"unsupported"};
      info.duration_fl = media_duration_fl(fmt.get());
      if (info.duration_fl <= 0) throw Whole{"no_index"};
      info.extension = extension_of(file);
      const FingerprintResult fp = media_fingerprint(file, info.duration_fl);
      if (fp.code != AC_OK) throw Failed{fp.code, fp.message};
      info.fingerprint = fp.value;
      info.ranges = padded_ranges(used, info.duration_fl);
    }
    if (info.ranges.empty()) throw Failed{AC_ERR_INVALID_STATE, "no_ranges: nothing of this media is used"};
    int64_t duration = 0;
    std::vector<ByteRange> wanted = Planner(path, *bytes, cancel).run(info.ranges, &duration);
    join_ranges(&wanted, kJoinGap);
    info.segments = present_part(wanted, bytes->present());
    if (cancel.cancelled()) throw Failed{AC_ERR_CANCELLED, "cancelled"};
    if (info.segments.size() > kMaxPartialSegments || info.ranges.size() > kMaxPartialRanges) throw Whole{"no_index"};
    if (!bytes->partial() && info.file_bytes() * 100 >= info.original_bytes * kMostlyUsedPercent) throw Whole{"mostly_used"};
  } catch (const Whole& w) {
    p.whole = w.reason;
  } catch (const Failed& f) {
    p.code = f.code;
    p.message = f.message;
  }
  return p;
}

#else

PartialPlan plan_partial(const std::filesystem::path&, const std::vector<TimeRange>&, const core::CancelToken&) {
  PartialPlan p;
  p.code = AC_ERR_NOT_IMPLEMENTED;
  p.message = "used_ranges: engine built without FFmpeg";
  return p;
}

#endif

}  // namespace ac::media
