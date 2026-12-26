// Where the volume line and its points are on a music clip, and the samples
// of the line kept between two paints (VolumeKeyframeLine).

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset;

import '../../../core/engine/engine_api.dart';
import '../../editor/domain/timeline_geometry.dart';
import '../../editor/domain/timeline_model.dart';
import 'volume_points.dart';

/// Gain at the top of the line: 1, unless a point is louder.
double volumeTop(TimelineClip c) =>
    c.volumeKf?.points.any((p) => p.gain > 1.0001) ?? false ? maxVolumeGain : 1;

/// y range of the volume line of [clip] in the canvas: under its name, clear
/// of the fade handles.
(double, double)? volumeBand(
  TrackLane lane,
  TimelineClip clip,
  TrackMetrics metrics,
  double scrollY,
) {
  if (!clip.isMusic) return null;
  final wave = waveBand(lane, clip, metrics, scrollY);
  if (wave == null) return null;
  final band = (wave.$1 + 14, wave.$2 - 5);
  return band.$2 - band.$1 < 8 ? null : band;
}

double volumeY((double, double) band, double gain, double top) =>
    band.$2 - (band.$2 - band.$1) * (gain / top).clamp(0.0, 1.0);

typedef VolumePointHit = ({TimelineClip clip, VolumePoint point});

/// Point nearest to [at] within [slop], among the clips [on] allows.
VolumePointHit? hitTestVolumePoint({
  required TrackLayout layout,
  required TrackMetrics metrics,
  required TimelineViewport viewport,
  required Offset at,
  required double slop,
  required bool Function(TimelineClip c) on,
}) {
  final lane = layout.laneAt(at.dy + viewport.scrollY);
  if (lane == null) return null;
  VolumePointHit? best;
  var nearest = slop;
  for (final c in lane.track.clips) {
    final kf = c.volumeKf;
    if (kf == null || !on(c)) continue;
    if (viewport.xOf(c.startFl) > at.dx + slop ||
        viewport.xOf(c.endFl) < at.dx - slop) {
      continue;
    }
    final band = volumeBand(lane, c, metrics, viewport.scrollY);
    if (band == null) continue;
    final top = volumeTop(c);
    for (final p in kf.inside) {
      final d =
          (at -
                  Offset(
                    viewport.xOf(c.lineOfPoint(p)),
                    volumeY(band, p.gain, top),
                  ))
              .distance;
      if (d > nearest) continue;
      nearest = d;
      best = (clip: c, point: p);
    }
  }
  return best;
}

/// Samples of one clip: [gains] every [stepFl] from [fromFl] on.
class VolumeCurve {
  const VolumeCurve(this.fromFl, this.stepFl, this.gains);

  final int fromFl;
  final int stepFl;
  final Float32List gains;

  int get endFl => fromFl + stepFl * (gains.length - 1);

  double at(int fl) =>
      gains[((fl - fromFl) / stepFl).round().clamp(0, gains.length - 1)];
}

/// Asks the engine only when a clip changed, or for a part or a zoom not seen
/// before: every edit gives new clips, so an old curve is never drawn.
class VolumeCurves {
  VolumeCurves(this._sample);

  final Float32List Function(String clipId, int t0, int t1, int count) _sample;
  final Map<String, (TimelineClip, VolumeCurve)> _cache = {};

  /// Gain of [clip] at one time, off the kept curve.
  double? gainAt(TimelineClip clip, int fl) {
    try {
      return _sample(clip.id, fl, fl + 1, 2).first;
    } on EngineException {
      return null;
    }
  }

  /// The curve of [clip] over at least [fromFl]..[toFl], as far as it goes.
  VolumeCurve? of(TimelineClip clip, int fromFl, int toFl, int stepFl) {
    final from = math.max(fromFl, clip.startFl);
    final to = math.min(toFl, clip.endFl);
    if (to <= from || stepFl <= 0) return null;
    final had = _cache[clip.id];
    if (had != null &&
        identical(had.$1, clip) &&
        had.$2.stepFl == stepFl &&
        had.$2.fromFl <= from &&
        (had.$2.endFl >= to)) {
      return had.$2;
    }
    // Some more on both sides, for scrolling.
    final margin = to - from;
    final first =
        clip.startFl +
        math.max(0, from - margin - clip.startFl) ~/ stepFl * stepFl;
    final last = math.min(to + margin, clip.endFl);
    final count = (last - first + stepFl - 1) ~/ stepFl + 1;
    try {
      final curve = VolumeCurve(
        first,
        stepFl,
        _sample(clip.id, first, first + stepFl * (count - 1), count),
      );
      if (_cache.length > 64) _cache.clear();
      _cache[clip.id] = (clip, curve);
      return curve;
    } on EngineException {
      return null; // The clip is just being deleted.
    }
  }
}
