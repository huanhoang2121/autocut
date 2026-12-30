// Child clips (F-074): marked ranges of the timeline that are exported as
// files of their own. They are marks, not clips: they live next to the tracks
// in the document (undoable) and follow the content they cover.
//
// What was exported (file name, version, locked HL number) is NOT part of the
// document: undo must never undo it. It is kept in UiState::subclip_exports.
#pragma once

#include <cstdint>
#include <set>
#include <string>
#include <vector>

#include "model/types.h"

namespace ac::model {

inline constexpr size_t kMaxSubclips = 200;                     // F-074 item 1
inline constexpr int64_t kMinSubclipFl = core::kFlicksPerSecond;  // 1 s
inline constexpr int kDefaultFirstNumber = 1;

Json to_json(const Subclip& s);
Subclip subclip_from_json(const Json& j);
bool same_subclip(const Subclip& a, const Subclip& b);

// Moves the child clips of `next` (still at their positions in `before`) to
// where their content went (F-074 A22): each edge sticks to the source frame
// at the edge, a deleted edge frame falls back to the nearest one left inside.
// `moved` = clips the command moved (they follow only if they stay adjacent).
// Returns the ids of child clips whose content is completely gone (removed).
std::vector<Id> follow_content(const Document& before, Document& next, const std::set<Id>& moved);

// Fingerprint of picture and sound inside [start, end): equal hashes = the
// same exported file. Titles, numbering and edits outside do not count (A20).
std::string content_hash(const Document& doc, int64_t start_fl, int64_t end_fl);

// Parts of a long talkshow (F-063 item 14) are child clips with `part` set.
// They always follow each other without a gap from 0 to the end of the main
// track; a document has either parts or ordinary child clips. Restores that
// after an edit; a single part left is none.
bool has_parts(const Document& doc);
void refit_parts(Document& doc);

// First title clip (highlight title preset) inside the range, or null.
const Clip* title_clip(const Document& doc, int64_t start_fl, int64_t end_fl);

// Read model for the UI: every child clip in timeline order with its title,
// HL number (locked after the first export), status and content hash.
Json subclips_view(const Document& doc, const Json& exports);

// Commands on the export records (not undoable): subclip.set_export,
// subclip.renumber. Returns the new records; throws CommandError.
bool is_export_record_command(const std::string& cmd);
Json apply_export_record(const Document& doc, const Json& exports, const Json& command);

}  // namespace ac::model
