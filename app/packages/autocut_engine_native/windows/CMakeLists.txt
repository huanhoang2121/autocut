# FFI plugin: puts autocut_engine.dll (+ FFmpeg DLLs) next to the app exe.
#
# Source of the engine DLL, in order:
#   1. AUTOCUT_ENGINE_DLL_DEBUG_OVERRIDE / _RELEASE_OVERRIDE (cache paths),
#   2. the engine's FFmpeg builds engine/build/windows-msvc-debug-ffmpeg |
#      release-ffmpeg (BE-2, engine/README.md), then the builds without FFmpeg
#      engine/build/windows-msvc-debug | release. The Debug app prefers the
#      debug engine, Profile/Release the RelWithDebInfo one, each falling back
#      to the other,
#   3. otherwise the engine is built from source here (AC_WITH_FFMPEG OFF).
# With an FFmpeg engine the FFmpeg runtime DLLs (avcodec, avformat, avutil,
# swresample, swscale) are bundled too, taken from the engine's bin folder or
# AUTOCUT_FFMPEG_BIN (default C:/dev/ffmpeg/9.1/lgpl/bin).
cmake_minimum_required(VERSION 3.14)
project(autocut_engine_native LANGUAGES C CXX)

# CMAKE_SOURCE_DIR is app/windows (the plugin folder itself is a symlink).
set(AUTOCUT_ENGINE_SOURCE_DIR "${CMAKE_SOURCE_DIR}/../../engine"
  CACHE PATH "Autocut engine source folder")
get_filename_component(AUTOCUT_ENGINE_SOURCE_DIR "${AUTOCUT_ENGINE_SOURCE_DIR}" ABSOLUTE)

# Preview texture plugin (FE-8, engine-api.md 5.2). Engine functions are
# resolved at runtime from autocut_engine.dll; only the header is used here.
set(PLUGIN_NAME "autocut_engine_native_plugin")
add_library(${PLUGIN_NAME} SHARED
  "autocut_engine_native_plugin.cpp"
  "include/autocut_engine_native/autocut_engine_native_plugin_c_api.h")
apply_standard_settings(${PLUGIN_NAME})
set_target_properties(${PLUGIN_NAME} PROPERTIES CXX_VISIBILITY_PRESET hidden)
target_compile_definitions(${PLUGIN_NAME} PRIVATE FLUTTER_PLUGIN_IMPL)
# FlutterView::GetGraphicsAdapter is marked deprecated but is what 5.2 uses.
target_compile_options(${PLUGIN_NAME} PRIVATE /wd4996)
target_include_directories(${PLUGIN_NAME}
  INTERFACE "${CMAKE_CURRENT_SOURCE_DIR}/include"
  PRIVATE "${AUTOCUT_ENGINE_SOURCE_DIR}/include")
target_link_libraries(${PLUGIN_NAME} PRIVATE flutter flutter_wrapper_plugin)

# Picks the first existing DLL among the given build folders.
function(_ac_pick out)
  set(${out} "" PARENT_SCOPE)
  foreach(dir IN LISTS ARGN)
    if(EXISTS "${AUTOCUT_ENGINE_SOURCE_DIR}/build/${dir}/bin/autocut_engine.dll")
      set(${out} "${AUTOCUT_ENGINE_SOURCE_DIR}/build/${dir}/bin/autocut_engine.dll" PARENT_SCOPE)
      return()
    endif()
  endforeach()
endfunction()

_ac_pick(_ac_debug_dll windows-msvc-debug-ffmpeg windows-msvc-release-ffmpeg
  windows-msvc-debug windows-msvc-release)
_ac_pick(_ac_release_dll windows-msvc-release-ffmpeg windows-msvc-debug-ffmpeg
  windows-msvc-release windows-msvc-debug)
# Overrides (empty = automatic choice above; not cached so a newly built
# FFmpeg engine is picked up without deleting the CMake cache).
set(AUTOCUT_ENGINE_DLL_DEBUG_OVERRIDE "" CACHE FILEPATH
  "autocut_engine.dll for the Debug app build (empty = automatic)")
set(AUTOCUT_ENGINE_DLL_RELEASE_OVERRIDE "" CACHE FILEPATH
  "autocut_engine.dll for Profile/Release app builds (empty = automatic)")
unset(AUTOCUT_ENGINE_DLL_DEBUG CACHE)
unset(AUTOCUT_ENGINE_DLL_RELEASE CACHE)
set(AUTOCUT_ENGINE_DLL_DEBUG "${_ac_debug_dll}")
set(AUTOCUT_ENGINE_DLL_RELEASE "${_ac_release_dll}")
if(AUTOCUT_ENGINE_DLL_DEBUG_OVERRIDE)
  set(AUTOCUT_ENGINE_DLL_DEBUG "${AUTOCUT_ENGINE_DLL_DEBUG_OVERRIDE}")
endif()
if(AUTOCUT_ENGINE_DLL_RELEASE_OVERRIDE)
  set(AUTOCUT_ENGINE_DLL_RELEASE "${AUTOCUT_ENGINE_DLL_RELEASE_OVERRIDE}")
endif()
set(AUTOCUT_FFMPEG_BIN "C:/dev/ffmpeg/9.1/lgpl/bin" CACHE PATH
  "FFmpeg runtime DLLs used when the engine DLL folder has none")

# FFmpeg DLLs for one engine DLL: from its folder, else AUTOCUT_FFMPEG_BIN.
# Empty when that engine was built without FFmpeg.
function(_ac_ffmpeg_dlls out engine_dll)
  set(${out} "" PARENT_SCOPE)
  if(NOT engine_dll MATCHES "-ffmpeg/bin/autocut_engine.dll$")
    return()
  endif()
  get_filename_component(_dir "${engine_dll}" DIRECTORY)
  set(_found "")
  foreach(lib avcodec avformat avutil swresample swscale)
    file(GLOB _hit "${_dir}/${lib}-*.dll")
    if(NOT _hit)
      file(GLOB _hit "${AUTOCUT_FFMPEG_BIN}/${lib}-*.dll")
    endif()
    if(NOT _hit)
      message(WARNING "Autocut engine: ${lib}-*.dll not found (${_dir}, ${AUTOCUT_FFMPEG_BIN})")
    endif()
    list(APPEND _found ${_hit})
  endforeach()
  set(${out} "${_found}" PARENT_SCOPE)
endfunction()

if(EXISTS "${AUTOCUT_ENGINE_DLL_DEBUG}" AND EXISTS "${AUTOCUT_ENGINE_DLL_RELEASE}")
  _ac_ffmpeg_dlls(_ac_ff_debug "${AUTOCUT_ENGINE_DLL_DEBUG}")
  _ac_ffmpeg_dlls(_ac_ff_release "${AUTOCUT_ENGINE_DLL_RELEASE}")
  set(_ac_libs "$<IF:$<CONFIG:Debug>,${AUTOCUT_ENGINE_DLL_DEBUG},${AUTOCUT_ENGINE_DLL_RELEASE}>")
  # Same FFmpeg runtime for every configuration (an empty per-config
  # generator expression would break install(FILES)): extra DLLs are
  # harmless if only one configuration has an FFmpeg engine.
  if(_ac_ff_debug)
    list(APPEND _ac_libs ${_ac_ff_debug})
  else()
    list(APPEND _ac_libs ${_ac_ff_release})
  endif()
  message(STATUS "Autocut engine: debug=${AUTOCUT_ENGINE_DLL_DEBUG} release=${AUTOCUT_ENGINE_DLL_RELEASE} ffmpeg=${_ac_ff_debug}${_ac_ff_release}")
  set(autocut_engine_native_bundled_libraries "${_ac_libs}" PARENT_SCOPE)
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

# Fonts shipped with the app (OFL.txt next to each family). The engine looks
# for them in `<folder of autocut_engine.dll>/resources` (engine-api.md 6.7),
# which is the folder of the exe in every configuration.
if(IS_DIRECTORY "${AUTOCUT_ENGINE_SOURCE_DIR}/assets/fonts")
  install(DIRECTORY "${AUTOCUT_ENGINE_SOURCE_DIR}/assets/fonts/"
    DESTINATION "$<TARGET_FILE_DIR:${BINARY_NAME}>/resources/fonts"
    COMPONENT Runtime)
else()
  message(WARNING "Autocut engine: no fonts in ${AUTOCUT_ENGINE_SOURCE_DIR}/assets/fonts; text layers will not draw")
endif()

# Speech model and its runtime (F-036, engine/tools/fetch_asr.ps1). Too large
# for git; without them the app says that recognition is not installed.
if(EXISTS "${AUTOCUT_ENGINE_SOURCE_DIR}/assets/asr/sherpa-onnx-c-api.dll")
  install(DIRECTORY "${AUTOCUT_ENGINE_SOURCE_DIR}/assets/asr/"
    DESTINATION "$<TARGET_FILE_DIR:${BINARY_NAME}>/resources/asr"
    COMPONENT Runtime
    PATTERN ".gitignore" EXCLUDE)
else()
  message(WARNING "Autocut engine: no speech model in ${AUTOCUT_ENGINE_SOURCE_DIR}/assets/asr; run engine/tools/fetch_asr.ps1 for automatic captions")
endif()
