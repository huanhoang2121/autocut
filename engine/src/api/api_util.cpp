#include "api/api_util.h"

#include <cstdarg>
#include <cstdio>
#include <cstdlib>
#include <cstring>

namespace ac::api {
namespace {
thread_local char t_last_error[1024] = {0};
}  // namespace

void clear_error() noexcept { t_last_error[0] = '\0'; }

ac_result set_error(ac_result code, const char* fmt, ...) noexcept {
  if (fmt == nullptr) {
    t_last_error[0] = '\0';
    return code;
  }
  va_list args;
  va_start(args, fmt);
  const int n = std::vsnprintf(t_last_error, sizeof(t_last_error), fmt, args);
  va_end(args);
  if (n < 0) t_last_error[0] = '\0';
  return code;
}

const char* last_error() noexcept { return t_last_error; }

const char* result_name(ac_result code) noexcept {
  switch (code) {
    case AC_OK: return "AC_OK";
    case AC_ERR_INVALID_ARGUMENT: return "AC_ERR_INVALID_ARGUMENT";
    case AC_ERR_INVALID_STATE: return "AC_ERR_INVALID_STATE";
    case AC_ERR_NOT_FOUND: return "AC_ERR_NOT_FOUND";
    case AC_ERR_IO: return "AC_ERR_IO";
    case AC_ERR_DISK_FULL: return "AC_ERR_DISK_FULL";
    case AC_ERR_NO_MEMORY: return "AC_ERR_NO_MEMORY";
    case AC_ERR_UNSUPPORTED_FORMAT: return "AC_ERR_UNSUPPORTED_FORMAT";
    case AC_ERR_CORRUPT_FILE: return "AC_ERR_CORRUPT_FILE";
    case AC_ERR_DRM_PROTECTED: return "AC_ERR_DRM_PROTECTED";
    case AC_ERR_MEDIA_OFFLINE: return "AC_ERR_MEDIA_OFFLINE";
    case AC_ERR_VERSION_TOO_NEW: return "AC_ERR_VERSION_TOO_NEW";
    case AC_ERR_PROJECT_LOCKED: return "AC_ERR_PROJECT_LOCKED";
    case AC_ERR_CANCELLED: return "AC_ERR_CANCELLED";
    case AC_ERR_BUSY: return "AC_ERR_BUSY";
    case AC_ERR_DECODER: return "AC_ERR_DECODER";
    case AC_ERR_ENCODER: return "AC_ERR_ENCODER";
    case AC_ERR_GPU: return "AC_ERR_GPU";
    case AC_ERR_UNSUPPORTED_ON_DEVICE: return "AC_ERR_UNSUPPORTED_ON_DEVICE";
    case AC_ERR_MODEL_MISSING: return "AC_ERR_MODEL_MISSING";
    case AC_ERR_ABI_MISMATCH: return "AC_ERR_ABI_MISMATCH";
    case AC_ERR_NOT_IMPLEMENTED: return "AC_ERR_NOT_IMPLEMENTED";
    case AC_ERR_FILE_TOO_LARGE: return "AC_ERR_FILE_TOO_LARGE";
    case AC_ERR_INTERNAL: return "AC_ERR_INTERNAL";
    default: return "AC_ERR_UNKNOWN";
  }
}

char* dup_cstring(std::string_view s) noexcept {
  auto* p = static_cast<char*>(std::malloc(s.size() + 1));
  if (p == nullptr) return nullptr;
  if (!s.empty()) std::memcpy(p, s.data(), s.size());
  p[s.size()] = '\0';
  return p;
}

}  // namespace ac::api
