// Music regions (F-055): parts of a clip with copyrighted music, silenced or
// lowered, with other music in their place. They live among the muted regions
// of the clip; the engine keeps the link to the replacement.

import '../../../core/engine/engine_api.dart';
import '../../editor/domain/timeline_model.dart';
import '../../profanity/domain/timeline_mute.dart';

export '../../profanity/domain/timeline_mute.dart';

/// Shortest music region, on the timeline.
const int minMusicRegionFl = Flicks.perSecond ~/ 2;
const int maxRegionFadeFl = Flicks.perSecond * 2;

/// Both halves of a split clip keep the id of the region: it takes the clip
/// to tell them apart.
typedef RegionRef = ({String clipId, String regionId});

/// The replacement of a region, compared with its place.
class RegionMusic {
  const RegionMusic(
    this.clip, {
    required this.startFl,
    required this.endFl,
    required this.short,
    required this.drift,
  });

  final TimelineClip clip;

  /// The whole region, all pieces of it if it was cut.
  final int startFl;
  final int endFl;

  /// The song ends before the region does.
  final bool short;

  /// The clip no longer lies on the region.
  final bool drift;
}

extension RegionRefOf on TimelineMute {
  RegionRef get ref => (clipId: clip.id, regionId: region.id);
}

/// One model lives for many frames of drawing.
final _cache = Expando<Map<String, RegionMusic>>();

extension MusicRegionTimeline on TimelineModel {
  List<TimelineMute> get musicRegions => [
    for (final m in allRegions)
      if (m.region.isMusic) m,
  ];

  List<TimelineMute> regionsOf(Set<RegionRef> refs) => refs.isEmpty
      ? const []
      : [
          for (final m in allRegions)
            if (refs.contains(m.ref)) m,
        ];

  /// The replacement in [region]; null = none, or its clip is gone.
  RegionMusic? musicOf(TimelineMute region) =>
      musicById(region.region.isMusic ? region.region.musicClipId : null);

  RegionMusic? musicById(String? clipId) =>
      clipId == null ? null : (_cache[this] ??= _replacements())[clipId];

  /// The clip is the replacement of a region.
  bool isReplacement(String clipId) => musicById(clipId) != null;

  Map<String, RegionMusic> _replacements() {
    // The pieces of a region that was cut share one music clip.
    final spans = <String, (int, int)>{};
    for (final m in musicRegions) {
      final id = m.region.musicClipId;
      if (id == null) continue;
      final s = spans[id];
      spans[id] = (
        s == null || m.startFl < s.$1 ? m.startFl : s.$1,
        s == null || m.endFl > s.$2 ? m.endFl : s.$2,
      );
    }
    final out = <String, RegionMusic>{};
    for (final MapEntry(key: id, value: (start, end)) in spans.entries) {
      final c = clipById(id);
      if (c == null) continue;
      final short =
          !c.loop &&
          end - c.endFl > frameFl &&
          c.srcOutFl >= c.srcDurationFl - frameFl;
      out[id] = RegionMusic(
        c,
        startFl: start,
        endFl: end,
        short: short,
        drift:
            (c.startFl - start).abs() > frameFl ||
            (!short && (c.endFl - end).abs() > frameFl),
      );
    }
    return out;
  }
}
