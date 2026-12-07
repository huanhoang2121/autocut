// Internal definition of the opaque ac_project handle.
#pragma once

#include <memory>
#include <string>

#include "autocut_engine.h"
#include "model/session.h"

struct ac_project {
  ac_engine* engine = nullptr;
  std::string dir;  // project folder (UTF-8)
  std::unique_ptr<ac::model::Session> session;
};

namespace ac::api {

bool is_live_project(const ac_project* project);
// Frees every project still open on `engine` (engine destroy).
void close_projects_of(ac_engine* engine);

}  // namespace ac::api
