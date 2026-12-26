#include "model/talkshow.h"

#include <algorithm>

#include "model/editor.h"

namespace ac::model {
namespace {

[[noreturn]] void bad(const std::string& detail) {
  throw CommandError(AC_ERR_INVALID_ARGUMENT, "bad_command", detail);
}

SourceRange range_from_json(const Json& j) {
  if (!j.is_object() || !j.contains("startFl") || !j["startFl"].is_number_integer() || !j.contains("endFl") ||
      !j["endFl"].is_number_integer())
    bad("a range needs the integers 'startFl' and 'endFl'");
  const SourceRange r{j["startFl"].get<int64_t>(), j["endFl"].get<int64_t>()};
  if (r.end_fl <= r.start_fl) bad("empty range");
  return r;
}

}  // namespace

std::vector<LiveClip> live_clips_from_json(const Json& list, int64_t media_fl) {
  if (!list.is_array() || list.empty()) bad("'clips' must be a list with at least one clip");
  std::vector<LiveClip> out;
  for (const Json& j : list) {
    const SourceRange r = range_from_json(j);
    if (r.start_fl < 0 || r.end_fl > media_fl) bad("clip outside of the media");
    LiveClip c;
    c.start_fl = r.start_fl;
    c.end_fl = r.end_fl;
    if (j.contains("title") && !j["title"].is_null()) {
      if (!j["title"].is_string()) bad("'title' must be a string");
      c.title = j["title"].get<std::string>();
    }
    if (j.contains("cuts") && !j["cuts"].is_null()) {
      if (!j["cuts"].is_array()) bad("'cuts' must be a list");
      for (const Json& k : j["cuts"]) {
        SourceRange cut = range_from_json(k);
        cut.start_fl = std::max(cut.start_fl, c.start_fl);
        cut.end_fl = std::min(cut.end_fl, c.end_fl);
        if (cut.end_fl > cut.start_fl) c.cuts.push_back(cut);
      }
      std::sort(c.cuts.begin(), c.cuts.end(), [](const SourceRange& a, const SourceRange& b) { return a.start_fl < b.start_fl; });
      std::vector<SourceRange> joined;
      for (const SourceRange& cut : c.cuts) {
        if (!joined.empty() && cut.start_fl <= joined.back().end_fl) {
          joined.back().end_fl = std::max(joined.back().end_fl, cut.end_fl);
        } else {
          joined.push_back(cut);
        }
      }
      c.cuts = std::move(joined);
    }
    out.push_back(std::move(c));
  }
  return out;
}

std::vector<SourceRange> live_pieces(const LiveClip& c, core::Rational fps, int64_t media_fl) {
  std::vector<SourceRange> out;
  const auto add = [&](int64_t a, int64_t b) {
    if (b <= a) return;
    a = core::snap_to_frame(a, fps, core::Rounding::Floor);
    b = core::snap_to_frame(b, fps, core::Rounding::Ceil);
    if (b > media_fl) b = core::snap_to_frame(media_fl, fps, core::Rounding::Floor);
    if (!out.empty() && a <= out.back().end_fl) {  // a cut of less than a frame: nothing is left out
      out.back().end_fl = std::max(out.back().end_fl, b);
    } else if (b > a) {
      out.push_back({a, b});
    }
  };
  int64_t at = c.start_fl;
  for (const SourceRange& cut : c.cuts) {
    add(at, cut.start_fl);
    at = cut.end_fl;
  }
  add(at, c.end_fl);
  return out;
}

}  // namespace ac::model
