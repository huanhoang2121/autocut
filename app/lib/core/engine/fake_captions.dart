// Captions of the fake engine (F-036): made-up words and the engine's caption
// commands in short, for widget tests and UI work without the native library.

import 'dart:math';

import 'engine_api.dart';
import 'fake_clip_props.dart';

typedef FakeMap = Map<String, Object?>;

const _frame = Flicks.perSecond ~/ 30;
const _sample = [
  'Anh', 'nghĩ', 'gì', 'về', 'chuyện', 'này?', //
  'Theo', 'anh', 'thì', 'cứ', 'làm', 'thôi.',
];

int _start(FakeMap c) => c['startFl']! as int;
int _dur(FakeMap c) => fakeDurOf(c);
int _end(FakeMap c) => _start(c) + _dur(c);

List<FakeMap> _items(Map<Object?, Object?> track) =>
    (track['items']! as List).cast<FakeMap>();

FakeMap? _track(FakeMap doc) => (doc['tracks']! as List)
    .cast<FakeMap>()
    .where((t) => t['type'] == 'subtitle')
    .firstOrNull;

List<FakeMap> _captions(FakeMap doc) {
  final t = _track(doc);
  return t == null ? [] : _items(t);
}

Never _fail(AcError e, String m) => throw EngineException(e, m);

List<String> _split(String text) =>
    text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

List<FakeMap> _estimate(List<String> words, int dur) => [
  for (final (i, w) in words.indexed)
    {
      'text': w,
      'startFl': dur * i ~/ words.length,
      'endFl': dur * (i + 1) ~/ words.length,
    },
];

/// Result of `ac_asr_start`: two words a second on the clips asked for.
FakeMap fakeRecognize(FakeMap doc, FakeMap scope) {
  final ids = (scope['clipIds'] as List?)?.toSet();
  final range = scope['rangeFl'] as Map?;
  final from = range?['startFl'] as int? ?? 0;
  final to = range?['endFl'] as int? ?? 1 << 60;
  final perPhrase = scope['maxWords'] as int? ?? 3;
  final captions = <FakeMap>[], clips = <FakeMap>[];
  var words = 0;
  for (final t in (doc['tracks']! as List).cast<Map>()) {
    for (final c in _items(t)) {
      final wanted = ids == null ? t['type'] == 'main' : ids.contains(c['id']);
      // Music is left out unless it is asked for by id.
      if (ids == null && c['role'] == 'music') continue;
      if (!wanted || (c['type'] != 'video' && c['type'] != 'audio')) continue;
      if ((c['audio'] as Map?)?['muted'] == true) continue;
      final a = max(from, _start(c)), b = min(to, _end(c));
      if (b <= a) continue;
      clips.add({
        'clipId': c['id'],
        'startFl': c['startFl'],
        'srcInFl': c['srcInFl'],
        'srcOutFl': c['srcOutFl'],
        'type': c['type'],
        'speed': ?c['speed'],
        'durationFl': _dur(c),
        'fromFl': a,
        'toFl': b,
      });
      const step = Flicks.perSecond ~/ 2;
      final row = <FakeMap>[];
      for (var at = a, i = 0; at + step <= b; at += step, i++) {
        row.add({
          'text': _sample[i % _sample.length],
          'startFl': at,
          'endFl': at + step,
        });
        words++;
        if (row.length == perPhrase || at + 2 * step > b) {
          captions.add({
            'clipId': c['id'],
            'words': [...row],
          });
          row.clear();
        }
      }
    }
  }
  if (clips.isEmpty) _fail(AcError.invalidState, 'no_audio');
  return {
    'captions': captions,
    'clips': clips,
    'skipped': <Object?>[],
    'wordCount': words,
    'question': words == 0 ? '' : _sample.take(6).join(' '),
    'modelVersion': 'fake',
  };
}

/// Runs a `captions.*` command on [doc]; result fields go to [result].
void fakeCaptionCommand(
  FakeMap doc,
  String cmd,
  FakeMap a,
  FakeMap result, {
  required String Function(String prefix) newId,
}) {
  FakeMap find(Object? id) =>
      _captions(doc).where((c) => c['id'] == id).firstOrNull ??
      _fail(AcError.notFound, 'clip_not_found: $id');
  List<FakeMap> wordsOf(FakeMap c) =>
      ((c['text']! as Map)['words']! as List).cast<FakeMap>();
  void setWords(FakeMap c, List<FakeMap> w) => (c['text']! as Map)['words'] = w;
  void edited(FakeMap c) => (c['caption']! as Map)['edited'] = true;
  void setDur(FakeMap c, int d) => c
    ..['srcInFl'] = 0
    ..['srcOutFl'] = d;
  bool taken(int s, int e, [Object? except]) =>
      _captions(doc)
          .any((c) => c['id'] != except && _start(c) < e && _end(c) > s);
  FakeMap add(int s, int e, List<FakeMap> words, String source) {
    var t = _track(doc);
    if (t == null) {
      t = {'id': newId('t'), 'type': 'subtitle', 'items': <Object?>[]};
      (doc['tracks']! as List).insert(0, t);
    }
    final c = <String, Object?>{
      'id': newId('c'),
      'type': 'text',
      'startFl': s,
      'srcInFl': 0,
      'srcOutFl': e - s,
      'text': <String, Object?>{'preset': TextPresets.karaoke, 'words': words},
      'caption': <String, Object?>{'source': source, 'edited': false},
    };
    (t['items']! as List)
      ..add(c)
      ..sort((x, y) => _start(x as FakeMap).compareTo(_start(y as FakeMap)));
    return c;
  }

  void clear() =>
      (doc['tracks']! as List).removeWhere((t) => t['type'] == 'subtitle');

  switch (cmd) {
    case 'captions.apply':
      final asr = (a['asr']! as Map).cast<String, Object?>();
      final ranges = (asr['clips']! as List).cast<Map>();
      var removed = 0, dropped = 0, count = 0;
      (_track(doc)?['items'] as List?)?.removeWhere((x) {
        final c = x as FakeMap;
        final mid = _start(c) + _dur(c) ~/ 2;
        final hit = ranges.any(
          (r) => mid >= (r['fromFl'] as int) && mid < (r['toFl'] as int),
        );
        final info = c['caption']! as Map;
        final own = info['edited'] == true || info['source'] != 'auto';
        if (!hit || (a['keepEdited'] == true && own)) return false;
        removed++;
        return true;
      });
      for (final c in (asr['captions']! as List).cast<Map>()) {
        final w = (c['words'] as List).cast<Map>();
        final s = w.first['startFl'] as int, e = w.last['endFl'] as int;
        if (taken(s, e)) {
          dropped++;
          continue;
        }
        add(s, e, [
          for (final x in w)
            {
              'text': x['text'],
              'startFl': (x['startFl'] as int) - s,
              'endFl': (x['endFl'] as int) - s,
            },
        ], 'auto');
        count++;
      }
      result.addAll({
        'count': count,
        'removed': removed,
        'dropped': dropped,
        'staleClipIds': <Object?>[],
      });
    case 'captions.update':
      final c = find(a['clipId']);
      final s = a['startFl'] as int? ?? _start(c);
      final e = a['endFl'] as int? ?? _end(c);
      if (s < 0 || e - s < _frame) {
        _fail(AcError.invalidArgument, 'clip_too_short');
      }
      if (taken(s, e, c['id'])) {
        _fail(AcError.invalidArgument, 'caption_overlap');
      }
      final old = _dur(c);
      var words = [
        for (final w in wordsOf(c))
          {
            ...w,
            'startFl': (w['startFl']! as int) * (e - s) ~/ old,
            'endFl': (w['endFl']! as int) * (e - s) ~/ old,
          },
      ];
      c['startFl'] = s;
      setDur(c, e - s);
      if (a['text'] case final String text) {
        final now = _split(text);
        if (now.isEmpty) _fail(AcError.invalidArgument, 'empty_text');
        words = now.length == words.length
            ? [
                for (final (i, w) in words.indexed) {...w, 'text': now[i]},
              ]
            : _estimate(now, e - s);
      }
      setWords(c, words);
      edited(c);
      result['clipId'] = c['id'];
    case 'captions.split':
      final c = find(a['clipId']);
      final words = wordsOf(c);
      final k = a['wordIndex']! as int;
      if (k < 1 || k >= words.length) {
        _fail(AcError.invalidArgument, 'bad_split');
      }
      final at = words[k]['startFl']! as int;
      final start = _start(c), end = _end(c);
      setDur(c, at);
      setWords(c, words.sublist(0, k));
      edited(c);
      final right = add(start + at, end, [
        for (final w in words.sublist(k))
          {
            ...w,
            'startFl': (w['startFl']! as int) - at,
            'endFl': (w['endFl']! as int) - at,
          },
      ], 'auto');
      edited(right);
      result['leftId'] = c['id'];
      result['rightId'] = right['id'];
    case 'captions.merge':
      final list = [for (final id in a['clipIds']! as List) find(id)]
        ..sort((x, y) => _start(x).compareTo(_start(y)));
      final all = _captions(doc);
      final first = all.indexOf(list.first);
      for (final (i, c) in list.indexed) {
        if (first + i >= all.length || all[first + i] != c) {
          _fail(AcError.invalidArgument, 'not_adjacent');
        }
      }
      final base = list.first, s = _start(list.first), e = _end(list.last);
      setWords(base, [
        for (final c in list)
          for (final w in wordsOf(c))
            {
              ...w,
              'startFl': (w['startFl']! as int) + _start(c) - s,
              'endFl': (w['endFl']! as int) + _start(c) - s,
            },
      ]);
      setDur(base, e - s);
      edited(base);
      (_track(doc)!['items']! as List).removeWhere(list.skip(1).contains);
      result['clipId'] = base['id'];
    case 'captions.add':
      final s = a['startFl']! as int;
      var e = a['endFl'] as int? ?? s + Flicks.perSecond;
      for (final c in _captions(doc)) {
        if (_start(c) <= s && _end(c) > s) {
          _fail(AcError.invalidArgument, 'caption_overlap');
        }
        if (_start(c) > s) e = min(e, _start(c));
      }
      if (e - s < _frame) _fail(AcError.invalidArgument, 'clip_too_short');
      final words = _split(a['text']! as String);
      if (words.isEmpty) _fail(AcError.invalidArgument, 'empty_text');
      result['clipId'] = add(s, e, _estimate(words, e - s), 'manual')['id'];
    case 'captions.clear':
      result['removed'] = _captions(doc).length;
      clear();
    case 'captions.replace':
      final re = RegExp(
        RegExp.escape(a['find']! as String),
        caseSensitive: a['matchCase'] == true,
        unicode: true,
      );
      var hits = 0, changed = 0;
      for (final c in _captions(doc)) {
        final text = wordsOf(c).map((w) => w['text']).join(' ');
        final n = re.allMatches(text).length;
        if (n == 0) continue;
        final now = _split(text.replaceAll(re, a['replace']! as String));
        if (now.isEmpty) continue;
        hits += n;
        changed++;
        setWords(c, _estimate(now, _dur(c)));
        edited(c);
      }
      result['replaced'] = hits;
      result['captions'] = changed;
    case 'captions.set_look':
      final look = (a['look']! as Map).cast<String, Object?>();
      for (final c in _captions(doc)) {
        (c['text']! as Map).addAll(look);
      }
      result['captions'] = _captions(doc).length;
    case 'captions.import_srt':
      int stamp(Match m, int g) =>
          ((int.parse(m[g]!) * 60 + int.parse(m[g + 1]!)) * 60 +
                  int.parse(m[g + 2]!)) *
              Flicks.perSecond +
          int.parse(m[g + 3]!) * (Flicks.perSecond ~/ 1000);
      final rows = RegExp(
        r'(\d+):(\d+):(\d+)[,.](\d+) --> (\d+):(\d+):(\d+)[,.](\d+)\r?\n(.+)',
      ).allMatches(a['srt']! as String).toList();
      if (rows.isEmpty) _fail(AcError.invalidArgument, 'bad_srt');
      if (a['replace'] != false) clear();
      for (final m in rows) {
        final s = stamp(m, 1), e = stamp(m, 5);
        add(s, e, _estimate(_split(m[9]!), e - s), 'srt');
      }
      result['count'] = rows.length;
      result['errorLines'] = <Object?>[];
    default:
      _fail(AcError.notImplemented, 'fake:$cmd');
  }
}

String fakeSrt(FakeMap doc) {
  String stamp(int fl) {
    final ms = fl ~/ (Flicks.perSecond ~/ 1000);
    String two(int v) => '$v'.padLeft(2, '0');
    return '${two(ms ~/ 3600000)}:${two(ms ~/ 60000 % 60)}:'
        '${two(ms ~/ 1000 % 60)},${'${ms % 1000}'.padLeft(3, '0')}';
  }

  return [
    for (final (i, c) in _captions(doc).indexed)
      '${i + 1}\r\n${stamp(_start(c))} --> ${stamp(_end(c))}\r\n'
          '${((c['text']! as Map)['words']! as List).map((w) => (w as Map)['text']).join(' ')}'
          '\r\n\r\n',
  ].join();
}
