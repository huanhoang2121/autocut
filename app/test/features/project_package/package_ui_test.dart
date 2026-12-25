// Dialogs, entries and the background bar of project packages (F-073).

import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:autocut/features/home/presentation/home_screen.dart';
import 'package:autocut/features/project_package/application/package_job.dart';
import 'package:autocut/features/project_package/presentation/package_dialog.dart';
import 'package:autocut/features/project_package/presentation/package_drop.dart';
import 'package:autocut/features/projects/application/projects_controller.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package_harness.dart';

final _desktop = TargetPlatformVariant.only(TargetPlatform.windows);
final _phone = TargetPlatformVariant.only(TargetPlatform.iOS);
const _phoneSize = Size(390, 844);

void main() {
  Future<PackageRig> exportDialog(
    WidgetTester tester, {
    void Function(PackageRig r)? before,
    List<String> media = const ['a.mp4', 'b.mp4'],
  }) async {
    final rig = await PackageRig.pump(tester, projects: {'Cáo Đỏ': media});
    before?.call(rig);
    await rig.cardMenu('menu-export-package');
    await rig.run(0.5);
    return rig;
  }

  bool enabled(PackageRig rig, String key) =>
      rig.tester.widget<ButtonStyleButton>(rig.key(key)).onPressed != null;

  group('export dialog', () {
    testWidgets('shows size, room and name; Enter exports, Enter closes', (
      tester,
    ) async {
      final rig = await exportDialog(
        tester,
        before: (r) => r.packages.step = const Duration(milliseconds: 400),
      );
      expect(find.text('Xuất gói dự án'), findsOneWidget);
      expect(rig.textOf('pkg-contents'), '2 clip · 2 tệp media');
      expect(rig.key('pkg-check-diskOk'), findsOneWidget);
      expect(rig.key('pkg-check-projectOpen'), findsNothing);
      expect(
        find.descendant(
          of: rig.key('pkg-kind-used'),
          matching: find.text('Chưa có ở bản này'),
        ),
        findsOneWidget,
      );
      await rig.press(LogicalKeyboardKey.enter);
      expect(rig.key('pkg-page-running'), findsOneWidget);
      expect(rig.textOf('pkg-status'), startsWith('Đang đóng gói…'));
      expect(rig.textOf('pkg-facts'), contains('/giây'));
      await rig.run(5);
      expect(rig.key('pkg-page-exported'), findsOneWidget);
      expect(
        rig.packages.exports.single.$2.outputPath,
        matches(RegExp(r'Cáo Đỏ_\d{8}-\d{4}\.acpkg$')),
      );
      await rig.tap('pkg-reveal');
      expect(rig.shell.revealed.single, endsWith('.acpkg'));
      // Back to the dialog's own keys: the button just pressed has the focus.
      await rig.tap('pkg-done');
      expect(find.byType(PackageDialog), findsNothing);
      expect(rig.key('pkg-bar'), findsNothing);
      expect(rig.job, isNull);
      await rig.close();
    }, variant: _desktop);

    testWidgets('Esc closes, nothing is made', (tester) async {
      final rig = await exportDialog(tester);
      await rig.press(LogicalKeyboardKey.escape);
      expect(find.byType(PackageDialog), findsNothing);
      expect(rig.packages.exports, isEmpty);
      await rig.close();
    }, variant: _desktop);

    testWidgets('missing files are named and accepted', (tester) async {
      final rig = await exportDialog(
        tester,
        before: (r) {
          r.packages.missing = {'b.mp4'};
          r.packages.systemFonts = ['Arial', 'Verdana'];
        },
      );
      expect(rig.textOf('pkg-check-missingMedia'), contains('b.mp4'));
      expect(rig.textOf('pkg-check-systemFonts'), contains('Arial, Verdana'));
      await rig.tap('pkg-start');
      expect(rig.packages.exports.single.$2.acceptMissing, isTrue);
      await rig.run(2);
      expect(rig.key('pkg-exported'), findsOneWidget);
      await rig.close();
    }, variant: _desktop);

    testWidgets('no room: blocked until another folder is chosen', (
      tester,
    ) async {
      final rig = await exportDialog(
        tester,
        before: (r) => r.packages.freeBytes = 1000 * 1000 * 1000,
      );
      expect(rig.key('pkg-check-diskLow'), findsOneWidget);
      expect(enabled(rig, 'pkg-start'), isFalse);
      await rig.press(LogicalKeyboardKey.enter);
      expect(rig.packages.exports, isEmpty);
      final other = Directory('${rig.root.path}/khac')..createSync();
      rig.packages.freeBytes = 900 * 1000 * 1000 * 1000;
      rig.shell.nextFolder = other.path;
      await rig.tap('pkg-pick-folder');
      await rig.run(0.5);
      expect(rig.textOf('pkg-folder'), other.path);
      expect(enabled(rig, 'pkg-start'), isTrue);

      // The folder is remembered, the check too.
      await rig.tap('pkg-thorough');
      await rig.press(LogicalKeyboardKey.escape);
      await rig.cardMenu('menu-export-package');
      await rig.run(0.5);
      expect(rig.textOf('pkg-folder'), other.path);
      expect(
        tester.widget<CheckboxListTile>(rig.key('pkg-thorough')).value,
        isTrue,
      );
      await rig.close();
    }, variant: _desktop);

    testWidgets('a drive with a 4 GB limit is blocked', (tester) async {
      final rig = await exportDialog(
        tester,
        before: (r) => r.packages
          ..bytesPerMedia = 3000000000
          ..maxFileBytes = 4294967295,
      );
      expect(rig.key('pkg-check-fileTooLarge'), findsOneWidget);
      expect(enabled(rig, 'pkg-start'), isFalse);
      await rig.close();
    }, variant: _desktop);

    testWidgets('typed name: bad characters, empty, Enter in the field', (
      tester,
    ) async {
      final rig = await exportDialog(tester);
      await tester.enterText(rig.key('pkg-name'), 'a/b');
      await rig.settle();
      expect(find.text('a_b'), findsOneWidget);
      expect(find.textContaining('đã đổi thành'), findsOneWidget);
      await tester.enterText(rig.key('pkg-name'), '  ');
      await rig.settle();
      expect(find.text('Hãy nhập tên tệp'), findsOneWidget);
      expect(enabled(rig, 'pkg-start'), isFalse);
      File('${rig.out}/moi.acpkg').writeAsStringSync('x');
      await tester.enterText(rig.key('pkg-name'), 'moi');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await rig.run(2);
      expect(rig.textOf('pkg-renamed'), contains('moi (2).acpkg'));
      await rig.close();
    }, variant: _desktop);

    testWidgets('failure: words, not codes; back to the choices', (
      tester,
    ) async {
      final rig = await exportDialog(
        tester,
        before: (r) => r.packages.failNext = const EngineException(
          AcError.diskFull,
          'disk_full',
        ),
      );
      await rig.tap('pkg-start');
      await rig.run(2);
      expect(rig.textOf('pkg-error'), contains('Hết dung lượng'));
      expect(rig.textOf('pkg-error'), isNot(contains('disk_full')));
      await rig.press(LogicalKeyboardKey.enter);
      expect(rig.key('pkg-name'), findsOneWidget);
      expect(rig.job, isNull);
      await rig.close();
    }, variant: _desktop);

    testWidgets('thorough check: mismatch, then stopped', (tester) async {
      final rig = await exportDialog(
        tester,
        before: (r) => r.packages.verifyMismatch = true,
      );
      await rig.tap('pkg-thorough');
      await rig.tap('pkg-start');
      await rig.run(3);
      expect(rig.textOf('pkg-error'), contains('_HONG'));
      expect(find.text('Xuất lại'), findsOneWidget);
      await rig.tap('pkg-retry');
      await rig.run(1);
      expect(rig.textOf('pkg-status'), startsWith('Đang kiểm tra gói'));
      await rig.tap('pkg-stop');
      await rig.settle();
      expect(rig.key('pkg-verify-skipped'), findsOneWidget);
      await rig.close();
    }, variant: _desktop);
  });

  group('while it runs', () {
    testWidgets('closing leaves it running; the bar leads back', (
      tester,
    ) async {
      final rig = await exportDialog(
        tester,
        before: (r) => r.packages.step = const Duration(milliseconds: 500),
      );
      await rig.tap('pkg-start');
      await rig.press(LogicalKeyboardKey.escape);
      expect(find.byType(PackageDialog), findsNothing);
      expect(rig.job!.busy, isTrue);
      expect(rig.key('pkg-bar'), findsOneWidget);

      // Another one is refused and shows the running task.
      await rig.cardMenu('menu-export-package');
      expect(rig.key('pkg-busy'), findsOneWidget);
      expect(rig.key('pkg-bar'), findsNothing);
      await rig.tap('pkg-background');
      await rig.tap('import-package');
      expect(rig.key('pkg-busy'), findsOneWidget);
      expect(rig.picker.calls, 0);
      await rig.tap('pkg-close');

      // The project cannot be deleted meanwhile.
      await rig.cardMenu('Xoá…');
      expect(rig.key('delete-confirm'), findsNothing);
      expect(find.textContaining('Đang xuất gói dự án này'), findsOneWidget);

      await rig.tap('pkg-bar-view');
      expect(rig.key('pkg-busy'), findsNothing);
      await rig.tap('pkg-background');
      await rig.run(6);
      expect(rig.packages.exports, hasLength(1));
      expect(find.text('Đã xuất gói “Cáo Đỏ”'), findsOneWidget);
      await rig.tap('pkg-bar-close');
      expect(rig.key('pkg-bar'), findsNothing);
      await rig.close();
    }, variant: _desktop);

    testWidgets('cancel closes the dialog and says so', (tester) async {
      final rig = await exportDialog(
        tester,
        before: (r) => r.packages.step = const Duration(milliseconds: 500),
      );
      await rig.tap('pkg-start');
      await rig.tap('pkg-stop');
      await rig.run(1);
      expect(find.byType(PackageDialog), findsNothing);
      expect(rig.key('pkg-cancelled'), findsOneWidget);
      expect(Directory(rig.out).listSync(), isEmpty);
      await rig.close();
    }, variant: _desktop);

    testWidgets('the screen going away midway is no error', (tester) async {
      final rig = await exportDialog(tester);
      await rig.tap('pkg-start');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
      expect(rig.job!.phase, PackagePhase.done);
      expect(tester.takeException(), isNull);
      await rig.close();
    }, variant: _desktop);
  });

  group('import', () {
    Future<PackageRig> importDialog(
      WidgetTester tester, {
      Future<String> Function(PackageRig r)? file,
      Size size = const Size(1440, 900),
    }) async {
      final rig = await PackageRig.pump(tester, size: size);
      rig.picker.next = [
        if (file != null)
          await file(rig)
        else
          await rig.package('Cáo Đỏ', media: ['a.mp4', 'b.mp4']),
      ];
      if (size.width < 600) await rig.tap('home-menu');
      await rig.tap('import-package');
      await rig.run(0.5);
      return rig;
    }

    testWidgets('check, Enter, summary, Enter opens the project', (
      tester,
    ) async {
      final rig = await importDialog(tester);
      expect(rig.textOf('pkg-project'), 'Cáo Đỏ');
      expect(rig.key('pkg-room'), findsOneWidget);
      expect(rig.key('pkg-exists'), findsNothing);
      await rig.press(LogicalKeyboardKey.enter);
      expect(rig.textOf('pkg-status'), startsWith('Đang nhập'));
      await rig.run(2);
      expect(rig.textOf('pkg-imported'), contains('Đã nhập “Cáo Đỏ”'));
      expect(rig.packages.imports.single.name, isNull);
      await rig.press(LogicalKeyboardKey.enter);
      await rig.run(1);
      expect(find.byType(EditorScreen), findsOneWidget);
      await rig.tap('editor-back');
      await rig.run(1);
      expect(find.text('Từ gói'), findsOneWidget);
      await rig.close();
    }, variant: _desktop);

    testWidgets('project here already: a new name, the old one stays', (
      tester,
    ) async {
      final rig = await importDialog(
        tester,
        file: (r) => r.package('Cáo Đỏ', keepProject: true),
      );
      expect(rig.textOf('pkg-exists'), contains('Cáo Đỏ (nhập '));
      await rig.tap('pkg-start');
      await rig.run(2);
      await rig.tap('pkg-done');
      expect(rig.projects, hasLength(2));
      expect(
        rig.packages.imports.single.name,
        matches(RegExp(r'^Cáo Đỏ \(nhập \d\d-\d\d-\d{4} \d\d:\d\d\)$')),
      );
      await rig.close();
    }, variant: _desktop);

    testWidgets('files that cannot be imported say why', (tester) async {
      final rig = await importDialog(
        tester,
        file: (r) async {
          final f = File('${r.out}/x.acpkg')..writeAsStringSync('no');
          return f.path;
        },
      );
      expect(
        rig.textOf('pkg-inspect-error'),
        contains('không phải gói dự án hợp lệ'),
      );
      rig.picker.next = [await rig.package('Cáo')];
      for (final (e, text) in const [
        (
          EngineException(AcError.versionTooNew, 'package_too_new', null, {
            'writer': {'app': '9.1.0'},
          }),
          'Autocut 9.1.0',
        ),
        (EngineException(AcError.corruptFile, 'manifest'), 'bị hỏng'),
        (EngineException(AcError.io, 'open_failed'), 'Không đọc được tệp'),
      ]) {
        rig.packages.inspectError = e;
        await rig.tap('pkg-other');
        // The same file again is no new check.
        rig.picker.next = [await rig.package('Cáo ${e.error.name}')];
        await rig.run(0.5);
        expect(rig.textOf('pkg-inspect-error'), contains(text));
      }
      await rig.tap('pkg-other');
      await rig.run(0.5);
      expect(rig.key('pkg-project'), findsOneWidget);
      await rig.close();
    }, variant: _desktop);

    testWidgets('no room blocks; truncated and missing media are told', (
      tester,
    ) async {
      final rig = await importDialog(
        tester,
        file: (r) {
          r.packages
            ..freeBytes = 1000
            ..truncated = true
            ..unsupported = ['x']
            ..missing = {'a.mp4'};
          return r.package('Cáo');
        },
      );
      expect(rig.textOf('pkg-room'), contains('Hãy giải phóng'));
      expect(enabled(rig, 'pkg-start'), isFalse);
      expect(rig.key('pkg-truncated'), findsOneWidget);
      expect(rig.key('pkg-source-missing'), findsOneWidget);
      expect(rig.key('pkg-unsupported'), findsOneWidget);
      await rig.press(LogicalKeyboardKey.enter);
      expect(rig.packages.imports, isEmpty);
      await rig.press(LogicalKeyboardKey.escape);
      expect(find.byType(PackageDialog), findsNothing);
      await rig.close();
    }, variant: _desktop);

    testWidgets('damaged media: asked, also from the bar', (tester) async {
      final rig = await importDialog(tester);
      rig.packages
        ..damaged = {'b.mp4'}
        ..missingFonts = ['Verdana'];
      await rig.tap('pkg-start');
      await rig.run(2);
      expect(rig.key('pkg-page-ask'), findsOneWidget);
      expect(find.textContaining('b.mp4'), findsOneWidget);
      // Esc decides nothing.
      await rig.press(LogicalKeyboardKey.escape);
      expect(rig.packages.finished, isEmpty);
      expect(find.textContaining('cần bạn chọn'), findsOneWidget);
      await rig.tap('pkg-bar-view');
      await rig.press(LogicalKeyboardKey.enter);
      expect(rig.packages.finished, [true]);
      expect(rig.textOf('pkg-still-missing'), contains('b.mp4'));
      expect(rig.textOf('pkg-fonts-missing'), contains('Verdana'));
      await rig.close();
    }, variant: _desktop);

    testWidgets('damaged media: cancel makes no project', (tester) async {
      final rig = await importDialog(tester);
      rig.packages.damaged = {'b.mp4'};
      await rig.tap('pkg-start');
      await rig.run(2);
      await rig.tap('pkg-drop');
      expect(rig.packages.finished, [false]);
      expect(find.byType(PackageDialog), findsNothing);
      expect(rig.projects, isEmpty);
      await rig.close();
    }, variant: _desktop);

    testWidgets('closing during the check stops it', (tester) async {
      final rig = await PackageRig.pump(tester);
      rig.packages.step = const Duration(seconds: 2);
      rig.picker.next = [await rig.package('Cáo')];
      await rig.tap('import-package');
      expect(rig.key('pkg-inspecting'), findsOneWidget);
      await rig.press(LogicalKeyboardKey.escape);
      expect(find.byType(PackageDialog), findsNothing);
      await rig.run(3);
      expect(tester.takeException(), isNull);
      await rig.close();
    }, variant: _desktop);

    testWidgets('another project open: asks, then switches', (tester) async {
      final rig = await PackageRig.pump(tester);
      final locator = await rig.package('Từ máy kia');
      await rig.tap('aspect-9:16');
      await rig.run(1);
      final first = tester
          .widget<EditorScreen>(find.byType(EditorScreen))
          .projectId;
      final ctx = tester.element(find.byType(EditorScreen));
      showPackageImport(ctx, locator: locator).ignore();
      await rig.run(0.5);
      await rig.tap('pkg-start');
      await rig.run(2);
      await rig.tap('pkg-open');
      expect(rig.key('pkg-open-confirm'), findsOneWidget);
      await rig.press(LogicalKeyboardKey.escape);
      expect(rig.key('pkg-page-imported'), findsOneWidget);
      await rig.tap('pkg-open');
      await rig.tap('pkg-open-confirm');
      await rig.run(2);
      final now = tester.widget<EditorScreen>(find.byType(EditorScreen));
      expect(now.projectId, isNot(first));
      expect(rig.textOf('editor-project-name'), 'Từ máy kia');
      await rig.close();
    }, variant: _desktop);

    testWidgets('phone: sheet, summary offers to delete the package', (
      tester,
    ) async {
      final rig = await importDialog(tester, size: _phoneSize);
      final path = rig.picker.next.single;
      await rig.tap('pkg-start');
      expect(rig.key('pkg-background'), findsNothing);
      await rig.run(2);
      expect(find.textContaining('Xoá tệp gói để giải phóng'), findsOneWidget);
      await rig.tap('pkg-delete-file');
      expect(File(path).existsSync(), isFalse);
      expect(rig.textOf('pkg-deleted'), contains('Đã xoá tệp gói'));
      await rig.close();
    }, variant: _phone);

    testWidgets('phone: kept, not deletable, and after damaged media', (
      tester,
    ) async {
      final rig = await importDialog(tester, size: _phoneSize);
      final path = rig.picker.next.single;
      await rig.tap('pkg-start');
      await rig.run(2);
      File(path).deleteSync(); // Gone: deleting it fails.
      await rig.tap('pkg-delete-file');
      expect(rig.textOf('pkg-deleted'), contains('Không xoá được'));
      await rig.tap('pkg-done');

      rig.packages.damaged = {'b.mp4'};
      rig.picker.next = [
        await rig.package('Hai', media: ['a.mp4', 'b.mp4']),
      ];
      await rig.tap('home-menu');
      await rig.tap('import-package');
      await rig.run(0.5);
      await rig.tap('pkg-start');
      await rig.run(2);
      await rig.tap('pkg-rest');
      expect(rig.key('pkg-page-imported'), findsOneWidget);
      expect(rig.key('pkg-delete-file'), findsNothing);
      await rig.close();
    }, variant: _phone);
  });

  group('entries', () {
    testWidgets('an old engine: switched off, with the reason', (tester) async {
      final rig = await PackageRig.pump(
        tester,
        projects: {
          'Cáo': ['a.mp4'],
        },
        setUp: (p) => p.supported = false,
      );
      expect(enabled(rig, 'import-package'), isFalse);
      expect(find.byTooltip('Cần cập nhật app để dùng gói dự án'), findsOne);
      await rig.cardMenu('menu-export-package');
      expect(find.byType(PackageDialog), findsNothing);
      expect(find.textContaining('Cần cập nhật app'), findsOneWidget);
      await rig.press(LogicalKeyboardKey.escape);
      // Deleting works as before.
      await rig.cardMenu('Xoá…');
      expect(rig.key('delete-media'), findsNothing);
      await rig.tap('delete-confirm');
      expect(rig.projects, isEmpty);
      await rig.close();
    }, variant: _desktop);

    testWidgets('editor: saved, exported, still open', (tester) async {
      final rig = await PackageRig.pump(tester);
      await rig.tap('aspect-9:16');
      await rig.run(1);
      await rig.tap('project-info');
      await rig.tap('editor-export-package');
      await rig.run(0.5);
      expect(rig.key('pkg-check-projectOpen'), findsOneWidget);
      rig.engine.saveError = AcError.io;
      await rig.tap('pkg-start');
      await rig.run(1);
      expect(rig.textOf('pkg-error'), contains('Không lưu được dự án'));
      expect(rig.packages.exports, isEmpty);
      rig.engine.saveError = null;
      await rig.tap('pkg-retry');
      await rig.run(0.5);
      await rig.tap('pkg-start');
      await rig.run(2);
      expect(rig.key('pkg-exported'), findsOneWidget);
      await rig.tap('pkg-done');
      expect(find.byType(EditorScreen), findsOneWidget);
      await rig.close();
    }, variant: _desktop);

    testWidgets('phone editor and dialog fit', (tester) async {
      final rig = await PackageRig.pump(tester, size: _phoneSize);
      await rig.tap('aspect-9:16');
      await rig.run(1);
      await rig.tap('project-info');
      await rig.tap('editor-export-package');
      await rig.run(0.5);
      await rig.tap('pkg-start');
      await rig.run(2);
      expect(rig.key('pkg-exported'), findsOneWidget);
      expect(rig.key('pkg-reveal'), findsNothing);
      await rig.close();
    }, variant: _phone);

    testWidgets('drop: one package, wrong files, not under the editor', (
      tester,
    ) async {
      final rig = await PackageRig.pump(tester);
      final a = await rig.package('Một'), b = await rig.package('Hai');
      DropTarget target() => tester.widget(
        find
            .descendant(
              of: find.byType(PackageDropArea, skipOffstage: false),
              matching: find.byType(DropTarget, skipOffstage: false),
              skipOffstage: false,
            )
            .first,
      );
      Future<void> drop(List<String> paths) async {
        target().onDragDone!(
          DropDoneDetails(
            files: [for (final p in paths) DropItemFile(p)],
            localPosition: Offset.zero,
            globalPosition: Offset.zero,
          ),
        );
        await rig.run(0.6);
      }

      target().onDragEntered!(
        DropEventDetails(
          localPosition: Offset.zero,
          globalPosition: Offset.zero,
        ),
      );
      await rig.settle();
      expect(rig.key('pkg-drop'), findsOneWidget);
      await drop(['C:/x.mp4']);
      expect(rig.key('pkg-drop'), findsNothing);
      expect(find.textContaining('chỉ nhận tệp gói'), findsOneWidget);
      await drop([a, b]);
      expect(rig.textOf('pkg-project'), 'Một');
      expect(find.textContaining('Mỗi lần nhập một gói'), findsOneWidget);
      await rig.press(LogicalKeyboardKey.escape);
      expect(find.byType(HomeScreen), findsOneWidget);

      await rig.tap('aspect-9:16');
      await rig.run(1);
      await drop([a]);
      expect(find.byType(PackageDialog), findsNothing);
      await rig.close();
    }, variant: _desktop);

    testWidgets('deleting an imported project: media go too, or stay', (
      tester,
    ) async {
      final rig = await PackageRig.pump(tester);
      for (final name in ['Một', 'Hai']) {
        final locator = await rig.package(name, media: ['$name.mp4']);
        await tester.runAsync(
          () => rig.engine
              .importPackage(locator, projectsDir: rig.paths.projectsDir)
              .result,
        );
      }
      await rig.c.read(projectsControllerProvider.notifier).refresh();
      await rig.run(0.5);
      await rig.cardMenu('Xoá…');
      expect(find.textContaining('Giải phóng 1'), findsOneWidget);
      await rig.tap('delete-media');
      await rig.tap('delete-confirm');
      expect(rig.packages.deletedMedia, isEmpty);
      await rig.cardMenu('Xoá…');
      await rig.tap('delete-confirm');
      expect(rig.packages.deletedMedia, hasLength(1));
      expect(rig.projects, isEmpty);
      await rig.close();
    }, variant: _desktop);
  });
}
