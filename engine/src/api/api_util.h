// Helpers for the C API boundary: thread-local error message, exception
// barrier, C string allocation.
#pragma once

#include <exception>
#include <new>
#include <string_view>

#include "autocut_engine.h"

namespace ac::api {

// Thread-local "last error" storage (fixed buffer: setting it never allocates).
void clear_error() noexcept;
#if defined(__GNUC__) || defined(__clang__)
__attribute__((format(printf, 2, 3)))
#endif
ac_result set_error(ac_result code, const char* fmt, ...) noexcept;
const char* last_error() noexcept;
const char* result_name(ac_result code) noexcept;

// Copies `s` into a malloc'ed NUL-terminated string released by ac_string_free.
// Returns nullptr on allocation failure.
char* dup_cstring(std::string_view s) noexcept;

// Exception barrier for functions returning ac_result. Clears the thread-local
// error first; any exception becomes AC_ERR_NO_MEMORY / AC_ERR_INTERNAL.
template <class F>
ac_result guard(const char* fn_name, F&& f) noexcept {
  clear_error();
  try {
    return f();
  } catch (const std::bad_alloc&) {
    return set_error(AC_ERR_NO_MEMORY, "%s: out of memory", fn_name);
  } catch (const std::exception& e) {
    return set_error(AC_ERR_INTERNAL, "%s: internal error: %s", fn_name, e.what());
  } catch (...) {
    return set_error(AC_ERR_INTERNAL, "%s: internal error (unknown exception)", fn_name);
  }
}

// Same for functions returning a plain value; on exception returns on_error.
template <class R, class F>
R guard_value(const char* fn_name, R on_error, F&& f) noexcept {
  clear_error();
  try {
    return f();
  } catch (const std::bad_alloc&) {
    set_error(AC_ERR_NO_MEMORY, "%s: out of memory", fn_name);
  } catch (const std::exception& e) {
    set_error(AC_ERR_INTERNAL, "%s: internal error: %s", fn_name, e.what());
  } catch (...) {
    set_error(AC_ERR_INTERNAL, "%s: internal error (unknown exception)", fn_name);
  }
  return on_error;
}

// For void functions.
template <class F>
void guard_void(const char* fn_name, F&& f) noexcept {
  clear_error();
  try {
    f();
  } catch (const std::bad_alloc&) {
    set_error(AC_ERR_NO_MEMORY, "%s: out of memory", fn_name);
  } catch (const std::exception& e) {
    set_error(AC_ERR_INTERNAL, "%s: internal error: %s", fn_name, e.what());
  } catch (...) {
    set_error(AC_ERR_INTERNAL, "%s: internal error (unknown exception)", fn_name);
  }
}

}  // namespace ac::api
