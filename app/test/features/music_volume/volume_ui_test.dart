// Automatic music volume in the editor (F-071), with the fake engine.

import 'dart:async';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/features/editor/domain/timeline_geometry.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/editor/presentation/timeline/timeline_view.dart';
import 'package:autocut/features/music_volume/application/auto_volume.dart';
import 'package:autocut/features/music_volume/domain/volume_geometry.dart';
import 'package:autocut/features/music_volume/domain/volume_points.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio_harness.dart';

extension on Rig {
  AutoVolumeState get vol => c.read(autoVolumeProvider(folder));
  AutoVolumeController get volumes =>
      c.read(autoVolumeProvider(folder).notifier);
  TimelineViewState get view =>
      tester.state<TimelineViewState>(find.byType(TimelineView));
  TimelineClip get song => audio.first;
  VolumeKeyframes? get kf => song.volumeKf;

  Future<void> edit(JsonMap command) async {
    unawaited(ctrl.execute(command));
    await tester.pumpAndSettle();
  }

  /// A song under the whole video, selected.
  Future<void> music({double volume = 1}) async {
    engine.autoVolume.speech = [(1, 3)];
    engine.registerMedia('/in/a.mp3', {
      'durationFl': sec(300),
      'fingerprint': 'song:a',
      'video': null,
    });
    await edit({
      'cmd': 'media.add',
      'locator': '/in/a.mp3',
      'probe': engine.probeSync('/in/a.mp3'),
    });
    final id = state.media.firstWhere((m) => m.locator == '/in/a.mp3').id;
    await edit({
      'cmd': 'music.add',
      'mediaIds': [id],
      'atFl': 0,
    });
    ctrl.select({song.id});
    if (volume != 1) {
      await edit({
        'cmd': 'clip.set_volume',
        'clipIds': [song.id],
        'volume': volume,
      });
    }
    await tester.pumpAndSettle();
  }

  /// Where a point (or a level at a time) is on the screen.
  Offset place(int fl, double gain, {bool phone = false}) {
    final strip = c.read(sceneStripProvider(folder)) == null
        ? 0.0
        : phone
        ? 30.0
        : 28.0;
    // A window this low has the rows of the phone.
    final layout = TrackLayout(
      state.timeline,
      TrackMetrics.mobile,
      strip: strip,
    );
    final band = volumeBand(
      layout.laneOf(song.trackId)!,
      song,
      TrackMetrics.mobile,
      view.viewport!.scrollY,
    )!;
    return tester.getTopLeft(key('timeline-canvas')) +
        Offset(view.viewport!.xOf(fl), volumeY(band, gain, volumeTop(song)));
  }

  Offset placeOf(VolumePoint p) => place(song.lineOfPoint(p), p.gain);

  /// Until the made-up engine has found the scenes and answered.
  Future<void> work([num seconds = 3]) async {
    await run(seconds);
    await tester.pumpAndSettle();
  }

  Future<void> press1(LogicalKeyboardKey k) async {
    await tester.sendKeyEvent(k);
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('the switch: finds, applies, one undo; off again', (t) async {
    final r = await Rig.open(t);
    await r.music();
    final depth = await r.depth();
    await t.ensureVisible(r.key('avol-voice'));
    await t.tap(r.key('avol-voice'));
    await t.pump(const Duration(milliseconds: 500));
    expect(r.key('avol-progress'), findsOneWidget);
    expect(find.textContaining('Đang tìm đoạn nói'), findsWidgets);
    await r.work();
    expect(r.kf!.mode, VolumeMode.voice);
    expect(await r.depth(), depth + 1);
    expect(r.key('avol-message'), findsOneWidget);
    expect(t.widget<SwitchListTile>(r.key('avol-voice')).value, isTrue);
    // The scenes are above the main track while the clip is selected.
    expect(r.key('scene-strip'), findsOneWidget);
    expect(r.key('scene-strip-header'), findsOneWidget);

    await t.ensureVisible(r.key('avol-voice'));
    await t.tap(r.key('avol-voice'));
    await t.pumpAndSettle();
    expect(r.kf, isNull);
    expect(await r.depth(), depth + 2);
    expect(r.key('scene-strip'), findsNothing);
    await r.close();
  });

  testWidgets('cancel leaves nothing behind', (t) async {
    final r = await Rig.open(t);
    r.engine.autoVolume.duration = const Duration(seconds: 20);
    await r.music();
    final depth = await r.depth();
    await t.ensureVisible(r.key('avol-voice'));
    await t.tap(r.key('avol-voice'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(r.key('avol-cancel'));
    await t.pumpAndSettle();
    expect(r.vol.applying, isFalse);
    expect(r.kf, isNull);
    expect(await r.depth(), depth);
    await r.close();
  });

  testWidgets('volume not 100 %: asked once, reset by default', (t) async {
    final r = await Rig.open(t);
    await r.music(volume: 0.2);
    await t.ensureVisible(r.key('avol-voice'));
    await t.tap(r.key('avol-voice'));
    await t.pumpAndSettle();
    expect(r.key('avol-reset-dialog'), findsOneWidget);
    expect(find.textContaining('20%'), findsWidgets);
    await r.press1(LogicalKeyboardKey.enter);
    await r.work();
    expect(r.song.volume, 1);
    expect(r.kf, isNotNull);

    // Not again.
    await r.tap('avol-open');
    await r.tap('avol-apply');
    await r.work();
    expect(r.key('avol-reset-dialog'), findsNothing);
    await r.close();
  });

  testWidgets('panel: modes, levels, scene by hand, stale, clear', (t) async {
    final r = await Rig.open(t);
    await r.music();
    await r.tap('avol-open');
    expect(r.key('avol-panel'), findsOneWidget);
    expect(r.key('scene-strip'), findsOneWidget);
    await r.tap('avol-apply');
    await r.work();
    expect(r.kf!.mode, VolumeMode.scenes);
    expect(r.key('avol-state'), findsOneWidget);

    // A scene by hand: the points stay, and it says so.
    r.ctrl.setPlayhead(0);
    await t.pumpAndSettle();
    final points = r.kf!.points.length;
    await r.tap('avol-scene');
    await t.tap(r.key('avol-scene-film'));
    await r.work();
    await t.pumpAndSettle();
    expect(r.vol.analysis!.scenes.first.manual, isTrue);
    expect(r.kf!.points, hasLength(points));
    expect(r.key('avol-stale'), findsOneWidget);
    await r.tap('avol-stale-apply');
    await r.work();
    expect(r.key('avol-stale'), findsNothing);
    await r.tap('avol-scene');
    await t.tap(r.key('avol-scene-reset'));
    await r.work();
    await t.pumpAndSettle();
    expect(r.vol.analysis!.scenes.first.manual, isFalse);

    // Click on the strip: the playhead goes there.
    final second = r.vol.analysis!.scenes[1];
    await t.tapAt(
      t.getTopLeft(r.key('scene-${second.startFl}')) + const Offset(3, 14),
    );
    await t.pumpAndSettle();
    expect(r.state.playheadFl, closeTo(second.startFl, sec(0.05)));
    expect(r.vol.sceneFl, second.startFl);

    // The table: kept for the app, with a warning and a way back.
    await r.tap('avol-levels-edit');
    await t.enterText(
      find.descendant(
        of: r.key('avol-level-scenes-speech'),
        matching: find.byType(EditableText),
      ),
      '0,05',
    );
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(r.key('avol-level-low'), findsOneWidget);
    expect(
      r.c.read(volumeLevelsProvider)[VolumeMode.scenes]![SceneKind.speech],
      0.05,
    );
    expect(
      r.c.read(volumeLevelsProvider)[VolumeMode.voice]![SceneKind.speech],
      0.2,
    );
    await r.tap('avol-levels-default');
    expect(r.key('avol-level-low'), findsNothing);
    await r.tap('avol-levels-close');

    await r.tap('avol-enabled');
    expect(r.kf!.enabled, isFalse);
    await r.tap('avol-clear');
    expect(r.kf, isNull);
    await r.press1(LogicalKeyboardKey.escape);
    expect(r.key('avol-panel'), findsNothing);
    expect(r.state.selection, {r.song.id});
    await r.close();
  });

  testWidgets('drag a point: one undo; Del takes the point', (t) async {
    final r = await Rig.open(t);
    await r.music();
    await r.volumes.apply(mode: VolumeMode.voice).also(t);
    await r.tap('timeline-auto-volume');
    r.view.zoomToFit();
    await t.pumpAndSettle();
    final p = r.kf!.inside.elementAt(1);
    final fl = r.song.lineOfPoint(p);
    final start = r.song.startFl;
    final depth = await r.depth();

    final from = r.placeOf(p);
    final g = await t.startGesture(from, kind: PointerDeviceKind.mouse);
    for (var i = 1; i <= 6; i++) {
      await g.moveBy(Offset(0, i.isEven ? -3 : -2));
      await t.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await t.pumpAndSettle();
    final now = r.kf!.byId(p.id)!;
    expect(now.gain, greaterThan(p.gain + 0.1));
    expect(now.user, isTrue);
    expect(r.song.lineOfPoint(now), closeTo(fl, 10)); // Straight up.
    expect(r.song.startFl, start); // The clip did not move.
    expect(await r.depth(), depth + 1);
    expect(r.vol.point?.pointId, p.id);
    expect(r.key('avol-point'), findsOneWidget);

    await r.tap('avol-more');
    expect(r.kf!.byId(p.id)!.gain, closeTo(now.gain + 0.05, 1e-3));

    final n = r.kf!.points.length;
    await r.press1(LogicalKeyboardKey.delete);
    expect(r.audio, isNotEmpty);
    expect(r.kf!.points, hasLength(n - 1));
    expect(r.vol.point, isNull);
    // Nothing chosen any more: now it is the clip.
    await r.press1(LogicalKeyboardKey.delete);
    expect(r.audio, isEmpty);
    await r.close();
  });

  testWidgets('Alt+click adds, a click chooses, the menu, Esc', (t) async {
    final r = await Rig.open(t);
    await r.music();
    r.view.zoomToFit();
    await t.pumpAndSettle();
    final at = r.end ~/ 2;
    await t.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await t.tapAt(r.place(at, 0.5), kind: PointerDeviceKind.mouse);
    await t.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await t.pumpAndSettle();
    final p = r.kf!.points.single;
    expect(p.gain, 1); // On the line, not where the mouse was.
    expect(r.song.lineOfPoint(p), closeTo(at, sec(0.5)));
    expect(r.vol.point?.pointId, p.id);

    await r.press1(LogicalKeyboardKey.escape);
    expect(r.vol.point, isNull);
    expect(r.state.selection, {r.song.id});
    await t.tapAt(r.placeOf(p), kind: PointerDeviceKind.mouse);
    await t.pumpAndSettle();
    expect(r.vol.point?.pointId, p.id);

    await t.tapAt(
      r.placeOf(p),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    await t.pumpAndSettle();
    await t.tap(r.key('avol-point-level'));
    await t.pumpAndSettle();
    expect(r.key('avol-panel'), findsOneWidget);
    expect(r.vol.focusLevel, isFalse);
    await t.enterText(
      find.descendant(
        of: r.key('avol-point-level'),
        matching: find.byType(EditableText),
      ),
      '0,4',
    );
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(r.kf!.points.single.gain, closeTo(0.4, 1e-6));
    await t.tapAt(
      r.placeOf(r.kf!.points.single),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    await t.pumpAndSettle();
    await t.tap(r.key('avol-point-delete'));
    await t.pumpAndSettle();
    expect(r.kf?.points ?? const [], isEmpty);
    await r.close();
  });

  testWidgets('points by hand: keep or overwrite', (t) async {
    final r = await Rig.open(t);
    await r.music();
    await r.volumes.apply(mode: VolumeMode.voice).also(t);
    final p = r.kf!.points[1];
    await r.volumes.updatePoint(r.song.id, p.id, gain: 0.6).also(t);
    await r.tap('avol-open');
    await r.tap('avol-apply');
    await r.work();
    expect(r.key('avol-keep-dialog'), findsOneWidget);
    await r.tap('avol-keep');
    await r.work();
    expect(r.kf!.byId(p.id)?.gain ?? r.kf!.points[1].gain, closeTo(0.6, 1e-6));
    await r.tap('avol-apply');
    await r.work();
    await t.tap(find.text('Huỷ').last);
    await t.pumpAndSettle();
    expect(r.kf!.userPoints, 1);
    await r.tap('avol-apply');
    await r.work();
    await r.tap('avol-overwrite');
    await r.work();
    expect(r.kf!.userPoints, 0);
    await r.close();
  });

  testWidgets('edited meanwhile: looked for again; no speech is said', (
    t,
  ) async {
    final r = await Rig.open(t);
    await r.music();
    r.engine.autoVolume
      ..duration = const Duration(seconds: 2)
      ..speech = [];
    final before = r.engine.autoVolume.analyses;
    await t.ensureVisible(r.key('avol-voice'));
    await t.tap(r.key('avol-voice'));
    await t.pump(const Duration(milliseconds: 500));
    final first = r.state.timeline.trackById('t_main')!.clips.first;
    unawaited(
      r.ctrl.execute({
        'cmd': 'clip.delete',
        'clipIds': [first.id],
      }),
    );
    await r.work(5);
    expect(r.engine.autoVolume.analyses, greaterThanOrEqualTo(before + 2));
    expect(r.kf, isNotNull);
    expect(find.textContaining('Không thấy đoạn nói nào'), findsOneWidget);

    // A lost file is named, in the message and in the panel.
    final lost = r.state.timeline
        .trackById('t_main')!
        .clips
        .firstWhere((c) => c.hasAudio);
    r.engine.autoVolume.unreadable = {lost.id};
    await r.edit({
      'cmd': 'clip.trim',
      'clipId': lost.id,
      'edge': 'end',
      'deltaFl': -sec(1),
    });
    await r.tap('avol-open');
    await r.tap('avol-apply');
    await r.work(5);
    expect(find.textContaining('Không nghe được 1 clip'), findsWidgets);
    expect(r.key('avol-unheard'), findsOneWidget);
    await r.close();
  });

  testWidgets('menu of the clip; an old engine', (t) async {
    final r = await Rig.open(t);
    await r.music();
    r.view.zoomToFit();
    await t.pumpAndSettle();
    await t.tapAt(
      r.place(r.end ~/ 2, 0.5),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    await t.pumpAndSettle();
    expect(find.text('Giảm nhạc khi có giọng'), findsWidgets);
    await t.tap(find.text('Âm lượng theo cảnh…').last);
    await t.pumpAndSettle();
    expect(r.key('avol-panel'), findsOneWidget);
    await r.close();
  });

  testWidgets('an engine from before 0.14: off, and why', (t) async {
    final r = await Rig.open(t);
    r.engine.autoVolume.available = false;
    r.c.invalidate(canAutoVolumeProvider);
    await r.music();
    expect(t.widget<SwitchListTile>(r.key('avol-voice')).onChanged, isNull);
    expect(t.widget<TextButton>(r.key('avol-open')).onPressed, isNull);
    expect(find.textContaining('cập nhật app'), findsWidgets);
    expect(r.engine.autoVolume.samples, 0);
    expect(t.takeException(), isNull);
    await r.close();
  });

  testWidgets('phone: sheet, points with a finger', (t) async {
    final r = await Rig.open(t, phone: true);
    await r.music();
    await r.tap('mobile-auto-volume');
    expect(r.key('avol-panel'), findsOneWidget);
    await r.tap('avol-apply');
    await r.work();
    expect(r.kf, isNotNull);
    expect(t.takeException(), isNull);
    expect(t.getSize(r.key('scene-strip')).height, 30);

    final p = r.kf!.inside.elementAt(1);
    final g = await t.startGesture(
      r.place(r.song.lineOfPoint(p), p.gain, phone: true) + const Offset(9, 5),
    );
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(0, -5));
      await t.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await t.pumpAndSettle();
    expect(r.kf!.byId(p.id)!.gain, greaterThan(p.gain));
    await r.tap('avol-less');
    await r.tap('avol-delete');
    expect(r.kf!.byId(p.id), isNull);
    await r.tap('avol-close');
    expect(r.key('mobile-auto-volume'), findsOneWidget);
    expect(t.takeException(), isNull);
    await r.close();
  });
}

extension<T> on Future<T> {
  /// Lets the made-up engine work until this is done.
  Future<T> also(WidgetTester t) async {
    var done = false;
    unawaited(whenComplete(() => done = true));
    for (var i = 0; i < 200 && !done; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.pumpAndSettle();
    return this;
  }
}
