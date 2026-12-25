// Mute regions (F-051): short parts of a clip whose sound is replaced by a
// "piu", silenced or lowered. They live in source time inside the clip, so
// they follow every move, trim, split and speed change by themselves.
//
// Clip::extra["muteRegions"] = [{"id","srcStartFl","srcEndFl",
//   "mode":"sound"|"mute"|"reduce", "sound":"piu", "levelDb":-18, "percent":10,
//   "count": syllables, "syllables":[srcFl..], "scope":"voice"|"all",
//   "source":"auto"|"manual", "label","estimated"}], sorted by start.
//
// Regions of one purpose never overlap. Music regions (F-055) also have
// "purpose":"music", "fadeFl" and, with replacement music, "musicClipId"; word
// regions never write these, so older projects are saved unchanged.
#pragma once

#include <optional>
#include <string>
#include <vector>

#include "model/editor.h"

namespace ac::model {

enum class MuteMode { Sound, Mute, Reduce };

struct MuteRegion {
  Id id;
  int64_t start_fl = 0, end_fl = 0;  // source time
  MuteMode mode = MuteMode::Sound;
  std::string sound = "piu";
  double level_db = -18.0;  // peak of the replacement sound, -40..-6
  double percent = 10.0;    // volume left (Reduce), 0..50
  int count = 1;            // replacement sounds, 1..10
  std::vector<int64_t> syllables;  // start of each one (source time), or empty
  std::string scope = "voice";     // wanted; without source separation all sound is treated
  std::string source = "manual";
  std::string label;
  bool estimated = false;
  bool music = false;     // F-055: removes background music instead of a word
  int64_t fade_fl = 0;    // music only: outside both edges, timeline
  Id music_clip;          // music only: replacement music, may no longer exist
};

inline constexpr int64_t kMinMusicRegionFl = core::kFlicksPerSecond / 2;  // timeline
inline constexpr int64_t kMusicRegionFadeFl = 300 * core::kFlicksPerMillisecond;
inline constexpr int64_t kMaxMusicRegionFadeFl = 2 * core::kFlicksPerSecond;

std::vector<MuteRegion> mutes_of(const Clip& c);
Json to_json(const MuteRegion& r);

// One replacement sound on the timeline: [start, end).
struct MuteSlot {
  int64_t start_fl = 0, end_fl = 0;
};
// The part of `r` the clip uses, on the timeline; false when trimmed away.
bool mute_on_timeline(const Clip& c, const MuteRegion& r, int64_t* start_fl, int64_t* end_fl);
std::vector<MuteSlot> mute_slots(const Clip& c, const MuteRegion& r);

// Timeline span of the region pieces that use a clip as replacement music (a
// split leaves several); nothing for any other clip.
struct MusicSpan {
  int64_t start_fl = 0, end_fl = 0;
  int64_t fade_fl = 0;
};
std::optional<MusicSpan> music_span(const Document& doc, const Id& music_clip);
// Forgets replacement music that is not in `doc` (null: all of it). True when
// the clip changed.
bool drop_music_links(Clip& c, const Document* doc);

bool is_mute_command(const std::string& cmd);
void apply_mute_command(Editor& ed, const std::string& cmd, const Json& command, Json& result);

// Every region in use, by time: [{"clipId","trackId","startFl","endFl", ..region}].
// Music regions with replacement music: "music":{"clipId","mediaId","startFl","endFl","loop","short","drift"}.
Json mutes_view(const Document& doc);

// Words of a caption as shown: "piu" where the sound under the word is muted
// (F-036 item 7). Null when nothing is hidden. `text` is Clip::text.
Json censored_text(const Document& doc, const Clip& caption);

}  // namespace ac::model
