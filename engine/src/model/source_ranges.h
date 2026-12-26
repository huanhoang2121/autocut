// What of its media a clip uses, and how far it can go (F-073 "only the parts
// used"). A project from such a package has media of which only some ranges are
// there (MediaRef::partial): no clip may reach outside of them.
#pragma once

#include <cstdint>
#include <vector>

#include "model/editor.h"
#include "model/types.h"

namespace ac::model {

inline constexpr const char* kPartialRange = "partial_media_range";

// Parts of the media that are read for the clip, as [start, end). Looped music
// is folded back into the song.
std::vector<SourceRange> clip_source(const Clip& c, const MediaRef& m);

// First part of the media that is there: where a clip starts when nothing else
// was asked for. The whole media when it is whole.
SourceRange first_part(const MediaRef& m);
// The part that is there and holds most of [a, b), or null.
const SourceRange* part_with(const MediaRef& m, int64_t a, int64_t b);

// How far the source range of a clip can be widened. *_partial: it ends there
// because the rest of the media is not in the project.
struct SourceRoom {
  int64_t min_in_fl = 0;
  int64_t max_out_fl = INT64_MAX;
  bool in_partial = false;
  bool out_partial = false;
};
SourceRoom source_room(const Clip& c, const MediaRef& m);

// Everything the clip reads is there.
bool source_is_there(const Clip& c, const MediaRef& m);

[[noreturn]] void not_there(const Id& media);
// {"clamped": "partial_media_range"} in the result of a command.
void set_clamped(Json& result);
// Throws when a clip of `next` that is not the same in `base` reads something
// that is not there. The last line of defence behind every command.
void check_sources(const Document& base, const Document& next);

}  // namespace ac::model
