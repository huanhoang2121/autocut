#include "render/timeline_renderer.h"

#if defined(_WIN32) && defined(AC_HAVE_FFMPEG)

#include <algorithm>
#include <chrono>
#include <cmath>

#include "render/layout.h"

namespace ac::render {

void TimelineRenderer::clear() {
  sources_.clear();
  failed_.clear();
}

void TimelineRenderer::render(const model::Document& doc, int64_t t, gfx::RenderTarget& target,
                              const PathResolver& resolve, bool fast, RenderStats* stats) {
  using Clock = std::chrono::steady_clock;
  RenderStats st;
  const int32_t cw = doc.settings.canvas_w;
  const int32_t ch = doc.settings.canvas_h;
  const int32_t tw = target.width;
  const int32_t th = target.height;
  const double s = std::min(static_cast<double>(tw) / cw, static_cast<double>(th) / ch);
  const int32_t rw = std::max(1, static_cast<int32_t>(std::lround(cw * s)));
  const int32_t rh = std::max(1, static_cast<int32_t>(std::lround(ch * s)));
  const std::array<int32_t, 4> rect{(tw - rw) / 2, (th - rh) / 2, rw, rh};
  std::array<float, 4> bg{0, 0, 0, 1};
  if (doc.settings.background.value("type", "") == "color") {
    bg = parse_rgba(doc.settings.background.value("rgba", "#000000FF"));
  }
  comp_.begin(target, rect, cw, ch, bg);
  for (const Layer& l : layers_at(doc, t)) {
    std::string msg;
    auto it = sources_.find(l.media->id);
    if (it == sources_.end()) {
      if (failed_.count(l.media->id) != 0) continue;
      const std::string path = resolve ? resolve(*l.media) : std::string();
      auto src = std::make_unique<FrameSource>();
      if (path.empty() || src->open(path, gfx_, !force_sw_, &msg) != AC_OK) {
        failed_.insert(l.media->id);  // offline / unreadable: nothing drawn (placeholder later)
        continue;
      }
      it = sources_.emplace(l.media->id, std::move(src)).first;
    }
    FrameSource& src = *it->second;
    const auto d0 = Clock::now();
    const AVFrame* frame = nullptr;
    bool approx = false;
    if (src.frame_at(l.source_fl, &frame, &msg, fast, &approx) != AC_OK) continue;
    st.approx = st.approx || approx;
    gfx::FrameTexture tex;
    if (!src.uploader().upload(gfx_, frame, &tex, &msg)) continue;
    st.decode_ms += std::chrono::duration<double, std::milli>(Clock::now() - d0).count();
    st.all_hw = st.all_hw && tex.hardware;
    st.any = true;
    comp_.draw(tex, layout_quad(l.clip->transform, cw, ch, tex.width, tex.height, src.rotation()));
  }
  comp_.finish();
  if (stats != nullptr) *stats = st;
}

}  // namespace ac::render

#endif
