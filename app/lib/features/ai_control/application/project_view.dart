// What AI clients read of a project: seconds instead of flicks, and by
// default only the fields that matter for editing.

import 'package:autocut_control/autocut_control.dart';

import '../../../core/engine/engine_api.dart';
import '../../editor/domain/subclip.dart';
import '../../media/domain/media_item.dart';

const _identity = {
  'x': 0,
  'y': 0,
  'scale': 1,
  'rotationDeg': 0,
  'flipH': false,
  'flipV': false,
};

/// Speed as a fraction; pictures and text always run at 1x.
(int, int) _speed(Map<Object?, Object?> c) {
  final s = c['speed'];
  return (c['type'] == 'video' || c['type'] == 'audio') &&
          s is Map &&
          s['num'] is int &&
          s['den'] is int
      ? (s['num'] as int, s['den'] as int)
      : (1, 1);
}

int _toLine(Map<Object?, Object?> c, int srcFl) {
  final (n, d) = _speed(c);
  return Flicks.scale(srcFl, d, n);
}

int _clipDuration(Map<Object?, Object?> c) =>
    c['durationFl'] as int? ??
    _toLine(c, (c['srcOutFl'] as int? ?? 0) - (c['srcInFl'] as int? ?? 0));

int clipEndFl(Map<Object?, Object?> c) =>
    (c['startFl'] as int? ?? 0) + _clipDuration(c);

Iterable<Map<Object?, Object?>> _tracks(JsonMap doc) =>
    (doc['tracks'] as List? ?? const []).cast();
Iterable<Map<Object?, Object?>> _items(Map<Object?, Object?> track) =>
    (track['items'] as List? ?? const []).cast();

int timelineDurationFl(JsonMap doc) {
  var end = 0;
  for (final t in _tracks(doc)) {
    for (final c in _items(t)) {
      final e = clipEndFl(c);
      if (e > end) end = e;
    }
  }
  return end;
}

/// Muted parts in use, in timeline seconds.
List<Json> _mutes(Map<Object?, Object?> c) {
  final start = c['startFl'] as int? ?? 0, srcIn = c['srcInFl'] as int? ?? 0;
  double line(int src) => flicksToSeconds(
    (start + _toLine(c, src - srcIn)).clamp(start, clipEndFl(c)),
  );
  return [
    for (final r in (c['muteRegions'] as List? ?? const []).cast<Map>())
      if (line(r['srcEndFl'] as int) > line(r['srcStartFl'] as int))
        {
          'regionId': r['id'],
          'startSec': line(r['srcStartFl'] as int),
          'endSec': line(r['srcEndFl'] as int),
          if (r['purpose'] == 'music') ...{
            // One of music: it has no sound of its own (F-055).
            'purpose': 'music',
            'mode': r['mode'],
            if (r['mode'] == 'reduce') 'percent': r['percent'],
            'fadeSec': flicksToSeconds(r['fadeFl'] as int? ?? 0),
            'musicClipId': ?r['musicClipId'],
          } else
            for (final k in ['mode', 'sound', 'count', 'label', 'source'])
              k: ?r[k],
        },
  ];
}

Json compactClip(Map<Object?, Object?> c, Map<Object?, Object?> track) {
  final audio = (c['audio'] as Map?) ?? const {};
  final transform = (c['transform'] as Map?) ?? const {};
  final text = c['text'];
  final hasSource = c['type'] == 'video' || c['type'] == 'audio';
  return {
    'id': c['id'],
    'type': c['type'],
    'trackId': track['id'],
    'mediaId': ?c['mediaId'],
    'startSec': flicksToSeconds(c['startFl'] as int? ?? 0),
    'endSec': flicksToSeconds(clipEndFl(c)),
    'durationSec': flicksToSeconds(_clipDuration(c)),
    if (c['type'] == 'audio') 'role': c['role'] ?? 'other',
    if (c['loop'] == true) 'loop': true,
    if (hasSource) ...{
      'srcInSec': flicksToSeconds(c['srcInFl'] as int? ?? 0),
      'srcOutSec': flicksToSeconds(c['srcOutFl'] as int? ?? 0),
      'volume': audio['volume'] ?? 1,
      if (audio['muted'] == true) 'muted': true,
      if (audio['detached'] == true) 'audioDetached': true,
      if (_speed(c) case (final n, final d) when n != d) ...{
        'speed': (n / d * 1000).roundToDouble() / 1000,
        if ((c['speed']! as Map)['keepPitch'] == false) 'keepPitch': false,
      },
      for (final (k, name) in const [
        ('fadeInFl', 'fadeInSec'),
        ('fadeOutFl', 'fadeOutSec'),
      ])
        if (audio[k] case final int v when v > 0) name: flicksToSeconds(v),
      if (audio['volumeKeyframes'] case {'points': final List<Object?> points})
        'volumePoints': {
          'count': points.where((p) => (p! as Map)['inside'] != false).length,
          'manual': points
              .where(
                (p) =>
                    (p! as Map)['inside'] != false &&
                    (p as Map)['origin'] == 'user',
              )
              .length,
          'mode':
              ?((audio['volumeKeyframes']! as Map)['auto'] as Map?)?['mode'],
          if ((audio['volumeKeyframes']! as Map)['enabled'] == false)
            'enabled': false,
        },
      if (c['sceneKinds'] case final List<Object?> kinds when kinds.isNotEmpty)
        'sceneKinds': [
          for (final k in kinds) jsonFromEngine((k! as Map).cast()),
        ],
    },
    if (c['type'] == 'video' || c['type'] == 'image') ...{
      'fit': transform['fit'] ?? 'fit',
      for (final e in _identity.entries)
        if (transform[e.key] != null && transform[e.key] != e.value)
          e.key: transform[e.key],
      if (transform['crop'] != null) 'crop': transform['crop'],
      if (c['layout'] case final Map<Object?, Object?> layout)
        'regions': layout['regions'],
      'background': ?c['background'],
      if (c['opacity'] case final num v when v != 1) 'opacity': v,
      'frame': ?c['frame'],
    },
    if (c['motion'] case final Map<Object?, Object?> m when m.isNotEmpty)
      'motion': jsonFromEngine(m),
    if (text is Map) 'text': jsonFromEngine(text),
    'shownText': ?c['shownText'],
    if (_mutes(c) case final list when list.isNotEmpty) 'muteRegions': list,
    if (c['needsReview'] == true) 'needsReview': true,
  };
}

Json _media(MediaItem m) => {
  'id': m.id,
  'kind': m.kind.name,
  'name': m.name,
  'path': m.locator,
  if (m.kind != MediaKind.image) 'durationSec': flicksToSeconds(m.durationFl),
  'width': ?m.width,
  'height': ?m.height,
  if (m.fps != null) 'fps': (m.fps! * 1000).roundToDouble() / 1000,
  'hasAudio': m.hasAudio,
  if (m.offline) 'offline': true,
  'clips': m.useCount,
};

Json _subclip(Subclip s) => {
  'id': s.id,
  'code': s.code,
  if (s.part) 'part': true,
  'title': s.titleText,
  'startSec': flicksToSeconds(s.startFl),
  'endSec': flicksToSeconds(s.endFl),
  'durationSec': flicksToSeconds(s.durationFl),
  'titleClipId': ?s.titleClipId,
  'status': s.status.name,
  'file': ?s.lastFile,
  'error': ?s.error,
  if (s.tooShort) 'tooShort': true,
};

Json projectState(JsonMap doc, {required bool full}) => {
  if (full)
    'document': jsonFromEngine(doc, keepFl: true)
  else ...{
    'settings': doc['settings'],
    'creatorId': ?doc['creatorId'],
    'media': MediaItem.listFromProjectJson(doc).map(_media).toList(),
    'tracks': [
      for (final t in _tracks(doc))
        {
          'id': t['id'],
          'type': t['type'],
          if (t['muted'] == true) 'muted': true,
          if (t['hidden'] == true) 'hidden': true,
          'clips': [for (final c in _items(t)) compactClip(c, t)],
        },
    ],
    'subclips': Subclip.listFrom(doc).map(_subclip).toList(),
  },
};

/// Clips of [doc] matching the arguments of `timeline_query`.
Json queryClips(JsonMap doc, Json args) {
  final ids = (args['ids'] as List?)?.toSet();
  final types = (args['types'] as List?)?.toSet();
  final from = args['fromSec'] as num?;
  final to = args['toSec'] as num?;
  final fromFl = from == null ? null : secondsToFlicks(from);
  final toFl = to == null ? null : secondsToFlicks(to);
  final trackId = args['trackId'];
  final full = args['detail'] == 'full';
  final hits = [
    for (final t in _tracks(doc))
      if (trackId == null || t['id'] == trackId)
        for (final c in _items(t))
          if ((ids == null || ids.contains(c['id'])) &&
              (types == null || types.contains(c['type'])) &&
              (fromFl == null || clipEndFl(c) > fromFl) &&
              (toFl == null || (c['startFl'] as int? ?? 0) < toFl))
            (c, t),
  ];
  final start = args['cursor'] as int? ?? 0;
  final limit = args['limit'] as int? ?? 100;
  final page = hits.skip(start).take(limit);
  return {
    'total': hits.length,
    'clips': [
      for (final (c, t) in page)
        full
            ? {'trackId': t['id'], ...jsonFromEngine(c, keepFl: true)}
            : compactClip(c, t),
    ],
    if (start + limit < hits.length) 'nextCursor': start + limit,
  };
}

/// What an edit did, from the documents before and after it.
class DocumentDiff {
  DocumentDiff(JsonMap before, JsonMap after)
    : _durationFl = timelineDurationFl(before) {
    final old = _objects(before), now = _objects(after);
    for (final e in now.entries) {
      final o = old[e.key];
      if (o == null) {
        created.add(e.key);
      } else if (!_same(
        {...o}..remove('startFl'),
        {...e.value}..remove('startFl'),
      )) {
        updated.add(e.key);
      } else if (o['startFl'] != e.value['startFl']) {
        shifted.add(e.key);
      }
    }
    for (final e in old.entries) {
      if (now.containsKey(e.key)) continue;
      removed.add(e.key);
      if (e.value.containsKey('srcOutFl')) {
        removedClips++;
        removedFl += _clipDuration(e.value);
      }
    }
  }

  final List<String> created = [];
  final List<String> updated = [];

  /// Only the start time changed (moved, or closing up on the main track).
  final List<String> shifted = [];
  final List<String> removed = [];
  int removedClips = 0;
  int removedFl = 0;
  final int _durationFl;

  bool get isEmpty =>
      created.isEmpty && updated.isEmpty && shifted.isEmpty && removed.isEmpty;

  /// Removed clip time as a part of the timeline before the edit.
  double get removedShare => _durationFl == 0 ? 0 : removedFl / _durationFl;

  /// F-075 AC 35.
  bool get removesMuch => removedClips >= 10 || removedShare > 0.3;

  static Map<String, Map<Object?, Object?>> _objects(JsonMap doc) => {
    for (final m in (doc['media'] as List? ?? const []).cast<Map>())
      m['id'] as String: m,
    for (final t in _tracks(doc)) ...{
      t['id']! as String: {...t}..remove('items'),
      for (final c in _items(t)) c['id']! as String: {...c, r'$track': t['id']},
    },
    // Only what is stored: the codes and states in the view are computed.
    for (final s in (doc['subclips'] as List? ?? const []).cast<Map>())
      s['id'] as String: {
        'startFl': s['startFl'],
        'lengthFl': (s['endFl'] as int) - (s['startFl'] as int),
        'title': s['title'],
      },
  };

  static bool _same(Object? a, Object? b) {
    if (a is Map && b is Map) {
      return a.length == b.length &&
          a.entries.every(
            (e) => b.containsKey(e.key) && _same(e.value, b[e.key]),
          );
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_same(a[i], b[i])) return false;
      }
      return true;
    }
    return a == b;
  }
}
