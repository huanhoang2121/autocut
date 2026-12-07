// Edit commands of the project document (engine-api.md §6.3, M1 catalogue).
//
// apply_command() is a pure function: (document, command JSON) -> new document
// + command-specific result JSON, or a CommandError. It never mutates `base`.
#pragma once

#include <string>

#include "model/editor.h"
#include "model/types.h"

namespace ac::model {

struct CommandOutcome {
  DocumentPtr doc;            // new version; equal to `base` pointer when nothing changed
  bool changed = false;
  Json result = Json::object();  // command-specific fields (created ids, clamped, ...)
};

// Throws CommandError on invalid commands or business-rule violations.
CommandOutcome apply_command(const DocumentPtr& base, const Json& command, IdGenerator& ids);

// Key used by coalescing transactions: "cmd" + its target ids.
std::string coalesce_key(const Json& command);

// True for commands that do not touch the document (handled by the session).
bool is_ui_command(const Json& command);

}  // namespace ac::model
