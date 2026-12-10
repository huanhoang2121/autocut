// Preview (engine-api §5, ADR-003), spike S2 — Windows D3D11 backend.
// One render thread per preview renders the frame at the requested timeline
// time into a ring of BGRA8 targets: legacy-shared textures for Flutter
// (AC_OUTPUT_WIN_DXGI_SHARED, pull via acquire/release) or plain textures read
// back by ac_preview_read_pixels (AC_OUTPUT_CPU_RGBA).
// Playback (BE-7): an audio thread mixes the timeline (audio/mixer) into a
// miniaudio device whose played-frame count is the master clock; without audio
// (enable_audio = 0 or no device) a steady_clock is the clock. While playing,
// the render thread wakes every few ms, publishes the clock position and
// renders when the frame index at project fps changes (late frames are
// skipped and counted as dropped).
#include <algorithm>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <cstring>
#include <map>
#include <memory>
#include <mutex>
#include <set>
#include <string>
#include <thread>
#include <vector>

#include "api/api_util.h"
#include "api/engine_impl.h"
#include "api/preview_internal.h"
#include "api/project_impl.h"
#include "api/project_runtime.h"
#include "autocut_engine.h"

#if defined(_WIN32) && defined(AC_HAVE_FFMPEG)
#define AC_HAVE_PREVIEW 1
#include "audio/audio_output.h"
#include "audio/audio_reader.h"
#include "audio/mixer.h"
#include "gfx/d3d11_compositor.h"
// clang-format off
#include <windows.h>
#include <timeapi.h>
// clang-format on
#include "media/decoder.h"
#include "render/layout.h"
#endif

using ac::api::guard;
using ac::api::OwnedEvent;
using ac::api::set_error;

namespace {
[[maybe_unused]] constexpr const char* kNotHere = "GPU preview is implemented for Windows (D3D11) only so far (BE-6 spike S2)";
}  // namespace

#if defined(AC_HAVE_PREVIEW)

namespace {

using Clock = std::chrono::steady_clock;
constexpr int64_t kForwardDecodeLimitFl = 2 * ac::core::kFlicksPerSecond;  // seek instead beyond this
constexpr int64_t kScrubForwardLimitFl = ac::core::kFlicksPerSecond / 2;   // scrub: keyframe first beyond this
constexpr int kRingSize = 3;
constexpr auto kPlayTick = std::chrono::milliseconds(4);  // clock publish period while playing
constexpr int kAudioChunk = 480;                          // 10 ms
constexpr int kAudioTarget = ac::audio::kRate * 3 / 20;   // keep 150 ms queued
std::atomic<bool> g_null_audio{false};

double ms_since(Clock::time_point t0) {
  return std::chrono::duration<double, std::milli>(Clock::now() - t0).count();
}

double p95(std::vector<double> v) {
  if (v.empty()) return 0.0;
  const size_t k = std::min(v.size() - 1, static_cast<size_t>(v.size() * 0.95));
  std::nth_element(v.begin(), v.begin() + static_cast<ptrdiff_t>(k), v.end());
  return v[k];
}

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

struct Slot {
  std::shared_ptr<ac::gfx::RenderTarget> target;
  uint64_t frame_id = 0;
  int64_t time = 0;
  int refs = 0;  // acquired by the host
};

}  // namespace

struct ac_preview {
  ac_project* project = nullptr;  // null after detach
  ac_preview_config config{};

  std::mutex m;  // everything below except the render-thread-only block
  std::condition_variable cv;
  bool stop = false;
  bool dirty = false;           // render requested
  bool output_dirty = false;
  ac_output_target output{};
  ac_frame_ready_fn on_frame = nullptr;
  void* on_frame_ud = nullptr;
  std::vector<std::shared_ptr<Slot>> ring;
  std::shared_ptr<Slot> latest;
  std::map<uint64_t, std::shared_ptr<Slot>> acquired;
  uint64_t next_frame_id = 0;
  bool force_sw = false;
  bool starved = false;  // a render found every slot held by the host
  std::string last_error;
  std::string adapter;
  // stats
  std::vector<double> render_ms, decode_ms;
  int64_t presented = 0, dropped = 0;
  bool hw_all = false;
  Clock::time_point stats_t0 = Clock::now();

  std::atomic<int64_t> position{0};
  std::mutex gpu;  // device use: render thread and read_pixels

  // Playback (BE-7), guarded by m.
  std::string project_id;
  int32_t state = AC_PLAYBACK_PAUSED;
  bool playing = false;
  double rate = 1.0;
  uint64_t play_gen = 0;        // bumps whenever the clock is re-anchored
  int64_t anchor_fl = 0;        // timeline time at the clock origin
  Clock::time_point wall_t0;    // wall-clock origin (no audio device)
  bool clock_running = false;   // audio: device started for play_gen
  bool scrub_pending = false;   // next render may show the nearest keyframe first
  std::vector<double> av_offsets;
  std::string audio_backend;
  std::unique_ptr<ac::audio::AudioOutput> audio;  // null: wall clock
  std::thread audio_thread;

  // Audio-thread only.
  std::map<std::string, std::unique_ptr<ac::audio::FfmpegAudioReader>> readers;
  std::set<std::string> failed_readers;
  ac::audio::Mixer mixer;

  // Render-thread only.
  std::unique_ptr<ac::gfx::D3D11Context> gfx;
  std::unique_ptr<ac::gfx::Compositor> comp;
  std::map<std::string, std::unique_ptr<FrameSource>> sources;  // media id -> decoder
  std::set<std::string> failed_sources;
  std::thread thread;

  void request_render() {
    dirty = true;
    cv.notify_all();
  }
  void run();
  void audio_run();
  void apply_output(const ac_output_target& out);
  bool render(int64_t t, bool fast = false);  // true if a layer showed an approximate (scrub) frame

  // Clock position, m held.
  int64_t clock_locked() const {
    if (!playing) return position.load();
    if (audio) {
      if (!clock_running) return anchor_fl;
      const int64_t played = std::max<int64_t>(0, audio->frames_played() - audio->latency_frames());
      return anchor_fl + std::llround(static_cast<double>(played) * rate * ac::audio::kFlicksPerSample);
    }
    const double secs = std::chrono::duration<double>(Clock::now() - wall_t0).count();
    return anchor_fl + std::llround(secs * rate * static_cast<double>(ac::core::kFlicksPerSecond));
  }
  // Re-anchors the clock at `t` (m held): seek / rate change while playing.
  void reanchor_locked(int64_t t) {
    anchor_fl = t;
    wall_t0 = Clock::now();
    ++play_gen;
    clock_running = false;
    if (audio) state = AC_PLAYBACK_BUFFERING;
  }
  void emit_state_locked() {
    if (project == nullptr) return;
    OwnedEvent ev;
    ev.type = AC_EVENT_PLAYBACK_STATE;
    ev.object_id = project_id;
    ev.value_i64 = state;
    ev.value2_i64 = position.load();
    project->engine->events.push(std::move(ev));
  }
  // m held. Returns true if it was playing.
  bool pause_locked() {
    if (!playing) return false;
    position.store(clock_locked());
    playing = false;
    clock_running = false;
    ++play_gen;
    state = AC_PLAYBACK_PAUSED;
    emit_state_locked();
    request_render();
    return true;
  }
};

namespace {

std::mutex& preview_registry_mutex() {
  static std::mutex m;
  return m;
}
std::set<ac_preview*>& preview_registry() {
  static std::set<ac_preview*> s;
  return s;
}
bool is_live(ac_preview* p) {
  std::lock_guard<std::mutex> lock(preview_registry_mutex());
  return p != nullptr && preview_registry().count(p) != 0;
}

void stop_thread(ac_preview* p) {
  {
    std::lock_guard<std::mutex> lock(p->m);
    p->stop = true;
    p->cv.notify_all();
  }
  if (p->thread.joinable()) p->thread.join();
  if (p->audio_thread.joinable()) p->audio_thread.join();
}

}  // namespace

void ac_preview::apply_output(const ac_output_target& out) {
  std::lock_guard<std::mutex> g(gpu);
  if (out.kind == AC_OUTPUT_NONE) {
    std::lock_guard<std::mutex> lock(m);
    ring.clear();  // acquired slots stay alive in `acquired`
    latest.reset();
    return;
  }
  std::string msg;
  if (!gfx || (out.adapter_luid != 0 && out.adapter_luid != gfx->adapter_luid())) {
    sources.clear();
    failed_sources.clear();
    comp.reset();
    gfx = ac::gfx::D3D11Context::create(out.adapter_luid, &msg);
    if (gfx) {
      comp = std::make_unique<ac::gfx::Compositor>();
      if (!comp->init(*gfx, &msg)) {
        comp.reset();
        gfx.reset();
      }
    }
  }
  std::lock_guard<std::mutex> lock(m);
  ring.clear();
  latest.reset();
  if (!gfx) {
    last_error = msg;
    return;
  }
  adapter = gfx->adapter_name();
  int32_t w = out.width, h = out.height;
  if (config.max_width > 0 && config.max_height > 0 && (w > config.max_width || h > config.max_height)) {
    const double s = std::min(static_cast<double>(config.max_width) / w, static_cast<double>(config.max_height) / h);
    w = std::max(1, static_cast<int32_t>(w * s));
    h = std::max(1, static_cast<int32_t>(h * s));
  }
  const bool shared = out.kind == AC_OUTPUT_WIN_DXGI_SHARED;
  for (int i = 0; i < kRingSize; ++i) {
    auto slot = std::make_shared<Slot>();
    slot->target = comp->make_target(w, h, shared, &msg);
    if (!slot->target) {
      last_error = msg;
      ring.clear();
      return;
    }
    ring.push_back(std::move(slot));
  }
}

bool ac_preview::render(int64_t t, bool fast) {
  std::shared_ptr<Slot> slot;
  {
    std::lock_guard<std::mutex> lock(m);
    for (const auto& s : ring) {
      if (s != latest && s->refs == 0) {
        slot = s;
        break;
      }
    }
    if (!slot) {  // host holds every frame: retry when one is released
      ++dropped;
      starved = true;
      return false;
    }
  }
  if (project == nullptr) return false;
  bool approx_any = false;
  const ac::model::DocumentPtr doc = project->session->snapshot();
  const auto t0 = Clock::now();
  double decode_total = 0;
  bool all_hw = true;
  bool any = false;
  {
    std::lock_guard<std::mutex> g(gpu);
    const int32_t cw = doc->settings.canvas_w;
    const int32_t ch = doc->settings.canvas_h;
    const int32_t tw = slot->target->width;
    const int32_t th = slot->target->height;
    const double s = std::min(static_cast<double>(tw) / cw, static_cast<double>(th) / ch);
    const int32_t rw = std::max(1, static_cast<int32_t>(std::lround(cw * s)));
    const int32_t rh = std::max(1, static_cast<int32_t>(std::lround(ch * s)));
    const std::array<int32_t, 4> rect{(tw - rw) / 2, (th - rh) / 2, rw, rh};
    std::array<float, 4> bg{0, 0, 0, 1};
    if (doc->settings.background.value("type", "") == "color") {
      bg = ac::render::parse_rgba(doc->settings.background.value("rgba", "#000000FF"));
    }
    comp->begin(*slot->target, rect, cw, ch, bg);
    for (const ac::render::Layer& l : ac::render::layers_at(*doc, t)) {
      std::string msg;
      auto it = sources.find(l.media->id);
      if (it == sources.end()) {
        if (failed_sources.count(l.media->id) != 0) continue;
        const ac::api::ProjectRuntime::MediaStatus st = project->runtime->resolve(l.media->locator);
        auto src = std::make_unique<FrameSource>();
        if (st.status != "online" || src->open(st.resolved_path, *gfx, !force_sw, &msg) != AC_OK) {
          failed_sources.insert(l.media->id);  // offline / unreadable: nothing drawn (placeholder later)
          continue;
        }
        it = sources.emplace(l.media->id, std::move(src)).first;
      }
      FrameSource& src = *it->second;
      const auto d0 = Clock::now();
      const AVFrame* frame = nullptr;
      bool approx = false;
      if (src.frame_at(l.source_fl, &frame, &msg, fast, &approx) != AC_OK) continue;
      approx_any = approx_any || approx;
      ac::gfx::FrameTexture tex;
      if (!src.uploader().upload(*gfx, frame, &tex, &msg)) continue;
      decode_total += ms_since(d0);
      all_hw = all_hw && tex.hardware;
      any = true;
      comp->draw(tex, ac::render::layout_quad(l.clip->transform, cw, ch, tex.width, tex.height, src.rotation()));
    }
    comp->finish();
  }
  const double render_total = ms_since(t0);
  ac_frame_ready_fn cb = nullptr;
  void* ud = nullptr;
  {
    std::lock_guard<std::mutex> lock(m);
    slot->frame_id = ++next_frame_id;
    slot->time = t;
    latest = slot;
    ++presented;
    render_ms.push_back(render_total);
    decode_ms.push_back(decode_total);
    if (render_ms.size() > 240) {
      render_ms.erase(render_ms.begin());
      decode_ms.erase(decode_ms.begin());
    }
    hw_all = any && all_hw;
    cb = on_frame;
    ud = on_frame_ud;
  }
  if (cb != nullptr) cb(ud, t);
  return approx_any;
}

void ac_preview::run() {
  int64_t last_index = -1;
  uint64_t last_gen = 0;
  bool fine_timer = false;  // 1 ms system timer while playing (default ~15.6 ms)
  const auto set_fine_timer = [&](bool on) {
    if (on == fine_timer) return;
    fine_timer = on;
    if (on) {
      timeBeginPeriod(1);
    } else {
      timeEndPeriod(1);
    }
  };
  for (;;) {
    ac_output_target out{};
    bool do_output = false;
    bool do_render = false;
    bool fast = false;
    bool is_playing = false;
    uint64_t gen = 0;
    int64_t t = 0;
    ac::model::DocumentPtr doc;
    {
      std::unique_lock<std::mutex> lock(m);
      const auto pred = [&] { return stop || dirty || output_dirty; };
      if (playing) {
        cv.wait_for(lock, kPlayTick, pred);
      } else {
        cv.wait(lock, pred);
      }
      if (stop) break;
      do_output = output_dirty;
      out = output;
      output_dirty = false;
      do_render = dirty || do_output;
      dirty = false;
      fast = do_render && scrub_pending && !playing;
      scrub_pending = false;
      is_playing = playing;
      gen = play_gen;
    }
    set_fine_timer(is_playing);
    if (do_output) apply_output(out);
    if (project == nullptr) continue;
    if (is_playing) {
      doc = project->session->snapshot();
      const int64_t frame = doc->frame_fl();
      const int64_t end = doc->duration_fl();
      bool ended = false;
      {
        std::lock_guard<std::mutex> lock(m);
        if (!playing || play_gen != gen) continue;  // paused / re-anchored meanwhile
        t = clock_locked();
        if (t >= end) {  // end of timeline: stop on the end position
          t = end;
          position.store(end);
          playing = false;
          clock_running = false;
          ++play_gen;
          state = AC_PLAYBACK_PAUSED;
          emit_state_locked();
          ended = true;
        } else {
          position.store(t);
        }
      }
      if (gen != last_gen) {
        last_gen = gen;
        last_index = -1;
      }
      if (ended) {
        do_render = true;
        last_index = -1;
      } else {
        const int64_t index = t / frame;
        if (index == last_index && !do_render) continue;
        if (last_index >= 0 && index > last_index + 1) {
          std::lock_guard<std::mutex> lock(m);
          dropped += index - last_index - 1;
        }
        last_index = index;
        t = index * frame;
        do_render = true;
      }
    } else {
      last_index = -1;
      t = position.load();
    }
    bool has_target = false;
    {
      std::lock_guard<std::mutex> lock(m);
      has_target = !ring.empty();
    }
    if (!do_render || !has_target) continue;
    const bool approx = render(t, fast);
    std::lock_guard<std::mutex> lock(m);
    if (is_playing && playing && play_gen == gen) {
      av_offsets.push_back(static_cast<double>(t - clock_locked()) * 1000.0 /
                           static_cast<double>(ac::core::kFlicksPerSecond));
      if (av_offsets.size() > 240) av_offsets.erase(av_offsets.begin());
    }
    if (fast && approx && !dirty) dirty = true;  // scrub: now the exact frame
  }
  set_fine_timer(false);
  std::lock_guard<std::mutex> g(gpu);
  sources.clear();  // decoders hold device surfaces: release before the device
  comp.reset();
}

void ac_preview::audio_run() {
  using ac::audio::kChannels;
  uint64_t gen = 0;
  bool active = false;
  double feed = 0;  // timeline position of the next output frame, in samples
  double r = 1.0;
  std::vector<float> mixed, outbuf(static_cast<size_t>(kAudioChunk) * kChannels);
  const ac::audio::ReaderProvider provider = [this](const ac::model::MediaRef& media) -> ac::audio::SourceReader* {
    auto it = readers.find(media.id);
    if (it != readers.end()) return it->second.get();
    if (failed_readers.count(media.id) != 0) return nullptr;
    const ac::api::ProjectRuntime::MediaStatus st = project->runtime->resolve(media.locator);
    std::unique_ptr<ac::audio::FfmpegAudioReader> rd;
    std::string msg;
    if (st.status != "online" || ac::audio::FfmpegAudioReader::open(st.resolved_path, &rd, &msg) != AC_OK) {
      failed_readers.insert(media.id);
      return nullptr;
    }
    return readers.emplace(media.id, std::move(rd)).first->second.get();
  };
  for (;;) {
    bool restart = false;
    {
      std::unique_lock<std::mutex> lock(m);
      if (playing) {
        cv.wait_for(lock, std::chrono::milliseconds(5), [&] { return stop || !playing || play_gen != gen; });
      } else {
        cv.wait(lock, [&] { return stop || playing; });
      }
      if (stop) break;
      if (!playing) {
        active = false;
        lock.unlock();
        audio->stop();
        continue;
      }
      // Publish the clock here too: the render thread may be busy (first
      // frame: device + decoder creation) and get_position must keep moving.
      if (active && play_gen == gen && clock_running) position.store(clock_locked());
      if (!active || play_gen != gen) {
        gen = play_gen;
        feed = static_cast<double>(anchor_fl) / ac::audio::kFlicksPerSample;
        r = rate;
        restart = true;
        active = true;
      }
    }
    if (restart) {
      audio->stop();
      audio->clear();
      mixer.limiter().reset();
    }
    if (project == nullptr) continue;
    // Top up the device queue.
    while (audio->buffered_frames() < kAudioTarget && audio->free_frames() >= kAudioChunk) {
      const ac::model::DocumentPtr doc = project->session->snapshot();
      if (r == 1.0) {
        mixer.mix(*doc, std::llround(feed), kAudioChunk, outbuf.data(), provider);
      } else {
        // Rate != 1: mix the timeline span, resample linearly (pitch follows rate).
        const int64_t first = static_cast<int64_t>(std::floor(feed));
        const int need = static_cast<int>(std::ceil(kAudioChunk * r)) + 2;
        mixed.resize(static_cast<size_t>(need) * kChannels);
        mixer.mix(*doc, first, need, mixed.data(), provider);
        for (int i = 0; i < kAudioChunk; ++i) {
          const double pos = feed + i * r - static_cast<double>(first);
          const int k = std::min(need - 2, static_cast<int>(pos));
          const float w = static_cast<float>(pos - k);
          for (int ch = 0; ch < kChannels; ++ch) {
            const float a = mixed[static_cast<size_t>(k) * kChannels + ch];
            const float b = mixed[static_cast<size_t>(k + 1) * kChannels + ch];
            outbuf[static_cast<size_t>(i) * kChannels + ch] = a + (b - a) * w;
          }
        }
      }
      audio->write(outbuf.data(), kAudioChunk);
      feed += kAudioChunk * r;
    }
    if (!audio->running()) {  // prefilled: start the device and the clock
      std::lock_guard<std::mutex> lock(m);
      if (!playing || play_gen != gen) continue;
      if (!audio->start()) {  // device lost: fall back to the wall clock
        audio_backend.clear();
        last_error = "audio device start failed; playing without sound";
        wall_t0 = Clock::now();
        audio.reset();  // only this thread uses the device besides clock reads under m
        state = AC_PLAYBACK_PLAYING;
        emit_state_locked();
        break;
      }
      clock_running = true;
      state = AC_PLAYBACK_PLAYING;
      emit_state_locked();
    }
  }
  if (audio) audio->stop();
  readers.clear();
}

namespace ac::api {

void detach_previews_of(ac_project* project) {
  std::vector<ac_preview*> mine;
  {
    std::lock_guard<std::mutex> lock(preview_registry_mutex());
    for (ac_preview* p : preview_registry()) {
      if (p->project == project) mine.push_back(p);
    }
  }
  for (ac_preview* p : mine) {
    stop_thread(p);
    p->project = nullptr;
  }
}

void preview_force_software_decode(ac_preview* p, bool force) {
  if (!is_live(p)) return;
  std::lock_guard<std::mutex> lock(p->m);
  p->force_sw = force;
}

const char* preview_adapter_name(ac_preview* p) {
  if (!is_live(p)) return "";
  std::lock_guard<std::mutex> lock(p->m);
  return p->adapter.c_str();
}

void previews_on_project_changed(ac_project* project) {
  std::lock_guard<std::mutex> reg(preview_registry_mutex());
  for (ac_preview* p : preview_registry()) {
    if (p->project != project) continue;
    std::lock_guard<std::mutex> lock(p->m);
    p->request_render();  // same position, new document
  }
}

void preview_use_null_audio_device(bool use_null) { g_null_audio.store(use_null); }

const char* preview_audio_backend(ac_preview* p) {
  if (!is_live(p)) return "";
  std::lock_guard<std::mutex> lock(p->m);
  return p->audio_backend.c_str();
}

void preview_audio_counters(ac_preview* p, int64_t* played, int64_t* latency, int64_t* underrun) {
  *played = *latency = *underrun = 0;
  if (!is_live(p)) return;
  std::lock_guard<std::mutex> lock(p->m);
  if (!p->audio) return;
  *played = p->audio->frames_played();
  *latency = p->audio->latency_frames();
  *underrun = p->audio->underrun_frames();
}

}  // namespace ac::api

#define AC_CHECK_PREVIEW(fn, p)                                                            \
  do {                                                                                     \
    if (!is_live(p)) return set_error(AC_ERR_INVALID_ARGUMENT, "%s: invalid preview handle", fn); \
    if ((p)->project == nullptr)                                                           \
      return set_error(AC_ERR_INVALID_STATE, "%s: the project of this preview was closed", fn); \
  } while (0)

extern "C" {

AC_API ac_result ac_preview_create(ac_project* project, const ac_preview_config* config, ac_preview** out_preview) {
  return guard(__func__, [&]() -> ac_result {
    if (out_preview != nullptr) *out_preview = nullptr;
    if (!ac::api::is_live_project(project) || out_preview == nullptr) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_create: invalid project or out_preview");
    }
    if (config == nullptr || config->struct_size < sizeof(ac_preview_config) || config->max_width < 0 ||
        config->max_height < 0) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_create: config (struct_size, max size >= 0) required");
    }
    auto p = std::make_unique<ac_preview>();
    p->project = project;
    p->config = *config;
    p->project_id = project->session->snapshot()->id;
    if (config->enable_audio != 0) {
      std::string msg;
      p->audio = ac::audio::AudioOutput::open(g_null_audio.load(), &msg);
      if (p->audio) {
        p->audio_backend = p->audio->backend_name();
      } else {
        p->last_error = msg + "; playing without sound (wall clock)";
      }
    }
    p->thread = std::thread([raw = p.get()] { raw->run(); });
    if (p->audio) p->audio_thread = std::thread([raw = p.get()] { raw->audio_run(); });
    {
      std::lock_guard<std::mutex> lock(preview_registry_mutex());
      preview_registry().insert(p.get());
    }
    *out_preview = p.release();
    return AC_OK;
  });
}

AC_API void ac_preview_destroy(ac_preview* preview) {
  ac::api::guard_void(__func__, [&] {
    if (preview == nullptr) return;
    {
      std::lock_guard<std::mutex> lock(preview_registry_mutex());
      if (preview_registry().erase(preview) == 0) {
        set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_destroy: invalid preview handle");
        return;
      }
    }
    stop_thread(preview);
    {
      std::lock_guard<std::mutex> g(preview->gpu);
      preview->sources.clear();
      preview->comp.reset();
    }
    delete preview;  // acquired-but-unreleased frames are freed here: host must release first
  });
}

AC_API ac_result ac_preview_set_output(ac_preview* preview, const ac_output_target* target) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PREVIEW("ac_preview_set_output", preview);
    if (target == nullptr || target->struct_size < sizeof(ac_output_target)) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_set_output: target (struct_size) required");
    }
    if (target->kind == AC_OUTPUT_ANDROID_NATIVE_WINDOW || target->kind == AC_OUTPUT_APPLE_PIXEL_BUFFER) {
      return set_error(AC_ERR_UNSUPPORTED_ON_DEVICE, "ac_preview_set_output: output kind not available on Windows");
    }
    if (target->kind != AC_OUTPUT_NONE && target->kind != AC_OUTPUT_WIN_DXGI_SHARED &&
        target->kind != AC_OUTPUT_CPU_RGBA) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_set_output: unknown kind %d", target->kind);
    }
    if (target->kind != AC_OUTPUT_NONE &&
        (target->width < 1 || target->height < 1 || target->width > 8192 || target->height > 8192)) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_set_output: width/height 1..8192");
    }
    std::lock_guard<std::mutex> lock(preview->m);
    preview->output = *target;
    preview->output_dirty = true;
    preview->last_error.clear();
    preview->cv.notify_all();
    return AC_OK;
  });
}

AC_API ac_result ac_preview_set_frame_ready_callback(ac_preview* preview, ac_frame_ready_fn fn, void* user_data) {
  return guard(__func__, [&]() -> ac_result {
    if (!is_live(preview)) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_set_frame_ready_callback: invalid handle");
    std::lock_guard<std::mutex> lock(preview->m);
    preview->on_frame = fn;
    preview->on_frame_ud = user_data;
    return AC_OK;
  });
}

AC_API ac_result ac_preview_acquire_frame(ac_preview* preview, ac_native_frame* out) {
  return guard(__func__, [&]() -> ac_result {
    if (!is_live(preview)) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_acquire_frame: invalid handle");
    if (out == nullptr || out->struct_size < sizeof(ac_native_frame)) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_acquire_frame: out_frame (struct_size) required");
    }
    std::lock_guard<std::mutex> lock(preview->m);
    if (preview->output.kind != AC_OUTPUT_WIN_DXGI_SHARED) {
      return set_error(AC_ERR_INVALID_STATE, "ac_preview_acquire_frame: output is not AC_OUTPUT_WIN_DXGI_SHARED");
    }
    if (!preview->latest) {
      return set_error(AC_ERR_NOT_FOUND, "ac_preview_acquire_frame: no frame yet%s%s",
                       preview->last_error.empty() ? "" : ": ", preview->last_error.c_str());
    }
    const std::shared_ptr<Slot>& s = preview->latest;
    ++s->refs;
    preview->acquired[s->frame_id] = s;
    out->frame_id = s->frame_id;
    out->frame_time = s->time;
    out->width = s->target->width;
    out->height = s->target->height;
    out->handle = s->target->shared_handle;
    return AC_OK;
  });
}

AC_API ac_result ac_preview_release_frame(ac_preview* preview, uint64_t frame_id) {
  return guard(__func__, [&]() -> ac_result {
    if (!is_live(preview)) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_release_frame: invalid handle");
    std::lock_guard<std::mutex> lock(preview->m);
    auto it = preview->acquired.find(frame_id);
    if (it == preview->acquired.end()) {
      return set_error(AC_ERR_NOT_FOUND, "ac_preview_release_frame: frame %llu not acquired",
                       static_cast<unsigned long long>(frame_id));
    }
    if (--it->second->refs <= 0) {
      preview->acquired.erase(it);
      if (preview->starved) {
        preview->starved = false;
        preview->request_render();
      }
    }
    return AC_OK;
  });
}

AC_API ac_result ac_preview_read_pixels(ac_preview* preview, uint8_t* dst, int32_t dst_stride, int32_t width,
                                        int32_t height) {
  return guard(__func__, [&]() -> ac_result {
    if (!is_live(preview)) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_read_pixels: invalid handle");
    std::shared_ptr<Slot> s;
    {
      std::lock_guard<std::mutex> lock(preview->m);
      s = preview->latest;
    }
    if (!s) return set_error(AC_ERR_NOT_FOUND, "ac_preview_read_pixels: no frame yet");
    if (dst == nullptr || width != s->target->width || height != s->target->height || dst_stride < width * 4) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_read_pixels: need %dx%d and stride >= %d",
                       s->target->width, s->target->height, s->target->width * 4);
    }
    std::string msg;
    std::lock_guard<std::mutex> g(preview->gpu);
    if (!preview->comp || !preview->comp->read_rgba(*s->target, dst, dst_stride, &msg)) {
      return set_error(AC_ERR_GPU, "ac_preview_read_pixels: %s", msg.c_str());
    }
    return AC_OK;
  });
}

AC_API ac_result ac_preview_seek(ac_preview* preview, int64_t timeline_time, int32_t seek_mode) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PREVIEW("ac_preview_seek", preview);
    if (seek_mode != AC_SEEK_EXACT && seek_mode != AC_SEEK_SCRUB) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_seek: unknown seek_mode");
    }
    std::lock_guard<std::mutex> lock(preview->m);
    const int64_t t = std::max<int64_t>(0, timeline_time);
    preview->position.store(t);
    if (preview->playing) {
      preview->reanchor_locked(t);
    } else {
      preview->scrub_pending = seek_mode == AC_SEEK_SCRUB;
    }
    preview->request_render();
    return AC_OK;
  });
}

AC_API ac_result ac_preview_step(ac_preview* preview, int32_t frames) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PREVIEW("ac_preview_step", preview);
    const int64_t frame = preview->project->session->snapshot()->frame_fl();
    std::lock_guard<std::mutex> lock(preview->m);
    preview->pause_locked();  // step always pauses (F-007)
    // Snap to the frame grid, then move.
    const int64_t cur = preview->position.load() / frame * frame;
    preview->position.store(std::max<int64_t>(0, cur + static_cast<int64_t>(frames) * frame));
    preview->request_render();
    return AC_OK;
  });
}

AC_API int64_t ac_preview_get_position(ac_preview* preview) {
  if (preview == nullptr) return 0;
  return preview->position.load(std::memory_order_relaxed);  // leaf call: no registry lookup
}

AC_API int32_t ac_preview_get_state(ac_preview* preview) {
  if (!is_live(preview)) {
    set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_get_state: invalid handle");
    return AC_PLAYBACK_STOPPED;
  }
  std::lock_guard<std::mutex> lock(preview->m);
  return preview->project == nullptr ? AC_PLAYBACK_STOPPED : preview->state;
}

AC_API ac_result ac_preview_play(ac_preview* preview) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PREVIEW("ac_preview_play", preview);
    const ac::model::DocumentPtr doc = preview->project->session->snapshot();
    std::lock_guard<std::mutex> lock(preview->m);
    if (preview->playing) return AC_OK;
    // At (or within a frame of) the end: start over from 0.
    if (preview->position.load() >= doc->duration_fl() - doc->frame_fl()) preview->position.store(0);
    preview->playing = true;
    preview->reanchor_locked(preview->position.load());
    preview->state = preview->audio ? AC_PLAYBACK_BUFFERING : AC_PLAYBACK_PLAYING;
    preview->emit_state_locked();
    preview->request_render();
    return AC_OK;
  });
}

AC_API ac_result ac_preview_pause(ac_preview* preview) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PREVIEW("ac_preview_pause", preview);
    std::lock_guard<std::mutex> lock(preview->m);
    preview->pause_locked();
    return AC_OK;
  });
}

AC_API ac_result ac_preview_set_rate(ac_preview* preview, double rate) {
  return guard(__func__, [&]() -> ac_result {
    AC_CHECK_PREVIEW("ac_preview_set_rate", preview);
    if (!(rate >= 0.25 && rate <= 4.0)) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_set_rate: rate must be in [0.25, 4.0]");
    }
    std::lock_guard<std::mutex> lock(preview->m);
    if (preview->rate == rate) return AC_OK;
    if (preview->playing) {
      const int64_t t = preview->clock_locked();
      preview->position.store(t);
      preview->rate = rate;
      preview->reanchor_locked(t);
      preview->cv.notify_all();
    } else {
      preview->rate = rate;
    }
    return AC_OK;
  });
}

AC_API ac_result ac_preview_get_stats(ac_preview* preview, ac_preview_stats* out) {
  return guard(__func__, [&]() -> ac_result {
    if (!is_live(preview)) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_get_stats: invalid handle");
    if (out == nullptr || out->struct_size < sizeof(ac_preview_stats)) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_get_stats: out_stats (struct_size) required");
    }
    std::lock_guard<std::mutex> lock(preview->m);
    const uint32_t size = out->struct_size;
    std::memset(out, 0, sizeof(ac_preview_stats));
    out->struct_size = size;
    const double secs = std::chrono::duration<double>(Clock::now() - preview->stats_t0).count();
    out->fps_actual = secs > 0 ? preview->presented / secs : 0.0;
    out->frames_presented = preview->presented;
    out->frames_dropped = preview->dropped;
    out->decode_ms_p95 = p95(preview->decode_ms);
    out->render_ms_p95 = p95(preview->render_ms);
    out->render_scale_pct = 100;
    if (!preview->av_offsets.empty()) {
      double sum = 0;
      for (double v : preview->av_offsets) sum += v;
      out->av_offset_ms = sum / static_cast<double>(preview->av_offsets.size());
    }
    out->hw_decode_active = preview->hw_all ? 1 : 0;
    return AC_OK;
  });
}

AC_API ac_result ac_preview_reset_stats(ac_preview* preview) {
  return guard(__func__, [&]() -> ac_result {
    if (!is_live(preview)) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_preview_reset_stats: invalid handle");
    std::lock_guard<std::mutex> lock(preview->m);
    preview->render_ms.clear();
    preview->decode_ms.clear();
    preview->av_offsets.clear();
    preview->presented = preview->dropped = 0;
    preview->stats_t0 = Clock::now();
    return AC_OK;
  });
}

}  // extern "C"

#else  // !AC_HAVE_PREVIEW: other platforms / no FFmpeg

struct ac_preview {
  int unused;
};

namespace ac::api {
void detach_previews_of(ac_project*) {}
void preview_force_software_decode(ac_preview*, bool) {}
const char* preview_adapter_name(ac_preview*) { return ""; }
void previews_on_project_changed(ac_project*) {}
void preview_use_null_audio_device(bool) {}
const char* preview_audio_backend(ac_preview*) { return ""; }
void preview_audio_counters(ac_preview*, int64_t* a, int64_t* b, int64_t* c) { *a = *b = *c = 0; }
}  // namespace ac::api

#define AC_PREVIEW_UNAVAILABLE(fn) \
  return guard(fn, [&]() -> ac_result { return set_error(AC_ERR_NOT_IMPLEMENTED, "%s: %s", fn, kNotHere); })

extern "C" {
AC_API ac_result ac_preview_create(ac_project*, const ac_preview_config*, ac_preview** out_preview) {
  if (out_preview != nullptr) *out_preview = nullptr;
  AC_PREVIEW_UNAVAILABLE("ac_preview_create");
}
AC_API void ac_preview_destroy(ac_preview*) { ac::api::clear_error(); }
AC_API ac_result ac_preview_set_output(ac_preview*, const ac_output_target*) {
  AC_PREVIEW_UNAVAILABLE("ac_preview_set_output");
}
AC_API ac_result ac_preview_set_frame_ready_callback(ac_preview*, ac_frame_ready_fn, void*) {
  AC_PREVIEW_UNAVAILABLE("ac_preview_set_frame_ready_callback");
}
AC_API ac_result ac_preview_acquire_frame(ac_preview*, ac_native_frame*) {
  AC_PREVIEW_UNAVAILABLE("ac_preview_acquire_frame");
}
AC_API ac_result ac_preview_release_frame(ac_preview*, uint64_t) { AC_PREVIEW_UNAVAILABLE("ac_preview_release_frame"); }
AC_API ac_result ac_preview_read_pixels(ac_preview*, uint8_t*, int32_t, int32_t, int32_t) {
  AC_PREVIEW_UNAVAILABLE("ac_preview_read_pixels");
}
AC_API ac_result ac_preview_play(ac_preview*) { AC_PREVIEW_UNAVAILABLE("ac_preview_play"); }
AC_API ac_result ac_preview_pause(ac_preview*) { AC_PREVIEW_UNAVAILABLE("ac_preview_pause"); }
AC_API ac_result ac_preview_seek(ac_preview*, int64_t, int32_t) { AC_PREVIEW_UNAVAILABLE("ac_preview_seek"); }
AC_API ac_result ac_preview_step(ac_preview*, int32_t) { AC_PREVIEW_UNAVAILABLE("ac_preview_step"); }
AC_API int64_t ac_preview_get_position(ac_preview*) {
  set_error(AC_ERR_NOT_IMPLEMENTED, "ac_preview_get_position: %s", kNotHere);
  return 0;
}
AC_API int32_t ac_preview_get_state(ac_preview*) {
  set_error(AC_ERR_NOT_IMPLEMENTED, "ac_preview_get_state: %s", kNotHere);
  return AC_PLAYBACK_STOPPED;
}
AC_API ac_result ac_preview_set_rate(ac_preview*, double) { AC_PREVIEW_UNAVAILABLE("ac_preview_set_rate"); }
AC_API ac_result ac_preview_get_stats(ac_preview*, ac_preview_stats*) { AC_PREVIEW_UNAVAILABLE("ac_preview_get_stats"); }
AC_API ac_result ac_preview_reset_stats(ac_preview*) { AC_PREVIEW_UNAVAILABLE("ac_preview_reset_stats"); }
}  // extern "C"

#endif
