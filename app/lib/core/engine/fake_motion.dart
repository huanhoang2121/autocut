// Text motion of the fake engine (F-016, m2-motion-overlay.md 1).

import 'dart:convert';
import 'dart:math';

import 'engine_api.dart';
import 'fake_clip_props.dart';

Never _fail(String m, [AcError e = AcError.invalidArgument]) =>
    throw EngineException(e, m);

final int _step = Flicks.perSecond ~/ 20;

/// Adds the computed `activeFl` to the motion of [clip] (`get_json` only).
void fakeMotionActive(Map<Object?, Object?> clip) {
  final m = clip['motion'];
  if (m is! Map) return;
  final sides = [
    for (final k in ['in', 'out'])
      if (m[k] case final Map<Object?, Object?> v) v,
  ];
  int of(Map<Object?, Object?> v) => v['durationFl'] as int? ?? 0;
  final sum = sides.fold(0, (n, v) => n + of(v));
  final length = fakeDurOf(clip);
  for (final v in sides) {
    v['activeFl'] = sum <= length ? of(v) : Flicks.scale(length, of(v), sum);
  }
}

/// The first part of a split keeps `in`, the second one `out`.
void fakeSplitMotion(JsonMap left, JsonMap right) {
  for (final (clip, side) in [(left, 'out'), (right, 'in')]) {
    final m = clip['motion'];
    if (m is! Map) continue;
    m.remove(side);
    if (m.isEmpty) clip.remove('motion');
  }
}

/// Runs `text.set_motion` or `text.apply_motion_to_track`; false = nothing
/// changed.
bool fakeMotionCommand(JsonMap doc, String cmd, JsonMap a, JsonMap result) {
  final before = jsonEncode(doc);
  final tracks = (doc['tracks']! as List).cast<JsonMap>();
  (JsonMap, JsonMap) find(Object? id) {
    for (final t in tracks) {
      for (final c in (t['items']! as List).cast<JsonMap>()) {
        if (c['id'] == id) return (t, c);
      }
    }
    _fail('clip_not_found: $id', AcError.notFound);
  }

  final limited = <JsonMap>[];

  /// Puts [sides] on [clip]; a missing side stays as it is.
  void put(JsonMap clip, Map<String, JsonMap?> sides) {
    final motion = <String, Object?>{...?(clip['motion'] as Map?)?.cast()};
    for (final e in sides.entries) {
      final want = e.value;
      if (want == null) {
        motion.remove(e.key);
        continue;
      }
      final other = motion[e.key == 'in' ? 'out' : 'in'];
      final taken = other is Map ? other['durationFl'] as int? ?? 0 : 0;
      final old = motion[e.key];
      var fl =
          want['durationFl'] as int? ??
          (old is Map && old['kind'] == want['kind']
              ? old['durationFl']! as int
              : Flicks.fromSeconds(want['kind'] == 'type' ? 1 : 0.3));
      fl = (fl / _step).round() * _step;
      final room = fakeDurOf(clip) - taken;
      if (fl > room) {
        fl = max(0, room) ~/ _step * _step;
        if (fl < _step * 2) _fail('clip_too_short');
        limited.add({'clipId': clip['id'], 'side': e.key, 'durationFl': fl});
      }
      motion[e.key] = {...want, 'durationFl': fl};
    }
    if (motion.isEmpty) {
      clip.remove('motion');
    } else {
      clip['motion'] = motion;
    }
  }

  bool onText(JsonMap track, JsonMap clip) =>
      track['type'] == 'text' && clip['type'] == 'text';

  var count = 0;
  switch (cmd) {
    case 'text.set_motion':
      final ids = a['clipIds'];
      if (ids is! List || ids.isEmpty) _fail('bad_arg:clipIds');
      final sides = <String, JsonMap?>{
        for (final k in ['in', 'out'])
          if (a.containsKey(k)) k: _checked(a[k]),
      };
      if (sides.isEmpty) _fail('bad_arg:in');
      final found = [for (final id in ids) find(id)];
      for (final (t, c) in found) {
        if (!onText(t, c)) continue;
        put(c, sides);
        count++;
      }
      if (count == 0) _fail('not_text');
      result['skipped'] = found.length - count;
    case 'text.apply_motion_to_track':
      final (track, from) = find(a['fromClipId']);
      if (!onText(track, from)) _fail('not_text');
      final motion = from['motion'] as Map?;
      for (final c in (track['items']! as List).cast<JsonMap>()) {
        if (c['type'] != 'text') continue;
        count++;
        if (identical(c, from)) continue;
        c.remove('motion');
        put(c, {
          for (final k in ['in', 'out'])
            k: (motion?[k] as Map?)?.cast<String, Object?>(),
        });
      }
  }
  result
    ..['count'] = count
    ..['limited'] = limited;
  return jsonEncode(doc) != before;
}

JsonMap? _checked(Object? m) {
  if (m == null) return null;
  if (m is! Map) _fail('bad_value: motion');
  final kind = m['kind'];
  if (!const ['fade', 'slide', 'zoom', 'type'].contains(kind)) {
    _fail('bad_value: kind');
  }
  final dir = m['dir'] ?? 'up';
  if (kind == 'slide' && !const ['up', 'down', 'left', 'right'].contains(dir)) {
    _fail('bad_value: dir');
  }
  final fl = m['durationFl'];
  if (fl != null &&
      (fl is! int ||
          fl < Flicks.perSecond ~/ 10 ||
          fl > Flicks.perSecond * 2)) {
    _fail('bad_value: durationFl');
  }
  return {'kind': kind, if (kind == 'slide') 'dir': dir, 'durationFl': ?fl};
}
