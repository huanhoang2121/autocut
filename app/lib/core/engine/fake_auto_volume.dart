// Automatic music volume of the fake engine (F-071): volume points, scene
// kinds, a made-up speech search and `music.auto_volume.apply`, after
// m3-music-auto-volume.md.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'engine_api.dart';
import 'fake_audio.dart';
import 'fake_clip_props.dart';

const _second = Flicks.perSecond;
const _near = _second ~/ 10;

const fakeSceneKinds = {
  'speech',
  'broll',
  'timelapse',
  'teaser',
  'montage',
  'magic',
  'film',
};

/// What tests change about the made-up analysis.
class FakeAutoVolume {
  /// False plays an engine from before ABI 0.14.
  bool available = true;

  /// No speech model on this machine.
  bool modelMissing = false;

  /// Clips that cannot be read: silent, and named in `skipped`.
  Set<String> unreadable = {};

  /// Speech in seconds of every source; null = the first 4 s of every 12 s.
  List<(double, double)>? speech;

  Duration duration = const Duration(seconds: 1);

  /// Analyses started so far.
  int analyses = 0;

  /// Calls to `sampleVolume`.
  int samples = 0;
}

Never _fail(String m, [AcError e = AcError.invalidArgument, JsonMap? data]) =>
    throw EngineException(e, m, null, data);

List<JsonMap> _tracks(JsonMap doc) => (doc['tracks']! as List).cast<JsonMap>();
List<JsonMap> _items(JsonMap t) => (t['items']! as List).cast<JsonMap>();
List<JsonMap> _main(JsonMap doc) =>
    _items(_tracks(doc).firstWhere((t) => t['id'] == 't_main'));
int _start(JsonMap c) => c['startFl']! as int;

int _frame(JsonMap doc) {
  final fps = (doc['settings']! as Map)['fps'] as Map;
  return _second * (fps['den'] as int) ~/ (fps['num'] as int);
}

JsonMap _clip(JsonMap doc, Object? id) =>
    [
      for (final t in _tracks(doc))
        for (final c in _items(t))
          if (c['id'] == id) c,
    ].firstOrNull ??
    _fail('clip_not_found', AcError.notFound);

/// Source time at a timeline time, and back; not held inside the clip.
int _srcAt(JsonMap c, int fl) =>
    (c['srcInFl']! as int) + fakeToSrc(c, fl - _start(c));
int _lineAt(JsonMap c, int src) =>
    _start(c) + fakeToLine(c, src - (c['srcInFl']! as int));

JsonMap? _kfOf(JsonMap c) =>
    ((c['audio'] as Map?)?['volumeKeyframes'] as Map?)?.cast<String, Object?>();
List<JsonMap> _pointsOf(JsonMap c) =>
    (_kfOf(c)?['points'] as List? ?? const []).cast<JsonMap>();

void _sort(List<JsonMap> points) =>
    points.sort((a, b) => (a['srcFl']! as int).compareTo(b['srcFl']! as int));

bool _inside(JsonMap c, JsonMap p) {
  final at = _lineAt(c, p['srcFl']! as int);
  return at >= _start(c) && at <= fakeEndOf(c);
}

/// Gain at source time [src] among sorted [points].
double _gainAt(List<JsonMap> points, int src) {
  if (points.isEmpty) return 1;
  double g(JsonMap p) => (p['gain']! as num).toDouble();
  int s(JsonMap p) => p['srcFl']! as int;
  if (src <= s(points.first)) return g(points.first);
  for (var i = 1; i < points.length; i++) {
    final a = points[i - 1], b = points[i];
    if (src > s(b)) continue;
    var x = s(b) == s(a) ? 1.0 : (src - s(a)) / (s(b) - s(a));
    if (a['curve'] != 'linear') x = x * x * (3 - 2 * x);
    return g(a) + (g(b) - g(a)) * x;
  }
  return g(points.last);
}

/// `ac_clip_sample_volume_keyframes`.
Float32List fakeSampleVolume(
  JsonMap doc,
  String clipId,
  int t0,
  int t1,
  int count,
) {
  final c = _clip(doc, clipId);
  final kf = _kfOf(c);
  final points = kf?['enabled'] == false ? const <JsonMap>[] : _pointsOf(c);
  return Float32List.fromList([
    for (var i = 0; i < count; i++)
      _gainAt(
        points,
        _srcAt(c, count < 2 ? t0 : t0 + (t1 - t0) * i ~/ (count - 1)),
      ),
  ]);
}

/// Adds what the engine tells the app about every point.
void fakeVolumeView(JsonMap clip) {
  for (final p in _pointsOf(clip)) {
    final at = _lineAt(clip, p['srcFl']! as int);
    p['timelineFl'] = at;
    p['inside'] = at >= _start(clip) && at <= fakeEndOf(clip);
  }
}

/// Points of [clip] keep their timeline position while [change] gives it
/// other source times (`music.replace`, looping off).
void fakeKeepPoints(JsonMap clip, void Function() change) {
  final at = [
    for (final p in _pointsOf(clip)) _lineAt(clip, p['srcFl']! as int),
  ];
  change();
  for (final (i, p) in _pointsOf(clip).indexed) {
    p['srcFl'] = _srcAt(clip, at[i]);
  }
  // Another song under the same line does not make it stale.
  if (_kfOf(clip)?['auto'] case final Map<Object?, Object?> auto) {
    auto
      ..['zeroFl'] = _lineAt(clip, 0)
      ..['srcInFl'] = clip['srcInFl']
      ..['srcOutFl'] = clip['srcOutFl'];
  }
}

/// Clips other than music that are heard, with the track they are on.
List<JsonMap> _heard(JsonMap doc) {
  bool sound(Object? mediaId) => (doc['media']! as List).cast<Map>().any(
    (m) => m['id'] == mediaId && (m['probe'] as Map?)?['audio'] != null,
  );
  return [
    for (final t in _tracks(doc))
      if (t['muted'] != true)
        for (final c in _items(t))
          if ((c['type'] == 'video' || c['type'] == 'audio') &&
              c['role'] != 'music' &&
              (c['audio']! as Map)['muted'] != true &&
              (c['audio']! as Map)['detached'] != true &&
              ((c['audio']! as Map)['volume'] as num) > 0 &&
              sound(c['mediaId']))
            c,
  ];
}

String fakeSceneSignature(JsonMap doc, String mode) {
  final facts = jsonEncode([
    mode,
    for (final c in _heard(doc))
      [
        c['mediaId'],
        c['srcInFl'],
        c['srcOutFl'],
        c['startFl'],
        c['speed'],
        for (final r in (c['muteRegions'] as List? ?? const []).cast<Map>())
          if (r['purpose'] == 'music') [r['srcStartFl'], r['srcEndFl']],
      ],
    for (final c in _main(doc))
      [c['startFl'], fakeEndOf(c), if (mode == 'scenes') c['sceneKinds']],
  ]);
  var h = 0x811c9dc5;
  for (final b in utf8.encode(facts)) {
    h = ((h ^ b) * 0x01000193) & 0xFFFFFFFF;
  }
  return 'fake-${h.toRadixString(16)}';
}

/// Result of `ac_music_scene_analyze_start`.
JsonMap fakeAnalyzeScenes(JsonMap doc, String mode, FakeAutoVolume how) {
  final main = _main(doc);
  final end = main.isEmpty ? 0 : fakeEndOf(main.last);
  final said = <(int, int)>[];
  for (final c in _heard(doc)) {
    final (n, d) = fakeSpeedOf(c);
    if (n * 2 > d * 3 || how.unreadable.contains(c['id'])) continue;
    final a = c['srcInFl']! as int, b = c['srcOutFl']! as int;
    final ranges =
        how.speech ??
        [for (var s = 0; s * _second < b; s += 12) (s.toDouble(), s + 4.0)];
    for (final (s, e) in ranges) {
      final from = max(a, Flicks.fromSeconds(s));
      final to = min(b, Flicks.fromSeconds(e));
      if (to > from) said.add((_lineAt(c, from), _lineAt(c, to)));
    }
  }
  said.sort((x, y) => x.$1.compareTo(y.$1));
  final merged = <(int, int)>[];
  for (final (s, e) in said) {
    if (merged.isNotEmpty && s - merged.last.$2 < 3 * _second) {
      merged.last = (merged.last.$1, max(merged.last.$2, e));
    } else {
      merged.add((s, e));
    }
  }
  merged.removeWhere((r) => r.$2 - r.$1 < _second ~/ 4);

  // Paint kinds over each other, the strongest last.
  var scenes = <(int, int, String, String)>[
    if (end > 0) (0, end, 'broll', 'auto'),
  ];
  void paint(int s, int e, String kind, String source) {
    s = max(0, s);
    e = min(end, e);
    if (e <= s) return;
    scenes = [
      for (final x in scenes) ...[
        if (x.$1 < s) (x.$1, min(x.$2, s), x.$3, x.$4),
        if (x.$2 > e) (max(x.$1, e), x.$2, x.$3, x.$4),
      ],
      (s, e, kind, source),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
  }

  if (mode == 'scenes') {
    for (final c in main) {
      final (n, d) = fakeSpeedOf(c);
      if (n * 2 > d * 3) paint(_start(c), fakeEndOf(c), 'timelapse', 'auto');
    }
  }
  for (final (s, e) in merged) {
    paint(s, e, 'speech', 'auto');
  }
  if (mode == 'scenes') {
    for (final c in main) {
      for (final k in (c['sceneKinds'] as List? ?? const []).cast<Map>()) {
        final s = max(k['srcInFl'] as int, c['srcInFl']! as int);
        final e = min(k['srcOutFl'] as int, c['srcOutFl']! as int);
        paint(_lineAt(c, s), _lineAt(c, e), k['kind'] as String, 'user');
      }
    }
  }
  final joined = <(int, int, String, String)>[];
  for (final x in scenes) {
    final last = joined.lastOrNull;
    if (last != null && last.$3 == x.$3 && last.$4 == x.$4) {
      joined.last = (last.$1, x.$2, x.$3, x.$4);
    } else {
      joined.add(x);
    }
  }
  return {
    'signature': fakeSceneSignature(doc, mode),
    'speechSource': _heard(doc).isEmpty ? 'none' : 'vad',
    'scenes': [
      for (final (s, e, kind, source) in joined)
        {'startFl': s, 'endFl': e, 'kind': kind, 'source': source},
    ],
    'cutsFl': [for (final c in main.skip(1)) c['startFl']],
    'skipped': [
      for (final c in _heard(doc))
        if (how.unreadable.contains(c['id']))
          {'clipId': c['id'], 'reason': 'offline'},
    ],
  };
}

/// Curve over the whole timeline: (time, gain).
List<(int, double)> _curve(
  List<JsonMap> scenes,
  List<int> cuts,
  double Function(String kind) level,
) {
  if (scenes.isEmpty) return const [(0, 1)];
  final first = level(scenes.first['kind']! as String);
  final points = <(int, double)>[];
  var now = first;
  for (final s in scenes.skip(1)) {
    final to = level(s['kind']! as String);
    if (to == now) continue;
    final t = s['startFl']! as int;
    final down = to < now;
    var a = down
        ? t - _second
        : cuts.where((c) => c >= t && c <= t + _second).firstOrNull ?? t;
    var b = down ? t : a + _second;
    if (points.isNotEmpty && points.last.$1 > a) {
      if (down) {
        // No room to get up: turn around half way.
        final (lastAt, high) = points.removeLast();
        final (from, low) = points.lastOrNull ?? (lastAt, high);
        final mid = (from + b) ~/ 2;
        final reach = min(1, (mid - from) / _second);
        points.add((mid, low + (high - low) * reach));
        points.add((b, to));
        now = to;
        continue;
      }
      a = points.last.$1;
      b = max(b, a + 1);
    }
    points
      ..add((a, now))
      ..add((b, to));
    now = to;
  }
  return points.isEmpty ? [(0, first)] : points;
}

/// Runs `clip.volume_kf.*`, `scene.*` or `music.auto_volume.apply` on [doc].
/// Returns false when nothing changed.
bool fakeAutoVolumeCommand(JsonMap doc, String cmd, JsonMap a, JsonMap result) {
  final before = jsonEncode(doc);
  switch (cmd) {
    case 'scene.set_kind' || 'scene.clear_kind':
      _setKind(doc, a, clear: cmd == 'scene.clear_kind');
    case 'music.auto_volume.apply':
      _apply(doc, a, result);
    case 'clip.volume_kf.clear' || 'clip.volume_kf.set_enabled':
      for (final id in a['clipIds']! as List) {
        final c = _clip(doc, id);
        final kf = _kfOf(c);
        if (cmd == 'clip.volume_kf.clear') {
          (c['audio'] as Map?)?.remove('volumeKeyframes');
        } else if (kf == null) {
          _fail('no_keyframes', AcError.invalidState);
        } else {
          (c['audio']! as Map)['volumeKeyframes'] = {
            ...kf,
            'enabled': a['enabled'] == true,
          };
        }
      }
    default:
      _editPoints(doc, cmd, a, result);
  }
  return jsonEncode(doc) != before;
}

double _checkGain(Object? g) {
  if (g is! num || g.isNaN || g < 0 || g > 2) _fail('bad_gain');
  return g.toDouble();
}

void _editPoints(JsonMap doc, String cmd, JsonMap a, JsonMap result) {
  final c = _clip(doc, a['clipId']);
  if (c['type'] != 'audio' && c['type'] != 'video') _fail('no_audio');
  final audio = c['audio']! as Map;
  final frame = _frame(doc);
  if (cmd == 'clip.volume_kf.add') {
    final at = (a['timelineFl']! as int).clamp(_start(c), fakeEndOf(c));
    final src = _srcAt(c, at);
    final kf = audio['volumeKeyframes'] ??= <String, Object?>{
      'enabled': true,
      'points': <Object?>[],
    };
    final points = ((kf as Map)['points'] as List).cast<JsonMap>();
    final gain = a['gain'] == null
        ? _gainAt(points, src)
        : _checkGain(a['gain']);
    final near = points
        .where((p) => (_lineAt(c, p['srcFl']! as int) - at).abs() <= frame)
        .firstOrNull;
    if (near != null) {
      _touch(near);
      near['gain'] = gain;
      if (a['curve'] != null) near['curve'] = a['curve'];
      result['pointId'] = near['id'];
      return;
    }
    final id = _nextId(points);
    points.add({
      'id': id,
      'srcFl': src,
      'gain': gain,
      'curve': a['curve'] ?? 'smooth',
      'origin': 'user',
    });
    _sort(points);
    result['pointId'] = id;
    return;
  }
  if (audio['volumeKeyframes'] == null) {
    _fail('no_keyframes', AcError.invalidState);
  }
  final points = _pointsOf(c);
  if (cmd == 'clip.volume_kf.delete') {
    final ids = (a['pointIds']! as List).toSet();
    if (!ids.every((id) => points.any((p) => p['id'] == id))) {
      _fail('point_not_found', AcError.notFound);
    }
    points.removeWhere((p) => ids.contains(p['id']));
    if (points.isEmpty) audio.remove('volumeKeyframes');
    return;
  }
  if (cmd != 'clip.volume_kf.update') {
    _fail('fake:$cmd', AcError.notImplemented);
  }
  final i = points.indexWhere((p) => p['id'] == a['pointId']);
  if (i < 0) _fail('point_not_found', AcError.notFound);
  final p = points[i];
  final gain = a['gain'] == null ? null : _checkGain(a['gain']);
  if (a['timelineFl'] case final int want) {
    int line(int k) => _lineAt(c, points[k]['srcFl']! as int);
    final lo = max(_start(c), i > 0 ? line(i - 1) + frame : _start(c));
    final hi = min(
      fakeEndOf(c),
      i + 1 < points.length ? line(i + 1) - frame : fakeEndOf(c),
    );
    if (hi >= lo) {
      final src = _srcAt(c, want.clamp(lo, hi));
      if (src != p['srcFl']) {
        _touch(p);
        p['srcFl'] = src;
      }
    }
  }
  if (gain != null && gain != p['gain']) {
    _touch(p);
    p['gain'] = gain;
  }
  if (a['curve'] != null && a['curve'] != p['curve']) {
    _touch(p);
    p['curve'] = a['curve'];
  }
}

/// A point someone changed is theirs from now on.
void _touch(JsonMap p) {
  if (p['origin'] != 'auto') return;
  p['origin'] = 'user';
  p['autoFl'] = p['srcFl'];
}

String _nextId(List<JsonMap> points) {
  final used = {for (final p in points) p['id']};
  var n = points.length + 1;
  while (used.contains('k$n')) {
    n++;
  }
  return 'k$n';
}

void _setKind(JsonMap doc, JsonMap a, {required bool clear}) {
  final s = a['startFl'], e = a['endFl'], kind = a['kind'];
  if (s is! int || e is! int || s < 0 || e <= s) _fail('bad_range');
  if (!clear && !fakeSceneKinds.contains(kind)) _fail('bad_kind');
  var any = false;
  for (final c in _main(doc)) {
    final from = max(s, _start(c)), to = min(e, fakeEndOf(c));
    if (to <= from) continue;
    any = true;
    final x = _srcAt(c, from), y = _srcAt(c, to);
    final kinds = <JsonMap>[
      for (final k
          in (c['sceneKinds'] as List? ?? const []).cast<JsonMap>()) ...[
        if ((k['srcInFl']! as int) < x)
          {...k, 'srcOutFl': min(k['srcOutFl']! as int, x)},
        if ((k['srcOutFl']! as int) > y)
          {...k, 'srcInFl': max(k['srcInFl']! as int, y)},
      ],
      if (!clear) {'srcInFl': x, 'srcOutFl': y, 'kind': kind},
    ]..sort((p, q) => (p['srcInFl']! as int).compareTo(q['srcInFl']! as int));
    kinds.isEmpty ? c.remove('sceneKinds') : c['sceneKinds'] = kinds;
  }
  if (!any) _fail('no_main_clip', AcError.invalidState);
}

void _apply(JsonMap doc, JsonMap a, JsonMap result) {
  final mode = a['mode'];
  if (mode != 'voice' && mode != 'scenes') _fail('bad_arg:mode');
  if (a['signature'] != fakeSceneSignature(doc, mode! as String)) {
    _fail('scenes_outdated', AcError.invalidState);
  }
  final levels = (a['levels']! as Map).cast<String, num>();
  for (final v in levels.values) {
    _checkGain(v);
  }
  var clamped = false;
  final used = {for (final k in fakeSceneKinds) k: (levels[k] ?? 1).toDouble()};
  if (used['speech']! < 0.1) {
    used['speech'] = 0.1;
    clamped = true;
  }
  final named = a['clipIds'] as List?;
  final music = [
    for (final t in _tracks(doc))
      for (final c in _items(t))
        if (c['type'] == 'audio' && c['role'] == 'music') c,
  ];
  final clips = <JsonMap>[];
  var skipped = 0;
  if (named != null) {
    clips.addAll([for (final id in named) _clip(doc, id)]);
    if (clips.any((c) => c['role'] != 'music')) _fail('not_music');
  } else {
    for (final c in music) {
      fakeRegionSpan(doc, c['id']) == null ? clips.add(c) : skipped++;
    }
  }
  if (clips.isEmpty) _fail('no_music', AcError.notFound);
  final mine = [
    for (final c in clips)
      ..._pointsOf(c).where((p) => p['origin'] == 'user' && _inside(c, p)),
  ].length;
  final keep = a['userPoints'];
  if (mine > 0 && keep == null) {
    _fail('user_points_exist', AcError.invalidState, {'userPoints': mine});
  }
  final curve = _curve(
    (a['scenes']! as List).cast<JsonMap>(),
    (a['cutsFl'] as List? ?? const []).cast<int>(),
    (kind) => used[kind] ?? 1,
  );
  final whole = <JsonMap>[
    for (final (at, g) in curve) {'srcFl': at, 'gain': g, 'curve': 'smooth'},
  ];
  final main = _main(doc);
  final end = main.isEmpty ? 0 : fakeEndOf(main.last);
  var total = 0, kept = 0;
  for (final c in clips) {
    final s = _start(c), e = fakeEndOf(c);
    final audio = c['audio']! as Map;
    final own = keep == 'keep'
        ? _pointsOf(c).where((p) => p['origin'] == 'user').toList()
        : const <JsonMap>[];
    kept += own.where((p) => _inside(c, p)).length;
    final at = <int, double>{
      for (final p in whole)
        if (p['srcFl']! as int case final t when t >= s && t <= e)
          t: p['gain']! as double,
    };
    // Coming in or going out in the middle of a ramp, or of one long scene.
    for (final t in [s, e]) {
      final g = _gainAt(whole, t);
      final edge = at.isEmpty
          ? null
          : t == s
          ? at[at.keys.reduce(min)]
          : at[at.keys.reduce(max)];
      if (edge != g) at[t] = g;
    }
    final points = <JsonMap>[...own];
    for (final t in at.keys.toList()..sort()) {
      final src = _srcAt(c, t);
      if (own.any(
        (p) =>
            ((p['srcFl']! as int) - src).abs() <= _near ||
            ((p['autoFl'] as int? ?? -_second * 9) - src).abs() <= _near,
      )) {
        continue;
      }
      points.add({
        'id': _nextId(points),
        'srcFl': src,
        'gain': at[t],
        'curve': 'smooth',
        'origin': 'auto',
      });
    }
    _sort(points);
    total += points.where((p) => _inside(c, p)).length;
    audio['volumeKeyframes'] = <String, Object?>{
      'enabled': true,
      'points': points,
      'auto': <String, Object?>{
        'mode': mode,
        'levels': {...used},
        'signature': a['signature'],
        // Only the fake: where the clip was, to tell when it is stale.
        'zeroFl': _lineAt(c, 0),
        'srcInFl': c['srcInFl'],
        'srcOutFl': c['srcOutFl'],
      },
    };
    if (a['resetVolume'] == true) audio['volume'] = 1.0;
    bool joins(JsonMap x, JsonMap y) =>
        x['mediaId'] == y['mediaId'] &&
        fakeEndOf(x) == _start(y) &&
        x['srcOutFl'] == y['srcInFl'];
    if (audio['fadeInFl'] == null && !music.any((o) => joins(o, c))) {
      audio['fadeInFl'] = min(Flicks.fromSeconds(0.6), e - s);
    }
    if (audio['fadeOutFl'] == null && !music.any((o) => joins(c, o))) {
      audio['fadeOutFl'] = max(
        0,
        min(
          Flicks.fromSeconds(e == end ? 3.5 : 1),
          e - s - (audio['fadeInFl'] as int? ?? 0),
        ),
      );
    }
  }
  result.addAll({
    'count': clips.length,
    'points': total,
    'keptUserPoints': kept,
    'clamped': clamped,
    'skipped': skipped,
  });
}

/// The `music_volume` query.
JsonMap fakeMusicVolume(JsonMap doc) {
  final signatures = <String, String>{};
  final slack = _frame(doc);
  return {
    'clips': [
      for (final t in _tracks(doc))
        for (final c in _items(t))
          if (c['type'] == 'audio' && c['role'] == 'music')
            if (_kfOf(c) case final kf?)
              _volumeOf(doc, c, kf, signatures, slack),
    ],
  };
}

JsonMap _volumeOf(
  JsonMap doc,
  JsonMap c,
  JsonMap kf,
  Map<String, String> signatures,
  int slack,
) {
  final s = _start(c), e = fakeEndOf(c);
  final inside = _pointsOf(c).where((p) {
    final at = _lineAt(c, p['srcFl']! as int);
    return at >= s && at <= e;
  }).toList();
  final auto = kf['auto'] as Map?;
  final mode = auto?['mode'] as String?;
  final stale =
      auto != null &&
      (auto['signature'] !=
              (signatures[mode!] ??= fakeSceneSignature(doc, mode)) ||
          (_lineAt(c, 0) - (auto['zeroFl'] as int)).abs() > slack ||
          (c['srcInFl']! as int) < (auto['srcInFl'] as int) ||
          (c['srcOutFl']! as int) > (auto['srcOutFl'] as int));
  return {
    'clipId': c['id'],
    'enabled': kf['enabled'] != false,
    'points': inside.length,
    'userPoints': inside.where((p) => p['origin'] == 'user').length,
    'mode': mode,
    'levels': auto?['levels'],
    'stale': stale,
  };
}
