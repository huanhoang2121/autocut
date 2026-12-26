// Automatic music volume on the native engine (F-071): find the scenes, put
// the points, move one, undo, save and open again, export. Needs a DLL with
// ABI 0.14; an older one must say so and stay out of the way.

import 'dart:io';
import 'dart:typed_data';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/music_volume/domain/volume_points.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

Matcher _fails(String m) =>
    throwsA(isA<EngineException>().having((e) => e.message, 'message', m));

void main() {
  final dll = findEngineDll(ffmpegOnly: true);
  const media = '../engine/tests/fixtures/media';

  group('real engine', skip: dll == null ? 'no engine DLL' : null, () {
    late Directory root;
    late FfiEngine engine;
    late ProjectHandle h;
    late String video;
    late String song;

    Future<JsonMap> run(JsonMap c) => engine.execute(h, c);
    Future<String> add(String name) async {
      final path = File('$media/$name').absolute.path;
      final probe = await engine.probe(path).result;
      final r = await run({
        'cmd': 'media.add',
        'locator': path,
        'probe': probe.json,
      });
      return r['mediaId']! as String;
    }

    Future<TimelineModel> model() async =>
        TimelineModel.fromProjectJson(await engine.getJson(h, 'project'));
    Future<VolumeKeyframes?> points() async =>
        (await model()).clipById(song)!.volumeKf;
    double at(double s) {
      final t = Flicks.fromSeconds(s);
      return engine.sampleVolume(h, song, t, t + 1, 2).first;
    }

    setUp(() async {
      root = makeTempRoot();
      engine = FfiEngine(libraryPath: dll);
      await engine.initialize(
        EngineConfig(
          appDataDir: p.join(root.path, 'Autocut'),
          cacheDir: p.join(root.path, 'Cache'),
        ),
      );
      h = await engine.createProject(p.join(root.path, 'P'), name: 'P');
      final v = await add('h264_aac_320x180_2s.mp4');
      final r = await run({'cmd': 'clip.insert', 'mediaId': v});
      video = (r['created']! as List).first as String;
      // The picture only: a tone is no speech, but it has to be listened to.
      final m = await run({
        'cmd': 'music.add',
        'mediaIds': [await add('tone_mono_m12dbfs_2s.wav')],
        'atFl': 0,
      });
      song = (m['clipIds']! as List).first as String;
    });
    tearDown(() async {
      try {
        await engine.closeProject(h);
      } on EngineException {
        // Closed by the test.
      }
      await engine.dispose();
    });

    test('an older engine says that it cannot', () async {
      if (engine.canAutoVolume) {
        expect(engine.abiVersion.$2, greaterThanOrEqualTo(14));
        return;
      }
      expect(engine.abiVersion.$2, lessThan(14));
      await expectLater(
        () async => engine.analyzeMusicScenes(h, 'voice').result,
        throwsA(isA<EngineException>()),
      );
      expect(
        () => engine.sampleVolume(h, song, 0, 10, 2),
        throwsA(isA<EngineException>()),
      );
    });

    test('find, apply, move a point, undo, reopen, export', () async {
      if (!engine.canAutoVolume) {
        markTestSkipped('engine ${engine.abiVersion} is older than 0.14');
        return;
      }
      // A tone has no speech: said by hand, so that there is something to do.
      final half = Flicks.fromSeconds(1);
      final end = (await model()).mainEndFl;
      await run({
        'cmd': 'scene.set_kind',
        'startFl': half,
        'endFl': end,
        'kind': 'speech',
      });
      final kinds = (await model()).clipById(video)!.sceneKinds;
      expect(kinds.single.kind, SceneKind.speech);

      final JsonMap found;
      try {
        found = await engine.analyzeMusicScenes(h, 'scenes').result;
      } on EngineException catch (e) {
        if (e.error != AcError.modelMissing) rethrow;
        markTestSkipped('no speech model beside this DLL');
        return;
      }
      final scenes = Scene.listFrom(found['scenes']);
      expect(scenes.first.startFl, 0);
      expect(scenes.last.endFl, end);
      expect(scenes.last.kind, SceneKind.speech);
      expect(scenes.last.manual, isTrue);
      expect(found['signature'], isNotEmpty);
      expect(found['cutsFl'], isA<List<Object?>>());

      JsonMap command([JsonMap more = const {}]) => {
        'cmd': 'music.auto_volume.apply',
        'clipIds': [song],
        'mode': 'scenes',
        'signature': found['signature'],
        'scenes': found['scenes'],
        'cutsFl': found['cutsFl'],
        'levels': VolumeLevels.sceneDefaults.toJson(),
        ...more,
      };
      await expectLater(
        run(command({'signature': 'other'})),
        _fails('scenes_outdated'),
      );
      final r = await run(command());
      expect(r['count'], 1);
      expect(r['clamped'], isFalse);
      var kf = (await points())!;
      expect(kf.mode, VolumeMode.scenes);
      expect(kf.levels![SceneKind.speech], closeTo(0.2, 1e-6));
      expect(kf.inside, isNotEmpty);
      expect(at(1), closeTo(0.2, 0.01));
      expect(at(1.8), closeTo(0.2, 0.01));
      expect(at(0.01), greaterThan(0.6));

      Future<Map<Object?, Object?>> status() async =>
          ((await engine.getJson(h, 'music_volume'))['clips']! as List)
              .cast<Map<Object?, Object?>>()
              .firstWhere((c) => c['clipId'] == song);
      expect(await status(), containsPair('stale', false));
      expect(await status(), containsPair('mode', 'scenes'));

      // A drag: many updates, one step.
      final depth = (await engine.getHistory(h))['depth']! as int;
      final p1 = kf.inside.last;
      await engine.beginTransaction(h, 'Volume point');
      for (final g in [0.3, 0.4, 0.5]) {
        await run({
          'cmd': 'clip.volume_kf.update',
          'clipId': song,
          'pointId': p1.id,
          'gain': g,
        });
      }
      await engine.commitTransaction(h);
      expect((await engine.getHistory(h))['depth'], depth + 1);
      kf = (await points())!;
      expect(kf.byId(p1.id)!.gain, closeTo(0.5, 1e-6));
      expect(kf.byId(p1.id)!.user, isTrue);
      expect(await status(), containsPair('userPoints', 1));

      // Points by hand: the engine tells how many.
      await expectLater(
        run(command()),
        throwsA(
          isA<EngineException>()
              .having((e) => e.message, 'message', 'user_points_exist')
              .having((e) => e.data?['userPoints'], 'userPoints', 1),
        ),
      );
      expect((await run(command({'userPoints': 'keep'})))['keptUserPoints'], 1);
      await engine.undo(h);
      await engine.undo(h);
      expect((await points())!.byId(p1.id)!.gain, closeTo(p1.gain, 1e-6));
      await engine.redo(h);
      final before = [for (final x in (await points())!.points) x.gain];

      // Add, switch off, delete.
      final added = await run({
        'cmd': 'clip.volume_kf.add',
        'clipId': song,
        'timelineFl': Flicks.fromSeconds(0.5),
      });
      expect((await points())!.byId(added['pointId']! as String), isNotNull);
      await run({
        'cmd': 'clip.volume_kf.set_enabled',
        'clipIds': [song],
        'enabled': false,
      });
      expect(at(1.5), closeTo(1, 1e-6));
      await run({
        'cmd': 'clip.volume_kf.set_enabled',
        'clipIds': [song],
        'enabled': true,
      });
      await run({
        'cmd': 'clip.volume_kf.delete',
        'clipId': song,
        'pointIds': [added['pointId']],
      });

      // Saved with the project.
      await engine.saveProjectNow(h);
      final dir = p.join(root.path, 'P');
      await engine.closeProject(h);
      for (var i = 0; ; i++) {
        try {
          h = (await engine.openProject(dir)).handle;
          break;
        } on EngineException catch (e) {
          if (e.error != AcError.projectLocked || i >= 50) rethrow;
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      }
      expect([for (final x in (await points())!.points) x.gain], before);
      expect(await status(), containsPair('stale', false));

      // The exported file, music only: its sound goes down with the line.
      // Fades would hide the start.
      final depthNow = (await engine.getHistory(h))['depth']! as int;
      await run({
        'cmd': 'clip.set_muted',
        'clipIds': [video],
        'muted': true,
      });
      await run({
        'cmd': 'clip.set_fade',
        'clipIds': [song],
        'inFl': 0,
        'outFl': 0,
      });
      await run({
        'cmd': 'clip.volume_kf.update',
        'clipId': song,
        'pointId': p1.id,
        'gain': 0.2,
      });
      final want = at(0.1) / at(1.7);
      expect(want, greaterThan(2));
      final out = p.join(root.path, 'out.mp4');
      await engine.startExport(h, const ExportSettings(), out).result;
      final w = await engine.openWaveform(out);
      try {
        var info = engine.waveformInfo(w);
        for (var i = 0; info.readyFraction < 1 && i < 200; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          info = engine.waveformInfo(w);
        }
        final n = info.bucketCount(2);
        final peaks = Uint16List(n);
        engine.readWaveform(w, 2, 0, n, peaks, Uint8List(n));
        final loud = peaks[(n * 0.05).round()];
        final low = peaks[(n * 0.85).round()];
        expect(loud / low, closeTo(want, want * 0.15));
      } finally {
        engine.closeWaveform(w);
      }
      while ((await engine.getHistory(h))['depth'] != depthNow) {
        await engine.undo(h);
      }

      // The kind of a scene changes: said, not done.
      await run({'cmd': 'scene.clear_kind', 'startFl': 0, 'endFl': end});
      expect(await status(), containsPair('stale', true));
      expect([for (final x in (await points())!.points) x.gain], before);
      await run({
        'cmd': 'clip.volume_kf.clear',
        'clipIds': [song],
      });
      expect(await points(), isNull);
      await run({
        'cmd': 'clip.delete',
        'clipIds': [video],
      });
      await expectLater(
        () async => engine.analyzeMusicScenes(h, 'voice').result,
        _fails('no_main_clip'),
      );
    });
  });
}
