import 'package:autocut/app.dart';
import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/settings/app_settings.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:autocut/features/export/presentation/export_screen.dart';
import 'package:autocut/features/home/presentation/home_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pumpApp(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ProviderScope(child: AutocutApp()));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('desktop: home -> editor -> export -> editor -> home', (
    tester,
  ) async {
    await _pumpApp(tester, const Size(1440, 900));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Dự án mới'), findsOneWidget);
    // Fake engine is wired and initialized.
    expect(find.textContaining('Engine giả'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('aspect-16:9')));
    await tester.pumpAndSettle();
    expect(find.byType(EditorScreen), findsOneWidget);
    final canvas = tester.getSize(find.byKey(const ValueKey('preview-canvas')));
    expect(canvas.width / canvas.height, closeTo(16 / 9, 0.01));
    expect(find.byKey(const ValueKey('timeline')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('editor-export')));
    await tester.pumpAndSettle();
    expect(find.byType(ExportScreen), findsOneWidget);
    expect(find.text('Xuất video'), findsOneWidget);

    await tester.tap(find.text('Huỷ'));
    await tester.pumpAndSettle();
    expect(find.byType(ExportScreen), findsNothing);
    expect(find.byType(EditorScreen), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('editor-back')));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('Ctrl+N opens a 9:16 editor', (tester) async {
    await _pumpApp(tester, const Size(1280, 800));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.byType(EditorScreen), findsOneWidget);
    final canvas = tester.getSize(find.byKey(const ValueKey('preview-canvas')));
    expect(canvas.width / canvas.height, closeTo(9 / 16, 0.01));
  });

  testWidgets('compact (phone) layouts render without overflow', (
    tester,
  ) async {
    await _pumpApp(tester, const Size(390, 844));
    expect(find.byType(HomeScreen), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('aspect-9:16')));
    await tester.pumpAndSettle();
    expect(find.byType(EditorScreen), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('editor-export')));
    await tester.pumpAndSettle();
    expect(find.byType(ExportScreen), findsOneWidget);
  });

  testWidgets('English locale and light theme', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AutocutApp(),
      ),
    );
    await tester.pumpAndSettle();
    // Theme toggle switches dark -> light.
    await tester.tap(find.byTooltip('Đổi theme sáng/tối'));
    await tester.pumpAndSettle();
    final ctx = tester.element(find.byType(HomeScreen));
    expect(Theme.of(ctx).brightness, Brightness.light);

    container.read(localeProvider.notifier).set(const Locale('en'));
    await tester.pumpAndSettle();
    expect(find.text('New project'), findsOneWidget);
  });

  test('engineProvider builds an initialized fake engine by default', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(engineBackendProvider), EngineBackend.fake);
    final engine = await container.read(engineProvider.future);
    expect(engine, isA<FakeEngine>());
    expect(engine.abiVersion.$1, kExpectedAbiMajor);
  });
}
