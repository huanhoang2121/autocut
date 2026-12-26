// BE-5 through FfiEngine (engine built with FFmpeg): thumbnails and
// waveform on engine/tests/fixtures/media, then EngineVisuals (Dart cache,
// cancel, waveform peaks) on top. Skipped without an FFmpeg engine DLL.

import 'dart:io';
import 'dart:typed_data';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:autocut/features/editor/application/media_visuals.dart';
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

  Future<void> start() async {
    root = Directory.systemTemp.createTempSync('autocut_visuals_');
    engine = FfiEngine(libraryPath: dll);
    await engine.initialize(
      EngineConfig(
        appDataDir: p.join(root.path, 'Autocut'),
        cacheDir: p.join(root.path, 'Cache'),
      ),
    );
  }

  Future<void> stop() async {
    await engine.dispose();
    try {
      root.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may hold a handle briefly.
    }
  }

  group('FfiEngine thumbnails + waveform', skip: skip, () {
    setUpAll(start);
    tearDownAll(stop);

    Future<List<EngineEvent>> thumbs(List<double> seconds) async {
      final events = <EngineEvent>[];
      final task = engine.thumbnails(
        ThumbnailRequest(
          locator: _fixture(_mp4),
          timesFl: [for (final s in seconds) Flicks.fromSeconds(s)],
        ),
      );
      final sub = engine.events
          .where(
            (e) =>
                e.type == EngineEventType.thumbnailReady && e.taskId == task.id,
          )
          .listen(events.add);
      await task.result.timeout(const Duration(seconds: 20));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();
      return events;
    }

    test('thumbnails: RGBA in the box, ascending, then from cache', () async {
      final first = await thumbs([1.5, 0.2, 1.0]);
      expect(first, hasLength(3));
      final times = [for (final e in first) e.data!['time'] as int];
      expect(times, orderedEquals([...times]..sort()));
      expect([for (final e in first) e.valueI64]..sort(), [0, 1, 2]);
      final d = first.first.data!;
      expect(d['width'] as int, lessThanOrEqualTo(160));
      expect(d['height'] as int, lessThanOrEqualTo(90));
      expect(
        first.first.buffer!.length,
        (d['stride'] as int) * (d['height'] as int),
      );
      final again = await thumbs([1.5, 0.2, 1.0]);
      expect(again.every((e) => e.data!['fromCache'] == true), isTrue);
    });

    test('thumbnails of an audio-only file fail with a reason', () async {
      final task = engine.thumbnails(
        ThumbnailRequest(locator: _fixture('tone_pcm_1s.wav'), timesFl: [0]),
      );
      await expectLater(
        task.result,
        throwsA(
          isA<EngineException>().having(
            (e) => e.error,
            'error',
            AcError.unsupportedFormat,
          ),
        ),
      );
    });

    test('waveform: open, generate, read, range check', () async {
      final h = await engine.openWaveform(_fixture('tone_pcm_1s.wav'));
      addTearDown(() => engine.closeWaveform(h));
      var info = engine.waveformInfo(h);
      expect(info.sampleRate, 48000);
      expect(info.bucketCountLevel0, (48000 / 64).ceil());
      final deadline = DateTime.now().add(const Duration(seconds: 20));
      while (info.readyFraction < 1 && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        info = engine.waveformInfo(h);
      }
      expect(info.readyFraction, 1);
      final n = info.bucketCount(2);
      final peaks = Uint16List(n);
      final ready = Uint8List(n);
      engine.readWaveform(h, 2, 0, n, peaks, ready);
      expect(ready.every((r) => r == 1), isTrue);
      expect(peaks.reduce((a, b) => a > b ? a : b), greaterThan(1000));
      expect(
        () => engine.readWaveform(h, 2, 0, n + 1, peaks, ready),
        throwsA(
          isA<EngineException>().having(
            (e) => e.error,
            'error',
            AcError.invalidArgument,
          ),
        ),
      );
      await expectLater(
        engine.openWaveform(_fixture('still_64x48.png')),
        throwsA(
          isA<EngineException>().having(
            (e) => e.error,
            'error',
            AcError.unsupportedFormat,
          ),
        ),
      );
    });
  });

  group('EngineVisuals on FfiEngine', skip: skip, () {
    testWidgets('a relinked file is asked again (F-001 6)', (tester) async {
      await tester.runAsync(start);
      final v = (await tester.runAsync(() async => EngineVisuals(engine)))!;
      Future<void> until(bool Function() done) async {
        for (var i = 0; i < 250 && !done(); i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 40)),
          );
          await tester.pump();
        }
      }

      VisualMedia at(String locator) => VisualMedia(
        locator: locator,
        fingerprint: 'fp-moved',
        isImage: false,
      );
      Float32List? ask(String locator) {
        v.beginTimelineFrame();
        v.thumbnail(at(locator), 0.2, tileSeconds: 0.5);
        return v.peaks(at(locator), 0, 0.01, 50);
      }

      final gone = '${_fixture(_mp4)}.khong-co';
      ask(gone);
      await tester.pump();
      await until(() => v.runningTasks == 0);
      ask(gone);
      await tester.pump();
      expect(v.runningTasks, 0); // given up
      Float32List? peaks;
      await until(() {
        peaks = ask(_fixture(_mp4));
        return v.cachedImages > 0 && peaks != null;
      });
      expect(v.cachedImages, greaterThan(0));
      expect(peaks, isNotNull);
      await tester.runAsync(() async => v.dispose());
    });

    testWidgets('timeline tiles load, cache, and cancel off-screen', (
      tester,
    ) async {
      await tester.runAsync(start);
      // Created outside the fake-async zone so engine events reach it.
      final v = (await tester.runAsync(() async => EngineVisuals(engine)))!;

      /// Real time passes (engine threads), then a frame flushes the
      /// test-zone microtasks and post-frame callbacks.
      Future<void> settle(bool Function() done, {int seconds = 20}) async {
        final end = DateTime.now().add(Duration(seconds: seconds));
        while (!done() && DateTime.now().isBefore(end)) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 40)),
          );
          await tester.pump();
        }
      }

      const media = VisualMedia(locator: '', fingerprint: 'x', isImage: false);
      expect(v.thumbnail(media, 0), isNull); // no locator: nothing asked
      final mp4 = VisualMedia(
        locator: _fixture(_mp4),
        fingerprint: 'fp-mp4',
        isImage: false,
      );
      final wav = VisualMedia(
        locator: _fixture('tone_pcm_1s.wav'),
        fingerprint: 'fp-wav',
        isImage: false,
      );

      // Frame 1: two tiles + waveform visible.
      v.beginTimelineFrame();
      v.thumbnail(mp4, 0.2, tileSeconds: 0.5);
      v.thumbnail(mp4, 1.2, tileSeconds: 0.5);
      v.peaks(wav, 0, 0.01, 100);
      await tester.pump(); // post-frame flush starts the work
      expect(v.runningTasks, 1);

      await settle(() => v.cachedImages >= 2 && v.runningTasks == 0);
      expect(v.cachedImages, 2);
      v.beginTimelineFrame();
      expect(v.thumbnail(mp4, 0.2, tileSeconds: 0.5), isNotNull);
      final img = v.thumbnail(mp4, 1.2, tileSeconds: 0.5)!;
      expect(img.width, lessThanOrEqualTo(160));

      // Waveform opened by the flush; peaks arrive once generated.
      Float32List? peaks;
      await settle(() {
        peaks = v.peaks(wav, 0, 0.01, 100);
        return peaks != null && peaks!.every((x) => x >= 0);
      });
      expect(peaks, isNotNull);
      expect(peaks!.every((x) => x >= 0), isTrue);
      expect(peaks!.reduce((a, b) => a > b ? a : b), greaterThan(0.05));
      // Past the end of the 1 s file: not generated / no data.
      expect(v.peaks(wav, 5, 0.01, 10)!.every((x) => x < 0), isTrue);

      // Frame 2 asks for new tiles, frame 3 scrolls them away: cancelled.
      v.beginTimelineFrame();
      v.thumbnail(mp4, 0.6, tileSeconds: 0.1);
      v.thumbnail(mp4, 0.9, tileSeconds: 0.1);
      await tester.pump();
      final started = v.runningTasks;
      v.beginTimelineFrame();
      await tester.pump();
      await settle(() => v.runningTasks == 0, seconds: 10);
      expect(started, 1);
      expect(v.runningTasks, 0);

      v.dispose();
      await tester.runAsync(stop);
    });
  });
}
