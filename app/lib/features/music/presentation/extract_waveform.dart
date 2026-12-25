// The large waveform of the extraction dialog: the flags In and Out, a part
// chosen by dragging, zoom down to 10 ms per pixel and closer.

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../editor/application/media_visuals.dart';

/// `mm:ss`, with hours when there are any.
String clockShort(num seconds) {
  final s = seconds.floor();
  String two(int v) => v.toString().padLeft(2, '0');
  final head = s >= 3600 ? '${s ~/ 3600}:' : '';
  return '$head${two(s ~/ 60 % 60)}:${two(s % 60)}';
}

/// `mm:ss.mmm`.
String clockMs(int ms) =>
    '${clockShort(ms ~/ 1000)}.${(ms % 1000).toString().padLeft(3, '0')}';

/// Reads what [clockMs] writes, and plain seconds; null = not a time.
int? parseClock(String text) {
  final parts = text.trim().replaceAll(',', '.').split(':');
  if (parts.length > 3) return null;
  final last = double.tryParse(parts.last);
  if (last == null || !last.isFinite || last < 0) return null;
  var whole = 0;
  for (final p in parts.take(parts.length - 1)) {
    final v = RegExp(r'^\d+$').hasMatch(p) ? int.tryParse(p) : null;
    if (v == null) return null;
    whole = whole * 60 + v;
  }
  if (parts.length > 1) {
    if (last >= 60) return null;
    whole *= 60;
  }
  return whole * 1000 + (last * 1000).round();
}

class ExtractWaveform extends StatefulWidget {
  const ExtractWaveform({
    super.key,
    required this.visuals,
    required this.media,
    required this.durationMs,
    required this.inMs,
    required this.outMs,
    required this.cursorMs,
    required this.fadeInMs,
    required this.fadeOutMs,
    required this.touch,
    required this.onRange,
    required this.onCursor,
  });

  final MediaVisuals visuals;
  final VisualMedia media;
  final int durationMs;
  final int inMs;
  final int outMs;
  final int cursorMs;
  final int fadeInMs;
  final int fadeOutMs;

  /// Handles for fingers on the flags. (A finger dragged beside them
  /// scrolls, a mouse chooses a part, whatever this says.)
  final bool touch;
  final void Function(int inMs, int outMs) onRange;
  final ValueChanged<int> onCursor;

  @override
  State<ExtractWaveform> createState() => ExtractWaveformState();
}

enum _Grab { start, end, range, scroll }

class ExtractWaveformState extends State<ExtractWaveform> {
  static const _minMsPerPx = 1.0;

  double _startMs = 0;

  /// 0 = all of the source.
  double _msPerPx = 0;
  double _width = 1;
  _Grab? _grab;
  int _anchor = 0;

  double get _fit => math.max(_minMsPerPx, widget.durationMs / _width);
  double get _scale => _msPerPx == 0 ? _fit : math.min(_msPerPx, _fit);

  @override
  void didUpdateWidget(ExtractWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.media.locator != widget.media.locator) {
      _startMs = 0;
      _msPerPx = 0;
    }
  }

  void _show(double start, double scale) => setState(() {
    _msPerPx = scale.clamp(_minMsPerPx, _fit);
    _startMs = start.clamp(
      0.0,
      math.max(0.0, widget.durationMs - _width * _msPerPx),
    );
  });

  void zoom(double factor, {double? atPx}) {
    final x = atPx ?? _width / 2;
    final at = _startMs + x * _scale;
    final next = (_scale / factor).clamp(_minMsPerPx, _fit);
    _show(at - x * next, next);
  }

  void fit() => _show(0, _fit);

  /// 10 ms steps, inside the source.
  int _ms(double x) =>
      ((_startMs + x * _scale) / 10).round().clamp(0, widget.durationMs ~/ 10) *
      10;

  double _x(int ms) => (ms - _startMs) / _scale;

  void _down(DragStartDetails d) {
    final p = d.localPosition;
    final touch = d.kind == PointerDeviceKind.touch;
    final near = touch ? 28.0 : 8.0;
    final a = (p.dx - _x(widget.inMs)).abs();
    final b = (p.dx - _x(widget.outMs)).abs();
    if (math.min(a, b) <= near) {
      _grab = a < b || (a == b && p.dx < _x(widget.inMs))
          ? _Grab.start
          : _Grab.end;
    } else {
      _grab = touch ? _Grab.scroll : _Grab.range;
      _anchor = _ms(p.dx);
    }
  }

  void _move(DragUpdateDetails d) {
    final at = _ms(d.localPosition.dx);
    switch (_grab) {
      case _Grab.start:
        widget.onRange(math.min(at, widget.outMs - 10), widget.outMs);
      case _Grab.end:
        widget.onRange(widget.inMs, math.max(at, widget.inMs + 10));
      case _Grab.range:
        if (at != _anchor) {
          widget.onRange(math.min(at, _anchor), math.max(at, _anchor));
        }
      case _Grab.scroll:
        _show(_startMs - d.delta.dx * _scale, _scale);
      case null:
        break;
    }
  }

  void _signal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (_) {
      final keys = HardwareKeyboard.instance;
      if (keys.isControlPressed || keys.isMetaPressed) {
        zoom(e.scrollDelta.dy < 0 ? 1.5 : 1 / 1.5, atPx: e.localPosition.dx);
      } else {
        final by = e.scrollDelta.dx != 0 ? e.scrollDelta.dx : e.scrollDelta.dy;
        _show(_startMs + by * _scale, _scale);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return LayoutBuilder(
      builder: (context, c) {
        _width = math.max(1, c.maxWidth);
        final limit = widget.durationMs - _width * _scale;
        _startMs = _startMs.clamp(0.0, math.max(0.0, limit));
        return Listener(
          onPointerSignal: _signal,
          child: GestureDetector(
            key: const ValueKey('extract-wave'),
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onTapUp: (d) => widget.onCursor(_ms(d.localPosition.dx)),
            onHorizontalDragStart: _down,
            onHorizontalDragUpdate: _move,
            onHorizontalDragEnd: (_) => _grab = null,
            child: ClipRect(
              child: CustomPaint(
                size: Size.infinite,
                painter: _WavePainter(
                  w: widget,
                  startMs: _startMs,
                  msPerPx: _scale,
                  colors: t.colors,
                  label: t.text.caption.copyWith(color: t.colors.text3),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.w,
    required this.startMs,
    required this.msPerPx,
    required this.colors,
    required this.label,
  }) : super(repaint: w.visuals);

  final ExtractWaveform w;
  final double startMs;
  final double msPerPx;
  final AcColors colors;
  final TextStyle label;

  double _x(num ms) => (ms - startMs) / msPerPx;

  @override
  void paint(Canvas canvas, Size size) {
    const ruler = 18.0;
    final area = Rect.fromLTRB(0, ruler, size.width, size.height);
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.bg);
    _ruler(canvas, size);

    w.visuals.beginTimelineFrame();
    const bar = 3.0;
    final n = (size.width / bar).ceil();
    final peaks = w.visuals.peaks(
      w.media,
      startMs / 1000,
      bar * msPerPx / 1000,
      n,
    );
    if (peaks != null) {
      final paint = Paint()
        ..color = colors.waveform
        ..strokeWidth = bar - 1;
      final mid = area.center.dy, half = area.height / 2 - 6;
      for (var i = 0; i < n; i++) {
        final x = (i + 0.5) * bar;
        if (startMs + x * msPerPx > w.durationMs) break;
        final h = math.max(0.5, peaks[i] * half);
        canvas.drawLine(Offset(x, mid - h), Offset(x, mid + h), paint);
      }
    }

    final a = _x(w.inMs), b = _x(w.outMs);
    final shade = Paint()..color = colors.scrim;
    canvas
      ..drawRect(Rect.fromLTRB(0, ruler, a, size.height), shade)
      ..drawRect(Rect.fromLTRB(b, ruler, size.width, size.height), shade);
    final line = Paint()
      ..color = colors.info
      ..strokeWidth = 1.5;
    if (w.fadeInMs > 0) {
      canvas.drawLine(
        Offset(a, size.height),
        Offset(_x(w.inMs + w.fadeInMs), ruler),
        line,
      );
    }
    if (w.fadeOutMs > 0) {
      canvas.drawLine(
        Offset(_x(w.outMs - w.fadeOutMs), ruler),
        Offset(b, size.height),
        line,
      );
    }
    final cursor = _x(w.cursorMs);
    canvas.drawLine(
      Offset(cursor, ruler),
      Offset(cursor, size.height),
      Paint()
        ..color = colors.text1
        ..strokeWidth = 1,
    );
    _flag(canvas, size, a, 'I', ruler);
    _flag(canvas, size, b, 'O', ruler);
  }

  void _flag(Canvas canvas, Size size, double x, String name, double top) {
    final p = Paint()
      ..color = colors.accent
      ..strokeWidth = 2;
    canvas.drawLine(Offset(x, top), Offset(x, size.height), p);
    final box = Rect.fromLTWH(name == 'I' ? x : x - 14, top, 14, 14);
    canvas.drawRect(box, p);
    _text(canvas, name, box.topLeft + const Offset(4, 0), colors.onAccent);
    if (w.touch) canvas.drawCircle(Offset(x, size.height - 10), 10, p);
  }

  void _ruler(Canvas canvas, Size size) {
    const steps = [
      10, 50, 100, 500, 1000, 5000, 10000, 30000, 60000, 300000, 600000, //
      1800000, 3600000,
    ];
    final step = steps.firstWhere(
      (s) => s / msPerPx >= 70,
      orElse: () => 3600000,
    );
    final line = Paint()..color = colors.border;
    for (
      var ms = (startMs / step).ceil() * step;
      _x(ms) < size.width && ms <= w.durationMs;
      ms += step
    ) {
      final x = _x(ms);
      canvas.drawLine(Offset(x, 12), Offset(x, 18), line);
      _text(
        canvas,
        step < 1000 ? clockMs(ms) : clockShort(ms / 1000),
        Offset(x + 3, 0),
        colors.text3,
      );
    }
  }

  void _text(Canvas canvas, String s, Offset at, Color color) => (TextPainter(
    text: TextSpan(
      text: s,
      style: label.copyWith(color: color, fontSize: 10),
    ),
    textDirection: TextDirection.ltr,
  )..layout()).paint(canvas, at);

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.w != w || old.startMs != startMs || old.msPerPx != msPerPx;
}
