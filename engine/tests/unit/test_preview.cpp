// BE-6: preview on the GPU — offscreen render, pixel checks,
// shared-frame interop as Flutter would open it.
#include <gtest/gtest.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cmath>
#include <condition_variable>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <filesystem>
#include <mutex>
#include <random>
#include <string>
#include <thread>
#include <vector>

#include <nlohmann/json.hpp>

#include "api/preview_internal.h"
#include "autocut_engine.h"
#include "core/flicks.h"
#include "text/text_layer.h"

#if defined(AC_HAVE_GPU)
#if defined(_WIN32)
#include <d3d11.h>
#include <wrl/client.h>
#elif defined(__APPLE__)
#include <CoreVideo/CoreVideo.h>
#endif

#include "gfx/compositor.h"
#include "media/decoder.h"
extern "C" {
#include <libswscale/swscale.h>
}
#endif

using namespace std::chrono_literals;
namespace fs = std::filesystem;
using Json = nlohmann::json;

namespace {

constexpr int64_t S = ac::core::kFlicksPerSecond;

std::string fixture(const char* name) {
  return (fs::u8path(AC_TEST_FIXTURES_DIR) / "media" / name).u8string();
}

struct FrameSignal {
  std::mutex m;
  std::condition_variable cv;
  int64_t count = 0;
  int64_t last_time = -1;
};

void on_frame(void* ud, int64_t t) {
  auto* s = static_cast<FrameSignal*>(ud);
  std::lock_guard<std::mutex> lock(s->m);
  ++s->count;
  s->last_time = t;
  s->cv.notify_all();
}

class PreviewTest : public ::testing::Test {
 protected:
  void SetUp() override {
    std::random_device rd;
    root_ = fs::temp_directory_path() / fs::u8path(u8"autocut_preview_xem_tr\u01B0\u1EDBc_" + std::to_string(rd()));
    fs::create_directories(root_);
    const std::string app = (root_ / "app").u8string(), cache = (root_ / "cache").u8string(),
                      temp = (root_ / "temp").u8string();
    ac_engine_config c;
    std::memset(&c, 0, sizeof(c));
    c.struct_size = sizeof(c);
    c.app_data_dir = app.c_str();
    c.cache_dir = cache.c_str();
    c.temp_dir = temp.c_str();
    c.log_level = AC_LOG_WARN;
    c.max_worker_threads = 2;
    ASSERT_EQ(ac_engine_create(&c, &engine_), AC_OK) << ac_last_error_message();
  }
  void TearDown() override {
    for (ac_preview* p : previews_) ac_preview_destroy(p);
    if (project_ != nullptr) ac_project_close(project_);
    if (engine_ != nullptr) ac_engine_destroy(engine_);
    std::error_code ec;
    fs::remove_all(root_, ec);
  }

  Json exec(const Json& cmd) {
    char* out = nullptr;
    EXPECT_EQ(ac_project_execute(project_, cmd.dump().c_str(), &out), AC_OK) << ac_last_error_message() << cmd.dump();
    Json j = out != nullptr ? Json::parse(out) : Json();
    ac_string_free(out);
    return j;
  }

  // Project (aspect) with one clip of `media` on the main track; returns the clip id.
  std::string make_project(const char* aspect, const std::string& media, const Json& probe) {
    const Json init = {{"name", "p"}, {"aspect", aspect}, {"fps", {{"num", 30}, {"den", 1}}}};
    EXPECT_EQ(ac_project_create(engine_, (root_ / "proj").u8string().c_str(), init.dump().c_str(), &project_), AC_OK)
        << ac_last_error_message();
    const Json m = exec({{"cmd", "media.add"}, {"locator", media}, {"probe", probe}});
    return exec({{"cmd", "clip.insert"}, {"mediaId", m["mediaId"]}})["clipId"];
  }

  ac_preview* make_preview(FrameSignal* sig) {
    ac_preview_config cfg;
    std::memset(&cfg, 0, sizeof(cfg));
    cfg.struct_size = sizeof(cfg);
    ac_preview* p = nullptr;
    EXPECT_EQ(ac_preview_create(project_, &cfg, &p), AC_OK) << ac_last_error_message();
    if (p != nullptr) {
      previews_.push_back(p);
      EXPECT_EQ(ac_preview_set_frame_ready_callback(p, &on_frame, sig), AC_OK);
    }
    return p;
  }

  static bool set_output(ac_preview* p, int32_t kind, int w, int h) {
    ac_output_target t;
    std::memset(&t, 0, sizeof(t));
    t.struct_size = sizeof(t);
    t.kind = kind;
    t.width = w;
    t.height = h;
    return ac_preview_set_output(p, &t) == AC_OK;
  }

  // Seeks and waits for the frame; returns the RGBA image.
  std::vector<uint8_t> render_at(ac_preview* p, FrameSignal* sig, int64_t t, int w, int h) {
    // Let automatic re-renders of earlier edits (BE-7) finish first, so the
    // frame awaited below is the one rendered after this seek.
    int64_t before = -1;
    for (;;) {
      {
        std::lock_guard<std::mutex> lock(sig->m);
        if (sig->count == before) break;
        before = sig->count;
      }
      std::this_thread::sleep_for(40ms);
    }
    EXPECT_EQ(ac_preview_seek(p, t, AC_SEEK_EXACT), AC_OK);
    std::unique_lock<std::mutex> lock(sig->m);
    const bool ok = sig->cv.wait_for(lock, 10s, [&] { return sig->count > before && sig->last_time == t; });
    EXPECT_TRUE(ok) << "no frame for t=" << t;
    // A render already in flight (older document) may have produced that
    // frame: the seek guarantees one more render, so wait until frames stop.
    for (int64_t seen = -1; sig->count != seen;) {
      seen = sig->count;
      sig->cv.wait_for(lock, 60ms, [&] { return sig->count != seen; });
    }
    lock.unlock();
    std::vector<uint8_t> px(static_cast<size_t>(w) * h * 4);
    EXPECT_EQ(ac_preview_read_pixels(p, px.data(), w * 4, w, h), AC_OK) << ac_last_error_message();
    return px;
  }

  Json probe(const std::string& path) {
    ac_task_id task = 0;
    EXPECT_EQ(ac_media_probe_start(engine_, path.c_str(), &task), AC_OK);
    const auto deadline = std::chrono::steady_clock::now() + 10s;
    while (std::chrono::steady_clock::now() < deadline) {
      ac_event ev;
      if (ac_engine_poll_event(engine_, &ev) == 1) {
        Json j;
        const bool done = ev.task_id == task && ev.type == AC_EVENT_TASK_COMPLETED;
        if (done) j = Json::parse(ev.json);
        ac_event_dispose(&ev);
        if (done) return j;
      } else {
        std::this_thread::sleep_for(1ms);
      }
    }
    ADD_FAILURE() << "probe timeout";
    return Json();
  }

  // Frame callbacks may still fire until the preview is destroyed (BE-7
  // re-renders on document changes): signals live as long as the fixture.
  FrameSignal& new_signal() { return signals_.emplace_back(); }

  std::deque<FrameSignal> signals_;  // destroyed after TearDown
  fs::path root_;
  ac_engine* engine_ = nullptr;
  ac_project* project_ = nullptr;
  std::vector<ac_preview*> previews_;
};

// Mean absolute difference per channel (RGB) over rows [y0, y1).
double mad(const std::vector<uint8_t>& a, const std::vector<uint8_t>& b, int w, int y0, int y1, int x0 = 0,
           int x1 = -1) {
  if (x1 < 0) x1 = w;
  double sum = 0;
  int64_t n = 0;
  for (int y = y0; y < y1; ++y) {
    for (int x = x0; x < x1; ++x) {
      for (int c = 0; c < 3; ++c) {
        const size_t i = (static_cast<size_t>(y) * w + x) * 4 + c;
        sum += std::abs(static_cast<int>(a[i]) - static_cast<int>(b[i]));
        ++n;
      }
    }
  }
  return n > 0 ? sum / n : 0.0;
}

double mean_luma(const std::vector<uint8_t>& a, int w, int y0, int y1) {
  double sum = 0;
  int64_t n = 0;
  for (int y = y0; y < y1; ++y) {
    for (int x = 0; x < w; ++x) {
      const size_t i = (static_cast<size_t>(y) * w + x) * 4;
      sum += (a[i] + a[i + 1] + a[i + 2]) / 3.0;
      ++n;
    }
  }
  return n > 0 ? sum / n : 0.0;
}

}  // namespace

#if !defined(AC_HAVE_GPU)

TEST_F(PreviewTest, NotAvailableOnThisBuild) {
  ASSERT_EQ(ac_project_create(engine_, (root_ / "proj").u8string().c_str(),
                              R"({"name":"p","aspect":"9:16","fps":{"num":30,"den":1}})", &project_),
            AC_OK);
  ac_preview_config cfg;
  std::memset(&cfg, 0, sizeof(cfg));
  cfg.struct_size = sizeof(cfg);
  ac_preview* p = reinterpret_cast<ac_preview*>(0x1);
  EXPECT_EQ(ac_preview_create(project_, &cfg, &p), AC_ERR_NOT_IMPLEMENTED);
  EXPECT_EQ(p, nullptr);
  EXPECT_NE(std::string(ac_last_error_message()).find("BE-6"), std::string::npos);
}

#else

namespace {

// Reference: the frame at `t` decoded in software and scaled with swscale.
std::vector<uint8_t> reference_frame(const std::string& path, int64_t t, int w, int h) {
  std::unique_ptr<ac::media::VideoDecoder> d;
  std::string msg;
  ac::media::DecoderOptions o;
  o.prefer_hw = false;
  EXPECT_EQ(ac::media::VideoDecoder::open(path, o, &d, &msg), AC_OK) << msg;
  EXPECT_EQ(d->seek(t, &msg), AC_OK);
  ac::media::FramePtr held(av_frame_alloc());
  while (d->next(&msg) == ac::media::VideoDecoder::Status::Frame) {
    if (d->frame_time_fl() > t) break;
    av_frame_unref(held.get());
    av_frame_ref(held.get(), d->frame());
  }
  std::vector<uint8_t> out(static_cast<size_t>(w) * h * 4);
  SwsContext* s = sws_getContext(held->width, held->height, static_cast<AVPixelFormat>(held->format), w, h,
                                 AV_PIX_FMT_RGBA, SWS_BILINEAR, nullptr, nullptr, nullptr);
  uint8_t* planes[4] = {out.data(), nullptr, nullptr, nullptr};
  const int strides[4] = {w * 4, 0, 0, 0};
  sws_scale(s, held->data, held->linesize, 0, held->height, planes, strides);
  sws_freeContext(s);
  return out;
}

}  // namespace

TEST_F(PreviewTest, RendersFitLetterboxAndMatchesSoftwareReference) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  make_project("9:16", v, probe(v));
  FrameSignal& sig = new_signal();
  ac_preview* p = make_preview(&sig);
  ASSERT_NE(p, nullptr);
  ASSERT_TRUE(set_output(p, AC_OUTPUT_CPU_RGBA, 270, 480));
  const auto img = render_at(p, &sig, S, 270, 480);
  std::printf("[ preview ] adapter: %s\n", ac::api::preview_adapter_name(p));

  // 320x180 fitted into 270x480: 270x151.9 centred -> rows 164..316 hold video.
  EXPECT_LT(mean_luma(img, 270, 0, 160), 1.0);    // black above
  EXPECT_LT(mean_luma(img, 270, 322, 480), 1.0);  // black below
  EXPECT_GT(mean_luma(img, 270, 170, 310), 20.0);
  const auto ref = reference_frame(v, S, 270, 152);
  std::vector<uint8_t> crop(img.begin() + 164 * 270 * 4, img.begin() + (164 + 152) * 270 * 4);
  const double d = mad(crop, ref, 270, 4, 148, 4, 266);
  std::printf("[ preview ] GPU vs swscale reference: mean abs diff %.2f / 255\n", d);
  EXPECT_LT(d, 12.0);
  EXPECT_EQ(ac_preview_get_position(p), S);
  EXPECT_EQ(ac_preview_get_state(p), AC_PLAYBACK_PAUSED);
}

TEST_F(PreviewTest, HardwareAndSoftwareDecodeRenderTheSame) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  const Json pr = probe(v);
  make_project("16:9", v, pr);
  FrameSignal& s1 = new_signal();
  FrameSignal& s2 = new_signal();
  ac_preview* hw = make_preview(&s1);
  ac_preview* sw = make_preview(&s2);
  ac::api::preview_force_software_decode(sw, true);
  ASSERT_TRUE(set_output(hw, AC_OUTPUT_CPU_RGBA, 320, 180));
  ASSERT_TRUE(set_output(sw, AC_OUTPUT_CPU_RGBA, 320, 180));
  for (int64_t t : {int64_t{0}, S / 2 + S / 30, 3 * S / 2}) {
    const auto a = render_at(hw, &s1, t, 320, 180);
    const auto b = render_at(sw, &s2, t, 320, 180);
    EXPECT_LT(mad(a, b, 320, 0, 180), 3.0) << "t=" << t;
  }
  ac_preview_stats st;
  std::memset(&st, 0, sizeof(st));
  st.struct_size = sizeof(st);
  ASSERT_EQ(ac_preview_get_stats(hw, &st), AC_OK);
  EXPECT_GE(st.frames_presented, 3);  // + re-renders on document changes (media status) since BE-7
  if (pr["video"]["hwDecodable"].get<bool>()) EXPECT_EQ(st.hw_decode_active, 1);
  ASSERT_EQ(ac_preview_get_stats(sw, &st), AC_OK);
  EXPECT_EQ(st.hw_decode_active, 0);
}

TEST_F(PreviewTest, TransformsMoveTheImage) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  const std::string clip = make_project("16:9", v, probe(v));
  FrameSignal& sig = new_signal();
  ac_preview* p = make_preview(&sig);
  ASSERT_TRUE(set_output(p, AC_OUTPUT_CPU_RGBA, 320, 180));
  const auto full = render_at(p, &sig, S, 320, 180);
  EXPECT_GT(mean_luma(full, 320, 0, 20), 5.0);  // fit fills a 16:9 canvas

  exec({{"cmd", "clip.set_transform"}, {"clipId", clip}, {"scale", 0.5}, {"x", 0.25}, {"y", 0.0}});
  const auto moved = render_at(p, &sig, S, 320, 180);
  EXPECT_LT(mean_luma(moved, 320, 0, 40), 1.0);  // top quarter now black
  // Left half black, right half = the image at half size centred at x = 240.
  double left = 0;
  for (int y = 50; y < 130; ++y) {
    for (int x = 0; x < 150; ++x) left += moved[(static_cast<size_t>(y) * 320 + x) * 4];
  }
  EXPECT_LT(left / (80 * 150), 1.0);
  EXPECT_GT(mean_luma(moved, 320, 60, 120), 5.0);

  exec({{"cmd", "clip.reset_transform"}, {"clipId", clip}});
  exec({{"cmd", "clip.set_crop"}, {"clipId", clip}, {"rect", {{"x", 0.0}, {"y", 0.0}, {"w", 0.5}, {"h", 1.0}}}});
  const auto cropped = render_at(p, &sig, S, 320, 180);
  // Left half of the source (160x180) fitted: 160x180 centred -> columns 80..240.
  EXPECT_LT(mad(cropped, std::vector<uint8_t>(cropped.size(), 0), 320, 0, 180, 0, 75), 1.0);
  EXPECT_GT(mean_luma(cropped, 320, 0, 180), 5.0);
}

// F-064: every region comes from the same frame, at its place, with its
// corners and border.
TEST_F(PreviewTest, RegionLayoutPlacesPartsOfTheSameFrame) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  const std::string clip = make_project("16:9", v, probe(v));
  FrameSignal& sig = new_signal();
  ac_preview* p = make_preview(&sig);
  ASSERT_TRUE(set_output(p, AC_OUTPUT_CPU_RGBA, 320, 180));
  const auto full = render_at(p, &sig, S, 320, 180);
  const auto rect = [](double x, double y, double w, double h) { return Json{{"x", x}, {"y", y}, {"w", w}, {"h", h}}; };
  // The halves of the picture change places.
  exec({{"cmd", "layout.set"},
        {"clipId", clip},
        {"regions", Json::array({{{"src", rect(0, 0, 0.5, 1)}, {"box", rect(0.5, 0, 0.5, 1)}},
                                 {{"src", rect(0.5, 0, 0.5, 1)}, {"box", rect(0, 0, 0.5, 1)}}})}});
  const auto swapped = render_at(p, &sig, S, 320, 180);
  double diff = 0;
  for (int y = 0; y < 180; ++y)
    for (int x = 4; x < 156; ++x)
      for (int c = 0; c < 3; ++c) {
        const auto at = [&](const std::vector<uint8_t>& img, int px) {
          return static_cast<double>(img[(static_cast<size_t>(y) * 320 + px) * 4 + c]);
        };
        diff += std::fabs(at(swapped, x + 160) - at(full, x)) + std::fabs(at(swapped, x) - at(full, x + 160));
      }
  EXPECT_LT(diff / (180.0 * 152 * 6), 1.5);

  // One small layer: black around it, a red border, cut corners, hidden ones gone.
  exec({{"cmd", "layout.set"},
        {"clipId", clip},
        {"regions", Json::array({{{"src", rect(0, 0, 1, 1)}, {"box", rect(0, 0, 1, 1)}, {"hidden", true}},
                                 {{"src", rect(0.25, 0.25, 0.5, 0.5)}, {"box", rect(0.25, 0.25, 0.5, 0.5)},
                                  {"radius", 200}, {"border", 20}, {"borderColor", "#FF0000"}}})}});
  const auto one = render_at(p, &sig, S, 320, 180);  // box = 80..240 x 45..135, 6 canvas px = 1 px
  const auto rgb = [&](int x, int y) {
    const uint8_t* q = &one[(static_cast<size_t>(y) * 320 + x) * 4];
    return std::array<int, 3>{q[0], q[1], q[2]};
  };
  EXPECT_EQ(rgb(40, 90), (std::array<int, 3>{0, 0, 0}));
  EXPECT_EQ(rgb(81, 46), (std::array<int, 3>{0, 0, 0}));  // outside the round corner
  for (const auto& [x, y] : {std::pair{81, 90}, std::pair{238, 90}, std::pair{160, 46}, std::pair{160, 133}}) {
    EXPECT_GT(rgb(x, y)[0], 245) << x << "," << y;
    EXPECT_LT(rgb(x, y)[1], 10) << x << "," << y;
  }
  EXPECT_LT(std::abs(rgb(160, 90)[1] - full[(90u * 320 + 160) * 4 + 1]), 6);  // the middle is untouched

  exec({{"cmd", "layout.set"}, {"clipId", clip}, {"regions", Json::array()}});
  EXPECT_LT(mad(render_at(p, &sig, S, 320, 180), full, 320, 0, 180), 0.5);
}

// F-009: every timeline frame shows the source frame its speed asks for.
TEST_F(PreviewTest, SpeedShowsTheRightSourceFrame) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  const std::string clip = make_project("16:9", v, probe(v));
  FrameSignal& sig = new_signal();
  ac_preview* p = make_preview(&sig);
  ASSERT_TRUE(set_output(p, AC_OUTPUT_CPU_RGBA, 320, 180));
  const int64_t F = S / 30;
  const auto at20 = render_at(p, &sig, 20 * F, 320, 180);
  const auto at21 = render_at(p, &sig, 21 * F, 320, 180);
  ASSERT_GT(mad(at20, at21, 320, 0, 180), 0.05);  // the frames can be told apart
  exec({{"cmd", "clip.set_speed"}, {"clipIds", {clip}}, {"num", 1}, {"den", 2}});
  EXPECT_LT(mad(render_at(p, &sig, 40 * F, 320, 180), at20, 320, 0, 180), 0.01);
  EXPECT_LT(mad(render_at(p, &sig, 41 * F, 320, 180), at20, 320, 0, 180), 0.01);
  EXPECT_LT(mad(render_at(p, &sig, 42 * F, 320, 180), at21, 320, 0, 180), 0.01);
  exec({{"cmd", "clip.set_speed"}, {"clipIds", {clip}}, {"num", 4}, {"den", 1}});
  EXPECT_LT(mad(render_at(p, &sig, 5 * F, 320, 180), at20, 320, 0, 180), 0.01);
}

TEST_F(PreviewTest, SharedFrameIsReadableLikeFlutterDoes) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  make_project("9:16", v, probe(v));
  FrameSignal& sig = new_signal();
  ac_preview* p = make_preview(&sig);
  ac_native_frame f;
  std::memset(&f, 0, sizeof(f));
  f.struct_size = sizeof(f);
  EXPECT_EQ(ac_preview_acquire_frame(p, &f), AC_ERR_INVALID_STATE);  // no shared output yet
  ASSERT_TRUE(set_output(p, ac::gfx::kNativeOutput, 270, 480));
  const auto cpu = render_at(p, &sig, S / 2, 270, 480);
  ASSERT_EQ(ac_preview_acquire_frame(p, &f), AC_OK) << ac_last_error_message();
  EXPECT_EQ(f.width, 270);
  EXPECT_EQ(f.height, 480);
  EXPECT_EQ(f.frame_time, S / 2);
  ASSERT_NE(f.handle, nullptr);

#if defined(_WIN32)
  // A second device (Flutter's ANGLE device stand-in) opens the legacy shared handle.
  using Microsoft::WRL::ComPtr;
  ComPtr<ID3D11Device> dev;
  ComPtr<ID3D11DeviceContext> ctx;
  ASSERT_TRUE(SUCCEEDED(D3D11CreateDevice(nullptr, D3D_DRIVER_TYPE_HARDWARE, nullptr, D3D11_CREATE_DEVICE_BGRA_SUPPORT,
                                          nullptr, 0, D3D11_SDK_VERSION, &dev, nullptr, &ctx)));
  ComPtr<ID3D11Texture2D> shared;
  ASSERT_TRUE(SUCCEEDED(dev->OpenSharedResource(static_cast<HANDLE>(f.handle), IID_PPV_ARGS(&shared))));
  D3D11_TEXTURE2D_DESC d{};
  shared->GetDesc(&d);
  EXPECT_EQ(d.Format, DXGI_FORMAT_B8G8R8A8_UNORM);
  d.Usage = D3D11_USAGE_STAGING;
  d.BindFlags = 0;
  d.MiscFlags = 0;
  d.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
  ComPtr<ID3D11Texture2D> staging;
  ASSERT_TRUE(SUCCEEDED(dev->CreateTexture2D(&d, nullptr, &staging)));
  ctx->CopyResource(staging.Get(), shared.Get());
  D3D11_MAPPED_SUBRESOURCE m{};
  ASSERT_TRUE(SUCCEEDED(ctx->Map(staging.Get(), 0, D3D11_MAP_READ, 0, &m)));
  int mismatches = 0;
  for (int y = 0; y < 480; ++y) {
    const auto* row = static_cast<const uint8_t*>(m.pData) + static_cast<size_t>(y) * m.RowPitch;
    for (int x = 0; x < 270; ++x) {
      const size_t i = (static_cast<size_t>(y) * 270 + x) * 4;
      if (row[4 * x + 2] != cpu[i] || row[4 * x + 1] != cpu[i + 1] || row[4 * x] != cpu[i + 2]) ++mismatches;
    }
  }
  ctx->Unmap(staging.Get(), 0);
#else
  auto* buffer = static_cast<CVPixelBufferRef>(f.handle);
  EXPECT_EQ(CVPixelBufferGetPixelFormatType(buffer), kCVPixelFormatType_32BGRA);
  ASSERT_EQ(CVPixelBufferLockBaseAddress(buffer, kCVPixelBufferLock_ReadOnly), kCVReturnSuccess);
  int mismatches = 0;
  for (int y = 0; y < 480; ++y) {
    const auto* row = static_cast<const uint8_t*>(CVPixelBufferGetBaseAddress(buffer)) +
                      static_cast<size_t>(y) * CVPixelBufferGetBytesPerRow(buffer);
    for (int x = 0; x < 270; ++x) {
      const size_t i = (static_cast<size_t>(y) * 270 + x) * 4;
      if (row[4 * x + 2] != cpu[i] || row[4 * x + 1] != cpu[i + 1] || row[4 * x] != cpu[i + 2]) ++mismatches;
    }
  }
  CVPixelBufferUnlockBaseAddress(buffer, kCVPixelBufferLock_ReadOnly);
  CVPixelBufferRelease(buffer);
#endif
  EXPECT_EQ(mismatches, 0);

  // Held frames are not overwritten: render twice more, the first handle keeps its content.
  ac_native_frame f2;
  std::memset(&f2, 0, sizeof(f2));
  f2.struct_size = sizeof(f2);
  render_at(p, &sig, S, 270, 480);
  ASSERT_EQ(ac_preview_acquire_frame(p, &f2), AC_OK);
  EXPECT_NE(f2.frame_id, f.frame_id);
  EXPECT_NE(f2.handle, f.handle);
  render_at(p, &sig, 3 * S / 2, 270, 480);  // the third slot
#if defined(__APPLE__)
  CVPixelBufferRelease(static_cast<CVPixelBufferRef>(f2.handle));
#endif
  EXPECT_EQ(ac_preview_release_frame(p, f.frame_id), AC_OK);
  EXPECT_EQ(ac_preview_release_frame(p, f2.frame_id), AC_OK);
  EXPECT_EQ(ac_preview_release_frame(p, f2.frame_id), AC_ERR_NOT_FOUND);
}

TEST_F(PreviewTest, StepSeekAndProjectCloseOrder) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  make_project("9:16", v, probe(v));
  FrameSignal& sig = new_signal();
  ac_preview* p = make_preview(&sig);
  ASSERT_TRUE(set_output(p, AC_OUTPUT_CPU_RGBA, 90, 160));
  render_at(p, &sig, S / 3 + 5, 90, 160);
  EXPECT_EQ(ac_preview_step(p, 3), AC_OK);
  EXPECT_EQ(ac_preview_get_position(p), S / 3 + 3 * S / 30);  // snapped to frame 10, +3
  EXPECT_EQ(ac_preview_seek(p, 0, 7), AC_ERR_INVALID_ARGUMENT);
  // Wrong order (project closed first) must not crash: the preview goes inert.
  ASSERT_EQ(ac_project_close(project_), AC_OK);
  project_ = nullptr;
  EXPECT_EQ(ac_preview_seek(p, 0, AC_SEEK_EXACT), AC_ERR_INVALID_STATE);
}

namespace {

ac_preview* make_preview_cfg(ac_project* project, int32_t enable_audio) {
  ac_preview_config cfg;
  std::memset(&cfg, 0, sizeof(cfg));
  cfg.struct_size = sizeof(cfg);
  cfg.enable_audio = enable_audio;
  ac_preview* p = nullptr;
  EXPECT_EQ(ac_preview_create(project, &cfg, &p), AC_OK) << ac_last_error_message();
  return p;
}

bool wait_state(ac_preview* p, int32_t state, std::chrono::milliseconds timeout) {
  const auto deadline = std::chrono::steady_clock::now() + timeout;
  while (std::chrono::steady_clock::now() < deadline) {
    if (ac_preview_get_state(p) == state) return true;
    std::this_thread::sleep_for(2ms);
  }
  return false;
}

// PLAYBACK_STATE events (state, position) drained from the engine queue.
std::vector<std::pair<int64_t, int64_t>> drain_playback_events(ac_engine* engine) {
  std::vector<std::pair<int64_t, int64_t>> out;
  ac_event ev;
  while (ac_engine_poll_event(engine, &ev) == 1) {
    if (ev.type == AC_EVENT_PLAYBACK_STATE) out.emplace_back(ev.value_i64, ev.value2_i64);
    ac_event_dispose(&ev);
  }
  return out;
}

}  // namespace

TEST_F(PreviewTest, PlaybackWallClockPauseAndRate) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  make_project("16:9", v, probe(v));
  ac_preview* p = make_preview_cfg(project_, 0);
  previews_.push_back(p);
  FrameSignal& sig = new_signal();
  ASSERT_EQ(ac_preview_set_frame_ready_callback(p, &on_frame, &sig), AC_OK);
  ASSERT_TRUE(set_output(p, AC_OUTPUT_CPU_RGBA, 160, 90));
  render_at(p, &sig, 0, 160, 90);
  drain_playback_events(engine_);
  ASSERT_EQ(ac_preview_reset_stats(p), AC_OK);

  const auto secs_since = [](std::chrono::steady_clock::time_point t0) {
    return std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
  };
  auto t0 = std::chrono::steady_clock::now();
  ASSERT_EQ(ac_preview_play(p), AC_OK);
  EXPECT_EQ(ac_preview_get_state(p), AC_PLAYBACK_PLAYING);  // wall clock: no buffering
  std::this_thread::sleep_for(500ms);
  const double wall1 = secs_since(t0);
  const int64_t at = ac_preview_get_position(p);
  EXPECT_NEAR(static_cast<double>(at) / S, wall1, 0.15);
  ASSERT_EQ(ac_preview_pause(p), AC_OK);
  EXPECT_EQ(ac_preview_get_state(p), AC_PLAYBACK_PAUSED);
  const int64_t paused = ac_preview_get_position(p);
  std::this_thread::sleep_for(80ms);
  EXPECT_EQ(ac_preview_get_position(p), paused);
  ac_preview_stats st;
  std::memset(&st, 0, sizeof(st));
  st.struct_size = sizeof(st);
  ASSERT_EQ(ac_preview_get_stats(p, &st), AC_OK);
  std::printf("[ info ] wall clock 0.5 s: presented %lld, dropped %lld, av offset %.1f ms, render p95 %.2f ms\n",
              static_cast<long long>(st.frames_presented), static_cast<long long>(st.frames_dropped), st.av_offset_ms,
              st.render_ms_p95);
  EXPECT_GE(st.frames_presented, 10);  // ~15 frames at 30 fps
  EXPECT_LE(st.frames_dropped, 5);
  EXPECT_LT(std::fabs(st.av_offset_ms), 50.0);
  const auto evs = drain_playback_events(engine_);
  ASSERT_EQ(evs.size(), 2u);
  EXPECT_EQ(evs[0].first, AC_PLAYBACK_PLAYING);
  EXPECT_EQ(evs[1].first, AC_PLAYBACK_PAUSED);
  EXPECT_EQ(evs[1].second, paused);

  EXPECT_EQ(ac_preview_set_rate(p, 0.0), AC_ERR_INVALID_ARGUMENT);
  ASSERT_EQ(ac_preview_set_rate(p, 2.0), AC_OK);
  t0 = std::chrono::steady_clock::now();
  ASSERT_EQ(ac_preview_play(p), AC_OK);
  std::this_thread::sleep_for(250ms);
  ASSERT_EQ(ac_preview_pause(p), AC_OK);
  const double wall2 = secs_since(t0);
  const int64_t moved = ac_preview_get_position(p) - paused;
  EXPECT_NEAR(static_cast<double>(moved) / S, 2.0 * wall2, 0.15);  // 2x

  // Step pauses and moves on the frame grid.
  ASSERT_EQ(ac_preview_play(p), AC_OK);
  ASSERT_EQ(ac_preview_step(p, 1), AC_OK);
  EXPECT_EQ(ac_preview_get_state(p), AC_PLAYBACK_PAUSED);
  EXPECT_EQ(ac_preview_get_position(p) % (S / 30), 0);
}

TEST_F(PreviewTest, PlaybackStopsAtTheEndAndRestartsFromZero) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  make_project("16:9", v, probe(v));
  ac_preview* p = make_preview_cfg(project_, 0);
  previews_.push_back(p);
  ASSERT_TRUE(set_output(p, AC_OUTPUT_CPU_RGBA, 160, 90));
  ASSERT_EQ(ac_preview_seek(p, 2 * S - S / 5, AC_SEEK_EXACT), AC_OK);
  ASSERT_EQ(ac_preview_play(p), AC_OK);
  ASSERT_TRUE(wait_state(p, AC_PLAYBACK_PAUSED, 3000ms));
  EXPECT_EQ(ac_preview_get_position(p), 2 * S);
  const auto evs = drain_playback_events(engine_);
  ASSERT_FALSE(evs.empty());
  EXPECT_EQ(evs.back().first, AC_PLAYBACK_PAUSED);
  EXPECT_EQ(evs.back().second, 2 * S);
  ASSERT_EQ(ac_preview_play(p), AC_OK);  // at the end: from the start
  std::this_thread::sleep_for(100ms);
  EXPECT_LT(ac_preview_get_position(p), S / 2);
  ASSERT_EQ(ac_preview_pause(p), AC_OK);
}

TEST_F(PreviewTest, AudioClockOnNullDevice) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  make_project("16:9", v, probe(v));
  ac::api::preview_use_null_audio_device(true);
  ac_preview* p = make_preview_cfg(project_, 1);
  ac::api::preview_use_null_audio_device(false);
  previews_.push_back(p);
  EXPECT_STREQ(ac::api::preview_audio_backend(p), "Null");
  ASSERT_TRUE(set_output(p, AC_OUTPUT_CPU_RGBA, 160, 90));
  ASSERT_EQ(ac_preview_play(p), AC_OK);
  ASSERT_TRUE(wait_state(p, AC_PLAYBACK_PLAYING, 2000ms)) << "stuck buffering";
  const auto t0 = std::chrono::steady_clock::now();
  const int64_t p0 = ac_preview_get_position(p);
  std::this_thread::sleep_for(500ms);
  const double wall = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
  const double played = static_cast<double>(ac_preview_get_position(p) - p0) / S;
  int64_t c_played = 0, c_latency = 0, c_underrun = 0;
  ac::api::preview_audio_counters(p, &c_played, &c_latency, &c_underrun);
  std::printf("[ info ] null device: clock %.3f s in %.3f s wall; device played %lld, latency %lld, underrun %lld\n",
              played, wall, static_cast<long long>(c_played), static_cast<long long>(c_latency),
              static_cast<long long>(c_underrun));
  EXPECT_NEAR(played, wall, 0.12);  // the device clock runs at real time
  ac_preview_stats st;
  std::memset(&st, 0, sizeof(st));
  st.struct_size = sizeof(st);
  ASSERT_EQ(ac_preview_get_stats(p, &st), AC_OK);
  EXPECT_LT(std::fabs(st.av_offset_ms), 100.0);  // 60 is missed by a busy virtual Mac
  // Seek while playing re-anchors the clock there.
  ASSERT_EQ(ac_preview_seek(p, S / 4, AC_SEEK_EXACT), AC_OK);
  const auto t1 = std::chrono::steady_clock::now();
  std::this_thread::sleep_for(150ms);
  const int64_t after = ac_preview_get_position(p);
  const double since = std::chrono::duration<double>(std::chrono::steady_clock::now() - t1).count();
  EXPECT_GE(after, S / 4);
  EXPECT_LT(static_cast<double>(after - S / 4) / S, since + 0.12);  // a busy machine sleeps longer
  ASSERT_EQ(ac_preview_pause(p), AC_OK);
}

TEST_F(PreviewTest, EditRerendersWithoutSeekAndScrubShowsKeyframeFirst) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  const std::string clip = make_project("16:9", v, probe(v));
  FrameSignal& sig = new_signal();
  ac_preview* p = make_preview(&sig);
  ASSERT_TRUE(set_output(p, AC_OUTPUT_CPU_RGBA, 320, 180));
  render_at(p, &sig, S, 320, 180);
  int64_t before;
  {
    std::lock_guard<std::mutex> lock(sig.m);
    before = sig.count;
  }
  exec({{"cmd", "clip.set_transform"}, {"clipId", clip}, {"scale", 0.5}, {"x", 0.25}, {"y", 0.0}});
  {
    std::unique_lock<std::mutex> lock(sig.m);
    ASSERT_TRUE(sig.cv.wait_for(lock, 5s, [&] { return sig.count > before && sig.last_time == S; }));
  }
  std::vector<uint8_t> px(320 * 180 * 4);
  ASSERT_EQ(ac_preview_read_pixels(p, px.data(), 320 * 4, 320, 180), AC_OK);
  EXPECT_LT(mean_luma(px, 320, 0, 40), 1.0);  // the edit is visible without a seek

  exec({{"cmd", "clip.reset_transform"}, {"clipId", clip}});
  render_at(p, &sig, 0, 320, 180);
  {
    std::lock_guard<std::mutex> lock(sig.m);
    before = sig.count;
  }
  // 1.4 s from 0: seek; keyframe (1.0 s) shown first, then the exact frame.
  const int64_t target = S * 14 / 10;
  ASSERT_EQ(ac_preview_seek(p, target, AC_SEEK_SCRUB), AC_OK);
  const auto t0 = std::chrono::steady_clock::now();
  {
    std::unique_lock<std::mutex> lock(sig.m);
    ASSERT_TRUE(sig.cv.wait_for(lock, 5s, [&] { return sig.count >= before + 2; }));
  }
  const double exact_ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
  EXPECT_LT(exact_ms, 200.0);  // F-007
  ASSERT_EQ(ac_preview_read_pixels(p, px.data(), 320 * 4, 320, 180), AC_OK);
  EXPECT_LT(mad(px, reference_frame(v, target, 320, 180), 320, 0, 180), 6.0);
}

// Manual benchmark: AC_BENCH_MEDIA=<1080p file>; 16:9 canvas, 1920x1080 shared output.
TEST_F(PreviewTest, BenchRenderLatency) {
  const char* path = std::getenv("AC_BENCH_MEDIA");
  if (path == nullptr || *path == '\0') GTEST_SKIP() << "set AC_BENCH_MEDIA=<file> to run";
  make_project("16:9", path, probe(path));
  for (const bool force_sw : {false, true}) {
    FrameSignal& sig = new_signal();
    ac_preview* p = make_preview(&sig);
    ac::api::preview_force_software_decode(p, force_sw);
    ASSERT_TRUE(set_output(p, ac::gfx::kNativeOutput, 1920, 1080));
    render_at(p, &sig, 0, 1920, 1080);
    ac_preview_reset_stats(p);
    const auto t0 = std::chrono::steady_clock::now();
    int64_t frames = 0;
    for (int64_t i = 1; i < 120; ++i, ++frames) {  // sequential frames (forward decode)
      std::unique_lock<std::mutex> lock(sig.m);
      const int64_t before = sig.count;
      lock.unlock();
      ac_preview_seek(p, i * S / 30, AC_SEEK_EXACT);
      lock.lock();
      sig.cv.wait_for(lock, 5s, [&] { return sig.count > before && sig.last_time == i * S / 30; });
    }
    const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
    ac_preview_stats st;
    std::memset(&st, 0, sizeof(st));
    st.struct_size = sizeof(st);
    ac_preview_get_stats(p, &st);
    std::printf("[ bench ] %s: %lld sequential frames in %.0f ms (%.1f fps), render p95 %.2f ms, decode+upload p95 %.2f ms, adapter %s\n",
                force_sw ? "sw" : (st.hw_decode_active ? "hw zero-copy" : "hw->sw"), static_cast<long long>(frames), ms,
                frames * 1000.0 / ms, st.render_ms_p95, st.decode_ms_p95, ac::api::preview_adapter_name(p));
    // Random seeks.
    std::mt19937 rng(1);
    const auto r0 = std::chrono::steady_clock::now();
    for (int i = 0; i < 20; ++i) {
      const int64_t t = static_cast<int64_t>(rng() % 140) * S / 30;
      std::unique_lock<std::mutex> lock(sig.m);
      const int64_t before = sig.count;
      lock.unlock();
      ac_preview_seek(p, t, AC_SEEK_EXACT);
      lock.lock();
      sig.cv.wait_for(lock, 5s, [&] { return sig.count > before && sig.last_time == t; });
    }
    std::printf("[ bench ] %s: random seek avg %.1f ms\n", force_sw ? "sw" : "hw",
                std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - r0).count() / 20);
  }
}


// Manual benchmark: AC_BENCH_MEDIA=<1080p file>; playback on the system audio
// device for 3 s (fps, drops, A/V offset) and scrub latency (first / exact frame).
TEST_F(PreviewTest, BenchPlaybackAndScrub) {
  const char* path = std::getenv("AC_BENCH_MEDIA");
  if (path == nullptr || *path == '\0') GTEST_SKIP() << "set AC_BENCH_MEDIA=<file> to run";
  make_project("16:9", path, probe(path));
  for (const bool force_sw : {false, true}) {
    FrameSignal& sig = new_signal();
    ac_preview* p = make_preview_cfg(project_, 1);
    previews_.push_back(p);
    ac::api::preview_force_software_decode(p, force_sw);
    ASSERT_EQ(ac_preview_set_frame_ready_callback(p, &on_frame, &sig), AC_OK);
    ASSERT_TRUE(set_output(p, ac::gfx::kNativeOutput, 1920, 1080));
    render_at(p, &sig, 0, 1920, 1080);
    ac_preview_reset_stats(p);
    ASSERT_EQ(ac_preview_play(p), AC_OK);
    std::this_thread::sleep_for(3s);
    ac_preview_pause(p);
    ac_preview_stats st;
    std::memset(&st, 0, sizeof(st));
    st.struct_size = sizeof(st);
    ac_preview_get_stats(p, &st);
    std::printf("[ bench ] %s playback (audio '%s'): %.1f fps, presented %lld, dropped %lld, render p95 %.2f ms, av offset %.1f ms\n",
                force_sw ? "sw" : "hw", ac::api::preview_audio_backend(p), st.fps_actual,
                static_cast<long long>(st.frames_presented), static_cast<long long>(st.frames_dropped),
                st.render_ms_p95, st.av_offset_ms);
    std::mt19937 rng(2);
    double first_sum = 0, exact_sum = 0, exact_max = 0;
    for (int i = 0; i < 20; ++i) {
      const int64_t t = static_cast<int64_t>(rng() % 140) * S / 30;
      std::unique_lock<std::mutex> lock(sig.m);
      const int64_t before = sig.count;
      lock.unlock();
      const auto t0 = std::chrono::steady_clock::now();
      ac_preview_seek(p, t, AC_SEEK_SCRUB);
      lock.lock();
      sig.cv.wait_for(lock, 5s, [&] { return sig.count > before; });
      const double first = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
      const bool second = sig.cv.wait_for(lock, 1s, [&] { return sig.count > before + 1; });
      const double exact =
          second ? std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count() : first;
      first_sum += first;
      exact_sum += exact;
      exact_max = std::max(exact_max, exact);
    }
    std::printf("[ bench ] %s scrub: first frame avg %.1f ms, exact avg %.1f ms, exact max %.1f ms\n",
                force_sw ? "sw" : "hw", first_sum / 20, exact_sum / 20, exact_max);
  }
}


// BE-TEXT: the GPU path draws the CPU text bitmap 1:1 (opaque pixels exact),
// and karaoke colours switch exactly at the word's first frame.
TEST_F(PreviewTest, TextLayerMatchesCpuRenderAndKaraokeSwitchesOnFrames) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  make_project("9:16", v, probe(v));
  const int64_t F = S / 30;
  const std::string title = u8"Anh chúc mừng sinh nhật em\nđược không ạ?";
  const Json words = Json::array({Json{{"text", u8"Chúc"}, {"startFl", 0}, {"endFl", 15 * F}},
                                  Json{{"text", u8"mừng"}, {"startFl", 15 * F}, {"endFl", 30 * F}},
                                  Json{{"text", u8"nhé"}, {"startFl", 30 * F}, {"endFl", 60 * F}}});
  exec({{"cmd", "text.add"}, {"content", title}, {"atFl", 0}, {"durationFl", 2 * S}});
  exec({{"cmd", "text.add"}, {"preset", ac::text::kPresetKaraoke}, {"atFl", 0}, {"words", words}});

  // CPU reference bitmaps.
  ac::text::FontLibrary lib(AC_ASSETS_DIR);
  auto bitmap = [&](const Json& j, int active) {
    const ac::text::TextSpec spec = ac::text::TextSpec::from_json(j);
    const ac::text::TextStyle& st = *ac::text::find_style(spec.preset);
    const ac::text::FontPtr f = lib.resolve(spec.font, ac::text::font_chain(st)).font;
    return ac::text::render_text(ac::text::layout_text(spec, st, *f), spec, st, *f,
                                 ac::text::default_anchor(1080, 1920), active);
  };
  const auto tb = bitmap(Json{{"preset", ac::text::kPresetTitle}, {"content", title}}, -1);
  const Json kj{{"preset", ac::text::kPresetKaraoke}, {"words", words}};
  const auto k0 = bitmap(kj, 0);
  const auto k1 = bitmap(kj, 1);

  // Opaque bitmap pixels that differ from the frame by more than 1 level.
  auto mismatches = [](const std::vector<uint8_t>& img, const ac::text::TextBitmap& b, int* opaque) {
    int bad = 0;
    *opaque = 0;
    for (int y = 0; y < b.h; ++y)
      for (int x = 0; x < b.w; ++x) {
        const int cx = b.x + x, cy = b.y + y;
        const uint8_t* s = &b.rgba[(static_cast<size_t>(y) * b.w + x) * 4];
        if (s[3] != 255 || cx < 0 || cy < 0 || cx >= 1080 || cy >= 1920) continue;
        ++*opaque;
        const uint8_t* d = &img[(static_cast<size_t>(cy) * 1080 + cx) * 4];
        for (int c = 0; c < 3; ++c)
          if (std::abs(static_cast<int>(s[c]) - static_cast<int>(d[c])) > 1) {
            ++bad;
            break;
          }
      }
    return bad;
  };
  FrameSignal& sig = new_signal();
  ac_preview* p = make_preview(&sig);
  ASSERT_TRUE(set_output(p, AC_OUTPUT_CPU_RGBA, 1080, 1920));
  const auto f14 = render_at(p, &sig, 14 * F, 1080, 1920);
  const auto f15 = render_at(p, &sig, 15 * F, 1080, 1920);
  int n = 0;
  EXPECT_EQ(mismatches(f14, tb, &n), 0);
  EXPECT_GT(n, 50000);
  EXPECT_EQ(mismatches(f14, k0, &n), 0);
  EXPECT_GT(n, 1000);
  EXPECT_EQ(mismatches(f15, k1, &n), 0);
  EXPECT_GT(mismatches(f15, k0, &n), 200);  // word 0 is white again at frame 15
  EXPECT_EQ(mismatches(f15, tb, &n), 0);    // the title does not change
}

// F-016 AC 10: a range plays once, the playhead stays, the old frame comes back.
struct FrameLog {
  std::mutex m;
  std::vector<std::pair<std::chrono::steady_clock::time_point, int64_t>> frames;
  static void on(void* ud, int64_t t) {
    auto* s = static_cast<FrameLog*>(ud);
    std::lock_guard<std::mutex> lock(s->m);
    s->frames.emplace_back(std::chrono::steady_clock::now(), t);
  }
  std::vector<int64_t> times() {
    std::lock_guard<std::mutex> lock(m);
    std::vector<int64_t> out;
    for (const auto& f : frames) out.push_back(f.second);
    return out;
  }
};

TEST_F(PreviewTest, PlayRangeGoesBackAndLeavesThePlayhead) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  make_project("16:9", v, probe(v));
  const int64_t F = S / 30, home = S + 10 * F;
  FrameLog log;
  for (const int audio : {0, 1}) {
    SCOPED_TRACE(audio);
    ac::api::preview_use_null_audio_device(true);
    ac_preview* p = make_preview_cfg(project_, audio);
    ac::api::preview_use_null_audio_device(false);
    FrameSignal& sig = new_signal();
    ASSERT_EQ(ac_preview_set_frame_ready_callback(p, &on_frame, &sig), AC_OK);
    ASSERT_TRUE(set_output(p, AC_OUTPUT_CPU_RGBA, 160, 90));
    const auto before = render_at(p, &sig, home, 160, 90);
    ASSERT_EQ(ac_preview_set_rate(p, 2.0), AC_OK);
    { std::lock_guard<std::mutex> lock(log.m); log.frames.clear(); }
    ASSERT_EQ(ac_preview_set_frame_ready_callback(p, &FrameLog::on, &log), AC_OK);
    drain_playback_events(engine_);
    const auto t0 = std::chrono::steady_clock::now();
    ASSERT_EQ(ac_preview_play_range(p, 5 * F, 17 * F, home, audio), AC_OK) << ac_last_error_message();
    while (ac_preview_get_state(p) != AC_PLAYBACK_PAUSED && std::chrono::steady_clock::now() - t0 < 5s) {
      EXPECT_EQ(ac_preview_get_position(p), home);
      std::this_thread::sleep_for(3ms);
    }
    const double took = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
    std::this_thread::sleep_for(200ms);
    EXPECT_EQ(ac_preview_get_position(p), home);
    const std::vector<int64_t> seen = log.times();
    ASSERT_GE(seen.size(), 3u);
    EXPECT_EQ(seen.back(), home);
    for (size_t i = 0; i + 1 < seen.size(); ++i) {
      if (seen[i] == home) continue;  // a repaint asked for before the range
      EXPECT_GE(seen[i], 5 * F);
      EXPECT_LT(seen[i], 17 * F);
    }
    const auto first = std::find_if(log.frames.begin(), log.frames.end(), [&](const auto& f) { return f.second != home; });
    ASSERT_NE(first, log.frames.end());
    const double first_ms = std::chrono::duration<double, std::milli>(first->first - t0).count();
    std::printf("[ info ] try-out, audio %d: first frame %.0f ms, 0.4 s range took %.2f s, %zu frames\n", audio, first_ms, took, seen.size());
    EXPECT_LE(first_ms, 300);
    EXPECT_GE(took, 0.35);  // 1x although the preview is at 2x
    std::vector<uint8_t> after(before.size());
    ASSERT_EQ(ac_preview_read_pixels(p, after.data(), 160 * 4, 160, 90), AC_OK);
    EXPECT_LT(mad(after, before, 160, 0, 90), 1.0);
    const auto evs = drain_playback_events(engine_);
    ASSERT_FALSE(evs.empty());
    EXPECT_EQ(evs.back(), (std::pair<int64_t, int64_t>{AC_PLAYBACK_PAUSED, home}));
    ac_preview_destroy(p);
  }
}

TEST_F(PreviewTest, PlayRangeEndsWithAnyOtherOrder) {
  const std::string v = fixture("h264_aac_320x180_2s.mp4");
  make_project("16:9", v, probe(v));
  ac_preview* p = make_preview_cfg(project_, 0);
  previews_.push_back(p);
  ASSERT_TRUE(set_output(p, AC_OUTPUT_CPU_RGBA, 160, 90));
  const int64_t home = S * 18 / 10;
  const auto start = [&] {
    ASSERT_EQ(ac_preview_seek(p, home, AC_SEEK_EXACT), AC_OK);
    ASSERT_EQ(ac_preview_play_range(p, 0, S, home, 1), AC_OK) << ac_last_error_message();
    std::this_thread::sleep_for(200ms);
    EXPECT_EQ(ac_preview_get_position(p), home);
  };
  start();
  ASSERT_EQ(ac_preview_pause(p), AC_OK);
  EXPECT_EQ(ac_preview_get_state(p), AC_PLAYBACK_PAUSED);
  EXPECT_GT(ac_preview_get_position(p), S / 10);
  EXPECT_LT(ac_preview_get_position(p), S);
  start();
  ASSERT_EQ(ac_preview_seek(p, S / 2, AC_SEEK_EXACT), AC_OK);
  EXPECT_EQ(ac_preview_get_state(p), AC_PLAYBACK_PAUSED);
  std::this_thread::sleep_for(1000ms);
  EXPECT_EQ(ac_preview_get_position(p), S / 2);  // nothing jumps back later
  start();
  ASSERT_EQ(ac_preview_play(p), AC_OK);
  EXPECT_EQ(ac_preview_get_state(p), AC_PLAYBACK_PLAYING);
  std::this_thread::sleep_for(100ms);
  EXPECT_LT(ac_preview_get_position(p), S);
  ASSERT_EQ(ac_preview_pause(p), AC_OK);
  start();
  ASSERT_EQ(ac_preview_play_range(p, S, S + S / 5, home, 1), AC_OK);  // another try-out
  EXPECT_EQ(ac_preview_get_position(p), home);
  ASSERT_TRUE(wait_state(p, AC_PLAYBACK_PAUSED, 2000ms));
  EXPECT_EQ(ac_preview_get_position(p), home);

  EXPECT_EQ(ac_preview_play_range(p, S, S, home, 0), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_preview_play_range(p, -1, S, home, 0), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_preview_play_range(p, 0, S, -1, 0), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_preview_play_range(p, 3 * S, 4 * S, home, 0), AC_ERR_INVALID_ARGUMENT);
  EXPECT_EQ(ac_preview_play_range(nullptr, 0, S, 0, 0), AC_ERR_INVALID_ARGUMENT);
}

#endif
