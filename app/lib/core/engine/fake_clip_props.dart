// Speed, fades and canvas background of the fake engine (F-009, F-021,
// F-004), and the source/timeline time conversion the other fakes share.

import 'dart:convert';
import 'dart:math';

import 'engine_api.dart';

/// Speed of a clip as a fraction; pictures and text always run at 1x.
(int, int) fakeSpeedOf(Map<Object?, Object?> c) {
  final s = c['speed'];
  if ((c['type'] != 'video' && c['type'] != 'audio') || s is! Map) {
    return (1, 1);
  }
  return (s['num'] as int, s['den'] as int);
}

/// Source time covered by [fl] of the timeline.
int fakeToSrc(Map<Object?, Object?> c, int fl) {
  final (n, d) = fakeSpeedOf(c);
  return Flicks.scale(fl, n, d);
}

/// Timeline time taken by [fl] of the source.
int fakeToLine(Map<Object?, Object?> c, int fl) {
  final (n, d) = fakeSpeedOf(c);
  return Flicks.scale(fl, d, n);
}

/// Length on the timeline.
int fakeDurOf(Map<Object?, Object?> c) =>
    fakeToLine(c, (c['srcOutFl']! as int) - (c['srcInFl']! as int));

int fakeEndOf(Map<Object?, Object?> c) => (c['startFl']! as int) + fakeDurOf(c);

Never _fail(String m, [AcError e = AcError.invalidArgument]) =>
    throw EngineException(e, m);

List<(JsonMap, JsonMap)> _clips(JsonMap doc, Object? ids) {
  if (ids is! List) _fail('bad_arg:clipIds');
  final all = {
    for (final t in (doc['tracks']! as List).cast<JsonMap>())
      for (final c in (t['items']! as List).cast<JsonMap>()) c['id']: (t, c),
  };
  return [
    for (final id in ids)
      all[id] ?? _fail('clip_not_found: $id', AcError.notFound),
  ];
}

bool _hasSound(JsonMap doc, JsonMap c) {
  if (c['type'] == 'audio') return true;
  if (c['type'] != 'video' || (c['audio']! as Map)['detached'] == true) {
    return false;
  }
  for (final m in (doc['media']! as List).cast<Map>()) {
    if (m['id'] == c['mediaId']) return (m['probe'] as Map)['audio'] != null;
  }
  return false;
}

/// Runs one of the commands below on [doc]. [settle] puts a clip whose length
/// changed in place again: ripple on the main track, a free track elsewhere.
/// Returns false when nothing changed.
bool fakeClipPropCommand(
  JsonMap doc,
  String cmd,
  JsonMap a,
  JsonMap result, {
  required void Function(JsonMap track, JsonMap clip) settle,
}) {
  final before = jsonEncode(doc);

  void setSpeed(List<Object?> ids, int num, int den, bool? keepPitch) {
    if (num <= 0 || den <= 0 || num * 10 < den || num > den * 100) {
      _fail('speed_out_of_range');
    }
    var done = 0, skipped = 0;
    for (final (track, c) in _clips(doc, ids)) {
      if (c['type'] != 'video' && c['type'] != 'audio') {
        skipped++;
        continue;
      }
      final keep = keepPitch ?? (c['speed']! as Map)['keepPitch'] != false;
      c['speed'] = {'num': num, 'den': den, 'keepPitch': keep};
      if (fakeDurOf(c) < Flicks.perSecond ~/ 10) _fail('clip_too_short');
      settle(track, c);
      done++;
    }
    if (done == 0) _fail('no_speed');
    result
      ..['count'] = done
      ..['skipped'] = skipped;
  }

  switch (cmd) {
    case 'clip.set_speed':
      final n = a['num'], d = a['den'];
      if (n is! int || d is! int) _fail('bad_arg:num');
      setSpeed(a['clipIds']! as List, n, d, a['keepPitch'] as bool?);
    case 'clip.fit_duration':
      final (_, c) = _clips(doc, [a['clipId']]).single;
      final want = a['durationFl'];
      if (want is! int || want <= 0) _fail('bad_arg:durationFl');
      if (c['type'] != 'video' && c['type'] != 'audio') _fail('no_speed');
      final src = (c['srcOutFl']! as int) - (c['srcInFl']! as int);
      final n = (src / want * 1000).round();
      setSpeed([c['id']], n, 1000, null);
      result
        ..clear()
        ..['num'] = n
        ..['den'] = 1000
        ..['durationFl'] = fakeDurOf(c);
    case 'clip.set_fade':
      final values = {
        for (final (k, to) in [('inFl', 'fadeInFl'), ('outFl', 'fadeOutFl')])
          if (a[k] case final int v) to: v,
      };
      if (values.isEmpty || values.values.any((v) => v < 0)) {
        _fail('bad_arg:inFl');
      }
      var done = 0, skipped = 0;
      for (final (_, c) in _clips(doc, a['clipIds'])) {
        if (!_hasSound(doc, c)) {
          skipped++;
          continue;
        }
        final audio = c['audio']! as Map;
        values.forEach(
          (k, v) => v == 0
              ? audio.remove(k)
              : audio[k] = min(v, Flicks.fromSeconds(10)),
        );
        done++;
      }
      if (done == 0) _fail('no_audio');
      result
        ..['count'] = done
        ..['skipped'] = skipped;
    case 'background.set':
      final b = _checkBackground(doc, a['background']);
      if (a['clipIds'] == null) {
        (doc['settings']! as Map)['background'] =
            b ?? {'type': 'color', 'color': '#000000'};
      } else {
        var done = 0, skipped = 0;
        for (final (track, c) in _clips(doc, a['clipIds'])) {
          if (track['id'] != 't_main') {
            skipped++;
            continue;
          }
          b == null ? c.remove('background') : c['background'] = {...b};
          done++;
        }
        if (done == 0) _fail('not_main_track');
        result
          ..['count'] = done
          ..['skipped'] = skipped;
      }
    default:
      _fail('fake:$cmd', AcError.notImplemented);
  }
  return jsonEncode(doc) != before;
}

JsonMap? _checkBackground(JsonMap doc, Object? raw) {
  if (raw == null) return null;
  if (raw is! Map) _fail('bad_background');
  switch (raw['type']) {
    case 'color':
      final c = raw['color'];
      if (c is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(c)) {
        _fail('bad_background: color');
      }
      return {'type': 'color', 'color': c};
    case 'blur':
      final v = raw['blur'];
      if (v is! num || v < 0 || v > 100) _fail('bad_background: blur');
      return {'type': 'blur', 'blur': v};
    case 'image':
      final id = raw['mediaId'];
      final m = (doc['media']! as List)
          .cast<Map>()
          .where((m) => m['id'] == id)
          .firstOrNull;
      if (m == null) _fail('media_not_found', AcError.notFound);
      if (m['kind'] != 'image') _fail('bad_background: not an image');
      return {'type': 'image', 'mediaId': id};
    default:
      _fail('bad_background: type');
  }
}
