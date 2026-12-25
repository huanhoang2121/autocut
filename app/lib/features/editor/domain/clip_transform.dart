// Clip picture transform (F-013, F-003) as stored in the project JSON
// (overview §5.2 `transform`), plus the geometry the preview needs to place
// a clip on the canvas. The engine renders the real frame; this mirrors the
// same order (crop -> flip -> scale -> rotate -> position) for the fake
// preview and the transform box.

import 'dart:math' as math;
import 'dart:ui';

/// Crop rectangle in source fractions (0..1).
class CropRect {
  const CropRect(this.x, this.y, this.w, this.h);

  static const full = CropRect(0, 0, 1, 1);

  /// Minimum crop side, in source fractions (F-013 4).
  static const minSide = 0.05;

  final double x;
  final double y;
  final double w;
  final double h;

  static CropRect? fromJson(Object? json) {
    if (json is! Map) return null;
    double v(String k, double d) => (json[k] as num?)?.toDouble() ?? d;
    return CropRect(v('x', 0), v('y', 0), v('w', 1), v('h', 1));
  }

  Map<String, Object?> toJson() => {'x': x, 'y': y, 'w': w, 'h': h};

  bool get isFull =>
      x.abs() < 1e-6 &&
      y.abs() < 1e-6 &&
      (w - 1).abs() < 1e-6 &&
      (h - 1).abs() < 1e-6;

  Rect toRect(Size source) => Rect.fromLTWH(
    x * source.width,
    y * source.height,
    w * source.width,
    h * source.height,
  );

  @override
  bool operator ==(Object other) =>
      other is CropRect &&
      other.x == x &&
      other.y == y &&
      other.w == w &&
      other.h == h;

  @override
  int get hashCode => Object.hash(x, y, w, h);
}

/// Places of the 3×3 pad (F-031), row by row, as named by `overlay.place`.
enum Anchor {
  tl,
  t,
  tr,
  l,
  c,
  r,
  bl,
  b,
  br;

  /// Distance to the edges, in pixels of the 1080p canvas.
  static const margin = 40.0;

  /// 0..2.
  int get column => index % 3;
  int get row => index ~/ 3;
}

class ClipTransform {
  const ClipTransform({
    this.fill = false,
    this.x = 0,
    this.y = 0,
    this.scale = 1,
    this.rotationDeg = 0,
    this.flipH = false,
    this.flipV = false,
    this.crop,
  });

  static const identity = ClipTransform();

  static const minScale = 0.1;
  static const maxScale = 5.0;
  static const maxRotation = 360.0;

  /// `fill` (cover) or `fit` (contain) — F-003; 100% scale is relative to it.
  final bool fill;

  /// Centre offset as a fraction of the canvas width / height (0 = centred).
  final double x;
  final double y;
  final double scale;

  /// Clockwise degrees, -360..360.
  final double rotationDeg;
  final bool flipH;
  final bool flipV;
  final CropRect? crop;

  factory ClipTransform.fromJson(Object? json) {
    if (json is! Map) return identity;
    double v(String k, double d) => (json[k] as num?)?.toDouble() ?? d;
    return ClipTransform(
      fill: json['fit'] == 'fill',
      x: v('x', 0),
      y: v('y', 0),
      scale: v('scale', 1),
      rotationDeg: v('rotationDeg', 0),
      flipH: json['flipH'] == true,
      flipV: json['flipV'] == true,
      crop: CropRect.fromJson(json['crop']),
    );
  }

  /// Fields of `clip.set_transform` (crop and fit have their own commands).
  Map<String, Object?> toCommandArgs() => {
    'x': x,
    'y': y,
    'scale': scale,
    'rotationDeg': rotationDeg,
    'flipH': flipH,
    'flipV': flipV,
  };

  bool get isCropped => crop != null && !crop!.isFull;

  /// Anything other than the default placement (timeline chip "⤢").
  bool get isTransformed =>
      x.abs() > 1e-6 ||
      y.abs() > 1e-6 ||
      (scale - 1).abs() > 1e-6 ||
      rotationDeg.abs() > 1e-6 ||
      flipH ||
      flipV ||
      isCropped;

  ClipTransform copyWith({
    bool? fill,
    double? x,
    double? y,
    double? scale,
    double? rotationDeg,
    bool? flipH,
    bool? flipV,
    CropRect? crop,
    bool clearCrop = false,
  }) => ClipTransform(
    fill: fill ?? this.fill,
    x: x ?? this.x,
    y: y ?? this.y,
    scale: scale ?? this.scale,
    rotationDeg: rotationDeg ?? this.rotationDeg,
    flipH: flipH ?? this.flipH,
    flipV: flipV ?? this.flipV,
    crop: clearCrop ? null : (crop ?? this.crop),
  );

  /// Where the clip lands on a canvas of [canvas] size (logical px), for a
  /// source of [source] pixels (already rotated by metadata).
  ClipPlacementBox placeOn(Size canvas, Size source) {
    final c = crop ?? CropRect.full;
    final sw = math.max(1.0, source.width * c.w);
    final sh = math.max(1.0, source.height * c.h);
    final fitScale = fill
        ? math.max(canvas.width / sw, canvas.height / sh)
        : math.min(canvas.width / sw, canvas.height / sh);
    return ClipPlacementBox(
      center: Offset(
        canvas.width / 2 + x * canvas.width,
        canvas.height / 2 + y * canvas.height,
      ),
      size: Size(sw * fitScale * scale, sh * fitScale * scale),
      rotationDeg: rotationDeg,
    );
  }

  /// This picture put at [a], by the bounds of what is left after cropping
  /// and rotating.
  ClipTransform anchored(Anchor a, Size canvas, Size source) {
    final box = copyWith(x: 0, y: 0).placeOn(canvas, source).bounds;
    final margin = Anchor.margin * canvas.shortestSide / 1080;
    double at(int place, double canvas, double box) =>
        (place - 1) * (0.5 - (margin + box / 2) / canvas);
    return copyWith(
      x: at(a.column, canvas.width, box.width),
      y: at(a.row, canvas.height, box.height),
    );
  }

  /// The place of the pad this picture is at, or null (put by hand).
  Anchor? anchorOn(Size canvas, Size source) {
    for (final a in Anchor.values) {
      final t = anchored(a, canvas, source);
      if (((t.x - x) * canvas.width).abs() < 1 &&
          ((t.y - y) * canvas.height).abs() < 1) {
        return a;
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is ClipTransform &&
      other.fill == fill &&
      other.x == x &&
      other.y == y &&
      other.scale == scale &&
      other.rotationDeg == rotationDeg &&
      other.flipH == flipH &&
      other.flipV == flipV &&
      other.crop == crop;

  @override
  int get hashCode =>
      Object.hash(fill, x, y, scale, rotationDeg, flipH, flipV, crop);
}

/// A clip's box on the canvas: centre, unrotated size and rotation.
class ClipPlacementBox {
  const ClipPlacementBox({
    required this.center,
    required this.size,
    required this.rotationDeg,
  });

  final Offset center;
  final Size size;
  final double rotationDeg;

  double get radians => rotationDeg * math.pi / 180;

  /// The four corners (TL, TR, BR, BL before rotation) in canvas space.
  List<Offset> get corners {
    final hw = size.width / 2;
    final hh = size.height / 2;
    final cs = math.cos(radians);
    final sn = math.sin(radians);
    Offset rot(double dx, double dy) =>
        center + Offset(dx * cs - dy * sn, dx * sn + dy * cs);
    return [rot(-hw, -hh), rot(hw, -hh), rot(hw, hh), rot(-hw, hh)];
  }

  /// Axis-aligned bounds of the rotated box.
  Rect get bounds {
    final cs = corners;
    var l = cs.first.dx, r = l, t = cs.first.dy, b = t;
    for (final c in cs) {
      l = math.min(l, c.dx);
      r = math.max(r, c.dx);
      t = math.min(t, c.dy);
      b = math.max(b, c.dy);
    }
    return Rect.fromLTRB(l, t, r, b);
  }

  /// Whether [p] (canvas space) is inside the rotated box.
  bool contains(Offset p) {
    final d = p - center;
    final cs = math.cos(-radians);
    final sn = math.sin(-radians);
    final lx = d.dx * cs - d.dy * sn;
    final ly = d.dx * sn + d.dy * cs;
    return lx.abs() <= size.width / 2 && ly.abs() <= size.height / 2;
  }
}

/// Snaps [deg] to 0/90/180/270 (and negatives) when within 3° (F-013 2).
double snapRotation(double deg, {double tolerance = 3}) {
  final nearest = (deg / 90).roundToDouble() * 90;
  return (deg - nearest).abs() <= tolerance ? nearest : deg;
}

/// Linear amplitude <-> dB (F-014 m1: dB = 20·log10(%/100)).
double volumeToDb(double volume) =>
    volume <= 0 ? double.negativeInfinity : 20 * math.log(volume) / math.ln10;

double dbToVolume(double db) =>
    db == double.negativeInfinity ? 0 : math.pow(10, db / 20).toDouble();
