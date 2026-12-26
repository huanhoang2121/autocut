// Fast media fingerprint (overview.md "Van tay media"): XXH3-128 over the file
// size, the first and last 1 MiB and the probed duration. Not a full-file hash:
// a 4 h recording is fingerprinted in a few milliseconds. Used as the media
// dedup key (media.add), cache key and relink check. A partial file
// (media/partial_file.h) has the fingerprint of its original.
#pragma once

#include <cstdint>
#include <filesystem>
#include <string>

#include "autocut_engine.h"

namespace ac::media {

inline constexpr size_t kFingerprintChunk = 1u << 20;  // 1 MiB

struct FingerprintResult {
  ac_result code = AC_OK;
  std::string value;    // "xxh3:<32 hex>"
  std::string message;  // on failure
};

FingerprintResult media_fingerprint(const std::filesystem::path& file, int64_t duration_fl);

}  // namespace ac::media
