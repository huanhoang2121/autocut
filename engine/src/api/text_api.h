// Text helpers shared by the project API (BE-TEXT).
#pragma once

#include <functional>
#include <string>
#include <vector>

#include <nlohmann/json.hpp>

#include "asr/words.h"
#include "autocut_engine.h"
#include "model/types.h"

namespace ac::api {

// Layout (lines, widths, flags, font used) of a text clip's "text" object.
// Throws std::invalid_argument ("<code>: <detail>") on bad input,
// std::runtime_error when no font at all is available.
nlohmann::json text_layout_json(ac_engine* engine, const nlohmann::json& text_obj);

// Tells if a phrase fits one line of a caption with this look (null = the
// karaoke template). Valid as long as the engine; one thread.
std::function<bool(const std::vector<asr::Word>&)> caption_fits(ac_engine* engine, const nlohmann::json& look);

// "font_missing" warnings (one per missing font reference) for a document.
nlohmann::json missing_font_warnings(ac_engine* engine, const model::Document& doc);

// AC_EVENT_FONT_MISSING for each "font_missing" warning.
void push_font_missing_events(ac_engine* engine, const std::string& project_id, const nlohmann::json& warnings);

}  // namespace ac::api
