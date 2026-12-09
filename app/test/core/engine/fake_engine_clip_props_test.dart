// FakeEngine commands used by FE-5 (media.add / clip.insert) and FE-7
// (transform, crop, volume, mute, detach audio, move_many trackDelta,
// project.set_creator).

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:flutter_test/flutter_test.dart';

const _cfg = EngineConfig(appDataDir: 'mem', cacheDir: 'mem');

Future<(FakeEngine, ProjectHandle)> _project() async {
  final e = FakeEngine(
    options: const FakeEngineOptions(autosaveDelay: Duration(seconds: 5)),
  );
  await e.initialize(_cfg);
  final p = await e.createProject('/p', name: 'A');
  return (e, p);
}

Future<String> _media(
  FakeEngine e,
  ProjectHandle p,
  String loc, [
  num s = 4,
]) async {
  e.registerMedia(loc, {'durationFl': Flicks.fromSeconds(s)});
  final r = await e.execute(p, {
    'cmd': 'media.add',
    'locator': loc,
    'probe': e.probeSync(loc),
  });
  return r['mediaId'] as String;
}

Future<String> _insert(
  FakeEngine e,
  ProjectHandle p,
  String mediaId, {
  int? atFl,
  String? trackId,
}) async {
  final r = await e.execute(p, {
    'cmd': 'clip.insert',
    'mediaId': mediaId,
    'atFl': ?atFl,
    'trackId': ?trackId,
  });
  return (r['created'] as List).single as String;
}

Future<Map> _clip(FakeEngine e, ProjectHandle p, String id) =>
    e.getJson(p, 'object:$id');

Matcher _engineError(String code) =>
    isA<EngineException>().having((x) => x.message, 'message', code);

void main() {
  test('media.add reuses same content without an undo step', () async {
    final (e, p) = await _project();
    addTearDown(e.dispose);
    final a = await _media(e, p, 'a.mp4');
    final h0 = await e.getHistory(p);
    final again = await e.execute(p, {
      'cmd': 'media.add',
      'locator': 'a.mp4',
      'probe': e.probeSync('a.mp4'),
    });
    expect(again['mediaId'], a);
    expect(again['existing'], isTrue);
    expect(again['changed'], isFalse);
    expect((await e.getHistory(p))['depth'], h0['depth']);
  });

  test(
    'clip.insert: audio to audio track, image 3 s, append without atFl',
    () async {
      final (e, p) = await _project();
      addTearDown(e.dispose);
      final v = await _media(e, p, 'v.mp4', 4);
      final img = await _media(e, p, 'logo.png');
      final song = await _media(e, p, 'song.mp3', 10);
      final c1 = await _insert(e, p, v);
      final c2 = await _insert(e, p, img);
      final c3 = await _insert(e, p, song, atFl: Flicks.fromSeconds(1));
      final main = (await e.getJson(p, 'track:t_main'))['items'] as List;
      expect(main.map((c) => (c as Map)['id']), [c1, c2]);
      final image = await _clip(e, p, c2);
      expect(
        (image['srcOutFl'] as int) - (image['srcInFl'] as int),
        Flicks.fromSeconds(3),
      );
      final doc = await e.getJson(p, 'project');
      final audioTrack = (doc['tracks'] as List).cast<Map>().firstWhere(
        (t) => t['type'] == 'audio',
      );
      expect((audioTrack['items'] as List).single['id'], c3);
    },
  );

  test('transform, fit, crop, reset and apply to main track', () async {
    final (e, p) = await _project();
    addTearDown(e.dispose);
    final m = await _media(e, p, 'v.mp4');
    final a = await _insert(e, p, m);
    final b = await _insert(e, p, m);
    await e.execute(p, {
      'cmd': 'clip.set_transform',
      'clipIds': [a],
      'x': 0.1,
      'y': -0.2,
      'scale': 1.6,
      'rotationDeg': 90,
      'flipH': true,
    });
    await e.execute(p, {
      'cmd': 'clip.set_fit',
      'clipIds': [a],
      'fit': 'fill',
    });
    await e.execute(p, {
      'cmd': 'clip.set_crop',
      'clipId': a,
      'rect': {'x': 0.25, 'y': 0.25, 'w': 0.5, 'h': 0.5},
    });
    var t = (await _clip(e, p, a))['transform'] as Map;
    expect(t['scale'], 1.6);
    expect(t['fit'], 'fill');
    expect((t['crop'] as Map)['w'], 0.5);

    expect(
      () => e.execute(p, {
        'cmd': 'clip.set_transform',
        'clipIds': [a],
        'scale': 6,
      }),
      throwsA(_engineError('scale_out_of_range')),
    );
    expect(
      () => e.execute(p, {
        'cmd': 'clip.set_crop',
        'clipId': a,
        'rect': {'x': 0, 'y': 0, 'w': 0.04, 'h': 0.5},
      }),
      throwsA(_engineError('crop_too_small')),
    );

    final r = await e.execute(p, {
      'cmd': 'clip.apply_transform_to_track',
      'fromClipId': a,
    });
    expect(r['updated'], [b]);
    final tb = (await _clip(e, p, b))['transform'] as Map;
    expect(tb['scale'], 1.6);
    expect(tb['flipH'], isTrue);
    expect(tb['crop'], isNull); // crop is not applied (F-013 8)

    await e.execute(p, {
      'cmd': 'clip.reset_transform',
      'clipIds': [a],
    });
    t = (await _clip(e, p, a))['transform'] as Map;
    expect(t['scale'], 1.0);
    expect(t['crop'], isNull);
    expect(t['fit'], 'fill'); // reset keeps fit/fill
  });

  test('volume 0-4, mute, detach audio and undo', () async {
    final (e, p) = await _project();
    addTearDown(e.dispose);
    final m = await _media(e, p, 'v.mp4');
    final c = await _insert(e, p, m);
    await e.execute(p, {
      'cmd': 'clip.set_volume',
      'clipIds': [c],
      'volume': 4,
    });
    expect(
      () => e.execute(p, {
        'cmd': 'clip.set_volume',
        'clipIds': [c],
        'volume': 4.5,
      }),
      throwsA(_engineError('volume_out_of_range')),
    );
    await e.execute(p, {
      'cmd': 'clip.set_muted',
      'clipIds': [c],
      'muted': true,
    });
    var audio = (await _clip(e, p, c))['audio'] as Map;
    expect(audio['volume'], 4.0);
    expect(audio['muted'], isTrue);

    final r = await e.execute(p, {'cmd': 'clip.detach_audio', 'clipId': c});
    final detached = await _clip(e, p, r['clipId'] as String);
    expect(detached['type'], 'audio');
    expect(detached['detachedFrom'], c);
    expect(detached['startFl'], (await _clip(e, p, c))['startFl']);
    expect((detached['audio'] as Map)['volume'], 4.0);
    expect(((await _clip(e, p, c))['audio'] as Map)['detached'], isTrue);
    expect(
      () => e.execute(p, {'cmd': 'clip.detach_audio', 'clipId': c}),
      throwsA(_engineError('already_detached')),
    );

    await e.undo(p);
    expect(((await _clip(e, p, c))['audio'] as Map)['detached'], isFalse);
    expect(
      () => e.getJson(p, 'object:${r['clipId']}'),
      throwsA(isA<EngineException>()),
    );
  });

  test('detach audio of a clip without sound is refused', () async {
    final (e, p) = await _project();
    addTearDown(e.dispose);
    e.registerMedia('silent.mp4', {'audio': null});
    final m = await e.execute(p, {
      'cmd': 'media.add',
      'locator': 'silent.mp4',
      'probe': e.probeSync('silent.mp4'),
    });
    final c = await _insert(e, p, m['mediaId'] as String);
    expect(
      () => e.execute(p, {'cmd': 'clip.detach_audio', 'clipId': c}),
      throwsA(_engineError('no_audio')),
    );
  });

  test('clip.move_many with trackDelta moves secondary clips', () async {
    final (e, p) = await _project();
    addTearDown(e.dispose);
    final song = await _media(e, p, 'song.mp3', 5);
    final c = await _insert(e, p, song, atFl: 0);
    await e.execute(p, {
      'cmd': 'clip.move_many',
      'clipIds': [c],
      'deltaFl': Flicks.fromSeconds(1),
      'trackDelta': 1,
    });
    final doc = await e.getJson(p, 'project');
    final audio = (doc['tracks'] as List).cast<Map>().where(
      (t) => t['type'] == 'audio',
    );
    expect(audio, hasLength(2));
    expect((audio.first['items'] as List), isEmpty);
    expect(
      (audio.last['items'] as List).single['startFl'],
      Flicks.fromSeconds(1),
    );
  });

  test('project.set_creator stores and clears the creator', () async {
    final (e, p) = await _project();
    addTearDown(e.dispose);
    await e.execute(p, {'cmd': 'project.set_creator', 'creatorId': 'PewPew'});
    expect((await e.getJson(p, 'summary'))['creatorId'], 'PewPew');
    await e.execute(p, {'cmd': 'project.set_creator', 'creatorId': null});
    expect((await e.getJson(p, 'project')).containsKey('creatorId'), isFalse);
  });
}
