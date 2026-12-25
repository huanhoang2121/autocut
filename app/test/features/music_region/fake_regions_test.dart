// Music regions and looping songs on the fake engine, against
// docs/03-architecture/m2-music-regions.md; and the maths the app draws with.

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/music/domain/song_loop.dart';
import 'package:autocut/features/music_region/application/region_edit.dart';
import 'package:autocut/features/music_region/domain/music_region.dart';
import 'package:flutter_test/flutter_test.dart';

int sec(num s) => Flicks.fromSeconds(s.toDouble());

class _Doc {
  _Doc(this.engine, this.h, this.clip);

  final FakeEngine engine;
  final ProjectHandle h;

  /// 20 s of video with sound at 0.
  final String clip;

  static Future<_Doc> open() async {
    final engine = FakeEngine(
      options: const FakeEngineOptions(probeDelay: Duration.zero),
    );
    addTearDown(engine.dispose);
    await engine.initialize(
      const EngineConfig(appDataDir: 'mem', cacheDir: 'mem/cache'),
    );
    final h = await engine.createProject('/p/regions', name: 'Test');
    final d = _Doc(engine, h, '');
    final m = await d.media('/v.mp4', 60, video: true);
    final c = await d.run({
      'cmd': 'clip.insert',
      'mediaId': m,
      'srcInFl': 0,
      'srcOutFl': sec(20),
    });
    return _Doc(engine, h, (c['created']! as List).single as String);
  }

  Future<JsonMap> run(JsonMap c) => engine.execute(h, c);

  Future<String> media(String path, num seconds, {bool video = false}) async {
    engine.registerMedia(path, {
      'durationFl': sec(seconds),
      if (!video) 'video': null,
    });
    final r = await run({
      'cmd': 'media.add',
      'locator': path,
      'probe': engine.probeSync(path),
    });
    return (r['created']! as List).single as String;
  }

  Future<String> region(num from, num to, [JsonMap more = const {}]) async {
    final r = await run({
      'cmd': 'regions.add',
      'purpose': 'music',
      'regions': [
        {'clipId': clip, 'startFl': sec(from), 'endFl': sec(to)},
      ],
      ...more,
    });
    return ((r['regions']! as List).single as Map)['regionId'] as String;
  }

  Future<JsonMap> set(String region, String media, {bool? loop}) => run({
    'cmd': 'regions.set_music',
    'clipId': clip,
    'regionId': region,
    'mediaId': media,
    'loop': ?loop,
  });

  Future<TimelineModel> model() async =>
      TimelineModel.fromProjectJson(await engine.getJson(h, 'project'));

  Future<List<Map>> query() async =>
      ((await engine.getJson(h, 'regions'))['regions']! as List).cast<Map>();
}

Matcher _fails(String code) => throwsA(
  isA<EngineException>().having((e) => e.message, 'message', startsWith(code)),
);

void main() {
  test('new regions: style, fade, half a second at least', () async {
    final d = await _Doc.open();
    await d.region(2, 2.1);
    var m = (await d.model()).musicRegions.single;
    expect((m.startFl, m.endFl), (sec(1.8), sec(2.3)));
    expect(m.region.style.mode, 'mute');
    expect(m.region.fadeFl, sec(0.3));

    // At the edge it grows inwards.
    final r = await d.run({
      'cmd': 'regions.add',
      'purpose': 'music',
      'fadeFl': sec(0.52),
      'clipId': d.clip,
      'startFl': sec(19.9),
      'endFl': sec(25),
    });
    expect((r['widened'], r['merged']), (1, 0));
    m = (await d.model()).musicRegions.last;
    expect((m.startFl, m.endFl), (sec(19.5), sec(20)));
    expect(m.region.fadeFl, sec(0.5));
    await expectLater(d.region(5, 7, {'mode': 'sound'}), _fails('bad_mode'));
  });

  test('music joins music, never words', () async {
    final d = await _Doc.open();
    await d.run({
      'cmd': 'regions.add',
      'clipId': d.clip,
      'startFl': sec(3),
      'endFl': sec(3.4),
    });
    await d.region(2, 4);
    await d.region(6, 8);
    final r = await d.run({
      'cmd': 'regions.add',
      'purpose': 'music',
      'mode': 'reduce',
      'clipId': d.clip,
      'startFl': sec(4),
      'endFl': sec(7),
    });
    expect(r['merged'], 2);
    final t = await d.model();
    final m = t.musicRegions.single;
    expect((m.startFl, m.endFl), (sec(2), sec(8)));
    expect(m.region.style.mode, 'reduce');
    expect(t.allRegions, hasLength(2));
  });

  test(
    'a joined region takes over the replacement; "all" are the words',
    () async {
      final d = await _Doc.open();
      final id = await d.region(2, 4);
      final music = (await d.set(
        id,
        await d.media('/a.mp3', 60),
      ))['musicClipId'];
      await d.region(3, 6);
      var t = await d.model();
      expect(t.musicRegions.single.region.musicClipId, music);
      expect(t.musicOf(t.musicRegions.single)!.drift, isTrue);

      await d.run({
        'cmd': 'regions.add',
        'clipId': d.clip,
        'startFl': sec(8),
        'endFl': sec(8.4),
      });
      await d.run({'cmd': 'regions.remove', 'all': true});
      t = await d.model();
      expect(t.allRegions.single.region.isMusic, isTrue);
      await d.run({'cmd': 'regions.remove', 'all': true, 'purpose': 'music'});
      expect((await d.model()).allRegions, isEmpty);
    },
  );

  test('word to music and back', () async {
    final d = await _Doc.open();
    final a = await d.run({
      'cmd': 'regions.add',
      'clipId': d.clip,
      'startFl': sec(3),
      'endFl': sec(3.2),
    });
    final id = ((a['regions']! as List).single as Map)['regionId'] as String;
    final r = await d.run({
      'cmd': 'regions.update',
      'clipId': d.clip,
      'regionId': id,
      'purpose': 'music',
    });
    expect((r['muted'], r['widened']), (1, 1));
    final song = await d.media('/s.mp3', 60);
    await d.set(id, song);
    expect((await d.query()).single['music'], isNotNull);
    await d.run({
      'cmd': 'regions.update',
      'clipId': d.clip,
      'regionId': id,
      'purpose': 'word',
    });
    final q = (await d.query()).single;
    expect(q.containsKey('purpose'), isFalse);
    expect(q.containsKey('fadeFl'), isFalse);
    expect(q.containsKey('music'), isFalse);
    expect(q['mode'], 'mute');
    await expectLater(d.set(id, song), _fails('not_music_region'));
  });

  test('replacement: place, short, loop, drift, realign, clear', () async {
    final d = await _Doc.open();
    final id = await d.region(3, 10);
    final long = await d.media('/long.mp3', 60);
    final brief = await d.media('/brief.mp3', 4);
    final tiny = await d.media('/tiny.mp3', 0.5);
    final r = await d.set(id, long);
    expect((r['startFl'], r['durationFl']), (sec(3), sec(7)));
    final music = r['musicClipId']! as String;
    var t = await d.model();
    var c = t.clipById(music)!;
    expect((c.isMusic, c.volume, c.fades), (true, 1, (sec(0.3), sec(0.3))));
    var info = t.musicOf(t.musicRegions.single)!;
    expect((info.short, info.drift), (false, false));

    await d.run({
      'cmd': 'clip.set_volume',
      'clipIds': [music],
      'volume': 0.5,
    });
    expect((await d.set(id, brief))['musicClipId'], music);
    t = await d.model();
    c = t.clipById(music)!;
    expect((c.volume, c.durationFl), (0.5, sec(4)));
    info = t.musicOf(t.musicRegions.single)!;
    expect((info.short, info.drift), (true, false));
    // The engine's own query says the same.
    var q = (await d.query()).single['music'] as Map;
    expect((q['short'], q['drift']), (true, false));
    await expectLater(d.set(id, tiny, loop: true), _fails('too_short_to_loop'));

    final on = await d.run({
      'cmd': 'music.set_loop',
      'clipId': music,
      'loop': true,
    });
    expect((on['durationFl'], on['loop']), (sec(7), true));
    t = await d.model();
    expect(t.clipById(music)!.fadeOutFl, sec(0.3), reason: "the region's");
    expect(t.musicOf(t.musicRegions.single)!.short, isFalse);

    // Moved away: off the region until it is put back.
    final track = t.clipById(music)!.trackId;
    await d.run({
      'cmd': 'clip.move',
      'clipId': music,
      'toTrackId': track,
      'atFl': sec(5),
    });
    t = await d.model();
    expect(t.clipById(music)!.startFl, sec(5));
    expect(t.musicOf(t.musicRegions.single)!.drift, isTrue);
    q = (await d.query()).single['music'] as Map;
    expect(q['drift'], isTrue);
    final back = await d.run({
      'cmd': 'regions.realign_music',
      'clipId': d.clip,
      'regionId': id,
    });
    expect((back['startFl'], back['durationFl']), (sec(3), sec(7)));
    c = (await d.model()).clipById(music)!;
    expect((c.loop, c.volume), (true, 0.5));

    final gone = {'cmd': 'regions.clear_music', 'clipId': d.clip};
    expect((await d.run({...gone, 'regionId': id}))['removed'], [music]);
    t = await d.model();
    expect(t.clipById(music), isNull);
    expect(t.musicOf(t.musicRegions.single), isNull);
    await expectLater(d.run({...gone, 'regionId': id}), _fails('no_region'));
  });

  test('cutting and copying the clip of a region', () async {
    final d = await _Doc.open();
    final id = await d.region(3, 10);
    final r = await d.set(id, await d.media('/s.mp3', 60));
    await d.run({'cmd': 'clip.split', 'clipId': d.clip, 'atFl': sec(5)});
    var t = await d.model();
    expect(t.musicRegions, hasLength(2));
    for (final m in t.musicRegions) {
      final info = t.musicOf(m)!;
      expect(info.clip.id, r['musicClipId']);
      expect((info.startFl, info.endFl), (sec(3), sec(10)));
      expect(info.drift, isFalse);
    }
    // The halves share the id of the region, not its clip.
    await d.run({'cmd': 'regions.remove', 'clipId': d.clip, 'regionId': id});
    t = await d.model();
    expect(t.musicRegions.single.clip.id, isNot(d.clip));
    await d.run({
      'cmd': 'clip.duplicate',
      'clipId': t.musicRegions.single.clip.id,
    });
    t = await d.model();
    expect(
      [for (final m in t.musicRegions) t.musicOf(m) != null],
      [true, false],
    );
  });

  test('a looping song: to the end, trim, fit, replace, role, off', () async {
    final d = await _Doc.open();
    final song = await d.media('/s.mp3', 6);
    final r = await d.run({
      'cmd': 'music.add',
      'mediaIds': [song],
      'atFl': 0,
    });
    final id = (r['clipIds']! as List).single as String;
    JsonMap loop(bool on) => {
      'cmd': 'music.set_loop',
      'clipId': id,
      'loop': on,
    };
    expect((await d.run(loop(true)))['durationFl'], sec(20));
    var c = (await d.model()).clipById(id)!;
    expect((c.loop, c.fadeOutFl), (true, sec(3.5)));

    // The right edge is free, and never made shorter by the switch.
    await d.run({
      'cmd': 'clip.trim',
      'clipId': id,
      'edge': 'end',
      'deltaFl': sec(10),
    });
    expect((await d.run(loop(true)))['durationFl'], sec(30));
    final fit = await d.run({'cmd': 'music.fit_end', 'clipId': id});
    expect((fit['durationFl'], fit['missingFl']), (sec(20), 0));

    await expectLater(
      d.run({
        'cmd': 'clip.set_role',
        'clipIds': [id],
        'role': 'voice',
      }),
      _fails('loop_needs_music'),
    );
    await d.run({
      'cmd': 'music.replace',
      'clipId': id,
      'mediaId': await d.media('/other.mp3', 8),
    });
    c = (await d.model()).clipById(id)!;
    expect((c.loop, c.durationFl), (true, sec(20)));

    expect((await d.run(loop(false)))['durationFl'], sec(8));
    await d.run(loop(true));
    await d.run({
      'cmd': 'music.replace',
      'clipId': id,
      'mediaId': await d.media('/tiny.mp3', 0.8),
    });
    c = (await d.model()).clipById(id)!;
    expect((c.loop, c.durationFl), (false, sec(0.8)));
    await expectLater(d.run(loop(true)), _fails('too_short_to_loop'));
  });

  test('where a song starts over', () {
    // 6 s with 100 ms mixed: every 5.9 s.
    expect(loopMarks(sec(6), 0, sec(20)).toList(), [
      sec(5.9),
      sec(11.8),
      sec(17.7),
    ]);
    expect(loopMarks(sec(6), sec(5.9), sec(12)).toList(), [sec(11.8)]);
    expect(loopMarks(sec(0.5), 0, sec(20)), isEmpty);
  });

  test('what P plays', () {
    expect(previewPieces(sec(1), sec(8)), ((0, sec(10)), null));
    expect(previewPieces(sec(10), sec(30)), (
      (sec(8), sec(13)),
      (sec(27), sec(32)),
    ));
  });
}
