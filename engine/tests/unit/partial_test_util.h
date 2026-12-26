// Media files for the tests of partial media (F-073).
#pragma once

#if defined(AC_HAVE_FFMPEG)

#include <gtest/gtest.h>

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <filesystem>
#include <map>
#include <random>
#include <string>
#include <vector>

extern "C" {
#include <libavformat/avformat.h>
#include <libavutil/channel_layout.h>
#include <libavutil/dict.h>
}

#include "media/ffmpeg_util.h"
#include "persist/file_io.h"

namespace ac::testing {

using media::FormatPtr;
using media::PacketPtr;

// How a test file is put together from a fixture of two seconds: its packets
// over and over, without encoding anything, next to a stream of noise that
// nothing plays. The noise makes the file large enough to leave something out.
struct Recipe {
  const char* format = "mov";
  const char* options = "";      // "movflags=faststart"
  int seconds = 60;
  bool video = true, audio = true, noise = true;
  bool vfr = false;              // every other lap at two thirds of the speed
  bool sound_gaps = false;       // no sound in the last third of every other lap
  int64_t delay_ms = 0;          // of the picture: an edit list in MP4/MOV
  int sound_every = 0;           // seconds of sound written in one go; 0 = interleaved
};

inline void synthesize(const char* fixture, const Recipe& r, const std::filesystem::path& out) {
  const std::string in = persist::to_u8(std::filesystem::u8path(AC_TEST_FIXTURES_DIR) / "media" / fixture), to = persist::to_u8(out);
  FormatPtr src;
  ASSERT_GE(open_input(in, nullptr, &src), 0);
  ASSERT_GE(avformat_find_stream_info(src.get(), nullptr), 0);
  AVFormatContext* dst = nullptr;
  ASSERT_GE(avformat_alloc_output_context2(&dst, nullptr, r.format, to.c_str()), 0) << r.format;
  std::map<int, int> to_stream;
  std::map<int, int> kind;
  for (unsigned i = 0; i < src->nb_streams; ++i) {
    const auto type = src->streams[i]->codecpar->codec_type;
    if ((type == AVMEDIA_TYPE_VIDEO && !r.video) || (type == AVMEDIA_TYPE_AUDIO && !r.audio)) continue;
    AVStream* st = avformat_new_stream(dst, nullptr);
    avcodec_parameters_copy(st->codecpar, src->streams[i]->codecpar);
    st->codecpar->codec_tag = 0;
    st->time_base = src->streams[i]->time_base;
    st->disposition = AV_DISPOSITION_DEFAULT;
    to_stream[static_cast<int>(i)] = st->index;
    kind[st->index] = type;
  }
  int noise = -1;
  if (r.noise) {
    AVStream* st = avformat_new_stream(dst, nullptr);
    st->codecpar->codec_type = AVMEDIA_TYPE_AUDIO;
    st->codecpar->codec_id = AV_CODEC_ID_PCM_S16LE;
    st->codecpar->format = AV_SAMPLE_FMT_S16;
    st->codecpar->sample_rate = 48000;
    av_channel_layout_default(&st->codecpar->ch_layout, 2);
    st->codecpar->bits_per_coded_sample = 16;
    st->codecpar->block_align = 4;
    st->codecpar->bit_rate = 48000 * 32;
    st->time_base = AVRational{1, 48000};
    noise = st->index;
  }
  AVDictionary* options = nullptr;
  av_dict_parse_string(&options, r.options, "=", ":", 0);
  ASSERT_GE(avio_open(&dst->pb, to.c_str(), AVIO_FLAG_WRITE), 0);
  ASSERT_GE(avformat_write_header(dst, &options), 0);
  av_dict_free(&options);

  struct Item {
    double at;
    AVPacket* pkt;
  };
  std::vector<Item> items;
  PacketPtr pkt(av_packet_alloc());
  std::vector<AVPacket*> lap;
  while (av_read_frame(src.get(), pkt.get()) >= 0) {
    if (to_stream.count(pkt->stream_index) != 0) lap.push_back(av_packet_clone(pkt.get()));
    av_packet_unref(pkt.get());
  }
  double base = 0;
  int64_t sound_at = 0;
  for (int k = 0; base < r.seconds; ++k) {
    const double stretch = r.vfr && k % 2 == 1 ? 1.5 : 1.0;
    for (const AVPacket* p : lap) {
      const AVStream* from = src->streams[p->stream_index];
      const int index = to_stream[p->stream_index];
      const double tb = av_q2d(from->time_base);
      const bool picture = kind[index] == AVMEDIA_TYPE_VIDEO;
      if (!picture && p->pts < 0) continue;  // the run-up of the encoder
      const double slower = picture ? stretch : 1.0;
      const double shift = base + (picture ? static_cast<double>(r.delay_ms) / 1000.0 : 0.0);
      AVPacket* c = av_packet_clone(p);
      const auto time = [&](int64_t t) { return static_cast<int64_t>(std::llround((static_cast<double>(t) * tb * slower + shift) / tb)); };
      c->pts = time(p->pts);
      c->dts = time(p->dts);
      c->duration = static_cast<int64_t>(static_cast<double>(p->duration) * slower);
      c->stream_index = index;
      if (!picture && !r.sound_gaps) {  // one after the other, laps are no multiple of a packet
        c->pts = c->dts = sound_at;
        c->duration = av_rescale_q(from->codecpar->frame_size, AVRational{1, from->codecpar->sample_rate}, from->time_base);
        sound_at += c->duration;
      }
      const double at = static_cast<double>(c->dts) * tb;
      av_packet_rescale_ts(c, from->time_base, dst->streams[index]->time_base);
      items.push_back({!picture && r.sound_every > 0 ? std::floor(at / r.sound_every) * r.sound_every : at, c});
    }
    base += 2 * stretch;
  }
  for (AVPacket* p : lap) av_packet_free(&p);
  std::mt19937 random(7);
  for (int i = 0; noise >= 0 && i < r.seconds * 10; ++i) {
    AVPacket* c = av_packet_alloc();
    av_new_packet(c, 4800 * 4);
    for (int k = 0; k < c->size; ++k) c->data[k] = static_cast<uint8_t>(random());
    c->stream_index = noise;
    c->pts = c->dts = static_cast<int64_t>(i) * 4800;
    c->duration = 4800;
    c->flags = AV_PKT_FLAG_KEY;
    av_packet_rescale_ts(c, AVRational{1, 48000}, dst->streams[noise]->time_base);
    items.push_back({i / 10.0, c});
  }
  std::stable_sort(items.begin(), items.end(), [](const Item& a, const Item& b) { return a.at < b.at; });
  std::map<int, int64_t> last;
  for (Item& it : items) {
    const auto l = last.find(it.pkt->stream_index);
    if (l != last.end() && it.pkt->dts <= l->second) it.pkt->dts = l->second + 1;
    it.pkt->pts = std::max(it.pkt->pts, it.pkt->dts);
    last[it.pkt->stream_index] = it.pkt->dts;
    EXPECT_GE(av_write_frame(dst, it.pkt), 0);
    av_packet_free(&it.pkt);
  }
  EXPECT_GE(av_write_trailer(dst), 0);
  avio_closep(&dst->pb);
  avformat_free_context(dst);
}

}  // namespace ac::testing

#endif
