// Speed (F-009), fades (F-021) and canvas background (F-004) on the fake
// engine: numbers, tabs, timeline handles, background page, phone.

import 'dart:async';

import 'package:autocut/app.dart';
import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/application/inspector_ui.dart';
import 'package:autocut/features/editor/domain/canvas_background.dart';
import 'package:autocut/features/editor/domain/clip_speed.dart';
import 'package:autocut/features/editor/domain/timeline_geometry.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:autocut/features/editor/presentation/timeline/timeline_painter.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';

class _T {
  _T(this.tester, this.c, this.folder);

  final WidgetTester tester;
  final ProviderContainer c;
  final String folder;

  static Future<_T> open(WidgetTester tester, {bool phone = false}) async {
    tester.view.physicalSize = phone
        ? const Size(390, 844)
        : const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer(overrides: tempAppOverrides(makeTempRoot()));
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const AutocutApp()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('aspect-9:16')));
    await tester.pumpAndSettle();
    final t = _T(
      tester,
      c,
      tester.widget<EditorScreen>(find.byType(EditorScreen)).projectId,
    );
    await t.tap(phone ? 'add-sample-10-mobile' : 'add-sample-10');
    return t;
  }

  EditorController get ctrl =>
      c.read(editorControllerProvider(folder).notifier);
  EditorState get state =>
      c.read(editorControllerProvider(folder)).requireValue;
  List<TimelineClip> get main => state.timeline.trackById('t_main')!.clips;
  TimelineClip clip(String id) => state.timeline.clipById(id)!;

  Finder key(String k) => find.byKey(ValueKey(k));

  Future<void> tap(String k) async {
    await tester.ensureVisible(key(k));
    await tester.pumpAndSettle();
    await tester.tap(key(k));
    await tester.pumpAndSettle();
  }

  Future<void> enter(String k, String text) async {
    await tester.ensureVisible(key(k));
    await tester.enterText(key(k), text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  Future<void> select(Iterable<String> ids) async {
    ctrl.select(ids.toSet());
    await tester.pumpAndSettle();
  }

  Future<int> depth() async =>
      (await ctrl.engine.getHistory(state.handle))['depth']! as int;

  Future<void> dragSlider(String k) async {
    await tester.ensureVisible(key(k));
    await tester.pumpAndSettle();
    final g = await tester.startGesture(tester.getCenter(key(k)));
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(8, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }
}

void main() {
  test('speed numbers: steps, slider, fraction, text', () {
    expect(ClipSpeed.step(1, 1), 1.1);
    expect(ClipSpeed.step(1.234, 1), 1.3);
    expect(ClipSpeed.step(10, 1), 11);
    expect(ClipSpeed.step(10, -1), 9.9);
    expect(ClipSpeed.step(0.1, -1), 0.1);
    expect(ClipSpeed.step(99.5, 10), 100);
    for (final v in ClipSpeed.presets) {
      expect(ClipSpeed.fromSlider(ClipSpeed.toSlider(v)), closeTo(v, 0.051));
    }
    expect(ClipSpeed.fraction(1.5), (3, 2));
    expect(ClipSpeed.fraction(12.346), (6173, 500));
    expect(ClipSpeed.text(1.5, comma: true), '1,5');
    expect(ClipSpeed.text(30), '30');
    expect(ClipSpeed.fastest(Flicks.fromSeconds(0.847)), 8.4);
    expect(TimelineTracksPainter.speedChip(2), '2x');
    expect(TimelineTracksPainter.speedChip(1.5, comma: true), '1,5x');
    expect(TimelineTracksPainter.speedChip(0.25), '0.25x');
  });

  test('timecodes', () {
    const fps = FrameRate(30, 1);
    expect(parseTimecode('00:12:15', fps), Flicks.fromSeconds(12.5));
    expect(parseTimecode('1:00:00:00', fps), Flicks.fromSeconds(3600));
    expect(parseTimecode('12,5', fps), Flicks.fromSeconds(12.5));
    expect(parseTimecode('00:12:30', fps), isNull);
    expect(parseTimecode('x', fps), isNull);
  });

  test('a clip at 2x converts between its times', () {
    final s = Flicks.fromSeconds;
    final c = TimelineClip(
      id: 'c',
      mediaId: 'm',
      kind: 'video',
      trackId: 't_main',
      startFl: s(10),
      srcInFl: s(4),
      srcOutFl: s(8),
      srcDurationFl: s(9),
      name: 'a',
      fingerprint: 'f',
      speedNum: 2,
      fadeInFl: s(3),
      fadeOutFl: s(1),
    );
    expect(c.durationFl, s(2));
    expect(c.endFl, s(12));
    expect(c.sourceAt(s(11)), s(6));
    expect(c.lineAt(s(6)), s(11));
    // Four seconds of fades on two seconds: both shrink alike.
    expect(c.fades, (s(1.5), s(0.5)));
  });

  test('background json, colours', () {
    for (final b in [
      const CanvasBackground.color('#1E90FF'),
      const CanvasBackground.blur(12),
      const CanvasBackground.image('m_1'),
    ]) {
      expect(CanvasBackground.fromJson(b.toJson()), b);
    }
    expect(
      CanvasBackground.fromJson({'type': 'color', 'rgba': '#000000FF'}),
      CanvasBackground.black,
    );
    expect(CanvasBackground.fromJson({'type': 'color'}), isNull);
    expect(CanvasBackground.parseHex('f9d308'), '#F9D308');
    expect(CanvasBackground.parseHex('#fff'), isNull);
  });

  testWidgets('speed tab: preset, field, slider, fit, pitch, Shift+T', (
    tester,
  ) async {
    final t = await _T.open(tester);
    final id = t.main.first.id, next = t.main[1].id;
    final src = t.main.first.srcLengthFl;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(find.textContaining('Chọn một clip video'), findsOneWidget);

    await t.select([id]);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(t.key('speed-tab'), findsOneWidget);

    var depth = await t.depth();
    await t.tap('speed-preset-2');
    expect(t.clip(id).speed, 2);
    expect(t.clip(id).durationFl, src ~/ 2);
    expect(t.clip(next).startFl, t.clip(id).endFl);
    expect(await t.depth(), depth + 1);

    // Enter also takes the focus away: still one step.
    await t.enter('speed-field', '1,5');
    expect(t.clip(id).speed, 1.5);
    expect(await t.depth(), depth + 2);
    await t.enter('speed-field', '0,01');
    expect(find.text('Tốc độ từ 0,1x đến 100x'), findsOneWidget);
    expect(t.clip(id).speed, 0.1);
    await t.tap('speed-preset-1');

    depth = await t.depth();
    await t.dragSlider('speed-slider');
    expect(t.clip(id).speed, greaterThan(1));
    expect(await t.depth(), depth + 1);

    await t.enter('speed-fit-field', '00:01:00');
    expect(t.clip(id).durationFl, closeTo(Flicks.perSecond, 1e6));
    await tester.enterText(t.key('speed-fit-field'), '99:00:00');
    await tester.pumpAndSettle();
    expect(find.textContaining('Clip này đặt được từ'), findsOneWidget);

    final speed = t.clip(id).speed;
    await t.tap('speed-pitch');
    expect(t.clip(id).keepPitch, isFalse);
    expect(t.clip(id).speed, speed);
    await t.close();
  });

  testWidgets('several clips: one speed, one undo step', (tester) async {
    final t = await _T.open(tester);
    final ids = [for (final c in t.main.take(3)) c.id];
    await t.select(ids);
    final depth = await t.depth();
    await t.tap('inspector-tab-speed');
    expect(t.key('speed-fit-field'), findsNothing);
    await t.tap('speed-preset-1.5');
    expect([for (final id in ids) t.clip(id).speed], [1.5, 1.5, 1.5]);
    expect(await t.depth(), depth + 1);
    await t.close();
  });

  testWidgets('fades: slider, chips, limit, several clips', (tester) async {
    final t = await _T.open(tester);
    final id = t.main.firstWhere((c) => c.hasAudio).id;
    await t.select([id]);
    await t.tap('inspector-tab-audio');
    var depth = await t.depth();
    await t.dragSlider('fade-in-slider');
    expect(t.clip(id).fadeInFl, greaterThan(0));
    expect(await t.depth(), depth + 1);
    await t.enter('fade-in-field', '0');
    expect(t.clip(id).fadeInFl, 0);
    await t.tap('fade-in-quick');
    expect(t.clip(id).fadeInFl, Flicks.fromSeconds(0.6));

    // The other fade leaves only so much room.
    final length = t.clip(id).durationFl;
    if (length < Flicks.fromSeconds(10)) {
      await t.enter('fade-out-field', '10');
      expect(t.clip(id).fadeOutFl, length - Flicks.fromSeconds(0.6));
      expect(find.textContaining('Đã giới hạn fade ra'), findsOneWidget);
    }

    final ids = [for (final c in t.main.where((c) => c.hasAudio).take(3)) c.id];
    await t.select(ids);
    depth = await t.depth();
    await t.enter('fade-out-field', '0,2');
    for (final x in ids) {
      expect(t.clip(x).fadeOutFl, Flicks.fromSeconds(0.2));
    }
    expect(await t.depth(), depth + 1);
    expect(find.textContaining('Đã đặt fade cho'), findsOneWidget);
    await t.close();
  });

  testWidgets('dragging the fade handle on the clip', (tester) async {
    final t = await _T.open(tester);
    final id = t.main.firstWhere((c) => c.hasAudio).id;
    await t.select([id]);
    final canvas = t.key('timeline-canvas');
    final painter = [
      for (final p in tester.widgetList<CustomPaint>(find.byType(CustomPaint)))
        if (p.painter case final TimelineTracksPainter x) x,
    ].first;
    final at = fadeHandles(
      lane: painter.layout.laneOf('t_main')!,
      clip: t.clip(id),
      metrics: painter.metrics,
      viewport: painter.viewport,
    )!.$1;
    final depth = await t.depth();
    final length = t.clip(id).durationFl;
    final g = await tester.startGesture(
      tester.getTopLeft(canvas) + at,
      kind: PointerDeviceKind.mouse,
    );
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(4, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(t.clip(id).fadeInFl, 0); // sent on release only
    await g.up();
    await tester.pumpAndSettle();
    expect(t.clip(id).fadeInFl, greaterThan(0));
    expect(t.clip(id).durationFl, length); // not a trim
    expect(await t.depth(), depth + 1);
    await t.close();
  });

  testWidgets('background: clip, project, everywhere, Esc', (tester) async {
    final t = await _T.open(tester);
    final id = t.main.first.id;
    await t.select([id]);
    await t.tap('background-open');
    expect(t.key('background-panel'), findsOneWidget);
    expect(find.text('Đang dùng nền dự án'), findsOneWidget);

    await t.tap('background-color-#1E90FF');
    expect(t.clip(id).background, const CanvasBackground.color('#1E90FF'));
    expect(t.state.background, CanvasBackground.black);
    await t.enter('background-hex', 'zz');
    expect(find.text('Nhập mã dạng #RRGGBB'), findsOneWidget);
    await t.enter('background-hex', '#112233');
    expect(t.clip(id).background, const CanvasBackground.color('#112233'));

    await t.tap('background-kind-blur');
    expect(t.clip(id).background, const CanvasBackground.blur(40));
    var depth = await t.depth();
    await t.dragSlider('background-blur');
    expect(t.clip(id).background!.blur, greaterThan(40));
    expect(await t.depth(), depth + 1);

    depth = await t.depth();
    final blur = t.clip(id).background;
    await t.tap('background-everywhere');
    expect(t.state.background, blur);
    expect(t.clip(id).background, isNull);
    expect(await t.depth(), depth + 1);

    unawaited(t.ctrl.setBackground(CanvasBackground.black, clipIds: [id]));
    await tester.pumpAndSettle();
    await t.tap('background-use-project');
    expect(t.clip(id).background, isNull);

    _ui(t).closeBackground();
    await tester.pumpAndSettle();
    expect(t.key('background-panel'), findsNothing);

    // From the title bar: the whole project.
    await t.tap('canvas-menu');
    await t.tap('canvas-menu-background');
    await t.tap('background-kind-color');
    expect(t.state.background, CanvasBackground.black);
    expect(t.clip(id).background, isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(t.key('background-panel'), findsNothing);
    await t.close();
  });

  testWidgets('phone: speed sheet, background sheet, fade mode', (
    tester,
  ) async {
    final t = await _T.open(tester, phone: true);
    final id = t.main.firstWhere((c) => c.hasAudio).id;
    await t.select([id]);
    await t.tap('mobile-speed');
    await t.tap('speed-preset-2');
    expect(t.clip(id).speed, 2);
    expect(tester.takeException(), isNull);
    await t.tap('inspector-tab-audio');
    expect(t.key('fade-drag'), findsOneWidget);
    _ui(t).setFadeDrag(true);
    await tester.pumpAndSettle();
    await t.select([]);
    expect(
      t.c.read(inspectorUiProvider(t.folder)).fadeDrag,
      isFalse,
      reason: 'another selection ends the mode',
    );
    _ui(t).closeSheet();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      t.key('mobile-background'),
      80,
      scrollable: find
          .ancestor(
            of: t.key('mobile-media'),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await t.tap('mobile-background');
    expect(t.key('background-panel'), findsOneWidget);
    await t.tap('background-color-#FFFFFF');
    expect(t.state.background, const CanvasBackground.color('#FFFFFF'));
    expect(tester.takeException(), isNull);
    await t.close();
  });
}

InspectorUiController _ui(_T t) =>
    t.c.read(inspectorUiProvider(t.folder).notifier);
