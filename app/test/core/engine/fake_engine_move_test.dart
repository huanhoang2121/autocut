import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:flutter_test/flutter_test.dart';

const _cfg = EngineConfig(appDataDir: 'mem', cacheDir: 'mem');

Future<(FakeEngine, ProjectHandle, List<String>, String)> _setup() async {
  final e = FakeEngine(
    options: const FakeEngineOptions(autosaveDelay: Duration(seconds: 5)),
  );
  await e.initialize(_cfg);
  final p = await e.createProject('/p', name: 'A');
  final ids = <String>[];
  for (var i = 0; i < 3; i++) {
    final loc = 'v$i.mp4';
    e.registerMedia(loc, {'durationFl': Flicks.fromSeconds(4)});
    final m = await e.execute(p, {
      'cmd': 'media.add',
      'locator': loc,
      'probe': e.probeSync(loc),
    });
    final r = await e.execute(p, {
      'cmd': 'clip.insert',
      'mediaId': (m['created'] as List).single,
      'atFl': Flicks.fromSeconds(4.0 * i),
    });
    ids.add((r['created'] as List).single as String);
  }
  e.registerMedia('song.mp3', {'durationFl': Flicks.fromSeconds(10)});
  final m = await e.execute(p, {
    'cmd': 'media.add',
    'locator': 'song.mp3',
    'probe': e.probeSync('song.mp3'),
  });
  final r = await e.execute(p, {
    'cmd': 'clip.insert',
    'mediaId': (m['created'] as List).single,
    'atFl': 0,
  });
  return (e, p, ids, (r['created'] as List).single as String);
}

Future<List<String>> _mainOrder(FakeEngine e, ProjectHandle p) async => [
  for (final c
      in ((await e.getJson(p, 'track:t_main'))['items'] as List).cast<Map>())
    c['id'] as String,
];

void main() {
  test('clip.move on main reorders with ripple', () async {
    final (e, p, ids, _) = await _setup();
    addTearDown(e.dispose);
    // Drop the first clip after the last one.
    await e.execute(p, {
      'cmd': 'clip.move',
      'clipId': ids[0],
      'toTrackId': 't_main',
      'atFl': Flicks.fromSeconds(11),
    });
    expect(await _mainOrder(e, p), [ids[1], ids[2], ids[0]]);
    final last = await e.getJson(p, 'object:${ids[0]}');
    expect(last['startFl'], Flicks.fromSeconds(8));
  });

  test(
    'clip.move rejects audio on main; secondary overlap creates track',
    () async {
      final (e, p, _, audio) = await _setup();
      addTearDown(e.dispose);
      await expectLater(
        e.execute(p, {
          'cmd': 'clip.move',
          'clipId': audio,
          'toTrackId': 't_main',
          'atFl': 0,
        }),
        throwsA(
          isA<EngineException>().having(
            (x) => x.message,
            'm',
            'track_type_mismatch',
          ),
        ),
      );
      final doc = await e.getJson(p, 'project');
      final audioTrack = (doc['tracks'] as List).cast<Map>().firstWhere(
        (t) => t['type'] == 'audio',
      );
      // Move along the same audio track.
      await e.execute(p, {
        'cmd': 'clip.move',
        'clipId': audio,
        'toTrackId': audioTrack['id'],
        'atFl': Flicks.fromSeconds(3),
      });
      expect(
        (await e.getJson(p, 'object:$audio'))['startFl'],
        Flicks.fromSeconds(3),
      );
      // A second audio clip overlapping goes to a new audio track.
      final m = await e.execute(p, {
        'cmd': 'media.add',
        'locator': 'b.mp3',
        'probe': e.probeSync('b.mp3'),
      });
      final r = await e.execute(p, {
        'cmd': 'clip.insert',
        'mediaId': (m['created'] as List).single,
        'trackId': audioTrack['id'],
        'atFl': Flicks.fromSeconds(20),
      });
      await e.execute(p, {
        'cmd': 'clip.move',
        'clipId': (r['created'] as List).single,
        'toTrackId': audioTrack['id'],
        'atFl': Flicks.fromSeconds(4),
      });
      final tracks = ((await e.getJson(p, 'project'))['tracks'] as List)
          .cast<Map>()
          .where((t) => t['type'] == 'audio');
      expect(tracks, hasLength(2));
    },
  );

  test('clip.move_many keeps relative order and clamps at 0', () async {
    final (e, p, ids, audio) = await _setup();
    addTearDown(e.dispose);
    await e.execute(p, {
      'cmd': 'clip.move_many',
      'clipIds': [ids[1], ids[2]],
      'deltaFl': -Flicks.fromSeconds(100),
      'trackDelta': 0,
    });
    expect(await _mainOrder(e, p), [ids[1], ids[2], ids[0]]);
    await e.execute(p, {
      'cmd': 'clip.move_many',
      'clipIds': [audio],
      'deltaFl': Flicks.fromSeconds(2),
    });
    expect(
      (await e.getJson(p, 'object:$audio'))['startFl'],
      Flicks.fromSeconds(2),
    );
    // One undo step per command.
    await e.undo(p);
    expect((await e.getJson(p, 'object:$audio'))['startFl'], 0);
  });
}
