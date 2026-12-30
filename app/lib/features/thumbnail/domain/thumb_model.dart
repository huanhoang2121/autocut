// Thumbnail set of a project (F-066): variants made of layers. Everything is
// an immutable JSON map with typed views on top, so undo keeps plain
// references and unknown fields of a newer app survive.
//
// Places are fractions of the canvas; sizes are px of a canvas whose short
// side is 720 ("units"), so a layout means the same on every canvas size.

import 'dart:math' as math;
import 'dart:ui';

import '../../../core/engine/engine_api.dart' show FontRef, JsonMap;

const thumbFormatVersion = 1;
const maxVariants = 12;
const maxLayers = 20;
const maxThumbText = 120;
const thumbSizes = [(1280, 720), (1080, 1920), (1080, 1080)];

double _num(Object? v, double or, [double lo = -1e6, double hi = 1e6]) =>
    v is num && v.isFinite ? v.toDouble().clamp(lo, hi) : or;

String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;

JsonMap _patched(JsonMap json, JsonMap patch) => {
  for (final e in json.entries)
    if (!patch.containsKey(e.key)) e.key: e.value,
  for (final e in patch.entries)
    if (e.value != null) e.key: e.value,
};

/// `#RRGGBB` or `#RRGGBBAA`; null when it is neither.
Color? parseThumbColor(Object? v) {
  if (v is! String) return null;
  final m = RegExp(r'^#?([0-9a-fA-F]{6})([0-9a-fA-F]{2})?$').firstMatch(v);
  if (m == null) return null;
  final alpha = int.parse(m[2] ?? 'FF', radix: 16);
  return Color(alpha << 24 | int.parse(m[1]!, radix: 16));
}

String thumbHex(Color c) {
  final v = c.toARGB32();
  final rgb = (v & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
  final a = v >>> 24;
  return '#$rgb${a == 255 ? '' : a.toRadixString(16).padLeft(2, '0')}'
      .toUpperCase();
}

/// One colour, or two blended along [angle] (degrees; 0 = left to right,
/// 90 = top to bottom).
class ThumbFill {
  const ThumbFill(this.color, [this.to, this.angle = 90]);

  static ThumbFill parse(Object? v, [Color or = const Color(0xFFFFFFFF)]) {
    if (v is Map) {
      final a = parseThumbColor(v['from']) ?? or;
      return ThumbFill(
        a,
        parseThumbColor(v['to']) ?? a,
        _num(v['angle'], 90, -360, 360),
      );
    }
    return ThumbFill(parseThumbColor(v) ?? or);
  }

  final Color color;
  final Color? to;
  final double angle;

  Object toJson() => to == null
      ? thumbHex(color)
      : {'from': thumbHex(color), 'to': thumbHex(to!), 'angle': angle};

  Paint paint(Rect r) {
    final p = Paint();
    if (to == null) return p..color = color;
    final rad = angle * math.pi / 180;
    final d = Offset(math.cos(rad), math.sin(rad));
    // Half length of the box along the direction: the ends touch corners.
    final h = (d.dx.abs() * r.width + d.dy.abs() * r.height) / 2;
    return p
      ..shader = Gradient.linear(r.center - d * h, r.center + d * h, [
        color,
        to!,
      ]);
  }

  @override
  bool operator ==(Object other) =>
      other is ThumbFill &&
      other.color == color &&
      other.to == to &&
      (to == null || other.angle == angle);

  @override
  int get hashCode => Object.hash(color, to);
}

enum ThumbLayerType { image, text, shape }

enum ThumbBoxMode { free, wrap, shrink }

class ThumbLayer {
  const ThumbLayer(this.json);

  final JsonMap json;

  ThumbLayer set(JsonMap patch) => ThumbLayer(_patched(json, patch));

  String get id => json['id'] as String? ?? '';
  ThumbLayerType get type => switch (json['type']) {
    'text' => ThumbLayerType.text,
    'shape' => ThumbLayerType.shape,
    _ => ThumbLayerType.image,
  };
  bool get isText => type == ThumbLayerType.text;
  bool get isImage => type == ThumbLayerType.image;
  bool get isShape => type == ThumbLayerType.shape;

  String? get name => _str(json['name']);

  /// Place of a template this layer fills: photo, cutout, title, label.
  String? get slot => _str(json['slot']);

  /// An empty slot nobody has to fill.
  bool get optional => json['optional'] == true;

  double get x => _num(json['x'], .5, -5, 5);
  double get y => _num(json['y'], .5, -5, 5);
  double get scale => _num(json['scale'], 1, .1, 5);
  double get rotation => _num(json['rot'], 0, -180, 180);
  bool get flipX => json['flipX'] == true;
  bool get flipY => json['flipY'] == true;
  double get opacity => _num(json['opacity'], 1, 0, 1);
  bool get hidden => json['hidden'] == true;
  bool get locked => json['locked'] == true;

  /// Box of pictures and shapes at 100 %, in units.
  double get w => _num(json['w'], 400, 1, 20000);
  double get h => _num(json['h'], 225, 1, 20000);

  // ---- picture
  String? get file => _str(json['file']);
  double get pixelW => _num(json['pw'], 0, 0);
  double get pixelH => _num(json['ph'], 0, 0);

  /// Has see-through parts (a cut-out person, a logo).
  bool get alpha => json['alpha'] == true;

  /// Part of the picture that is used, as fractions.
  Rect get crop {
    final c = json['crop'];
    if (c is! List || c.length != 4) return const Rect.fromLTRB(0, 0, 1, 1);
    final l = _num(c[0], 0, 0, .99), t = _num(c[1], 0, 0, .99);
    return Rect.fromLTRB(
      l,
      t,
      _num(c[2], 1, l + .01, 1),
      _num(c[3], 1, t + .01, 1),
    );
  }

  /// Soft left and right edges, as fractions of the width.
  double get featherL => _num(json['featherL'], 0, 0, 1);
  double get featherR => _num(json['featherR'], 0, 0, 1);

  ThumbSource? get source => ThumbSource.parse(json['source']);

  // ---- shape
  String get shape => _str(json['shape']) ?? 'rect';
  double get radius => _num(json['radius'], 0, 0, 1000);

  // ---- text
  String get text => json['text'] as String? ?? '';
  bool get upper => json['upper'] == true;
  FontRef get font => json['font'] is Map
      ? FontRef.fromJson(json['font']! as Map)
      : const FontRef(family: 'Francois One', weight: 400);
  double get size => _num(json['size'], 96, 6, 600);
  ThumbFill get fill => ThumbFill.parse(json['fill']);

  /// Colour of the last word or two while no word has its own (template B).
  ThumbFill? get tailFill =>
      json['tailFill'] == null ? null : ThumbFill.parse(json['tailFill']);

  String get align => switch (json['align']) {
    'left' => 'left',
    'right' => 'right',
    _ => 'center',
  };
  double get lineHeight => _num(json['lineHeight'], 1.15, .6, 3);
  double get letterSpacing => _num(json['spacing'], 0, -20, 100);

  /// −1..1; positive hangs down in the middle.
  double get curve => _num(json['curve'], 0, -1, 1);
  bool get sameWidth => json['sameWidth'] == true;

  /// Text box, in units; only used when [boxMode] is not free.
  double get boxW => _num(json['boxW'], 600, 40, 5000);
  ThumbBoxMode get boxMode => switch (json['boxMode']) {
    'wrap' => ThumbBoxMode.wrap,
    'shrink' => ThumbBoxMode.shrink,
    _ => ThumbBoxMode.free,
  };

  ({double width, Color color})? get outline {
    final o = json['outline'];
    if (o is! Map) return null;
    final w = _num(o['width'], 0, 0, 30);
    if (w <= 0) return null;
    return (
      width: w,
      color: parseThumbColor(o['color']) ?? const Color(0xFF000000),
    );
  }

  /// Soft shadow, or a solid copy behind the text ([block]).
  ({Offset offset, double blur, Color color})? get shadow => _shadow('shadow');
  ({Offset offset, double blur, Color color})? get block => _shadow('block');

  ({Offset offset, double blur, Color color})? _shadow(String key) {
    final o = json[key];
    if (o is! Map) return null;
    return (
      offset: Offset(_num(o['dx'], 0, -100, 100), _num(o['dy'], 0, -100, 100)),
      blur: _num(o['blur'], 0, 0, 100),
      color: parseThumbColor(o['color']) ?? const Color(0xFF000000),
    );
  }

  /// Colour behind the text.
  ({Color color, double radius, double pad})? get plate {
    final o = json['plate'];
    if (o is! Map) return null;
    return (
      color: parseThumbColor(o['color']) ?? const Color(0xFF000000),
      radius: _num(o['radius'], 0, 0, 200),
      pad: _num(o['pad'], 0, 0, 200),
    );
  }

  /// The text as it is drawn.
  String get shownText => upper ? text.toUpperCase() : text;

  /// Words with a colour of their own, by index.
  Map<int, ThumbFill> get wordFills {
    final own = json['wordFills'];
    if (own is Map) {
      return {
        for (final e in own.entries)
          ?int.tryParse('${e.key}'): ThumbFill.parse(e.value),
      };
    }
    final tail = tailFill;
    if (tail == null) return const {};
    final n = wordsOf(text).length;
    if (n < 2) return const {};
    return {for (var i = n - (n >= 4 ? 2 : 1); i < n; i++) i: tail};
  }

  /// Something the person still has to give.
  bool get isEmptySlot =>
      slot != null &&
      !hidden &&
      (isImage && file == null || isText && text.trim().isEmpty);
}

class ThumbSource {
  const ThumbSource(this.kind, {this.locator = '', this.timeFl = 0});

  static ThumbSource? parse(Object? v) => v is! Map
      ? null
      : ThumbSource(
          _str(v['kind']) ?? 'file',
          locator: v['locator'] as String? ?? '',
          timeFl: (v['timeFl'] as num?)?.toInt() ?? 0,
        );

  /// `raw` (source file at its own size), `built` (as the preview shows it),
  /// `file` (a picture of this machine).
  final String kind;
  final String locator;
  final int timeFl;

  bool get isFrame => kind == 'raw' || kind == 'built';

  JsonMap toJson() => {'kind': kind, 'locator': locator, 'timeFl': timeFl};
}

class ThumbVariant {
  ThumbVariant(this.json);

  final JsonMap json;

  ThumbVariant set(JsonMap patch) => ThumbVariant(_patched(json, patch));

  String get id => json['id'] as String? ?? '';
  String get name => json['name'] as String? ?? '';
  String? get template => _str(json['template']);
  String? get subclipId => _str(json['subclipId']);

  late final Size size = () {
    final s = json['size'];
    if (s is List && s.length == 2) {
      return Size(_num(s[0], 1280, 16, 8192), _num(s[1], 720, 16, 8192));
    }
    return const Size(1280, 720);
  }();

  /// Pixels per unit.
  double get unit => size.shortestSide / 720;

  late final List<ThumbLayer> layers = List.unmodifiable([
    for (final l in (json['layers'] as List? ?? const []))
      if (l is Map) ThumbLayer(l.cast<String, Object?>()),
  ]);

  ThumbLayer? layer(String? id) {
    for (final l in layers) {
      if (l.id == id) return l;
    }
    return null;
  }

  ThumbVariant withLayers(List<ThumbLayer> list) => set({
    'layers': [for (final l in list) l.json],
  });

  ThumbVariant replace(ThumbLayer layer) =>
      withLayers([for (final l in layers) l.id == layer.id ? layer : l]);

  JsonMap get background =>
      (json['background'] as Map?)?.cast<String, Object?>() ??
      const {'kind': 'color', 'fill': '#101218'};

  int get emptySlots =>
      layers.where((l) => l.isEmptySlot && !l.optional).length;

  Set<String> get files => {
    ?_str(background['file']),
    for (final l in layers) ?l.file,
  };

  /// Pictures shown at more than two canvas px per picture px.
  bool upscaled(ThumbLayer l) {
    if (!l.isImage || l.file == null || l.pixelW <= 0) return false;
    return l.w * unit * l.scale > 2 * l.pixelW * l.crop.width + .5;
  }

  /// Same layout on another canvas: places stay at their fraction, shapes
  /// follow the sides, pictures that covered the canvas still do.
  ThumbVariant resized(int w, int h) {
    final to = Size(w.toDouble(), h.toDouble());
    final u2 = to.shortestSide / 720;
    final sx = to.width / size.width, sy = to.height / size.height;
    return set({
      'size': [w, h],
      'layers': [
        for (final l in layers)
          if (l.isShape)
            l.set({'w': l.w * unit * sx / u2, 'h': l.h * unit * sy / u2}).json
          else if (l.isImage && _covers(l))
            () {
              final need = math.max(
                to.width / (l.w * u2 * l.scale),
                to.height / (l.h * u2 * l.scale),
              );
              return l.set({'w': l.w * need, 'h': l.h * need}).json;
            }()
          else
            l.json,
      ],
    });
  }

  bool _covers(ThumbLayer l) =>
      l.rotation == 0 &&
      l.w * unit * l.scale >= size.width - 1 &&
      l.h * unit * l.scale >= size.height - 1;
}

class ThumbDoc {
  ThumbDoc(this.variants, {this.chosenId, this.extra = const {}});

  factory ThumbDoc.fromJson(JsonMap j) => ThumbDoc(
    [
      for (final v in (j['variants'] as List? ?? const []))
        if (v is Map) ThumbVariant(v.cast<String, Object?>()),
    ],
    chosenId: _str(j['chosenId']),
    extra: {
      for (final e in j.entries)
        if (!const {'formatVersion', 'variants', 'chosenId'}.contains(e.key))
          e.key: e.value,
    },
  );

  final List<ThumbVariant> variants;

  /// The one marked with a star.
  final String? chosenId;
  final JsonMap extra;

  JsonMap toJson() => {
    ...extra,
    'formatVersion': thumbFormatVersion,
    'chosenId': ?chosenId,
    'variants': [for (final v in variants) v.json],
  };

  ThumbDoc copyWith({
    List<ThumbVariant>? variants,
    String? Function()? chosenId,
  }) => ThumbDoc(
    variants ?? this.variants,
    chosenId: chosenId == null ? this.chosenId : chosenId(),
    extra: extra,
  );

  ThumbVariant? variant(String? id) {
    for (final v in variants) {
      if (v.id == id) return v;
    }
    return null;
  }

  Set<String> get files => {for (final v in variants) ...v.files};
}

// -------------------------------------------------------------------- words

final _space = RegExp(r'\s+');

List<String> wordsOf(String text) => [
  for (final w in text.split(_space))
    if (w.isNotEmpty) w,
];

/// Colours follow their words when the text changes: what is the same at the
/// front and at the end keeps its colour, and so does a word that was only
/// rewritten.
JsonMap movedWordFills(String from, String to, JsonMap fills) {
  final a = wordsOf(from), b = wordsOf(to);
  final most = math.min(a.length, b.length);
  var head = 0;
  while (head < most && a[head] == b[head]) {
    head++;
  }
  var tail = 0;
  while (tail < most - head &&
      a[a.length - 1 - tail] == b[b.length - 1 - tail]) {
    tail++;
  }
  final out = <String, Object?>{};
  for (final e in fills.entries) {
    final i = int.tryParse(e.key);
    if (i == null || i >= a.length) continue;
    final j = i >= a.length - tail ? i + b.length - a.length : i;
    if (j >= 0 &&
        j < b.length &&
        (i >= a.length - tail || j < b.length - tail)) {
      out['$j'] = e.value;
    }
  }
  return out;
}

/// Two lines of about the same length, for a title that has none.
String balancedLines(String text) {
  final w = wordsOf(text);
  if (text.trim().contains('\n') || w.length < 3) return text.trim();
  var best = 1, gap = 1 << 30;
  for (var i = 1; i < w.length; i++) {
    final d = (w.take(i).join(' ').length - w.skip(i).join(' ').length).abs();
    if (d < gap) {
      gap = d;
      best = i;
    }
  }
  return '${w.take(best).join(' ')}\n${w.skip(best).join(' ')}';
}

// -------------------------------------------------------------------- names

var _seq = 0;
String newThumbId(String prefix) =>
    '$prefix${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
    '${(_seq++).toRadixString(36)}';
