// Internal definition of the opaque ac_project handle.
#pragma once

#include <memory>
#include <set>
#include <string>

#include "api/project_runtime.h"
#include "autocut_engine.h"
#include "model/session.h"
#include "persist/file_io.h"

struct ac_project {
  ac_engine* engine = nullptr;
  std::string dir;  // project folder (UTF-8)
  std::unique_ptr<ac::model::Session> session;
  ac::persist::FileLock lock;                       // .lock, held while open (F-001)
  std::unique_ptr<ac::api::ProjectRuntime> runtime;  // autosave + media checks

  // Member order matters: the runtime thread uses the session, so it is
  // stopped before the session is destroyed.
  ~ac_project() {
    if (runtime) runtime->stop();
  }
};

namespace ac::api {

bool is_live_project(const ac_project* project);
// Saves (best effort) and frees every project still open on `engine` (engine destroy).
void close_projects_of(ac_engine* engine);
// Hashes of the media store that the projects open in this process need, now or
// after an undo (F-073).
std::set<std::string> store_hashes_in_use();
std::string new_project_id();

}  // namespace ac::api
