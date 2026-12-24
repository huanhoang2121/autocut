// F-064 on the fake engine: layout geometry, layout mode, keys, presets.

import 'dart:async';

import 'package:autocut/app.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/domain/canvas_background.dart';
import 'package:autocut/features/editor/domain/clip_transform.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:autocut/features/region_layout/application/region_layout_controller.dart';
import 'package:autocut/features/region_layout/domain/region_layout.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';

const _src = Size(1920, 1080), _canvas = Size(1080, 1920);

RegionLayer _region(String id, CropRect src, {Rect? box}) => RegionLayer(
  id: id,
  name: id,
  src: src,
  box: box ?? const Rect.fromLTWH(0, 0, 1, 1),
);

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

Future<int> _undoDepth(ProviderContainer c, String folder) async {
  final s = _state(c, folder);
  final ctrl = c.read(editorControllerProvider(folder).notifier);
  return (await ctrl.engine.getHistory(s.handle))['depth'] as int;
}

Future<TimelineClip> _openLayout(
  WidgetTester tester,
  ProviderContainer c,
  String f,
) async {
  final first = _state(c, f).timeline.trackById('t_main')!.clips.first;
  c.read(editorControllerProvider(f).notifier).select({first.id});
  await tester.pumpAndSettle();
  final open = find.byKey(const ValueKey('layout-open'));
  await tester.ensureVisible(open);
  await tester.tap(open);
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('layout-stage')), findsOneWidget);
  return first;
}

Future<void> _tap(WidgetTester tester, String key) async {
  final w = find.byKey(ValueKey(key));
  await tester.ensureVisible(w);
  await tester.pumpAndSettle();
  await tester.tap(w);
  await tester.pumpAndSettle();
}

/// Drags on the source pane, in fractions of it.
Future<void> _dragSource(WidgetTester tester, Offset from, Offset to) async {
  final r = tester.getRect(find.byKey(const ValueKey('layout-source')));
  Offset at(Offset p) => r.topLeft + Offset(p.dx * r.width, p.dy * r.height);
  final g = await tester.startGesture(at(from));
  for (var i = 1; i <= 8; i++) {
    await g.moveTo(at(Offset.lerp(from, to, i / 8)!));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await g.up();
  await tester.pumpAndSettle();
}

void main() {
  test('templates fill the canvas, make and hide regions', () {
    RegionLayer make(CropRect s, int n) => _region('n$n', s);
    final two = LayoutTemplate.split12.apply(
      [_region('game', CropRect.full), _region('face', CropRect.full)],
      _src,
      _canvas,
      make: make,
    );
    // Bottom first; the top layer goes to the first slot.
    expect([for (final r in two) r.id], ['game', 'face']);
    expect(two.last.box.height * 1920, closeTo(640, 1e-6));
    expect(two.first.box.height * 1920, closeTo(1280, 1e-6));
    expect(two.every((r) => r.fit == RegionFit.fill), isTrue);

    final made = LayoutTemplate.sideBySide.apply(
      const [],
      _src,
      _canvas,
      make: make,
    );
    expect(made.last.src.x, 0);
    expect(made.first.src.x, 0.5);
    expect(made.last.box.height * 1920, closeTo(607.5, 1e-6));
    expect(made.first.box.right, closeTo(1, 1e-9));

    final one = LayoutTemplate.full.apply(two, _src, _canvas, make: make);
    expect([for (final r in one) r.hidden], [true, false]);

    // The small picture keeps the shape of its region.
    final pip = LayoutTemplate.pip.apply(
      [_region('a', CropRect.full), _region('b', const CropRect(0, 0, .3, .3))],
      _src,
      _canvas,
      make: make,
    );
    final b = pip.last.box;
    expect(b.width * 1080 / (b.height * 1920), closeTo(16 / 9, 1e-6));
    expect(b.left * 1080, closeTo(40, 1e-6));
  });

  test('refit, ratio and free place', () {
    final r = _region(
      'a',
      const CropRect(0, 0, 0.5, 1),
      box: const Rect.fromLTWH(0.25, 0.25, 0.5, 0.5),
    ).refit(_src, _canvas);
    expect(r.box.center, const Offset(0.5, 0.5));
    expect(
      r.box.width * 1080 / (r.box.height * 1920),
      closeTo(960 / 1080, 1e-9),
    );
    final sq = withRatio(CropRect.full, 1, _src);
    expect(sq.w * 1920, closeTo(1080, 1e-6));
    expect(sq.x + sq.w / 2, closeTo(0.5, 1e-9));
    final tiny = withRatio(const CropRect(0.95, 0.95, .05, .05), 9 / 16, _src);
    expect(tiny.w, greaterThanOrEqualTo(CropRect.minSide - 1e-9));
    expect(tiny.y + tiny.h, lessThanOrEqualTo(1 + 1e-9));

    final p1 = freePlace(CropRect.full, const [], _src, _canvas);
    expect(p1.width, 1);
    expect(p1.center.dy, closeTo(0.5, 1e-9));
    final p2 = freePlace(
      CropRect.full,
      [_region('a', CropRect.full, box: p1)],
      _src,
      _canvas,
    );
    expect(p2.overlaps(p1.deflate(1e-6)), isFalse);
  });

  test('presets survive json; damaged regions fall back', () {
    final p = LayoutPreset(
      id: 'p1',
      name: 'Hai cam',
      creator: 'PewPew',
      canvas: _canvas,
      source: _src,
      regions: [_region('a', const CropRect(.1, .2, .3, .4))],
    );
    final q = LayoutPreset.fromJson(p.toJson());
    expect(q.toJson(), p.toJson());
    final r = LayoutPreset.fromJson(
      p
          .copyWith(
            behind: (
              background: null,
              picture: (name: 'nen.png', fingerprint: 'f1'),
            ),
          )
          .toJson(),
    );
    expect(r.picture, (name: 'nen.png', fingerprint: 'f1'));
    expect(r.background, isNull);
    expect(RegionLayer.listFrom({'regions': 'x'}), isEmpty);
  });

  testWidgets('draw, move, template, keys, undo; Delete spares the clip', (
    tester,
  ) async {
    final (c, f) = await _open(tester);
    final clip = await _openLayout(tester, c, f);
    List<RegionLayer> regions() => _clip(c, f, clip.id).regions;
    expect(find.byKey(const ValueKey('layout-panel')), findsOneWidget);

    var depth = await _undoDepth(c, f);
    await _dragSource(tester, const Offset(.1, .1), const Offset(.5, .6));
    expect(regions(), hasLength(1));
    expect(regions().single.name, 'Vùng 1');
    expect(regions().single.src.w, closeTo(0.4, 0.03));
    expect(await _undoDepth(c, f), depth + 1);

    // Too small: nothing happens.
    await _dragSource(tester, const Offset(.8, .8), const Offset(.82, .82));
    expect(regions(), hasLength(1));

    // Moving = one undo step, same size.
    depth = await _undoDepth(c, f);
    final before = regions().single.src;
    await _dragSource(tester, const Offset(.3, .35), const Offset(.5, .45));
    expect(regions().single.src.x, closeTo(before.x + 0.2, 0.03));
    expect(regions().single.src.w, closeTo(before.w, 1e-6));
    expect(await _undoDepth(c, f), depth + 1);

    await _tap(tester, 'layout-template-split11');
    expect(regions(), hasLength(2));
    expect(regions().last.box.height, 0.5);

    await _tap(tester, 'layout-swap');
    expect(regions().last.name, 'Vùng 2');

    // Arrow keys nudge by one canvas pixel, H hides, Delete removes.
    final top = regions().last;
    c.read(layoutEditProvider(f).notifier).select(top.id);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(regions().last.box.top - top.box.top, closeTo(1 / 1920, 1e-9));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyH);
    await tester.pumpAndSettle();
    expect(regions().last.hidden, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    expect(regions(), hasLength(1));
    expect(_state(c, f).timeline.clipById(clip.id), isNotNull);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('layout-stage')), findsNothing);
    expect(find.text('1 vùng'), findsOneWidget);
    await _teardown(tester);
  });

  test('typed sides keep the ratio and stay inside the source', () {
    final a = withSide(const CropRect(.5, .5, .2, .2), 1, _src, w: 1920);
    expect(a.w * 1920, closeTo(1080, 1e-6));
    expect(a.h, closeTo(1, 1e-9));
    final b = withSide(a, 16 / 9, _src, h: 10);
    expect(b.h, closeTo(CropRect.minSide, 1e-9));
    expect(b.w * 1920 / (b.h * 1080), closeTo(16 / 9, 1e-6));
  });

  testWidgets('swap keeps the small picture in its corner; follows the '
      'playhead; a held arrow is one undo step', (tester) async {
    final (c, f) = await _open(tester);
    final clip = await _openLayout(tester, c, f);
    final ctrl = c.read(layoutEditProvider(f).notifier);
    List<RegionLayer> regions() => _clip(c, f, clip.id).regions;
    unawaited(
      ctrl.commit([
        _region('r_1', const CropRect(.4, 0, .3, 1)),
        _region('r_2', const CropRect(0, 0, .3, .3)),
      ]),
    );
    await tester.pumpAndSettle();
    await _tap(tester, 'layout-template-pip');
    expect(regions().last.box.top * 1920, closeTo(40, 1e-6));
    await _tap(tester, 'layout-swap');
    expect(regions().last.id, 'r_1');
    expect(regions().last.box.top * 1920, closeTo(40, 1e-6));
    expect(regions().last.box.left * 1080, closeTo(40, 1e-6));

    ctrl.select('r_1');
    await tester.pumpAndSettle();
    final depth = await _undoDepth(c, f);
    final top = regions().last.box.top;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowDown);
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(regions().last.box.top - top, closeTo(5 / 1920, 1e-9));
    expect(await _undoDepth(c, f), depth + 1);

    // Another clip under the playhead: that one is arranged.
    final editor = c.read(editorControllerProvider(f).notifier);
    final other = _state(
      c,
      f,
    ).timeline.trackById('t_main')!.clips.firstWhere((x) => x.id != clip.id);
    editor.setPlayhead(other.startFl);
    await tester.pumpAndSettle();
    expect(c.read(layoutEditProvider(f)).clipId, other.id);

    // Split: the half that is shown is the one being arranged.
    final now = _clip(c, f, clip.id);
    editor.setPlayhead(now.startFl);
    await tester.pumpAndSettle();
    expect(c.read(layoutEditProvider(f)).clipId, clip.id);
    editor.setPlayhead(now.startFl + (now.endFl - now.startFl) ~/ 2);
    unawaited(editor.splitAtPlayhead());
    await tester.pumpAndSettle();
    final at = _state(c, f);
    expect(
      c.read(layoutEditProvider(f)).clipId,
      at.timeline.trackById('t_main')!.clipAt(at.playheadFl)!.id,
    );
    expect(c.read(layoutEditProvider(f)).clipId, isNot(clip.id));
    await _teardown(tester);
  });

  testWidgets('five regions at most; ratio lock; copy to other clips', (
    tester,
  ) async {
    final (c, f) = await _open(tester);
    final clip = await _openLayout(tester, c, f);
    List<RegionLayer> regions() => _clip(c, f, clip.id).regions;
    final ctrl = c.read(layoutEditProvider(f).notifier);
    unawaited(ctrl.applyTemplate(LayoutTemplate.full, (n) => 'V$n'));
    await tester.pumpAndSettle();
    await _tap(tester, 'layout-ratio-1:1');
    final s = regions().single.src;
    expect(
      s.w * clip.sourceSize.width,
      closeTo(s.h * clip.sourceSize.height, 1),
    );
    for (var i = 0; i < 6; i++) {
      unawaited(ctrl.duplicate(regions().first.id));
      await tester.pumpAndSettle();
    }
    expect(regions(), hasLength(5));
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(const ValueKey('layout-draw')))
          .onPressed,
      isNull,
    );
    final others = [
      for (final x in _state(c, f).timeline.trackById('t_main')!.clips)
        if (x.id != clip.id) x,
    ];
    expect(others, isNotEmpty);
    await _tap(tester, 'layout-copy-main');
    for (final o in others) {
      expect(_clip(c, f, o.id).regions, hasLength(5));
    }
    await _tap(tester, 'layout-clear');
    expect(regions(), isEmpty);
    await _teardown(tester);
  });

  testWidgets('a cropped clip asks first; the crop becomes region 1', (
    tester,
  ) async {
    final (c, f) = await _open(tester);
    final first = _state(c, f).timeline.trackById('t_main')!.clips.first;
    const crop = CropRect(0.25, 0, 0.5, 1);
    unawaited(
      c.read(editorControllerProvider(f).notifier).execute({
        'cmd': 'clip.set_crop',
        'clipId': first.id,
        'rect': crop.toJson(),
      }),
    );
    c.read(editorControllerProvider(f).notifier).select({first.id});
    await tester.pumpAndSettle();
    await _tap(tester, 'layout-open');
    expect(find.byKey(const ValueKey('layout-stage')), findsNothing);
    await _tap(tester, 'layout-replace-ok');
    final now = _clip(c, f, first.id);
    expect(now.regions.single.src, crop);
    expect(now.transform.crop, isNull);
    await _teardown(tester);
  });

  testWidgets('save a preset, reuse it on another clip, rename clash', (
    tester,
  ) async {
    final (c, f) = await _open(tester);
    final clip = await _openLayout(tester, c, f);
    await _tap(tester, 'layout-template-split12');
    const blur = CanvasBackground.blur(25);
    unawaited(
      c
          .read(editorControllerProvider(f).notifier)
          .setBackground(blur, clipIds: [clip.id]),
    );
    await tester.pumpAndSettle();
    await _tap(tester, 'layout-preset-save');
    await tester.enterText(
      find.byKey(const ValueKey('layout-preset-name')),
      'Live tối',
    );
    await tester.enterText(
      find.byKey(const ValueKey('layout-preset-creator')),
      'PewPew',
    );
    await _tap(tester, 'layout-preset-ok');
    expect(c.read(layoutPresetsProvider).single.creator, 'PewPew');
    expect(
      c.read(layoutPresetsProvider.notifier).taken('live TỐI', 'PewPew'),
      isTrue,
    );
    await _tap(tester, 'layout-done');

    final other = _state(
      c,
      f,
    ).timeline.trackById('t_main')!.clips.firstWhere((x) => x.id != clip.id);
    c.read(layoutEditProvider(f).notifier).open(other);
    await tester.pumpAndSettle();
    final depth = await _undoDepth(c, f);
    await _tap(tester, 'layout-preset-Live tối');
    // The background comes with it, in the same step (F-004 8).
    expect(_clip(c, f, other.id).background, blur);
    expect(await _undoDepth(c, f), depth + 1);
    final a = _clip(c, f, clip.id).regions, b = _clip(c, f, other.id).regions;
    expect([for (final r in b) r.box], [for (final r in a) r.box]);
    expect(b.first.id, isNot(a.first.id));
    await _teardown(tester);
  });

  testWidgets('phone: one picture at a time, panel below', (tester) async {
    final (c, f) = await _open(
      tester,
      size: const Size(390, 844),
      sampleKey: 'add-sample-10-mobile',
    );
    final first = _state(c, f).timeline.trackById('t_main')!.clips.first;
    c.read(layoutEditProvider(f).notifier).open(first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('layout-source')), findsOneWidget);
    expect(find.byKey(const ValueKey('layout-canvas')), findsNothing);
    expect(find.byKey(const ValueKey('layout-panel')), findsOneWidget);
    await _teardown(tester);
  });
}
