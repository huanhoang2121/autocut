// Numbers of the speed controls (F-009): range, steps, log slider, text.

import 'dart:math' as math;

import '../../../core/engine/engine_api.dart';

abstract final class ClipSpeed {
  static const min = 0.1;
  static const max = 100.0;
  static const presets = [0.25, 0.5, 1.0, 1.5, 2.0, 4.0, 10.0, 30.0];

  /// Shortest clip.
  static final int minClipFl = Flicks.fromSeconds(0.1);

  static double _r3(double v) => (v * 1000).roundToDouble() / 1000;

  /// The next value on the grid (0.1 up to 10x, 1 above), [steps] times.
  static double step(double v, int steps) {
    const e = 1e-6;
    var x = v;
    for (var i = 0; i < steps.abs(); i++) {
      if (steps > 0) {
        x = x < 10 - e ? ((x * 10 + e).floor() + 1) / 10 : (x + e).floor() + 1;
      } else {
        x = x <= 10 + e ? ((x * 10 - e).ceil() - 1) / 10 : (x - e).ceil() - 1;
      }
    }
    return _r3(x.clamp(min, max).toDouble());
  }

  /// [v] rounded down to the grid.
  static double floorToGrid(double v) =>
      v < 10 ? (v * 10 + 1e-6).floor() / 10 : (v + 1e-6).floorToDouble();

  /// Fastest speed that leaves a clip of [srcFl] source at 0.1 s.
  static double fastest(int srcFl) =>
      math.min(max, math.max(min, floorToGrid(srcFl / minClipFl)));

  /// Slider 0..1: 0.1x, 1x at a third, 10x at two thirds, 100x.
  static double fromSlider(double p) {
    final v = min * math.pow(10, p * 3);
    if ((p - 1 / 3).abs() < 0.015) return 1;
    return (v < 10 ? (v * 10).roundToDouble() / 10 : v.roundToDouble()).clamp(
      min,
      max,
    );
  }

  static double toSlider(double v) =>
      (math.log(v.clamp(min, max) / min) / math.ln10 / 3).clamp(0.0, 1.0);

  /// [v] to three decimals as the fraction the engine stores.
  static (int, int) fraction(double v) {
    final n = (v * 1000).round();
    final g = n.gcd(1000);
    return (n ~/ g, 1000 ~/ g);
  }

  /// "2", "1.5", "12.346": at most [digits] decimals, no trailing zeros.
  static String text(double v, {int digits = 3, bool comma = false}) {
    var s = v.toStringAsFixed(digits);
    if (s.contains('.')) s = s.replaceFirst(RegExp(r'\.?0+$'), '');
    return comma ? s.replaceAll('.', ',') : s;
  }
}

/// Reads `mm:ss:ff`, `h:mm:ss:ff`, `mm:ss` or seconds ("12,5"); null if it
/// is none of them.
int? parseTimecode(String text, FrameRate fps) {
  final parts = text.trim().split(':');
  if (parts.length == 1) {
    final s = double.tryParse(parts.single.replaceAll(',', '.'));
    return s == null || s < 0 ? null : Flicks.fromSeconds(s);
  }
  if (parts.length > 4) return null;
  final n = [for (final p in parts) int.tryParse(p)];
  if (n.any((v) => v == null || v < 0)) return null;
  final v = n.cast<int>();
  final frames = v.length >= 3 ? v.removeLast() : 0;
  if (frames >= fps.value.round()) return null;
  final seconds = v.fold(0, (a, b) => a * 60 + b);
  return Flicks.fromSeconds(seconds + frames / fps.value);
}
