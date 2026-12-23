// The caption calls on the native engine (F-036): bindings, errors, and the
// commands and queries the app uses.

import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:autocut/features/captions/application/captions_controller.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

void main() {
  final dll = findEngineDll(ffmpegOnly: true);
  final media = '../engine/tests/fixtures/media';
  final fixture = File('$media/h264_aac_320x180_2s.mp4').absolute.path;

  test('real engine', skip: dll == null ? 'no engine DLL' : null, () async {
    final root = makeTempRoot();
    final engine = FfiEngine(libraryPath: dll);
    await engine.initialize(
      EngineConfig(
        appDataDir: p.join(root.path, 'Autocut'),
        cacheDir: p.join(root.path, 'Cache'),
      ),
    );
    addTearDown(engine.dispose);
    final info = AsrInfo.fromJson(await engine.asrInfo());
    expect(info.cacheBytes, 0);
    final h = await engine.createProject(p.join(root.path, 'P'), name: 'P');
    final probe = await engine.probe(fixture).result;
    final m = await engine.execute(h, {
      'cmd': 'media.add',
      'locator': fixture,
      'probe': probe.json,
    });
    await engine.execute(h, {'cmd': 'clip.insert', 'mediaId': m['mediaId']});

    if (info.available) {
      // A test tone: no speech, but the whole path runs.
      final seen = <String?>{};
      final task = engine.startAsr(h, {'maxWords': 3});
      final sub = task.progress.listen(
        (e) => seen.add(e.detail?['stage'] as String?),
      );
      final r = await task.result;
      await sub.cancel();
      expect(r['clips'], hasLength(1));
      expect(seen, contains('loading'));
      expect((await engine.asrInfo())['cacheBytes'], greaterThan(0));
      expect((await engine.asrInfo(clearCache: true))['cacheBytes'], 0);
      await expectLater(
        engine.startAsr(h, {
          'clipIds': ['nope'],
        }).result,
        throwsA(isA<EngineException>()),
      );
    } else {
      expect(info.reason, isNotEmpty);
      await expectLater(
        engine.startAsr(h, const {}).result,
        throwsA(
          isA<EngineException>().having(
            (e) => e.error,
            'error',
            AcError.modelMissing,
          ),
        ),
      );
    }

    await engine.execute(h, {
      'cmd': 'captions.add',
      'text': 'Xin chào cả nhà',
      'startFl': 0,
    });
    final t = TimelineModel.fromProjectJson(await engine.getJson(h, 'project'));
    expect(t.captions.single.text!.content, 'Xin chào cả nhà');
    expect(t.captions.single.captionEdited, isTrue);
    final srt = await engine.getJson(h, 'captions.srt');
    expect(srt['srt'], contains('00:00:00,000 --> 00:00:01,000'));
    await engine.closeProject(h);
  });
}
