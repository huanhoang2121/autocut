// `layout.set` of the fake engine (F-064).

import 'engine_api.dart';

/// Position and crop belong to the regions of a clip with a layout.
void fakeRequireWhole(Map<Object?, Object?> clip) {
  if (clip['layout'] != null) {
    throw const EngineException(AcError.invalidState, 'clip_has_layout');
  }
}

void fakeLayoutSet(
  JsonMap doc,
  JsonMap a,
  JsonMap result, {
  required String Function(String prefix) newId,
}) {
  Never fail(AcError e, String m) => throw EngineException(e, m);
  final regions = (a['regions']! as List).cast<Map>();
  if (regions.length > 5) fail(AcError.invalidArgument, 'too_many_regions');
  final list = [
    for (final (i, r) in regions.indexed)
      <String, Object?>{
        'fit': 'free',
        'radius': 0,
        'border': 0,
        'borderColor': '#FFFFFF',
        'flipH': false,
        'hidden': false,
        ...r.cast<String, Object?>(),
        'id': r['id'] ?? newId('r'),
        'name': r['name'] ?? 'Vùng ${i + 1}',
      },
  ];
  for (final r in list) {
    final s = (r['src']! as Map).cast<String, num>();
    final b = (r['box']! as Map).cast<String, num>();
    final radius = r['radius']! as num, border = r['border']! as num;
    if (b['w']! <= 0 ||
        b['h']! <= 0 ||
        radius < 0 ||
        radius > 200 ||
        border < 0 ||
        border > 20) {
      fail(AcError.invalidArgument, 'layer_out_of_range');
    }
    if (s['w']! < 0.05 - 1e-6 || s['h']! < 0.05 - 1e-6) {
      fail(AcError.invalidArgument, 'region_too_small');
    }
    if (s['x']! < -1e-6 ||
        s['y']! < -1e-6 ||
        s['x']! + s['w']! > 1 + 1e-6 ||
        s['y']! + s['h']! > 1 + 1e-6) {
      fail(AcError.invalidArgument, 'region_out_of_range');
    }
  }
  final clips = {
    for (final t in (doc['tracks']! as List).cast<Map>())
      for (final c in (t['items'] as List).cast<JsonMap>()) c['id']: c,
  };
  var done = 0, skipped = 0;
  for (final id in a['clipIds'] as List? ?? [a['clipId']]) {
    final c = clips[id] ?? fail(AcError.notFound, 'clip_not_found: $id');
    if (c['type'] != 'video' && c['type'] != 'image') {
      skipped++;
      continue;
    }
    if (list.isEmpty) {
      c.remove('layout');
    } else {
      c['layout'] = {'regions': list};
      (c['transform']! as Map)
        ..['x'] = 0.0
        ..['y'] = 0.0
        ..['scale'] = 1.0
        ..['rotationDeg'] = 0
        ..['flipH'] = false
        ..['flipV'] = false
        ..['crop'] = null;
    }
    done++;
  }
  if (done == 0) fail(AcError.invalidArgument, 'not_visual');
  result['count'] = done;
  result['skipped'] = skipped;
}
