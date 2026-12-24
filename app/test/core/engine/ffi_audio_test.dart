// Music, roles, listening and voiceover through FfiEngine (F-018, F-020).
//
// The recorder part opens a capture device, so it runs only when the engine
// is told to use its made-up one: AUTOCUT_MIC=null must be set in the
// environment before the test process starts, and the DLL must know it.

import 'dart:convert';
import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

int _sec(double s) => Flicks.fromSeconds(s);

bool _nullMic(String dll) =>
    Platform.environment['AUTOCUT_MIC'] == 'null' &&
    latin1.decode(File(dll).readAsBytesSync()).contains('AUTOCUT_MIC');

void main() {
  final dll = findEngineDll();

  group('sound on the engine', skip: dll == null ? 'no engine DLL' : null, () {
    late FfiEngine engine;
    late Directory root;
    late ProjectHandle h;
    late bool current;

    setUpAll(() async {
      root = Directory.systemTemp.createTempSync('autocut_audio_');
      engine = FfiEngine(libraryPath: dll);
      await engine.initialize(
        EngineConfig(
          appDataDir: p.join(root.path, 'Autocut'),
          cacheDir: p.join(root.path, 'Autocut', 'Cache'),
        ),
      );
      current = engine.abiVersion.$2 >= 9;
      h = await engine.createProject(p.join(root.path, 'P'), name: 'P');
    });
    tearDownAll(() async {
      await engine.dispose();
      try {
        root.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows may hold a handle briefly.
      }
    });

    test('an engine without these functions says so', () async {
      if (current) return markTestSkipped('engine 0.9');
      for (final call in [
        () => engine.playAudition('x.mp3'),
        () => engine.openRecorder(h),
        () => engine.listRecordings(h),
      ]) {
        await expectLater(
          call(),
          throwsA(
            isA<EngineException>().having(
              (e) => e.error,
              'error',
              AcError.notImplemented,
            ),
          ),
        );
      }
    });

    test('listening: a missing file; no recordings yet', () async {
      if (!current || !engineDllHasFfmpeg(dll!)) {
        return markTestSkipped('needs engine 0.9 with FFmpeg');
      }
      await expectLater(
        engine.playAudition(p.join(root.path, 'none.mp3')),
        throwsA(
          isA<EngineException>().having(
            (e) => e.message,
            'message',
            'media_not_found',
          ),
        ),
      );
      expect(engine.auditionState().playing, isFalse);
      expect(await engine.listRecordings(h), isEmpty);
    });

    test('record on the made-up microphone, place, undo, discard', () async {
      if (!current || !_nullMic(dll!)) {
        return markTestSkipped('needs engine 0.9 and AUTOCUT_MIC=null');
      }
      final found = await engine.audioInputs();
      expect(found.access, isNot(MicAccess.denied));
      final r = await engine.openRecorder(h);
      await expectLater(
        engine.openRecorder(h),
        throwsA(
          isA<EngineException>().having((e) => e.message, 'm', 'mic_busy'),
        ),
      );
      expect(engine.recorderStatus(r).state, RecorderState.metering);
      for (var i = 0; i < 2; i++) {
        await engine.startRecorder(r, atFl: _sec(1), maxFl: _sec(60));
        expect(engine.recorderStatus(r).state, RecorderState.recording);
        await Future<void>.delayed(const Duration(milliseconds: 1500));
        expect(engine.recorderStatus(r).elapsedFl, greaterThan(_sec(0.5)));
        final made = await engine.stopRecorder(r);
        expect(made.reason, RecordStop.user);
        expect(made.atFl, _sec(1));
        expect(made.durationFl, greaterThan(_sec(0.5)));
        expect(
          [for (final x in await engine.listRecordings(h)) x.id],
          [made.id],
        );
        final added = await engine.execute(h, {
          'cmd': 'voice.add',
          'recordingId': made.id,
          'atFl': made.atFl,
          'name': 'Thu âm 1',
        });
        expect(added['clipId'], isNotNull);
        final doc = jsonEncode(await engine.getJson(h, 'project'));
        expect(doc, contains('"role":"voice"'));
        expect(doc, contains('Thu âm 1'));
        expect(await engine.listRecordings(h), isEmpty);
        await expectLater(
          engine.discardRecording(h, made.id),
          throwsA(isA<EngineException>()),
        );
        await engine.undo(h);
        await engine.discardRecording(h, made.id);
        expect(await engine.listRecordings(h), isEmpty);
      }
      await engine.closeRecorder(r);
    });
  });
}
