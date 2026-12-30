// Layouts to begin with (F-066 7): the three the team uses, measured on its
// own thumbnails, and one empty page per canvas size. Also: how pictures and
// words already there move into another layout.

import 'dart:math' as math;

import '../../../core/engine/engine_api.dart' show JsonMap;
import 'thumb_model.dart';

class ThumbTemplate {
  const ThumbTemplate({
    required this.id,
    required this.name,
    required this.creator,
    required this.variant,
    this.builtIn = false,
  });

  factory ThumbTemplate.fromJson(JsonMap j) => ThumbTemplate(
    id: j['id']! as String,
    name: j['name']! as String,
    creator: j['creator'] as String? ?? '',
    variant: (j['variant']! as Map).cast(),
  );

  final String id;
  final String name;
  final String creator;
  final JsonMap variant;
  final bool builtIn;

  JsonMap toJson() => {
    'formatVersion': thumbFormatVersion,
    'id': id,
    'name': name,
    'creator': creator,
    'variant': variant,
  };
}

const _title = {'family': 'Francois One', 'weight': 400, 'source': 'bundled'};
const _roboto = {'family': 'Roboto', 'weight': 700, 'source': 'bundled'};
const _softShadow = {'dx': 4, 'dy': 6, 'blur': 10, 'color': '#000000B0'};

const templateNight = 'talk_night_v1';
const templateLive = 'daily_live_v1';
const templateOutdoor = 'outdoor_v1';
const _teamCreator = 'PewPew';

const builtInTemplates = <ThumbTemplate>[
  ThumbTemplate(
    id: templateNight,
    name: 'Tâm sự đêm khuya',
    creator: _teamCreator,
    builtIn: true,
    variant: {
      'size': [1280, 720],
      'exportAs': 'png',
      'background': {'kind': 'color', 'fill': '#0D0F14'},
      'layers': [
        {
          'type': 'image', 'slot': 'cutout', 'x': .74, 'y': .5, //
          'w': 666, 'h': 720, 'featherL': .35,
        },
        {
          'type': 'shape', 'shape': 'rect', 'tpl': true, 'x': .29, 'y': .5, //
          'w': 742, 'h': 722,
          'fill': {'from': '#000000F0', 'to': '#00000000', 'angle': 0},
        },
        {
          'type': 'text', 'slot': 'title', 'text': '', 'upper': true, //
          'font': _title, 'size': 133.3, 'fill': '#FFFFFF',
          'align': 'left', 'x': 78 / 1280, 'y': 361.5 / 720,
          'lineHeight': 1.1475,
          'spacing': -2.5, 'shadow': _softShadow,
        },
        {
          'type': 'text', 'slot': 'label', 'text': 'Tâm sự đêm khuya', //
          'upper': true, 'font': _roboto, 'size': 29.5, 'fill': '#FFFFFF',
          'align': 'left', 'x': 73 / 1280, 'y': 629.5 / 720,
        },
      ],
    },
  ),
  ThumbTemplate(
    id: templateLive,
    name: 'Live hằng ngày',
    creator: _teamCreator,
    builtIn: true,
    variant: {
      'size': [1280, 720],
      'exportAs': 'png',
      'background': {'kind': 'color', 'fill': '#23262E'},
      'layers': [
        {
          'type': 'image', 'slot': 'photo', 'x': .5, 'y': .5, //
          'w': 1280, 'h': 720,
        },
        {
          'type': 'image', 'slot': 'cutout', 'optional': true, //
          'x': .55, 'y': .5, 'w': 860, 'h': 720,
        },
        {
          'type': 'text', 'slot': 'title', 'text': '', 'upper': true, //
          'oneLine': true, 'font': _title, 'size': 122, 'fill': '#0A0A0A',
          'tailFill': {'from': '#F93209', 'to': '#F5AA24', 'angle': 90},
          'align': 'center', 'x': .5, 'y': 542 / 720, 'curve': .11,
          'boxW': 1070, 'boxMode': 'shrink',
          'outline': {'width': 9, 'color': '#FFFFFF'},
          'block': {'dx': 0, 'dy': 13, 'color': '#0A0A0A'},
        },
      ],
    },
  ),
  ThumbTemplate(
    id: templateOutdoor,
    name: 'Đi cùng Pew',
    creator: _teamCreator,
    builtIn: true,
    variant: {
      'size': [1280, 720],
      'exportAs': 'jpg',
      'background': {'kind': 'color', 'fill': '#1B1E24'},
      'layers': [
        {
          'type': 'image', 'slot': 'photo', 'x': .5, 'y': .5, //
          'w': 1280, 'h': 720,
        },
        {
          'type': 'shape', 'shape': 'rect', 'tpl': true, 'x': .25, 'y': .5, //
          'w': 642, 'h': 722,
          'fill': {'from': '#000000B8', 'to': '#00000000', 'angle': 0},
        },
        {
          'type': 'shape', 'shape': 'rect', 'tpl': true, 'x': .875, 'y': .5, //
          'w': 322, 'h': 722,
          'fill': {'from': '#00000000', 'to': '#000000A0', 'angle': 0},
        },
        {
          'type': 'text', 'slot': 'title', 'text': '', 'upper': true, //
          'font': _title, 'size': 133.3, 'fill': '#FFFFFF',
          'align': 'left', 'x': 68 / 1280, 'y': 352 / 720,
          'lineHeight': 1.2, 'sameWidth': true, 'boxW': 610,
          'boxMode': 'shrink', 'shadow': _softShadow,
        },
        {
          'type': 'text', 'slot': 'label', 'text': 'Đi cùng Pew', //
          'upper': true, 'font': _title, 'size': 52, 'fill': '#FFFFFF',
          'align': 'left', 'x': 73 / 1280, 'y': 615.5 / 720,
          'shadow': _softShadow,
        },
      ],
    },
  ),
  ThumbTemplate(
    id: 'blank_16_9',
    name: '16:9',
    creator: '',
    builtIn: true,
    variant: {
      'size': [1280, 720],
    },
  ),
  ThumbTemplate(
    id: 'blank_9_16',
    name: '9:16',
    creator: '',
    builtIn: true,
    variant: {
      'size': [1080, 1920],
    },
  ),
  ThumbTemplate(
    id: 'blank_1_1',
    name: '1:1',
    creator: '',
    builtIn: true,
    variant: {
      'size': [1080, 1080],
    },
  ),
];

/// Puts picture [file] into image layer [slot]: fills its box without
/// stretching. A cut-out person is never cut at the sides: it takes the
/// height of the box.
ThumbLayer fillImage(ThumbLayer slot, JsonMap picture) {
  final pw = (picture['pw']! as num).toDouble();
  final ph = (picture['ph']! as num).toDouble();
  final alpha = picture['alpha'] == true;
  final out = slot.set({
    'file': picture['file'],
    'pw': pw,
    'ph': ph,
    'alpha': alpha ? true : null,
    'source': picture['source'],
    'crop': null,
  });
  if (alpha) {
    return out.set({'w': slot.h * pw / ph, 'featherL': null, 'featherR': null});
  }
  final want = slot.w / slot.h, has = pw / ph;
  if ((want - has).abs() < .002) return out;
  if (has > want) {
    final keep = want / has;
    return out.set({
      'crop': [(1 - keep) / 2, 0.0, (1 + keep) / 2, 1.0],
    });
  }
  final keep = has / want;
  return out.set({
    'crop': [0.0, (1 - keep) / 2, 1.0, (1 + keep) / 2],
  });
}

/// What [fillImage] needs, taken from a layer that has a picture.
JsonMap pictureOf(ThumbLayer l) => {
  'file': l.file,
  'pw': l.pixelW,
  'ph': l.pixelH,
  'alpha': l.alpha,
  'source': l.json['source'],
};

/// Replaces the picture of [l] and keeps place, size and crop (F-066 2). A
/// picture of another shape keeps the width.
ThumbLayer swapImage(ThumbLayer l, JsonMap picture) {
  if (l.file == null) return fillImage(l, picture);
  final pw = (picture['pw']! as num).toDouble();
  final ph = (picture['ph']! as num).toDouble();
  final crop = l.crop;
  return l.set({
    'file': picture['file'],
    'pw': pw,
    'ph': ph,
    'alpha': picture['alpha'] == true ? true : null,
    'source': picture['source'],
    'h': l.w * (ph * crop.height) / (pw * crop.width),
  });
}

/// A new picture layer: a frame covers the canvas, anything else fits in.
ThumbLayer newImageLayer(
  ThumbVariant v,
  JsonMap picture, {
  required bool cover,
}) {
  final pw = (picture['pw']! as num).toDouble();
  final ph = (picture['ph']! as num).toDouble();
  final cw = v.size.width / v.unit, ch = v.size.height / v.unit;
  final k = cover
      ? math.max(cw / pw, ch / ph)
      : math.min(math.min(cw / pw, ch / ph) * .9, 1 / v.unit);
  return ThumbLayer({
    'id': newThumbId('l_'),
    'type': 'image',
    'x': .5,
    'y': .5,
    'w': pw * k,
    'h': ph * k,
    'file': picture['file'],
    'pw': pw,
    'ph': ph,
    if (picture['alpha'] == true) 'alpha': true,
    'source': ?picture['source'],
  });
}

ThumbVariant variantFrom(ThumbTemplate t, {required String name}) =>
    ThumbVariant({
      ...t.variant,
      'id': newThumbId('v_'),
      'name': name,
      'template': t.id,
      'layers': [
        for (final l in (t.variant['layers'] as List? ?? const []))
          {...(l as Map).cast<String, Object?>(), 'id': newThumbId('l_')},
      ],
    });

ThumbLayer fillTitle(ThumbLayer slot, String text) {
  final one = slot.json['oneLine'] == true;
  return slot.set({
    'text': one ? wordsOf(text).join(' ') : balancedLines(text),
    'wordFills': null,
  });
}

/// [v] in layout [t]: its pictures and title go to the places of [t], what
/// the person added besides stays on top, the rest of the old layout goes.
ThumbVariant applyTemplate(ThumbVariant v, ThumbTemplate t) {
  final next = variantFrom(t, name: v.name);
  final pictures = [
    for (final l in v.layers)
      if (l.isImage &&
          l.file != null &&
          (l.slot != null ||
              l.source?.isFrame == true ||
              // A person cut out elsewhere; a small one is a logo.
              l.alpha && l.h * l.scale * v.unit > v.size.height * .5))
        l,
  ];
  final titles = [
    for (final l in v.layers)
      if (l.isText && l.slot == 'title' && l.text.trim().isNotEmpty) l,
  ];
  if (titles.isEmpty) {
    titles.addAll(
      v.layers
          .where((l) => l.isText && l.slot == null && l.text.trim().isNotEmpty)
          .take(1),
    );
  }
  final used = <String>{};
  final filled = <int, ThumbLayer>{};
  final slots = next.layers.indexed.toList();

  void place(bool Function(ThumbLayer slot, ThumbLayer picture) fits) {
    for (final (i, s) in slots) {
      if (!s.isImage || s.slot == null || filled.containsKey(i)) continue;
      for (final p in pictures) {
        if (used.contains(p.id) || !fits(s, p)) continue;
        used.add(p.id);
        filled[i] = fillImage(
          s,
          pictureOf(p),
        ).set({if (p.flipX) 'flipX': true});
        break;
      }
    }
  }

  // Cut-outs to their own place first, then whole pictures to theirs; the
  // cut-out place takes a whole one only where nothing else would show.
  place((s, p) => s.slot == 'cutout' && p.alpha);
  place((s, p) => s.slot == 'photo' && !p.alpha);
  place((s, p) => !s.optional && (p.alpha == (s.slot == 'cutout') || !p.alpha));

  for (final (i, s) in slots) {
    if (s.slot == 'title' && titles.isNotEmpty) {
      final from = titles.removeAt(0);
      used.add(from.id);
      filled[i] = fillTitle(s, from.text);
    }
  }
  final keep = [
    for (final l in v.layers)
      if (!used.contains(l.id) &&
          l.json['tpl'] != true &&
          (l.slot == null || l.isImage && l.file != null))
        // A picture without a place is kept, but out of the way.
        l.slot == null ? l : l.set({'slot': null, 'hidden': true}),
  ];
  final layers = [for (final (i, s) in slots) filled[i] ?? s, ...keep];
  return next.withLayers(layers.take(maxLayers).toList()).set({
    'id': v.id,
    'subclipId': v.subclipId,
    // Only a page of its own replaces the background.
    if (t.variant['background'] == null) 'background': v.json['background'],
  });
}

/// [v] as a layout for later: frames and words become places to fill, words
/// of [keepText] and pictures of this machine (logos) stay.
JsonMap templateVariant(ThumbVariant v, {Set<String> keepText = const {}}) {
  final json = v.set({
    'id': null,
    'name': null,
    'template': null,
    'subclipId': null,
  }).json;
  return {
    ...json,
    'layers': [
      for (final l in v.layers)
        () {
          if (l.isImage && (l.slot != null || l.source?.isFrame == true)) {
            return l.set({
              'id': null, 'slot': l.slot ?? 'photo', //
              'file': null, 'pw': null, 'ph': null, 'alpha': null,
              'crop': null, 'source': null,
            }).json;
          }
          if (l.isText && !keepText.contains(l.id)) {
            return l.set({
              'id': null, 'slot': l.slot ?? 'title', //
              'text': '', 'wordFills': null,
            }).json;
          }
          return l.set({
            'id': null,
            'source': null,
            if (l.isShape) 'tpl': true,
          }).json;
        }(),
    ],
  };
}
