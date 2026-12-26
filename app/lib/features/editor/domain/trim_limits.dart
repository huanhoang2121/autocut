// How far the edges of a clip can be dragged (F-005), also when only parts of
// its media came with the package (F-073 7b). Times are timeline flicks.

import 'dart:math' as math;

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/media_ranges.dart';
import 'timeline_model.dart';

/// Shortest clip.
const int minClipFl = Flicks.perSecond ~/ 10;

class TrimLimits {
  const TrimLimits({
    required this.start,
    required this.end,
    this.startPartial = false,
    this.endPartial = false,
  });

  /// Earliest and latest move of the start edge (negative = longer clip).
  final (int, int) start;

  /// The same for the end edge (positive = longer clip).
  final (int, int) end;

  /// The clip stops there only because the rest of the source is not on this
  /// machine.
  final bool startPartial;
  final bool endPartial;

  int clampStart(int delta) => delta.clamp(start.$1, start.$2);
  int clampEnd(int delta) => delta.clamp(end.$1, end.$2);
}

/// Timeline time a clip can grow by with [srcRoom] more of the source, in
/// whole frames like the engine cuts: never more than that, at any speed.
int _growth(TimelineClip c, int srcRoom, int frameFl) {
  var d = c.toLine(math.max(0, srcRoom));
  d -= d % frameFl;
  while (d > 0 && c.toSource(d) > srcRoom) {
    d -= frameFl;
  }
  return math.max(0, d);
}

/// [previousEndFl] and [nextStartFl] are the neighbours on a track where clips
/// stay where they are; null = none. [ripples] =
/// the main track, where the rest moves along.
TrimLimits trimLimitsOf(
  TimelineClip c, {
  int frameFl = 1,
  bool ripples = false,
  int previousEndFl = 0,
  int? nextStartFl,
}) {
  final shrink = math.max(0, c.durationFl - minClipFl);
  // Room on the track itself.
  final before = ripples ? endlessFl : math.max(0, c.startFl - previousEndFl);
  final after = ripples || nextStartFl == null
      ? endlessFl
      : math.max(0, nextStartFl - c.endFl);
  // Text has no source: only the neighbours stop it.
  if (c.isText) {
    return TrimLimits(start: (-before, shrink), end: (-shrink, after));
  }
  // A song that repeats never ends (F-018 10).
  final srcEnd = c.kind == 'image' || c.srcDurationFl == 0 || c.loop
      ? endlessFl
      : c.srcDurationFl;
  final there = c.available;
  final from = there == null ? 0 : math.max(0, there.$1);
  // To repeat, a song needs all of it.
  final whole =
      there == null || (c.loop && from == 0 && there.$2 >= c.srcDurationFl);
  final to = whole ? srcEnd : math.min(srcEnd, there.$2);
  final left = _growth(c, c.srcInFl - from, frameFl);
  final right = to == endlessFl
      ? endlessFl
      : _growth(c, to - c.srcOutFl, frameFl);
  return TrimLimits(
    start: (-math.min(left, before), shrink),
    end: (-shrink, math.min(right, after)),
    startPartial: from > 0 && left <= before,
    endPartial: to < srcEnd && right <= after,
  );
}
