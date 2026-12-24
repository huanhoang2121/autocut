#include "model/region_layout.h"

#include <algorithm>
#include <cmath>
#include <set>

#include "text/unicode.h"

namespace ac::model {
namespace {

constexpr double kEps = 1e-6;

[[noreturn]] void bad(const std::string& detail) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_command", detail);
}

const char* name_of(RegionFit f) { return f == RegionFit::Fill ? "fill" : f == RegionFit::Fit ? "fit" : "free"; }

Json rect_json(const CropRect& r) { return Json{{"x", r.x}, {"y", r.y}, {"w", r.w}, {"h", r.h}}; }

CropRect read_rect(const Json& j) {
  CropRect r{j.at("x").get<double>(), j.at("y").get<double>(), j.at("w").get<double>(), j.at("h").get<double>()};
  if (!std::isfinite(r.x) || !std::isfinite(r.y) || !std::isfinite(r.w) || !std::isfinite(r.h)) bad("rectangle");
  return r;
}

bool is_color(const std::string& s) {
  return s.size() == 7 && s[0] == '#' && s.find_first_not_of("0123456789abcdefABCDEF", 1) == std::string::npos;
}

// Throws nlohmann exceptions on wrong types.
RegionLayer read_region(const Json& j) {
  RegionLayer r;
  r.id = j.value("id", std::string());
  r.name = j.value("name", std::string());
  r.src = read_rect(j.at("src"));
  r.box = read_rect(j.at("box"));
  const std::string f = j.value("fit", std::string("free"));
  if (f != "free" && f != "fill" && f != "fit") bad("fit must be free, fill or fit");
  r.fit = f == "fill" ? RegionFit::Fill : f == "fit" ? RegionFit::Fit : RegionFit::Free;
  r.radius = std::clamp(j.value("radius", 0.0), 0.0, kMaxCornerRadius);
  r.border = std::clamp(j.value("border", 0.0), 0.0, kMaxBorder);
  r.border_color = j.value("borderColor", std::string("#FFFFFF"));
  r.flip_h = j.value("flipH", false);
  r.hidden = j.value("hidden", false);
  return r;
}

void check(RegionLayer* r) {
  CropRect& s = r->src;
  if (s.x < -kEps || s.y < -kEps || s.x + s.w > 1 + kEps || s.y + s.h > 1 + kEps)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "region_out_of_range", "a region must stay inside the source");
  if (s.w < kMinCropFraction - kEps || s.h < kMinCropFraction - kEps)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "region_too_small", "a region is at least 5% of each side");
  s.x = std::clamp(s.x, 0.0, 1.0);
  s.y = std::clamp(s.y, 0.0, 1.0);
  s.w = std::min(s.w, 1.0 - s.x);
  s.h = std::min(s.h, 1.0 - s.y);
  const CropRect& b = r->box;
  if (b.w < 0.005 || b.h < 0.005 || b.w > 20 || b.h > 20 || std::fabs(b.x) > 20 || std::fabs(b.y) > 20)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "layer_out_of_range", "layer box");
  if (!is_color(r->border_color)) bad("borderColor must be #RRGGBB");
  if (text::utf8_decode(r->name).size() > 30) bad("a region name has at most 30 characters");
}

void store(Clip& c, const std::vector<RegionLayer>& list) {
  if (!c.extra.is_object()) c.extra = Json::object();
  if (list.empty()) {
    c.extra.erase("layout");
    return;
  }
  Json a = Json::array();
  for (const auto& r : list) a.push_back(to_json(r));
  c.extra["layout"] = Json{{"regions", std::move(a)}};
}

}  // namespace

Json to_json(const RegionLayer& r) {
  return Json{{"id", r.id},         {"name", r.name},     {"src", rect_json(r.src)},        {"box", rect_json(r.box)},
              {"fit", name_of(r.fit)}, {"radius", r.radius}, {"border", r.border}, {"borderColor", r.border_color},
              {"flipH", r.flip_h},  {"hidden", r.hidden}};
}

bool has_layout(const Clip& c) {
  if (!c.is_visual() || !c.extra.is_object()) return false;
  const auto it = c.extra.find("layout");
  return it != c.extra.end() && it->is_object() && it->contains("regions") && (*it)["regions"].is_array() &&
         !(*it)["regions"].empty();
}

std::vector<RegionLayer> regions_of(const Clip& c) {
  std::vector<RegionLayer> out;
  if (!has_layout(c)) return out;
  for (const auto& j : c.extra["layout"]["regions"]) {
    try {  // a file from another version: skip what is not understood
      RegionLayer r = read_region(j);
      check(&r);
      out.push_back(std::move(r));
    } catch (const nlohmann::json::exception&) {
    } catch (const CommandError&) {
    }
    if (out.size() == kMaxRegions) break;
  }
  return out;
}

bool is_layout_command(const std::string& cmd) { return cmd == "layout.set"; }

void apply_layout_command(Editor& ed, const std::string&, const Json& cmd, Json& result) {
  std::vector<Id> ids;
  std::vector<RegionLayer> list;
  try {
    if (cmd.contains("clipIds")) ids = cmd["clipIds"].get<std::vector<Id>>();
    else ids.push_back(cmd.at("clipId").get<Id>());
    const Json& regions = cmd.at("regions");
    if (!regions.is_array()) bad("'regions' must be a list");
    if (regions.size() > kMaxRegions)
      throw CommandError(AC_ERR_INVALID_ARGUMENT, "too_many_regions", "at most 5 regions per clip");
    for (const auto& j : regions) {
      RegionLayer r = read_region(j);
      check(&r);
      list.push_back(std::move(r));
    }
  } catch (const nlohmann::json::exception& e) {
    bad(std::string("layout.set: ") + e.what());
  }
  if (ids.empty()) bad("no clips");
  std::set<Id> used;
  for (size_t i = 0; i < list.size(); ++i) {
    RegionLayer& r = list[i];
    if (r.id.empty()) r.id = ed.ids().next("r");
    if (!used.insert(r.id).second) bad("duplicate region id " + r.id);
    if (r.name.empty()) r.name = "Vùng " + std::to_string(i + 1);
  }
  size_t count = 0, skipped = 0;
  for (const Id& id : ids) {
    Clip c = ed.clip(id);
    if (c.type != ClipType::Video && c.type != ClipType::Image) {
      ++skipped;
      continue;
    }
    // The layout takes the place of the crop and position; without a layout
    // the clip is whole again.
    if (!list.empty() || has_layout(c)) {
      const FitMode fit = c.transform.fit;
      c.transform = Transform{};
      c.transform.fit = fit;
    }
    store(c, list);
    ed.replace_clip(c);
    ++count;
  }
  if (count == 0) throw CommandError(AC_ERR_INVALID_ARGUMENT, "not_visual", "no clip with a picture");
  result["count"] = count;
  result["skipped"] = skipped;
}

void refit_layouts(Editor& ed, int32_t old_w, int32_t old_h) {
  const Settings& s = ed.doc().settings;
  if (s.canvas_w == old_w && s.canvas_h == old_h) return;
  // Height fraction that keeps the pixel shape of a box of the same width fraction.
  const double k = (static_cast<double>(s.canvas_w) / old_w) * (static_cast<double>(old_h) / s.canvas_h);
  std::vector<Clip> todo;
  for (const auto& t : ed.doc().tracks)
    for (const auto& c : t->items)
      if (has_layout(*c)) todo.push_back(*c);
  for (Clip& c : todo) {
    std::vector<RegionLayer> list = regions_of(c);
    for (auto& r : list) {
      if (r.fit != RegionFit::Free) continue;
      const double cy = r.box.y + r.box.h / 2;
      r.box.h = std::clamp(r.box.h * k, 0.005, 20.0);
      r.box.y = cy - r.box.h / 2;
    }
    store(c, list);
    ed.replace_clip(c);
  }
}

}  // namespace ac::model
