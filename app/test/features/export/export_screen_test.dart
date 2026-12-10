// FE-9 on the fake engine: export dialog options + estimate, unique file
// name, progress → done (open file / folder), cancel with confirmation,
// encoder fallback notice (running + result), offline media check, readable
// errors.

import 'dart:io';

import 'package:autocut/app.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/platform/system_shell.dart';
import 'package:autocut/features/export/application/export_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

class _FakeShell implements SystemShell {
  _FakeShell(this.folder);

  final String folder;
  final calls = <String>[];
  final awake = <bool>[];

  @override
  Future<String?> pickFolder({String? initial, String? title}) async => folder;

  @override
  Future<void> openFile(String path) async => calls.add('open $path');

  @override
  Future<void> revealInFolder(String path) async => calls.add('reveal $path');

  @override
  int? freeBytes(String dir) => 120 * 1000 * 1000 * 1000;

  @override
  void keepAwake(bool on) => awake.add(on);

  @override
  String defaultExportFolder() => folder;
}

Future<(ProviderContainer, _FakeShell)> _openExport(
  WidgetTester tester, {
  FakeEngineOptions options = const FakeEngineOptions(),
}) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final root = makeTempRoot();
  final out = Directory(p.join(root.path, 'Xuat video'))..createSync();
  final shell = _FakeShell(out.path);
  final engine = FakeEngine(
    options: FakeEngineOptions(
      persistToDisk: true,
      exportDuration: options.exportDuration,
      simulateEncoderFallback: options.simulateEncoderFallback,
    ),
  );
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
  await tester.tap(find.byKey(const ValueKey('aspect-9:16')));
  await tester.pumpAndSettle();
  final add = find.byKey(const ValueKey('add-sample-10'));
  await tester.ensureVisible(add);
  await tester.pumpAndSettle();
  await tester.tap(add);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('editor-export')));
  await tester.pumpAndSettle();
  return (c, shell);
}

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

/// The fake export measures progress with a real Stopwatch while its timers
/// run on the fake clock: advance both.
Future<void> _advance(WidgetTester tester, Duration d) async {
  const step = Duration(milliseconds: 100);
  for (var t = Duration.zero; t < d; t += step) {
    await tester.runAsync(() => Future<void>.delayed(step));
    await tester.pump(step);
  }
}

Future<void> _teardown(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  testWidgets('options + estimate, export → done, open file/folder', (
    tester,
  ) async {
    final (_, shell) = await _openExport(tester);
    // Estimate for 9:16 1080p.
    expect(_text(tester, 'export-info'), contains('1080 × 1920'));
    expect(_text(tester, 'export-info'), contains('MB'));
    expect(_text(tester, 'export-disk'), contains('120'));
    // 720p re-estimates.
    await tester.tap(find.text('720p'));
    await tester.pumpAndSettle();
    expect(_text(tester, 'export-info'), contains('720 × 1280'));
    // Fake engine has x264 (GPL caps): the quality card is shown.
    expect(find.byKey(const ValueKey('encoder-quality')), findsOneWidget);

    // A file with the default name exists → saved as _v2, never overwritten.
    final stem = tester
        .widget<TextField>(find.byKey(const ValueKey('export-name')))
        .controller!
        .text;
    File(p.join(shell.folder, '$stem.mp4')).writeAsStringSync('old');
    await tester.tap(find.text('1080p'));
    await tester.pumpAndSettle();
    expect(find.textContaining('${stem}_v2.mp4'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('export-start')));
    await tester.pump();
    expect(find.byKey(const ValueKey('export-progress')), findsOneWidget);
    expect(shell.awake, [true]);
    await _advance(tester, const Duration(milliseconds: 1500));
    expect(_text(tester, 'export-status'), contains('còn ~'));
    await _advance(tester, const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('export-done-info')), findsOneWidget);
    expect(_text(tester, 'export-done-info'), contains('${stem}_v2.mp4'));
    expect(find.byKey(const ValueKey('export-done-fallback')), findsNothing);
    expect(shell.awake, [true, false]);
    await tester.tap(find.byKey(const ValueKey('export-open-file')));
    await tester.tap(find.byKey(const ValueKey('export-open-folder')));
    await tester.pump();
    expect(shell.calls.first, startsWith('open '));
    expect(shell.calls.first, endsWith('_v2.mp4'));
    expect(shell.calls.last, startsWith('reveal '));
    expect(File(p.join(shell.folder, '$stem.mp4')).readAsStringSync(), 'old');
    await _teardown(tester);
  });

  testWidgets('cancel asks first; confirm returns to the options', (
    tester,
  ) async {
    await _openExport(tester);
    await tester.tap(find.byKey(const ValueKey('export-start')));
    await _advance(tester, const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('export-cancel')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('export-continue')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('export-progress')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('export-cancel')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('export-cancel-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('export-start')), findsOneWidget);
    expect(find.byKey(const ValueKey('export-done-info')), findsNothing);
    await _teardown(tester);
  });

  testWidgets('encoder fallback is reported while running and at the end', (
    tester,
  ) async {
    await _openExport(
      tester,
      options: const FakeEngineOptions(simulateEncoderFallback: true),
    );
    await tester.tap(find.byKey(const ValueKey('export-start')));
    await _advance(tester, const Duration(milliseconds: 1500));
    expect(find.byKey(const ValueKey('export-fallback')), findsOneWidget);
    expect(find.textContaining('Phần mềm (Chất lượng cao)'), findsOneWidget);
    await _advance(tester, const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('export-done-fallback')), findsOneWidget);
    await _teardown(tester);
  });

  test('file names: sanitize, unique _vN', () {
    expect(sanitizeExportStem('a/b:c*?. '), 'a b c');
    expect(exportFileNameValid('Pha clutch 1 vs 4'), isTrue);
    expect(exportFileNameValid('a:b'), isFalse);
    expect(exportFileNameValid('  '), isFalse);
    final d = Directory.systemTemp.createTempSync('autocut_name_');
    addTearDown(() => d.deleteSync(recursive: true));
    expect(p.basename(uniqueExportPath(d.path, 'x')), 'x.mp4');
    File(p.join(d.path, 'x.mp4')).writeAsStringSync('');
    File(p.join(d.path, 'x_v2.mp4')).writeAsStringSync('');
    expect(p.basename(uniqueExportPath(d.path, 'x')), 'x_v3.mp4');
    expect(
      defaultExportStem('Dự án: 1', DateTime(2026, 12, 4, 15, 32)),
      'Dự án 1 · 04-12-2026 15-32',
    );
  });

  test('capabilities: x264 only when the engine has it', () {
    final lgpl = ExportCaps.fromJson({
      'encode': {
        'h264': {
          'encoders': {
            'system': {'available': true},
            'x264': {'available': false, 'reason': 'encoder_not_in_build'},
          },
        },
      },
    });
    expect(lgpl.fast, isTrue);
    expect(lgpl.quality, isFalse);
    expect(ExportCaps.fromJson(const {}).fast, isFalse);
  });

  test('offline media blocks until accepted; empty timeline blocks', () {
    const caps = ExportCaps(fast: true, quality: false);
    const base = ExportUi(
      projectName: 'P',
      fileStem: 'P',
      folder: '.',
      caps: caps,
      offlineNames: ['VOD 03-12.mkv'],
    );
    expect(base.canStart, isFalse);
    expect(base.copyWith(offlineAccepted: true).canStart, isTrue);
    expect(
      const ExportUi(
        projectName: 'P',
        fileStem: 'P',
        folder: '.',
        caps: caps,
        timelineEmpty: true,
      ).canStart,
      isFalse,
    );
    // Quality chosen but x264 missing (LGPL) → cannot start.
    expect(
      base
          .copyWith(offlineAccepted: true, encoder: ExportEncoder.quality)
          .canStart,
      isFalse,
    );
  });
}
