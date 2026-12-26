// Partial media files, "<name>.acpart" (F-073 "only the parts used", ADR-010
// sec. 14): the bytes of a media file that are needed to decode some ranges of
// it, at their original offsets, without cutting or encoding anything.
//
//   magic            8  "ACPART\r\n"
//   version          4  1
//   header bytes     4  everything up to the first kept byte
//   original bytes   8
//   duration         8  flicks, as probed from the original
//   segments         4
//   ranges           4
//   extension        8  ASCII of the original name, zero padded
//   fingerprint     40  ASCII of the original, zero padded
//   segments      16*n  {offset in the original, length}, ascending, with gaps
//   ranges        16*n  {start, end} in flicks, ascending, with gaps
//   check           16  XXH3-128 of all of the above
//   data                the segments back to back
//
// Little endian. The position of a segment in the file follows from the lengths
// before it. Files come out of packages: nothing in them is trusted.
#pragma once

#include <cstdint>
#include <filesystem>
#include <memory>
#include <string>
#include <vector>

#include <nlohmann/json.hpp>

#include "package/byte_io.h"

namespace ac::media {

inline constexpr const char* kPartialExtension = ".acpart";
inline constexpr size_t kMaxPartialSegments = size_t{1} << 20;
inline constexpr size_t kMaxPartialRanges = size_t{1} << 16;

struct ByteRange {
  uint64_t offset = 0;
  uint64_t length = 0;
  bool operator==(const ByteRange& o) const { return offset == o.offset && length == o.length; }
};
struct TimeRange {  // flicks, [start, end)
  int64_t start_fl = 0;
  int64_t end_fl = 0;
  bool operator==(const TimeRange& o) const { return start_fl == o.start_fl && end_fl == o.end_fl; }
};

// Sorts, joins what overlaps or is at most `gap` apart, drops empty ones.
void join_ranges(std::vector<ByteRange>* ranges, uint64_t gap = 0);
void join_ranges(std::vector<TimeRange>* ranges);

struct PartialInfo {
  uint64_t original_bytes = 0;
  int64_t duration_fl = 0;
  std::string extension;    // "mp4"; may be empty
  std::string fingerprint;  // "xxh3:<32 hex>"
  std::vector<ByteRange> segments;
  std::vector<TimeRange> ranges;

  uint64_t kept_bytes() const;
  uint64_t header_bytes() const;
  uint64_t file_bytes() const { return header_bytes() + kept_bytes(); }
};
// {"ranges":[[startFl,endFl],...],"originalBytes":n}, as in MediaRef::partial.
nlohmann::json to_json(const PartialInfo& info);
std::vector<uint8_t> encode_partial_header(const PartialInfo& info);

// Bytes of a media file at their original offsets, whole or partial.
class MediaBytes {
 public:
  // AC_ERR_CORRUPT_FILE "partial_damaged: ..." for a partial file with a bad
  // header, AC_ERR_VERSION_TOO_NEW for one of a newer app.
  static package::IoStatus open(const std::filesystem::path& file, std::unique_ptr<MediaBytes>* out);

  bool partial() const { return partial_; }
  const PartialInfo& info() const { return info_; }  // partial files only
  uint64_t size() const { return partial_ ? info_.original_bytes : file_->size(); }  // of the original
  // Bytes that are there. One range for a whole file.
  const std::vector<ByteRange>& present() const { return info_.segments; }
  package::FileSource& file() { return *file_; }

  // Reads up to `len` bytes at an offset of the original. *got = 0: nothing is
  // there, a gap or the end.
  package::IoStatus read(uint64_t offset, void* buf, size_t len, size_t* got);
  // Identifies what can be read here; "" for a whole file.
  const std::string& content_key() const { return key_; }

 private:
  MediaBytes() = default;
  std::unique_ptr<package::FileSource> file_;
  bool partial_ = false;
  PartialInfo info_;
  std::vector<uint64_t> at_;  // position of each segment in the file
  size_t last_ = 0;
  std::string key_;
};

// Key for what is worked out from a media file and kept (waveform, thumbnails):
// `fingerprint`, with an addition for a partial file, which has gaps.
std::string cache_key(const std::filesystem::path& file, const std::string& fingerprint);

// Is it a partial file? Reads the first bytes only.
bool is_partial_file(const std::filesystem::path& file);
// Header of a partial file. *info is untouched and *partial false for any other file.
package::IoStatus read_partial_info(const std::filesystem::path& file, bool* partial, PartialInfo* info,
                                    std::string* content_key = nullptr);

// A new partial file as a stream: the header, then the bytes out of `from`. All
// segments of `info` must be present there.
class PartialWriterSource final : public package::ByteSource {
 public:
  PartialWriterSource(MediaBytes& from, const PartialInfo& info);
  uint64_t size() const override { return size_; }
  package::IoStatus read_at(uint64_t offset, void* buf, size_t len) override;

 private:
  MediaBytes& from_;
  std::vector<uint8_t> header_;
  std::vector<ByteRange> segments_;
  std::vector<uint64_t> at_;
  uint64_t size_ = 0;
};

}  // namespace ac::media
