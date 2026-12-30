// The page being worked on: click to select, drag to move, corners to size,
// the dot above to turn (F-066 3, 4).

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../application/thumb_controller.dart';
import '../domain/thumb_model.dart';
import 'thumb_painter.dart';

class ThumbCanvasOptions {
  const ThumbCanvasOptions({
    this.snap = true,
    this.grid = false,
    this.covered = false,
  });

  final bool snap, grid, covered;

  ThumbCanvasOptions copyWith({bool? snap, bool? grid, bool? covered}) =>
      ThumbCanvasOptions(
        snap: snap ?? this.snap,
        grid: grid ?? this.grid,
        covered: covered ?? this.covered,
      );
}

enum _Grab { none, move, size, turn }

const _handle = 9.0;
const _turnAway = 26.0;

class ThumbCanvas extends ConsumerStatefulWidget {
  const ThumbCanvas({
    super.key,
    required this.projectId,
    required this.options,
    required this.onEditText,
  });

  final String projectId;
  final ThumbCanvasOptions options;

  /// Double click on words: into the text field.
  final VoidCallback onEditText;

  @override
  ConsumerState<ThumbCanvas> createState() => _ThumbCanvasState();
}

class _ThumbCanvasState extends ConsumerState<ThumbCanvas> {
  static const _pad = 28.0;

  ThumbController get _c => ref.read(thumbProvider(widget.projectId).notifier);
  ThumbState get _s => ref.read(thumbProvider(widget.projectId));

  double _k = 1;
  Offset _origin = Offset.zero;

  _Grab _grab = _Grab.none;
  ThumbLayer? _from;
  ThumbPlace? _fromPlace;
  Offset _start = Offset.zero;
  List<Rect> _others = const [];
  double? _lineX, _lineY;

  Offset _page(Offset local) => (local - _origin) / _k;

  ThumbPlace _place(ThumbVariant v, ThumbLayer l) => placeOf(v, l, _c.assets);

  /// Topmost layer at [p]; dark fades of a template never get in the way.
  ThumbLayer? _hit(ThumbVariant v, Offset p) {
    for (final l in v.layers.reversed) {
      if (l.hidden || l.locked || l.json['tpl'] == true) continue;
      if (_place(v, l).contains(p, slack: l.isText ? 10 / _k : 0)) return l;
    }
    return null;
  }

  _Grab _handleAt(ThumbVariant v, Offset p) {
    final l = _s.selected;
    if (l == null || l.locked || l.hidden) return _Grab.none;
    final place = _place(v, l);
    final d = place.toLocal(p);
    final w = place.size.width / 2, h = place.size.height / 2;
    final reach = (_handle + 6) / _k;
    if ((d - Offset(0, -h - _turnAway / _k)).distance <= reach) {
      return _Grab.turn;
    }
    for (final c in [
      Offset(-w, -h),
      Offset(w, -h),
      Offset(w, h),
      Offset(-w, h),
    ]) {
      if ((d - c).distance <= reach) return _Grab.size;
    }
    return _Grab.none;
  }

  void _begin(Offset local) {
    final v = _s.current;
    if (v == null || _s.tooNew) return;
    final p = _page(local);
    var grab = _handleAt(v, p);
    if (grab == _Grab.none) {
      final now = _s.selected;
      // The selected layer keeps the drag even under another one.
      final keep =
          now != null &&
          !now.locked &&
          !now.hidden &&
          _place(v, now).contains(p);
      final l = keep ? now : _hit(v, p);
      _c.select(l?.id);
      if (l == null) return;
      grab = _Grab.move;
    }
    _c.endEdit();
    _grab = grab;
    _from = _s.selected;
    _fromPlace = _place(v, _from!);
    _start = p;
    _others = [
      for (final o in v.layers)
        if (o.id != _from!.id && !o.hidden && o.json['tpl'] != true)
          _place(v, o).bounds,
    ];
  }

  void _update(ScaleUpdateDetails d) {
    final v = _s.current, l = _from, place = _fromPlace;
    if (v == null || l == null || place == null) return;
    final p = _page(d.localFocalPoint);
    final hold = widget.options.snap && !HardwareKeyboard.instance.isAltPressed;
    final pivot = Offset(l.x * v.size.width, l.y * v.size.height);
    if (d.pointerCount > 1) {
      _c.editLayer(l.id, {
        'scale': (l.scale * d.scale).clamp(.1, 5.0),
        'rot': snapAngle(l.rotation + d.rotation * 180 / math.pi, hold: hold),
      }, key: 'drag');
      return;
    }
    switch (_grab) {
      case _Grab.none:
        return;
      case _Grab.move:
        var by = p - _start;
        _lineX = _lineY = null;
        if (hold) {
          final s = snapThumb(place.bounds.shift(by), _others, v.size, 6 / _k);
          by += s.shift;
          _lineX = s.x;
          _lineY = s.y;
        }
        _c.editLayer(l.id, {
          'x': l.x + by.dx / v.size.width,
          'y': l.y + by.dy / v.size.height,
        }, key: 'drag');
      case _Grab.size:
        final was = (_start - pivot).distance;
        if (was < 1) return;
        _c.editLayer(l.id, {
          'scale': (l.scale * (p - pivot).distance / was).clamp(.1, 5.0),
        }, key: 'drag');
      case _Grab.turn:
        final a = (_start - place.center).direction;
        final b = (p - place.center).direction;
        _c.editLayer(l.id, {
          'rot': snapAngle(l.rotation + (b - a) * 180 / math.pi, hold: hold),
        }, key: 'drag');
    }
    setState(() {});
  }

  void _end() {
    _c.endEdit();
    setState(() {
      _grab = _Grab.none;
      _from = null;
      _lineX = _lineY = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = ref.watch(thumbProvider(widget.projectId));
    final v = s.current;
    if (v == null) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, box) {
        _k = math.max(
          .02,
          math.min(
            (box.maxWidth - _pad * 2) / v.size.width,
            (box.maxHeight - _pad * 2) / v.size.height,
          ),
        );
        final shown = v.size * _k;
        _origin = Offset(
          (box.maxWidth - shown.width) / 2,
          (box.maxHeight - shown.height) / 2,
        );
        return GestureDetector(
          key: const ValueKey('thumb-canvas'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _c.select(_hit(v, _page(d.localPosition))?.id),
          onDoubleTapDown: (d) {
            final hit = _hit(v, _page(d.localPosition));
            _c.select(hit?.id);
            if (hit?.isText ?? false) widget.onEditText();
          },
          onDoubleTap: () {},
          onScaleStart: (d) => _begin(d.localFocalPoint),
          onScaleUpdate: _update,
          onScaleEnd: (_) => _end(),
          child: Stack(
            children: [
              Positioned(
                left: _origin.dx,
                top: _origin.dy,
                width: shown.width,
                height: shown.height,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: ThumbPainter(
                      v,
                      _c.assets,
                      labels: (photo: l.thEmptyPhoto, title: l.thEmptyWords),
                      repaint: _c.assets,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _Overlay(
                      variant: v,
                      assets: _c.assets,
                      selectedId: s.selectedId,
                      origin: _origin,
                      k: _k,
                      options: widget.options,
                      lineX: _lineX,
                      lineY: _lineY,
                      accent: t.colors.accent,
                      warn: t.colors.warning,
                      covered: l.thCoveredTime,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Overlay extends CustomPainter {
  _Overlay({
    required this.variant,
    required this.assets,
    required this.selectedId,
    required this.origin,
    required this.k,
    required this.options,
    required this.lineX,
    required this.lineY,
    required this.accent,
    required this.warn,
    required this.covered,
  }) : super(repaint: assets is Listenable ? assets as Listenable : null);

  final ThumbVariant variant;
  final ThumbAssets assets;
  final String? selectedId;
  final Offset origin;
  final double k;
  final ThumbCanvasOptions options;
  final double? lineX, lineY;
  final Color accent, warn;
  final String covered;

  @override
  void paint(Canvas c, Size size) {
    final page = origin & (variant.size * k);
    if (options.grid) {
      final p = Paint()..color = const Color(0x40FFFFFF);
      final mid = Paint()..color = const Color(0x90FFFFFF);
      for (var i = 1; i < 12; i++) {
        final x = page.left + page.width * i / 12;
        c.drawLine(
          Offset(x, page.top),
          Offset(x, page.bottom),
          i == 6 ? mid : p,
        );
      }
      for (var i = 1; i < 8; i++) {
        final y = page.top + page.height * i / 8;
        c.drawLine(
          Offset(page.left, y),
          Offset(page.right, y),
          i == 4 ? mid : p,
        );
      }
    }
    if (options.covered) {
      // Where players put the length of the video.
      final r = Rect.fromLTRB(
        page.right - page.width * .16,
        page.bottom - page.height * .13,
        page.right,
        page.bottom,
      );
      c.drawRect(r, Paint()..color = const Color(0x99D32F2F));
      final tp = TextPainter(
        text: TextSpan(
          text: covered,
          style: const TextStyle(fontSize: 11, color: Color(0xFFFFFFFF)),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: r.width);
      tp.paint(c, r.center - Offset(tp.width / 2, tp.height / 2));
      tp.dispose();
    }
    final guide = Paint()
      ..color = const Color(0xFFFF4FA3)
      ..strokeWidth = 1;
    if (lineX case final x?) {
      final at = origin.dx + x * k;
      c.drawLine(Offset(at, page.top), Offset(at, page.bottom), guide);
    }
    if (lineY case final y?) {
      final at = origin.dy + y * k;
      c.drawLine(Offset(page.left, at), Offset(page.right, at), guide);
    }

    for (final l in variant.layers) {
      final selected = l.id == selectedId;
      if (l.hidden && !selected) continue;
      final place = placeOf(variant, l, assets);
      // The whole layer is off the page: nothing of it would be exported.
      final lost = !place.bounds.overlaps(Offset.zero & variant.size);
      if (!selected && !lost) continue;
      final w = place.size.width / 2, h = place.size.height / 2;
      final pts = [
        for (final o in [
          Offset(-w, -h),
          Offset(w, -h),
          Offset(w, h),
          Offset(-w, h),
        ])
          origin + place.toCanvas(o) * k,
      ];
      c.drawPath(
        Path()..addPolygon(pts, true),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = lost ? warn : accent,
      );
      if (!selected || l.locked) continue;
      final fill = Paint()..color = const Color(0xFFFFFFFF);
      final edge = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = accent;
      for (final o in pts) {
        final r = Rect.fromCenter(center: o, width: _handle, height: _handle);
        c.drawRect(r, fill);
        c.drawRect(r, edge);
      }
      final top = origin + place.toCanvas(Offset(0, -h)) * k;
      final turn = origin + place.toCanvas(Offset(0, -h - _turnAway / k)) * k;
      c.drawLine(top, turn, edge);
      c.drawCircle(turn, _handle / 2 + 1, fill);
      c.drawCircle(turn, _handle / 2 + 1, edge);
    }
  }

  @override
  bool shouldRepaint(_Overlay old) => true;
}
