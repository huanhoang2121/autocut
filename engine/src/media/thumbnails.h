// Thumbnails (engine-api §7.3, F-002 filmstrip): software decode (cheaper than
// hardware for small images, BE-2 measurements), keyframe or exact-frame mode,
// scaled to fit a box, rotation applied, RGBA/BGRA tightly packed, disk cache
// under <cache>/media/<fp>/thumbs/. Without FFmpeg: AC_ERR_NOT_IMPLEMENTED.
#pragma once

#include <cstdint>
#include <functional>
#include <string>
#include <vector>

#include "autocut_engine.h"
#include "core/cancel.h"

namespace ac::cache {
class CacheManager;
}

namespace ac::media {

struct ThumbnailRequest {
  std::string locator;
  std::vector<int64_t> times;  // source flicks, any order
  int32_t max_width = 0;
  int32_t max_height = 0;
  int32_t pixel_format = AC_PIXEL_RGBA8;
  bool accurate = false;
};

struct Thumbnail {
  int32_t index = 0;     // position in the request
  int32_t width = 0;
  int32_t height = 0;
  int32_t stride = 0;    // = width * 4
  int64_t time_fl = 0;   // time of the frame actually shown
  bool from_cache = false;
  std::vector<uint8_t> pixels;
};

struct ThumbnailOutcome {
  ac_result code = AC_OK;
  std::string message;
  int32_t produced = 0;
  int32_t cache_hits = 0;
};

// Fits (w, h) into a box keeping the aspect ratio; never upscales; >= 1x1.
void fit_into(int32_t w, int32_t h, int32_t max_w, int32_t max_h, int32_t* out_w, int32_t* out_h);

// Rotates a tightly packed 4-byte-per-pixel image clockwise by 90/180/270.
std::vector<uint8_t> rotate_rgba(const std::vector<uint8_t>& src, int32_t w, int32_t h, int rotation,
                                 int32_t* out_w, int32_t* out_h);

// Encodes/decodes the .thz cache file (header + deflate). Pure functions.
std::vector<uint8_t> encode_thumbnail_file(const Thumbnail& t, int32_t pixel_format);
bool decode_thumbnail_file(const std::vector<uint8_t>& file, int32_t pixel_format, Thumbnail* out);

// Produces one Thumbnail per requested time through `sink` (in ascending time
// order, `index` tells the request slot), none for times a partial file does not have. `cache` may be null (no disk cache).
ThumbnailOutcome generate_thumbnails(const ThumbnailRequest& request, ac::cache::CacheManager* cache,
                                     const ac::core::CancelToken& cancel,
                                     const std::function<void(Thumbnail&&)>& sink,
                                     const std::function<void(double)>& progress);

}  // namespace ac::media
