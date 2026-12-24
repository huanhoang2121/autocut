// F-064: several regions of one clip as picture layers.
#include <gtest/gtest.h>

#include "model/region_layout.h"
#include "model_test_util.h"
#include "render/layout.h"

namespace ac::model {
namespace {

using testing::S;

Json rect(double x, double y, double w, double h) { return Json{{"x", x}, {"y", y}, {"w", w}, {"h", h}}; }
Json region(Json src, Json box, Json more = Json::object()) {
  Json j{{"src", std::move(src)}, {"box", std::move(box)}};
  j.update(more);
  return j;
}
Json face() { return region(rect(0, 0, 0.25, 0.5), rect(0, 0, 1, 0.5), {{"name", "Facecam"}}); }
Json game() { return region(rect(0.25, 0, 0.75, 1), rect(0, 0.5, 1, 0.5), {{"fit", "fill"}}); }

class RegionLayout : public testing::ModelTest {
 protected:
  void set(const std::string& id, Json regions) {
    ok({{"cmd", "layout.set"}, {"clipId", id}, {"regions", std::move(regions)}});
  }
};

TEST_F(RegionLayout, SetReplacesTheCropAndIsOneUndoStep) {
  const std::string a = append(add_video("a", 10 * S));
  ok({{"cmd", "clip.set_crop"}, {"clipId", a}, {"rect", rect(0, 0, 0.5, 0.5)}});
  set(a, {face(), game()});
  const auto list = regions_of(clip(a));
  ASSERT_EQ(list.size(), 2u);
  EXPECT_EQ(list[0].name, "Facecam");
  EXPECT_EQ(list[1].name, "Vùng 2");
  EXPECT_FALSE(list[0].id.empty());
  EXPECT_NE(list[0].id, list[1].id);
  EXPECT_EQ(list[1].fit, RegionFit::Fill);
  EXPECT_FALSE(clip(a).transform.crop.has_value());
  fails({{"cmd", "clip.set_transform"}, {"clipId", a}, {"scale", 2}}, AC_ERR_INVALID_STATE, "clip_has_layout");
  fails({{"cmd", "clip.set_crop"}, {"clipId", a}, {"rect", nullptr}}, AC_ERR_INVALID_STATE, "clip_has_layout");
  session_.undo(nullptr);
  EXPECT_FALSE(has_layout(clip(a)));
  EXPECT_TRUE(clip(a).transform.crop.has_value());
  session_.redo(nullptr);
  set(a, Json::array());
  EXPECT_FALSE(has_layout(clip(a)));
  ok({{"cmd", "clip.set_transform"}, {"clipId", a}, {"scale", 2}});
}

TEST_F(RegionLayout, LimitsAndBadValues) {
  const std::string a = append(add_video("a", 10 * S));
  const auto bad = [&](Json r, const char* why) {
    fails({{"cmd", "layout.set"}, {"clipId", a}, {"regions", Json::array({std::move(r)})}}, AC_ERR_INVALID_ARGUMENT, why);
  };
  bad(region(rect(0.8, 0, 0.3, 1), rect(0, 0, 1, 1)), "region_out_of_range");
  bad(region(rect(0, 0, 0.04, 1), rect(0, 0, 1, 1)), "region_too_small");
  bad(region(rect(0, 0, 1, 1), rect(0, 0, 0, 1)), "layer_out_of_range");
  bad(region(rect(0, 0, 1, 1), rect(0, 0, 1, 1), {{"borderColor", "red"}}), "bad_command");
  bad(region(rect(0, 0, 1, 1), rect(0, 0, 1, 1), {{"radius", "x"}}), "bad_command");
  bad(Json{{"src", rect(0, 0, 1, 1)}}, "bad_command");
  Json five = Json::array(), six;
  for (int i = 0; i < 5; ++i) five.push_back(face());
  six = five;
  six.push_back(face());
  set(a, five);
  fails({{"cmd", "layout.set"}, {"clipId", a}, {"regions", six}}, AC_ERR_INVALID_ARGUMENT, "too_many_regions");
  EXPECT_EQ(regions_of(clip(a)).size(), 5u);
  const auto r = [&] {
    set(a, Json::array({region(rect(0, 0, 1, 1), rect(-0.5, 0, 2, 1), {{"radius", 999}, {"border", -3}})}));  // may reach outside
    return regions_of(clip(a))[0];
  }();
  EXPECT_DOUBLE_EQ(r.radius, 200);
  EXPECT_DOUBLE_EQ(r.border, 0);
}

TEST_F(RegionLayout, FollowsSplitTrimDuplicateAndSaving) {
  const std::string a = append(add_video("a", 10 * S));
  set(a, {face(), game()});
  const std::string b = ok({{"cmd", "clip.split"}, {"clipId", a}, {"atFl", 4 * S}})["rightId"];
  EXPECT_EQ(regions_of(clip(b)).size(), 2u);
  set(b, Json::array({face()}));
  EXPECT_EQ(regions_of(clip(a)).size(), 2u);  // the halves are independent
  ok({{"cmd", "clip.trim"}, {"clipId", a}, {"edge", "end"}, {"deltaFl", -2 * S}});
  EXPECT_EQ(regions_of(clip(a)).size(), 2u);
  const Document back = document_from_json(to_json(*doc()));
  EXPECT_EQ(to_json(regions_of(*back.clip(a))[1]), to_json(regions_of(clip(a))[1]));
}

TEST_F(RegionLayout, ManyClipsInOneStepSkippingSound) {
  const std::string v = add_video("a", 10 * S);
  std::vector<std::string> ids;
  for (int i = 0; i < 100; ++i) ids.push_back(append(v));
  ids.push_back(insert(add_audio("m", 5 * S), 0, "audio"));
  const Json r = ok({{"cmd", "layout.set"}, {"clipIds", ids}, {"regions", {face(), game()}}});
  EXPECT_EQ(r["count"], 100);
  EXPECT_EQ(r["skipped"], 1);
  EXPECT_EQ(regions_of(clip(ids[99])).size(), 2u);
  session_.undo(nullptr);
  EXPECT_FALSE(has_layout(clip(ids[0])));
  EXPECT_FALSE(has_layout(clip(ids[99])));
  fails({{"cmd", "layout.set"}, {"clipId", ids[100]}, {"regions", Json::array({face()})}}, AC_ERR_INVALID_ARGUMENT, "not_visual");
}

TEST_F(RegionLayout, FreeLayersKeepTheirShapeOnAnotherCanvas) {
  const std::string a = append(add_video("a", 10 * S));
  set(a, {region(rect(0, 0, 0.5, 0.5), rect(0.25, 0.4, 0.5, 0.2)), game()});
  const auto before = regions_of(clip(a));
  ok({{"cmd", "project.set_aspect"}, {"aspect", "16:9"}});
  const auto now = regions_of(clip(a));
  const double was = (before[0].box.w * 1080) / (before[0].box.h * 1920);
  EXPECT_NEAR((now[0].box.w * 1920) / (now[0].box.h * 1080), was, 1e-9);
  EXPECT_NEAR(now[0].box.y + now[0].box.h / 2, 0.5, 1e-9);  // same centre
  EXPECT_EQ(now[1].box, before[1].box);                     // slots follow the canvas
}

TEST(RegionQuad, CoversFitsAndFlips) {
  RegionLayer r;
  r.src = {0.5, 0, 0.5, 1};      // 960 x 1080 of 1920 x 1080
  r.box = {0, 0, 1, 0.5};        // 1080 x 960
  r.fit = RegionFit::Fill;
  render::QuadShape sh;
  render::Quad q = render::region_quad(r, 1080, 1920, 1920, 1080, 0, &sh);
  EXPECT_NEAR(q.pos[3].x, 1080, 1e-9);
  EXPECT_NEAR(q.pos[3].y, 960, 1e-9);
  EXPECT_NEAR(q.uv[0].x, 0.5, 1e-9);                         // whole width,
  EXPECT_NEAR(q.uv[2].y - q.uv[0].y, 960.0 * 960 / 1080 / 1080, 1e-9);  // middle of the height
  EXPECT_NEAR(q.uv[0].y + q.uv[2].y, 1.0, 1e-9);
  EXPECT_EQ(sh.half_w, 0);
  r.fit = RegionFit::Fit;
  r.radius = 200;
  r.flip_h = true;
  q = render::region_quad(r, 1080, 1920, 1920, 1080, 0, &sh);
  EXPECT_NEAR(q.pos[3].x - q.pos[0].x, 960 * 960.0 / 1080, 1e-9);
  EXPECT_NEAR(q.pos[0].x + q.pos[3].x, 1080, 1e-9);
  EXPECT_NEAR(q.uv[0].x, 1.0, 1e-9);
  EXPECT_NEAR(sh.radius, 200, 1e-9);
  // A phone video turned by its metadata: regions are drawn on the upright picture.
  r = RegionLayer{};
  r.src = {0, 0, 1, 0.5};
  r.box = {0, 0, 1, 1};
  q = render::region_quad(r, 1080, 960, 1920, 1080, 90, nullptr);
  EXPECT_NEAR(q.uv[0].x, 0, 1e-9);
  EXPECT_NEAR(q.uv[0].y, 1, 1e-9);
  EXPECT_NEAR(q.uv[2].x, 0.5, 1e-9);
}

}  // namespace
}  // namespace ac::model
