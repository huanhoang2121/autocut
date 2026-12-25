// How a clip looks beyond its transform: motion of text (F-016), and frame
// of an overlay (F-031). Fields as in m2-motion-overlay.md.

enum MotionKind {
  fade,
  slide,
  zoom,
  type,

  /// From a newer app: kept, and the text stands still.
  unknown;

  double get defaultSeconds => this == type ? 1 : 0.3;
}

/// Where the text travels to.
enum MotionDir { up, down, left, right }

class TextMotion {
  const TextMotion(
    this.kind, {
    required this.durationFl,
    this.dir = MotionDir.up,
  });

  static const minSeconds = 0.1;
  static const maxSeconds = 2.0;
  static const stepSeconds = 0.05;

  final MotionKind kind;
  final MotionDir dir;

  /// As set, before a short clip shrinks it.
  final int durationFl;

  /// One side of the `motion` of a clip.
  static TextMotion? fromJson(Object? motion, String side) {
    final m = motion is Map ? motion[side] : null;
    if (m is! Map) return null;
    return TextMotion(
      MotionKind.values.asNameMap()[m['kind']] ?? MotionKind.unknown,
      dir: MotionDir.values.asNameMap()[m['dir']] ?? MotionDir.up,
      durationFl: m['durationFl'] as int? ?? 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TextMotion &&
      other.kind == kind &&
      (kind != MotionKind.slide || other.dir == dir) &&
      other.durationFl == durationFl;

  @override
  int get hashCode => Object.hash(kind, durationFl);
}

/// Rounded corners and border, in pixels of the 1080p canvas.
class ClipFrame {
  const ClipFrame({
    this.radius = 0,
    this.border = 0,
    this.borderColor = '#FFFFFF',
  });

  static const none = ClipFrame();
  static const maxRadius = 200.0;
  static const maxBorder = 20.0;

  final double radius;
  final double border;
  final String borderColor;

  factory ClipFrame.fromJson(Object? j) => j is! Map
      ? none
      : ClipFrame(
          radius: (j['radius'] as num?)?.toDouble() ?? 0,
          border: (j['border'] as num?)?.toDouble() ?? 0,
          borderColor: j['borderColor'] as String? ?? '#FFFFFF',
        );

  bool get isNone => radius == 0 && border == 0;

  @override
  bool operator ==(Object other) =>
      other is ClipFrame &&
      other.radius == radius &&
      other.border == border &&
      other.borderColor == borderColor;

  @override
  int get hashCode => Object.hash(radius, border, borderColor);
}
