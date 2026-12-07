#include "api/project_runtime.h"

#include <algorithm>
#include <system_error>
#include <vector>

#include "api/engine_impl.h"
#include "persist/project_store.h"

namespace ac::api {
namespace fs = std::filesystem;
using model::Json;

ProjectRuntime::ProjectRuntime(ac_engine* engine, fs::path dir, model::Session* session, std::string project_id)
    : engine_(engine), dir_(std::move(dir)), session_(session), project_id_(std::move(project_id)) {}

ProjectRuntime::~ProjectRuntime() { stop(); }

void ProjectRuntime::start(int64_t saved_revision, int64_t saved_ui_sequence) {
  {
    std::lock_guard<std::mutex> lock(save_m_);
    saved_revision_ = saved_revision;
    saved_ui_seq_ = saved_ui_sequence;
  }
  {
    std::lock_guard<std::mutex> lock(m_);
    media_scan_ = true;
    media_scan_all_ = true;
  }
  thread_ = std::thread([this] { run(); });
}

void ProjectRuntime::stop() {
  {
    std::lock_guard<std::mutex> lock(m_);
    stop_ = true;
  }
  cv_.notify_all();
  if (thread_.joinable()) thread_.join();
}

void ProjectRuntime::notify_change() {
  {
    std::lock_guard<std::mutex> lock(m_);
    const auto now = Clock::now();
    if (!dirty_) first_dirty_ = now;
    dirty_ = true;
    last_change_ = now;
    media_scan_ = true;  // media.add / relink / undo of a relink
  }
  cv_.notify_all();
}

void ProjectRuntime::set_delay_ms(int delay_ms) {
  {
    std::lock_guard<std::mutex> lock(m_);
    delay_ms_ = std::clamp(delay_ms, 0, kMaxDelayMs);
  }
  cv_.notify_all();
}

int ProjectRuntime::delay_ms() const {
  std::lock_guard<std::mutex> lock(m_);
  return delay_ms_;
}

void ProjectRuntime::recheck_media() {
  {
    std::lock_guard<std::mutex> lock(m_);
    media_scan_ = true;
    media_scan_all_ = true;
  }
  cv_.notify_all();
}

bool ProjectRuntime::has_unsaved_changes() const {
  const model::SessionState st = session_->state();
  std::lock_guard<std::mutex> lock(save_m_);
  return st.revision != saved_revision_ || st.ui_sequence != saved_ui_seq_;
}

int64_t ProjectRuntime::saves() const {
  std::lock_guard<std::mutex> lock(save_m_);
  return saves_;
}

double ProjectRuntime::last_save_ms() const {
  std::lock_guard<std::mutex> lock(save_m_);
  return last_save_ms_;
}

persist::IoStatus ProjectRuntime::save_now() {
  std::lock_guard<std::mutex> lock(save_m_);
  const model::SessionState st = session_->state();
  if (st.revision == saved_revision_ && st.ui_sequence == saved_ui_seq_) return {};
  const persist::SaveResult r = persist::save_project(dir_, *st.doc, st.ui);
  OwnedEvent ev;
  ev.object_id = project_id_;
  ev.value_i64 = st.revision;
  if (r.status.ok()) {
    saved_revision_ = st.revision;
    saved_ui_seq_ = st.ui_sequence;
    ++saves_;
    last_save_ms_ = r.elapsed_ms;
    ev.type = AC_EVENT_PROJECT_SAVED;
    ev.value2_i64 = r.bytes;
    AC_LOGD(engine_->logger, "project", "saved %s rev %lld (%lld bytes, %.1f ms)", project_id_.c_str(),
            static_cast<long long>(st.revision), static_cast<long long>(r.bytes), r.elapsed_ms);
  } else {
    // The previous file stays intact (atomic replace). Retry happens on the
    // next change or explicit save_now/close (overview §5.1).
    ev.type = AC_EVENT_PROJECT_SAVE_FAILED;
    ev.error = r.status.code;
    ev.json = Json{{"error", r.status.message}}.dump(-1, ' ', false, Json::error_handler_t::replace);
    AC_LOGW(engine_->logger, "project", "save failed for %s: %s", project_id_.c_str(), r.status.message.c_str());
  }
  engine_->events.push(std::move(ev));
  return r.status;
}

void ProjectRuntime::run() {
  std::unique_lock<std::mutex> lock(m_);
  while (!stop_) {
    if (media_scan_) {
      const bool all = media_scan_all_;
      media_scan_ = false;
      media_scan_all_ = false;
      lock.unlock();
      check_media(all);
      lock.lock();
      continue;
    }
    if (dirty_) {
      const auto deadline = std::min(last_change_ + std::chrono::milliseconds(delay_ms_),
                                     first_dirty_ + std::chrono::milliseconds(kMaxUnsavedMs));
      if (Clock::now() >= deadline) {
        dirty_ = false;
        lock.unlock();
        save_now();
        lock.lock();
        continue;
      }
      cv_.wait_until(lock, deadline);
      continue;
    }
    cv_.wait(lock);
  }
}

ProjectRuntime::MediaStatus ProjectRuntime::resolve(const Json& loc) const {
  std::error_code ec;
  auto str = [&loc](const char* k) -> std::string {
    return loc.contains(k) && loc[k].is_string() ? loc[k].get<std::string>() : std::string();
  };
  // Order: platformRef -> relative (to the project folder) -> absolute (overview §5.3).
  const std::string platform = str("platformRef");
  if (!platform.empty() && engine_->platform_open_fn != nullptr) {
    const intptr_t fd = engine_->platform_open_fn(engine_->platform_user_data, platform.c_str());
    if (fd >= 0) {
      if (engine_->platform_close_fn != nullptr) engine_->platform_close_fn(engine_->platform_user_data, fd);
      return {"online", platform};
    }
  }
  const std::string rel = str("relative");
  if (!rel.empty()) {
    const fs::path p = (dir_ / persist::u8_path(rel)).lexically_normal();
    if (fs::is_regular_file(p, ec)) return {"online", persist::to_u8(p)};
  }
  const std::string abs = str("absolute");
  if (!abs.empty()) {
    const fs::path p = persist::u8_path(abs);
    if (fs::is_regular_file(p, ec)) return {"online", abs};
  }
  return {"offline", std::string()};
}

void ProjectRuntime::check_media(bool all) {
  const model::DocumentPtr doc = session_->snapshot();
  std::vector<std::pair<std::string, std::string>> todo;  // id, locator dump
  {
    std::lock_guard<std::mutex> lock(media_m_);
    for (const auto& m : doc->media) {
      std::string key = m->locator.dump();
      auto it = checked_locator_.find(m->id);
      if (all || it == checked_locator_.end() || it->second != key) todo.emplace_back(m->id, std::move(key));
    }
  }
  for (const auto& [id, key] : todo) {
    const model::MediaRef* m = doc->find_media(id);
    const MediaStatus st = resolve(m->locator);
    bool changed = false;
    {
      std::lock_guard<std::mutex> lock(media_m_);
      auto it = media_.find(id);
      changed = it == media_.end() || it->second.status != st.status || it->second.resolved_path != st.resolved_path;
      media_[id] = st;
      checked_locator_[id] = key;
    }
    if (!changed) continue;
    OwnedEvent ev;
    ev.type = AC_EVENT_MEDIA_STATUS;
    ev.object_id = id;
    ev.json = Json{{"projectId", project_id_},
                   {"mediaId", id},
                   {"status", st.status},
                   {"resolvedPath", st.resolved_path.empty() ? Json(nullptr) : Json(st.resolved_path)}}
                  .dump(-1, ' ', false, Json::error_handler_t::replace);
    engine_->events.push(std::move(ev));
  }
}

bool ProjectRuntime::media_status(const std::string& media_id, MediaStatus* out) const {
  std::lock_guard<std::mutex> lock(media_m_);
  auto it = media_.find(media_id);
  if (it == media_.end()) return false;
  *out = it->second;
  return true;
}

}  // namespace ac::api
