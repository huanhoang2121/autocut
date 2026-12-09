# FFI plugin: puts autocut_engine.dll next to the app executable (FE-3).
#
# Source of the DLL, in order:
#   1. AUTOCUT_ENGINE_DLL_DEBUG / AUTOCUT_ENGINE_DLL_RELEASE (cache paths),
#   2. the engine's own preset builds (engine/build/windows-msvc-debug|release,
#      see engine/README.md) — Debug app uses the debug engine, Profile/Release
#      the RelWithDebInfo one, falling back to whichever exists,
#   3. otherwise the engine is built from source here (needs network for
#      FetchContent on the first configure; AC_WITH_FFMPEG stays OFF).
cmake_minimum_required(VERSION 3.14)
project(autocut_engine_native LANGUAGES C CXX)

# CMAKE_SOURCE_DIR is app/windows (the plugin folder itself is a symlink).
set(AUTOCUT_ENGINE_SOURCE_DIR "${CMAKE_SOURCE_DIR}/../../engine"
  CACHE PATH "Autocut engine source folder")
get_filename_component(AUTOCUT_ENGINE_SOURCE_DIR "${AUTOCUT_ENGINE_SOURCE_DIR}" ABSOLUTE)

set(_ac_debug_dll "${AUTOCUT_ENGINE_SOURCE_DIR}/build/windows-msvc-debug/bin/autocut_engine.dll")
set(_ac_release_dll "${AUTOCUT_ENGINE_SOURCE_DIR}/build/windows-msvc-release/bin/autocut_engine.dll")
if(NOT EXISTS "${_ac_release_dll}")
  set(_ac_release_dll "${_ac_debug_dll}")
endif()
if(NOT EXISTS "${_ac_debug_dll}")
  set(_ac_debug_dll "${_ac_release_dll}")
endif()
set(AUTOCUT_ENGINE_DLL_DEBUG "${_ac_debug_dll}" CACHE FILEPATH
  "autocut_engine.dll used by the Debug app build")
set(AUTOCUT_ENGINE_DLL_RELEASE "${_ac_release_dll}" CACHE FILEPATH
  "autocut_engine.dll used by Profile/Release app builds")

if(EXISTS "${AUTOCUT_ENGINE_DLL_DEBUG}" AND EXISTS "${AUTOCUT_ENGINE_DLL_RELEASE}")
  message(STATUS "Autocut engine (prebuilt): debug=${AUTOCUT_ENGINE_DLL_DEBUG} release=${AUTOCUT_ENGINE_DLL_RELEASE}")
  set(autocut_engine_native_bundled_libraries
    "$<IF:$<CONFIG:Debug>,${AUTOCUT_ENGINE_DLL_DEBUG},${AUTOCUT_ENGINE_DLL_RELEASE}>"
    PARENT_SCOPE)
else()
  message(STATUS "Autocut engine: no prebuilt DLL, building from ${AUTOCUT_ENGINE_SOURCE_DIR}")
  set(AC_BUILD_TESTS OFF CACHE BOOL "" FORCE)
  set(AC_WITH_FFMPEG OFF CACHE BOOL "" FORCE)
  set(AC_ENGINE_SHARED ON CACHE BOOL "" FORCE)
  add_subdirectory("${AUTOCUT_ENGINE_SOURCE_DIR}" autocut_engine_build)
  set(autocut_engine_native_bundled_libraries
    "$<TARGET_FILE:autocut_engine>"
    PARENT_SCOPE)
endif()
