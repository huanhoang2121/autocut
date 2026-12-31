cmake_minimum_required(VERSION 3.24)

project(autocut_engine
  VERSION 0.1.0
  DESCRIPTION "Autocut video engine (C API for dart:ffi)"
  LANGUAGES C CXX)

# ---------------------------------------------------------------------------
# Options
# ---------------------------------------------------------------------------
if(CMAKE_SYSTEM_NAME STREQUAL "iOS")
  set(_ac_default_shared OFF)   # iOS: static library linked into the Flutter plugin
else()
  set(_ac_default_shared ON)
endif()

option(AC_ENGINE_SHARED        "Build autocut_engine as a shared library" ${_ac_default_shared})
option(AC_WITH_FFMPEG          "Link FFmpeg (needs prebuilt FFmpeg, see cmake/AutocutFFmpeg.cmake)" OFF)
option(AC_BUILD_TESTS          "Build unit tests (GoogleTest)" ON)
option(AC_WARNINGS_AS_ERRORS   "Treat compiler warnings as errors" OFF)
option(AC_USE_SYSTEM_GTEST     "Use find_package(GTest) instead of FetchContent" OFF)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_C_STANDARD 11)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

# Preview and export need FFmpeg and a GPU backend (src/gfx): Direct3D 11 or Metal.
set(AC_HAVE_GPU OFF)
if(AC_WITH_FFMPEG AND (WIN32 OR APPLE))
  set(AC_HAVE_GPU ON)
endif()
if(APPLE)
  enable_language(OBJCXX)
  set(CMAKE_OBJCXX_STANDARD 17)
  set(CMAKE_OBJCXX_STANDARD_REQUIRED ON)
endif()

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(AutocutCompilerOptions)
include(AutocutFFmpeg)
include(AutocutDependencies)

# Put DLLs and test executables side by side so tests find the DLL on Windows.
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/lib")
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/lib")

# ---------------------------------------------------------------------------
# Version info (engine version + git hash)
# ---------------------------------------------------------------------------
set(AC_GIT_HASH "unknown")
find_package(Git QUIET)
if(GIT_FOUND)
  execute_process(
    COMMAND "${GIT_EXECUTABLE}" rev-parse --short HEAD
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
    OUTPUT_VARIABLE _ac_git_hash
    OUTPUT_STRIP_TRAILING_WHITESPACE
    ERROR_QUIET
    RESULT_VARIABLE _ac_git_rc)
  if(_ac_git_rc EQUAL 0 AND _ac_git_hash)
    set(AC_GIT_HASH "${_ac_git_hash}")
  endif()
endif()
configure_file(src/version.h.in "${CMAKE_CURRENT_BINARY_DIR}/generated/ac_version.h" @ONLY)

# ---------------------------------------------------------------------------
# Engine sources. Compiled once as an OBJECT library so that the shared
# library (public C API) and the unit tests (internal C++ API) share objects.
# ---------------------------------------------------------------------------
set(AC_ENGINE_SOURCES
  src/core/flicks.cpp
  src/core/logger.cpp
  src/core/task_queue.cpp
  src/core/json_util.cpp
  src/api/api_util.cpp
  src/api/event_queue.cpp
  src/api/engine_impl.cpp
  src/api/api_engine.cpp
  src/api/api_stubs.cpp
  src/api/api_project.cpp
  src/api/project_runtime.cpp
  src/api/api_media.cpp
  src/media/fingerprint.cpp
  src/media/probe.cpp
  src/media/ffmpeg_util.cpp
  src/media/decoder.cpp
  src/media/thumbnails.cpp
  src/media/waveform.cpp
  src/media/audio_extract.cpp
  src/media/remux.cpp
  src/media/partial_file.cpp
  src/media/partial_plan.cpp
  src/cache/cache_manager.cpp
  src/render/layout.cpp
  src/render/timeline_renderer.cpp
  src/export/export_settings.cpp
  src/export/encoder.cpp
  src/export/exporter.cpp
  src/api/api_export.cpp
  src/gfx/layer.cpp
  src/gfx/d3d11_compositor.cpp
  src/api/api_preview.cpp
  src/audio/mixer.cpp
  src/audio/audio_reader.cpp
  src/audio/audio_output.cpp
  src/audio/miniaudio_impl.c
  src/persist/file_io.cpp
  src/persist/project_store.cpp
  src/package/hash.cpp
  src/package/byte_io.cpp
  src/package/zip64.cpp
  src/package/package_writer.cpp
  src/package/package_reader.cpp
  src/package/media_store.cpp
  src/package/project_package.cpp
  src/model/types.cpp
  src/model/json_io.cpp
  src/model/editor.cpp
  src/model/commands.cpp
  src/model/subclips.cpp
  src/model/session.cpp
  src/text/unicode.cpp
  src/text/raster.cpp
  src/text/font.cpp
  src/text/text_layer.cpp
  src/api/api_text.cpp
  src/asr/words.cpp
  src/asr/transcriber.cpp
  src/asr/sherpa_recognizer.cpp
  src/model/captions.cpp
  src/api/api_asr.cpp
  src/asr/profanity.cpp
  src/asr/syllables.cpp
  src/model/mutes.cpp
  src/model/region_layout.cpp
  src/model/clip_timing.cpp
  src/model/background.cpp
  src/model/motion.cpp
  src/model/overlay.cpp
  src/audio/stretcher.cpp
  src/audio/sounds.cpp
  src/model/music.cpp
  src/model/source_ranges.cpp
  src/model/volume_curve.cpp
  src/model/scenes.cpp
  src/model/auto_volume.cpp
  src/asr/speech.cpp
  src/api/api_scenes.cpp
  src/audio/audio_input.cpp
  src/audio/wasapi_input.cpp
  src/audio/audition.cpp
  src/audio/loop_reader.cpp
  src/audio/recording_store.cpp
  src/audio/recorder.cpp
  src/api/api_audio.cpp
  src/api/api_package.cpp
  src/talkshow/rules.cpp
  src/talkshow/analysis.cpp
  src/api/api_talkshow.cpp
  src/model/talkshow.cpp
)

if(APPLE)
  list(APPEND AC_ENGINE_SOURCES src/gfx/metal_compositor.mm)
  set_source_files_properties(src/gfx/metal_compositor.mm PROPERTIES COMPILE_OPTIONS "-fobjc-arc")
endif()

add_library(autocut_engine_obj OBJECT ${AC_ENGINE_SOURCES})
target_include_directories(autocut_engine_obj
  PUBLIC
    "${CMAKE_CURRENT_SOURCE_DIR}/include"
    "${CMAKE_CURRENT_SOURCE_DIR}/src"
    "${CMAKE_CURRENT_BINARY_DIR}/generated")
# AC_ENGINE_BUILD switches AC_API to dllexport on Windows.
target_compile_definitions(autocut_engine_obj PUBLIC AC_ENGINE_BUILD=1)
set_target_properties(autocut_engine_obj PROPERTIES
  POSITION_INDEPENDENT_CODE ON
  C_VISIBILITY_PRESET hidden
  CXX_VISIBILITY_PRESET hidden
  VISIBILITY_INLINES_HIDDEN ON)
ac_set_warnings(autocut_engine_obj)

# The public C header must stay pure ASCII (FE native plugins compile it on
# non-UTF-8 code pages: MSVC C4819). Also checked by AbiHeader.IsPureAscii.
file(READ "${PROJECT_SOURCE_DIR}/include/autocut_engine.h" _ac_header_hex HEX)
# Drop every ASCII byte (hex 00..7f); anything left means a byte >= 0x80.
string(REGEX REPLACE "[0-7][0-9a-f]" "" _ac_header_non_ascii "${_ac_header_hex}")
if(NOT _ac_header_non_ascii STREQUAL "")
  message(FATAL_ERROR "include/autocut_engine.h must be pure ASCII (found bytes >= 0x80)")
endif()
find_package(Threads REQUIRED)
target_link_libraries(autocut_engine_obj PUBLIC Threads::Threads nlohmann_json::nlohmann_json ac_xxhash ac_miniaudio zlib ac_harfbuzz)
# Third-party single-file implementation: compiled without our warning flags.
if(MSVC)
  set_source_files_properties(src/audio/miniaudio_impl.c PROPERTIES COMPILE_OPTIONS "/W0")
else()
  set_source_files_properties(src/audio/miniaudio_impl.c PROPERTIES COMPILE_OPTIONS "-w")
endif()
if(CMAKE_SYSTEM_NAME STREQUAL "Linux" OR CMAKE_SYSTEM_NAME STREQUAL "Android")
  target_link_libraries(autocut_engine_obj PUBLIC ${CMAKE_DL_LIBS} m)
elseif(APPLE)
  # miniaudio Core Audio backend, then Metal and VideoToolbox frames.
  set(AC_APPLE_FRAMEWORKS "-framework CoreAudio" "-framework AudioToolbox" "-framework CoreFoundation"
    "-framework Foundation" "-framework CoreGraphics" "-framework CoreVideo" "-framework Metal"
    "-framework CoreMedia" "-framework VideoToolbox")
  target_link_libraries(autocut_engine_obj PUBLIC ${AC_APPLE_FRAMEWORKS})
endif()
if(AC_HAVE_GPU)
  target_compile_definitions(autocut_engine_obj PUBLIC AC_HAVE_GPU=1)
endif()
if(WIN32)
  # BE-6 preview: D3D11 compositor, DXGI shared textures, runtime shader compile.
  target_link_libraries(autocut_engine_obj PUBLIC d3d11 dxgi d3dcompiler winmm)
endif()
if(AC_WITH_FFMPEG)
  target_link_libraries(autocut_engine_obj PUBLIC autocut::ffmpeg)
  target_compile_definitions(autocut_engine_obj PUBLIC AC_HAVE_FFMPEG=1
    AC_FFMPEG_FLAVOR="${AC_FFMPEG_FLAVOR}")
endif()

if(AC_ENGINE_SHARED)
  add_library(autocut_engine SHARED $<TARGET_OBJECTS:autocut_engine_obj>)
else()
  add_library(autocut_engine STATIC $<TARGET_OBJECTS:autocut_engine_obj>)
endif()
target_include_directories(autocut_engine PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/include")
# zlib-ng (static) is linked into the shared library. For the iOS static
# library the app must also link zlib-ng (DevOps: see engine/README.md).
target_link_libraries(autocut_engine PRIVATE Threads::Threads zlib ac_harfbuzz)
if(WIN32)
  target_link_libraries(autocut_engine PRIVATE d3d11 dxgi d3dcompiler winmm)
elseif(APPLE)
  target_link_libraries(autocut_engine PRIVATE ${AC_APPLE_FRAMEWORKS})
endif()
if(AC_WITH_FFMPEG)
  target_link_libraries(autocut_engine PRIVATE autocut::ffmpeg)
endif()
set_target_properties(autocut_engine PROPERTIES
  C_VISIBILITY_PRESET hidden
  CXX_VISIBILITY_PRESET hidden
  VISIBILITY_INLINES_HIDDEN ON
  VERSION ${PROJECT_VERSION}
  SOVERSION ${PROJECT_VERSION_MAJOR})
if(APPLE AND AC_ENGINE_SHARED)
  set_target_properties(autocut_engine PROPERTIES INSTALL_NAME_DIR "@rpath")
endif()

install(TARGETS autocut_engine
  RUNTIME DESTINATION bin
  LIBRARY DESTINATION lib
  ARCHIVE DESTINATION lib)
install(FILES include/autocut_engine.h DESTINATION include)

# Engine resources (bundled OFL fonts, BE-TEXT). The engine looks for
# <directory of the engine library>/resources unless
# ac_engine_config.resources_dir says otherwise; the app must ship this folder
# next to the DLL/.so (macOS/iOS: inside the bundle, path passed explicitly).
set(AC_RESOURCES_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/assets")
add_custom_target(ac_resources ALL
  COMMAND ${CMAKE_COMMAND} -E copy_directory "${AC_RESOURCES_SOURCE_DIR}/fonts"
          "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}/resources/fonts"
  COMMENT "Copying engine resources (fonts)")
# Speech model + runtime (F-036): fetched by tools/fetch_asr.ps1, not in git.
# Without it the engine works, ac_asr_start reports AC_ERR_MODEL_MISSING.
if(EXISTS "${AC_RESOURCES_SOURCE_DIR}/asr/encoder.int8.onnx")
  add_custom_command(TARGET ac_resources POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy_directory_if_different "${AC_RESOURCES_SOURCE_DIR}/asr"
            "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}/resources/asr")
else()
  message(STATUS "Autocut engine: no speech model in assets/asr (run tools/fetch_asr.ps1)")
endif()
add_dependencies(autocut_engine ac_resources)
install(DIRECTORY assets/fonts DESTINATION bin/resources)

# Text template dump tool (BE-TEXT): renders a text preset over a black
# canvas into a BMP for visual review / font comparison.
add_executable(ac_text_dump tools/text_dump.cpp $<TARGET_OBJECTS:autocut_engine_obj>)
target_link_libraries(ac_text_dump PRIVATE autocut_engine_obj)
ac_set_warnings(ac_text_dump)
target_compile_definitions(ac_text_dump PRIVATE AC_ASSETS_DIR="${AC_RESOURCES_SOURCE_DIR}")
if(WIN32)
  target_link_libraries(ac_text_dump PRIVATE shell32)
endif()
if(AC_WITH_FFMPEG)
  ac_copy_ffmpeg_runtime(ac_text_dump)
endif()

# ---------------------------------------------------------------------------
# Tests
# ---------------------------------------------------------------------------
if(AC_BUILD_TESTS AND NOT CMAKE_SYSTEM_NAME MATCHES "iOS|Android")
  enable_testing()
  add_subdirectory(tests)
endif()

message(STATUS "Autocut engine ${PROJECT_VERSION}+${AC_GIT_HASH}: shared=${AC_ENGINE_SHARED} ffmpeg=${AC_WITH_FFMPEG} tests=${AC_BUILD_TESTS}")
