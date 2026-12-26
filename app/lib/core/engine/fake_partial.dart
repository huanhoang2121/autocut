// Partial media of the fake engine (F-073 7b, m3-package-used-ranges.md):
// what a "used parts only" package keeps, and commands held to what is there.

import 'dart:math';

import 'engine_api.dart';
import 'fake_clip_props.dart';
import 'media_ranges.dart';

const _pad = 2 * Flicks.perSecond;

Iterable<(JsonMap, JsonMap)> _clips(JsonMap doc) sync* {
  for (final t in (doc['tracks'] as List).cast<JsonMap>()) {
    for (final c in (t['items'] as List).cast<JsonMap>()) {
      yield (t, c);
    }
  }
}

int _length(Map<Object?, Object?> media) =>
    (media['probe'] as Map?)?['durationFl'] as int? ?? 0;

int _sum(Iterable<SourceRange> ranges) =>
    ranges.fold(0, (n, r) => n + r.$2 - r.$1);

/// Part of the original file that is on this machine.
double fakeKeptPart(Map<Object?, Object?> media) {
  final ranges = partialRangesOf(media);
  return ranges == null ? 1 : _sum(ranges) / _length(media);
}

bool fakeHasPartial(JsonMap doc) =>
    (doc['media'] as List).any((m) => (m as Map)['partial'] != null);

/// Keeps in [doc] only the media in use, and of them only the used parts.
/// Files named in [noIndex] stay whole. Returns the files kept whole.
List<JsonMap> fakeKeepUsed(
  JsonMap doc,
  int bytesPerMedia,
  bool Function(Map<Object?, Object?> media) noIndex,
) {
  final used = <Object?, List<SourceRange>>{};
  void whole(Object? id) => used.putIfAbsent(id, () => []).add((0, endlessFl));
  void background(Object? b) {
    if (b is Map && b['type'] == 'image') whole(b['mediaId']);
  }

  background((doc['settings'] as Map)['background']);
  for (final (_, c) in _clips(doc)) {
    background(c['background']);
    if (c['mediaId'] == null) continue;
    used.putIfAbsent(c['mediaId'], () => []).add((
      c['srcInFl'] as int,
      c['srcOutFl'] as int,
    ));
  }
  final media = (doc['media'] as List)
    ..removeWhere((m) => !used.containsKey((m as Map)['id']));
  final kept = <JsonMap>[];
  for (final m in media.cast<JsonMap>()) {
    if (m['kind'] == 'image') continue;
    void keepWhole(WholeMediaReason reason) => kept.add({
      'mediaId': m['id'],
      'name': '${m['id']}',
      'reason': reason.wire,
    });
    if (noIndex(m)) {
      keepWhole(WholeMediaReason.noIndex);
      continue;
    }
    final length = _length(m);
    final there = partialRangesOf(m) ?? [(0, length)];
    final wanted = <SourceRange>[
      for (final (a, b) in used[m['id']]!)
        for (final (from, to) in there)
          if ((max(from, a - _pad), min(to, b + _pad)) case (final x, final y)
              when y > x)
            (x, y),
    ]..sort((x, y) => x.$1.compareTo(y.$1));
    final ranges = <SourceRange>[];
    for (final r in wanted) {
      if (ranges.isNotEmpty && r.$1 <= ranges.last.$2) {
        ranges.last = (ranges.last.$1, max(ranges.last.$2, r.$2));
      } else {
        ranges.add(r);
      }
    }
    if (m['partial'] == null && _sum(ranges) >= length * 0.9) {
      keepWhole(WholeMediaReason.mostlyUsed);
      continue;
    }
    m['partial'] = {
      'ranges': [
        for (final (a, b) in ranges) [a, b],
      ],
      'originalBytes': bytesPerMedia,
    };
  }
  return kept;
}

/// Holds clips of partial media inside the ranges that are there, after a
/// command changed [doc] from [before]. [explicit] = the command said which
/// part of the source it wants. Returns true when something was held back.
bool fakeHoldToRanges(
  JsonMap before,
  JsonMap doc, {
  required bool Function() explicit,
  required void Function(JsonMap track) ripple,
}) {
  final ranges = {
    for (final m in (doc['media'] as List).cast<Map>())
      m['id']: ?partialRangesOf(m),
  };
  if (ranges.isEmpty) return false;
  final old = {for (final (_, c) in _clips(before)) c['id']: c};
  var held = false;
  for (final (track, c) in _clips(doc).toList()) {
    final there = ranges[c['mediaId']];
    if (there == null) continue;
    final was = old[c['id']];
    final from = c['srcInFl'] as int, to = c['srcOutFl'] as int;
    if (was != null && was['srcInFl'] == from && was['srcOutFl'] == to) {
      continue;
    }
    final basis = was ?? c;
    var room = rangeHolding(
      there,
      basis['srcInFl'] as int,
      basis['srcOutFl'] as int,
    );
    if (was == null) {
      // A new clip never crosses a gap.
      if (explicit()) {
        room = there
            .where((r) => min(r.$2, to) > max(r.$1, from))
            .fold<SourceRange?>(null, (a, r) {
              int shared(SourceRange x) => min(x.$2, to) - max(x.$1, from);
              return a == null || shared(r) > shared(a) ? r : a;
            });
      } else {
        // The first part that is there.
        final (a, b) = there.first;
        c
          ..['srcInFl'] = a
          ..['srcOutFl'] = min(b, a + to - from);
        ripple(track);
        continue;
      }
    }
    if (room == null) {
      throw const EngineException(AcError.mediaOffline, partialMediaRange);
    }
    final a = max(from, room.$1), b = min(to, room.$2);
    if (a == from && b == to) continue;
    held = true;
    c
      ..['srcInFl'] = a
      ..['srcOutFl'] = b;
    if (was != null && was['startFl'] != c['startFl']) {
      c['startFl'] =
          (was['startFl'] as int) + fakeToLine(c, a - (was['srcInFl'] as int));
    }
    ripple(track);
  }
  return held;
}

/// `media.relink`: the original file gives back everything. Returns the clips
/// that were cut because the new file is shorter.
List<Object?> fakeRelink(
  JsonMap doc,
  JsonMap media,
  JsonMap a,
  void Function(JsonMap track) ripple,
) {
  final probe = (a['probe']! as Map).cast<String, Object?>();
  final length = probe['durationFl'] as int? ?? 0;
  final timed = media['kind'] != 'image';
  if (timed &&
      (length - _length(media)).abs() > Flicks.perSecond ~/ 10 &&
      a['force'] != true) {
    throw const EngineException(AcError.invalidArgument, 'duration_mismatch');
  }
  media
    ..remove('partial')
    ..['locator'] = {
      'relative': null,
      'absolute': a['locator'],
      'platformRef': null,
    }
    ..['fingerprint'] = probe['fingerprint'] ?? media['fingerprint']
    ..['probe'] = probe
    ..['status'] = 'online';
  final cut = <Object?>[];
  if (!timed) return cut;
  for (final (track, c) in _clips(doc).toList()) {
    if (c['mediaId'] != media['id'] ||
        c['loop'] == true ||
        (c['srcOutFl'] as int) <= length) {
      continue;
    }
    c
      ..['srcOutFl'] = length
      ..['srcInFl'] = min(
        c['srcInFl'] as int,
        max(0, length - Flicks.perSecond ~/ 10),
      )
      ..['needsReview'] = true;
    ripple(track);
    cut.add(c['id']);
  }
  return cut;
}
