// Media that came with a "used parts only" package (F-073 7b,
// m3-package-used-ranges.md 3): only some ranges of the source are there.

import 'dart:math' as math;

import 'package:path/path.dart' as p;

/// Reason code of a command that was held back, or refused, because part of
/// the source is not on this machine.
const partialMediaRange = 'partial_media_range';

/// Longer than any source: pictures, text and looping songs do not end.
const endlessFl = 1 << 52;

/// Source time that is there: start and end, in flicks of the original.
typedef SourceRange = (int, int);

/// `partial.ranges` of a `media[]` entry; null = the whole file is there.
List<SourceRange>? partialRangesOf(Map<Object?, Object?> media) {
  final partial = media['partial'];
  if (partial is! Map) return null;
  final ranges = <SourceRange>[
    for (final r in (partial['ranges'] as List?) ?? const [])
      if (r is List && r.length == 2)
        if ((r[0], r[1]) case (final int a, final int b) when b > a) (a, b),
  ]..sort((x, y) => x.$1.compareTo(y.$1));
  return ranges.isEmpty ? null : ranges;
}

/// The range a clip using [srcInFl]..[srcOutFl] may move in: the one that
/// holds it, else the one it shares most with. Never smaller than the clip,
/// so nothing is cut that is already there. Null = it touches none.
SourceRange? rangeHolding(List<SourceRange> ranges, int srcInFl, int srcOutFl) {
  SourceRange? best;
  var most = 0;
  for (final r in ranges) {
    final int shared = math.min(r.$2, srcOutFl) - math.max(r.$1, srcInFl);
    if (shared > most) {
      most = shared;
      best = r;
    }
  }
  if (best == null) return null;
  return (math.min(best.$1, srcInFl), math.max(best.$2, srcOutFl));
}

/// Name of a media file as shown: partial media keep the name of the original
/// with one more extension.
String mediaFileName(String path) {
  final name = p.basename(path);
  return p.extension(name).toLowerCase() == '.acpart'
      ? p.basenameWithoutExtension(name)
      : name;
}
