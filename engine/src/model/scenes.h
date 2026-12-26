// Scenes of the video for the level of the music (F-071, m3-music-auto-volume.md
// sections 2 and 3): where somebody speaks, kinds set by hand, cuts.
//
// Kinds set by hand live on the clips of the main track, in source time (still
// images: from their start): Clip::extra["sceneKinds"] =
// [{"srcInFl","srcOutFl","kind"}], sorted, never overlapping. Parts outside the
// clip are kept, like everything else in source time.
#pragma once

#include <cstdint>
#include <string>
#include <vector>

#include "model/editor.h"
#include "model/types.h"

namespace ac::model {

inline constexpr const char* kSceneSpeech = "speech";
inline constexpr const char* kSceneBroll = "broll";
inline constexpr const char* kSceneTimelapse = "timelapse";

// Speech closer together than this is one scene: 1 s down, 1 s up and at least
// 1 s of loud music would not fit in between.
inline constexpr int64_t kSpeechGapFl = 3 * core::kFlicksPerSecond;
inline constexpr int64_t kMinSpeechFl = core::kFlicksPerSecond / 4;

enum class SceneMode { Voice, Scenes };
bool scene_mode_from(const std::string& s, SceneMode* out);  // "voice" | "scenes"
bool is_scene_kind(const std::string& s);

struct Scene {
  int64_t start_fl = 0, end_fl = 0;
  std::string kind;
  bool user = false;
};

// Source ranges in which speech counts: every clip that is heard and is not
// music, up to 1.5x, without the regions whose music is removed (F-055).
struct SpeechPart {
  const Clip* clip = nullptr;
  const MediaRef* media = nullptr;
  SourceRange source;
};
std::vector<SpeechPart> speech_parts(const Document& doc);

// Everything that decides the scenes, as a short text.
std::string scene_signature(const Document& doc, SceneMode mode);
// From 0 to the end of the main track without gaps. `speech`: timeline ranges
// in any order, as they were found.
std::vector<Scene> build_scenes(const Document& doc, SceneMode mode, std::vector<SourceRange> speech);
// Boundaries between the clips of the main track.
std::vector<int64_t> scene_cuts(const Document& doc);

void shift_scene_kinds(Clip& c, int64_t delta_fl);

// scene.set_kind {startFl, endFl, kind} -> {count} clips
void cmd_scene_set_kind(Editor& ed, const Json& cmd, Json& result);
// scene.clear_kind {startFl, endFl} -> {count}
void cmd_scene_clear_kind(Editor& ed, const Json& cmd, Json& result);

}  // namespace ac::model
