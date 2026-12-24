// Region layout of a clip (F-064): up to five rectangles of the source, each
// placed on the canvas as its own layer. Mirrors engine model/region_layout.h
// (`layout.set`). Lists are in drawing order: bottom layer first; the panel
// shows them the other way round, top layer first.

import 'dart:math' as math;
import 'dart:ui';

import '../../editor/domain/canvas_background.dart';
import '../../editor/domain/clip_transform.dart';

enum RegionFit { free, fill, fit }

class RegionLayer {
  const RegionLayer({
    required this.id,
    required this.name,
    required this.src,
    required this.box,
    this.fit = RegionFit.free,
    this.radius = 0,
    this.border = 0,
    this.borderColor = '#FFFFFF',
    this.flipH = false,
    this.hidden = false,
  });

  static const maxPerClip = 5;
  static const maxRadius = 200.0;
  static const maxBorder = 20.0;
  static const maxName = 30;

  final String id;
  final String name;

  /// Fractions of the source picture.
  final CropRect src;

  /// Fractions of the canvas; may reach outside it.
  final Rect box;
  final RegionFit fit;

  /// Canvas pixels.
  final double radius;
  final double border;
  final String borderColor;
  final bool flipH;
  final bool hidden;

  static List<RegionLayer> listFrom(Object? layout) {
    final list = layout is Map ? layout['regions'] : null;
    if (list is! List) return const [];
    return [
      for (final j in list)
        if (j is Map) RegionLayer.fromJson(j),
    ];
  }

  factory RegionLayer.fromJson(Map<Object?, Object?> j) {
    double v(String k) => (j[k] as num?)?.toDouble() ?? 0;
    final b = CropRect.fromJson(j['box']) ?? CropRect.full;
    return RegionLayer(
      id: j['id'] as String? ?? '',
      name: j['name'] as String? ?? '',
      src: CropRect.fromJson(j['src']) ?? CropRect.full,
      box: Rect.fromLTWH(b.x, b.y, b.w, b.h),
      fit: RegionFit.values.asNameMap()[j['fit']] ?? RegionFit.free,
      radius: v('radius'),
      border: v('border'),
      borderColor: j['borderColor'] as String? ?? '#FFFFFF',
      flipH: j['flipH'] == true,
      hidden: j['hidden'] == true,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'src': src.toJson(),
    'box': {'x': box.left, 'y': box.top, 'w': box.width, 'h': box.height},
    'fit': fit.name,
    'radius': radius,
    'border': border,
    'borderColor': borderColor,
    'flipH': flipH,
    'hidden': hidden,
  };

  RegionLayer copyWith({
    String? id,
    String? name,
    CropRect? src,
    Rect? box,
    RegionFit? fit,
    double? radius,
    double? border,
    String? borderColor,
    bool? flipH,
    bool? hidden,
  }) => RegionLayer(
    id: id ?? this.id,
    name: name ?? this.name,
    src: src ?? this.src,
    box: box ?? this.box,
    fit: fit ?? this.fit,
    radius: radius ?? this.radius,
    border: border ?? this.border,
    borderColor: borderColor ?? this.borderColor,
    flipH: flipH ?? this.flipH,
    hidden: hidden ?? this.hidden,
  );

  /// Width : height of the region in source pixels.
  double aspect(Size source) =>
      (src.w * source.width) / (src.h * source.height);

  /// A free layer whose box has the shape of the region again: same width,
  /// same centre.
  RegionLayer refit(Size source, Size canvas) {
    if (fit != RegionFit.free) return this;
    final h = box.width * canvas.width / aspect(source) / canvas.height;
    return copyWith(
      box: Rect.fromCenter(center: box.center, width: box.width, height: h),
    );
  }

  /// Where the picture lands on a canvas of [canvas] size.
  Rect shownOn(Size canvas, Size source) {
    final r = Rect.fromLTRB(
      box.left * canvas.width,
      box.top * canvas.height,
      box.right * canvas.width,
      box.bottom * canvas.height,
    );
    if (fit != RegionFit.fit) return r;
    final a = aspect(source);
    return a > r.width / r.height
        ? Rect.fromCenter(center: r.center, width: r.width, height: r.width / a)
        : Rect.fromCenter(
            center: r.center,
            width: r.height * a,
            height: r.height,
          );
  }
}

/// Resizes [r] to the shape [ratio] (source pixels) around its centre, inside
/// the source.
CropRect withRatio(CropRect r, double ratio, Size source) {
  var w = r.w * source.width, h = r.h * source.height;
  if (w / h > ratio) {
    w = h * ratio;
  } else {
    h = w / ratio;
  }
  final minW = CropRect.minSide * source.width;
  final minH = CropRect.minSide * source.height;
  final up = math.max(1.0, math.max(minW / w, minH / h));
  w = math.min(w * up, source.width);
  h = math.min(h * up, source.height);
  final fw = w / source.width, fh = h / source.height;
  return CropRect(
    (r.x + r.w / 2 - fw / 2).clamp(0.0, 1 - fw),
    (r.y + r.h / 2 - fh / 2).clamp(0.0, 1 - fh),
    fw,
    fh,
  );
}

/// [r] with the side [w] or [h] (source pixels) typed in and the other one from
/// [ratio]; the largest that fits when the source is too small for it.
CropRect withSide(
  CropRect r,
  double ratio,
  Size source, {
  double? w,
  double? h,
}) {
  final f = ratio * source.height / source.width;
  var fw = w != null ? w / source.width : h! / source.height * f;
  fw = fw.clamp(
    math.max(CropRect.minSide, CropRect.minSide * f),
    math.min(1.0, f),
  );
  final fh = fw / f;
  return CropRect(r.x.clamp(0.0, 1 - fw), r.y.clamp(0.0, 1 - fh), fw, fh);
}

/// Place of a newly drawn region: whole width in the middle, or the larger
/// free strip above / below what is already there.
Rect freePlace(
  CropRect src,
  List<RegionLayer> others,
  Size source,
  Size canvas,
) {
  final a = (src.w * source.width) / (src.h * source.height);
  final shown = [
    for (final r in others)
      if (!r.hidden) r.shownOn(canvas, source),
  ];
  var area = Offset.zero & canvas;
  if (shown.isNotEmpty) {
    final all = shown.reduce((x, y) => x.expandToInclude(y));
    final above = math.max(0.0, all.top);
    final below = math.max(0.0, canvas.height - all.bottom);
    if (math.max(above, below) > canvas.height * 0.15) {
      area = above >= below
          ? Rect.fromLTWH(0, 0, canvas.width, above)
          : Rect.fromLTWH(0, all.bottom, canvas.width, below);
    } else {
      area = area.deflate(canvas.width * 0.2);
    }
  }
  final w = math.min(area.width, area.height * a);
  final r = Rect.fromCenter(center: area.center, width: w, height: w / a);
  return Rect.fromLTWH(
    r.left / canvas.width,
    r.top / canvas.height,
    r.width / canvas.width,
    r.height / canvas.height,
  );
}

/// Ready-made layouts (F-064 item 4, flows/F-064 section 3).
enum LayoutTemplate {
  split11,
  split12,
  sideBySide,
  pip,
  full;

  int get slots => this == full ? 1 : 2;

  static List<LayoutTemplate> forCanvas(Size canvas) =>
      canvas.height > canvas.width ? values : const [pip, full];

  static const _whole = Rect.fromLTWH(0, 0, 1, 1);

  /// Slot boxes in canvas fractions; first = slot A, drawn on top. The small
  /// picture of [pip] has the shape [aspect].
  List<Rect> boxes(Size canvas, {double aspect = 1}) {
    switch (this) {
      case split11:
        return const [
          Rect.fromLTWH(0, 0, 1, 0.5),
          Rect.fromLTWH(0, 0.5, 1, 0.5),
        ];
      case split12:
        return const [
          Rect.fromLTWH(0, 0, 1, 1 / 3),
          Rect.fromLTWH(0, 1 / 3, 1, 2 / 3),
        ];
      case sideBySide:
        // Two people inside a 16:9 frame in the middle, 6 px apart.
        final h = canvas.width * 9 / 16 / canvas.height;
        final gap = 6 / canvas.width;
        final w = (1 - gap) / 2;
        return [
          Rect.fromLTWH(0, (1 - h) / 2, w, h),
          Rect.fromLTWH(w + gap, (1 - h) / 2, w, h),
        ];
      case pip:
        return [
          Rect.fromLTWH(
            40 / canvas.width,
            40 / canvas.height,
            0.35,
            0.35 * canvas.width / aspect / canvas.height,
          ),
          _whole,
        ];
      case full:
        return const [_whole];
    }
  }

  /// [regions] (bottom first) put into the slots, top layer into slot A.
  /// Missing regions are made (halves of the picture); layers without a slot
  /// are hidden.
  List<RegionLayer> apply(
    List<RegionLayer> regions,
    Size source,
    Size canvas, {
    required RegionLayer Function(CropRect src, int number) make,
  }) {
    final top = regions.reversed.toList();
    const halves = [CropRect(0, 0, 0.5, 1), CropRect(0.5, 0, 0.5, 1)];
    while (top.length < slots) {
      top.add(
        make(
          this == full || (top.length == 1 && this == pip)
              ? CropRect.full
              : halves[top.length],
          top.length + 1,
        ),
      );
    }
    final slotBoxes = boxes(canvas, aspect: top.first.aspect(source));
    final small = this == pip;
    return [
      for (final (i, r) in top.indexed)
        if (i >= slots)
          r.copyWith(hidden: true)
        else
          r.copyWith(
            box: slotBoxes[i],
            fit: small && i == 0 ? RegionFit.free : RegionFit.fill,
            radius: small && i == 0 ? 24 : 0,
            border: small && i == 0 ? 4 : 0,
            hidden: false,
          ),
    ].reversed.toList();
  }
}

/// A saved layout (F-064 item 7), kept in the app, for one creator or none.
class LayoutPreset {
  const LayoutPreset({
    required this.id,
    required this.name,
    required this.creator,
    required this.canvas,
    required this.source,
    required this.regions,
    this.background,
    this.picture,
  });

  factory LayoutPreset.fromJson(Map<Object?, Object?> j) {
    Size size(String k) {
      final l = (j[k]! as List).cast<num>();
      return Size(l[0].toDouble(), l[1].toDouble());
    }

    return LayoutPreset(
      id: j['id']! as String,
      name: j['name']! as String,
      creator: j['creator'] as String? ?? '',
      canvas: size('canvas'),
      source: size('source'),
      regions: RegionLayer.listFrom(j),
      background: CanvasBackground.fromJson(j['background']),
      picture: switch (j['picture']) {
        {'name': final String name, 'fingerprint': final String print} => (
          name: name,
          fingerprint: print,
        ),
        _ => null,
      },
    );
  }

  static const maxName = 50;

  final String id;
  final String name;

  /// Empty = not tied to a creator.
  final String creator;

  /// Canvas and source it was made on, in pixels.
  final Size canvas;
  final Size source;
  final List<RegionLayer> regions;

  /// Colour or blur behind the regions (F-004 8); null = saved before there
  /// were backgrounds, or [picture].
  final CanvasBackground? background;

  /// Background picture: found again by its content in the project at hand.
  final ({String name, String fingerprint})? picture;

  LayoutPreset copyWith({
    String? id,
    String? name,
    Size? canvas,
    Size? source,
    List<RegionLayer>? regions,
    ({
      CanvasBackground? background,
      ({String name, String fingerprint})? picture,
    })?
    behind,
  }) => LayoutPreset(
    id: id ?? this.id,
    name: name ?? this.name,
    creator: creator,
    canvas: canvas ?? this.canvas,
    source: source ?? this.source,
    regions: regions ?? this.regions,
    background: behind == null ? background : behind.background,
    picture: behind == null ? picture : behind.picture,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'creator': creator,
    'canvas': [canvas.width, canvas.height],
    'source': [source.width, source.height],
    'regions': [for (final r in regions) r.toJson()],
    'background': ?background?.toJson(),
    if (picture case final p?)
      'picture': {'name': p.name, 'fingerprint': p.fingerprint},
  };

  static bool sameShape(Size a, Size b) =>
      (a.width / a.height - b.width / b.height).abs() < 0.01;
}
