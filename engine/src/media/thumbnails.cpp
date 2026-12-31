#include "media/thumbnails.h"

#include <algorithm>
#include <cmath>
#include <cstring>
#include <filesystem>
#include <numeric>
#include <thread>

#include <zlib-ng.h>

#include "cache/cache_manager.h"
#include "media/fingerprint.h"
#include "media/partial_file.h"
#include "persist/file_io.h"

#if defined(AC_HAVE_FFMPEG)
#include "media/decoder.h"
extern "C" {
#include <libswscale/swscale.h>
}
#endif

namespace ac::media {

namespace fs = std::filesystem;

namespace {

constexpr uint32_t kThumbMagic = 0x48544341;  // "ACTH" little-endian
constexpr uint16_t kThumbVersion = 1;
constexpr size_t kThumbHeader = 24;

void put_u16(std::vector<uint8_t>& o, uint16_t v) {
  o.push_back(static_cast<uint8_t>(v));
  o.push_back(static_cast<uint8_t>(v >> 8));
}
void put_u32(std::vector<uint8_t>& o, uint32_t v) {
  for (int i = 0; i < 4; ++i) o.push_back(static_cast<uint8_t>(v >> (8 * i)));
}
void put_u64(std::vector<uint8_t>& o, uint64_t v) {
  for (int i = 0; i < 8; ++i) o.push_back(static_cast<uint8_t>(v >> (8 * i)));
}
uint64_t get_le(const uint8_t* p, int n) {
  uint64_t v = 0;
  for (int i = n - 1; i >= 0; --i) v = (v << 8) | p[i];
  return v;
}

}  // namespace

void fit_into(int32_t w, int32_t h, int32_t max_w, int32_t max_h, int32_t* out_w, int32_t* out_h) {
  w = std::max(1, w);
  h = std::max(1, h);
  const double s = std::min({1.0, static_cast<double>(max_w) / w, static_cast<double>(max_h) / h});
  *out_w = std::max(1, static_cast<int32_t>(std::lround(w * s)));
  *out_h = std::max(1, static_cast<int32_t>(std::lround(h * s)));
  *out_w = std::min(*out_w, std::max(1, max_w));
  *out_h = std::min(*out_h, std::max(1, max_h));
}

std::vector<uint8_t> rotate_rgba(const std::vector<uint8_t>& src, int32_t w, int32_t h, int rotation,
                                 int32_t* out_w, int32_t* out_h) {
  const bool swap = rotation == 90 || rotation == 270;
  *out_w = swap ? h : w;
  *out_h = swap ? w : h;
  if (rotation != 90 && rotation != 180 && rotation != 270) return src;
  std::vector<uint8_t> dst(src.size());
  const auto* s = reinterpret_cast<const uint32_t*>(src.data());
  auto* d = reinterpret_cast<uint32_t*>(dst.data());
  const int32_t ow = *out_w;
  for (int32_t y = 0; y < h; ++y) {
    for (int32_t x = 0; x < w; ++x) {
      int32_t nx = x, ny = y;
      if (rotation == 90) {
        nx = h - 1 - y;
        ny = x;
      } else if (rotation == 180) {
        nx = w - 1 - x;
        ny = h - 1 - y;
      } else {
        nx = y;
        ny = w - 1 - x;
      }
      d[static_cast<size_t>(ny) * ow + nx] = s[static_cast<size_t>(y) * w + x];
    }
  }
  return dst;
}

std::vector<uint8_t> encode_thumbnail_file(const Thumbnail& t, int32_t pixel_format) {
  std::vector<uint8_t> out;
  const size_t bound = zng_compressBound(t.pixels.size());
  out.reserve(kThumbHeader + bound);
  put_u32(out, kThumbMagic);
  put_u16(out, kThumbVersion);
  put_u16(out, static_cast<uint16_t>(pixel_format));
  put_u32(out, static_cast<uint32_t>(t.width));
  put_u32(out, static_cast<uint32_t>(t.height));
  put_u64(out, static_cast<uint64_t>(t.time_fl));
  out.resize(kThumbHeader + bound);
  size_t len = bound;
  if (zng_compress2(out.data() + kThumbHeader, &len, t.pixels.data(), t.pixels.size(), 1) != Z_OK) return {};
  out.resize(kThumbHeader + len);
  return out;
}

bool decode_thumbnail_file(const std::vector<uint8_t>& f, int32_t pixel_format, Thumbnail* out) {
  if (f.size() < kThumbHeader || get_le(f.data(), 4) != kThumbMagic || get_le(f.data() + 4, 2) != kThumbVersion ||
      static_cast<int32_t>(get_le(f.data() + 6, 2)) != pixel_format) {
    return false;
  }
  const auto w = static_cast<int32_t>(get_le(f.data() + 8, 4));
  const auto h = static_cast<int32_t>(get_le(f.data() + 12, 4));
  if (w <= 0 || h <= 0 || w > 16384 || h > 16384) return false;
  out->width = w;
  out->height = h;
  out->stride = w * 4;
  out->time_fl = static_cast<int64_t>(get_le(f.data() + 16, 8));
  out->pixels.resize(static_cast<size_t>(w) * h * 4);
  size_t len = out->pixels.size();
  if (zng_uncompress(out->pixels.data(), &len, f.data() + kThumbHeader, f.size() - kThumbHeader) != Z_OK ||
      len != out->pixels.size()) {
    return false;
  }
  return true;
}

#if defined(AC_HAVE_FFMPEG)

namespace {

constexpr uint32_t kIndexMagic = 0x494B4341;  // "ACKI"

std::string encode_index(const KeyframeIndex& idx) {
  std::vector<uint8_t> o;
  put_u32(o, kIndexMagic);
  put_u32(o, 1);
  put_u32(o, static_cast<uint32_t>(idx.entries.size()));
  put_u32(o, idx.from_container_index ? 1u : 0u);
  for (const auto& e : idx.entries) {
    put_u64(o, static_cast<uint64_t>(e.time_fl));
    put_u64(o, static_cast<uint64_t>(e.pos));
  }
  return std::string(o.begin(), o.end());
}

bool decode_index(const std::string& s, KeyframeIndex* idx) {
  const auto* p = reinterpret_cast<const uint8_t*>(s.data());
  if (s.size() < 16 || get_le(p, 4) != kIndexMagic || get_le(p + 4, 4) != 1) return false;
  const uint64_t n = get_le(p + 8, 4);
  if (s.size() != 16 + n * 16) return false;
  idx->from_container_index = get_le(p + 12, 4) != 0;
  idx->entries.resize(n);
  for (uint64_t i = 0; i < n; ++i) {
    idx->entries[i].time_fl = static_cast<int64_t>(get_le(p + 16 + i * 16, 8));
    idx->entries[i].pos = static_cast<int64_t>(get_le(p + 24 + i * 16, 8));
  }
  return true;
}

bool write_atomic(const fs::path& target, const void* data, size_t len) {
  std::error_code ec;
  fs::create_directories(target.parent_path(), ec);
  const fs::path tmp = target.parent_path() / (target.filename().u8string() + ".part");
#if defined(_WIN32)
  std::FILE* f = _wfopen(tmp.c_str(), L"wb");
#else
  std::FILE* f = std::fopen(tmp.c_str(), "wb");
#endif
  if (f == nullptr) return false;
  const bool ok = std::fwrite(data, 1, len, f) == len;
  std::fclose(f);
  if (!ok || !ac::persist::rename_over(tmp, target).ok()) {
    fs::remove(tmp, ec);
    return false;
  }
  return true;
}

std::vector<uint8_t> read_all(const fs::path& p) {
  std::string s;
  if (!ac::persist::read_file(p, &s).ok()) return {};
  return std::vector<uint8_t>(s.begin(), s.end());
}

// Keyframe index: from the cache, else built (container index or packet scan) and cached.
ac_result keyframes_for(const std::string& path, const fs::path& media_dir, const ac::core::CancelToken& cancel,
                        KeyframeIndex* idx, std::string* msg) {
  const fs::path file = media_dir.empty() ? fs::path() : media_dir / "index.bin";
  if (!file.empty()) {
    std::string s;
    if (ac::persist::read_file(file, &s).ok() && decode_index(s, idx) && !idx->entries.empty()) return AC_OK;
  }
  const ac_result rc = build_keyframe_index(path, cancel, idx, msg);
  if (rc == AC_OK && !file.empty() && !idx->entries.empty()) {
    const std::string s = encode_index(*idx);
    write_atomic(file, s.data(), s.size());
  }
  return rc;
}

struct SwsFree {
  void operator()(SwsContext* c) const noexcept { sws_freeContext(c); }
};

class Converter {
 public:
  // Converts a decoded frame to a packed 4-byte image fitting the box, rotated.
  bool convert(const AVFrame* f, int rotation, int32_t max_w, int32_t max_h, int32_t pixel_format, Thumbnail* out) {
    int32_t dw = f->width;
    int32_t dh = f->height;
    if (f->sample_aspect_ratio.num > 0 && f->sample_aspect_ratio.den > 0) {
      dw = static_cast<int32_t>(std::lround(dw * av_q2d(f->sample_aspect_ratio)));
    }
    const bool swap = rotation == 90 || rotation == 270;
    int32_t ow = 0, oh = 0;
    if (swap) {
      fit_into(dh, dw, max_w, max_h, &oh, &ow);  // box applies after rotation
    } else {
      fit_into(dw, dh, max_w, max_h, &ow, &oh);
    }
    const AVPixelFormat dst = pixel_format == AC_PIXEL_BGRA8 ? AV_PIX_FMT_BGRA : AV_PIX_FMT_RGBA;
    sws_.reset(sws_getCachedContext(sws_.release(), f->width, f->height, static_cast<AVPixelFormat>(f->format),
                                    ow, oh, dst, SWS_AREA, nullptr, nullptr, nullptr));
    if (!sws_) return false;
    std::vector<uint8_t> px(static_cast<size_t>(ow) * oh * 4);
    uint8_t* dst_planes[4] = {px.data(), nullptr, nullptr, nullptr};
    const int dst_stride[4] = {ow * 4, 0, 0, 0};
    if (sws_scale(sws_.get(), f->data, f->linesize, 0, f->height, dst_planes, dst_stride) != oh) return false;
    int32_t rw = ow, rh = oh;
    out->pixels = rotate_rgba(px, ow, oh, rotation, &rw, &rh);
    out->width = rw;
    out->height = rh;
    out->stride = rw * 4;
    return true;
  }

 private:
  std::unique_ptr<SwsContext, SwsFree> sws_;
};

int64_t keyframe_at_or_before(const KeyframeIndex& idx, int64_t t) {
  auto it = std::upper_bound(idx.entries.begin(), idx.entries.end(), t,
                             [](int64_t v, const KeyframeEntry& e) { return v < e.time_fl; });
  if (it == idx.entries.begin()) return idx.entries.empty() ? 0 : idx.entries.front().time_fl;
  return std::prev(it)->time_fl;
}

}  // namespace

// 960×960, the largest picture of the panels.
constexpr int64_t kMaxCachedPixels = 960 * 960;

ThumbnailOutcome generate_thumbnails(const ThumbnailRequest& req, ac::cache::CacheManager* cache,
                                     const ac::core::CancelToken& cancel,
                                     const std::function<void(Thumbnail&&)>& sink,
                                     const std::function<void(double)>& progress) {
  ThumbnailOutcome out;
  const auto fail = [&](ac_result code, std::string m) {
    out.code = code;
    out.message = std::move(m);
    return out;
  };
  std::error_code ec;
  const fs::path file = fs::u8path(req.locator);
  if (!fs::is_regular_file(file, ec)) return fail(AC_ERR_NOT_FOUND, "file not found: " + req.locator);

  // Software decode: small images, frequent seeks (BE-2: SW beats D3D11VA here).
  std::unique_ptr<VideoDecoder> dec;
  std::string msg;
  DecoderOptions opts;
  opts.prefer_hw = false;
  // An exact frame may be hundreds of frames after its keyframe (6 s of 60 fps
  // in live recordings) and somebody waits for it; a strip runs behind.
  opts.threads = req.accurate ? static_cast<int>(std::clamp(std::thread::hardware_concurrency(), 2u, 8u)) : 2;
  ac_result rc = VideoDecoder::open(req.locator, opts, &dec, &msg);
  if (rc != AC_OK) return fail(rc, msg);

  const int64_t duration = media_duration_fl(dec->format_context());
  const int rotation = stream_rotation(dec->stream());
  fs::path media_dir;
  std::string fingerprint;
  if (cache != nullptr) {
    const FingerprintResult fp = media_fingerprint(file, duration);
    if (fp.code == AC_OK) {
      fingerprint = cache_key(file, fp.value);
      media_dir = cache->media_dir(fingerprint);
    }
  }
  ac::cache::PinGuard pin(media_dir.empty() ? nullptr : cache, fingerprint);

  KeyframeIndex idx;
  rc = keyframes_for(req.locator, media_dir, cancel, &idx, &msg);
  if (rc != AC_OK) return fail(rc, msg);

  const char* fmt_name = req.pixel_format == AC_PIXEL_BGRA8 ? "bgra" : "rgba";
  const fs::path thumbs_dir =
      media_dir.empty() ? fs::path()
                        : media_dir / "thumbs" /
                              (std::to_string(req.max_width) + "x" + std::to_string(req.max_height) + "_" + fmt_name);

  std::vector<int32_t> order(req.times.size());
  std::iota(order.begin(), order.end(), 0);
  bool partial = false;
  PartialInfo part;
  if (is_partial_file(file) && read_partial_info(file, &partial, &part).ok() && partial) {
    order.erase(std::remove_if(order.begin(), order.end(), [&](int32_t i) {
                  const int64_t t = std::max<int64_t>(0, req.times[i]);
                  return std::none_of(part.ranges.begin(), part.ranges.end(), [&](const TimeRange& r) {
                    return (t >= r.start_fl && t < r.end_fl) || (r.end_fl == part.duration_fl && t >= r.end_fl);
                  });
                }), order.end());
  }
  std::stable_sort(order.begin(), order.end(), [&](int32_t a, int32_t b) { return req.times[a] < req.times[b]; });

  Converter conv;
  FramePtr held(av_frame_alloc());
  if (!held) return fail(AC_ERR_NO_MEMORY, "out of memory");
  int64_t last_target = -1;  // decoder position (exact mode): time of `held`, -1 = needs seek
  int64_t last_kf = -1;
  Thumbnail last;            // re-sent when the same keyframe repeats
  int64_t last_key = -1;
  bool have_last = false;

  for (size_t n = 0; n < order.size(); ++n) {
    if (cancel.cancelled()) return fail(AC_ERR_CANCELLED, "cancelled");
    const int32_t i = order[n];
    const int64_t t = std::max<int64_t>(0, req.times[i]);
    const int64_t kf = keyframe_at_or_before(idx, t);
    const bool exact = req.accurate && duration > 0;
    const int64_t key = exact ? t : kf;
    const std::string name = std::string(exact ? "a" : "k") + std::to_string(key) + ".thz";

    Thumbnail th;
    bool ok = false;
    if (have_last && !exact && key == last_key) {
      th = last;  // same keyframe as the previous request
      ok = true;
    }
    if (!ok && !thumbs_dir.empty()) {
      ok = decode_thumbnail_file(read_all(thumbs_dir / name), req.pixel_format, &th);
      if (ok) {
        th.from_cache = true;
        ++out.cache_hits;
      }
    }
    if (!ok) {
      // Exact mode keeps decoding forward when the target lies in the same GOP
      // past the current position; otherwise seek to the keyframe.
      const bool continue_forward = exact && last_target >= 0 && kf == last_kf && t >= last_target;
      if (!continue_forward) {
        rc = dec->seek(kf, &msg);
        if (rc != AC_OK) return fail(rc, msg);
        av_frame_unref(held.get());
        last_target = -1;
      }
      last_kf = kf;
      int64_t held_time = last_target;
      for (;;) {
        if (cancel.cancelled()) return fail(AC_ERR_CANCELLED, "cancelled");
        if (!exact && held->buf[0] != nullptr) break;  // keyframe mode: first frame after seek
        const VideoDecoder::Status s = dec->next(&msg);
        if (s == VideoDecoder::Status::Error) return fail(AC_ERR_DECODER, msg);
        if (s == VideoDecoder::Status::End) break;
        if (exact && dec->frame_time_fl() > t && held->buf[0] != nullptr) {
          // The held frame covers t; keep the new one for the next request.
          FramePtr next(av_frame_alloc());
          if (!next || av_frame_ref(next.get(), dec->frame()) < 0) return fail(AC_ERR_NO_MEMORY, "out of memory");
          if (!conv.convert(held.get(), rotation, req.max_width, req.max_height, req.pixel_format, &th)) {
            return fail(AC_ERR_DECODER, "scale failed");
          }
          th.time_fl = held_time;
          ok = true;
          held = std::move(next);
          held_time = dec->frame_time_fl();
          break;
        }
        av_frame_unref(held.get());
        if (av_frame_ref(held.get(), dec->frame()) < 0) return fail(AC_ERR_NO_MEMORY, "out of memory");
        held_time = dec->frame_time_fl();
      }
      if (!ok) {
        if (held->buf[0] == nullptr) return fail(AC_ERR_DECODER, "no frame decoded at requested time");
        if (!conv.convert(held.get(), rotation, req.max_width, req.max_height, req.pixel_format, &th)) {
          return fail(AC_ERR_DECODER, "scale failed");
        }
        th.time_fl = held_time;
        ok = true;
        if (!exact) av_frame_unref(held.get());
      }
      last_target = exact ? held_time : -1;
      // Whole pictures are asked for once: not worth packing and keeping.
      if (!thumbs_dir.empty() && static_cast<int64_t>(th.width) * th.height <= kMaxCachedPixels) {
        const std::vector<uint8_t> bytes = encode_thumbnail_file(th, req.pixel_format);
        if (!bytes.empty()) write_atomic(thumbs_dir / name, bytes.data(), bytes.size());
      }
    }
    have_last = !exact;
    if (have_last) {
      last = th;
      last_key = key;
    }
    th.index = i;
    th.stride = th.width * 4;
    ++out.produced;
    sink(std::move(th));
    if (progress) progress(static_cast<double>(n + 1) / static_cast<double>(order.size()));
  }
  return out;
}

#else  // !AC_HAVE_FFMPEG

ThumbnailOutcome generate_thumbnails(const ThumbnailRequest&, ac::cache::CacheManager*, const ac::core::CancelToken&,
                                     const std::function<void(Thumbnail&&)>&, const std::function<void(double)>&) {
  ThumbnailOutcome o;
  o.code = AC_ERR_NOT_IMPLEMENTED;
  o.message = "engine built without FFmpeg";
  return o;
}

#endif

}  // namespace ac::media
