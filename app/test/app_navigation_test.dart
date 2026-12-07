import 'package:autocut/app.dart';
import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/settings/app_settings.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:autocut/features/export/presentation/export_screen.dart';
import 'package:autocut/features/home/presentation/home_screen.dart';
import 'package:autocut/features/projects/presentation/project_list.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<ProviderContainer> _pumpApp(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: tempAppOverrides(makeTempRoot()),
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AutocutApp()),
  );
  await tester.pumpAndSettle();
  return container;
}

/// Unmount so the engine (timers) is disposed before the test ends.
Future<void> _teardown(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  testWidgets('desktop: create 16:9 -> editor -> export -> back -> list', (
    tester,
  ) async {
    await _pumpApp(tester, const Size(1440, 900));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Chưa có dự án nào'), findsOneWidget);
    expect(find.textContaining('Engine giả'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('aspect-16:9')));
    await tester.pumpAndSettle();
    expect(find.byType(EditorScreen), findsOneWidget);
    // Default name "Dự án dd-MM-yyyy HH:mm" (F-001 1).
    final name = tester
        .widget<Text>(find.byKey(const ValueKey('editor-project-name')))
        .data!;
    expect(name, matches(RegExp(r'^Dự án \d\d-\d\d-\d{4} \d\d:\d\d$')));
    final canvas = tester.getSize(find.byKey(const ValueKey('preview-canvas')));
    expect(canvas.width / canvas.height, closeTo(16 / 9, 0.01));
    expect(find.byKey(const ValueKey('timeline-canvas')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('editor-export')));
    await tester.pumpAndSettle();
    expect(find.byType(ExportScreen), findsOneWidget);
    await tester.tap(find.text('Huỷ'));
    await tester.pumpAndSettle();
    expect(find.byType(ExportScreen), findsNothing);

    await tester.tap(find.byKey(const ValueKey('editor-back')));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(ProjectCard), findsOneWidget);
    expect(find.text(name), findsOneWidget);
    expect(find.text('1 dự án'), findsOneWidget);
    await _teardown(tester);
  });

  testWidgets('Ctrl+N opens a new 9:16 project', (tester) async {
    await _pumpApp(tester, const Size(1280, 800));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.byType(EditorScreen), findsOneWidget);
    final canvas = tester.getSize(find.byKey(const ValueKey('preview-canvas')));
    expect(canvas.width / canvas.height, closeTo(9 / 16, 0.01));
    await _teardown(tester);
  });

  testWidgets('project menu: rename, duplicate, delete', (tester) async {
    final container = await _pumpApp(tester, const Size(1440, 900));
    await tester.tap(find.byKey(const ValueKey('aspect-9:16')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('editor-back')));
    await tester.pumpAndSettle();
    expect(find.byType(ProjectCard), findsOneWidget);

    Future<void> menu(String label) async {
      await tester.tap(
        find
            .byWidgetPredicate(
              (w) =>
                  w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith(
                    'project-menu-',
                  ),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    // Rename: empty is rejected, then a Vietnamese name is saved.
    await menu('Đổi tên');
    await tester.enterText(find.byKey(const ValueKey('rename-field')), '   ');
    await tester.tap(find.byKey(const ValueKey('rename-save')));
    await tester.pumpAndSettle();
    expect(find.text('Tên dự án không được để trống'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('rename-field')),
      'Cáo Đỏ · Pha clutch 1 vs 4',
    );
    await tester.tap(find.byKey(const ValueKey('rename-save')));
    await tester.pumpAndSettle();
    expect(find.text('Cáo Đỏ · Pha clutch 1 vs 4'), findsOneWidget);

    await menu('Nhân bản');
    expect(find.byType(ProjectCard), findsNWidgets(2));
    expect(find.text('Cáo Đỏ · Pha clutch 1 vs 4 (bản sao)'), findsOneWidget);

    await menu('Xoá…');
    expect(find.text('Xoá dự án?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('delete-confirm')));
    await tester.pumpAndSettle();
    expect(find.byType(ProjectCard), findsOneWidget);

    // Desktop: a single click only focuses; a double click opens.
    final card = find.descendant(
      of: find.byType(ProjectCard),
      matching: find.byType(InkWell),
    );
    await tester.tap(card.first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(EditorScreen), findsNothing);
    await tester.tap(card.first);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(card.first);
    await tester.pumpAndSettle();
    expect(find.byType(EditorScreen), findsOneWidget);
    expect(container.read(engineBackendProvider), EngineBackend.fake);
    await _teardown(tester);
  });

  testWidgets('compact (phone) layouts render without overflow', (
    tester,
  ) async {
    await _pumpApp(tester, const Size(390, 844));
    expect(find.byType(HomeScreen), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('aspect-9:16')));
    await tester.pumpAndSettle();
    expect(find.byType(EditorScreen), findsOneWidget);
    final addSamples = find.byKey(const ValueKey('add-sample-10-mobile'));
    await tester.ensureVisible(addSamples);
    await tester.pumpAndSettle();
    await tester.tap(addSamples);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('editor-export')));
    await tester.pumpAndSettle();
    expect(find.byType(ExportScreen), findsOneWidget);
    await _teardown(tester);
  });

  testWidgets('theme toggle and English locale', (tester) async {
    final container = await _pumpApp(tester, const Size(1440, 900));
    await tester.tap(find.byTooltip('Đổi theme sáng/tối'));
    await tester.pumpAndSettle();
    final ctx = tester.element(find.byType(HomeScreen));
    expect(Theme.of(ctx).brightness, Brightness.light);

    container.read(localeProvider.notifier).set(const Locale('en'));
    await tester.pumpAndSettle();
    expect(find.text('New project'), findsOneWidget);
    await _teardown(tester);
  });

  test('engineProvider builds an initialized fake engine by default', () async {
    final container = ProviderContainer(
      overrides: tempAppOverrides(makeTempRoot()),
    );
    addTearDown(container.dispose);
    expect(container.read(engineBackendProvider), EngineBackend.fake);
    final engine = await container.read(engineProvider.future);
    expect(engine, isA<FakeEngine>());
    expect(engine.abiVersion.$1, kExpectedAbiMajor);
  });
}
