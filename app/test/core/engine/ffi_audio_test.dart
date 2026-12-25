// Music, roles, listening and voiceover through FfiEngine (F-018, F-020).
//
// The recorder part opens a capture device, so it runs only when the engine
// is told to use its made-up one: AUTOCUT_MIC=null must be set in the
// environment before the test process starts, and the DLL must know it.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

int _sec(double s) => Flicks.fromSeconds(s);

bool _nullMic(String dll) =>
    Platform.environment['AUTOCUT_MIC'] == 'null' &&
    latin1.decode(File(dll).readAsBytesSync()).contains('AUTOCUT_MIC');

/// Mono 16-bit 48 kHz square wave.
Uint8List _wav({required int seconds}) {
  const rate = 48000;
  final n = rate * seconds * 2;
  final b = ByteData(44 + n);
  void tag(int at, String s) {
    for (var i = 0; i < 4; i++) {
      b.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  b.setUint32(4, 36 + n, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  b
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, rate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  tag(36, 'data');
  b.setUint32(40, n, Endian.little);
  for (var i = 0; i < n ~/ 2; i++) {
    b.setInt16(44 + i * 2, i ~/ 60 % 2 == 0 ? 8000 : -8000, Endian.little);
  }
  return b.buffer.asUint8List();
}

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

    test('sound of a file as a song; an older engine says so', () async {
      final src = p.join(root.path, 'tone.wav');
      File(src).writeAsBytesSync(_wav(seconds: 3));
      final out = p.join(root.path, 'tone_part');
      final request = AudioExtractRequest(
        locator: src,
        startFl: _sec(0.5),
        endFl: _sec(2),
        outPath: out,
      );
      Matcher fails(AcError e, String m) => throwsA(
        isA<EngineException>()
            .having((x) => x.error, 'error', e)
            .having((x) => x.message, 'message', startsWith(m)),
      );
      if (!engine.canExtractAudio) {
        await expectLater(
          engine.extractAudio(request).result,
          fails(AcError.notImplemented, 'not_implemented'),
        );
        return;
      }
      if (!engineDllHasFfmpeg(dll!)) return markTestSkipped('needs FFmpeg');
      final made = await engine.extractAudio(request).result;
      expect(made.path, contains('tone_part.'));
      expect(File(made.path).lengthSync(), made.bytes);
      expect(made.durationFl, closeTo(_sec(1.5), _sec(0.05)));
      expect(made.fingerprint, isNotEmpty);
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
