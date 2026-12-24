// Mute regions (F-051): short parts of a clip whose sound is replaced by a
// "piu", silenced or lowered. They live in source time inside the clip, so
// they follow every move, trim, split and speed change by themselves.
//
// Clip::extra["muteRegions"] = [{"id","srcStartFl","srcEndFl",
//   "mode":"sound"|"mute"|"reduce", "sound":"piu", "levelDb":-18, "percent":10,
//   "count": syllables, "syllables":[srcFl..], "scope":"voice"|"all",
//   "source":"auto"|"manual", "label","estimated"}], sorted, never overlapping.
#pragma once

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
};

std::vector<MuteRegion> mutes_of(const Clip& c);
Json to_json(const MuteRegion& r);

// One replacement sound on the timeline: [start, end).
struct MuteSlot {
  int64_t start_fl = 0, end_fl = 0;
};
// The part of `r` the clip uses, on the timeline; false when trimmed away.
bool mute_on_timeline(const Clip& c, const MuteRegion& r, int64_t* start_fl, int64_t* end_fl);
std::vector<MuteSlot> mute_slots(const Clip& c, const MuteRegion& r);

bool is_mute_command(const std::string& cmd);
void apply_mute_command(Editor& ed, const std::string& cmd, const Json& command, Json& result);

// Every region in use, by time: [{"clipId","trackId","startFl","endFl", ..region}].
Json mutes_view(const Document& doc);

// Words of a caption as shown: "piu" where the sound under the word is muted
// (F-036 item 7). Null when nothing is hidden. `text` is Clip::text.
Json censored_text(const Document& doc, const Clip& caption);

}  // namespace ac::model
