// Overlay layers of the fake engine (F-031, m2-motion-overlay.md 2 and 3).
// Overlay tracks are drawn in the order of the document: the last one is on
// top.

import 'dart:convert';
import 'dart:math';
import 'dart:ui' show Size;

import '../../features/editor/domain/clip_transform.dart';
import 'engine_api.dart';
import 'fake_clip_props.dart';

const _maxTracks = 10;

Never _fail(String m, [AcError e = AcError.invalidArgument]) =>
    throw EngineException(e, m);

/// Runs one of `clip.set_opacity`, `clip.set_frame` and `overlay.*`; false =
/// nothing changed. Ids of new objects go to [created].
bool fakeOverlayCommand(
  JsonMap doc,
  String cmd,
  JsonMap a,
  JsonMap result, {
  required String Function(String prefix) newId,
  required List<String> created,
}) {
  final before = jsonEncode(doc);
  final tracks = (doc['tracks']! as List).cast<JsonMap>();
  List<JsonMap> items(JsonMap t) => (t['items']! as List).cast<JsonMap>();
  List<JsonMap> overlays() => [
    for (final t in tracks)
      if (t['type'] == 'overlay') t,
  ];
  (JsonMap, JsonMap) find(Object? id) {
    for (final t in tracks) {
      for (final c in items(t)) {
        if (c['id'] == id) return (t, c);
      }
    }
    _fail('clip_not_found: $id', AcError.notFound);
  }

  (JsonMap, JsonMap) layer(Object? id) {
    final f = find(id);
    if (f.$1['type'] != 'overlay') _fail('not_overlay');
    return f;
  }

  List<(JsonMap, JsonMap)> clips() {
    final ids = a['clipIds'];
    if (ids is! List || ids.isEmpty) _fail('bad_arg:clipIds');
    return [for (final id in ids) find(id)];
  }

  bool free(JsonMap t, int start, int end, [JsonMap? but]) => !items(t).any(
    (c) =>
        !identical(c, but) &&
        (c['startFl']! as int) < end &&
        fakeEndOf(c) > start,
  );

  /// New overlay track right above [below], or above all of them.
  JsonMap addTrack([JsonMap? below]) {
    if (overlays().length >= _maxTracks) {
      _fail(
        'track_limit: maximum number of overlay tracks reached',
        AcError.invalidState,
      );
    }
    final t = <String, Object?>{
      'id': newId('t'),
      'type': 'overlay',
      'items': <Object?>[],
    };
    final at = below ?? overlays().lastOrNull;
    if (at == null) {
      tracks.add(t);
    } else {
      tracks.insert(tracks.indexOf(at) + 1, t);
    }
    created.add(t['id']! as String);
    return t;
  }

  void put(JsonMap track, JsonMap clip) {
    (track['items']! as List)
      ..add(clip)
      ..sort(
        (x, y) =>
            ((x as Map)['startFl'] as int).compareTo((y as Map)['startFl']),
      );
  }

  final canvasOf = ((doc['settings']! as Map)['canvas'] as List).cast<num>();
  final canvas = Size(canvasOf[0].toDouble(), canvasOf[1].toDouble());

  void place(JsonMap clip, String anchor) {
    final media = (doc['media']! as List).cast<Map>().firstWhere(
      (m) => m['id'] == clip['mediaId'],
    );
    final probe = media['probe'] as Map;
    final v = (probe['video'] ?? probe['image']) as Map;
    var size = Size(
      (v['width'] as num? ?? 1920).toDouble(),
      (v['height'] as num? ?? 1080).toDouble(),
    );
    if ((v['rotation'] as num? ?? 0) % 180 != 0) size = size.flipped;
    final t = clip['transform']! as Map;
    final at = ClipTransform.fromJson(t)
        .anchored(Anchor.values.byName(anchor), canvas, size);
    t
      ..['x'] = at.x
      ..['y'] = at.y;
  }

  /// Bottom first: the overlay clips on screen together with [clip].
  List<(JsonMap, JsonMap)> layersOf(JsonMap clip) => [
    for (final t in overlays())
      for (final c in items(t))
        if ((c['startFl']! as int) < fakeEndOf(clip) &&
            fakeEndOf(c) > (clip['startFl']! as int))
          (t, c),
  ];

  switch (cmd) {
    case 'clip.set_opacity':
      final v = a['opacity'];
      if (v is! num || v < 0 || v > 1) _fail('bad_value: opacity');
      final all = clips();
      final value = (v * 100).round() / 100;
      var count = 0;
      for (final (_, c) in all) {
        if (c['type'] != 'video' && c['type'] != 'image') continue;
        count++;
        if (value == 1) {
          c.remove('opacity');
        } else {
          c['opacity'] = value;
        }
      }
      if (count == 0) _fail('not_visual');
      result
        ..['count'] = count
        ..['skipped'] = all.length - count;
    case 'clip.set_frame':
      void range(String k, num most) {
        final v = a[k];
        if (v != null && (v is! num || v < 0 || v > most)) {
          _fail('bad_value: $k');
        }
      }
      range('radius', 200);
      range('border', 20);
      final color = a['borderColor'];
      if (color != null &&
          (color is! String || !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(color))) {
        _fail('bad_value: borderColor');
      }
      final all = clips();
      var count = 0;
      for (final (t, c) in all) {
        if (t['type'] != 'overlay' || c['layout'] != null) continue;
        count++;
        final old = c['frame'] as Map? ?? const {};
        c['frame'] = {
          'radius': a['radius'] ?? old['radius'] ?? 0,
          'border': a['border'] ?? old['border'] ?? 0,
          'borderColor': color ?? old['borderColor'] ?? '#FFFFFF',
        };
      }
      if (count == 0) _fail('not_overlay');
      result
        ..['count'] = count
        ..['skipped'] = all.length - count;
    case 'overlay.add':
      final media = (doc['media']! as List)
          .cast<Map>()
          .where((m) => m['id'] == a['mediaId'])
          .firstOrNull;
      if (media == null) _fail('media_not_found', AcError.notFound);
      if (media['kind'] == 'audio') _fail('media_no_video');
      final at = a['atFl'];
      if (at is! int || at < 0) _fail('negative_time');
      final image = media['kind'] == 'image';
      final whole = (media['probe'] as Map)['durationFl'] as int? ?? 0;
      final asked = a['durationFl'] as int?;
      final length = image
          ? asked ?? Flicks.fromSeconds(3)
          : min(asked ?? whole, whole);
      if (length < Flicks.perSecond ~/ 10) _fail('clip_too_short');
      final end = at + length;
      final all = overlays();
      final wanted = a['trackId'];
      var track = all
          .where((t) => t['id'] == wanted && free(t, at, end))
          .firstOrNull;
      if (track == null) {
        if (all.isNotEmpty && free(all.last, at, end)) {
          track = all.last;
        } else if (all.length >= _maxTracks) {
          track =
              all.reversed.where((t) => free(t, at, end)).firstOrNull ??
              _fail(
                'track_limit: maximum number of overlay tracks reached',
                AcError.invalidState,
              );
        } else {
          track = addTrack();
        }
      }
      final clip = <String, Object?>{
        'id': newId('c'),
        'type': media['kind'],
        'mediaId': media['id'],
        'startFl': at,
        'srcInFl': 0,
        'srcOutFl': length,
        'speed': {'num': 10, 'den': 10, 'keepPitch': true},
        'transform': <String, Object?>{
          'fit': 'fit',
          'x': 0.0,
          'y': 0.0,
          'scale': 0.35,
          'rotationDeg': 0,
          'flipH': false,
          'flipV': false,
          'crop': null,
        },
        'audio': {'volume': 1.0, 'muted': false, 'detached': false},
        'muteRegions': <Object?>[],
        'layout': null,
      };
      place(clip, 'tr');
      put(track, clip);
      created.add(clip['id']! as String);
      result
        ..['clipId'] = clip['id']
        ..['trackId'] = track['id']
        ..['startFl'] = at;
    case 'overlay.place':
      final anchor = a['anchor'];
      if (!Anchor.values.any((v) => v.name == anchor)) {
        _fail('bad_value: anchor');
      }
      final all = clips();
      var count = 0;
      for (final (t, c) in all) {
        if (t['type'] != 'overlay' || c['layout'] != null) continue;
        count++;
        place(c, anchor! as String);
      }
      if (count == 0) _fail('not_overlay');
      result
        ..['count'] = count
        ..['skipped'] = all.length - count;
    case 'overlay.reorder':
      final (from, clip) = layer(a['clipId']);
      final stack = layersOf(clip);
      final i = stack.indexWhere((x) => identical(x.$2, clip));
      final to = switch (a['to']) {
        'up' => min(i + 1, stack.length - 1),
        'down' => max(i - 1, 0),
        'top' => stack.length - 1,
        'bottom' => 0,
        _ => _fail('bad_value: to'),
      };
      if (to != i) {
        // It goes between the tracks of its new neighbours.
        final others = [...stack]..removeAt(i);
        final low = to == 0 ? null : others[to - 1].$1;
        final high = to == others.length ? null : others[to].$1;
        (from['items']! as List).remove(clip);
        final gone = items(from).isEmpty;
        final all = overlays();
        final lo = low == null ? -1 : all.indexOf(low);
        final hi = high == null ? all.length : all.indexOf(high);
        final between = [
          for (var k = lo + 1; k < hi; k++)
            if (!gone || !identical(all[k], from)) all[k],
        ];
        if (gone) tracks.remove(from);
        final JsonMap target;
        if (between.isNotEmpty) {
          target = low != null ? between.first : between.last;
        } else if (low != null) {
          target = addTrack(low);
        } else {
          target = addTrack(high);
          // Right below instead of above.
          tracks
            ..remove(target)
            ..insert(tracks.indexOf(high!), target);
        }
        put(target, clip);
      }
      final now = layersOf(clip);
      final k = now.indexWhere((x) => identical(x.$2, clip));
      result
        ..['clipId'] = clip['id']
        ..['trackId'] = now[k].$1['id']
        ..['layer'] = k + 1
        ..['layers'] = now.length;
    case 'overlay.cover':
      final (from, clip) = layer(a['clipId']);
      if (clip['type'] != 'image') _fail('not_image');
      final main = items(tracks.firstWhere((t) => t['type'] == 'main'));
      if (main.isEmpty) _fail('no_main_clip');
      final end = fakeEndOf(main.last);
      var track = from;
      if (!free(from, 0, end, clip)) {
        track = addTrack(from);
        (from['items']! as List).remove(clip);
        put(track, clip);
      }
      clip
        ..['startFl'] = 0
        ..['srcInFl'] = 0
        ..['srcOutFl'] = end;
      result
        ..['clipId'] = clip['id']
        ..['trackId'] = track['id']
        ..['durationFl'] = end;
  }
  return jsonEncode(doc) != before;
}
