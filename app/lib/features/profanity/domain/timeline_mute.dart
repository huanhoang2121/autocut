import '../../editor/domain/timeline_model.dart';
import 'mute_region.dart';

/// A region with its place on the timeline.
class TimelineMute {
  const TimelineMute(this.clip, this.region, this.startFl, this.endFl);
  final TimelineClip clip;
  final MuteRegion region;
  final int startFl;
  final int endFl;

  int get durationFl => endFl - startFl;
}

extension RegionTimeline on TimelineModel {
  /// Regions in use, of swear words and of music, by time.
  List<TimelineMute> get allRegions => [
    for (final t in tracks)
      for (final c in t.clips)
        for (final m in c.mutes)
          if (m.srcEndFl > c.srcInFl && m.srcStartFl < c.srcOutFl)
            TimelineMute(
              c,
              m,
              c.lineAt(m.srcStartFl).clamp(c.startFl, c.endFl),
              c.lineAt(m.srcEndFl).clamp(c.startFl, c.endFl),
            ),
  ]..sort((a, b) => a.startFl.compareTo(b.startFl));
}
