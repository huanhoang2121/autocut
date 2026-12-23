// Text layer and font C API (BE-TEXT, engine-api.md §6.7): font listing,
// text measuring, and helpers used by api_project (layout in command results,
// missing-font warnings at project open).
#include <map>
#include <stdexcept>
#include <string>

#include "api/api_util.h"
#include "api/engine_impl.h"
#include "api/text_api.h"
#include "autocut_engine.h"
#include "text/text_layer.h"

using ac::api::guard;
using ac::api::set_error;
using Json = nlohmann::json;

namespace ac::api {

Json text_layout_json(ac_engine* engine, const Json& text_obj) {
  const text::TextSpec spec = text::TextSpec::from_json(text_obj);
  const text::TextStyle* st = text::find_style(spec.preset);
  const text::ResolvedFont rf = engine->fonts->resolve(spec.font, text::font_chain(*st));
  if (!rf.font) throw std::runtime_error("no font available (resources folder missing?)");
  text::TextLayout l = text::layout_text(spec, *st, *rf.font);
  l.font_fallback = rf.fallback;
  l.font_reason = rf.reason;
  l.font = spec.font;
  if (rf.fallback) l.font = rf.used;
  return l.to_json();
}

Json missing_font_warnings(ac_engine* engine, const model::Document& doc) {
  // One warning per distinct missing font reference.
  std::map<std::string, Json> missing;
  for (const auto& t : doc.tracks) {
    for (const auto& c : t->items) {
      if (c->type != model::ClipType::Text || !c->text.is_object()) continue;
      text::TextSpec spec;
      try {
        spec = text::TextSpec::from_json(c->text);
      } catch (const std::exception&) {
        continue;  // invalid text objects are not drawn
      }
      // Template fonts are checked too: a missing bundled font means a damaged
      // install, and the user is told either way (F-015 2a.7).
      const text::TextStyle* st = text::find_style(spec.preset);
      const text::ResolvedFont rf = engine->fonts->resolve(spec.font, text::font_chain(*st));
      if (!rf.fallback) continue;
      // One warning per (wanted font, substitute) pair.
      // Optical size is a rendering detail of the template, not a different
      // font: title and subtitle share one warning.
      Json wanted = spec.font.to_json();
      Json used = rf.used.to_json();
      wanted.erase("opsz");
      used.erase("opsz");
      const std::string key = wanted.dump() + "|" + used.dump();
      auto it = missing.find(key);
      if (it == missing.end()) {
        it = missing
                 .emplace(key, Json{{"code", "font_missing"},
                                    {"clipIds", Json::array()},
                                    {"font", spec.font.to_json()},
                                    {"fallback", rf.used.to_json()},
                                    {"reason", rf.reason}})
                 .first;
      }
      it->second["clipIds"].push_back(c->id);
    }
  }
  Json out = Json::array();
  for (auto& [k, v] : missing) out.push_back(std::move(v));
  return out;
}

void push_font_missing_events(ac_engine* engine, const std::string& project_id, const Json& warnings) {
  for (const auto& w : warnings) {
    if (w.value("code", std::string()) != "font_missing") continue;
    OwnedEvent ev;
    ev.type = AC_EVENT_FONT_MISSING;
    ev.object_id = project_id;
    Json j = w;
    j.erase("code");
    ev.json = j.dump();
    engine->events.push(std::move(ev));
  }
}

}  // namespace ac::api

extern "C" {

AC_API ac_result ac_font_list_start(ac_engine* engine, int32_t flags, ac_task_id* out_task) {
  return guard(__func__, [&]() -> ac_result {
    if (out_task != nullptr) *out_task = 0;
    if (!ac::api::is_live_engine(engine))
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_font_list_start: invalid engine handle");
    if (out_task == nullptr) return set_error(AC_ERR_INVALID_ARGUMENT, "ac_font_list_start: out_task is NULL");
    if ((flags & ~(AC_FONT_LIST_SYSTEM | AC_FONT_LIST_RESCAN)) != 0)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_font_list_start: unknown flags 0x%x", static_cast<unsigned>(flags));
    const bool system = (flags & AC_FONT_LIST_SYSTEM) != 0;
    const bool rescan = (flags & AC_FONT_LIST_RESCAN) != 0;
    const ac_task_id id = engine->start_task(
        "font.list", ac::core::TaskPriority::User,
        [fonts = engine->fonts, system, rescan](ac::core::TaskContext&, ac::api::ProgressReporter&) {
          return ac::api::TaskOutcome{AC_OK, fonts->list_json(system, rescan).dump(), std::string()};
        });
    if (id == 0) return set_error(AC_ERR_INVALID_STATE, "ac_font_list_start: engine is shutting down");
    *out_task = id;
    return AC_OK;
  });
}

AC_API ac_result ac_text_measure(ac_engine* engine, const char* text_json, char** out_json) {
  return guard(__func__, [&]() -> ac_result {
    if (out_json != nullptr) *out_json = nullptr;
    if (!ac::api::is_live_engine(engine))
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_text_measure: invalid engine handle");
    if (text_json == nullptr || out_json == nullptr)
      return set_error(AC_ERR_INVALID_ARGUMENT, "ac_text_measure: text_json and out_json are required");
    const Json in = Json::parse(text_json, nullptr, false);
    if (in.is_discarded()) return set_error(AC_ERR_INVALID_ARGUMENT, "bad_json: text_json is not valid JSON");
    Json out;
    try {
      out = ac::api::text_layout_json(engine, in);
    } catch (const std::invalid_argument& e) {
      return set_error(AC_ERR_INVALID_ARGUMENT, "%s", e.what());
    } catch (const std::runtime_error& e) {
      return set_error(AC_ERR_NOT_FOUND, "font_not_found: %s", e.what());
    }
    char* s = ac::api::dup_cstring(out.dump());
    if (s == nullptr) return set_error(AC_ERR_NO_MEMORY, "ac_text_measure: out of memory");
    *out_json = s;
    return AC_OK;
  });
}

}  // extern "C"
