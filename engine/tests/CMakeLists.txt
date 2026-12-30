# ---------------------------------------------------------------------------
# GoogleTest
# ---------------------------------------------------------------------------
if(AC_USE_SYSTEM_GTEST)
  find_package(GTest REQUIRED)
else()
  include(FetchContent)
  set(gtest_force_shared_crt ON CACHE BOOL "" FORCE)  # match the /MD runtime on MSVC
  set(INSTALL_GTEST OFF CACHE BOOL "" FORCE)
  set(BUILD_GMOCK OFF CACHE BOOL "" FORCE)
  FetchContent_Declare(googletest
    URL https://github.com/google/googletest/archive/refs/tags/v1.17.0.tar.gz
    URL_HASH SHA256=65fab701d9829d38cb77c14acdc431d2108bfdbf8979e40eb8ae567edf10b27c
    DOWNLOAD_EXTRACT_TIMESTAMP TRUE)
  FetchContent_MakeAvailable(googletest)
  if(NOT TARGET GTest::gtest_main)
    add_library(GTest::gtest_main ALIAS gtest_main)
  endif()
endif()
include(GoogleTest)

# ---------------------------------------------------------------------------
# Unit tests: link the engine objects directly to reach internal C++ APIs.
# ---------------------------------------------------------------------------
add_executable(ac_engine_unit_tests
  unit/test_flicks.cpp
  unit/test_logger.cpp
  unit/test_task_queue.cpp
  unit/test_event_queue.cpp
  unit/test_api_engine.cpp
  unit/test_api_project.cpp
  unit/test_model_timeline.cpp
  unit/test_model_edit.cpp
  unit/test_model_session.cpp
  unit/test_subclips.cpp
  unit/test_captions.cpp
  unit/test_asr.cpp
  unit/test_mutes.cpp
  unit/test_region_layout.cpp
  unit/test_clip_timing.cpp
  unit/test_background.cpp
  unit/test_motion_overlay_model.cpp
  unit/test_motion_overlay_render.cpp
  unit/test_persist.cpp
  unit/test_package.cpp
  unit/test_project_package.cpp
  unit/test_media.cpp
  unit/test_media_cache.cpp
  unit/test_render_layout.cpp
  unit/test_preview.cpp
  unit/test_audio_mixer.cpp
  unit/test_export.cpp
  unit/test_text.cpp
  unit/test_music.cpp
  unit/test_music_regions.cpp
  unit/test_audio_extract.cpp
  unit/test_remux.cpp
  unit/test_partial_media.cpp
  unit/test_partial_model.cpp
  unit/test_recorder.cpp
  unit/test_volume_curve.cpp
  unit/test_auto_volume.cpp
  unit/test_speech.cpp
  unit/test_talkshow_rules.cpp
  unit/test_talkshow.cpp
  $<TARGET_OBJECTS:autocut_engine_obj>)
target_link_libraries(ac_engine_unit_tests PRIVATE autocut_engine_obj GTest::gtest_main)
ac_set_warnings(ac_engine_unit_tests)
target_compile_definitions(ac_engine_unit_tests PRIVATE
  AC_TEST_FIXTURES_DIR="${CMAKE_CURRENT_SOURCE_DIR}/fixtures"
  AC_ASSETS_DIR="${AC_RESOURCES_SOURCE_DIR}")
if(AC_WITH_FFMPEG)
  ac_copy_ffmpeg_runtime(ac_engine_unit_tests)
endif()
# Wall-clock based tests run alone: under `ctest -j` CPU contention can push
# them past their timing tolerance. They are excluded from discovery and
# registered by hand so RUN_SERIAL can be set (discovered names are not known
# at configure time in PRE_TEST mode).
set(AC_SERIAL_UNIT_TESTS
  RecorderTest.StartsAtTheMomentThePositionIsHeard
  RecorderTest.MicrophoneLostKeepsWhatWasSaid)
set(AC_SERIAL_UNIT_TESTS_WINDOWS_FFMPEG  # exist only in the Windows FFmpeg build
  PreviewTest.AudioClockOnNullDevice
  PreviewTest.PlayRangeGoesBackAndLeavesThePlayhead
  PreviewTest.PlayRangeEndsWithAnyOtherOrder
  RecorderApi.LinedUpWithThePreview)
if(AC_WITH_FFMPEG AND WIN32)
  list(APPEND AC_SERIAL_UNIT_TESTS ${AC_SERIAL_UNIT_TESTS_WINDOWS_FFMPEG})
endif()
list(JOIN AC_SERIAL_UNIT_TESTS ":" _ac_serial_filter)
gtest_discover_tests(ac_engine_unit_tests
  DISCOVERY_MODE PRE_TEST
  TEST_FILTER "-${_ac_serial_filter}"
  PROPERTIES TIMEOUT 120)
foreach(_t IN LISTS AC_SERIAL_UNIT_TESTS)
  add_test(NAME ${_t} COMMAND ac_engine_unit_tests --gtest_filter=${_t})
  set_tests_properties(${_t} PROPERTIES RUN_SERIAL TRUE TIMEOUT 60)
endforeach()

# ---------------------------------------------------------------------------
# ABI tests: run against the real shared library the app loads.
# ---------------------------------------------------------------------------
if(AC_ENGINE_SHARED)
  # Every AC_API function in the public header must be exported by the DLL/.so.
  add_executable(ac_abi_tests abi/test_exports.cpp)
  target_link_libraries(ac_abi_tests PRIVATE autocut_engine GTest::gtest_main ${CMAKE_DL_LIBS})
  if(AC_WITH_FFMPEG)
    ac_copy_ffmpeg_runtime(ac_abi_tests)
  endif()
  target_compile_definitions(ac_abi_tests PRIVATE
    AC_ENGINE_LIBRARY_PATH="$<TARGET_FILE:autocut_engine>"
    AC_ENGINE_HEADER_PATH="${PROJECT_SOURCE_DIR}/include/autocut_engine.h")
  ac_set_warnings(ac_abi_tests)
  gtest_discover_tests(ac_abi_tests DISCOVERY_MODE PRE_TEST PROPERTIES TIMEOUT 60)

  # The header must compile as plain C (ffigen parses it as C) and link.
  add_executable(ac_c_header_test abi/c_header_test.c)
  target_link_libraries(ac_c_header_test PRIVATE autocut_engine)
  ac_set_warnings(ac_c_header_test)
  add_test(NAME c_header_test COMMAND ac_c_header_test)
endif()
