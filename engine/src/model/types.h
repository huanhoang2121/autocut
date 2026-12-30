// Project document model: immutable value types shared between versions.
//
// A Document is never mutated after it is published. Edits build a new
// Document that shares every untouched Track/Clip/MediaRef through
// std::shared_ptr<const T> (structural sharing), so undo/redo keeps whole
// versions cheaply and export/preview/autosave take O(1) snapshots.
//
// Time values are int64 flicks (core/flicks.h). Transform positions are
// relative to the canvas (F-003/F-013), crop rectangles relative to the source.
#pragma once

#include <cstdint>
#include <memory>
#include <optional>
#include <string>
#include <vector>

#include <nlohmann/json.hpp>

#include "core/flicks.h"

namespace ac::model {

using Json = nlohmann::json;
using Id = std::string;

enum class TrackType { Main, Overlay, Audio, Text, Subtitle };
enum class ClipType { Video, Image, Audio, Text };
enum class MediaKind { Video, Image, Audio };
enum class FitMode { Fit, Fill };

const char* to_string(TrackType t) noexcept;
const char* to_string(ClipType t) noexcept;
const char* to_string(MediaKind k) noexcept;
const char* to_string(FitMode f) noexcept;
std::optional<TrackType> track_type_from_string(const std::string& s);
std::optional<ClipType> clip_type_from_string(const std::string& s);
std::optional<MediaKind> media_kind_from_string(const std::string& s);
std::optional<FitMode> fit_from_string(const std::string& s);

// Limits from the requirements.
inline constexpr int kMaxOverlayTracks = 10;   // F-005 item 1
inline constexpr int kMaxAudioTracks = 10;
inline constexpr int kMaxTextTracks = 20;
inline constexpr int kMaxSubtitleTracks = 20;
inline constexpr double kMinScale = 0.10;      // F-013: 10% .. 500%
inline constexpr double kMaxScale = 5.00;
inline constexpr double kMaxRotationDeg = 360.0;
inline constexpr double kMinCropFraction = 0.05;  // F-013: crop >= 5% of the source
inline constexpr double kMaxVolume = 4.0;      // F-014: 0 .. 400% (linear amplitude)
inline constexpr int64_t kMaxFadeFl = 10 * core::kFlicksPerSecond;  // F-021: 0 .. 10 s
inline constexpr int64_t kDefaultImageDurationFl = 3 * core::kFlicksPerSecond;  // 3.0 s
inline constexpr int64_t kMaxStillDurationFl = 4 * 3600 * core::kFlicksPerSecond;  // 4 h

struct Speed {
  int64_t num = 10;  // speed = num / den (10/10 = 1x, 20/10 = 2x)
  int64_t den = 10;
  bool keep_pitch = true;
};

struct CropRect {  // fractions of the (rotation-corrected) source frame
  double x = 0, y = 0, w = 1, h = 1;
  bool operator==(const CropRect& o) const {
    return x == o.x && y == o.y && w == o.w && h == o.h;
  }
};

struct Transform {
  FitMode fit = FitMode::Fit;
  double x = 0.0;  // offset of the clip centre from the canvas centre, in canvas widths/heights
  double y = 0.0;
  double scale = 1.0;  // 1.0 = size given by fit/fill
  double rotation_deg = 0.0;
  bool flip_h = false;
  bool flip_v = false;
  std::optional<CropRect> crop;
};

// F-071, model/volume_curve.h: one volume keyframe, in source time.
struct VolumePoint {
  Id id;  // unique within its clip
  int64_t src_fl = 0;
  double gain = 1.0;   // 0 .. 2
  bool linear = false;  // up to the next point; else smoothstep
  bool user = true;     // set or changed by hand; false = made by music.auto_volume.apply
  std::optional<int64_t> auto_fl;  // user points: where the automatic one was
  bool operator==(const VolumePoint& o) const {
    return id == o.id && src_fl == o.src_fl && gain == o.gain && linear == o.linear && user == o.user && auto_fl == o.auto_fl;
  }
};

struct VolumeCurve {
  bool enabled = true;
  std::vector<VolumePoint> points;  // ascending, never two at one time, never empty in a document
  Json applied;                     // "auto": how the last automatic run was made, else null
  bool operator==(const VolumeCurve& o) const {
    return enabled == o.enabled && points == o.points && applied == o.applied;
  }
};

struct ClipAudio {
  double volume = 1.0;  // linear amplitude 0..4
  bool muted = false;
  bool detached = false;  // audio moved to a separate audio clip (F-014)
  // F-021, timeline time from the edges of the clip, as set by the user. What is
  // heard is effective_fades(): both shrink together on a shorter clip.
  int64_t fade_in_fl = 0;
  int64_t fade_out_fl = 0;
  std::optional<VolumeCurve> curve;  // F-071: multiplied with the volume
};

struct Clip {
  Id id;
  ClipType type = ClipType::Video;
  Id media_id;              // empty for text
  int64_t start_fl = 0;     // timeline start
  int64_t src_in_fl = 0;    // source range [in, out); for images/text: [0, duration)
  int64_t src_out_fl = 0;
  Speed speed;
  Transform transform;
  ClipAudio audio;
  Id detached_from;         // audio clip created by clip.detach_audio: the video clip id
  Json text;                // text clips: text layer (text/text_layer.h TextSpec JSON), else null
  Json extra = Json::object();  // fields this engine version does not model (round-trip)

  // Timeline duration = source length / speed.
  int64_t duration_fl() const noexcept;
  int64_t end_fl() const noexcept { return start_fl + duration_fl(); }
  bool has_source_time() const noexcept { return type == ClipType::Video || type == ClipType::Audio; }
  bool is_visual() const noexcept { return type != ClipType::Audio; }
};
// Fades that fit the clip: in the ratio they were set when it is too short.
void effective_fades(const Clip& c, int64_t* in_fl, int64_t* out_fl) noexcept;
using ClipPtr = std::shared_ptr<const Clip>;

struct Track {
  Id id;
  TrackType type = TrackType::Overlay;
  bool muted = false;
  bool hidden = false;
  std::vector<ClipPtr> items;  // sorted by start_fl; main track is gap-free from 0
  Json extra = Json::object();

  int64_t end_fl() const noexcept;
};
using TrackPtr = std::shared_ptr<const Track>;

struct SourceRange {  // flicks of the media, [start, end)
  int64_t start_fl = 0;
  int64_t end_fl = 0;
  bool operator==(const SourceRange& o) const { return start_fl == o.start_fl && end_fl == o.end_fl; }
};

struct MediaRef {
  Id id;
  MediaKind kind = MediaKind::Video;
  Json locator = Json::object();  // {"relative","absolute","platformRef"}
  std::string fingerprint;
  int64_t duration_fl = 0;        // 0 for images
  bool has_video = false;
  bool has_audio = false;
  Json probe = Json::object();    // probe result as given (ac_media_probe_start)
  // F-073: only these parts of the media are there (media/partial_file.h);
  // ascending, never touching. Empty = the whole media.
  std::vector<SourceRange> partial;
  int64_t original_bytes = 0;     // size of the whole media, when partial
  Json extra = Json::object();
};
using MediaPtr = std::shared_ptr<const MediaRef>;

struct Settings {
  std::string aspect = "9:16";
  int32_t canvas_w = 1080;
  int32_t canvas_h = 1920;
  core::Rational fps{30, 1};
  // F-004 (model/background.h). Colours carry "color" and the older "rgba".
  Json background = Json{{"type", "color"}, {"color", "#000000"}, {"rgba", "#000000FF"}};
};

// Returns the 1080p canvas size for a supported aspect ("9:16", "16:9", "1:1", "4:5").
bool canvas_for_aspect(const std::string& aspect, int32_t* w, int32_t* h) noexcept;
bool is_supported_fps(core::Rational fps) noexcept;

// Child clip (F-074): a marked timeline range exported as its own file.
struct Subclip {
  Id id;
  int64_t start_fl = 0;
  int64_t end_fl = 0;
  std::optional<std::string> title;  // typed by the user; unset = follows the title text
  bool part = false;                 // part of a long talkshow (F-063 item 14)
  Json extra = Json::object();
};

struct Document {
  Id id;
  std::string name;
  Settings settings;
  std::vector<MediaPtr> media;
  std::vector<TrackPtr> tracks;  // tracks[0] is always the main track
  std::vector<Subclip> subclips;   // sorted, never overlapping (F-074)
  Json highlight = Json::object();  // project options: startNumber, nameTemplate, liveDate, titleFont
  Json extra = Json::object();

  const Track& main_track() const { return *tracks.front(); }
  int64_t duration_fl() const noexcept;  // end of the main track (F-005)
  // Minimum clip length: ceil(0.1 s * fps) frames (F-008 clarification m1).
  int64_t min_clip_fl() const noexcept;
  int64_t frame_fl() const noexcept;

  // Lookups (linear; documents are small: hundreds of clips).
  const MediaRef* find_media(const Id& key) const noexcept;
  const MediaRef* find_media_by_fingerprint(const std::string& fp) const noexcept;
  int find_track_index(const Id& key) const noexcept;  // -1 if missing
  // Returns track index and item index of a clip, or false.
  bool find_clip(const Id& key, int* track_index, int* item_index) const noexcept;
  const Clip* clip(const Id& key) const noexcept;
  size_t clip_count() const noexcept;
};
using DocumentPtr = std::shared_ptr<const Document>;

// A fresh document with only the main track.
Document make_empty_document(const Id& id, const std::string& name);

}  // namespace ac::model
