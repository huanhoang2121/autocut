// Role of audio clips and background music (F-018), voiceover clips (F-020).
//
// Role: "role" of an audio clip, "music" or "voice"; missing = "other". It lives
// in Clip::extra, so every copy of a clip keeps it (split, duplicate, child
// clips, project.import_range, packages).
//
// Loop (F-018 item 10): Clip::extra["loop"] = true, music clips only. srcInFl and
// srcOutFl of a looped clip are positions on the endless axis of
// audio/loop_reader.h and may lie past the end of the song.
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
bool is_looped(const Clip& c);
// Length of a lap; 0 when the song is too short to be looped.
int64_t loop_period_fl(const MediaRef& song);
// Moves the used part of the source, with everything the clip stores in source time.
void shift_source(Clip& c, int64_t delta_fl);
// A looped clip reduced to one pass of its song: starting in the first lap, never
// longer than before, ending at the end of the song at the latest. Not looped.
Clip first_pass(const Document& doc, const MediaRef& song, const Clip& c);
// Fade out by where the clip ends (F-018 item 4).
int64_t fade_out_for(const Editor& ed, const Clip& c);
// Speech recognition and the profanity scan without "clipIds": the main track
// and every audio clip but music (F-036, F-053).
bool scanned_by_default(const Track& t, const Clip& c);

void cmd_set_role(Editor& ed, const Json& cmd, Json& result);
void cmd_music_add(Editor& ed, const Json& cmd, Json& result);
void cmd_music_fit_end(Editor& ed, const Json& cmd, Json& result);
void cmd_music_replace(Editor& ed, const Json& cmd, Json& result);
// music.set_loop {clipId, loop} -> {clipId, durationFl, loop}
void cmd_music_set_loop(Editor& ed, const Json& cmd, Json& result);

// Shared with the replacement music of a region (model/mutes.cpp).
const MediaRef& song_media(const Editor& ed, const Id& id);
int64_t song_length(const Editor& ed, const MediaRef& m);  // whole frames at 1x
Clip music_clip_of(Editor& ed, const MediaRef& m, int64_t start_fl, int64_t duration_fl);
// `dur` or less, so that the clip only reads what is there of its media.
int64_t within_room(const Editor& ed, const Clip& c, const MediaRef& m, int64_t dur, Json& result);
// Turns the loop on or off without touching the length; too_short_to_loop.
void set_loop_flag(Clip& c, const MediaRef& song, bool loop);
// Puts another song into a music clip: from its start, at 1x, not looped.
void change_song(Clip& c, const MediaRef& song);
// The API layer adds "recording" {"path","absolute","probe"}, found by
// recordingId in the project folder (audio/recording_store.h).
void cmd_voice_add(Editor& ed, const Json& cmd, Json& result);

}  // namespace ac::model
