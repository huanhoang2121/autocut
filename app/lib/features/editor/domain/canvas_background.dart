// What shows behind the pictures (F-004): one for the project, and
// optionally one of its own for each clip of the main track.

import 'dart:ui' show Color, Size;

import 'clip_transform.dart';
import 'timeline_model.dart';

enum BackgroundKind { color, blur, image }

class CanvasBackground {
  const CanvasBackground.color(this.color)
    : kind = BackgroundKind.color,
      blur = defaultBlur,
      mediaId = null;
  const CanvasBackground.blur(this.blur)
    : kind = BackgroundKind.blur,
      color = '#000000',
      mediaId = null;
  const CanvasBackground.image(String this.mediaId)
    : kind = BackgroundKind.image,
      color = '#000000',
      blur = defaultBlur;

  static const black = CanvasBackground.color('#000000');

  /// Pixels of a 1080p canvas.
  static const defaultBlur = 40.0;
  static const minBlur = 5.0;
  static const maxBlur = 100.0;

  final BackgroundKind kind;

  /// `#RRGGBB`.
  final String color;
  final double blur;
  final String? mediaId;

  /// Null when [j] is missing or damaged. Projects made before F-004 store
  /// the colour as `rgba`.
  static CanvasBackground? fromJson(Object? j) {
    if (j is! Map) return null;
    switch (j['type']) {
      case 'color':
        final c = parseHex('${j['color'] ?? j['rgba'] ?? ''}');
        return c == null ? null : CanvasBackground.color(c);
      case 'blur':
        final v = j['blur'];
        return CanvasBackground.blur(v is num ? v.toDouble() : defaultBlur);
      case 'image':
        final id = j['mediaId'];
        return id is String ? CanvasBackground.image(id) : null;
    }
    return null;
  }

  Map<String, Object?> toJson() => switch (kind) {
    BackgroundKind.color => {'type': 'color', 'color': color},
    BackgroundKind.blur => {'type': 'blur', 'blur': blur.round()},
    BackgroundKind.image => {'type': 'image', 'mediaId': mediaId},
  };

  /// `#RRGGBB` in capitals from user input or JSON (alpha dropped); null if
  /// it is no colour.
  static String? parseHex(String text) {
    final m = RegExp(r'^#?([0-9a-fA-F]{6})([0-9a-fA-F]{2})?$')
        .firstMatch(text.trim());
    return m == null ? null : '#${m.group(1)!.toUpperCase()}';
  }

  Color get rgb => Color(0xFF000000 | int.parse(color.substring(1), radix: 16));

  @override
  bool operator ==(Object other) =>
      other is CanvasBackground &&
      other.kind == kind &&
      other.color == color &&
      other.blur == blur &&
      other.mediaId == mediaId;

  @override
  int get hashCode => Object.hash(kind, color, blur, mediaId);
}

/// The whole canvas is behind the picture of [c]: its background is not seen.
bool coversCanvas(TimelineClip c, Size canvas) {
  if (c.regions.isNotEmpty) return false;
  final ClipTransform t = c.transform;
  if (t.rotationDeg % 180 != 0) return false;
  final box = t.placeOn(canvas, c.sourceSize).bounds.inflate(0.5);
  return box.left <= 0 &&
      box.top <= 0 &&
      box.right >= canvas.width &&
      box.bottom >= canvas.height;
}
