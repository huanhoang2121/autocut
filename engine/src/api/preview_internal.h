// Internal hooks of the preview implementation (api_preview.cpp).
#pragma once

#include "autocut_engine.h"

namespace ac::api {

// Project close / engine destroy: stops the previews bound to `project` (they
// stay valid handles but render nothing; calls return AC_ERR_INVALID_STATE).
void detach_previews_of(ac_project* project);

// Tests/diagnostics: force software decoding for clips opened from now on.
void preview_force_software_decode(ac_preview* preview, bool force);

// Adapter name of the preview's D3D11 device ("" before set_output).
const char* preview_adapter_name(ac_preview* preview);

}  // namespace ac::api
