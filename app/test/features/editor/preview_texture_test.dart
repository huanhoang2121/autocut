// FE-8 wiring on the fake engine: the preview canvas attaches an engine
// preview to the texture channel, re-seeks on playhead moves / edits, frame
// step (buttons, ←/→), and tears down texture → preview in that order.
// Without a preview (plain fake engine) the fake frame painter stays.

import 'dart:async';

import 'package:autocut/app.dart';
import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';

/// Fake engine with a recorded preview.
class _PreviewEngine extends FakeEngine {
  _PreviewEngine() : super(options: _opts);

  final log = <String>[];
  final seeks = <int>[];

  @override
  Future<int> createPreview(
    ProjectHandle project, {
    int maxWidth = 0,
    int maxHeight = 0,
  }) async {
    log.add('create');
    return 7;
  }

  @override
  int previewAddress(int preview) => 0xABC0;

  @override
  void seekPreview(int preview, int timeFl, {bool scrub = false}) =>
      seeks.add(timeFl);

  @override
  void stepPreview(int preview, int frames) {}

  @override
  int previewPosition(int preview) => seeks.isEmpty ? 0 : seeks.last;

  @override
  void setPreviewOutputCpu(int preview, int width, int height) {}

  @override
  Future<Uint8List> readPreviewPixels(int preview, int width, int height) =>
      throw UnimplementedError();

  @override
  JsonMap previewStats(int preview) => const {};

  @override
  Future<void> destroyPreview(int preview) async => log.add('destroy');
}

const _channel = MethodChannel('autocut/preview');
const _opts = FakeEngineOptions(persistToDisk: true);

Future<(ProviderContainer, String)> _open(
  WidgetTester tester,
  EngineApi engine,
) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final c = ProviderContainer(
    overrides: [
      ...tempAppOverrides(makeTempRoot()),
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
  await tester.tap(find.byKey(const ValueKey('aspect-16:9')));
  await tester.pumpAndSettle();
  final folder = tester
      .widget<EditorScreen>(find.byType(EditorScreen))
      .projectId;
  final add = find.byKey(const ValueKey('add-sample-10'));
  await tester.ensureVisible(add);
  await tester.pumpAndSettle();
  await tester.tap(add);
  await tester.pumpAndSettle();
  return (c, folder);
}

void main() {
  testWidgets('texture preview: seek on playhead/edit, step, teardown', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'createTexture' => {'textureId': 42, 'mode': 'dxgi'},
        _ => null,
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));

    final engine = _PreviewEngine();
    final (c, f) = await _open(tester, engine);
    EditorState s() => c.read(editorControllerProvider(f)).requireValue;

    final tex = tester.widget<Texture>(
      find.byKey(const ValueKey('preview-texture')),
    );
    expect(tex.textureId, 42);
    final create = calls.firstWhere((m) => m.method == 'createTexture');
    final args = (create.arguments as Map).cast<String, Object?>();
    expect(args['preview'], 0xABC0);
    // Output at the canvas aspect (16:9), within the 1920×1080 canvas.
    final w = args['width']! as int, h = args['height']! as int;
    expect((w / h - 16 / 9).abs(), lessThan(0.02));
    expect(w, lessThanOrEqualTo(1920));
    expect(engine.seeks, isNotEmpty);

    // Frame step (button and arrow keys) moves the playhead by 1/30 s and
    // the preview follows.
    final ctrl = c.read(editorControllerProvider(f).notifier);
    ctrl.setPlayhead(0);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('transport-next-frame')));
    await tester.pump();
    const frame = 705600000 ~/ 30;
    expect(s().playheadFl, frame);
    expect(engine.seeks.last, frame);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(s().playheadFl, 2 * frame);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(s().playheadFl, frame);
    await tester.tap(find.byKey(const ValueKey('transport-prev-frame')));
    await tester.tap(find.byKey(const ValueKey('transport-prev-frame')));
    await tester.pump();
    expect(s().playheadFl, 0, reason: 'clamped at the start');

    // An edit re-seeks at the current position.
    ctrl.setPlayhead(frame * 10);
    await tester.pump();
    final n = engine.seeks.length;
    final first = s().timeline.tracks.first.clips.first;
    ctrl.select({first.id});
    unawaited(ctrl.deleteSelection());
    await tester.pumpAndSettle();
    expect(engine.seeks.length, greaterThan(n));
    expect(engine.seeks.last, s().playheadFl);

    // Leaving the editor: texture disposed before the preview is destroyed.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(calls.last.method, 'disposeTexture');
    expect((calls.last.arguments as Map)['textureId'], 42);
    expect(engine.log, ['create', 'destroy']);
  });

  testWidgets('no engine preview: fake frame painter stays', (tester) async {
    final (_, _) = await _open(tester, FakeEngine(options: _opts));
    expect(find.byKey(const ValueKey('preview-texture')), findsNothing);
    expect(find.byKey(const ValueKey('preview-canvas')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
