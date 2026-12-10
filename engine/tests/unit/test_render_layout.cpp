// BE-6: pure compositing math and timeline evaluation (every platform).
#include <gtest/gtest.h>

#include <memory>

#include "core/flicks.h"
#include "render/layout.h"

using namespace ac::model;
using ac::render::layout_quad;

namespace {

constexpr int64_t S = ac::core::kFlicksPerSecond;

void expect_pt(const ac::render::Vec2& p, double x, double y) {
  EXPECT_NEAR(p.x, x, 1e-6);
  EXPECT_NEAR(p.y, y, 1e-6);
}

}  // namespace

TEST(RenderLayout, FitAndFillCentreTheSource) {
  Transform t;
  auto q = layout_quad(t, 1080, 1920, 320, 180, 0);  // 16:9 into 9:16
  expect_pt(q.pos[0], 0, 960 - 303.75);
  expect_pt(q.pos[3], 1080, 960 + 303.75);
  expect_pt(q.uv[0], 0, 0);
  expect_pt(q.uv[3], 1, 1);
  t.fit = FitMode::Fill;
  q = layout_quad(t, 1080, 1920, 320, 180, 0);
  EXPECT_NEAR(q.pos[3].y - q.pos[0].y, 1920, 1e-6);
  EXPECT_NEAR(q.pos[3].x - q.pos[0].x, 1920 * 320.0 / 180.0, 1e-6);
}

TEST(RenderLayout, ScalePositionRotationFlip) {
  Transform t;
  t.scale = 0.5;
  t.x = 0.25;
  t.y = -0.1;
  auto q = layout_quad(t, 1000, 1000, 100, 100, 0);
  expect_pt(q.pos[0], 750 - 250, 400 - 250);
  expect_pt(q.pos[3], 750 + 250, 400 + 250);
  t = Transform{};
  t.rotation_deg = 90;  // clockwise: top-left corner goes to top-right
  q = layout_quad(t, 1000, 1000, 100, 100, 0);
  expect_pt(q.pos[0], 1000, 0);
  expect_pt(q.pos[3], 0, 1000);
  t = Transform{};
  t.flip_h = true;
  q = layout_quad(t, 1000, 1000, 100, 100, 0);
  expect_pt(q.uv[0], 1, 0);
  expect_pt(q.uv[1], 0, 0);
}

TEST(RenderLayout, CropIsFittedAndMapsUv) {
  Transform t;
  t.crop = CropRect{0.25, 0.0, 0.5, 1.0};  // visible 160x180
  auto q = layout_quad(t, 1080, 1920, 320, 180, 0);
  EXPECT_NEAR(q.pos[1].x - q.pos[0].x, 1080, 1e-6);
  EXPECT_NEAR(q.pos[2].y - q.pos[0].y, 1215, 1e-6);
  expect_pt(q.uv[0], 0.25, 0);
  expect_pt(q.uv[3], 0.75, 1);
}

TEST(RenderLayout, StreamRotationSwapsSizeAndUv) {
  Transform t;
  auto q = layout_quad(t, 1080, 1920, 320, 180, 90);  // shown as 180x320 -> fills 9:16
  expect_pt(q.pos[0], 0, 0);
  expect_pt(q.pos[3], 1080, 1920);
  expect_pt(q.uv[0], 0, 1);  // display top-left = texture bottom-left
  expect_pt(q.uv[1], 0, 0);
  q = layout_quad(t, 1080, 1920, 320, 180, 270);
  expect_pt(q.uv[0], 1, 0);
  q = layout_quad(t, 1080, 1920, 320, 180, 180);
  expect_pt(q.uv[0], 1, 1);
}

TEST(RenderLayout, LayersAtTimeBottomToTop) {
  Document doc = make_empty_document("p", "p");
  auto media = std::make_shared<MediaRef>();
  media->id = "m1";
  doc.media.push_back(media);
  auto mk = [](const char* id, int64_t start, int64_t in, int64_t out) {
    auto c = std::make_shared<Clip>();
    c->id = id;
    c->media_id = "m1";
    c->start_fl = start;
    c->src_in_fl = in;
    c->src_out_fl = out;
    return c;
  };
  auto main = std::make_shared<Track>(*doc.tracks[0]);
  main->items = {mk("a", 0, 10 * S, 14 * S), mk("b", 4 * S, 0, 4 * S)};
  auto fast = std::make_shared<Clip>(*mk("c", 2 * S, 0, 8 * S));
  fast->speed = Speed{20, 10, true};  // 2x: 4 s on the timeline
  auto overlay = std::make_shared<Track>();
  overlay->id = "o";
  overlay->type = TrackType::Overlay;
  overlay->items = {fast};
  auto hidden = std::make_shared<Track>(*overlay);
  hidden->id = "h";
  hidden->hidden = true;
  doc.tracks = {main, overlay, hidden};

  auto l = ac::render::layers_at(doc, 3 * S);
  ASSERT_EQ(l.size(), 2u);
  EXPECT_EQ(l[0].clip->id, "a");
  EXPECT_EQ(l[0].source_fl, 13 * S);
  EXPECT_EQ(l[1].clip->id, "c");
  EXPECT_EQ(l[1].source_fl, 2 * S);  // 1 s into the clip at 2x
  l = ac::render::layers_at(doc, 100 * S);  // past the end: last frame
  ASSERT_EQ(l.size(), 1u);
  EXPECT_EQ(l[0].clip->id, "b");
  EXPECT_EQ(l[0].source_fl, 4 * S - S / 30);
}

TEST(RenderLayout, ParseBackgroundColour) {
  auto c = ac::render::parse_rgba("#FF000080");
  EXPECT_FLOAT_EQ(c[0], 1.0f);
  EXPECT_NEAR(c[3], 0.502f, 1e-3);
  c = ac::render::parse_rgba("#zzzzzz");
  EXPECT_FLOAT_EQ(c[0], 0.0f);
  EXPECT_FLOAT_EQ(c[3], 1.0f);
}
