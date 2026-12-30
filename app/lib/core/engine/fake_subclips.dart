// Child clips of the fake engine (F-074): the engine's rules in short, for
// widget tests and UI work without the native library.

import 'dart:convert';
import 'dart:math';

import 'engine_api.dart';
import 'fake_clip_props.dart';

typedef FakeMap = Map<String, Object?>;

List<FakeMap> fakeSubclips(FakeMap doc) =>
    (doc['subclips'] ??= <Object?>[]) is List
    ? (doc['subclips']! as List).cast<FakeMap>()
    : [];

Iterable<FakeMap> _clips(FakeMap doc) sync* {
  for (final t in (doc['tracks']! as List).cast<Map>()) {
    for (final c in (t['items']! as List).cast<Map>()) {
      yield {...c.cast<String, Object?>(), r'$type': t['type']};
    }
  }
}

int _end(FakeMap c) => fakeEndOf(c);

int fakeDuration(FakeMap doc) =>
    _clips(doc).where((c) => c[r'$type'] == 'main').map(_end).fold(0, max);

Never _fail(AcError e, String m) => throw EngineException(e, m);

(int, int) _checked(FakeMap doc, int start, int end, String? self) {
  final e = min(end, fakeDuration(doc));
  if (e - start < Flicks.perSecond) {
    _fail(AcError.invalidArgument, 'subclip_too_short: 1 s');
  }
  for (final s in fakeSubclips(doc)) {
    if (s['id'] != self &&
        (s['startFl']! as int) < e &&
        start < (s['endFl']! as int)) {
      _fail(AcError.invalidArgument, 'subclip_overlap: ${s['id']}');
    }
  }
  return (start, e);
}

bool _parts(FakeMap doc) => fakeSubclips(doc).any((s) => s['part'] == true);

/// Parts always follow each other over the whole timeline (F-063 14).
void _refit(FakeMap doc) {
  if (!_parts(doc)) return;
  final end = fakeDuration(doc);
  final v = fakeSubclips(doc)
    ..removeWhere((s) => (s['startFl']! as int) >= end);
  if (v.length < 2) return v.clear();
  _sort(doc);
  v.first['startFl'] = 0;
  for (var i = 0; i + 1 < v.length; i++) {
    v[i]['endFl'] = v[i + 1]['startFl'];
  }
  v.last['endFl'] = end;
}

void _splitPart(
  FakeMap doc,
  FakeMap a,
  FakeMap result,
  String Function(String) newId,
) {
  final v = fakeSubclips(doc);
  if (v.isNotEmpty && !_parts(doc)) {
    _fail(AcError.invalidState, 'has_subclips: child clips');
  }
  final at = a['atFl']! as int, end = fakeDuration(doc);
  if (v.isEmpty && end > 0) {
    v.add({
      'id': newId('s'),
      'startFl': 0,
      'endFl': end,
      'title': null,
      'part': true,
    });
  }
  final i = v.indexWhere(
    (s) => (s['startFl']! as int) <= at && at < (s['endFl']! as int),
  );
  if (i < 0) _fail(AcError.invalidArgument, 'part_too_short: 1 s');
  final right = {...v[i], 'id': newId('s'), 'startFl': at, 'title': null};
  _border(v[i], right, at);
  v.insert(i + 1, right);
  result
    ..['leftId'] = v[i]['id']
    ..['subclipId'] = right['id'];
  final h = ((doc['highlight'] as Map?) ?? {}).cast<String, Object?>();
  if (a['liveDate'] != null) h['liveDate'] ??= a['liveDate'];
  doc['highlight'] = h;
}

void _border(FakeMap left, FakeMap right, int at) {
  if (at - (left['startFl']! as int) < Flicks.perSecond ||
      (right['endFl']! as int) - at < Flicks.perSecond) {
    _fail(AcError.invalidArgument, 'part_too_short: 1 s');
  }
  left['endFl'] = at;
  right['startFl'] = at;
}

void _sort(FakeMap doc) =>
    fakeSubclips(doc)
        .sort((a, b) => (a['startFl']! as int).compareTo(b['startFl']! as int));

FakeMap _find(FakeMap doc, Object? id) =>
    fakeSubclips(doc).where((s) => s['id'] == id).firstOrNull ??
    _fail(AcError.notFound, 'subclip_not_found: $id');

String _add(FakeMap doc, FakeMap a, String Function(String) newId) {
  final (s, e) = _checked(doc, a['startFl']! as int, a['endFl']! as int, null);
  final id = newId('s');
  fakeSubclips(doc)
      .add({'id': id, 'startFl': s, 'endFl': e, 'title': a['title']});
  _sort(doc);
  return id;
}

/// Runs a `subclip.*` command on [doc]. [addTitle] adds a title clip and
/// returns its id. Result fields go to [result].
void fakeSubclipCommand(
  FakeMap doc,
  String cmd,
  FakeMap a,
  FakeMap result, {
  required String Function(String prefix) newId,
  required String Function(String content, int startFl, int durationFl)
  addTitle,
  required void Function(String clipId, String content) setTitle,
}) {
  switch (cmd) {
    case 'subclip.add':
      result['subclipId'] = _add(doc, a, newId);
    case 'subclip.update':
      final s = _find(doc, a['subclipId']);
      if (s['part'] == true) {
        final v = fakeSubclips(doc);
        final i = v.indexOf(s);
        final from = a['startFl'] as int?, to = a['endFl'] as int?;
        if (from != null && i > 0 && from != s['startFl']) {
          _border(v[i - 1], s, from);
        }
        if (to != null && i + 1 < v.length && to != s['endFl']) {
          _border(s, v[i + 1], to);
        }
      } else if (a.containsKey('startFl') || a.containsKey('endFl')) {
        final (b, e) = _checked(
          doc,
          a['startFl'] as int? ?? s['startFl']! as int,
          a['endFl'] as int? ?? s['endFl']! as int,
          s['id']! as String,
        );
        s
          ..['startFl'] = b
          ..['endFl'] = e;
      }
      if (a.containsKey('title')) {
        final t = a['title'] as String?;
        s['title'] = t == null || t.trim().isEmpty ? null : t;
      }
      _sort(doc);
    case 'subclip.remove':
      for (final id in a['subclipIds']! as List) {
        fakeSubclips(doc).remove(_find(doc, id));
      }
      _refit(doc);
    case 'subclip.split_part':
      _splitPart(doc, a, result, newId);
    case 'subclip.set_options':
      final h = ((doc['highlight'] as Map?) ?? {}).cast<String, Object?>();
      for (final k in ['startNumber', 'nameTemplate', 'liveDate']) {
        if (!a.containsKey(k)) continue;
        a[k] == null ? h.remove(k) : h[k] = a[k];
      }
      doc['highlight'] = h;
    case 'subclip.autocut':
      if ((doc['settings']! as Map)['aspect'] != '9:16') {
        _fail(AcError.invalidState, 'not_portrait: 9:16 only');
      }
      final id = a['subclipId'] as String? ?? _add(doc, a, newId);
      final s = _find(doc, id);
      var title = _titleClip(doc, s);
      final content = a['content'] as String?;
      if (content != null && content.trim().isNotEmpty) {
        if (title == null) {
          final start = s['startFl']! as int;
          title = addTitle(content, start, (s['endFl']! as int) - start);
        } else if (a['keepText'] != true) {
          setTitle(title, content);
        }
      }
      result
        ..['subclipId'] = id
        ..['createdSubclip'] = a['subclipId'] == null
        ..['titleClipId'] = title
        ..['flags'] = [if (title == null) 'no_title'];
    case 'subclip.set_title_font':
      var n = 0;
      for (final s in fakeSubclips(doc)) {
        final id = _titleClip(doc, s);
        if (id == null) continue;
        for (final t in (doc['tracks']! as List).cast<Map>()) {
          for (final c in (t['items']! as List).cast<Map>()) {
            if (c['id'] == id) (c['text']! as Map)['font'] = a['font'];
          }
        }
        n++;
      }
      result['updated'] = n;
    default:
      _fail(AcError.notImplemented, 'fake:$cmd');
  }
}

String? _titleClip(FakeMap doc, FakeMap s) {
  for (final c in _clips(doc)) {
    final text = c['text'];
    if (text is Map &&
        (text['preset'] ?? TextPresets.highlightTitle) ==
            TextPresets.highlightTitle &&
        (c['startFl']! as int) < (s['endFl']! as int) &&
        _end(c) > (s['startFl']! as int)) {
      return c['id']! as String;
    }
  }
  return null;
}

/// Moves the child clips of [after] to where their content went. Returns the
/// ids of those left without content (removed).
List<String> fakeFollow(FakeMap before, FakeMap after) {
  final now = {for (final c in _clips(after)) c['id']: c};
  final gone = <String>[];
  for (final s in fakeSubclips(after).toList()) {
    int? lo, hi;
    for (final was in _clips(before)) {
      final c = now[was['id']];
      if (was[r'$type'] != 'main' || c == null) continue;
      final a = max(s['startFl']! as int, was['startFl']! as int);
      final b = min(s['endFl']! as int, _end(was));
      if (b <= a) continue;
      // Through the source: the speed may have changed too.
      int src(int fl) =>
          (was['srcInFl']! as int) +
          fakeToSrc(was, fl - (was['startFl']! as int));
      int line(int fl) =>
          (c['startFl']! as int) + fakeToLine(c, fl - (c['srcInFl']! as int));
      final s0 = max(src(a), c['srcInFl']! as int);
      final s1 = min(src(b), c['srcOutFl']! as int);
      if (s1 <= s0) continue;
      lo = lo == null ? line(s0) : min(lo, line(s0));
      hi = hi == null ? line(s1) : max(hi, line(s1));
    }
    if (lo == null || hi == null) {
      fakeSubclips(after).remove(s);
      gone.add(s['id']! as String);
    } else {
      s
        ..['startFl'] = lo
        ..['endFl'] = hi;
    }
  }
  _sort(after);
  _refit(after);
  return gone;
}

/// Runs `subclip.set_export` / `subclip.renumber` on the records.
void fakeExportRecord(FakeMap records, String cmd, FakeMap a) {
  if (cmd == 'subclip.renumber') {
    for (final r in records.values) {
      (r! as Map).remove('number');
    }
    return;
  }
  final r = ((records[a['subclipId']! as String] as Map?) ?? {})
      .cast<String, Object?>();
  if (a['status'] == 'exported') {
    r
      ..addAll({
        for (final k in ['file', 'number', 'version', 'at', 'contentHash'])
          k: a[k],
      })
      ..remove('error');
  } else {
    r['error'] = a['error'] ?? 'unknown';
  }
  records[a['subclipId']! as String] = r;
}

/// The `subclips` view of the project JSON.
List<FakeMap> fakeSubclipsView(FakeMap doc, FakeMap records) {
  final locked = [
    for (final r in records.values) (r! as Map)['number'] as int? ?? 0,
  ].fold(0, max);
  final h = doc['highlight'] as Map?;
  var next = locked > 0 ? locked + 1 : h?['startNumber'] as int? ?? 1;
  final first = h?['startNumber'] as int? ?? 1;
  return [
    for (final (i, s) in fakeSubclips(doc).indexed)
      () {
        final part = s['part'] == true;
        final r = records[s['id']] as Map?;
        final n = r?['number'] as int? ?? 0;
        final number = part
            ? first + i
            : n > 0
            ? n
            : next++;
        final titleId = part ? null : _titleClip(doc, s);
        final start = s['startFl']! as int, end = s['endFl']! as int;
        final inside = [
          for (final c in _clips(doc))
            if ((c['startFl']! as int) < end && _end(c) > start)
              {...c}
                ..remove('id')
                ..['startFl'] = max(c['startFl']! as int, start) - start
                ..['end'] = min(_end(c), end) - start
                ..['srcInFl'] =
                    (c['srcInFl']! as int) +
                    fakeToSrc(c, max(0, start - (c['startFl']! as int)))
                ..remove('srcOutFl'),
        ];
        final hash = jsonEncode([doc['settings'], inside]).hashCode.toString();
        final file = r?['file'];
        final modified =
            file != null &&
            (r!['contentHash'] != hash || (part && n != number));
        final text = titleId == null
            ? null
            : _clips(doc).firstWhere((c) => c['id'] == titleId)['text'] as Map?;
        return {
          ...s,
          'durationFl': end - start,
          'number': number,
          'code': '${part ? '' : 'HL'}${number.toString().padLeft(2, '0')}',
          'codeLocked': n > 0 && !part,
          'contentHash': hash,
          'tooShort': end - start < Flicks.perSecond,
          'titleClipId': titleId,
          'titleText':
              s['title'] ??
              (text?['content'] as String? ?? '').replaceAll('\n', ' '),
          'lastExport': file == null
              ? null
              : {'file': file, 'version': r!['version'] ?? 1, 'at': r['at']},
          'error': r?['error'],
          'modified': modified,
          'status': r?['error'] != null
              ? 'failed'
              : file == null
              ? 'never'
              : modified
              ? 'modified'
              : 'exported',
        };
      }(),
  ];
}
