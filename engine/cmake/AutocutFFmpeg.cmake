# FFmpeg integration (BE-2 / DevOps-2). Disabled by default until the prebuilt
# FFmpeg packages exist.
#
#   -DAC_WITH_FFMPEG=ON -DAC_FFMPEG_ROOT=<prefix with include/ and lib/>
#   -DAC_FFMPEG_FLAVOR=lgpl|gpl      (reported in ac_engine_get_capabilities)
#
# Defines the imported target autocut::ffmpeg.

set(AC_FFMPEG_ROOT "" CACHE PATH "Prefix of a prebuilt FFmpeg (include/, lib/)")
set(AC_FFMPEG_FLAVOR "lgpl" CACHE STRING "FFmpeg build flavor: lgpl or gpl")
set_property(CACHE AC_FFMPEG_FLAVOR PROPERTY STRINGS lgpl gpl)

if(NOT AC_WITH_FFMPEG)
  return()
endif()

set(_ac_ff_components avformat avcodec avutil swscale swresample)
find_path(AC_FFMPEG_INCLUDE_DIR libavformat/avformat.h
  HINTS "${AC_FFMPEG_ROOT}/include" REQUIRED)

add_library(autocut::ffmpeg INTERFACE IMPORTED)
target_include_directories(autocut::ffmpeg INTERFACE "${AC_FFMPEG_INCLUDE_DIR}")
foreach(_c IN LISTS _ac_ff_components)
  find_library(AC_FFMPEG_${_c}_LIBRARY NAMES ${_c} lib${_c}
    HINTS "${AC_FFMPEG_ROOT}/lib" REQUIRED)
  target_link_libraries(autocut::ffmpeg INTERFACE "${AC_FFMPEG_${_c}_LIBRARY}")
endforeach()
message(STATUS "FFmpeg (${AC_FFMPEG_FLAVOR}) headers: ${AC_FFMPEG_INCLUDE_DIR}")
