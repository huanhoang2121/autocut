// Clips of a live as talkshow.build gets them (F-063), cut into the pieces of
// the source that go on the timeline.
#pragma once

#include <cstdint>
#include <string>
#include <vector>

#include "core/flicks.h"
#include "model/types.h"

namespace ac::model {

struct LiveClip {
  int64_t start_fl = 0;  // source time
  int64_t end_fl = 0;
  std::vector<SourceRange> cuts;  // sorted, inside of the clip, not touching
  std::string title;
};
// Throws CommandError "bad_command" when a clip is not inside of [0, media_fl).
std::vector<LiveClip> live_clips_from_json(const Json& list, int64_t media_fl);

// What is left of the clip without its cuts. Edges are rounded outwards to
// whole frames, so no word is cut into, but never into the piece before.
std::vector<SourceRange> live_pieces(const LiveClip& c, core::Rational fps, int64_t media_fl);

}  // namespace ac::model
