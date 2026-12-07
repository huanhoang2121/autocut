import 'dart:ui';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/features/editor/domain/timeline_geometry.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// Project JSON with [n] 2-second clips on main and one audio track.
Map<String, Object?> projectJson(int n, {int audioClips = 0}) => {
  'settings': {
    'aspect': '9:16',
    'fps': {'num': 30, 'den': 1},
  },
  'media': [
    {
      'id': 'm_v',
      'fingerprint': 'fp-v',
      'locator': {'absolute': 'D:/v.mp4'},
      'probe': {'durationFl': Flicks.fromSeconds(600)},
    },
  ],
  'tracks': [
    {
      'id': 't_a',
      'type': 'audio',
      'items': [
        for (var i = 0; i < audioClips; i++)
          {
            'id': 'a_$i',
            'type': 'audio',
            'mediaId': 'm_v',
            'startFl': Flicks.fromSeconds(5.0 * i),
            'srcInFl': 0,
            'srcOutFl': Flicks.fromSeconds(4),
          },
      ],
    },
    {
      'id': 't_main',
      'type': 'main',
      'items': [
        for (var i = 0; i < n; i++)
          {
            'id': 'c_$i',
            'type': 'video',
            'mediaId': 'm_v',
            'startFl': Flicks.fromSeconds(2.0 * i),
            'srcInFl': Flicks.fromSeconds(2.0 * i),
            'srcOutFl': Flicks.fromSeconds(2.0 * i + 2),
          },
      ],
    },
  ],
};

void main() {
  test('model orders tracks main above audio and computes duration', () {
    final m = TimelineModel.fromProjectJson(projectJson(5, audioClips: 2));
    expect(m.tracks.map((t) => t.kind), [TrackKind.main, TrackKind.audio]);
    expect(m.durationFl, Flicks.fromSeconds(10));
    expect(m.clipCount, 7);
    expect(m.tracks.first.clips.first.name, 'v.mp4');
    expect(m.tracks.first.clipAt(Flicks.fromSeconds(3))!.id, 'c_1');
    expect(m.edgePoints(), contains(Flicks.fromSeconds(4)));
  });

  test('zoomAt keeps the time under the anchor fixed and clamps', () {
    const vp = TimelineViewport(pxPerSecond: 50, scrollSeconds: 10);
    const limits = ZoomLimits(5, 480);
    final anchorTime = vp.secondsAt(200);
    final z = vp.zoomAt(2, 200, limits);
    expect(z.pxPerSecond, 100);
    expect(z.secondsAt(200), closeTo(anchorTime, 1e-9));
    expect(vp.zoomAt(1000, 0, limits).pxPerSecond, 480); // 16 px/frame @30
    expect(vp.zoomAt(0.001, 0, limits).pxPerSecond, 5);
    expect(vp.scrollByPx(-10000).scrollSeconds, 0);
  });

  test('zoom limits: 16 px/frame desktop, 24 mobile, min fits project', () {
    final d = ZoomLimits.forProject(
      durationFl: Flicks.fromSeconds(4 * 3600),
      viewWidth: 1000,
      fps: const FrameRate.fps(30),
      mobile: false,
    );
    expect(d.maxPx, 480);
    expect(d.minPx * 4 * 3600 * 1.05, closeTo(1000, 1));
    final m = ZoomLimits.forProject(
      durationFl: 0,
      viewWidth: 390,
      fps: const FrameRate.fps(30),
      mobile: true,
    );
    expect(m.maxPx, 720);
  });

  test('snapTime picks nearest point within threshold', () {
    final pts = [0, Flicks.fromSeconds(2), Flicks.fromSeconds(4)];
    // 8 px at 100 px/s = 0.08 s.
    expect(
      snapTime(
        fl: Flicks.fromSeconds(2.05),
        points: pts,
        thresholdPx: 8,
        pxPerSecond: 100,
      ),
      Flicks.fromSeconds(2),
    );
    expect(
      snapTime(
        fl: Flicks.fromSeconds(2.2),
        points: pts,
        thresholdPx: 8,
        pxPerSecond: 100,
      ),
      isNull,
    );
  });

  test('hit testing: body, edges and marquee', () {
    final m = TimelineModel.fromProjectJson(projectJson(10));
    final layout = TrackLayout(m, TrackMetrics.medium);
    const vp = TimelineViewport(pxPerSecond: 100); // clip = 200 px
    ClipHit? hit(double x, double y) => hitTestClip(
      layout: layout,
      viewport: vp,
      point: Offset(x, y),
      edgeSlop: 8,
    );
    expect(hit(100, 50)!.clip.id, 'c_0');
    expect(hit(100, 50)!.zone, ClipZone.body);
    expect(hit(3, 50)!.zone, ClipZone.startEdge);
    // At a boundary the next clip's start edge wins.
    expect(hit(201, 50)!.clip.id, 'c_1');
    expect(hit(201, 50)!.zone, ClipZone.startEdge);
    expect(hit(195, 50)!.zone, ClipZone.endEdge);
    expect(hit(100, 500), isNull); // below all tracks
    final sel = clipsInRect(
      layout: layout,
      viewport: vp,
      rect: const Rect.fromLTRB(150, 10, 650, 40),
    );
    expect(sel, {'c_0', 'c_1', 'c_2', 'c_3'});
  });

  test('ruler step keeps labels >= 64 px apart; timecode format', () {
    const fps = FrameRate.fps(30);
    expect(rulerStepSeconds(50, fps), 2);
    expect(rulerStepSeconds(480, fps) * 480, greaterThanOrEqualTo(64));
    expect(rulerStepSeconds(480, fps), lessThan(1)); // frame labels
    expect(formatTimecode(47.4, fps), '00:47:12');
    expect(formatTimecode(3725, fps, withFrames: false), '1:02:05');
  });
}
