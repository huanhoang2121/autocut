// Timeline -> GPU frame (BE-6/BE-8): decoders per media and the compositor
// pass for one timeline time. Shared by preview (api_preview) and export.
// Windows D3D11 + FFmpeg only. Not thread-safe: one owner thread, the caller
// serialises device use.
#pragma once

#if defined(_WIN32) && defined(AC_HAVE_FFMPEG)

#include <functional>
#include <map>
#include <memory>
#include <set>
#include <string>

#include "autocut_engine.h"
#include "gfx/d3d11_compositor.h"
#include "media/decoder.h"
#include "model/types.h"
#include "text/font.h"
#include "text/text_layer.h"

namespace ac::render {

inline constexpr int64_t kForwardDecodeLimitFl = 2 * ac::core::kFlicksPerSecond;   // seek instead beyond this
inline constexpr int64_t kSparseSpeed = 8;  // from this speed on, frames nothing depends on are not decoded
inline constexpr int64_t kScrubForwardLimitFl = ac::core::kFlicksPerSecond / 2;    // scrub: keyframe first beyond this

// Decoded frames of one media, positioned by source time.
class FrameSource {
 public:
  ac_result open(const std::string& path, ac::gfx::D3D11Context& gfx, bool allow_hw, std::string* msg) {
    ac::media::DecoderOptions o;
    o.prefer_hw = allow_hw && gfx.ffmpeg_device() != nullptr;
    o.hw_device = gfx.ffmpeg_device();
    o.threads = 0;
    const ac_result rc = ac::media::VideoDecoder::open(path, o, &dec_, msg);
    if (rc != AC_OK) return rc;
    rotation_ = ac::media::stream_rotation(dec_->stream());
    image_ = ac::media::media_duration_fl(dec_->format_context()) == 0;
    held_.reset(av_frame_alloc());
    next_.reset(av_frame_alloc());
    return held_ && next_ ? AC_OK : AC_ERR_NO_MEMORY;
  }

  // The frame covering source time t (last frame with time <= t). fast (scrub):
  // when t needs a seek, return the first frame after it (nearest keyframe)
  // and set *approx; a later exact call decodes forward from there.
  ac_result frame_at(int64_t t, const AVFrame** out, std::string* msg, bool fast = false, bool* approx = nullptr) {
    if (approx != nullptr) *approx = false;
    const bool have = held_->buf[0] != nullptr;
    const bool have_next = next_->buf[0] != nullptr;
    if (have && (image_ || (held_t_ <= t && (have_next ? t < next_t_ : eof_)))) {
      *out = held_.get();
      return AC_OK;
    }
    const int64_t limit = fast ? kScrubForwardLimitFl : kForwardDecodeLimitFl;
    const bool forward = have && t >= held_t_ && t - held_t_ <= limit && !eof_;
    if (forward && have_next) {
      av_frame_unref(held_.get());
      av_frame_move_ref(held_.get(), next_.get());
      held_t_ = next_t_;
    } else if (!forward) {
      const ac_result rc = dec_->seek(t, msg);
      if (rc != AC_OK) return rc;
      av_frame_unref(held_.get());
      av_frame_unref(next_.get());
      eof_ = false;
    }
    for (;;) {
      if (held_->buf[0] != nullptr && held_t_ > t) break;  // t before the first frame: show it
      const auto s = dec_->next(msg);
      if (s == ac::media::VideoDecoder::Status::Error) return AC_ERR_DECODER;
      if (s == ac::media::VideoDecoder::Status::End) {
        eof_ = true;
        break;
      }
      const int64_t ft = dec_->frame_time_fl();
      if (held_->buf[0] == nullptr || ft <= t) {
        av_frame_unref(held_.get());
        if (av_frame_ref(held_.get(), dec_->frame()) < 0) return AC_ERR_NO_MEMORY;
        held_t_ = ft;
        if (image_) break;
        if (fast && !forward) {
          if (approx != nullptr) *approx = ft != t;
          break;
        }
        continue;
      }
      if (av_frame_ref(next_.get(), dec_->frame()) < 0) return AC_ERR_NO_MEMORY;
      next_t_ = ft;
      break;
    }
    if (held_->buf[0] == nullptr) {
      if (msg != nullptr) *msg = "no frame decoded";
      return AC_ERR_DECODER;
    }
    *out = held_.get();
    return AC_OK;
  }

  void set_sparse(bool on) { dec_->set_sparse(on); }
  int rotation() const { return rotation_; }
  bool hw() const { return dec_ && dec_->hw_active(); }
  ac::gfx::FrameUploader& uploader() { return uploader_; }

 private:
  std::unique_ptr<ac::media::VideoDecoder> dec_;
  ac::media::FramePtr held_;
  ac::media::FramePtr next_;
  int64_t held_t_ = -1;
  int64_t next_t_ = -1;
  bool eof_ = false;
  bool image_ = false;
  int rotation_ = 0;
  ac::gfx::FrameUploader uploader_;
};

// Resolves a media item to a readable path; "" = offline / not readable.
using PathResolver = std::function<std::string(const model::MediaRef&)>;

struct RenderStats {
  double decode_ms = 0;  // decode + upload
  bool all_hw = true;    // every drawn layer came from a hardware decoder
  bool any = false;      // at least one layer drawn
  bool approx = false;   // a layer showed a nearby keyframe (scrub)
};

class TimelineRenderer {
 public:
  TimelineRenderer(gfx::D3D11Context& gfx, gfx::Compositor& comp) : gfx_(gfx), comp_(comp) {}
  // Decoders opened from now on use software decoding.
  void set_force_software(bool force) { force_sw_ = force; }
  // Draws `doc` at timeline time t into target (canvas fitted and centred,
  // black around) and waits for the GPU.
  void render(const model::Document& doc, int64_t t, gfx::RenderTarget& target, const PathResolver& resolve,
              bool fast, RenderStats* stats);
  // Drops every decoder (they hold device surfaces).
  void clear();
  // Fonts for text clips (BE-TEXT); without it text clips are not drawn.
  void set_fonts(std::shared_ptr<text::FontLibrary> fonts) { fonts_ = std::move(fonts); }

 private:
  void draw_background_image(const std::string& media_id, const model::Document& doc, const PathResolver& resolve);

  gfx::D3D11Context& gfx_;
  gfx::Compositor& comp_;
  bool force_sw_ = false;
  std::map<std::string, std::unique_ptr<FrameSource>> sources_;  // media id -> decoder
  std::set<std::string> failed_;

  // Background pictures (F-004), decoded and uploaded once.
  struct StillImage {
    FrameSource source;
    gfx::FrameTexture tex;
  };
  std::map<std::string, std::unique_ptr<StillImage>> backgrounds_;  // media id -> picture

  // Text clips: one bitmap/texture per clip, rebuilt when its key changes.
  struct TextEntry {
    std::string key;
    int letters = 0;  // characters of the text
    int shown = -1;   // of them in the bitmap; -1 = all
    int32_t x = 0, y = 0, w = 0, h = 0;  // output pixels inside the canvas rect
    text::FontPtr font;                  // this and the next two: to type on from here
    text::TextLayout layout;
    text::TextBitmap bitmap;
    bool empty = true;
    gfx::FrameUploader uploader;
    gfx::FrameTexture tex;
  };
  void draw_texts(const model::Document& doc, int64_t t, int32_t rw, int32_t rh, const float* frame_rows);
  std::shared_ptr<text::FontLibrary> fonts_;
  std::map<std::string, std::unique_ptr<TextEntry>> texts_;  // clip id -> entry
};

}  // namespace ac::render

#endif
