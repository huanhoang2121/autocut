// Automatic captions in the editor (F-036), on the fake engine.

import 'dart:convert';
import 'dart:io';

import 'package:autocut/app.dart';
import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/platform/media_picker.dart';
import 'package:autocut/core/platform/system_shell.dart';
import 'package:autocut/features/captions/application/captions_controller.dart';
import 'package:autocut/features/captions/presentation/caption_actions.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

class _Shell implements SystemShell {
  _Shell(this.folder);
  final String folder;
  @override
  Future<String?> pickFolder({String? initial, String? title}) async => folder;
  @override
  Future<void> openFile(String path) async {}
  @override
  Future<void> revealInFolder(String path) async {}
  @override
  int? freeBytes(String dir) => 1 << 40;
  @override
  void keepAwake(bool on) {}
  @override
  String defaultExportFolder() => folder;
}

class _App {
  _App(this.tester, this.c, this.folder, this.out, this.picker);
  final WidgetTester tester;
  final ProviderContainer c;
  final String folder;
  final Directory out;
  final FakeMediaPicker picker;

  EditorState get s => c.read(editorControllerProvider(folder)).requireValue;
  EditorController get ctrl =>
      c.read(editorControllerProvider(folder).notifier);
  List<TimelineClip> get caps => s.timeline.captions;
  List<String> get texts => [for (final x in caps) x.text!.content];
  CaptionJob get job => c.read(captionJobProvider(folder));

  Future<void> tap(String key) async {
    final f = find.byKey(ValueKey(key));
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> keys(LogicalKeyboardKey key, {bool shift = false}) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(key);
    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  /// Runs the recognition from the dialog to its end.
  Future<void> generate() async {
    await keys(LogicalKeyboardKey.keyT, shift: true);
    await tester.tap(find.byKey(const ValueKey('captions-do')));
    await finish();
  }

  Future<void> finish() async {
    await tester.pump();
    for (var i = 0; job.running && i < 200; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(job.running, isFalse);
    await tester.pumpAndSettle();
  }

  Finder field(int i) => find.byKey(ValueKey('caption-text-${caps[i].id}'));
}

Future<_App> _open(WidgetTester tester, {String? missing}) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final root = makeTempRoot();
  final out = Directory(p.join(root.path, 'out'))..createSync();
  final picker = FakeMediaPicker();
  final engine = FakeEngine(
    options: FakeEngineOptions(
      persistToDisk: true,
      asrDuration: const Duration(milliseconds: 400),
      asrMissing: missing,
    ),
  );
  final c = ProviderContainer(
    overrides: [
      ...tempAppOverrides(root),
      systemShellProvider.overrideWithValue(_Shell(out.path)),
      mediaPickerProvider.overrideWithValue(picker),
      engineProvider.overrideWith((ref) async {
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
  await tester.tap(find.byKey(const ValueKey('aspect-9:16')));
  await tester.pumpAndSettle();
  final folder = tester
      .widget<EditorScreen>(find.byType(EditorScreen))
      .projectId;
  await tester.tap(find.byKey(const ValueKey('add-sample-10')));
  await tester.pumpAndSettle();
  return _App(tester, c, folder, out, picker);
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 6));
}

void main() {
  test('caption times', () {
    expect(captionTime(Flicks.fromSeconds(83.45)), '1:23.450');
    expect(captionTime(Flicks.fromSeconds(3723.007)), '1:02:03.007');
    expect(parseCaptionTime('1:23.450'), Flicks.fromSeconds(83.45));
    expect(parseCaptionTime('2,5'), Flicks.fromSeconds(2.5));
    for (final bad in ['', 'x', '1:75', '-1', '1:2:3:4', 'NaN']) {
      expect(parseCaptionTime(bad), isNull, reason: bad);
    }
  });

  testWidgets('generate, cancel, run again and keep edits', (tester) async {
    final a = await _open(tester);
    await a.keys(LogicalKeyboardKey.keyT, shift: true);
    expect(find.byKey(const ValueKey('captions-dialog')), findsOneWidget);
    expect(find.byKey(const ValueKey('captions-will-replace')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('captions-do')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const ValueKey('captions-progress')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('captions-cancel')));
    await a.finish();
    expect(a.caps, isEmpty);

    await a.generate();
    final n = a.caps.length;
    expect(n, greaterThan(5));
    expect(a.texts.first, 'Anh nghĩ gì');
    expect(find.text('Đã tạo $n câu phụ đề.'), findsOneWidget);
    expect(a.caps.any((c) => c.captionEdited), isFalse);

    // Typing then Enter saves the caption and goes to the next one.
    await tester.tap(a.field(0));
    await tester.pumpAndSettle();
    expect(a.s.selection, {a.caps[0].id});
    await tester.enterText(a.field(0), 'PewPew nghĩ gì');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(a.texts.first, 'PewPew nghĩ gì');
    expect(a.s.selection, {a.caps[1].id});
    expect(tester.widget<TextField>(a.field(1)).focusNode!.hasFocus, isTrue);

    await a.keys(LogicalKeyboardKey.keyT, shift: true);
    expect(find.byKey(const ValueKey('captions-will-replace')), findsOneWidget);
    await a.tap('captions-scope-all');
    await tester.tap(find.byKey(const ValueKey('captions-do')));
    await a.finish();
    expect(a.texts.first, 'PewPew nghĩ gì', reason: 'kept');
    expect(a.caps.length, n);

    await a.keys(LogicalKeyboardKey.keyT, shift: true);
    await a.tap('captions-keep-edited');
    await tester.tap(find.byKey(const ValueKey('captions-do')));
    await a.finish();
    expect(a.texts.first, 'Anh nghĩ gì');
    await a.tap('editor-undo');
    expect(a.texts.first, 'PewPew nghĩ gì', reason: 'one undo step');
    await _close(tester);
  });

  testWidgets('split, merge, times, add, delete', (tester) async {
    final a = await _open(tester);
    await a.generate();
    final n = a.caps.length;
    await tester.tap(a.field(0));
    await tester.pumpAndSettle();
    final edit = tester.widget<TextField>(a.field(0)).controller!;
    edit.selection = const TextSelection.collapsed(offset: 5); // Anh n|ghĩ
    await a.keys(LogicalKeyboardKey.keyK);
    expect(a.texts.take(2), ['Anh nghĩ', 'gì']);
    await a.keys(LogicalKeyboardKey.keyJ);
    expect(a.texts.first, 'Anh nghĩ gì');
    expect(a.caps.length, n);

    final last = a.caps.last;
    a.ctrl.select({last.id});
    await tester.pumpAndSettle();
    await a.tap('caption-menu-${last.id}');
    await tester.tap(find.text('Sửa thời gian'));
    await tester.pumpAndSettle();
    final end = last.endFl - Flicks.fromSeconds(0.2);
    await tester.enterText(
      find.byKey(const ValueKey('caption-end')),
      captionTime(end),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('caption-times-ok')));
    await tester.pumpAndSettle();
    expect(a.caps.last.startFl, last.startFl);
    expect(
      Flicks.toSeconds(a.caps.last.endFl),
      closeTo(Flicks.toSeconds(end), 0.002),
    );

    await a.tap('caption-menu-${last.id}');
    await tester.tap(find.byKey(ValueKey('caption-delete-${last.id}')));
    await tester.pumpAndSettle();
    expect(a.caps.length, n - 1);
    a.ctrl.setPlayhead(last.startFl);
    await a.tap('captions-add');
    expect(a.texts.last, 'Phụ đề mới');
    // The same place again: reported, nothing added.
    await a.tap('captions-add');
    expect(find.text('Chỗ này đã có phụ đề khác'), findsOneWidget);
    expect(a.caps.length, n);
    await _close(tester);
  });

  testWidgets('find and replace, SRT out and in, clear', (tester) async {
    final a = await _open(tester);
    await a.generate();
    final n = a.caps.length;
    await a.tap('captions-menu');
    await a.tap('captions-replace');
    await tester.enterText(find.byKey(const ValueKey('captions-find')), 'anh');
    await tester.enterText(
      find.byKey(const ValueKey('captions-with')),
      'PewPew',
    );
    await a.tap('captions-replace-ok');
    expect(a.texts.first, 'PewPew nghĩ gì');

    final before = a.texts;
    await a.tap('captions-menu');
    await a.tap('captions-export');
    final srt = a.out.listSync().single as File;
    expect(p.extension(srt.path), '.srt');
    expect(utf8.decode(srt.readAsBytesSync()), contains('PewPew nghĩ gì'));

    await a.tap('captions-menu');
    await a.tap('captions-clear');
    await a.tap('captions-clear-ok');
    expect(a.caps, isEmpty);

    Future<void> import(File f) async {
      a.picker.next = [f.path];
      await a.tap('captions-menu');
      await a.tap('captions-import');
    }

    await import(srt);
    expect(a.texts, before);
    expect(a.caps.length, n);
    final bad = File(p.join(a.out.path, 'bad.srt'))
      ..writeAsBytesSync([0xff, 0xfe, 0x41, 0x00]);
    await import(bad);
    expect(find.textContaining('không phải SRT UTF-8'), findsOneWidget);
    expect(a.texts, before);
    await _close(tester);
  });

  testWidgets('no model: told why, nothing starts', (tester) async {
    final a = await _open(tester, missing: 'bundle_missing');
    await a.keys(LogicalKeyboardKey.keyT, shift: true);
    expect(find.byKey(const ValueKey('captions-problem')), findsOneWidget);
    final b = tester.widget<FilledButton>(
      find.byKey(const ValueKey('captions-do')),
    );
    expect(b.onPressed, isNull);
    await _close(tester);
  });

  testWidgets('Autocut: captions, and the question as title', (tester) async {
    final a = await _open(tester);
    a.ctrl.setRange((0, Flicks.fromSeconds(6)));
    await tester.pumpAndSettle();
    await a.keys(LogicalKeyboardKey.keyH, shift: true);
    await tester.enterText(find.byKey(const ValueKey('autocut-title')), '');
    await tester.tap(find.byKey(const ValueKey('autocut-do')));
    for (var i = 0; !a.job.running && i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    await a.finish();
    expect(a.caps, isNotEmpty);
    expect(a.caps.last.endFl, lessThanOrEqualTo(Flicks.fromSeconds(6)));
    expect(a.s.subclips.single.titleClipId, isNull);
    await tester.tap(find.text('Đặt làm tiêu đề'));
    await tester.pumpAndSettle();
    expect(a.s.subclips.single.titleText, 'Anh nghĩ gì về chuyện này?');

    // With captions there, a second Autocut leaves them alone.
    final id = a.caps.first.id;
    await a.keys(LogicalKeyboardKey.keyH, shift: true);
    await tester.tap(find.byKey(const ValueKey('autocut-do')));
    await tester.pumpAndSettle();
    expect(a.job.running, isFalse);
    expect(a.caps.first.id, id);
    await _close(tester);
  });
}
