// Paint benchmark: 200 clips (+ 50 audio) must paint well under 33 ms per
// frame (>= 30 fps, F-005 / NFR-12). Runs in the test VM (JIT, software
// canvas recording), so it is a regression guard, not a device measurement.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:autocut/core/design_system/tokens.dart';
import 'package:autocut/core/design_system/typography.dart';
import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/features/editor/application/media_visuals.dart';
import 'package:autocut/features/editor/domain/timeline_geometry.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/editor/presentation/timeline/timeline_painter.dart';
import 'package:autocut/features/music_volume/domain/volume_geometry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'timeline_geometry_test.dart' show projectJson;

void main() {
  test('200-clip timeline paints at >= 30 fps while scrolling/zooming', () {
    final model = TimelineModel.fromProjectJson(
      projectJson(200, audioClips: 50),
    );
    expect(model.clipCount, 250);
    final layout = TrackLayout(model, TrackMetrics.medium);
    final palette = TimelinePalette(AcColors.dark, Brightness.dark);
    final visuals = FakeVisuals();
    const size = Size(1200, 300);
    final style = AcTypography.desktop.caption;

    double paintFrame(TimelineViewport vp, Set<String> sel) {
      final sw = Stopwatch()..start();
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      TimelineTracksPainter(
        model: model,
        layout: layout,
        viewport: vp,
        selection: sel,
        playheadFl: 0,
        palette: palette,
        metrics: TrackMetrics.medium,
        visuals: visuals,
        labelStyle: style,
      ).paint(canvas, size);
      rec.endRecording().dispose();
      return sw.elapsedMicroseconds / 1000;
    }

    // Warm up (label cache, JIT).
    for (var i = 0; i < 20; i++) {
      paintFrame(TimelineViewport(pxPerSecond: 50, scrollSeconds: i * 2.0), {});
    }
    final times = <double>[];
    final sel = {for (var i = 0; i < 200; i += 3) 'c_$i'};
    // Scroll through the project at 3 zoom levels, incl. fit-all (min zoom).
    for (final pps in [3.0, 50.0, 480.0]) {
      for (var f = 0; f < 60; f++) {
        // Best of 3 per frame: the full suite runs test files in parallel,
        // so single samples are dominated by CPU contention, not paint cost.
        final vp = TimelineViewport(pxPerSecond: pps, scrollSeconds: f * 6.0);
        times.add(
          [for (var r = 0; r < 3; r++) paintFrame(vp, sel)].reduce(math.min),
        );
      }
    }
    times.sort();
    final avg = times.reduce((a, b) => a + b) / times.length;
    final p95 = times[(times.length * 0.95).floor()];
    // ignore: avoid_print
    print(
      'timeline paint 250 clips: avg ${avg.toStringAsFixed(2)} ms, '
      'p95 ${p95.toStringAsFixed(2)} ms, max ${times.last.toStringAsFixed(2)} ms',
    );
    expect(avg, lessThan(16));
    expect(p95, lessThan(33));
  });

  test('volume lines with many points: sampled once, painted fast', () {
    final json = projectJson(200, audioClips: 50);
    for (final c
        in ((json['tracks']! as List).first as Map)['items']! as List) {
      final start = (c as Map)['startFl']! as int;
      c['role'] = 'music';
      c['audio'] = {
        'volumeKeyframes': {
          'enabled': true,
          'points': [
            for (var i = 0; i < 40; i++)
              {
                'id': 'k$i',
                'srcFl': Flicks.fromSeconds(i / 10),
                'gain': i.isEven ? 0.2 : 1.0,
                'origin': 'auto',
                'timelineFl': start + Flicks.fromSeconds(i / 10),
                'inside': true,
              },
          ],
        },
      };
    }
    final model = TimelineModel.fromProjectJson(json);
    expect(model.musicClips.first.volumeKf!.points, hasLength(40));
    var calls = 0;
    final volumes = VolumeCurves((id, a, b, n) {
      calls++;
      return Float32List(n)..fillRange(0, n, 0.5);
    });
    double paint(double scroll) {
      final sw = Stopwatch()..start();
      final rec = ui.PictureRecorder();
      TimelineTracksPainter(
        model: model,
        layout: TrackLayout(model, TrackMetrics.medium, strip: 28),
        viewport: TimelineViewport(pxPerSecond: 50, scrollSeconds: scroll),
        selection: {for (final c in model.musicClips) c.id},
        playheadFl: 0,
        palette: TimelinePalette(AcColors.dark, Brightness.dark),
        metrics: TrackMetrics.medium,
        visuals: FakeVisuals(),
        labelStyle: AcTypography.desktop.caption,
        volumes: volumes,
        volumeLabel: (_) => '',
      ).paint(Canvas(rec), const Size(1200, 300));
      rec.endRecording().dispose();
      return sw.elapsedMicroseconds / 1000;
    }

    for (var i = 0; i < 20; i++) {
      paint(i * 2.0);
    }
    calls = 0;
    final times = [
      for (var f = 0; f < 60; f++)
        [for (var r = 0; r < 3; r++) paint(10 + f / 20)].reduce(math.min),
    ];
    final avg = times.reduce((a, b) => a + b) / times.length;
    // ignore: avoid_print
    print('timeline paint with volume lines: avg ${avg.toStringAsFixed(2)} ms');
    expect(avg, lessThan(16));
    // Scrolling back and forth asks the engine for next to nothing.
    expect(calls, lessThan(5));
  });

  test('hatching of a long rest of partial media: only what is seen', () {
    final model = TimelineModel.fromProjectJson(projectJson(1));
    final clip = model.trackById('t_main')!.clips.single;
    int paths(int restSeconds) {
      final canvas = TestRecordingCanvas();
      TimelineTracksPainter(
        model: model,
        layout: TrackLayout(model, TrackMetrics.medium),
        viewport: const TimelineViewport(pxPerSecond: 480, scrollSeconds: 0),
        selection: const {},
        playheadFl: 0,
        palette: TimelinePalette(AcColors.dark, Brightness.dark),
        metrics: TrackMetrics.medium,
        visuals: FakeVisuals(),
        labelStyle: AcTypography.desktop.caption,
        preview: TimelinePreview(
          placements: {
            clip.id: ClipPlacement(
              trackId: clip.trackId,
              startFl: 0,
              durationFl: Flicks.perSecond ~/ 2,
              srcInFl: clip.srcInFl,
            ),
          },
          trim: TrimPreview(
            clipId: clip.id,
            atStart: false,
            fromFl: -Flicks.perSecond * restSeconds,
            toFl: Flicks.perSecond * restSeconds,
            edgeWasFl: Flicks.perSecond,
          ),
        ),
      ).paint(canvas, const Size(1200, 300));
      return canvas.invocations
          .where((i) => i.invocation.memberName == #drawPath)
          .length;
    }

    expect(paths(10), greaterThan(0));
    // Four hours cost as much as ten seconds.
    expect(paths(4 * 3600), paths(10));
    expect(paths(4 * 3600), lessThan(12));
  });
}
