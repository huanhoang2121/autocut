// Volume points, scenes and automatic music volume on the fake engine, after
// docs/03-architecture/m3-music-auto-volume.md (F-071).

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/music_volume/domain/volume_geometry.dart';
import 'package:autocut/features/music_volume/domain/volume_points.dart';
import 'package:flutter_test/flutter_test.dart';

int sec(num s) => Flicks.fromSeconds(s.toDouble());

Matcher fails(String m) =>
    throwsA(isA<EngineException>().having((e) => e.message, 'message', m));

class _Doc {
  _Doc(this.engine, this.h);

  final FakeEngine engine;
  final ProjectHandle h;
  late final String video;
  late final String song;

  /// 20 s of video, speech at 5-9 s, and a song under all of it.
  static Future<_Doc> open() async {
    final engine = FakeEngine(
      options: const FakeEngineOptions(
        probeDelay: Duration.zero,
        progressInterval: Duration(milliseconds: 5),
      ),
    );
    engine.autoVolume
      ..duration = const Duration(milliseconds: 20)
      ..speech = [(5, 9)];
    addTearDown(engine.dispose);
    await engine.initialize(
      const EngineConfig(appDataDir: 'mem', cacheDir: 'mem/cache'),
    );
    final d = _Doc(engine, await engine.createProject('/p/v', name: 'T'));
    final v = await d.media('/v.mp4', 60, video: true);
    final c = await d.run({
      'cmd': 'clip.insert',
      'mediaId': v,
      'srcInFl': 0,
      'srcOutFl': sec(20),
    });
    d.video = (c['created']! as List).single as String;
    final m = await d.run({
      'cmd': 'music.add',
      'mediaIds': [await d.media('/s.mp3', 60)],
      'atFl': 0,
    });
    d.song = (m['clipIds']! as List).single as String;
    return d;
  }

  Future<JsonMap> run(JsonMap c) => engine.execute(h, c);

  Future<String> media(String path, num s, {bool video = false}) async {
    engine.registerMedia(path, {
      'durationFl': sec(s),
      if (!video) 'video': null,
    });
    final r = await run({
      'cmd': 'media.add',
      'locator': path,
      'probe': engine.probeSync(path),
    });
    return (r['created']! as List).single as String;
  }

  Future<TimelineModel> get model async =>
      TimelineModel.fromProjectJson(await engine.getJson(h, 'project'));
  Future<TimelineClip> clip([String? id]) async =>
      (await model).clipById(id ?? song)!;

  Future<JsonMap> find([String mode = 'voice']) =>
      engine.analyzeMusicScenes(h, mode).result;

  JsonMap command(JsonMap found, String mode, [JsonMap more = const {}]) => {
    'cmd': 'music.auto_volume.apply',
    'mode': mode,
    'signature': found['signature'],
    'scenes': found['scenes'],
    'cutsFl': found['cutsFl'],
    'levels': VolumeLevels.defaultsOf(VolumeMode.values.byName(mode)).toJson(),
    ...more,
  };

  Future<JsonMap> apply([
    String mode = 'voice',
    JsonMap more = const {},
  ]) async => run(command(await find(mode), mode, more));

  double at(num s) => engine.sampleVolume(h, song, sec(s), sec(s) + 1, 2).first;

  Future<Map<Object?, Object?>?> status() async =>
      ((await engine.getJson(h, 'music_volume'))['clips']! as List)
          .cast<Map<Object?, Object?>>()
          .firstOrNull;
}

void main() {
  test(
    'voice: down to 0.2 when speech starts, up in the second after',
    () async {
      final d = await _Doc.open();
      final found = await d.find();
      expect(found['speechSource'], 'vad');
      final scenes = Scene.listFrom(found['scenes']);
      expect(
        [for (final s in scenes) (s.kind, s.startFl, s.endFl)],
        [
          (SceneKind.broll, 0, sec(5)),
          (SceneKind.speech, sec(5), sec(9)),
          (SceneKind.broll, sec(9), sec(20)),
        ],
      );
      final r = await d.apply();
      expect((r['count'], r['clamped'], r['skipped']), (1, false, 0));
      expect(d.at(0), 1);
      expect(d.at(3.9), closeTo(1, 1e-6));
      expect(d.at(4.5), closeTo(0.6, 1e-3));
      expect(d.at(5), closeTo(0.2, 1e-6));
      expect(d.at(8.9), closeTo(0.2, 1e-6));
      expect(d.at(10), closeTo(1, 1e-3));

      final c = await d.clip();
      expect(c.volumeKf!.mode, VolumeMode.voice);
      expect(c.volumeKf!.userPoints, 0);
      expect(c.lineOfPoint(c.volumeKf!.points.first), closeTo(sec(4), 10));
      expect(await d.status(), containsPair('stale', false));

      // One step, there and back.
      await d.engine.undo(d.h);
      expect((await d.clip()).volumeKf, isNull);
      expect(await d.status(), isNull);
      await d.engine.redo(d.h);
      expect((await d.clip()).volumeKf, isNotNull);
    },
  );

  test('the line survives split and trim; stale after moving', () async {
    final d = await _Doc.open();
    await d.apply();
    await d.run({'cmd': 'clip.split', 'clipId': d.song, 'atFl': sec(7)});
    final music = (await d.model).musicClips.toList();
    expect(music, hasLength(2));
    expect(music.last.volumeKf!.points, hasLength(4));
    expect(music.last.volumeKf!.inside, hasLength(2));
    double at(TimelineClip c, num s) =>
        d.engine.sampleVolume(d.h, c.id, sec(s), sec(s) + 1, 2).first;
    expect(at(music.first, 4.5), closeTo(0.6, 1e-3));
    expect(at(music.last, 7.5), closeTo(0.2, 1e-3));

    // The video changed: said, not done again by itself.
    expect(await d.status(), containsPair('stale', false));
    await d.run({
      'cmd': 'clip.trim',
      'clipId': d.video,
      'edge': 'end',
      'deltaFl': -sec(2),
    });
    expect(await d.status(), containsPair('stale', true));
  });

  test('scenes set by hand; an old result is refused', () async {
    final d = await _Doc.open();
    final old = await d.find('scenes');
    await d.run({
      'cmd': 'scene.set_kind',
      'startFl': 0,
      'endFl': sec(3),
      'kind': 'film',
    });
    await expectLater(
      d.run(d.command(old, 'scenes')),
      fails('scenes_outdated'),
    );
    final scenes = Scene.listFrom((await d.find('scenes'))['scenes']);
    expect((scenes.first.kind, scenes.first.manual), (SceneKind.film, true));
    await d.apply('scenes');
    expect(d.at(1), closeTo(0.15, 1e-6));
    expect(d.at(12), closeTo(0.7, 1e-6));
    // In voice mode the kinds do not count.
    expect(
      Scene.listFrom((await d.find())['scenes']).first.kind,
      SceneKind.broll,
    );
    await d.run({'cmd': 'scene.clear_kind', 'startFl': 0, 'endFl': sec(3)});
    expect((await d.clip(d.video)).sceneKinds, isEmpty);
    await expectLater(
      d.run({
        'cmd': 'scene.set_kind',
        'startFl': 0,
        'endFl': 1,
        'kind': 'party',
      }),
      fails('bad_kind'),
    );
  });

  test('points: add, change, neighbours, delete, off, clear', () async {
    final d = await _Doc.open();
    Future<String> add(num at, [double? gain]) async =>
        (await d.run({
              'cmd': 'clip.volume_kf.add',
              'clipId': d.song,
              'timelineFl': sec(at),
              'gain': ?gain,
            }))['pointId']!
            as String;
    final a = await add(2, 0.5);
    final b = await add(6, 1);
    expect(await add(4), isNot(anyOf(a, b)));
    expect(d.at(4), closeTo(0.75, 1e-3));
    expect(await add(6.01), b);
    await d.run({
      'cmd': 'clip.volume_kf.update',
      'clipId': d.song,
      'pointId': a,
      'timelineFl': sec(9),
      'gain': 0.3,
    });
    final c = await d.clip();
    final moved = c.lineOfPoint(c.volumeKf!.byId(a)!);
    expect(moved, lessThan(sec(4)));
    expect(moved, greaterThan(sec(3.9)));
    await expectLater(
      d.run({
        'cmd': 'clip.volume_kf.update',
        'clipId': d.song,
        'pointId': a,
        'gain': 3,
      }),
      fails('bad_gain'),
    );
    await d.run({
      'cmd': 'clip.volume_kf.set_enabled',
      'clipIds': [d.song],
      'enabled': false,
    });
    expect(d.at(3), 1);
    await d.run({
      'cmd': 'clip.volume_kf.delete',
      'clipId': d.song,
      'pointIds': [a],
    });
    expect((await d.clip()).volumeKf!.points, hasLength(2));
    await expectLater(
      d.run({
        'cmd': 'clip.volume_kf.delete',
        'clipId': d.song,
        'pointIds': [a],
      }),
      fails('point_not_found'),
    );
    await d.run({
      'cmd': 'clip.volume_kf.clear',
      'clipIds': [d.song],
    });
    expect((await d.clip()).volumeKf, isNull);
  });

  test('points by hand: asked, kept, overwritten', () async {
    final d = await _Doc.open();
    await d.apply();
    final p = (await d.clip()).volumeKf!.points[1];
    await d.run({
      'cmd': 'clip.volume_kf.update',
      'clipId': d.song,
      'pointId': p.id,
      'gain': 0.4,
      'timelineFl': sec(5.5),
    });
    await expectLater(
      d.apply(),
      throwsA(
        isA<EngineException>()
            .having((e) => e.message, 'message', 'user_points_exist')
            .having((e) => e.data?['userPoints'], 'count', 1),
      ),
    );
    final kept = await d.apply('voice', {'userPoints': 'keep'});
    expect(kept['keptUserPoints'], 1);
    var c = await d.clip();
    expect(c.volumeKf!.points, hasLength(4)); // Not made again beside it.
    expect(d.at(5.5), closeTo(0.4, 1e-3));
    await d.apply('voice', {'userPoints': 'overwrite'});
    c = await d.clip();
    expect(c.volumeKf!.userPoints, 0);
    expect(d.at(5), closeTo(0.2, 1e-6));
  });

  test(
    'volume reset in the same step; a silent speech level is raised',
    () async {
      final d = await _Doc.open();
      await d.run({
        'cmd': 'clip.set_volume',
        'clipIds': [d.song],
        'volume': 0.2,
      });
      final r = await d.apply('voice', {
        'resetVolume': true,
        'levels': {'speech': 0.05, 'broll': 1.0},
      });
      expect(r['clamped'], isTrue);
      expect((await d.clip()).volume, 1);
      expect(d.at(6), closeTo(0.1, 1e-6));
      await d.engine.undo(d.h);
      expect((await d.clip()).volume, closeTo(0.2, 1e-9));
    },
  );

  test('no speech, no model, cancel', () async {
    final d = await _Doc.open();
    d.engine.autoVolume.speech = [];
    await d.apply();
    expect(d.at(6), 1);
    expect((await d.clip()).volumeKf!.points, isNotEmpty);
    d.engine.autoVolume.modelMissing = true;
    await expectLater(
      d.find(),
      throwsA(
        isA<EngineException>().having(
          (e) => e.error,
          'error',
          AcError.modelMissing,
        ),
      ),
    );
    d.engine.autoVolume
      ..modelMissing = false
      ..duration = const Duration(seconds: 5);
    final task = d.engine.analyzeMusicScenes(d.h, 'voice');
    final done = expectLater(
      task.result,
      throwsA(isA<TaskCancelledException>()),
    );
    await d.engine.cancelTask(task.id);
    await done;
  });

  test('no video; clips that cannot be read; another song', () async {
    final d = await _Doc.open();
    await d.apply();
    await d.run({
      'cmd': 'music.replace',
      'clipId': d.song,
      'mediaId': await d.media('/t.mp3', 60),
    });
    expect(await d.status(), containsPair('stale', false));
    d.engine.autoVolume.unreadable = {d.video};
    final found = await d.find();
    expect((found['skipped']! as List).single, containsPair('clipId', d.video));
    expect(Scene.listFrom(found['scenes']).single.kind, SceneKind.broll);
    await d.run({
      'cmd': 'clip.delete',
      'clipIds': [d.video],
    });
    await expectLater(d.find(), fails('no_main_clip'));
  });

  test('the drawn line: one call for many paints', () async {
    final d = await _Doc.open();
    await d.apply();
    final curves = VolumeCurves(
      (id, a, b, n) => d.engine.sampleVolume(d.h, id, a, b, n),
    );
    final c = await d.clip();
    d.engine.autoVolume.samples = 0;
    final line = curves.of(c, sec(3), sec(8), sec(0.05))!;
    for (var i = 0; i < 40; i++) {
      // Scrolling inside what is already there.
      expect(
        curves.of(c, sec(3) + sec(0.05) * i, sec(8), sec(0.05)),
        same(line),
      );
    }
    expect(d.engine.autoVolume.samples, 1);
    expect(line.at(sec(4.5)), closeTo(0.6, 0.02));
    expect(curves.gainAt(c, sec(6)), closeTo(0.2, 1e-6));
    expect(curves.of(c, sec(3), sec(8), sec(0.05)), same(line));
    curves.of(await d.clip(), sec(3), sec(8), sec(0.05));
    expect(d.engine.autoVolume.samples, 3);
  });
}
