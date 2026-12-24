// Mute regions and forbidden words of the fake engine (F-051..F-054).

import 'engine_api.dart';
import 'fake_clip_props.dart';

typedef FakeMap = Map<String, Object?>;

FakeMap fakeWordList() => {
  'format': 'autocut.wordlist',
  'version': 1,
  'entries': [
    for (final (text, risky) in [('mẹ mày', false), ('chó', true)])
      {
        'text': text,
        'variants': <Object?>[],
        'risky': risky,
        'enabled': true,
        'source': 'default',
      },
  ],
  'next': <Object?>[],
  'before': <Object?>[],
  'after': <Object?>[],
};

/// Checks a list like the engine; null = the default one.
FakeMap fakeCheckWords(FakeMap? list) {
  if (list == null) return fakeWordList();
  final seen = <String>{};
  for (final e in (list['entries']! as List).cast<Map>()) {
    final t = (e['text'] as String).trim().toLowerCase();
    if (t.isEmpty || t.split(' ').length > 5) {
      throw EngineException(AcError.invalidArgument, 'bad_entry: $t');
    }
    if (!seen.add(t)) {
      throw EngineException(AcError.invalidArgument, 'duplicate_entry: $t');
    }
  }
  return list;
}

/// Turns the made-up words of `fakeRecognize` into matches: every fourth one,
/// the second of them doubtful.
FakeMap fakeScan(FakeMap asr) {
  final clips = {
    for (final c in (asr['clips']! as List).cast<Map>()) c['clipId']: c,
  };
  final matches = <FakeMap>[];
  for (final (i, p) in (asr['captions']! as List).cast<Map>().indexed) {
    if (i.isOdd) continue;
    final w = (p['words'] as List).cast<Map>();
    final c = clips[p['clipId']]!;
    int src(Object? fl) =>
        fakeToSrc(c, (fl! as int) - (c['startFl'] as int)) +
        (c['srcInFl'] as int);
    final doubtful = matches.length == 1;
    matches.add({
      'clipId': p['clipId'],
      'srcStartFl': src(w.first['startFl']),
      'srcEndFl': src(w.first['endFl']),
      'startFl': w.first['startFl'],
      'endFl': w.first['endFl'],
      'syllables': [src(w.first['startFl'])],
      'text': doubtful ? 'chó' : 'mẹ mày',
      'entry': doubtful ? 'chó' : 'mẹ mày',
      'reason': doubtful ? 'risky' : '',
      'selected': !doubtful,
      'before': 'anh nói',
      'after': w.skip(1).map((x) => x['text']).join(' '),
      'estimated': false,
      if (matches.length == 2) 'hinted': true,
    });
  }
  return {...asr, 'matches': matches, 'heavy': <Object?>[]}..remove('captions');
}

/// Runs a `regions.*` command; false = no such command.
void fakeRegionCommand(
  FakeMap doc,
  String cmd,
  FakeMap a,
  FakeMap result, {
  required String Function(String prefix) newId,
}) {
  Never fail(AcError e, String m) => throw EngineException(e, m);
  final clips = {
    for (final t in (doc['tracks']! as List).cast<Map>())
      for (final c in (t['items'] as List).cast<FakeMap>()) c['id']: c,
  };
  List<FakeMap> of(FakeMap c) =>
      ((c['muteRegions'] as List?) ?? const []).cast<FakeMap>();
  void put(FakeMap c, List<FakeMap> list) => list.isEmpty
      ? c.remove('muteRegions')
      : c['muteRegions'] = (list
          ..sort(
            (x, y) =>
                (x['srcStartFl']! as int).compareTo(y['srcStartFl']! as int),
          ));
  const style = ['mode', 'sound', 'levelDb', 'percent', 'count', 'label'];
  int at(FakeMap c, FakeMap r, String edge) =>
      r['src${edge}Fl'] as int? ??
      fakeToSrc(
            c,
            (r['${edge.toLowerCase()}Fl']! as int) - (c['startFl']! as int),
          ) +
          (c['srcInFl']! as int);

  switch (cmd) {
    case 'regions.add':
      final list = (a['regions'] as List? ?? [a]).cast<Map>();
      final made = <Object?>[];
      for (final raw in list) {
        final r = raw.cast<String, Object?>();
        final c =
            clips[r['clipId']] ??
            fail(AcError.notFound, 'clip_not_found: ${r['clipId']}');
        final s = at(c, r, 'Start'), e = at(c, r, 'End');
        if (e - s < Flicks.perSecond ~/ 50) {
          fail(AcError.invalidArgument, 'region_too_short');
        }
        final id = newId('r');
        put(c, [
          for (final o in of(c))
            if ((o['srcEndFl']! as int) < s || (o['srcStartFl']! as int) > e) o,
          {
            'mode': 'sound',
            'sound': 'piu',
            'levelDb': -18,
            'percent': 10,
            'count': 1,
            'source': r['source'] ?? 'manual',
            for (final k in style) k: ?(r[k] ?? a[k]),
            'id': id,
            'srcStartFl': s,
            'srcEndFl': e,
          },
        ]);
        made.add({'clipId': c['id'], 'regionId': id});
      }
      result['count'] = list.length;
      result['regions'] = made;
    case 'regions.update' || 'regions.remove':
      final wanted = a['all'] == true
          ? null
          : {
              for (final r in (a['regions'] as List? ?? [a]).cast<Map>())
                r['regionId'],
            };
      var n = 0;
      for (final c in clips.values) {
        final now = <FakeMap>[];
        for (final r in of(c)) {
          if (wanted != null && !wanted.contains(r['id'])) {
            now.add(r);
            continue;
          }
          n++;
          if (cmd == 'regions.remove') continue;
          now.add({
            ...r,
            for (final k in [...style, 'srcStartFl', 'srcEndFl']) k: ?a[k],
          });
        }
        put(c, now);
      }
      if (n == 0 && wanted != null) fail(AcError.notFound, 'region_not_found');
      result['count'] = n;
    default:
      fail(AcError.notImplemented, 'fake:$cmd');
  }
}
