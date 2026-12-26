// Which bytes of a media file are needed to decode some ranges of it (F-073
// "only the parts used"). Reads the index of the container, not the media.
#pragma once

#include <filesystem>
#include <string>
#include <vector>

#include "core/cancel.h"
#include "core/flicks.h"
#include "media/partial_file.h"

namespace ac::media {

// Kept around every range, so that cuts can still be moved a little.
inline constexpr int64_t kPartialPadFl = 2 * core::kFlicksPerSecond;
// From this share on the whole file is kept.
inline constexpr int kMostlyUsedPercent = 90;

// Pads, clamps to [0, duration] and joins.
std::vector<TimeRange> padded_ranges(std::vector<TimeRange> used, int64_t duration_fl);

struct PartialPlan {
  ac_result code = AC_OK;  // AC_ERR_CANCELLED, AC_ERR_IO, AC_ERR_NOT_FOUND
  std::string message;
  // Not empty: keep the file as it is. "no_index", "mostly_used", "unsupported".
  std::string whole;
  PartialInfo info;
};
// `used` in flicks of the original, not padded yet. A partial file is cut
// again out of what it has; it is never "whole" because of its index.
PartialPlan plan_partial(const std::filesystem::path& file, const std::vector<TimeRange>& used,
                         const core::CancelToken& cancel);

}  // namespace ac::media
