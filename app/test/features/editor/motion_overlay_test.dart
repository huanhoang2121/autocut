// Text motion (F-016) and layers over the video (F-031) on the fake engine:
// tabs, notes, ways to add a layer, order, several clips, phone.

import 'dart:async';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/features/editor/application/inspector_ui.dart';
import 'package:autocut/features/editor/domain/clip_look.dart';
import 'package:autocut/features/editor/domain/clip_transform.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/editor/presentation/timeline/timeline_painter.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio_harness.dart';

extension on Rig {
  Future<T?> run2<T>(Future<T> f) async {
    T? r;
    unawaited(f.then((v) => r = v));
    await tester.pumpAndSettle();
    return r;
  }

  List<TimelineClip> get main => state.timeline.trackById('t_main')!.clips;

  /// Layers, topmost track first.
  List<TimelineClip> get layers => [
    for (final t in state.timeline.tracks)
      if (t.kind == TrackKind.overlay) ...t.clips,
  ];

  Future<void> select(Iterable<String> ids, [InspectorTab? tab]) async {
    ctrl.select(ids.toSet());
    if (tab != null) {
      c
          .read(inspectorUiProvider(folder).notifier)
          .open(clip(ids.first).kind, tab);
    }
    await tester.pumpAndSettle();
  }

  Future<String> title(String text, {num at = 0}) async {
    ctrl.setPlayhead(sec(at));
    final id = (await run2(ctrl.addTitle(text)))!;
    return id;
  }

  /// Brings a picture into the pool.
  Future<String> image([String name = 'logo']) async {
    final before = {for (final m in state.media) m.id};
    await run2(
      ctrl.execute({
        'cmd': 'media.add',
        'locator': '/in/$name.png',
        'probe': engine.probeSync('/in/$name.png'),
      }),
    );
    return state.media.firstWhere((m) => !before.contains(m.id)).id;
  }

  Future<String> layer(String mediaId, {num at = 0}) async =>
      (await run2(ctrl.addOverlay(mediaId, atFl: sec(at))))!;

  /// Scrolls the pool to an item.
  Future<void> showRow(String id) async {
    // A drag would pick up the row under it.
    final list = tester
        .state<ScrollableState>(
          find
              .ancestor(
                of: find.byWidgetPredicate(
                  (w) => '${w.key}'.contains('media-row-'),
                ),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    list.jumpTo(0);
    await tester.pumpAndSettle();
    while (!tester.any(key('media-row-$id')) &&
        list.pixels < list.maxScrollExtent) {
      list.jumpTo(list.pixels + 60);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(key('media-row-$id'));
    await tester.pumpAndSettle();
  }

  Future<void> enter(String k, String text) async {
    await tester.ensureVisible(key(k));
    await tester.enterText(key(k), text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  Future<void> mod(LogicalKeyboardKey k) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(k);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  TimelineTracksPainter get painter => [
    for (final p in tester.widgetList<CustomPaint>(find.byType(CustomPaint)))
      if (p.painter case final TimelineTracksPainter x) x,
  ].first;

  /// The middle of a clip, or a time on the main track, on screen.
  Offset at(String trackId, int fl) {
    final lane = painter.layout.laneOf(trackId)!;
    return tester.getTopLeft(key('timeline-canvas')) +
        Offset(
          painter.viewport.xOf(fl),
          (lane.top + lane.bottom) / 2 - painter.viewport.scrollY,
        );
  }

  Future<void> rightClick(Offset where) async {
    final g = await tester.startGesture(
      where,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await g.up();
    await tester.pumpAndSettle();
  }

  double number(String k) => double.parse(
    tester
        .widget<EditableText>(
          find.descendant(of: key(k), matching: find.byType(EditableText)),
        )
        .controller
        .text
        .replaceAll(',', '.'),
  );
}

void main() {
  group('motion', () {
    testWidgets('a tile sets a kind in one step, none takes it away', (
      tester,
    ) async {
      final t = await Rig.open(tester);
      final id = await t.title('Xin chào');
      await t.select([id], InspectorTab.motion);
      expect(t.key('motion-title-still'), findsOneWidget);
      expect(t.key('motion-length-slider'), findsNothing);
      final depth = await t.depth();
      final playhead = t.state.playheadFl;

      await t.tap('motion-kind-slide');
      expect(t.clip(id).motionIn!.kind, MotionKind.slide);
      expect(t.clip(id).motionIn!.dir, MotionDir.up);
      expect(t.clip(id).motionIn!.durationFl, sec(0.3));
      expect(t.clip(id).motionOut, isNull);
      expect(await t.depth(), depth + 1);
      expect(t.state.playheadFl, playhead);
      expect(find.text('Vào · Trượt lên'), findsOneWidget);
      expect(t.key('motion-title-still'), findsNothing);

      await t.tap('motion-dir-left');
      expect(t.clip(id).motionIn!.dir, MotionDir.left);
      await t.enter('motion-length-field', '0,52');
      expect(t.clip(id).motionIn!.durationFl, sec(0.5));

      await t.tap('motion-side-out');
      expect(t.key('motion-dir-left'), findsNothing);
      await t.tap('motion-kind-type');
      expect(t.clip(id).motionOut!.durationFl, sec(1));
      expect(t.clip(id).motionIn!.kind, MotionKind.slide);
      await t.tap('motion-kind-none');
      expect(t.clip(id).motionOut, isNull);
      await t.close();
    });

    testWidgets('a short clip limits the time and says so', (tester) async {
      final t = await Rig.open(tester);
      final id = await t.title('Ngắn');
      await t.run2(
        t.ctrl.execute({
          'cmd': 'clip.trim',
          'clipId': id,
          'edge': 'end',
          'deltaFl': sec(0.8) - t.clip(id).durationFl,
        }),
      );
      expect(t.clip(id).durationFl, closeTo(sec(0.8), sec(0.02)));
      await t.select([id], InspectorTab.motion);
      await t.tap('motion-kind-fade');
      await t.tap('motion-side-out');
      await t.tap('motion-kind-type');
      expect(t.key('motion-result'), findsOneWidget);
      expect(
        find.text('Clip chữ dài 0,80 s. Đã giới hạn còn 0,50 s.'),
        findsOneWidget,
      );
      await t.close();
    });

    testWidgets('several texts, other clips and the whole track', (
      tester,
    ) async {
      final t = await Rig.open(tester);
      final a = await t.title('A');
      final b = await t.title('B', at: 8);
      await t.select([a], InspectorTab.motion);
      await t.tap('motion-kind-zoom');
      expect(t.clip(b).motionIn, isNull);

      await t.select([a, b, t.main.first.id]);
      await t.tap('inspector-tab-motion');
      expect(find.text('Áp cho 2 clip chữ'), findsOneWidget);
      expect(find.text('Vào · —'), findsOneWidget);
      expect(t.key('motion-apply-track'), findsNothing);
      final depth = await t.depth();
      await t.tap('motion-kind-fade');
      expect(t.clip(a).motionIn!.kind, MotionKind.fade);
      expect(t.clip(b).motionIn!.kind, MotionKind.fade);
      expect(await t.depth(), depth + 1);

      await t.select([a]);
      await t.tap('motion-kind-slide');
      if (t.clip(a).trackId == t.clip(b).trackId) {
        await t.tap('motion-apply-track');
        expect(t.clip(b).motionIn!.kind, MotionKind.slide);
      }
      await t.close();
    });

    testWidgets('arrow keys walk the tiles, Enter chooses', (tester) async {
      final t = await Rig.open(tester);
      final id = await t.title('Phím');
      await t.select([id], InspectorTab.motion);
      await t.tap('motion-kind-fade');
      Focus.of(
        tester.element(
          find
              .descendant(
                of: t.key('motion-kind-fade'),
                matching: find.byType(Icon),
              )
              .first,
        ),
      ).requestFocus();
      await tester.pump();
      final playhead = t.state.playheadFl;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(t.clip(id).motionIn!.kind, MotionKind.slide);
      expect(t.state.playheadFl, playhead);
      await t.close();
    });

    testWidgets('phone: from the toolbar to the sheet', (tester) async {
      final t = await Rig.open(tester, phone: true);
      final id = await t.title('Điện thoại');
      await t.select([id]);
      await t.tap('mobile-motion');
      expect(t.key('motion-tab'), findsOneWidget);
      await t.tap('motion-kind-slide');
      await t.tap('motion-dir-down');
      expect(t.clip(id).motionIn!.dir, MotionDir.down);
      expect(tester.takeException(), isNull);
      await t.close();
    });
  });

  group('layers', () {
    testWidgets('right click in the pool: on top, right corner, Picture tab', (
      tester,
    ) async {
      final t = await Rig.open(tester);
      final media = await t.image();
      final depth = await t.depth();
      await t.showRow(media);
      await t.rightClick(tester.getCenter(t.key('media-row-$media')));
      await t.tap('media-menu-layer');
      final layer = t.layers.single;
      expect(layer.mediaId, media);
      expect(layer.startFl, t.state.playheadFl);
      expect(await t.depth(), depth + 1);
      expect(t.state.selection, {layer.id});
      expect(t.key('overlay-group'), findsOneWidget);
      expect(
        layer.transform.anchorOn(t.state.canvasSize, layer.sourceSize),
        Anchor.tr,
      );
      expect(find.text('Lớp 1 / 1'), findsOneWidget);
      await t.close();
    });

    testWidgets('Shift+P: the picked item, or what to do first', (
      tester,
    ) async {
      final t = await Rig.open(tester);
      await t.shift(LogicalKeyboardKey.keyP);
      await tester.pumpAndSettle();
      expect(t.key('layer-pick-first'), findsOneWidget);
      expect(t.layers, isEmpty);
      final media = await t.image();
      await t.showRow(media);
      await t.tap('media-row-$media');
      await t.shift(LogicalKeyboardKey.keyP);
      await tester.pumpAndSettle();
      expect(t.layers.single.mediaId, media);
      await t.close();
    });

    testWidgets('dragged from the pool to above the main track', (
      tester,
    ) async {
      final t = await Rig.open(tester);
      final media = await t.image();
      await t.showRow(media);
      final lane = t.painter.layout.laneOf('t_main')!;
      final to =
          t.at('t_main', sec(4)) - Offset(0, (lane.bottom - lane.top) / 2 - 4);
      final g = await tester.startGesture(
        tester.getCenter(t.key('media-row-$media')),
        kind: PointerDeviceKind.mouse,
      );
      await g.moveBy(const Offset(20, 0));
      await tester.pump();
      await g.moveTo(to);
      await tester.pump();
      await g.moveTo(to + const Offset(1, 0));
      await tester.pump();
      expect(t.key('drop-new-layer'), findsOneWidget);
      final mains = t.main.length;
      await g.up();
      await tester.pumpAndSettle();
      expect(t.key('drop-new-layer'), findsNothing);
      expect(t.main, hasLength(mains));
      expect(t.layers.single.startFl, closeTo(sec(4), sec(0.3)));
      await t.close();
    });

    testWidgets('new file from the phone: imported and added in one step', (
      tester,
    ) async {
      final t = await Rig.open(tester, phone: true, clips: false);
      await t.tap('mobile-overlay');
      expect(
        find.text('Chưa có media. Nhập ảnh hoặc video để chồng lên.'),
        findsOneWidget,
      );
      t.picker.next = ['/in/anh.png'];
      final depth = await t.depth();
      await t.tap('layer-import');
      expect(t.layers, hasLength(1));
      expect(await t.depth(), depth + 1);
      expect(tester.takeException(), isNull);
      await t.close();
    });

    testWidgets('a file with sound only is offered for an audio track', (
      tester,
    ) async {
      final t = await Rig.open(tester);
      final song = t.state.media.firstWhere((m) => m.locator.endsWith('mp3'));
      await t.showRow(song.id);
      await t.tap('media-row-${song.id}');
      await t.shift(LogicalKeyboardKey.keyP);
      await tester.pumpAndSettle();
      expect(t.layers, isEmpty);
      final before = t.audio.length;
      await tester.tap(find.text('Thêm vào track Âm'));
      await tester.pumpAndSettle();
      expect(t.audio, hasLength(before + 1));
      await t.close();
    });

    testWidgets('corner, order by button, key and menu', (tester) async {
      final t = await Rig.open(tester);
      final a = await t.layer(await t.image('a'));
      final b = await t.layer(await t.image('b'));
      expect([for (final c in t.layers) c.id], [b, a]);
      await t.select([a]);
      expect(find.text('Lớp 1 / 2'), findsOneWidget);
      await t.tap('anchor-bl');
      expect(
        t.clip(a).transform.anchorOn(t.state.canvasSize, t.clip(a).sourceSize),
        Anchor.bl,
      );
      await t.tap('layer-up');
      expect([for (final c in t.layers) c.id], [a, b]);
      expect(find.text('Lớp 2 / 2'), findsOneWidget);
      await t.mod(LogicalKeyboardKey.bracketLeft);
      expect([for (final c in t.layers) c.id], [b, a]);
      await t.mod(LogicalKeyboardKey.bracketRight);
      expect([for (final c in t.layers) c.id], [a, b]);

      await t.rightClick(t.at(t.clip(a).trackId, sec(1)));
      await t.tap('clip-menu-bottom');
      expect([for (final c in t.layers) c.id], [b, a]);
      await t.rightClick(t.at(t.clip(a).trackId, sec(1)));
      await t.tap('clip-menu-corner');
      await t.tap('clip-menu-anchor-c');
      expect(
        t.clip(a).transform.anchorOn(t.state.canvasSize, t.clip(a).sourceSize),
        Anchor.c,
      );
      await t.close();
    });

    testWidgets('cover the video, then the video gets shorter', (tester) async {
      final t = await Rig.open(tester);
      final id = await t.layer(await t.image());
      await t.tap('layer-cover');
      expect(t.clip(id).startFl, 0);
      expect(t.clip(id).endFl, t.end);
      expect(t.key('layer-gap'), findsNothing);
      await t.run2(
        t.ctrl.execute({
          'cmd': 'clip.delete',
          'clipIds': [t.main.last.id],
        }),
      );
      expect(t.state.timeline.coverGap(t.clip(id)), lessThan(0));
      await t.select([id]);
      expect(t.key('layer-gap'), findsOneWidget);
      await t.tap('layer-cover');
      expect(t.clip(id).endFl, t.end);
      expect(t.key('layer-gap'), findsNothing);
      await t.close();
    });

    testWidgets('opacity of several clips is one step; hidden is said', (
      tester,
    ) async {
      final t = await Rig.open(tester);
      final id = await t.layer(await t.image());
      final m = t.main.firstWhere((c) => c.hasAudio);
      await t.select([id, m.id]);
      await t.tap('inspector-tab-picture');
      expect(t.key('overlay-group'), findsNothing);
      final depth = await t.depth();
      await t.enter('opacity-field', '40');
      expect(t.clip(id).opacity, 0.4);
      expect(t.clip(m.id).opacity, 0.4);
      expect(await t.depth(), depth + 1);
      await t.select([m.id], InspectorTab.picture);
      expect(t.number('opacity-field'), 40);
      await t.enter('opacity-field', '0');
      expect(t.key('opacity-hidden'), findsOneWidget);
      // A drag of the slider is one step too.
      final before = await t.depth();
      final g = await tester.startGesture(
        tester.getCenter(t.key('opacity-slider')),
      );
      for (var i = 0; i < 5; i++) {
        await g.moveBy(const Offset(6, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await tester.pumpAndSettle();
      expect(t.clip(m.id).opacity, greaterThan(0));
      expect(await t.depth(), before + 1);
      await t.close();
    });

    testWidgets('several layers: shared settings', (tester) async {
      final t = await Rig.open(tester);
      final a = await t.layer(await t.image('a'));
      final b = await t.layer(await t.image('b'));
      await t.select([a]);
      await t.enter('frame-radius-field', '24');
      await t.enter('frame-border-field', '4');
      await t.tap('frame-color-#F9D308');
      expect(t.clip(a).frame.radius, 24);
      expect(t.clip(a).frame.borderColor, '#F9D308');
      expect(t.clip(b).frame.isNone, isTrue);
      await t.select([a, b]);
      expect(t.key('layer-of'), findsNothing);
      await t.enter('frame-radius-field', '10');
      await t.enter('scale-field', '20');
      await t.tap('anchor-tl');
      for (final id in [a, b]) {
        expect(t.clip(id).frame.radius, 10);
        expect(t.clip(id).transform.scale, closeTo(0.2, 1e-6));
      }
      expect(t.clip(a).frame.border, 4);
      expect(t.clip(b).frame.border, 0);
      await t.close();
    });

    testWidgets('outside the playhead, past the end, no main clip', (
      tester,
    ) async {
      final t = await Rig.open(tester);
      final id = await t.layer(await t.image(), at: 5);
      expect(t.key('layer-goto'), findsOneWidget);
      await t.tap('layer-goto');
      expect(t.state.playheadFl, t.clip(id).startFl);
      expect(t.key('layer-goto'), findsNothing);

      final late = await t.layer(
        t.clip(id).mediaId,
        at: Flicks.toSeconds(t.end) - 1,
      );
      expect(t.clip(late).endFl, greaterThan(t.end));
      expect(t.key('layer-past-end'), findsOneWidget);

      await t.run2(
        t.ctrl.execute({
          'cmd': 'clip.delete',
          'clipIds': [for (final c in t.main) c.id],
        }),
      );
      await t.select([id]);
      expect(t.key('layer-needs-main'), findsOneWidget);
      await t.close();
    });

    testWidgets('ten tracks are the limit', (tester) async {
      final t = await Rig.open(tester);
      final media = await t.image();
      for (var i = 0; i < 10; i++) {
        await t.layer(media);
      }
      expect(t.layers, hasLength(10));
      await t.run2(t.ctrl.addOverlay(media, atFl: 0));
      expect(t.layers, hasLength(10));
      expect(find.text('Đã đủ 10 lớp tại vị trí này.'), findsOneWidget);
      await t.close();
    });

    testWidgets('a main clip dragged up becomes a layer, and back', (
      tester,
    ) async {
      final t = await Rig.open(tester);
      final clip = t.main[1];
      final n = t.main.length;
      final depth = await t.depth();
      await t.run2(t.ctrl.liftToOverlay(clip.id, sec(1)));
      expect(t.layers.single.id, clip.id);
      expect(t.layers.single.startFl, sec(1));
      expect(t.main, hasLength(n - 1));
      expect(await t.depth(), depth + 1);
      await t.rightClick(t.at(t.layers.single.trackId, sec(1.5)));
      await t.tap('clip-menu-to-main');
      expect(t.main, hasLength(n));
      await t.close();
    });

    testWidgets('phone: pad, size and opacity in the sheet', (tester) async {
      final t = await Rig.open(tester, phone: true);
      final media = await t.image();
      await t.tap('mobile-overlay');
      await t.showRow(media);
      await t.tap('media-row-$media');
      final id = t.layers.single.id;
      expect(t.key('overlay-group'), findsOneWidget);
      expect(
        tester.getSize(t.key('anchor-tl')).width,
        greaterThanOrEqualTo(44),
      );
      await t.tap('anchor-br');
      expect(
        t
            .clip(id)
            .transform
            .anchorOn(t.state.canvasSize, t.clip(id).sourceSize),
        Anchor.br,
      );
      await t.enter('opacity-field', '50');
      expect(t.clip(id).opacity, 0.5);
      expect(tester.takeException(), isNull);
      await t.close();
    });
  });
}
