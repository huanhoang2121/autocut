// The one place that draws a thumbnail: editor canvas, small pictures,
// comparison and export all come from [paintThumb], so what is exported is
// what was on screen (F-066 10).

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/typography.dart';
import '../../../core/engine/engine_api.dart' show FontRef;
import '../domain/thumb_model.dart';

/// How to draw a font: the name Flutter knows it by and the height of its
/// capital letters.
class ThumbFont {
  const ThumbFont(this.alias, {this.variations, this.capHeight = .72});

  static const fallback = ThumbFont(AcFonts.ui, capHeight: .74);

  final String alias;
  final List<ui.FontVariation>? variations;
  final double capHeight;
}

/// Height of capital letters over the em of a font file (OS/2 table).
double? capHeightOf(Uint8List font) {
  final d = ByteData.sublistView(font);
  try {
    var base = 0;
    if (d.getUint32(0) == 0x74746366) base = d.getUint32(12); // 'ttcf'
    int? os2, head;
    for (var i = 0; i < d.getUint16(base + 4); i++) {
      final at = base + 12 + i * 16;
      if (d.getUint32(at) == 0x4F532F32) os2 = d.getUint32(at + 8);
      if (d.getUint32(at) == 0x68656164) head = d.getUint32(at + 8);
    }
    if (os2 == null || head == null || d.getUint16(os2) < 2) return null;
    final v = d.getInt16(os2 + 88) / d.getUint16(head + 18);
    return v > .3 && v < 1.2 ? v : null;
  } on RangeError {
    return null;
  }
}

/// Pictures and fonts the painter needs, already loaded.
abstract interface class ThumbAssets {
  ui.Image? image(String file);
  ThumbFont font(FontRef font);
}

// --------------------------------------------------------------------- text

class _Word {
  const _Word(this.text, this.fill);
  final String text;
  final ThumbFill fill;
}

class _Line {
  _Line(this.words, this.size, this.width);
  final List<_Word> words;
  final double size, width;
  double left = 0, baseline = 0;
}

/// Lines of a text layer, in canvas px. The origin is the centre of the box
/// between the top of the first capitals and the last baseline.
class ThumbTextLayout {
  ThumbTextLayout._(this.layer, this.unit, this.font, this._lines, this.box);

  factory ThumbTextLayout(ThumbLayer l, ThumbFont font, double unit) {
    final size = l.size * unit * l.scale;
    final fills = l.wordFills;
    var index = 0;
    final rows = <List<_Word>>[
      for (final row in l.shownText.split('\n'))
        [for (final w in wordsOf(row)) _Word(w, fills[index++] ?? l.fill)],
    ];
    while (rows.length > 1 && rows.last.isEmpty) {
      rows.removeLast();
    }
    double widthOf(List<_Word> words, double size) => words.isEmpty
        ? 0
        : _measure(l, font, unit, words.map((w) => w.text).join(' '), size);

    final box = l.boxW * unit * l.scale;
    var lines = <_Line>[];
    for (final row in rows) {
      if (l.boxMode != ThumbBoxMode.wrap) {
        lines.add(_Line(row, size, widthOf(row, size)));
        continue;
      }
      var now = <_Word>[];
      for (final w in row) {
        if (now.isNotEmpty && widthOf([...now, w], size) > box) {
          lines.add(_Line(now, size, widthOf(now, size)));
          now = [];
        }
        now.add(w);
      }
      lines.add(_Line(now, size, widthOf(now, size)));
    }
    var widest = lines.fold(0.0, (m, e) => math.max(m, e.width));
    if (l.sameWidth && widest > 0) {
      // Every line as wide as the longest one; a very short word would get
      // letters over the whole page, so there is an end to it.
      lines = [
        for (final e in lines)
          if (e.width <= 0)
            e
          else
            () {
              final s = e.size * math.min(widest / e.width, 4);
              return _Line(e.words, s, widthOf(e.words, s));
            }(),
      ];
    }
    if (l.boxMode == ThumbBoxMode.shrink && widest > box) {
      final k = box / widest;
      lines = [
        for (final e in lines)
          _Line(e.words, e.size * k, widthOf(e.words, e.size * k)),
      ];
    }
    widest = lines.fold(0.0, (m, e) => math.max(m, e.width));

    var y = 0.0;
    for (final (i, e) in lines.indexed) {
      if (i > 0) y += e.size * l.lineHeight;
      e.baseline = y;
      e.left = switch (l.align) {
        'left' => -widest / 2,
        'right' => widest / 2 - e.width,
        _ => -e.width / 2,
      };
    }
    final cap = lines.first.size * font.capHeight;
    final mid = (y - cap) / 2;
    for (final e in lines) {
      e.baseline -= mid;
    }
    return ThumbTextLayout._(
      l,
      unit,
      font,
      lines,
      Rect.fromCenter(center: Offset.zero, width: widest, height: y + cap),
    );
  }

  final ThumbLayer layer;
  final double unit;
  final ThumbFont font;
  final List<_Line> _lines;
  final Rect box;

  bool get isEmpty => _lines.every((l) => l.words.isEmpty);

  /// Size of the letters of each line, for tests and the panel.
  List<double> get sizes => [for (final l in _lines) l.size];
  List<double> get widths => [for (final l in _lines) l.width];
  List<double> get baselines => [for (final l in _lines) l.baseline];

  double get _k => unit * layer.scale;

  /// The box with accents, outline, sag and shadows.
  Rect get ink {
    final o = (layer.outline?.width ?? 0) * _k;
    var r = Rect.fromLTRB(
      box.left - o,
      box.top - _lines.first.size * .45 - o,
      box.right + o,
      box.bottom + _lines.last.size * .35 + o,
    );
    final sag = _sag;
    r = Rect.fromLTRB(
      r.left,
      r.top + math.min(0, sag),
      r.right,
      r.bottom + math.max(0, sag),
    );
    final plate = layer.plate;
    if (plate != null) r = r.expandToInclude(_plateRect(plate.pad));
    for (final s in [layer.shadow, layer.block]) {
      if (s == null) continue;
      r = r.expandToInclude(r.shift(s.offset * _k).inflate(s.blur * _k));
    }
    return r;
  }

  double get _sag => layer.curve * box.width * .25;

  Rect _plateRect(double pad) => Rect.fromLTRB(
    box.left - pad * _k,
    box.top - _lines.first.size * .3 - pad * _k,
    box.right + pad * _k,
    box.bottom + _lines.last.size * .18 + pad * _k,
  );

  static TextStyle _style(
    ThumbLayer l,
    ThumbFont font,
    double unit,
    double size, [
    Paint? paint,
  ]) => TextStyle(
    fontFamily: font.alias,
    fontFamilyFallback: const [AcFonts.ui, ...AcFonts.fallback],
    fontVariations: font.variations,
    fontSize: size,
    height: 1,
    letterSpacing:
        l.letterSpacing * unit * l.scale * size / (l.size * unit * l.scale),
    foreground: paint,
  );

  static double _measure(
    ThumbLayer l,
    ThumbFont font,
    double unit,
    String text,
    double size,
  ) {
    final style = _style(l, font, unit, size);
    final p = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final w = p.width - (style.letterSpacing ?? 0);
    p.dispose();
    return math.max(0, w);
  }

  void paint(Canvas c) {
    if (isEmpty) return;
    final plate = layer.plate;
    if (plate != null) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          _plateRect(plate.pad),
          Radius.circular(plate.radius * _k),
        ),
        Paint()..color = plate.color,
      );
    }
    final outline = layer.outline;
    Paint stroke(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = outline!.width * 2 * _k
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    final soft = layer.shadow;
    if (soft != null) {
      final blur = soft.blur * _k;
      final filter = blur > 0
          ? MaskFilter.blur(BlurStyle.normal, blur * .5)
          : null;
      c.save();
      c.translate(soft.offset.dx * _k, soft.offset.dy * _k);
      if (outline != null) {
        _pass(c, (_, _) => stroke(soft.color)..maskFilter = filter);
      }
      _pass(
        c,
        (_, _) => Paint()
          ..color = soft.color
          ..maskFilter = filter,
      );
      c.restore();
    }
    final block = layer.block;
    if (block != null) {
      final to = block.offset * _k;
      final steps = math.max(1, (to.distance / 2).ceil());
      // Copies close enough together to read as one solid side.
      final runs = _runs(
        outline == null
            ? null
            : (_, _) => stroke(block.color)..color = block.color,
      );
      final body = _runs((_, _) => Paint()..color = block.color);
      for (var i = steps; i >= 1; i--) {
        c.save();
        c.translate(to.dx * i / steps, to.dy * i / steps);
        for (final r in runs) {
          r.paint(c);
        }
        for (final r in body) {
          r.paint(c);
        }
        c.restore();
      }
      _dispose(runs);
      _dispose(body);
    }
    if (outline != null) _pass(c, (_, _) => stroke(outline.color));
    _pass(c, (w, box) => w.fill.paint(box));
  }

  void _pass(Canvas c, Paint Function(_Word, Rect) paint) {
    final runs = _runs(paint);
    for (final r in runs) {
      r.paint(c);
    }
    _dispose(runs);
  }

  static void _dispose(List<_Run> runs) {
    for (final r in runs) {
      r.painter.dispose();
    }
  }

  List<_Run> _runs(Paint Function(_Word, Rect)? paint) {
    if (paint == null) return const [];
    final out = <_Run>[];
    for (final l in _lines) {
      if (l.words.isEmpty) continue;
      final cap = l.size * font.capHeight;
      if (_sag == 0) {
        out.add(_straight(l, cap, paint));
      } else {
        out.addAll(_curved(l, cap, paint));
      }
    }
    return out;
  }

  _Run _straight(_Line l, double cap, Paint Function(_Word, Rect) paint) {
    TextSpan spans(List<Paint>? paints) => TextSpan(
      children: [
        for (final (i, w) in l.words.indexed)
          TextSpan(
            text: i == l.words.length - 1 ? w.text : '${w.text} ',
            style: _style(layer, font, unit, l.size, paints?[i]),
          ),
      ],
    );
    TextPainter lay(TextSpan s) =>
        TextPainter(text: s, textDirection: TextDirection.ltr, maxLines: 1)
          ..layout();

    // Colours that blend need to know where their word is.
    List<Rect>? places;
    if (l.words.any((w) => w.fill.to != null)) {
      final m = lay(spans(null));
      var at = 0;
      places = [
        for (final w in l.words)
          () {
            final a = m.getOffsetForCaret(TextPosition(offset: at), Rect.zero);
            final b = m.getOffsetForCaret(
              TextPosition(offset: at + w.text.length),
              Rect.zero,
            );
            at += w.text.length + 1;
            return (a.dx, b.dx);
          }(),
      ].map((e) => Rect.fromLTRB(e.$1, 0, e.$2, cap)).toList();
      m.dispose();
    }
    final first = lay(spans(null));
    final base = first.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    first.dispose();
    final painter = lay(
      spans([
        for (final (i, w) in l.words.indexed)
          paint(
            w,
            (places?[i] ?? Rect.fromLTWH(0, 0, l.width, cap)).translate(
              0,
              base - cap,
            ),
          ),
      ]),
    );
    return _Run(painter, Offset(l.left, l.baseline - base), Offset.zero, 0);
  }

  Iterable<_Run> _curved(
    _Line l,
    double cap,
    Paint Function(_Word, Rect) paint,
  ) sync* {
    final text = l.words.map((w) => w.text).join(' ');
    final whole = TextPainter(
      text: TextSpan(text: text, style: _style(layer, font, unit, l.size)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final base = whole.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    var at = 0;
    for (final w in l.words) {
      for (final g in w.text.characters) {
        final a = whole.getOffsetForCaret(TextPosition(offset: at), Rect.zero);
        final b = whole.getOffsetForCaret(
          TextPosition(offset: at + g.length),
          Rect.zero,
        );
        at += g.length;
        final width = b.dx - a.dx;
        final painter = TextPainter(
          text: TextSpan(
            text: g,
            style: _style(
              layer,
              font,
              unit,
              l.size,
              // Blends down the letter; across, it stays with the word.
              paint(w, Rect.fromLTWH(0, base - cap, width, cap)),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final mid = l.left + a.dx + width / 2;
        final t = box.width == 0 ? 0.0 : mid / (box.width / 2);
        final slope = box.width == 0 ? 0.0 : -4 * _sag * t / box.width;
        yield _Run(
          painter,
          Offset(-width / 2, -base),
          Offset(mid, l.baseline + _sag * (1 - t * t)),
          math.atan(slope),
        );
      }
      at++;
    }
    whole.dispose();
  }
}

class _Run {
  const _Run(this.painter, this.offset, this.pivot, this.angle);

  final TextPainter painter;
  final Offset offset, pivot;
  final double angle;

  void paint(Canvas c) {
    // At the origin of its own canvas, so blended colours land on the text.
    c.save();
    c.translate(pivot.dx, pivot.dy);
    if (angle != 0) c.rotate(angle);
    c.translate(offset.dx, offset.dy);
    painter.paint(c, Offset.zero);
    c.restore();
  }
}

// ----------------------------------------------------------------- geometry

/// Where a layer is, in canvas px.
class ThumbPlace {
  const ThumbPlace(this.center, this.size, this.rotation);

  final Offset center;
  final Size size;

  /// Degrees.
  final double rotation;

  double get _rad => rotation * math.pi / 180;

  Offset toLocal(Offset p) {
    final d = p - center;
    final c = math.cos(-_rad), s = math.sin(-_rad);
    return Offset(d.dx * c - d.dy * s, d.dx * s + d.dy * c);
  }

  Offset toCanvas(Offset p) {
    final c = math.cos(_rad), s = math.sin(_rad);
    return center + Offset(p.dx * c - p.dy * s, p.dx * s + p.dy * c);
  }

  bool contains(Offset p, {double slack = 0}) => Rect.fromCenter(
    center: Offset.zero,
    width: size.width + slack * 2,
    height: size.height + slack * 2,
  ).contains(toLocal(p));

  /// Upright box around it.
  Rect get bounds {
    final w = size.width / 2, h = size.height / 2;
    final pts = [
      for (final o in [
        Offset(-w, -h),
        Offset(w, -h),
        Offset(w, h),
        Offset(-w, h),
      ])
        toCanvas(o),
    ];
    return Rect.fromLTRB(
      pts.map((p) => p.dx).reduce(math.min),
      pts.map((p) => p.dy).reduce(math.min),
      pts.map((p) => p.dx).reduce(math.max),
      pts.map((p) => p.dy).reduce(math.max),
    );
  }
}

ThumbPlace placeOf(ThumbVariant v, ThumbLayer l, ThumbAssets assets) {
  final at = Offset(l.x * v.size.width, l.y * v.size.height);
  if (!l.isText) {
    return ThumbPlace(at, Size(l.w, l.h) * (v.unit * l.scale), l.rotation);
  }
  final shown = l.text.trim().isEmpty && l.slot != null
      ? l.set({'text': 'Tiêu đề'})
      : l;
  final layout = ThumbTextLayout(shown, assets.font(l.font), v.unit);
  final w = math.max(layout.box.width, 8 * v.unit);
  final dx = switch (l.align) {
    'left' => w / 2,
    'right' => -w / 2,
    _ => 0.0,
  };
  return ThumbPlace(
    at + Offset(dx, 0),
    Size(w, math.max(layout.box.height, 8 * v.unit)),
    l.rotation,
  );
}

// ------------------------------------------------------------------ drawing

FilterQuality _quality(double srcW, double dstW) =>
    dstW > srcW ? FilterQuality.high : FilterQuality.medium;

/// Draws [v] at its own size from the origin. With [labels] (editor and
/// template pictures) empty places are shown; an exported picture has none.
void paintThumb(
  Canvas c,
  ThumbVariant v,
  ThumbAssets assets, {
  ({String photo, String title})? labels,
}) {
  final page = Offset.zero & v.size;
  c.save();
  c.clipRect(page);
  _paintBackground(c, v, assets, page);
  for (final l in v.layers) {
    if (l.hidden || l.opacity <= 0) continue;
    _paintLayer(c, v, l, assets, labels);
  }
  c.restore();
}

void _paintBackground(Canvas c, ThumbVariant v, ThumbAssets assets, Rect page) {
  final b = v.background;
  final fill = ThumbFill.parse(b['fill'], const Color(0xFF101218));
  c.drawRect(page, fill.paint(page));
  final kind = b['kind'];
  ui.Image? img;
  if (kind == 'image' && b['file'] is String) {
    img = assets.image(b['file']! as String);
  } else if (kind == 'blur') {
    for (final l in v.layers) {
      if (l.isImage && l.file != null && !l.alpha) {
        img = assets.image(l.file!);
        break;
      }
    }
  }
  if (img == null) return;
  final src = Size(img.width.toDouble(), img.height.toDouble());
  final blur = kind == 'blur'
      ? ((b['blur'] as num?)?.toDouble() ?? 24).clamp(1, 100) * v.unit
      : 0.0;
  // A little larger than the page: a blurred edge would let the colour in.
  final k =
      math.max(page.width / src.width, page.height / src.height) *
      (blur > 0 ? 1.12 : 1);
  final paint = Paint()..filterQuality = _quality(src.width, src.width * k);
  if (blur > 0) {
    paint.imageFilter = ui.ImageFilter.blur(
      sigmaX: blur,
      sigmaY: blur,
      tileMode: TileMode.clamp,
    );
  }
  c.drawImageRect(
    img,
    Offset.zero & src,
    Rect.fromCenter(
      center: page.center,
      width: src.width * k,
      height: src.height * k,
    ),
    paint,
  );
}

void _paintLayer(
  Canvas c,
  ThumbVariant v,
  ThumbLayer l,
  ThumbAssets assets,
  ({String photo, String title})? labels,
) {
  final empty = l.isText && l.text.trim().isEmpty;
  if (empty) {
    if (labels == null || l.slot == null) return;
    l = l.set({'text': labels.title});
  }
  final place = placeOf(v, l, assets);
  c.save();
  c.translate(place.center.dx, place.center.dy);
  c.rotate(place.rotation * math.pi / 180);
  if (l.flipX || l.flipY) c.scale(l.flipX ? -1 : 1, l.flipY ? -1 : 1);
  final box = Rect.fromCenter(
    center: Offset.zero,
    width: place.size.width,
    height: place.size.height,
  );
  switch (l.type) {
    case ThumbLayerType.image:
      final img = l.file == null ? null : assets.image(l.file!);
      if (img != null) {
        _paintImage(c, l, img, box);
      } else if (labels != null) {
        _paintEmpty(c, l, box, v.unit, labels.photo);
      }
    case ThumbLayerType.shape:
      final p = l.fill.paint(box);
      if (l.opacity < 1) {
        p.color = p.color.withValues(alpha: p.color.a * l.opacity);
      }
      final fades = l.opacity < 1 && l.fill.to != null;
      if (fades) {
        c.saveLayer(box, Paint()..color = Color.fromRGBO(0, 0, 0, l.opacity));
        p.color = const Color(0xFF000000);
      }
      if (l.shape == 'ellipse') {
        c.drawOval(box, p);
      } else {
        c.drawRRect(
          RRect.fromRectAndRadius(
            box,
            Radius.circular(
              math.min(l.radius * v.unit * l.scale, box.shortestSide / 2),
            ),
          ),
          p,
        );
      }
      if (fades) c.restore();
    case ThumbLayerType.text:
      final layout = ThumbTextLayout(l, assets.font(l.font), v.unit);
      final opacity = l.opacity * (empty ? .45 : 1);
      if (opacity < 1) {
        c.saveLayer(
          layout.ink.inflate(4),
          Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
        );
      }
      layout.paint(c);
      if (opacity < 1) c.restore();
  }
  c.restore();
}

void _paintImage(Canvas c, ThumbLayer l, ui.Image img, Rect box) {
  final crop = l.crop;
  final src = Rect.fromLTRB(
    crop.left * img.width,
    crop.top * img.height,
    crop.right * img.width,
    crop.bottom * img.height,
  );
  final paint = Paint()
    ..filterQuality = _quality(src.width, box.width)
    ..color = Color.fromRGBO(0, 0, 0, l.opacity);
  final soft = l.featherL > 0 || l.featherR > 0;
  if (soft) c.saveLayer(box, Paint());
  c.drawImageRect(img, src, box, paint);
  if (soft) {
    final a = l.featherL, b = math.max(a, 1 - l.featherR);
    c.drawRect(
      box,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = ui.Gradient.linear(
          box.centerLeft,
          box.centerRight,
          [
            Color.fromRGBO(0, 0, 0, l.featherL > 0 ? 0 : 1),
            const Color(0xFF000000),
            const Color(0xFF000000),
            Color.fromRGBO(0, 0, 0, l.featherR > 0 ? 0 : 1),
          ],
          [0, a, b, 1],
        ),
    );
    c.restore();
  }
}

void _paintEmpty(Canvas c, ThumbLayer l, Rect box, double unit, String label) {
  final person = l.slot == 'cutout';
  final k = l.optional ? .45 : 1.0;
  if (!person) {
    c.drawRect(box, Paint()..color = Color.fromRGBO(120, 130, 150, .28 * k));
  }
  // A head and shoulders: where the person goes.
  final h = box.height, w = person ? math.min(box.width, h * .95) : h * .7;
  final body = Path()
    ..addOval(
      Rect.fromCenter(
        center: Offset(0, box.top + h * .32),
        width: h * .36,
        height: h * .46,
      ),
    )
    ..addRRect(
      RRect.fromLTRBAndCorners(
        -w / 2,
        box.top + h * .62,
        w / 2,
        box.bottom,
        topLeft: Radius.circular(h * .22),
        topRight: Radius.circular(h * .22),
      ),
    );
  c.drawPath(body, Paint()..color = Color.fromRGBO(165, 175, 195, .38 * k));
  if (label.isEmpty || l.optional) return;
  final p = TextPainter(
    text: TextSpan(
      text: label,
      style: TextStyle(
        fontFamily: AcFonts.ui,
        fontSize: 30 * unit,
        color: const Color(0xFFFFFFFF),
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: box.width);
  p.paint(c, Offset(-p.width / 2, box.top + h * .8));
  p.dispose();
}

class ThumbPainter extends CustomPainter {
  const ThumbPainter(this.variant, this.assets, {this.labels, super.repaint});

  final ThumbVariant variant;
  final ThumbAssets assets;
  final ({String photo, String title})? labels;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / variant.size.width);
    paintThumb(canvas, variant, assets, labels: labels);
  }

  @override
  bool shouldRepaint(ThumbPainter old) =>
      !identical(old.variant.json, variant.json) || old.labels != labels;
}

/// The finished picture, without empty places.
ui.Image renderThumb(ThumbVariant v, ThumbAssets assets) {
  final rec = ui.PictureRecorder();
  paintThumb(Canvas(rec), v, assets);
  final pic = rec.endRecording();
  final img = pic.toImageSync(v.size.width.round(), v.size.height.round());
  pic.dispose();
  return img;
}
