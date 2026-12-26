import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/media_ranges.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/editor/domain/trim_limits.dart';
import 'package:flutter_test/flutter_test.dart';

int fl(num s) => Flicks.fromSeconds(s);

TimelineClip clip({
  num from = 20,
  num to = 25,
  num start = 0,
  num length = 60,
  String kind = 'video',
  (int, int) speed = (1, 1),
  bool loop = false,
  SourceRange? there,
}) => TimelineClip(
  id: 'c',
  trackId: 't',
  kind: kind,
  mediaId: 'm',
  startFl: fl(start),
  srcInFl: fl(from),
  srcOutFl: fl(to),
  srcDurationFl: fl(length),
  name: 'c',
  fingerprint: 'f',
  speedNum: speed.$1,
  speedDen: speed.$2,
  loop: loop,
  available: there,
);

void main() {
  test('whole media: up to both ends of the source', () {
    final l = trimLimitsOf(clip(), ripples: true);
    expect(l.start, (-fl(20), fl(4.9)));
    expect(l.end, (-fl(4.9), fl(35)));
    expect(l.startPartial || l.endPartial, isFalse);
  });

  test('partial media: only what came with the package', () {
    final l = trimLimitsOf(clip(there: (fl(18), fl(27))), ripples: true);
    expect(l.start, (-fl(2), fl(4.9)));
    expect(l.end, (-fl(4.9), fl(2)));
    expect(l.startPartial && l.endPartial, isTrue);
    expect(l.clampEnd(fl(30)), fl(2));
    expect(l.clampStart(-fl(30)), -fl(2));
    // Making it shorter is as free as ever.
    expect(l.clampEnd(-fl(3)), -fl(3));
  });

  test('a range that ends where the source does is no package limit', () {
    final l = trimLimitsOf(
      clip(from: 1, to: 59, there: (0, fl(60))),
      ripples: true,
    );
    expect(l.startPartial || l.endPartial, isFalse);
    expect(l.start.$1, -fl(1));
    expect(l.end.$2, fl(1));
  });

  test('nothing left on either side', () {
    final l = trimLimitsOf(clip(there: (fl(20), fl(25))));
    expect(l.start.$1, 0);
    expect(l.end.$2, 0);
  });

  test('any speed: as far as it goes, never past the range', () {
    for (final speed in [
      (2, 1),
      (1, 2),
      (1, 4),
      (3, 7),
      (7, 3),
      (1237, 1000),
      (333, 1000),
      (100, 1),
      (1, 10),
    ]) {
      final c = clip(speed: speed, there: (fl(18) + 1, fl(27) - 5));
      final l = trimLimitsOf(c, ripples: true);
      final right = fl(2) - 5, left = fl(2) - 1;
      expect(c.toSource(l.end.$2), lessThanOrEqualTo(right), reason: '$speed');
      expect(c.toSource(-l.start.$1), lessThanOrEqualTo(left));
      // No visible part of a frame is given away.
      expect(right - c.toSource(l.end.$2), lessThanOrEqualTo(200));
      expect(left - c.toSource(-l.start.$1), lessThanOrEqualTo(200));
    }
    final twice = trimLimitsOf(clip(speed: (2, 1), there: (fl(18), fl(27))));
    expect(twice.end.$2, fl(1));
  });

  test('whole frames, so the engine has nothing to correct', () {
    final frame = Flicks.perSecond ~/ 30;
    final c = clip(speed: (7, 3), there: (fl(18), fl(27)));
    final l = trimLimitsOf(c, ripples: true, frameFl: frame);
    expect(l.end.$2 % frame, 0);
    expect(l.start.$1 % frame, 0);
    expect(c.toSource(l.end.$2), lessThanOrEqualTo(fl(2)));
    expect(c.toSource(l.end.$2 + frame), greaterThan(fl(2)));
  });

  test('other tracks: also stopped by neighbours and the beginning', () {
    TrimLimits at(num start, {num before = 0, num? after}) => trimLimitsOf(
      clip(start: start, there: (fl(18), fl(27))),
      previousEndFl: fl(before),
      nextStartFl: after == null ? null : fl(after),
    );
    // Room for one second only: not the package's doing.
    expect(at(1).start.$1, -fl(1));
    expect(at(1).startPartial, isFalse);
    expect(at(10, before: 9.5).start.$1, -fl(0.5));
    expect(at(10, after: 15.5).end.$2, fl(0.5));
    expect(at(10, after: 15.5).endPartial, isFalse);
    // The same distance: the package is named.
    expect(at(2).startPartial, isTrue);
    expect(at(10, after: 17).endPartial, isTrue);
  });

  test('pictures, text and songs that repeat', () {
    expect(
      trimLimitsOf(clip(kind: 'image', length: 0)).end.$2,
      greaterThan(fl(1e6)),
    );
    final text = trimLimitsOf(
      clip(kind: 'text', start: 5, from: 0, to: 3, length: 0),
      previousEndFl: fl(4),
      nextStartFl: fl(10),
    );
    expect(text.start.$1, -fl(1));
    expect(text.end.$2, fl(2));

    final song = trimLimitsOf(clip(kind: 'audio', loop: true));
    expect(song.end.$2, greaterThan(fl(1e6)));
    // Without the end of the song it cannot start over.
    final part = trimLimitsOf(
      clip(kind: 'audio', from: 0, to: 5, loop: true, there: (0, fl(7))),
    );
    expect(part.end.$2, fl(2));
    expect(part.endPartial, isTrue);
    final whole = trimLimitsOf(
      clip(kind: 'audio', from: 0, to: 70, loop: true, there: (0, fl(70))),
    );
    expect(whole.end.$2, greaterThan(fl(1e6)));
    expect(whole.endPartial, isFalse);
  });

  test('ranges of a media entry', () {
    List<SourceRange>? of(Object? partial) =>
        partialRangesOf({'partial': ?partial});
    expect(of(null), isNull);
    expect(of(true), isNull);
    expect(of({'ranges': <Object?>[]}), isNull);
    expect(
      of({
        'ranges': [
          [50, 60],
          [5, 5],
          ['x', 1],
          [10, 20],
        ],
      }),
      [(10, 20), (50, 60)],
    );
    const ranges = [(10, 20), (50, 60)];
    expect(rangeHolding(ranges, 12, 18), (10, 20));
    expect(rangeHolding(ranges, 50, 60), (50, 60));
    // Rounding of a flick must not cut the clip.
    expect(rangeHolding(ranges, 9, 20), (9, 20));
    expect(rangeHolding(ranges, 30, 40), isNull);
  });

  test('clips learn their range from the project', () {
    JsonMap doc(Object? partial) => {
      'media': [
        {
          'id': 'm',
          'kind': 'video',
          'locator': {'absolute': '/store/Live 1.mp4.acpart'},
          'probe': {'durationFl': 100},
          'partial': ?partial,
        },
      ],
      'tracks': [
        {
          'id': 't_main',
          'type': 'main',
          'items': [
            {
              'id': 'c',
              'type': 'video',
              'mediaId': 'm',
              'startFl': 0,
              'srcInFl': 52,
              'srcOutFl': 58,
            },
          ],
        },
      ],
    };
    final partial = {
      'ranges': [
        [10, 20],
        [50, 60],
      ],
      'originalBytes': 9,
    };
    final c = TimelineModel.fromProjectJson(doc(partial)).clipById('c')!;
    expect(c.available, (50, 60));
    expect(c.isPartial, isTrue);
    expect(c.name, 'Live 1.mp4');
    // An older engine, or media that are all there.
    final whole = TimelineModel.fromProjectJson(doc(null)).clipById('c')!;
    expect(whole.isPartial, isFalse);
  });
}
