#include "render/timeline_renderer.h"

#if defined(AC_HAVE_GPU)

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <utility>

#include "model/background.h"
#include "model/motion.h"
#include "model/mutes.h"
#include "model/overlay.h"
#include "render/layout.h"

namespace ac::render {

void TimelineRenderer::clear() {
  sources_.clear();
  failed_.clear();
  texts_.clear();
  backgrounds_.clear();
}

// Covers the canvas with the picture; without it the canvas stays black.
void TimelineRenderer::draw_background_image(const std::string& id, const model::Document& doc,
                                             const PathResolver& resolve) {
  const model::MediaRef* m = doc.find_media(id);
  if (m == nullptr || m->kind != model::MediaKind::Image) return;
  auto it = backgrounds_.find(id);
  if (it == backgrounds_.end()) {
    if (failed_.count(id) != 0) return;
    auto image = std::make_unique<StillImage>();
    std::string msg;
    const AVFrame* frame = nullptr;
    const std::string path = resolve ? resolve(*m) : std::string();
    if (path.empty() || image->source.open(path, gfx_, false, &msg) != AC_OK ||
        image->source.frame_at(0, &frame, &msg) != AC_OK ||
        !image->source.uploader().upload(gfx_, frame, &image->tex, &msg)) {
      failed_.insert(id);
      return;
    }
    if (backgrounds_.size() >= 4) backgrounds_.clear();
    it = backgrounds_.emplace(id, std::move(image)).first;
  }
  const StillImage& image = *it->second;
  const model::Settings& s = doc.settings;
  comp_.draw(image.tex, cover_quad(false, false, 0, s.canvas_w, s.canvas_h, image.tex.width, image.tex.height,
                                   image.source.rotation()));
}

// Text clips visible at t, drawn above every picture layer in track order.
// frame_rows: {top, bottom, centre x} of the main-track picture in canvas
// pixels, or nullptr (default 16:9 frame).
void TimelineRenderer::draw_texts(const model::Document& doc, int64_t t, int32_t rw, int32_t rh,
                                  const float* frame_rows) {
  if (!fonts_) return;
  const int32_t cw = doc.settings.canvas_w;
  const int32_t ch = doc.settings.canvas_h;
  const float sx = static_cast<float>(rw) / static_cast<float>(cw);
  const float sy = static_cast<float>(rh) / static_cast<float>(ch);
  text::Anchor an = text::default_anchor(static_cast<float>(rw), static_cast<float>(rh));
  if (frame_rows != nullptr) {
    an.frame_top = frame_rows[0] * sy;
    an.frame_bottom = frame_rows[1] * sy;
    an.center_x = frame_rows[2] * sx;
  }
  std::set<std::string> seen;
  for (const auto& track : doc.tracks) {
    if (track->hidden || (track->type != model::TrackType::Text && track->type != model::TrackType::Subtitle)) continue;
    for (const auto& c : track->items) {
      if (c->type != model::ClipType::Text || !c->text.is_object()) continue;
      if (t < c->start_fl || t >= c->end_fl()) continue;
      const model::Json hidden = track->type == model::TrackType::Subtitle ? model::censored_text(doc, *c) : model::Json();
      const model::Json& shown = hidden.is_null() ? c->text : hidden;
      text::TextSpec spec;
      try {
        spec = text::TextSpec::from_json(shown);
      } catch (const std::exception&) {
        continue;
      }
      const text::TextStyle* st = text::find_style(spec.preset);
      const int active = spec.active_word(t - c->start_fl);
      char anchor_key[160];
      std::snprintf(anchor_key, sizeof(anchor_key), "|%d|%d|%.3f|%.3f|%.3f|%d", rw, rh, an.frame_top,
                    an.frame_bottom, an.center_x, active);
      const std::string key = shown.dump() + anchor_key;
      seen.insert(c->id);
      auto& slot = texts_[c->id];
      if (!slot) slot = std::make_unique<TextEntry>();
      TextEntry& e = *slot;
      // Motion (F-016) places the finished bitmap; only typing needs a new one.
      const model::MotionState move =
          track->type == model::TrackType::Text ? model::motion_state(*c, t) : model::MotionState{};
      const auto shown_now = [&] {
        const int n = move.typed < 1 ? model::typed_count(move.typed, e.letters) : e.letters;
        return n < e.letters ? n : -1;
      };
      if (e.key != key || e.shown != shown_now()) {
        if (e.key == key && !e.empty && !e.bitmap.empty()) {  // one more letter
          const int before = std::exchange(e.shown, shown_now());
          text::retype_text(e.layout, spec, *st, *e.font, an, active, before, e.shown, &e.bitmap);
        } else {
          e.key = key;
          e.empty = true;
          e.bitmap = {};
          const text::ResolvedFont rf = fonts_->resolve(spec.font, text::font_chain(*st));
          if (!rf.font) continue;
          e.font = rf.font;
          e.layout = text::layout_text(spec, *st, *rf.font);
          e.letters = e.layout.letters();
          e.shown = shown_now();
          e.bitmap = text::render_text(e.layout, spec, *st, *rf.font, an, active, e.shown);
        }
        text::TextBitmap& bmp = e.bitmap;
        if (bmp.empty()) continue;
        ac::media::FramePtr f(av_frame_alloc());
        f->format = AV_PIX_FMT_RGBA;
        f->width = bmp.w;
        f->height = bmp.h;
        f->data[0] = bmp.rgba.data();
        f->linesize[0] = bmp.w * 4;
        std::string msg;
        if (!e.uploader.upload(gfx_, f.get(), &e.tex, &msg)) continue;
        e.x = bmp.x;
        e.y = bmp.y;
        e.w = bmp.w;
        e.h = bmp.h;
        e.empty = false;
        const model::Motion m = model::motion_of(*c);
        if (m.in.kind != model::MotionKind::Type && m.out.kind != model::MotionKind::Type) e.bitmap = {};
      }
      if (e.empty || move.opacity <= 0) continue;
      // Output pixels -> canvas units; the bitmap lands 1:1 on the pixel grid.
      const double x0 = e.x / static_cast<double>(sx), x1 = (e.x + e.w) / static_cast<double>(sx);
      const double y0 = e.y / static_cast<double>(sy), y1 = (e.y + e.h) / static_cast<double>(sy);
      Quad q;
      q.pos = {Vec2{x0, y0}, Vec2{x1, y0}, Vec2{x0, y1}, Vec2{x1, y1}};
      q.uv = {Vec2{0, 0}, Vec2{1, 0}, Vec2{0, 1}, Vec2{1, 1}};
      gfx::FrameTexture tex = e.tex;
      if (move.moved()) {
        tex.mode = gfx::kSoftAlpha;  // no longer on the pixel grid
        const double mx = (x0 + x1) / 2, my = (y0 + y1) / 2;
        for (Vec2& p : q.pos) p = {mx + (p.x - mx) * move.scale + move.dx, my + (p.y - my) * move.scale + move.dy};
      }
      comp_.draw(tex, q, static_cast<float>(move.opacity));
    }
  }
  for (auto it = texts_.begin(); it != texts_.end();) {
    it = seen.count(it->first) != 0 ? std::next(it) : texts_.erase(it);
  }
}

void TimelineRenderer::render(const model::Document& doc, int64_t t, gfx::RenderTarget& target,
                              const PathResolver& resolve, bool fast, RenderStats* stats) {
  using Clock = std::chrono::steady_clock;
  const gfx::AutoreleaseScope scope;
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
  const model::Background back = model::background_at(doc, clamp_time(doc, t));
  if (back.type == model::BackgroundType::Color) bg = parse_rgba(back.color);
  comp_.begin(target, rect, cw, ch, bg);
  if (back.type == model::BackgroundType::Image) draw_background_image(back.media_id, doc, resolve);
  float frame_rows[3] = {0, 0, 0};
  bool have_frame = false;
  for (const Layer& l : layers_at(doc, t)) {
    // The main picture is needed even when it does not show: text goes by its place.
    const auto opacity = static_cast<float>(model::opacity_of(*l.clip));
    if (opacity <= 0 && l.track_index != 0) continue;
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
    src.set_sparse(l.clip->type == model::ClipType::Video && l.clip->speed.num >= kSparseSpeed * l.clip->speed.den);
    if (src.frame_at(l.source_fl, &frame, &msg, fast, &approx) != AC_OK) continue;
    st.approx = st.approx || approx;
    gfx::FrameTexture tex;
    if (!src.uploader().upload(gfx_, frame, &tex, &msg)) continue;
    st.decode_ms += std::chrono::duration<double, std::milli>(Clock::now() - d0).count();
    st.all_hw = st.all_hw && tex.hardware;
    st.any = true;
    // One quad for the whole picture, or one per region of its layout (F-064):
    // all from this same frame.
    struct Part {
      Quad quad;
      QuadShape shape;
    };
    std::vector<Part> parts;
    const std::vector<model::RegionLayer> regions = model::regions_of(*l.clip);
    if (regions.empty()) {
      Part whole{layout_quad(l.clip->transform, cw, ch, tex.width, tex.height, src.rotation()), {}};
      if (l.track_index != 0) {
        const model::ClipFrame f = model::frame_of(*l.clip);
        whole.shape = frame_shape(whole.quad, f.radius, f.border, f.border_color);
      }
      parts.push_back(whole);
    } else {
      for (const auto& r : regions) {
        if (r.hidden) continue;
        Part p;
        p.quad = region_quad(r, cw, ch, tex.width, tex.height, src.rotation(), &p.shape);
        parts.push_back(p);
      }
    }
    if (l.track_index == 0 && back.type == model::BackgroundType::Blur) {
      // The same frame, whole: not the crop, the position or the regions.
      model::Transform turn = regions.empty() ? l.clip->transform : model::Transform{};
      comp_.draw_blurred(tex, cover_quad(turn.flip_h, turn.flip_v, turn.rotation_deg, cw, ch, tex.width, tex.height,
                                         src.rotation()),
                         back.blur * std::min(cw, ch) / 1080.0);
    }
    if (l.track_index == 0 && !have_frame && !parts.empty()) {
      const Vec2 first = parts[0].quad.pos[0];
      double top = first.y, bottom = first.y, left = first.x, right = first.x;
      for (const Part& part : parts) {
        for (const auto& p : part.quad.pos) {
          top = std::min(top, p.y);
          bottom = std::max(bottom, p.y);
          left = std::min(left, p.x);
          right = std::max(right, p.x);
        }
      }
      frame_rows[0] = static_cast<float>(top);
      frame_rows[1] = static_cast<float>(bottom);
      frame_rows[2] = static_cast<float>((left + right) / 2);
      // Titles sit above the picture, captions below it. A layout that fills
      // the canvas leaves no room there: use the usual places.
      have_frame = regions.empty() || (top > ch * 0.12 && bottom < ch * 0.9);
    }
    if (opacity <= 0) continue;
    if (tex.has_alpha) tex.mode = gfx::kSoftAlpha;
    // Regions fade as one picture, not each over the other.
    const bool group = opacity < 1 && parts.size() > 1 && comp_.begin_group();
    for (const Part& p : parts) comp_.draw(tex, p.quad, group ? 1.0f : opacity, &p.shape);
    if (group) comp_.end_group(opacity);
  }
  draw_texts(doc, t, rw, rh, have_frame ? frame_rows : nullptr);
  comp_.finish();
  if (stats != nullptr) *stats = st;
}

}  // namespace ac::render

#endif
