// FE-8 through FfiEngine (engine BE-6, Windows, FFmpeg build): preview with
// AC_OUTPUT_CPU_RGBA + read_pixels — canvas letterboxing, seek/step, re-seek
// after an edit renders the change. Skipped without an FFmpeg engine DLL.

import 'dart:io';
import 'dart:typed_data';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

String _fixture(String name) =>
    File('../engine/tests/fixtures/media/$name').absolute.path;

const _mp4 = 'h264_aac_320x180_2s.mp4';

void main() {
  final dll = findEngineDll(ffmpegOnly: true);
  final skip = dll == null
      ? 'no FFmpeg engine DLL (engine/build/windows-msvc-*-ffmpeg)'
      : (!File(_fixture(_mp4)).existsSync() ? 'fixtures missing' : null);

  late FfiEngine engine;
  late Directory root;
  late ProjectHandle project;
  late String clipId;
  late int preview;

  // Output 160×160 for a 16:9 canvas → frame 160×90 centred, 35 px bars.
  const w = 160, h = 160;

  /// Waits until the render thread presented a frame after [before].
  Future<void> nextFrame(int before) async {
    final sw = Stopwatch()..start();
    while (engine.previewStats(preview)['framesPresented']! as int <= before) {
      if (sw.elapsed > const Duration(seconds: 10)) {
        fail('no frame rendered within 10 s');
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  Future<Uint8List> seekAndRead(int fl) async {
    final before = engine.previewStats(preview)['framesPresented']! as int;
    engine.seekPreview(preview, fl);
    await nextFrame(before);
    return engine.readPreviewPixels(preview, w, h);
  }

  List<int> px(Uint8List b, int x, int y) {
    final i = (y * w + x) * 4;
    return b.sublist(i, i + 4);
  }

  /// Mean brightness of a horizontal band.
  double band(Uint8List b, int y0, int y1) {
    var sum = 0, n = 0;
    for (var y = y0; y < y1; y++) {
      for (var x = 0; x < w; x++) {
        final i = (y * w + x) * 4;
        sum += b[i] + b[i + 1] + b[i + 2];
        n += 3;
      }
    }
    return sum / n;
  }

  setUpAll(() async {
    if (skip != null) return;
    root = Directory.systemTemp.createTempSync('autocut_preview_');
    engine = FfiEngine(libraryPath: dll);
    await engine.initialize(
      EngineConfig(
        appDataDir: p.join(root.path, 'Autocut'),
        cacheDir: p.join(root.path, 'Cache'),
      ),
    );
    project = await engine.createProject(
      p.join(root.path, 'P'),
      name: 'Preview',
      aspect: ProjectAspect.landscape,
    );
    final probe = await engine.probe(_fixture(_mp4)).result;
    final added = await engine.execute(project, {
      'cmd': 'media.add',
      'locator': _fixture(_mp4),
      'probe': probe.json,
    });
    final inserted = await engine.execute(project, {
      'cmd': 'clip.insert',
      'mediaId': added['mediaId'],
    });
    clipId =
        ((inserted['created'] ?? inserted['clipIds']) as List).first as String;
    preview = await engine.createPreview(project, enableAudio: false);
    engine.setPreviewOutputCpu(preview, w, h);
  });

  tearDownAll(() async {
    if (skip != null) return;
    await engine.destroyPreview(preview);
    await engine.closeProject(project);
    await engine.dispose();
    try {
      root.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may hold a handle briefly.
    }
  });

  group('FfiEngine preview (CPU_RGBA)', skip: skip, () {
    test('renders the canvas centred, letterboxed in black', () async {
      final b = await seekAndRead(Flicks.fromSeconds(0.5));
      expect(b.length, w * h * 4);
      // Bars above/below the 16:9 canvas.
      expect(px(b, 80, 5), [0, 0, 0, 255]);
      expect(px(b, 80, 154), [0, 0, 0, 255]);
      // Video content inside the canvas.
      expect(band(b, 40, 120), greaterThan(8));
      expect(px(b, 80, 80)[3], 255);
    });

    test('seek to a different time renders a different frame', () async {
      final a = await seekAndRead(Flicks.fromSeconds(0.1));
      final b = await seekAndRead(Flicks.fromSeconds(1.5));
      var diff = 0;
      for (var i = 0; i < a.length; i++) {
        if (a[i] != b[i]) diff++;
      }
      expect(diff, greaterThan(0));
    });

    test('step moves by whole frames on the project grid', () async {
      await seekAndRead(Flicks.fromSeconds(1.0));
      final fps = 30; // project default
      final before = engine.previewStats(preview)['framesPresented']! as int;
      engine.stepPreview(preview, 3);
      await nextFrame(before);
      expect(
        engine.previewPosition(preview),
        Flicks.fromSeconds(1.0) + 3 * Flicks.perSecond ~/ fps,
      );
    });

    test('after an edit, re-seeking renders the change', () async {
      final t = Flicks.fromSeconds(0.5);
      final before = await seekAndRead(t);
      // Move the clip half a canvas to the right: the left half goes black.
      await engine.execute(project, {
        'cmd': 'clip.set_transform',
        'clipId': clipId,
        'x': 0.5,
      });
      final after = await seekAndRead(t);
      expect(band(before, 40, 120), greaterThan(8));
      var leftSum = 0;
      for (var y = 40; y < 120; y++) {
        for (var x = 0; x < 70; x++) {
          final i = (y * w + x) * 4;
          leftSum += after[i] + after[i + 1] + after[i + 2];
        }
      }
      expect(leftSum, 0, reason: 'left half is background after moving');
      await engine.undo(project);
    });

    test('stats report presented frames and render time', () {
      final s = engine.previewStats(preview);
      expect(s['framesPresented'], greaterThan(0));
      expect(s['renderMsP95'], isA<double>());
    });

    test('edits re-render without a seek (BE-7)', () async {
      await seekAndRead(Flicks.fromSeconds(0.5));
      final before = engine.previewStats(preview)['framesPresented']! as int;
      await engine.execute(project, {
        'cmd': 'clip.set_transform',
        'clipId': clipId,
        'x': 0.25,
      });
      await nextFrame(before);
      await engine.undo(project);
    });

    test('play advances, emits PLAYBACK_STATE, pause stops', () async {
      final states = <PlaybackState>[];
      final sub = engine.events
          .where((e) => e.type == EngineEventType.playbackState)
          .listen((e) => states.add(PlaybackState.fromCode(e.valueI64)));
      engine.seekPreview(preview, 0);
      engine.playPreview(preview);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(engine.previewState(preview).isActive, isTrue);
      final p1 = engine.previewPosition(preview);
      expect(p1, greaterThan(Flicks.fromSeconds(0.1)));
      engine.pausePreview(preview);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(engine.previewState(preview), PlaybackState.paused);
      final p2 = engine.previewPosition(preview);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(engine.previewPosition(preview), p2);
      await sub.cancel();
      expect(states, contains(PlaybackState.playing));
      expect(states.last, PlaybackState.paused);
      final s = engine.previewStats(preview);
      expect(s['avOffsetMs'], isA<double>());
    });

    test(
      'playback stops at the end; play at the end restarts from 0',
      () async {
        engine.setPreviewRate(preview, 4);
        engine.seekPreview(preview, Flicks.fromSeconds(1.5));
        engine.playPreview(preview);
        final sw = Stopwatch()..start();
        while (engine.previewState(preview) != PlaybackState.paused) {
          if (sw.elapsed > const Duration(seconds: 5)) fail('did not stop');
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        final end = engine.previewPosition(preview);
        expect(end, greaterThan(Flicks.fromSeconds(1.9)));
        engine.playPreview(preview);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(engine.previewPosition(preview), lessThan(end));
        engine.pausePreview(preview);
        engine.setPreviewRate(preview, 1);
      },
    );

    test('set_rate outside 0.25–4 is rejected', () {
      expect(
        () => engine.setPreviewRate(preview, 8),
        throwsA(
          isA<EngineException>().having(
            (e) => e.error,
            'error',
            AcError.invalidArgument,
          ),
        ),
      );
    });
  });
}
