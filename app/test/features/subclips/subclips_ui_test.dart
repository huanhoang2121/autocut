// Child clips in the editor and their export (F-074), on the fake engine.

import 'dart:io';

import 'package:autocut/app.dart';
import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/platform/system_shell.dart';
import 'package:autocut/core/router/app_router.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/domain/subclip.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:autocut/features/editor/presentation/timeline/timeline_view.dart';
import 'package:autocut/features/export/application/subclip_batch_controller.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

class _Shell implements SystemShell {
  _Shell(this.folder);
  final String folder;
  final revealed = <String>[];
  @override
  Future<String?> pickFolder({String? initial, String? title}) async => folder;
  @override
  Future<void> openFile(String path) async {}
  @override
  Future<void> revealInFolder(String path) async => revealed.add(path);
  @override
  int? freeBytes(String dir) => 1 << 40;
  @override
  void keepAwake(bool on) {}
  @override
  String defaultExportFolder() => folder;
}

/// Writes a file like the real engine, which the version check looks for.
class _Engine extends FakeEngine {
  _Engine() : super(options: const FakeEngineOptions(persistToDisk: true));
  final started = <(ExportSettings, String)>[];
  AcError? failNext;

  @override
  EngineTask<JsonMap> startExport(
    ProjectHandle project,
    ExportSettings settings,
    String outputPath,
  ) {
    final fail = failNext;
    failNext = null;
    if (fail != null) throw EngineException(fail, 'test');
    started.add((settings, outputPath));
    final task = super.startExport(project, settings, outputPath);
    task.result.then(
      (_) => File(outputPath).writeAsStringSync('mp4'),
      onError: (_) {},
    );
    return task;
  }
}

class _App {
  _App(this.tester, this.c, this.folder, this.engine, this.shell);
  final WidgetTester tester;
  final ProviderContainer c;
  String folder;
  final _Engine engine;
  final _Shell shell;

  EditorState get s => c.read(editorControllerProvider(folder)).requireValue;
  EditorController get ctrl =>
      c.read(editorControllerProvider(folder).notifier);
  SubclipBatch get batch => c.read(subclipBatchProvider(folder));

  /// The editor re-reads the project on a timer, which only runs in a pump.
  Future<T> go<T>(Future<T> f) async {
    await tester.pumpAndSettle();
    return f;
  }

  Future<void> until(bool Function() ok) async {
    for (var i = 0; !ok() && i < 2000; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(ok(), isTrue);
    await tester.pumpAndSettle();
  }

  Future<void> export() async {
    await tap('subclip-export-start');
    await until(() => batch.phase == BatchPhase.done);
  }

  /// x of a time on the strip.
  Offset at(double seconds) {
    final strip = find.byKey(const ValueKey('subclip-strip'));
    final vp = tester
        .state<TimelineViewState>(find.byType(TimelineView))
        .viewport!;
    return tester.getTopLeft(strip) +
        Offset(vp.xOf(Flicks.fromSeconds(seconds)), 18);
  }

  Future<void> drag(double from, double to) async {
    final g = await tester.startGesture(
      at(from),
      kind: PointerDeviceKind.mouse,
    );
    await g.moveTo(at((from + to) / 2));
    await g.moveTo(at(to));
    await g.up();
    await tester.pumpAndSettle();
  }

  Future<void> keys(
    LogicalKeyboardKey key, {
    bool ctrl = false,
    bool shift = false,
    bool alt = false,
  }) async {
    final mods = [
      if (ctrl) LogicalKeyboardKey.controlLeft,
      if (shift) LogicalKeyboardKey.shiftLeft,
      if (alt) LogicalKeyboardKey.altLeft,
    ];
    for (final m in mods) {
      await tester.sendKeyDownEvent(m);
    }
    await tester.sendKeyEvent(key);
    for (final m in mods.reversed) {
      await tester.sendKeyUpEvent(m);
    }
    await tester.pumpAndSettle();
  }

  Future<void> tap(String key) async {
    final f = find.byKey(ValueKey(key));
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }
}

Future<_App> _open(WidgetTester tester, {String aspect = '9:16'}) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final root = makeTempRoot();
  final out = Directory(p.join(root.path, 'out'))..createSync();
  final shell = _Shell(out.path);
  final engine = _Engine();
  final c = ProviderContainer(
    overrides: [
      ...tempAppOverrides(root),
      systemShellProvider.overrideWithValue(shell),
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
  await tester.tap(find.byKey(ValueKey('aspect-$aspect')));
  await tester.pumpAndSettle();
  final folder = tester
      .widget<EditorScreen>(find.byType(EditorScreen))
      .projectId;
  await tester.tap(find.byKey(const ValueKey('add-sample-10')));
  await tester.pumpAndSettle();
  return _App(tester, c, folder, engine, shell);
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 6));
}

void main() {
  testWidgets('mark a range, create, resize, rename, remove', (tester) async {
    final a = await _open(tester);
    await a.keys(LogicalKeyboardKey.keyN, ctrl: true, shift: true);
    expect(find.text('Chọn một đoạn trên timeline trước'), findsOneWidget);

    await a.drag(2, 6);
    final (r0, r1) = a.s.range!;
    expect(Flicks.toSeconds(r0), closeTo(2, 0.2));
    expect(Flicks.toSeconds(r1), closeTo(6, 0.2));
    expect(find.byKey(const ValueKey('subclip-inspector')), findsOneWidget);

    await a.keys(LogicalKeyboardKey.keyN, ctrl: true, shift: true);
    var clip = a.s.subclips.single;
    expect((clip.startFl, clip.endFl), (r0, r1));
    expect(clip.code, 'HL01');
    expect(a.s.subclipId, clip.id);
    expect(a.s.range, isNull);

    // The right edge, with the mouse: one undo step.
    await a.drag(Flicks.toSeconds(r1), 9);
    clip = a.s.subclips.single;
    expect(clip.startFl, r0);
    expect(Flicks.toSeconds(clip.endFl), closeTo(9, 0.2));
    await a.go(a.ctrl.undo());
    expect(a.s.subclips.single.endFl, r1);

    // An overlap is refused with the code of the other one.
    a.ctrl.setRange((r0 + Flicks.perSecond, r1 + Flicks.perSecond));
    await a.keys(LogicalKeyboardKey.keyN, ctrl: true, shift: true);
    expect(find.text('Khoảng chọn chồng lên clip con HL01'), findsOneWidget);
    expect(a.s.subclips, hasLength(1));

    a.ctrl.selectSubclip(clip.id);
    await tester.pumpAndSettle();
    await a.keys(LogicalKeyboardKey.f2);
    await tester.enterText(
      find.byKey(const ValueKey('subclip-rename')),
      'Câu đầu',
    );
    await a.tap('subclip-rename-ok');
    expect(a.s.subclips.single.titleText, 'Câu đầu');

    await a.tap('rail-subclips');
    expect(find.byKey(const ValueKey('subclip-panel')), findsOneWidget);
    final count = a.s.timeline.clipCount;
    await a.tap('subclip-delete-${clip.id}');
    expect(a.s.subclips, isEmpty);
    expect(a.s.timeline.clipCount, count);
    await _close(tester);
  });

  testWidgets('I, O, Alt+X; selected clips; clips apart', (tester) async {
    final a = await _open(tester);
    a.ctrl.setPlayhead(Flicks.fromSeconds(3));
    await a.keys(LogicalKeyboardKey.keyI);
    a.ctrl.setPlayhead(Flicks.fromSeconds(5));
    await a.keys(LogicalKeyboardKey.keyO);
    expect(a.s.range, (Flicks.fromSeconds(3), Flicks.fromSeconds(5)));
    await a.keys(LogicalKeyboardKey.keyX, alt: true);
    expect(a.s.range, isNull);

    final main = a.s.timeline.trackById('t_main')!.clips;
    a.ctrl.select({main[0].id, main[2].id});
    await a.keys(LogicalKeyboardKey.keyN, ctrl: true, shift: true);
    expect(find.textContaining('Chọn các clip liền nhau'), findsOneWidget);
    a.ctrl.select({main[1].id, main[2].id});
    await a.keys(LogicalKeyboardKey.keyN, ctrl: true, shift: true);
    final clip = a.s.subclips.single;
    expect((clip.startFl, clip.endFl), (main[1].startFl, main[2].endFl));

    // Deleting what is in it removes the child clip, and says so.
    a.ctrl.select({main[1].id, main[2].id});
    await a.go(a.ctrl.deleteSelection());
    await tester.pumpAndSettle();
    expect(a.s.subclips, isEmpty);
    expect(find.textContaining('không còn nội dung'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('Autocut sets the title, keeps or replaces it', (tester) async {
    final a = await _open(tester);
    a.ctrl.setRange((0, Flicks.fromSeconds(4)));
    await a.keys(LogicalKeyboardKey.keyH, ctrl: true, shift: true);
    expect(find.byKey(const ValueKey('autocut-dialog')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('autocut-title')),
      'Có nên\nnghỉ việc?',
    );
    await a.tap('autocut-do');
    var clip = a.s.subclips.single;
    expect(clip.titleText, 'Có nên nghỉ việc?');
    expect(find.textContaining('Đã Autocut HL01'), findsOneWidget);

    await a.keys(LogicalKeyboardKey.keyH, ctrl: true, shift: true);
    await tester.enterText(
      find.byKey(const ValueKey('autocut-title')),
      'Câu mới',
    );
    await a.tap('autocut-do');
    clip = a.s.subclips.single;
    expect(clip.titleText, 'Câu mới');
    expect(a.s.flagsOf(clip), isNot(contains(SubclipFlag.noTitle)));
    await _close(tester);
  });

  testWidgets('export: pick, name, batch, versions, failures', (tester) async {
    final a = await _open(tester);
    for (final (i, title) in ['Một?', 'Hai', 'Ba'].indexed) {
      final id = await a.go(
        a.ctrl.createSubclip((
          Flicks.fromSeconds(i * 4),
          Flicks.fromSeconds(i * 4 + 3),
        )),
      );
      await a.go(a.ctrl.renameSubclip(id!, title));
    }
    await a.go(a.ctrl.setHighlightOptions(liveDate: () => '12042026'));
    await tester.pumpAndSettle();
    await a.keys(LogicalKeyboardKey.keyE, ctrl: true, shift: true);
    expect(find.byKey(const ValueKey('subclip-export')), findsOneWidget);
    expect(a.batch.selected, hasLength(3));
    expect(a.batch.quality, 'low'); // about 6 Mbps
    expect(find.text('Xuất 3 clip'), findsOneWidget);

    await a.tap('pick-none');
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('subclip-export-start')),
          )
          .onPressed,
      isNull,
    );
    await a.tap('pick-all');
    // A file Autocut did not write is never replaced.
    final foreign = File(p.join(a.shell.folder, '12042026_HL02_Hai.mp4'))
      ..writeAsStringSync('mine');
    await a.export();
    expect(find.byKey(const ValueKey('batch-done')), findsOneWidget);
    expect(find.text('Đã xuất 2/3 clip'), findsOneWidget);
    expect(find.textContaining('Trùng tên với file có sẵn'), findsOneWidget);
    expect(foreign.readAsStringSync(), 'mine');
    expect(a.engine.started.map((e) => p.basename(e.$2)), [
      '12042026_HL01_Một.mp4',
      '12042026_HL03_Ba.mp4',
    ]);
    final settings = a.engine.started.first.$1;
    expect(settings.rangeFl, (0, Flicks.fromSeconds(3)));
    expect(settings.document, isNotNull);
    expect(a.s.subclips.map((c) => c.status), [
      SubclipStatus.exported,
      SubclipStatus.failed,
      SubclipStatus.exported,
    ]);
    expect(a.s.subclips.first.codeLocked, isTrue);

    // Failed ones again, after moving the file away.
    foreign.renameSync('${foreign.path}.old');
    await a.tap('batch-retry');
    expect(a.batch.selected, {a.s.subclips[1].id});
    await a.export();
    expect(a.s.subclips[1].status, SubclipStatus.exported);
    await a.tap('batch-close');

    // Change the first: `_v2`; the others are skipped.
    final first = a.s.timeline.trackById('t_main')!.clips.first.id;
    await a.go(a.ctrl.setVolume([first], 0.5));
    await tester.pumpAndSettle();
    expect(a.s.subclips[0].status, SubclipStatus.modified);
    await a.keys(LogicalKeyboardKey.keyE, ctrl: true, shift: true);
    expect(a.batch.selected, {a.s.subclips[0].id});
    await a.tap('pick-all');
    await a.export();
    expect(a.batch.count(BatchItemState.done), 1);
    expect(a.batch.count(BatchItemState.skipped), 2);
    expect(p.basename(a.engine.started.last.$2), '12042026_HL01_Một_v2.mp4');
    expect(a.s.subclips[0].lastVersion, 2);
    await a.tap('batch-open-folder');
    expect(a.shell.revealed.single, endsWith('_v2.mp4'));
    await a.tap('batch-close');
    await _close(tester);
  });

  testWidgets('cancel one clip, cancel the batch, disk full', (tester) async {
    final a = await _open(tester);
    for (var i = 0; i < 3; i++) {
      await a.go(
        a.ctrl.createSubclip((
          Flicks.fromSeconds(i * 4),
          Flicks.fromSeconds(i * 4 + 3),
        )),
      );
    }
    await tester.pumpAndSettle();
    await a.keys(LogicalKeyboardKey.keyE, ctrl: true, shift: true);
    final ids = [for (final c in a.s.subclips) c.id];
    Future<void> press(String key) async {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 1));
    }

    await press('subclip-export-start');
    expect(find.byKey(const ValueKey('batch-running')), findsOneWidget);
    expect(find.text('Đang xuất clip 1/3'), findsOneWidget);
    await press('batch-skip-${ids[0]}');
    while (a.batch.items[1].state != BatchItemState.running) {
      await tester.pump(const Duration(milliseconds: 1));
    }
    expect(a.batch.items[0].state, BatchItemState.cancelled);
    await press('batch-cancel');
    await press('batch-cancel-confirm');
    await a.until(() => a.batch.phase == BatchPhase.done);
    expect(a.batch.items.map((i) => i.state), [
      BatchItemState.cancelled,
      BatchItemState.cancelled,
      BatchItemState.waiting,
    ]);
    expect(a.s.subclips.map((c) => c.status), [
      SubclipStatus.failed,
      SubclipStatus.failed,
      SubclipStatus.never,
    ]);

    await a.tap('batch-retry');
    expect(a.batch.selected, hasLength(3));
    a.engine.failNext = AcError.diskFull;
    await a.export();
    expect(a.batch.stopped, isTrue);
    expect(a.batch.items.map((i) => i.state), [
      BatchItemState.failed,
      BatchItemState.waiting,
      BatchItemState.waiting,
    ]);
    await a.tap('batch-close');
    await _close(tester);
  });

  testWidgets('name template and date are checked before they are kept', (
    tester,
  ) async {
    final a = await _open(tester);
    await a.go(a.ctrl.createSubclip((0, Flicks.fromSeconds(3))));
    await tester.pumpAndSettle();
    await a.keys(LogicalKeyboardKey.keyE, ctrl: true, shift: true);
    final field = find.byKey(const ValueKey('export-template'));
    await tester.ensureVisible(field);
    await tester.enterText(field, '{HL}_{abc}');
    await tester.pumpAndSettle();
    expect(find.text('Không có biến {abc}'), findsOneWidget);
    expect(a.s.highlight.nameTemplate, isNull);
    await tester.enterText(field, 'Live {HL}');
    await tester.pumpAndSettle();
    expect(a.s.highlight.nameTemplate, 'Live {HL}');
    await tester.enterText(
      find.byKey(const ValueKey('export-live-date')),
      '99992026',
    );
    await tester.pumpAndSettle();
    expect(a.s.highlight.liveDate, isNull);
    await tester.enterText(
      find.byKey(const ValueKey('export-start-number')),
      '7',
    );
    await tester.pumpAndSettle();
    expect(a.s.subclips.single.code, 'HL07');
    await _close(tester);
  });

  testWidgets('phone: toolbar, list and export fit the screen', (tester) async {
    final a = await _open(tester);
    tester.view.physicalSize = const Size(400, 860);
    await tester.pumpAndSettle();
    a.ctrl.setRange((0, Flicks.fromSeconds(3)));
    await tester.pumpAndSettle();
    await a.tap('mobile-subclip-create');
    expect(a.s.subclips, hasLength(1));
    await a.go(a.ctrl.renameSubclip(a.s.subclips.single.id, 'Câu hỏi ' * 10));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('mobile-subclips')),
      80,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('mobile-tools')),
        matching: find.byType(Scrollable),
      ),
    );
    await a.tap('mobile-subclips');
    expect(find.byKey(const ValueKey('subclip-panel')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    await a.keys(LogicalKeyboardKey.keyE, ctrl: true, shift: true);
    expect(find.byKey(const ValueKey('subclip-export')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  testWidgets('leaving while a batch runs stops the export', (tester) async {
    final a = await _open(tester);
    await a.go(a.ctrl.createSubclip((0, Flicks.fromSeconds(3))));
    await a.keys(LogicalKeyboardKey.keyE, ctrl: true, shift: true);
    await tester.tap(find.byKey(const ValueKey('subclip-export-start')));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 200));
    expect(a.batch.phase, BatchPhase.running);
    final path = a.engine.started.single.$2;
    a.c.read(appRouterProvider).go('/'); // as when an assistant closes it
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await _close(tester);
    expect(File(path).existsSync(), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('parts of a long talkshow: split, move, merge, export', (
    tester,
  ) async {
    final a = await _open(tester, aspect: '16:9');
    final end = a.s.timeline.durationFl;
    int fl(num s) => Flicks.fromSeconds(s.toDouble());
    void chained(int count) {
      final v = a.s.subclips;
      expect(v, hasLength(count));
      expect(v.every((x) => x.part), isTrue);
      expect(v.first.startFl, 0);
      expect(v.last.endFl, end);
      for (var i = 0; i + 1 < v.length; i++) {
        expect(v[i].endFl, v[i + 1].startFl);
      }
      expect(v.map((x) => x.shownCode), [
        for (var i = 1; i <= count; i++) '_0$i',
      ]);
    }

    await a.tap('rail-subclips');
    expect(find.byKey(const ValueKey('subclip-create')), findsOneWidget);
    a.ctrl.setPlayhead(0);
    await tester.pumpAndSettle();
    await a.tap('part-split');
    expect(a.s.subclips, isEmpty);
    expect(find.textContaining('ít nhất 1 giây'), findsOneWidget);

    a.ctrl.setPlayhead(fl(4));
    await tester.pumpAndSettle();
    await a.tap('part-split');
    chained(2);
    expect(find.text('Phần (2)'), findsOneWidget);
    expect(find.text('Phần 1'), findsOneWidget);
    // Ordinary child clips have no place here.
    expect(find.byKey(const ValueKey('subclip-create')), findsNothing);
    expect(find.byKey(const ValueKey('subclip-menu')), findsNothing);
    a.ctrl.setPlayhead(fl(8));
    await tester.pumpAndSettle();
    await a.tap('part-split');
    chained(3);
    expect(
      tester
          .widget<Text>(
            find.byKey(ValueKey('part-place-${a.s.subclips[1].id}')),
          )
          .data,
      contains('00:04'),
    );

    // The border is shared; the neighbour keeps a second.
    await a.drag(4, 6);
    chained(3);
    expect(Flicks.toSeconds(a.s.subclips[1].startFl), closeTo(6, 0.2));
    await a.drag(6, 20);
    chained(3);
    expect(a.s.subclips[1].durationFl, greaterThanOrEqualTo(fl(1)));
    expect(a.s.subclips[2].startFl, fl(8));
    // The ends do not move.
    await a.drag(0.02, 3);
    chained(3);

    // Files: <day>Talkshow_01, numbered by place; a version when changed.
    a.ctrl.selectSubclip(null);
    await a.go(a.ctrl.setHighlightOptions(liveDate: () => '12042026'));
    await a.tap('subclip-export');
    expect(find.text('Các phần (3)'), findsOneWidget);
    expect(find.text('Xuất 3 phần'), findsOneWidget);
    expect(a.batch.quality, 'recommended');
    await a.export();
    expect(a.engine.started.map((e) => p.basename(e.$2)), [
      for (var i = 1; i <= 3; i++) '12042026Talkshow_0$i.mp4',
    ]);
    expect(
      a.s.subclips.every((x) => x.status == SubclipStatus.exported),
      isTrue,
    );
    await a.tap('batch-close');

    // Dividing the first part again renumbers the rest.
    a.engine.started.clear();
    a.ctrl.setPlayhead(fl(3));
    await tester.pumpAndSettle();
    await a.go(a.ctrl.splitPart());
    await tester.pumpAndSettle();
    chained(4);
    expect(a.s.subclips.map((x) => x.status), [
      SubclipStatus.modified,
      SubclipStatus.never,
      SubclipStatus.modified,
      SubclipStatus.modified,
    ]);
    final plans = [
      for (final x in a.s.subclips) planFile(x, a.s, a.shell.folder).name,
    ];
    // Nothing is written over what is there; a new name needs no version.
    expect(plans, [
      '12042026Talkshow_01_v2',
      '12042026Talkshow_02_v2',
      '12042026Talkshow_03_v2',
      '12042026Talkshow_04',
    ]);

    // Merging down to one part leaves none.
    for (var left = 3; left >= 1; left--) {
      await a.go(a.ctrl.removeSubclip(a.s.subclips.last.id));
      await tester.pumpAndSettle();
      left == 1 ? expect(a.s.subclips, isEmpty) : chained(left);
    }
    await _close(tester);
  });

  testWidgets('a highlight project is not divided', (tester) async {
    final a = await _open(tester);
    await a.tap('rail-subclips');
    expect(find.byKey(const ValueKey('part-split')), findsNothing);
    await _close(tester);
  });
}
