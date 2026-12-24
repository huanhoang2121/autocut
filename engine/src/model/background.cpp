#include "model/background.h"

#include <algorithm>
#include <cmath>
#include <set>

namespace ac::model {
namespace {

[[noreturn]] void bad_background(const std::string& detail) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_background", detail);
}

bool is_hex(const std::string& s, size_t digits) {
  return s.size() == digits + 1 && s[0] == '#' && s.find_first_not_of("0123456789abcdefABCDEF", 1) == std::string::npos;
}

Json color_json(std::string color) {
  std::transform(color.begin(), color.end(), color.begin(),
                 [](char c) { return c >= 'a' && c <= 'f' ? static_cast<char>(c - 'a' + 'A') : c; });
  return Json{{"type", "color"}, {"color", color}, {"rgba", color + "FF"}};
}

// The stored form of the "background" of a command.
Json checked(const Editor& ed, const Json& j) {
  if (!j.is_object()) bad_background("must be an object or null");
  const auto text = [&](const char* key) {
    const auto it = j.find(key);
    if (it == j.end() || !it->is_string()) bad_background(std::string("missing string '") + key + "'");
    return it->get<std::string>();
  };
  const std::string type = text("type");
  if (type == "color") {
    const std::string c = text("color");
    if (!is_hex(c, 6)) bad_background("color must be #RRGGBB");
    return color_json(c);
  }
  if (type == "blur") {
    Json blur = j.value("blur", Json(kDefaultBlur));
    if (!blur.is_number() || !(blur.get<double>() >= 0 && blur.get<double>() <= kMaxBlur)) bad_background("blur must be 0 .. 100");
    return Json{{"type", "blur"}, {"blur", std::move(blur)}};
  }
  if (type == "image") {
    const Id id = text("mediaId");
    if (ed.media(id).kind != MediaKind::Image) bad_background(id + " is not a picture");
    return Json{{"type", "image"}, {"mediaId", id}};
  }
  bad_background("unknown type " + type);
}

}  // namespace

Json upgrade_background(Json j) {
  if (!j.is_object() || j.value("type", Json()) != "color" || j.contains("color")) return j;
  const Json rgba = j.value("rgba", Json());
  if (rgba.is_string() && (is_hex(rgba.get<std::string>(), 8) || is_hex(rgba.get<std::string>(), 6)))
    j["color"] = rgba.get<std::string>().substr(0, 7);
  return j;
}

Json clip_background(const Clip& c) {
  if (!c.extra.is_object()) return nullptr;
  const auto it = c.extra.find("background");
  return it != c.extra.end() && it->is_object() ? *it : Json(nullptr);
}

Id background_media(const Json& j) {
  if (!j.is_object() || j.value("type", Json()) != "image") return {};
  const Json id = j.value("mediaId", Json());
  return id.is_string() ? id.get<Id>() : Id();
}

Background parse_background(const Json& j) {
  Background b;
  if (!j.is_object()) return b;
  const Json type = j.value("type", Json());
  if (type == "color") {
    for (const char* key : {"color", "rgba"}) {
      const Json v = j.value(key, Json());
      if (!v.is_string() || !(is_hex(v.get<std::string>(), 6) || is_hex(v.get<std::string>(), 8))) continue;
      b.color = v.get<std::string>().substr(0, 7);  // always opaque
      break;
    }
  } else if (type == "blur") {
    b.type = BackgroundType::Blur;
    const Json v = j.value("blur", Json());
    if (v.is_number() && std::isfinite(v.get<double>())) b.blur = std::clamp(v.get<double>(), 0.0, double{kMaxBlur});
  } else if (type == "image") {
    b.type = BackgroundType::Image;
    b.media_id = background_media(j);
  }
  return b;
}

const Clip* main_clip_at(const Document& doc, int64_t t) {
  for (const auto& c : doc.main_track().items)
    if (t >= c->start_fl && t < c->end_fl()) return c.get();
  return nullptr;
}

Background background_at(const Document& doc, int64_t t) {
  const Clip* c = main_clip_at(doc, t);
  const Json own = c != nullptr ? clip_background(*c) : Json(nullptr);
  return parse_background(own.is_null() ? doc.settings.background : own);
}

void cmd_set_background(Editor& ed, const Json& cmd, Json& result) {
  if (!cmd.contains("background")) bad_background("missing 'background' (object or null)");
  const Json& given = cmd["background"];
  const Json value = given.is_null() ? Json(nullptr) : checked(ed, given);
  if (!cmd.contains("clipIds") || cmd["clipIds"].is_null()) {
    ed.doc_mut().settings.background = value.is_null() ? Settings{}.background : value;
    return;
  }
  const auto ids = cmd["clipIds"].get<std::vector<Id>>();
  if (ids.empty() || std::set<Id>(ids.begin(), ids.end()).size() != ids.size())
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_command", "'clipIds' is empty or repeats a clip");
  size_t count = 0, skipped = 0;
  for (const Id& id : ids) {
    Clip c = ed.clip(id);
    if (ed.track_of(id) != 0) {
      ++skipped;
      continue;
    }
    if (!c.extra.is_object()) c.extra = Json::object();
    if (value.is_null()) c.extra.erase("background");
    else c.extra["background"] = value;
    ed.replace_clip(c);
    ++count;
  }
  if (count == 0)
    throw CommandError(AC_ERR_INVALID_ARGUMENT, "not_main_track", "only clips of the main track have a background");
  result["count"] = count;
  result["skipped"] = skipped;
}

}  // namespace ac::model
