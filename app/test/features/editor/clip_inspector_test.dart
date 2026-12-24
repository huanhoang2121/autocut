// FE-7 on the fake engine: clip inspector (F-013 / F-014), transform box on
// the fake preview, crop mode, context menu, split error text, phone sheet.

import 'package:autocut/app.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:autocut/features/editor/presentation/timeline/timeline_view.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';

Future<(ProviderContainer, String)> _open(
  WidgetTester tester, {
  Size size = const Size(1440, 900),
  String sampleKey = 'add-sample-10',
}) async {
  tester.view.physicalSize = size;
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
  final folder = tester
      .widget<EditorScreen>(find.byType(EditorScreen))
      .projectId;
  final add = find.byKey(ValueKey(sampleKey));
  await tester.ensureVisible(add);
  await tester.pumpAndSettle();
  await tester.tap(add);
  await tester.pumpAndSettle();
  return (c, folder);
}

Future<void> _teardown(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

EditorState _state(ProviderContainer c, String folder) =>
    c.read(editorControllerProvider(folder)).requireValue;

TimelineClip _clip(ProviderContainer c, String folder, String id) =>
    _state(c, folder).timeline.clipById(id)!;

/// Centre of clip [id] on the timeline canvas, in global coordinates.
Offset _clipCenter(
  WidgetTester tester,
  ProviderContainer c,
  String f,
  String id,
) {
  final canvas = find.byKey(const ValueKey('timeline-canvas'));
  final origin = tester.getTopLeft(canvas);
  final vp = tester
      .state<TimelineViewState>(find.byType(TimelineView))
      .viewport!;
  final clip = _clip(c, f, id);
  final lanes = _state(c, f).timeline.tracks;
  // Main track is the first lane in a samples-only project.
  final y = clip.kind == 'audio' && lanes.first.kind == TrackKind.main
      ? 112 + 28.0
      : 60.0;
  return origin + Offset((vp.xOf(clip.startFl) + vp.xOf(clip.endFl)) / 2, y);
}

Future<void> _enter(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(ValueKey(key)), text);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
}

Future<int> _undoDepth(ProviderContainer c, String folder) async {
  final s = _state(c, folder);
  final ctrl = c.read(editorControllerProvider(folder).notifier);
  return (await ctrl.engine.getHistory(s.handle))['depth'] as int;
}

void main() {
  testWidgets('audio tab: volume field/dB, slider = 1 undo, mute, detach', (
    tester,
  ) async {
    final (c, f) = await _open(tester);
    final first = _state(c, f).timeline.trackById('t_main')!.clips.first;
    await tester.tapAt(_clipCenter(tester, c, f, first.id));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('clip-inspector')), findsOneWidget);
    expect(find.text('Clip video · Track chính'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('inspector-tab-audio')));
    await tester.pumpAndSettle();
    await _enter(tester, 'volume-field', '70');
    expect(_clip(c, f, first.id).volume, closeTo(0.7, 1e-9));
    // +12 dB is the 400% maximum (F-014 m1).
    await _enter(tester, 'volume-db-field', '+12,0');
    expect(_clip(c, f, first.id).volume, closeTo(3.98, 0.01));
    await _enter(tester, 'volume-field', '70');

    // Dragging the slider through many values = one undo step (F-006 5).
    final before = await _undoDepth(c, f);
    final slider = find.byKey(const ValueKey('volume-slider'));
    final g = await tester.startGesture(tester.getCenter(slider));
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(-8, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(await _undoDepth(c, f), before + 1);
    expect(_clip(c, f, first.id).volume, isNot(closeTo(0.7, 1e-6)));
    await tester.tap(find.byKey(const ValueKey('editor-undo')));
    await tester.pumpAndSettle();
    expect(_clip(c, f, first.id).volume, closeTo(0.7, 1e-9));

    await tester.tap(find.byKey(const ValueKey('mute-switch')));
    await tester.pumpAndSettle();
    expect(_clip(c, f, first.id).muted, isTrue);
    expect(find.text('Bật lại vẫn giữ 70%'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('mute-switch')));
    await tester.pumpAndSettle();
    expect(_clip(c, f, first.id).volume, closeTo(0.7, 1e-9));

    // The fades (F-021) push it below the fold.
    await tester.ensureVisible(find.byKey(const ValueKey('detach-audio')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('detach-audio')));
    await tester.pumpAndSettle();
    final s = _state(c, f);
    expect(_clip(c, f, first.id).audioDetached, isTrue);
    final detached = s.timeline.clipById(s.selection.single)!;
    expect(detached.kind, 'audio');
    expect(detached.detachedFrom, first.id);
    expect(detached.startFl, first.startFl);
    expect(detached.durationFl, first.durationFl);
    await _teardown(tester);
  });

  testWidgets('picture tab: scale, rotate x4, flip, apply to track, reset', (
    tester,
  ) async {
    final (c, f) = await _open(tester);
    final main = _state(c, f).timeline.trackById('t_main')!.clips;
    await tester.tapAt(_clipCenter(tester, c, f, main.first.id));
    await tester.pumpAndSettle();

    await _enter(tester, 'scale-field', '160');
    expect(_clip(c, f, main.first.id).transform.scale, closeTo(1.6, 1e-9));
    await _enter(tester, 'pos-y', '-120');
    expect(_clip(c, f, main.first.id).transform.y * 1920, closeTo(-120, 1e-6));
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const ValueKey('rotate-90')));
      await tester.pumpAndSettle();
      if (i == 0) {
        expect(_clip(c, f, main.first.id).transform.rotationDeg, 90);
      }
    }
    expect(_clip(c, f, main.first.id).transform.rotationDeg, 0);
    await tester.tap(find.byKey(const ValueKey('flip-h')));
    await tester.pumpAndSettle();
    expect(_clip(c, f, main.first.id).transform.flipH, isTrue);
    await tester.tap(find.byKey(const ValueKey('fit-fill')));
    await tester.pumpAndSettle();
    expect(_clip(c, f, main.first.id).transform.fill, isTrue);

    await tester.ensureVisible(find.byKey(const ValueKey('apply-main-track')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('apply-main-track')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Đã áp cho ${main.length - 1} clip'), findsOne);
    for (final other in main.skip(1)) {
      expect(_clip(c, f, other.id).transform.scale, closeTo(1.6, 1e-9));
    }

    await tester.ensureVisible(find.byKey(const ValueKey('transform-reset')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('transform-reset')));
    await tester.pumpAndSettle();
    final t = _clip(c, f, main.first.id).transform;
    expect(t.scale, 1);
    expect(t.flipH, isFalse);
    expect(t.fill, isTrue); // reset keeps fit/fill
    await _teardown(tester);
  });

  testWidgets('preview: drag moves the selected clip in one undo step; crop', (
    tester,
  ) async {
    final (c, f) = await _open(tester);
    final first = _state(c, f).timeline.trackById('t_main')!.clips.first;
    await tester.tapAt(_clipCenter(tester, c, f, first.id));
    await tester.pumpAndSettle();
    final before = await _undoDepth(c, f);
    final canvas = find.byKey(const ValueKey('preview-canvas'));
    final center = tester.getCenter(canvas);
    final g = await tester.startGesture(center + const Offset(0, 20));
    for (var i = 0; i < 8; i++) {
      await g.moveBy(const Offset(6, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.byKey(const ValueKey('preview-live-label')), findsOneWidget);
    await g.up();
    await tester.pumpAndSettle();
    expect(_clip(c, f, first.id).transform.x, greaterThan(0));
    expect(await _undoDepth(c, f), before + 1);

    // Crop 1:1 (F-013 4).
    await tester.tap(find.byKey(const ValueKey('crop-open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('crop-editor')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('crop-ratio-1:1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('crop-done')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('crop-editor')), findsNothing);
    final crop = _clip(c, f, first.id).transform.crop!;
    final src = first.sourceSize;
    expect(crop.w * src.width, closeTo(crop.h * src.height, 1));
    expect(find.text('1080 × 1080 px'), findsOneWidget);

    // Esc leaves crop mode without changes.
    await tester.tap(find.byKey(const ValueKey('crop-open')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('crop-ratio-16:9')));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('crop-editor')), findsNothing);
    expect(_clip(c, f, first.id).transform.crop, crop);
    await _teardown(tester);
  });

  testWidgets('context menu mutes; split near an edge says "Đoạn quá ngắn"', (
    tester,
  ) async {
    final (c, f) = await _open(tester);
    final first = _state(c, f).timeline.trackById('t_main')!.clips.first;
    await tester.tapAt(
      _clipCenter(tester, c, f, first.id),
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('clip-menu-mute')));
    await tester.pumpAndSettle();
    expect(_clip(c, f, first.id).muted, isTrue);

    final ctrl = c.read(editorControllerProvider(f).notifier);
    ctrl.select({first.id});
    ctrl.setPlayhead(first.startFl + 705600000 ~/ 20); // 0.05 s
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.pumpAndSettle();
    expect(find.text('Đoạn quá ngắn'), findsOneWidget);
    await _teardown(tester);
  });

  testWidgets('phone: clip toolbar opens the inspector sheet; ✕ closes', (
    tester,
  ) async {
    final (c, f) = await _open(
      tester,
      size: const Size(390, 844),
      sampleKey: 'add-sample-10-mobile',
    );
    final first = _state(c, f).timeline.trackById('t_main')!.clips.first;
    c.read(editorControllerProvider(f).notifier).select({first.id});
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mobile-volume')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('clip-inspector')), findsOneWidget);
    expect(find.byKey(const ValueKey('volume-slider')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('inspector-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('clip-inspector')), findsNothing);
    expect(_state(c, f).selection, isEmpty);
    await _teardown(tester);
  });
}
