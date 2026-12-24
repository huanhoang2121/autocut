import 'package:autocut/app.dart';
import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/application/playback_controller.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:autocut/features/editor/presentation/timeline/timeline_view.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';

/// Opens a new 9:16 project with 10 sample clips (every 4th = audio).
Future<(ProviderContainer, String)> _openWithSamples(
  WidgetTester tester,
) async {
  tester.view.physicalSize = const Size(1440, 900);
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
  await tester.tap(find.byKey(const ValueKey('add-sample-10')));
  await tester.pumpAndSettle();
  return (c, folder);
}

Future<void> _teardown(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

EditorState _state(ProviderContainer c, String folder) =>
    c.read(editorControllerProvider(folder)).requireValue;

void main() {
  testWidgets('samples appear; click selects; ctrl+click adds; Delete', (
    tester,
  ) async {
    final (c, folder) = await _openWithSamples(tester);
    final s = _state(c, folder);
    expect(s.timeline.clipCount, 10);
    final main = s.timeline.trackById('t_main')!;
    expect(main.clips, hasLength(8)); // 2 of 10 are audio

    final canvas = find.byKey(const ValueKey('timeline-canvas'));
    final origin = tester.getTopLeft(canvas);
    final vp = tester
        .state<TimelineViewState>(find.byType(TimelineView))
        .viewport!;
    Offset centerOf(String id) {
      final clip = _state(c, folder).timeline.clipById(id)!;
      final x = (vp.xOf(clip.startFl) + vp.xOf(clip.endFl)) / 2;
      return origin + Offset(x, 60);
    }

    await tester.tapAt(centerOf(main.clips[0].id));
    await tester.pumpAndSettle();
    expect(_state(c, folder).selection, {main.clips[0].id});

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.tapAt(centerOf(main.clips[1].id));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(_state(c, folder).selection, {main.clips[0].id, main.clips[1].id});
    expect(find.text('Đã chọn 2'), findsWidgets);

    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    expect(_state(c, folder).timeline.trackById('t_main')!.clips, hasLength(6));
    expect(_state(c, folder).canUndo, isTrue);

    await tester.tap(find.byKey(const ValueKey('editor-undo')));
    await tester.pumpAndSettle();
    expect(_state(c, folder).timeline.trackById('t_main')!.clips, hasLength(8));
    await _teardown(tester);
  });

  testWidgets('mouse drag moves a clip later on the main track', (
    tester,
  ) async {
    final (c, folder) = await _openWithSamples(tester);
    final main = _state(c, folder).timeline.trackById('t_main')!;
    final first = main.clips[0];
    final canvas = find.byKey(const ValueKey('timeline-canvas'));
    final origin = tester.getTopLeft(canvas);
    final vp = tester
        .state<TimelineViewState>(find.byType(TimelineView))
        .viewport!;
    final start = origin + Offset(vp.xOf(first.startFl) + 30, 60);
    // Drag past the third clip's midpoint.
    final target = main.clips[2];
    final dx = vp.xOf(target.endFl) - vp.xOf(first.startFl) - 10;
    final gesture = await tester.startGesture(
      start,
      kind: PointerDeviceKind.mouse,
    );
    for (var i = 1; i <= 10; i++) {
      await gesture.moveTo(start + Offset(dx * i / 10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    final order = _state(
      c,
      folder,
    ).timeline.trackById('t_main')!.clips.map((x) => x.id).toList();
    expect(order.indexOf(first.id), greaterThan(0));
    await _teardown(tester);
  });

  testWidgets('trim end edge shortens the clip', (tester) async {
    final (c, folder) = await _openWithSamples(tester);
    final first = _state(c, folder).timeline.trackById('t_main')!.clips[0];
    final canvas = find.byKey(const ValueKey('timeline-canvas'));
    final origin = tester.getTopLeft(canvas);
    final vp = tester
        .state<TimelineViewState>(find.byType(TimelineView))
        .viewport!;
    final edge = origin + Offset(vp.xOf(first.endFl) - 3, 60);
    final g = await tester.startGesture(edge, kind: PointerDeviceKind.mouse);
    for (var i = 1; i <= 5; i++) {
      await g.moveTo(edge + Offset(-12.0 * i, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    final after = _state(c, folder).timeline.clipById(first.id)!;
    expect(after.durationFl, lessThan(first.durationFl));
    await _teardown(tester);
  });

  testWidgets('the page turns when the playhead plays out of view', (
    tester,
  ) async {
    final (c, folder) = await _openWithSamples(tester);
    final state = tester.state<TimelineViewState>(find.byType(TimelineView));
    final width = tester
        .getSize(find.byKey(const ValueKey('timeline-canvas')))
        .width;
    final editor = c.read(editorControllerProvider(folder).notifier);
    int at(double x) => state.viewport!.flAt(x);

    // Not playing: moving the playhead leaves the view alone.
    editor.setPlayhead(at(width - 5));
    await tester.pump();
    editor.setPlayhead(at(width + 5));
    await tester.pump();
    expect(state.viewport!.scrollSeconds, 0);

    editor.setPlayhead(at(width - 5));
    await tester.pump();
    // The fake engine has no preview: only its state counts here.
    final playback = c.read(playbackControllerProvider(folder).notifier);
    playback.state = playback.state.copyWith(state: PlaybackState.playing);
    editor.setPlayhead(at(width + 5));
    await tester.pump();
    final x = state.viewport!.xOf(_state(c, folder).playheadFl);
    expect(state.viewport!.scrollSeconds, greaterThan(0));
    expect(x, closeTo(width * 0.1, 1));

    final seen = state.viewport!.scrollSeconds;
    editor.setPlayhead(at(-500));
    await tester.pump();
    final paged = state.viewport!.scrollSeconds;
    expect(paged, lessThan(seen)); // jumped back, e.g. to the start

    // Out of view already: stays where the user looks.
    playback.state = playback.state.copyWith(state: PlaybackState.paused);
    editor.setPlayhead(at(width * 3));
    await tester.pump();
    playback.state = playback.state.copyWith(state: PlaybackState.playing);
    editor.setPlayhead(at(width * 3 + 5));
    await tester.pump();
    expect(state.viewport!.scrollSeconds, paged);
    await _teardown(tester);
  });

  testWidgets('ctrl+wheel zooms, wheel scrolls, marquee selects', (
    tester,
  ) async {
    final (c, folder) = await _openWithSamples(tester);
    final state = tester.state<TimelineViewState>(find.byType(TimelineView));
    final canvas = find.byKey(const ValueKey('timeline-canvas'));
    final p0 = tester.getTopLeft(canvas) + const Offset(300, 60);
    final px0 = state.viewport!.pxPerSecond;

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendEventToBinding(
      const PointerScrollEvent(scrollDelta: Offset(0, -300))
          .copyWith(position: p0),
    );
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(state.viewport!.pxPerSecond, greaterThan(px0));

    await tester.sendEventToBinding(
      PointerScrollEvent(position: p0, scrollDelta: const Offset(0, 200)),
    );
    await tester.pump();
    expect(state.viewport!.scrollSeconds, greaterThan(0));

    // Back to fit, then marquee over the main track from empty space.
    state.zoomToFit();
    await tester.pumpAndSettle();
    final origin = tester.getTopLeft(canvas);
    final size = tester.getSize(canvas);
    // Start below the tracks (empty) and drag up across them.
    final g = await tester.startGesture(
      origin + Offset(size.width - 5, size.height - 5),
      kind: PointerDeviceKind.mouse,
    );
    await g.moveTo(origin + Offset(size.width - 40, size.height - 40));
    await tester.pump();
    await g.moveTo(origin + const Offset(2, 2));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect(_state(c, folder).selection.length, 10);
    await _teardown(tester);
  });

  testWidgets('200 sample clips load and timeline renders', (tester) async {
    final (c, folder) = await _openWithSamples(tester);
    await tester.tap(find.byKey(const ValueKey('add-sample-200')));
    await tester.pumpAndSettle();
    expect(_state(c, folder).timeline.clipCount, 210);
    final state = tester.state<TimelineViewState>(find.byType(TimelineView));
    state.zoomToFit();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('timeline-canvas')), findsOneWidget);
    await _teardown(tester);
  });
}
