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
import 'package:autocut/features/editor/application/inspector_ui.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:autocut/features/music_region/application/region_ui.dart';
import 'package:autocut/features/music_region/domain/music_region.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';

/// Fake engine with a recorded preview.
class _PreviewEngine extends FakeEngine {
  _PreviewEngine() : super(options: _opts) {
    super.events.listen(_own.add, onDone: _own.close);
  }

  final log = <String>[];
  final seeks = <int>[];
  int? pos;
  var playState = PlaybackState.paused;

  @override
  Future<int> createPreview(
    ProjectHandle project, {
    int maxWidth = 0,
    int maxHeight = 0,
    bool enableAudio = true,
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
  int previewPosition(int preview) => pos ?? (seeks.isEmpty ? 0 : seeks.last);

  @override
  void playPreview(int preview) {
    log.add('play');
    playState = PlaybackState.playing;
  }

  @override
  void pausePreview(int preview) {
    log.add('pause');
    playState = PlaybackState.paused;
  }

  /// False = an engine library from before `ac_preview_play_range`.
  bool canPlayRange = true;
  final ranges = <(int, int, int, bool)>[];

  @override
  bool playPreviewRange(
    int preview,
    int startFl,
    int endFl, {
    required int returnToFl,
    bool mute = false,
  }) {
    if (!canPlayRange) return false;
    ranges.add((startFl, endFl, returnToFl, mute));
    playState = PlaybackState.playing;
    return true;
  }

  final _own = StreamController<EngineEvent>.broadcast();

  @override
  Stream<EngineEvent> get events => _own.stream;

  /// The piece is over.
  void finish() {
    playState = PlaybackState.paused;
    _own.add(EngineEvent(type: EngineEventType.playbackState, valueI64: 2));
  }

  @override
  void setPreviewRate(int preview, double rate) => log.add('rate $rate');

  @override
  PlaybackState previewState(int preview) => playState;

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

    // Edits need no seek: the engine re-renders by itself (BE-7).
    ctrl.setPlayhead(frame * 10);
    await tester.pump();
    final n = engine.seeks.length;
    final first = s().timeline.tracks.first.clips.first;
    ctrl.select({first.id});
    unawaited(ctrl.deleteSelection());
    await tester.pumpAndSettle();
    expect(engine.seeks.length, n);

    // Play: the playhead follows the engine position, frame-quantized,
    // without seeking back.
    await tester.tap(find.byKey(const ValueKey('transport-play')));
    await tester.pump();
    expect(engine.log.last, 'play');
    expect(find.byIcon(Icons.pause), findsOneWidget);
    engine.pos = frame * 15 + frame ~/ 2;
    await tester.pump(const Duration(milliseconds: 16));
    expect(s().playheadFl, frame * 15);
    expect(engine.seeks.length, n, reason: 'following is not a seek');
    // Dragging the playhead while playing = seek, playback continues.
    ctrl.setPlayhead(frame * 3);
    engine.pos = frame * 3;
    await tester.pump(const Duration(milliseconds: 16));
    expect(engine.seeks.last, frame * 3);
    expect(engine.log.last, 'play');
    // Space pauses; a frame step while playing pauses first.
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(engine.log.last, 'pause');
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(engine.log.last, 'play');
    engine.pos = null;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(engine.log.last, 'pause');
    expect(s().playheadFl, frame * 4);
    // Shift+→ = one second.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(s().playheadFl, frame * 34);

    // Leaving the editor: texture disposed, preview destroyed, then the
    // plugin frees its frame_ready target.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    final tail = calls.map((m) => m.method).toList();
    expect(tail.sublist(tail.length - 2), ['disposeTexture', 'releasePreview']);
    expect(engine.log.first, 'create');
    expect(engine.log.last, 'destroy');
  });

  testWidgets('no engine preview: fake frame painter stays', (tester) async {
    final (_, _) = await _open(tester, FakeEngine(options: _opts));
    expect(find.byKey(const ValueKey('preview-texture')), findsNothing);
    expect(find.byKey(const ValueKey('preview-canvas')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('text motion plays once; the playhead stays', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      _channel,
      (call) async => call.method == 'createTexture'
          ? {'textureId': 42, 'mode': 'dxgi'}
          : null,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
    final engine = _PreviewEngine();
    final (c, f) = await _open(tester, engine);
    EditorState s() => c.read(editorControllerProvider(f)).requireValue;
    final ctrl = c.read(editorControllerProvider(f).notifier);
    const second = Flicks.perSecond;
    ctrl.setPlayhead(second);
    String? id;
    unawaited(ctrl.addTitle('x').then((v) => id = v));
    await tester.pumpAndSettle();
    ctrl.select({id!});
    c.read(inspectorUiProvider(f).notifier).open('text', InspectorTab.motion);
    await tester.pumpAndSettle();
    final playhead = s().playheadFl;

    await tester.tap(find.byKey(const ValueKey('motion-kind-fade')));
    await tester.pumpAndSettle();
    final start = s().timeline.clipById(id!)!.startFl;
    final (from, to, back, mute) = engine.ranges.single;
    expect((from, back, mute), (start, playhead, true));
    expect(to - from, Flicks.fromSeconds(0.6));

    // While it plays, positions of the engine are not taken over.
    engine.pos = from + 1000;
    await tester.pump(const Duration(milliseconds: 100));
    expect(s().playheadFl, playhead);
    engine.playState = PlaybackState.paused;

    // P plays it again; an older library only applies the motion.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await tester.pumpAndSettle();
    expect(engine.ranges, hasLength(2));
    engine
      ..playState = PlaybackState.paused
      ..canPlayRange = false;
    await tester.tap(find.byKey(const ValueKey('motion-kind-zoom')));
    await tester.pumpAndSettle();
    expect(engine.ranges, hasLength(2));
    expect(s().timeline.clipById(id!)!.motionIn!.kind.name, 'zoom');
    expect(s().playheadFl, playhead);
    expect(tester.takeException(), isNull);
  });

  testWidgets('P on a music region: with sound, a long one in two pieces', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      _channel,
      (call) async => call.method == 'createTexture'
          ? {'textureId': 42, 'mode': 'dxgi'}
          : null,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
    final engine = _PreviewEngine();
    final (c, f) = await _open(tester, engine);
    EditorState s() => c.read(editorControllerProvider(f)).requireValue;
    final ctrl = c.read(editorControllerProvider(f).notifier);
    int sec(num v) => Flicks.fromSeconds(v);

    unawaited(ctrl.addSampleClips(1, seconds: 30));
    await tester.pumpAndSettle();
    final clip = s().timeline.trackById('t_main')!.clips.last;
    final from = clip.startFl + sec(5);
    final playhead = s().playheadFl;

    Future<void> listen(int fromFl, int toFl) async {
      unawaited(
        ctrl.execute({
          'cmd': 'regions.add',
          'purpose': 'music',
          'clipId': clip.id,
          'startFl': fromFl,
          'endFl': toFl,
        }),
      );
      await tester.pumpAndSettle();
      final m = s().timeline.musicRegions.last;
      c.read(regionUiProvider(f).notifier).select({m.ref});
      await tester.pumpAndSettle();
      engine.ranges.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
      await tester.pump();
    }

    Future<void> ended() async {
      engine.finish();
      await tester.pumpAndSettle();
    }

    await listen(from, from + sec(2));
    final short = (from - sec(2), from + sec(4), playhead, false);
    expect(engine.ranges, [short]);
    await ended();
    expect(engine.ranges, [short]);

    // Longer than 10 s: how it starts, then how it ends.
    final long = from + sec(5);
    await listen(long, long + sec(12));
    final first = (long - sec(2), long + sec(3), playhead, false);
    expect(engine.ranges, [first]);
    await ended();
    expect(engine.ranges, [
      first,
      (long + sec(9), long + sec(14), playhead, false),
    ]);
    await ended();
    expect(engine.ranges, hasLength(2));
    expect(s().playheadFl, playhead);
    expect(tester.takeException(), isNull);
  });
}
