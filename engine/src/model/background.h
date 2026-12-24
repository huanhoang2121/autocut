// Canvas background (F-004): Settings::background for the project and, for
// clips of the main track, Clip::extra["background"] over it.
//
//   {"type":"color","color":"#RRGGBB","rgba":"#RRGGBBFF"}   "rgba" = older files
//   {"type":"blur","blur":0..100}    px at a canvas of 1080, the whole source frame
//   {"type":"image","mediaId":"m_.."}
//
// A clip keeps its background on an overlay track, where it is not used.
#pragma once

#include <string>

#include "model/editor.h"

namespace ac::model {

inline constexpr int kMaxBlur = 100;
inline constexpr int kDefaultBlur = 40;

enum class BackgroundType { Color, Blur, Image };

struct Background {
  BackgroundType type = BackgroundType::Color;
  std::string color = "#000000";  // #RRGGBB or #RRGGBBAA
  double blur = kDefaultBlur;
  Id media_id;
};

// Older colours ({"rgba"} only) get "color"; anything else is kept as it is.
Json upgrade_background(Json j);
// The clip's own background, null = none.
Json clip_background(const Clip& c);
// Media of an image background, "" for the other types.
Id background_media(const Json& j);
// What is not understood is black.
Background parse_background(const Json& j);

// The main-track clip shown at t (also when the track is hidden), or null.
const Clip* main_clip_at(const Document& doc, int64_t t);
// Background shown at t: of the main-track clip there, else of the project.
Background background_at(const Document& doc, int64_t t);

// background.set {clipIds?, background: object | null}
void cmd_set_background(Editor& ed, const Json& cmd, Json& result);

}  // namespace ac::model
