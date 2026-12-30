// Picture and sound into one file through FfiEngine (F-062).
import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

void main() {
  final dll = findEngineDll();
  group('remux on the engine', skip: dll == null ? 'no engine DLL' : null, () {
    late FfiEngine engine;
    late Directory root;
    final media = p.join('..', 'engine', 'tests', 'fixtures', 'media');
    final video = p.join(media, 'h264_bframes_2s.mp4');
    final sound = p.join(media, 'h264_aac_320x180_2s.mp4');

    setUpAll(() async {
      root = Directory.systemTemp.createTempSync('autocut_remux_');
      engine = FfiEngine(libraryPath: dll);
      await engine.initialize(
        EngineConfig(
          appDataDir: p.join(root.path, 'Autocut'),
          cacheDir: p.join(root.path, 'Autocut', 'Cache'),
        ),
      );
    });
    tearDownAll(() async {
      await engine.dispose();
      root.deleteSync(recursive: true);
    });

    test('joins, and never writes over a file', () async {
      if (!engine.canRemux) return markTestSkipped('older engine DLL');
      final to = p.join(root.path, 'Tiếng Việt.mp4');
      final r = await engine.remux([video, sound], to).result;
      expect(File(to).lengthSync(), r.bytes);
      expect(Flicks.toSeconds(r.videoFl), closeTo(2, 0.1));
      expect(Flicks.toSeconds(r.audioFl), closeTo(2, 0.1));
      await expectLater(
        engine.remux([video, sound], to).result,
        throwsA(
          isA<EngineException>().having(
            (e) => e.message,
            'message',
            startsWith('target_exists'),
          ),
        ),
      );
      expect(root.listSync().where((f) => f.path.endsWith('.part')), isEmpty);
    });
  });
}
