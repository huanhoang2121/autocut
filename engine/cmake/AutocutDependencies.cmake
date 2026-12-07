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
