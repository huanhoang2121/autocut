// FakeEngine: speed, fades and canvas background as agreed with the engine
// (F-009, F-021, F-004).

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:flutter_test/flutter_test.dart';

int _s(num v) => Flicks.fromSeconds(v);

Matcher _throws(String code) => throwsA(
  isA<EngineException>().having((x) => x.message, 'message', contains(code)),
);

void main() {
  late FakeEngine e;
  late ProjectHandle p;
  var media = '';

  Future<String> insert([num seconds = 4, String loc = '/v.mp4']) async {
    e.registerMedia(loc, {'durationFl': _s(seconds)});
    final m = await e.execute(p, {
      'cmd': 'media.add',
      'locator': loc,
      'probe': e.probeSync(loc),
    });
    media = m['mediaId']! as String;
    final r = await e.execute(p, {'cmd': 'clip.insert', 'mediaId': media});
    return (r['created']! as List).single as String;
  }

  Future<Map> clip(String id) => e.getJson(p, 'object:$id');
  Future<JsonMap> speed(List<String> ids, int num, [int den = 1]) => e.execute(
    p,
    {'cmd': 'clip.set_speed', 'clipIds': ids, 'num': num, 'den': den},
  );

  setUp(() async {
    e = FakeEngine(
      options: const FakeEngineOptions(autosaveDelay: Duration(seconds: 5)),
    );
    await e.initialize(const EngineConfig(appDataDir: 'mem', cacheDir: 'mem'));
    p = await e.createProject('/p', name: 'A');
  });
  tearDown(() => e.dispose());

  test('speed moves the later main clips; split and trim keep it', () async {
    final a = await insert(), b = await insert();
    final r = await speed([a], 2);
    expect((r['count'], r['skipped']), (1, 0));
    expect((await clip(a))['speed'], {'num': 2, 'den': 1, 'keepPitch': true});
    expect((await clip(b))['startFl'], _s(2));

    final cut = await e.execute(p, {
      'cmd': 'clip.split',
      'clipId': a,
      'atFl': _s(0.5),
    });
    final right = await clip((cut['created']! as List).single as String);
    expect(right['srcInFl'], _s(1));
    expect((right['speed'] as Map)['num'], 2);

    // Timeline time: half a second there is a second of the source.
    await e.execute(p, {
      'cmd': 'clip.trim',
      'clipId': right['id'],
      'edge': 'end',
      'deltaFl': -_s(0.5),
    });
    expect((await clip(right['id'] as String))['srcOutFl'], _s(3));
    expect((await clip(b))['startFl'], _s(1.5));
    await e.undo(p);
    await e.undo(p);
    await e.undo(p);
    expect((await clip(b))['startFl'], _s(4));
  });

  test('speed: skipped, refused, fitted', () async {
    final v = await insert(), i = await insert(3, '/i.png');
    final r = await speed([v, i], 3, 2);
    expect((r['count'], r['skipped']), (1, 1));
    await expectLater(speed([i], 2), _throws('no_speed'));
    await expectLater(speed([v], 101), _throws('speed_out_of_range'));
    await expectLater(speed([v], 1, 11), _throws('speed_out_of_range'));

    Future<JsonMap> fit(String id, num seconds) => e.execute(p, {
      'cmd': 'clip.fit_duration',
      'clipId': id,
      'durationFl': _s(seconds),
    });
    final f = await fit(v, 1.6);
    expect((f['num']! as int) / (f['den']! as int), 2.5);
    expect(f['durationFl'], _s(1.6));
    await expectLater(fit(i, 1), _throws('no_speed'));
    await expectLater(fit(v, 41), _throws('speed_out_of_range'));
  });

  test('fades: 0 removes, a cut stays seamless, no sound refused', () async {
    final v = await insert(), i = await insert(3, '/i.png');
    Future<JsonMap> fade(List<String> ids, {int? inFl, int? outFl}) =>
        e.execute(p, {
          'cmd': 'clip.set_fade',
          'clipIds': ids,
          'inFl': ?inFl,
          'outFl': ?outFl,
        });
    final r = await fade([v, i], inFl: _s(0.5), outFl: _s(1));
    expect((r['count'], r['skipped']), (1, 1));
    await expectLater(fade([i], inFl: 1), _throws('no_audio'));
    final cut = await e.execute(p, {
      'cmd': 'clip.split',
      'clipId': v,
      'atFl': _s(2),
    });
    final left = (await clip(v))['audio'] as Map;
    final right =
        (await clip((cut['created']! as List).single as String))['audio']
            as Map;
    expect((left['fadeInFl'], left['fadeOutFl']), (_s(0.5), null));
    expect((right['fadeInFl'], right['fadeOutFl']), (null, _s(1)));
    await fade([v], inFl: 0);
    expect(((await clip(v))['audio'] as Map)['fadeInFl'], isNull);
  });

  test('background: project, own, default, errors', () async {
    final v = await insert();
    Future<JsonMap> set(Object? b, [List<String>? ids]) => e.execute(p, {
      'cmd': 'background.set',
      'clipIds': ?ids,
      'background': b,
    });
    Future<Object?> project() async =>
        ((await e.getJson(p, 'project'))['settings']! as Map)['background'];
    await set({'type': 'blur', 'blur': 40});
    expect(await project(), {'type': 'blur', 'blur': 40});
    await set({'type': 'color', 'color': '#FFFFFF'}, [v]);
    expect((await clip(v))['background'], {
      'type': 'color',
      'color': '#FFFFFF',
    });
    await set(null, [v]);
    expect((await clip(v))['background'], isNull);
    await set(null);
    expect(await project(), {'type': 'color', 'color': '#000000'});

    await expectLater(
      set({'type': 'color', 'color': 'red'}),
      _throws('bad_background'),
    );
    await expectLater(
      set({'type': 'blur', 'blur': 101}),
      _throws('bad_background'),
    );
    await expectLater(
      set({'type': 'image', 'mediaId': 'm_no'}),
      _throws('media_not_found'),
    );
    await expectLater(
      set({'type': 'image', 'mediaId': media}),
      _throws('bad_background'),
    );
  });
}
