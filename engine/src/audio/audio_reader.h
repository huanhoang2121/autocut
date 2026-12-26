// FFmpeg audio reader for playback (BE-7): first/best audio stream of a media,
// resampled to 48 kHz stereo float, random access by source sample (seeks when
// the requested position jumps, decodes forward otherwise).
#pragma once

#if defined(AC_HAVE_FFMPEG)

#include <memory>
#include <string>
#include <utility>
#include <vector>

#include "audio/mixer.h"
#include "autocut_engine.h"
#include "media/ffmpeg_util.h"

struct SwrContext;

namespace ac::audio {

class FfmpegAudioReader final : public SourceReader {
 public:
  ~FfmpegAudioReader() override;
  // AC_ERR_UNSUPPORTED_FORMAT when the media has no decodable audio.
  static ac_result open(const std::string& path_utf8, std::unique_ptr<FfmpegAudioReader>* out, std::string* message);
  bool read(int64_t pos, int frames, float* out) override;
  int64_t seeks() const { return seeks_; }
  // Where the sound starts and ends again around or after source sample `pos`:
  // everything for a whole file. False when nothing follows.
  bool part_at(int64_t pos, int64_t* start, int64_t* end) const;
  int64_t duration_fl() const;  // 0 when the file does not say

 private:
  FfmpegAudioReader() = default;
  bool read_part(int64_t pos, int frames, float* out);
  bool seek_to(int64_t pos);
  bool decode_more();  // appends to fifo_; false at end of stream / error
  bool reset_resampler();

  ac::media::FormatPtr fmt_;
  ac::media::CodecPtr codec_;
  ac::media::PacketPtr pkt_;
  ac::media::FramePtr frame_;
  SwrContext* swr_ = nullptr;
  int stream_ = -1;
  int64_t start_pts_ = 0;
  std::vector<float> fifo_;  // interleaved stereo
  int64_t fifo_start_ = 0;   // source sample of fifo_[0]; -1 = unknown (after a seek)
  bool eof_ = false;
  bool drained_ = false;
  int64_t seeks_ = 0;
  // Partial files: [start, end) in source samples; silence everywhere else.
  std::vector<std::pair<int64_t, int64_t>> parts_;
  size_t part_ = 0;  // the one read last
};

}  // namespace ac::audio

#endif
