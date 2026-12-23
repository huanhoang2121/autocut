# Third-party source dependencies fetched at configure time. Every archive is
# pinned by version AND SHA-256 (docs/03-architecture/third-party.md).
#
# Offline builds: -DFETCHCONTENT_SOURCE_DIR_NLOHMANN_JSON=<extracted json dir>

include(FetchContent)

# nlohmann/json 3.12.0 (MIT) — project document, commands, JSON results.
set(JSON_BuildTests OFF CACHE INTERNAL "")
set(JSON_Install OFF CACHE INTERNAL "")
FetchContent_Declare(nlohmann_json
  URL https://github.com/nlohmann/json/releases/download/v3.12.0/json.tar.xz
  URL_HASH SHA256=42f6e95cad6ec532fd372391373363b62a14af6d771056dbfc86160e6dfff7aa
  DOWNLOAD_EXTRACT_TIMESTAMP TRUE)
FetchContent_MakeAvailable(nlohmann_json)

# xxHash 0.8.3 (BSD-2-Clause) — XXH3-128 per-entry integrity of .acpkg packages
# (ADR-010) and media fingerprints. Header-only use: the implementation is
# compiled once in src/package/hash.cpp; the upstream CMake build is not used.
# Offline: -DFETCHCONTENT_SOURCE_DIR_XXHASH=<extracted xxHash dir>
FetchContent_Declare(xxhash
  URL https://github.com/Cyan4973/xxHash/archive/refs/tags/v0.8.3.tar.gz
  URL_HASH SHA256=aae608dfe8213dfd05d909a57718ef82f30722c392344583d3f39050c7f29a80
  DOWNLOAD_EXTRACT_TIMESTAMP TRUE
  SOURCE_SUBDIR ac-header-only-no-cmake)
FetchContent_MakeAvailable(xxhash)
add_library(ac_xxhash INTERFACE)
target_include_directories(ac_xxhash SYSTEM INTERFACE "${xxhash_SOURCE_DIR}")

# miniaudio 0.11.22 (Unlicense / MIT-0) — audio output device and playback clock
# for preview (BE-7). Single header; the implementation is compiled once in
# src/audio/miniaudio_impl.c with decoding/encoding/engine features disabled.
# Offline: -DFETCHCONTENT_SOURCE_DIR_MINIAUDIO=<extracted miniaudio dir>
FetchContent_Declare(miniaudio
  URL https://github.com/mackron/miniaudio/archive/refs/tags/0.11.22.tar.gz
  URL_HASH SHA256=bcb07bfb27e6fa94d34da73ba2d5642d4940b208ec2a660dbf4e52e6b7cd492f
  DOWNLOAD_EXTRACT_TIMESTAMP TRUE
  SOURCE_SUBDIR ac-header-only-no-cmake)
FetchContent_MakeAvailable(miniaudio)
add_library(ac_miniaudio INTERFACE)
target_include_directories(ac_miniaudio SYSTEM INTERFACE "${miniaudio_SOURCE_DIR}")

# zlib-ng 2.2.4 (Zlib license) — hardware-accelerated CRC-32 (PCLMUL / ARMv8 CRC)
# for ZIP entries of .acpkg packages (ADR-010). Native API (ZLIB_COMPAT=OFF),
# static, runtime CPU detection, no tests/tools/install.
# Offline: -DFETCHCONTENT_SOURCE_DIR_ZLIBNG=<extracted zlib-ng dir>
set(ZLIB_COMPAT OFF CACHE BOOL "" FORCE)
set(ZLIB_ENABLE_TESTS OFF CACHE BOOL "" FORCE)
set(ZLIBNG_ENABLE_TESTS OFF CACHE BOOL "" FORCE)
set(WITH_GTEST OFF CACHE BOOL "" FORCE)
set(WITH_GZFILEOP OFF CACHE BOOL "" FORCE)
set(WITH_NATIVE_INSTRUCTIONS OFF CACHE BOOL "" FORCE)
set(SKIP_INSTALL_ALL ON CACHE BOOL "" FORCE)
FetchContent_Declare(zlibng
  URL https://github.com/zlib-ng/zlib-ng/archive/refs/tags/2.2.4.tar.gz
  URL_HASH SHA256=a73343c3093e5cdc50d9377997c3815b878fd110bf6511c2c7759f2afb90f5a3
  DOWNLOAD_EXTRACT_TIMESTAMP TRUE)
set(_ac_saved_bsl_defined FALSE)
if(DEFINED BUILD_SHARED_LIBS)
  set(_ac_saved_bsl_defined TRUE)
  set(_ac_saved_bsl "${BUILD_SHARED_LIBS}")
endif()
set(BUILD_SHARED_LIBS OFF)  # only the static library (linked into our DLL)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
FetchContent_MakeAvailable(zlibng)
if(_ac_saved_bsl_defined)
  set(BUILD_SHARED_LIBS "${_ac_saved_bsl}")
else()
  unset(BUILD_SHARED_LIBS)
endif()

# HarfBuzz 10.4.0 (MIT "Old MIT") — text shaping (Vietnamese combining marks,
# kerning), glyph outlines with variable-font axes (hb-draw), font metadata
# (name table, OS/2 weight, fvar axes, cmap coverage) for the text layer
# (BE-TEXT, F-015, design-system §13). Built from the single-file amalgamation
# src/harfbuzz.cc with HarfBuzz's own OpenType font functions (no FreeType,
# no ICU/glib); the upstream build files are not used.
# Offline: -DFETCHCONTENT_SOURCE_DIR_HARFBUZZ=<extracted harfbuzz dir>
FetchContent_Declare(harfbuzz
  URL https://github.com/harfbuzz/harfbuzz/releases/download/10.4.0/harfbuzz-10.4.0.tar.xz
  URL_HASH SHA256=480b6d25014169300669aa1fc39fb356c142d5028324ea52b3a27648b9beaad8
  DOWNLOAD_EXTRACT_TIMESTAMP TRUE
  SOURCE_SUBDIR ac-no-cmake)
FetchContent_MakeAvailable(harfbuzz)
add_library(ac_harfbuzz STATIC "${harfbuzz_SOURCE_DIR}/src/harfbuzz.cc")
target_include_directories(ac_harfbuzz SYSTEM PUBLIC "${harfbuzz_SOURCE_DIR}/src")
set_target_properties(ac_harfbuzz PROPERTIES POSITION_INDEPENDENT_CODE ON
  CXX_VISIBILITY_PRESET hidden VISIBILITY_INLINES_HIDDEN ON)
if(MSVC)
  target_compile_options(ac_harfbuzz PRIVATE /W0 /bigobj /utf-8)
else()
  target_compile_options(ac_harfbuzz PRIVATE -w)
endif()
