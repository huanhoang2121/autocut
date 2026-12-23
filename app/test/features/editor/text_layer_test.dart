// Titles and fonts in the editor on the fake engine (F-015, F-074): adding a
// title, typing as one undo step, long flag, font picker (try, Esc, choose,
// search, missing Vietnamese), missing fonts of a project.

import 'dart:async';
import 'dart:io';

import 'package:autocut/app.dart';
import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/engine/fake_text.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/application/font_library.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:autocut/features/editor/presentation/text/font_picker.dart';
import 'package:autocut/features/editor/presentation/text/text_tab.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';

final _desktop = TargetPlatformVariant.only(TargetPlatform.windows);

Finder _key(String k) => find.byKey(ValueKey(k));

class _Editor {
  _Editor(this.tester, this.c, this.folder);

  final WidgetTester tester;
  final ProviderContainer c;
  final String folder;

  EditorState get state =>
      c.read(editorControllerProvider(folder)).requireValue;
  EditorController get ctrl =>
      c.read(editorControllerProvider(folder).notifier);
  List<TimelineClip> get titles => [
    for (final t in state.timeline.tracks)
      if (t.kind == TrackKind.text) ...t.clips,
  ];
  ClipText get text => titles.single.text!;
  Future<int> depth() async =>
      (await ctrl.engine.getHistory(state.handle))['depth']! as int;

  Future<void> openPicker() async {
    await tester.tap(_key('font-field'));
    await tester.pumpAndSettle();
    expect(find.byType(FontPicker), findsOneWidget);
  }

  Future<void> press(LogicalKeyboardKey k) async {
    await tester.sendKeyEvent(k);
    await tester.pumpAndSettle();
  }
}

Future<_Editor> _open(
  WidgetTester tester, {
  Size size = const Size(1440, 900),
  FakeEngineOptions? options,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final c = ProviderContainer(
    overrides: [
      ...tempAppOverrides(makeTempRoot()),
      if (options != null)
        engineProvider.overrideWith((ref) async {
          final engine = FakeEngine(options: options);
          ref.onDispose(engine.dispose);
          await engine.initialize(await ref.watch(engineConfigProvider.future));
          return engine;
        }),
    ],
  );
  addTearDown(c.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: c, child: const AutocutApp()),
  );
  await tester.pumpAndSettle();
  await tester.tap(_key('aspect-9:16'));
  await tester.pumpAndSettle();
  final folder = tester
      .widget<EditorScreen>(find.byType(EditorScreen))
      .projectId;
  return _Editor(tester, c, folder);
}

Future<_Editor> _withTitle(WidgetTester tester) async {
  final e = await _open(tester);
  await tester.tap(_key('add-title'));
  await tester.pumpAndSettle();
  return e;
}

Future<void> _teardown(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  testWidgets('add title: at the playhead, selected, field focused', (
    tester,
  ) async {
    final e = await _open(tester);
    e.ctrl.setPlayhead(Flicks.fromSeconds(2));
    await tester.tap(_key('add-title'));
    await tester.pumpAndSettle();
    expect(e.titles.single.startFl, Flicks.fromSeconds(2));
    expect(e.state.selection, {e.titles.single.id});
    final field = tester.widget<TextField>(_key('title-content'));
    expect(field.focusNode!.hasFocus, isTrue);
    expect(find.textContaining('Tiêu đề · Chữ 1'), findsOneWidget);

    unawaited(e.ctrl.undo());
    await tester.pumpAndSettle();
    expect(e.titles, isEmpty);
    await _teardown(tester);
  }, variant: _desktop);

  testWidgets('typing is live and one undo step per pause', (tester) async {
    final e = await _withTitle(tester);
    final before = await e.depth();
    for (final s in ['A', 'An', 'Anh', 'Anh chúc']) {
      await tester.enterText(_key('title-content'), s);
      await tester.pump(const Duration(milliseconds: 100));
      expect(e.text.content, s, reason: 'preview follows typing');
    }
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pumpAndSettle();
    expect(await e.depth(), before + 1);

    await tester.enterText(_key('title-content'), 'Anh chúc mừng');
    await tester.pump(const Duration(milliseconds: 100));
    // Undo in the middle of typing ends the step first.
    unawaited(e.ctrl.undo());
    await tester.pumpAndSettle();
    expect(e.text.content, 'Anh chúc');
    expect(
      tester.widget<TextField>(_key('title-content')).controller!.text,
      'Anh chúc',
    );
    unawaited(e.ctrl.undo());
    await tester.pumpAndSettle();
    expect(e.text.content, 'Nhập tiêu đề');
    await _teardown(tester);
  }, variant: _desktop);

  testWidgets('blank title is not sent and comes back on blur', (tester) async {
    final e = await _withTitle(tester);
    final before = await e.depth();
    await tester.enterText(_key('title-content'), '');
    await tester.pumpAndSettle();
    expect(find.text('Tiêu đề không được để trống'), findsOneWidget);
    expect(e.text.content, 'Nhập tiêu đề');
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(_key('title-content')).controller!.text,
      'Nhập tiêu đề',
    );
    expect(await e.depth(), before);
    await _teardown(tester);
  }, variant: _desktop);

  testWidgets('editing keys in the field do not touch the clip', (
    tester,
  ) async {
    final e = await _withTitle(tester);
    for (final k in [
      LogicalKeyboardKey.backspace,
      LogicalKeyboardKey.delete,
      LogicalKeyboardKey.keyS,
    ]) {
      await e.press(k);
    }
    expect(e.titles, hasLength(1));
    expect(e.state.selection, hasLength(1));
    await _teardown(tester);
  }, variant: _desktop);

  testWidgets('long title shows the flag until it is shortened', (
    tester,
  ) async {
    await _withTitle(tester);
    expect(_key('title-too-long'), findsNothing);
    await tester.enterText(_key('title-content'), 'chữ rất dài ' * 8);
    await tester.pumpAndSettle();
    expect(find.text('⇿ Chữ tiêu đề dài — nên rút gọn'), findsOneWidget);
    await tester.enterText(_key('title-content'), 'Ngắn');
    await tester.pumpAndSettle();
    expect(_key('title-too-long'), findsNothing);
    await _teardown(tester);
  }, variant: _desktop);

  test('at most two lines', () {
    const v = TextEditingValue(text: 'a\nb\nc\nd');
    expect(const TwoLineFormatter().formatEditUpdate(v, v).text, 'a\nb c d');
  });

  testWidgets('picker: arrows try, Esc restores without an undo step', (
    tester,
  ) async {
    final e = await _withTitle(tester);
    final before = await e.depth();
    await e.openPicker();
    await e.press(LogicalKeyboardKey.home);
    expect(e.text.font!.family, 'Baloo 2');
    await e.press(LogicalKeyboardKey.arrowDown);
    expect(e.text.font!.family, 'Paytone One');
    await e.press(LogicalKeyboardKey.escape);
    expect(find.byType(FontPicker), findsNothing);
    expect(e.text.font, isNull);
    expect(e.state.selection, isNotEmpty);
    expect(await e.depth(), before);
    await _teardown(tester);
  }, variant: _desktop);

  testWidgets('picker: hover tries, leaving the clip restores', (tester) async {
    final e = await _withTitle(tester);
    final before = await e.depth();
    await e.openPicker();
    await e.press(LogicalKeyboardKey.home);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(_key('font-row-bundled:Oswald')));
    await tester.pump(const Duration(milliseconds: 60));
    expect(e.text.font!.family, 'Baloo 2');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(e.text.font!.family, 'Oswald');
    e.ctrl.clearSelection();
    await tester.pumpAndSettle();
    expect(e.text.font, isNull);
    expect(await e.depth(), before);
    await mouse.removePointer();
    await _teardown(tester);
  }, variant: _desktop);

  testWidgets('picker: choosing is exactly one undo step', (tester) async {
    final e = await _withTitle(tester);
    final before = await e.depth();
    await e.openPicker();
    await tester.enterText(_key('font-search'), 'anton');
    await tester.pumpAndSettle();
    expect(_key('font-row-bundled:Lora'), findsNothing);
    await e.press(LogicalKeyboardKey.arrowDown);
    await e.press(LogicalKeyboardKey.enter);
    expect(find.byType(FontPicker), findsNothing);
    expect(e.text.font!.family, 'Anton');
    // Anton only has 400: nearest weight, and the user is told.
    expect(e.text.font!.weight, 400);
    expect(find.textContaining('Đã đổi độ đậm 700 → 400'), findsOneWidget);
    expect(await e.depth(), before + 1);
    final weight = tester.widget<DropdownButton<int>>(_key('font-weight'));
    expect(weight.items, hasLength(1));
    expect(weight.onChanged, isNull);
    unawaited(e.ctrl.undo());
    await tester.pumpAndSettle();
    expect(e.text.font, isNull);
    await _teardown(tester);
  }, variant: _desktop);

  testWidgets('picker: finds fonts installed while the app is open', (
    tester,
  ) async {
    final machine = [...fakeSystemFonts];
    final e = await _open(
      tester,
      options: FakeEngineOptions(systemFonts: machine),
    );
    await tester.tap(_key('add-title'));
    await tester.pumpAndSettle();
    Future<bool> listed(String family) async {
      await tester.enterText(_key('font-search'), family);
      await tester.pumpAndSettle();
      return _key('font-row-system:$family').evaluate().isNotEmpty;
    }

    await e.openPicker();
    expect(await listed('New One'), isFalse);
    // The button.
    machine.add(fakeSystemFont('New One'));
    await tester.enterText(_key('font-search'), fakeSystemFonts.first.family);
    await tester.pumpAndSettle();
    await tester.tap(_key('font-rescan'));
    await tester.pumpAndSettle();
    expect(await listed('New One'), isTrue);
    await e.press(LogicalKeyboardKey.escape);
    // Opening again.
    machine.add(fakeSystemFont('New Two'));
    await e.openPicker();
    expect(await listed('New Two'), isTrue);
    // The font being tried is still the current row after a rescan.
    await e.press(LogicalKeyboardKey.arrowDown);
    await tester.tap(_key('font-rescan'));
    await tester.pumpAndSettle();
    await e.press(LogicalKeyboardKey.enter);
    expect(e.text.font!.family, 'New Two');
    await _teardown(tester);
  }, variant: _desktop);

  testWidgets('picker: search without result can be cleared', (tester) async {
    final e = await _withTitle(tester);
    await e.openPicker();
    await tester.enterText(_key('font-search'), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Không có font nào tên “zzz”'), findsOneWidget);
    await tester.tap(_key('font-clear-search'));
    await tester.pumpAndSettle();
    expect(_key('font-list'), findsOneWidget);
    await _teardown(tester);
  }, variant: _desktop);

  testWidgets('picker: font without Vietnamese asks first', (tester) async {
    final e = await _withTitle(tester);
    final before = await e.depth();
    await e.openPicker();
    await tester.enterText(_key('font-search'), 'display');
    await tester.pumpAndSettle();
    expect(find.text('Ă! Thiếu dấu'), findsOneWidget);
    final row = _key('font-row-system:Fake Display');
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(_key('missing-glyph-other'));
    await tester.pumpAndSettle();
    expect(find.byType(FontPicker), findsOneWidget);
    expect(await e.depth(), before);

    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(_key('missing-glyph-use'));
    await tester.pumpAndSettle();
    expect(e.text.font!.family, 'Fake Display');
    expect(e.text.font!.source, FontSource.system);
    expect(_key('font-no-vietnamese'), findsOneWidget);
    expect(await e.depth(), before + 1);
    await _teardown(tester);
  }, variant: _desktop);

  testWidgets('weights are the ones the font has', (tester) async {
    final e = await _withTitle(tester);
    final before = await e.depth();
    await tester.tap(_key('font-weight'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đen · 900').last);
    await tester.pumpAndSettle();
    expect(e.text.font!.weight, 900);
    expect(await e.depth(), before + 1);
    await _teardown(tester);
  }, variant: _desktop);

  testWidgets('project with a missing font: notice, badge, view', (
    tester,
  ) async {
    final e = await _open(tester);
    // Reloads run on a timer: pump instead of awaiting.
    final added = e.ctrl.execute({
      'cmd': 'text.add',
      'content': 'Phượng',
      'atFl': Flicks.fromSeconds(1),
      'font': const FontRef(
        family: 'Gone Font',
        weight: 700,
        source: FontSource.system,
      ).toJson(),
    });
    await tester.pumpAndSettle();
    expect(await added, isNotNull);
    await tester.tap(_key('editor-back'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    // Double-click opens a project on desktop.
    await tester.tap(_key('project-card-${e.folder}'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(_key('project-card-${e.folder}'));
    await tester.pumpAndSettle();

    expect(find.byType(EditorScreen), findsOneWidget);
    expect(_key('missing-fonts-notice'), findsOneWidget);
    expect(find.textContaining('Gone Font — 1 lớp chữ'), findsOneWidget);
    expect(e.text.fontReplaced, isTrue);
    await tester.tap(_key('missing-fonts-view'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    expect(e.state.playheadFl, Flicks.fromSeconds(1));
    expect(_key('font-replaced'), findsOneWidget);
    await tester.tap(_key('missing-fonts-close'));
    await tester.pumpAndSettle();
    expect(_key('missing-fonts-notice'), findsNothing);
    await _teardown(tester);
  }, variant: _desktop);

  testWidgets('phone: add from the toolbar, tap tries, Huỷ restores', (
    tester,
  ) async {
    final e = await _open(tester, size: const Size(390, 844));
    await tester.ensureVisible(_key('mobile-add-title'));
    await tester.pumpAndSettle();
    await tester.tap(_key('mobile-add-title'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final before = await e.depth();
    await tester.ensureVisible(_key('font-field'));
    await tester.pumpAndSettle();
    await e.openPicker();
    await tester.enterText(_key('font-search'), 'lora');
    await tester.pumpAndSettle();
    await tester.tap(_key('font-row-bundled:Lora'));
    await tester.pumpAndSettle();
    expect(e.text.font!.family, 'Lora');
    expect(find.byType(FontPicker), findsOneWidget);
    await tester.tap(_key('font-picker-back'));
    await tester.pumpAndSettle();
    expect(e.text.font, isNull);
    expect(await e.depth(), before);
    await _teardown(tester);
  });

  test('nearest weight prefers the bolder one', () {
    final f = fakeSystemFont('X', weights: [400, 600]);
    expect(f.nearestWeight(500), 600);
    expect(f.nearestWeight(900), 600);
    expect(f.nearestWeight(100), 400);
  });

  test('Arial is not Arial Narrow', () {
    FontFaceInfo face(String style, int weight) =>
        FontFaceInfo(path: '$style.ttf', weight: weight, style: style);
    final f = FontFamilyInfo(
      family: 'Arial',
      source: FontSource.system,
      faces: [
        face('Narrow', 400),
        face('Narrow Bold', 700),
        face('Regular', 400),
        face('Bold', 700),
      ],
    );
    expect(f.refFor(400).path, 'Regular.ttf');
    expect(f.refFor(700).path, 'Bold.ttf');
  });

  test('preview fonts load two at a time, newest first', () async {
    final started = <String>[];
    final gates = <Completer<void>>[];
    final loader = FontPreviewLoader(
      load: (path, alias) {
        started.add(path);
        gates.add(Completer<void>());
        return gates.last.future;
      },
    );
    final dir = makeTempRoot();
    FontFamilyInfo font(int i) {
      final path = '${dir.path}/$i.ttf';
      return FontFamilyInfo(
        family: '$i',
        source: FontSource.system,
        faces: [FontFaceInfo(path: path, weight: 400)],
      );
    }

    final fonts = List.generate(5, font);
    for (var i = 0; i < 5; i++) {
      File('${dir.path}/$i.ttf').writeAsStringSync('x');
    }
    final results = [for (final f in fonts) loader.request(f, 400)];
    loader.cancel(fonts[3], 400); // scrolled away before its turn
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(started, hasLength(2));
    gates[0].complete();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(started.last, endsWith('4.ttf'));
    gates[1].complete();
    gates[2].complete();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    gates[3].complete();
    final done = await Future.wait(results);
    expect(done[3], isNull);
    expect(done.where((f) => f != null), hasLength(4));
    expect(loader.peek(fonts[0], 400), isNotNull);
  });
}
