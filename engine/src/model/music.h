// Role of audio clips and background music (F-018), voiceover clips (F-020).
//
// Role: "role" of an audio clip, "music" or "voice"; missing = "other". It lives
// in Clip::extra, so every copy of a clip keeps it (split, duplicate, child
// clips, project.import_range, packages).
#pragma once

#include <string>

#include "model/editor.h"
#include "model/types.h"

namespace ac::model {

inline constexpr const char* kRoleMusic = "music";
inline constexpr const char* kRoleVoice = "voice";
inline constexpr const char* kRoleOther = "other";

// F-018 item 4.
inline constexpr int64_t kMusicFadeInFl = core::kFlicksPerSecond * 6 / 10;
inline constexpr int64_t kMusicFadeOutFl = core::kFlicksPerSecond;
inline constexpr int64_t kMusicFadeOutAtEndFl = core::kFlicksPerSecond * 35 / 10;

// Always one of the three; "other" for clips that are not audio.
std::string clip_role(const Clip& c);
bool is_music(const Clip& c);
// Speech recognition and the profanity scan without "clipIds": the main track
// and every audio clip but music (F-036, F-053).
bool scanned_by_default(const Track& t, const Clip& c);

void cmd_set_role(Editor& ed, const Json& cmd, Json& result);
void cmd_music_add(Editor& ed, const Json& cmd, Json& result);
void cmd_music_fit_end(Editor& ed, const Json& cmd, Json& result);
void cmd_music_replace(Editor& ed, const Json& cmd, Json& result);
// The API layer adds "recording" {"path","absolute","probe"}, found by
// recordingId in the project folder (audio/recording_store.h).
void cmd_voice_add(Editor& ed, const Json& cmd, Json& result);

}  // namespace ac::model
