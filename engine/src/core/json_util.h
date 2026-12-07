// Minimal JSON helpers for small engine-generated payloads (event details,
// error objects). The project document model (BE-3) uses a full JSON library.
#pragma once

#include <string>
#include <string_view>

namespace ac::core {

// Appends `s` as a quoted JSON string (UTF-8 passed through, control chars escaped).
void json_append_string(std::string& out, std::string_view s);
std::string json_quote(std::string_view s);

}  // namespace ac::core
