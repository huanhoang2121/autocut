// Mute regions and forbidden words of the fake engine (F-051..F-054).

import 'dart:math';

import 'engine_api.dart';
import 'fake_audio.dart';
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

const _minMusic = Flicks.perSecond ~/ 2;
const _fadeStep = Flicks.perSecond ~/ 20;

/// The `regions` query: regions in use with their place on the timeline.
List<FakeMap> fakeRegionsQuery(FakeMap doc) {
  final frame = () {
    final fps = (doc['settings']! as Map)['fps'] as Map;
    return Flicks.perSecond * (fps['den'] as int) ~/ (fps['num'] as int);
  }();
  final tracks = (doc['tracks']! as List).cast<Map>();
  Map? clip(Object? id) => id == null
      ? null
      : [
          for (final t in tracks)
            for (final c in (t['items'] as List).cast<Map>())
              if (c['id'] == id) c,
        ].firstOrNull;
  FakeMap? music(Map<Object?, Object?> r) {
    final m = r['purpose'] == 'music' ? clip(r['musicClipId']) : null;
    if (m == null) return null;
    final (s, e) = fakeRegionSpan(doc, m['id'])!;
    final start = m['startFl'] as int, end = fakeEndOf(m);
    final loop = m['loop'] == true;
    final length = [
      for (final x in (doc['media']! as List).cast<Map>())
        if (x['id'] == m['mediaId']) (x['probe'] as Map)['durationFl'] as int,
    ].first;
    final short =
        !loop && e - end > frame && (m['srcOutFl'] as int) >= length - frame;
    return {
      'clipId': m['id'],
      'mediaId': m['mediaId'],
      'startFl': start,
      'endFl': end,
      'loop': loop,
      'short': short,
      'drift': (start - s).abs() > frame || (!short && (end - e).abs() > frame),
    };
  }

  return [
    for (final t in tracks)
      for (final c in (t['items'] as List).cast<Map>())
        for (final r in (c['muteRegions'] as List? ?? const []).cast<Map>())
          if (fakeRegionLine(c, r) case (final s, final e) when e > s)
            {
              ...r.cast<String, Object?>(),
              'clipId': c['id'],
              'trackId': t['id'],
              'startFl': s,
              'endFl': e,
              'music': ?music(r),
            },
  ];
}

/// Runs a `regions.*` command; returns the ids of new clips.
List<String> fakeRegionCommand(
  FakeMap doc,
  String cmd,
  FakeMap a,
  FakeMap result, {
  required String Function(String prefix) newId,
}) {
  if (cmd.endsWith('_music')) {
    return fakeRegionMusic(doc, cmd, a, result, newId: newId);
  }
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

  bool isMusic(Map<Object?, Object?> r) => r['purpose'] == 'music';
  int fade(Object? fl) => fl is int
      ? (fl.clamp(0, Flicks.perSecond * 2) / _fadeStep).round() * _fadeStep
      : Flicks.fromSeconds(0.3);
  void requireMusicMode(Object? mode) {
    if (mode == 'sound') fail(AcError.invalidArgument, 'bad_mode');
  }

  /// Widens [r] to half a second of the timeline.
  bool widen(FakeMap c, FakeMap r) {
    final least = min(
      fakeToSrc(c, _minMusic),
      (c['srcOutFl']! as int) - (c['srcInFl']! as int),
    );
    final lo = c['srcInFl']! as int, hi = c['srcOutFl']! as int;
    final s = max(lo, r['srcStartFl']! as int);
    final e = min(hi, r['srcEndFl']! as int);
    if (e - s >= least) return false;
    final from = (s - (least - (e - s)) ~/ 2).clamp(lo, hi - least);
    r
      ..['srcStartFl'] = from
      ..['srcEndFl'] = from + least;
    return true;
  }

  /// Regions of the kind of [r] that touch it become part of it. Without
  /// music of its own it takes over that of the first one.
  int merge(List<FakeMap> list, FakeMap r) {
    var n = 0;
    list.removeWhere((o) {
      if (identical(o, r) ||
          isMusic(o) != isMusic(r) ||
          (o['srcEndFl']! as int) < (r['srcStartFl']! as int) ||
          (o['srcStartFl']! as int) > (r['srcEndFl']! as int)) {
        return false;
      }
      r
        ..['srcStartFl'] = min(r['srcStartFl']! as int, o['srcStartFl']! as int)
        ..['srcEndFl'] = max(r['srcEndFl']! as int, o['srcEndFl']! as int);
      if (isMusic(r) &&
          !clips.containsKey(r['musicClipId']) &&
          clips.containsKey(o['musicClipId'])) {
        r['musicClipId'] = o['musicClipId'];
      }
      n++;
      return true;
    });
    return n;
  }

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
      var widened = 0, merged = 0;
      for (final raw in list) {
        final r = raw.cast<String, Object?>();
        final c =
            clips[r['clipId']] ??
            fail(AcError.notFound, 'clip_not_found: ${r['clipId']}');
        final music = (r['purpose'] ?? a['purpose']) == 'music';
        var s = at(c, r, 'Start'), e = at(c, r, 'End');
        if (music) {
          requireMusicMode(r['mode'] ?? a['mode']);
          s = s.clamp(c['srcInFl']! as int, c['srcOutFl']! as int);
          e = e.clamp(s, c['srcOutFl']! as int);
        } else if (e - s < Flicks.perSecond ~/ 50) {
          fail(AcError.invalidArgument, 'region_too_short');
        }
        final id = newId('r');
        final region = <String, Object?>{
          'mode': music ? 'mute' : 'sound',
          'sound': 'piu',
          'levelDb': -18,
          'percent': 10,
          'count': 1,
          'source': r['source'] ?? 'manual',
          for (final k in style) k: ?(r[k] ?? a[k]),
          'id': id,
          'srcStartFl': s,
          'srcEndFl': e,
          if (music) ...{
            'purpose': 'music',
            'scope': 'all',
            'fadeFl': fade(r['fadeFl'] ?? a['fadeFl']),
          },
        };
        if (music && widen(c, region)) widened++;
        final all = [...of(c), region];
        final n = merge(all, region);
        if (music) merged += n;
        put(c, all);
        made.add({'clipId': c['id'], 'regionId': id});
      }
      result['count'] = list.length;
      result['regions'] = made;
      result['widened'] = widened;
      result['merged'] = merged;
    case 'regions.update' || 'regions.remove':
      final wanted = a['all'] == true
          ? null
          : {
              for (final r in (a['regions'] as List? ?? [a]).cast<Map>())
                (r['clipId'], r['regionId']),
            };
      var n = 0, widened = 0, merged = 0, muted = 0;
      for (final c in clips.values) {
        final edited = <FakeMap>[];
        final now = <FakeMap>[];
        for (final r in of(c)) {
          // "All" are the words, unless the music is asked for.
          final hit = wanted == null
              ? isMusic(r) ==
                    (cmd == 'regions.remove' && a['purpose'] == 'music')
              : wanted.contains((c['id'], r['id']));
          if (!hit) {
            now.add(r);
            continue;
          }
          n++;
          if (cmd == 'regions.remove') continue;
          final next = <String, Object?>{
            ...r,
            for (final k in style) k: ?a[k],
            if (a['srcStartFl'] ?? a['startFl'] case final int _)
              'srcStartFl': at(c, a, 'Start'),
            if (a['srcEndFl'] ?? a['endFl'] case final int _)
              'srcEndFl': at(c, a, 'End'),
          };
          final music = (a['purpose'] ?? r['purpose']) == 'music';
          if (music) {
            requireMusicMode(a['mode']);
            if (next['mode'] == 'sound') {
              next['mode'] = 'mute';
              muted++;
            }
            next
              ..['purpose'] = 'music'
              ..['scope'] = 'all'
              ..['fadeFl'] = fade(a['fadeFl'] ?? r['fadeFl']);
            if (widen(c, next)) widened++;
          } else if (isMusic(r)) {
            next
              ..remove('purpose')
              ..remove('fadeFl')
              ..remove('musicClipId')
              ..['scope'] = 'voice';
          }
          now.add(next);
          edited.add(next);
        }
        for (final r in edited) {
          if (isMusic(r) && now.any((o) => identical(o, r))) {
            merged += merge(now, r);
          }
        }
        put(c, now);
      }
      if (n == 0 && wanted != null) fail(AcError.notFound, 'region_not_found');
      result['count'] = n;
      if (cmd == 'regions.update') {
        result.addAll({'widened': widened, 'merged': merged, 'muted': muted});
      }
    default:
      fail(AcError.notImplemented, 'fake:$cmd');
  }
  return const [];
}
