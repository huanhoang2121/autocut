// Middle of the editor in layout mode (screens/layout.html, F-064): the whole
// source picture with its regions on one side, the canvas with the layers on
// the other. Narrow screens show one at a time.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/playback_controller.dart';
import '../../editor/domain/clip_transform.dart';
import '../../editor/domain/timeline_model.dart';
import '../../editor/presentation/preview/engine_preview_view.dart';
import '../application/region_layout_controller.dart';
import '../application/source_frame.dart';
import '../domain/region_layout.dart';
import 'region_colors.dart';

const _handle = 12.0;
const _snap = 6.0;

class LayoutStage extends ConsumerStatefulWidget {
  const LayoutStage({
    super.key,
    required this.projectId,
    required this.state,
    required this.clip,
  });

  final String projectId;
  final EditorState state;
  final TimelineClip clip;

  @override
  ConsumerState<LayoutStage> createState() => _LayoutStageState();
}

class _LayoutStageState extends ConsumerState<LayoutStage> {
  /// Narrow screens: the canvas is shown instead of the source.
  bool _canvasTab = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final src = widget.clip.sourceSize, canvas = widget.state.canvasSize;
    final source = _Pane(
      label: l.layoutSource,
      hint: l.layoutSourceHint,
      aspect: src.width / src.height,
      child: SourcePane(
        projectId: widget.projectId,
        state: widget.state,
        clip: widget.clip,
      ),
    );
    final result = _Pane(
      label: l.layoutCanvas(widget.state.aspect.wire),
      hint: l.layoutCanvasHint,
      aspect: canvas.width / canvas.height,
      child: CanvasPane(
        projectId: widget.projectId,
        state: widget.state,
        clip: widget.clip,
      ),
    );
    return ColoredBox(
      key: const ValueKey('layout-stage'),
      color: t.colors.page,
      child: Padding(
        padding: const EdgeInsets.all(AcSpace.s3),
        child: LayoutBuilder(
          builder: (context, c) {
            if (c.maxWidth >= 480) {
              // Shares of the width that give both pictures the most room.
              final a = src.width / src.height;
              final b = canvas.width / canvas.height;
              final flexA = (1000 * (a / (a + b)).clamp(0.4, 0.68)).round();
              return Row(
                children: [
                  Expanded(flex: flexA, child: source),
                  const SizedBox(width: AcSpace.s4),
                  Expanded(flex: 1000 - flexA, child: result),
                ],
              );
            }
            return Column(
              children: [
                SegmentedButton<bool>(
                  key: const ValueKey('layout-pane'),
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: false, label: Text(l.layoutSource)),
                    ButtonSegment(
                      value: true,
                      label: Text(l.layoutCanvas(widget.state.aspect.wire)),
                    ),
                  ],
                  selected: {_canvasTab},
                  onSelectionChanged: (v) =>
                      setState(() => _canvasTab = v.first),
                ),
                const SizedBox(height: AcSpace.s2),
                Expanded(child: _canvasTab ? result : source),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Pane extends StatelessWidget {
  const _Pane({
    required this.label,
    required this.hint,
    required this.aspect,
    required this.child,
  });

  final String label;
  final String hint;
  final double aspect;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return LayoutBuilder(
      builder: (context, c) {
        final words = c.maxHeight > 180;
        return Column(
          children: [
            if (words)
              Padding(
                padding: const EdgeInsets.only(bottom: AcSpace.s2),
                child: Text(
                  label,
                  style: t.text.label,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            Expanded(
              child: Center(
                child: AspectRatio(aspectRatio: aspect, child: child),
              ),
            ),
            if (words)
              Padding(
                padding: const EdgeInsets.only(top: AcSpace.s2),
                child: Text(
                  hint,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.text.caption.copyWith(color: t.colors.text3),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------- source

/// Edges a drag moves; all four = the whole rectangle.
class _Grip {
  const _Grip(this.left, this.top, this.right, this.bottom);
  static const all = _Grip(true, true, true, true);

  final bool left, top, right, bottom;
  bool get isAll => left && top && right && bottom;

  /// Edge or corner of [r] under [p], the inside, or null.
  static _Grip? at(Offset p, Rect r) {
    if (!r.inflate(_handle).contains(p)) return null;
    // On a small box the inside keeps a third of each side.
    final hx = math.min(_handle, r.width / 3);
    final hy = math.min(_handle, r.height / 3);
    final l = p.dx < r.left + hx, rr = p.dx > r.right - hx;
    final t = p.dy < r.top + hy, b = p.dy > r.bottom - hy;
    if (l || t || rr || b) return _Grip(l, t, rr, b);
    return all;
  }

  bool get isCorner => (left || right) && (top || bottom) && !isAll;
}

class SourcePane extends ConsumerStatefulWidget {
  const SourcePane({
    super.key,
    required this.projectId,
    required this.state,
    required this.clip,
  });

  final String projectId;
  final EditorState state;
  final TimelineClip clip;

  @override
  ConsumerState<SourcePane> createState() => _SourcePaneState();
}

class _SourcePaneState extends ConsumerState<SourcePane> {
  SourceFrameLoader? _frame;
  Offset _start = Offset.zero;
  _Grip? _grip;
  RegionLayer? _from;

  /// Rectangle being drawn, in fractions.
  Rect? _draft;

  LayoutEditController get _ctrl =>
      ref.read(layoutEditProvider(widget.projectId).notifier);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final engine = await ref.read(engineProvider.future);
    if (!mounted) return;
    _frame = SourceFrameLoader(engine)
      ..addListener(() {
        if (mounted) setState(() {});
      });
    _ask();
  }

  @override
  void didUpdateWidget(SourcePane old) {
    super.didUpdateWidget(old);
    _ask();
  }

  @override
  void dispose() {
    _frame?.dispose();
    super.dispose();
  }

  void _ask() {
    // Decoding exact frames next to a running preview would slow it down.
    if (ref.read(playbackControllerProvider(widget.projectId)).playing) return;
    final c = widget.clip;
    final at = widget.state.playheadFl.clamp(
      c.startFl,
      math.max<int>(c.startFl, c.endFl - 1),
    );
    _frame?.show(c.locator, c.kind == 'image' ? 0 : c.srcInFl + at - c.startFl);
  }

  static Rect _px(CropRect r, Size size) => r.toRect(size);

  void _onDown(Offset p, Size size) {
    _start = p;
    _grip = null;
    _from = null;
    _draft = null;
    final list = _ctrl.regions;
    if (!ref.read(layoutEditProvider(widget.projectId)).drawing) {
      final sel = _ctrl.selected;
      for (final r in [?sel, ...list.reversed.where((x) => x.id != sel?.id)]) {
        final g = _Grip.at(p, _px(r.src, size));
        if (g == null ||
            (r != sel && !g.isAll && !_px(r.src, size).contains(p))) {
          continue;
        }
        _grip = r == sel ? g : _Grip.all;
        _from = r;
        return;
      }
    }
  }

  void _onStart(Size size) {
    if (_from case final r?) {
      _ctrl
        ..select(r.id)
        ..beginDrag();
    }
  }

  /// [v] moved to the nearest of the source edges and other regions' edges.
  double _near(double v, double px, List<double> lines) {
    if (HardwareKeyboard.instance.isAltPressed) return v;
    var best = v, dist = _snap / px;
    for (final x in lines) {
      if ((x - v).abs() < dist) {
        dist = (x - v).abs();
        best = x;
      }
    }
    return best;
  }

  (List<double>, List<double>) _lines(String? except) => (
    [
      0,
      1,
      for (final r in _ctrl.regions)
        if (r.id != except) ...[r.src.x, r.src.x + r.src.w],
    ],
    [
      0,
      1,
      for (final r in _ctrl.regions)
        if (r.id != except) ...[r.src.y, r.src.y + r.src.h],
    ],
  );

  void _onMove(Offset p, Size size) {
    final from = _from, grip = _grip;
    final (xs, ys) = _lines(from?.id);
    if (from == null || grip == null) {
      if (_ctrl.regions.length >= RegionLayer.maxPerClip) return;
      double x(double v) =>
          _near((v / size.width).clamp(0.0, 1.0), size.width, xs);
      double y(double v) =>
          _near((v / size.height).clamp(0.0, 1.0), size.height, ys);
      setState(
        () => _draft = Rect.fromPoints(
          Offset(x(_start.dx), y(_start.dy)),
          Offset(x(p.dx), y(p.dy)),
        ),
      );
      return;
    }
    final d = p - _start;
    final dx = d.dx / size.width, dy = d.dy / size.height;
    final s = from.src;
    var next = s;
    if (grip.isAll) {
      var x = s.x + dx, y = s.y + dy;
      final sx = _near(x, size.width, xs), sy = _near(y, size.height, ys);
      x = sx != x ? sx : _near(x + s.w, size.width, xs) - s.w;
      y = sy != y ? sy : _near(y + s.h, size.height, ys) - s.h;
      next = CropRect(x.clamp(0.0, 1 - s.w), y.clamp(0.0, 1 - s.h), s.w, s.h);
    } else {
      const m = CropRect.minSide;
      var l = s.x, t = s.y, r = s.x + s.w, b = s.y + s.h;
      if (grip.left) l = _near(l + dx, size.width, xs).clamp(0.0, r - m);
      if (grip.right) r = _near(r + dx, size.width, xs).clamp(l + m, 1.0);
      if (grip.top) t = _near(t + dy, size.height, ys).clamp(0.0, b - m);
      if (grip.bottom) b = _near(b + dy, size.height, ys).clamp(t + m, 1.0);
      final ratio = _ctrl.ratioOf(from);
      if (ratio != null) {
        final src = widget.clip.sourceSize;
        // The dragged side leads, the other one follows from the fixed corner.
        if (grip.left || grip.right) {
          final h = (r - l) * src.width / ratio / src.height;
          grip.top ? t = b - h : b = t + h;
        } else {
          final w = (b - t) * src.height * ratio / src.width;
          r = l + w;
        }
        if (l < 0 || t < 0 || r > 1 || b > 1 || r - l < m || b - t < m) return;
      }
      next = CropRect(l, t, r - l, b - t);
    }
    _ctrl.drag(from.id, (r) => _ctrl.withSource(r, next));
  }

  void _onEnd() {
    if (_from != null) {
      _from = null;
      _grip = null;
      unawaited(_ctrl.endDrag());
      return;
    }
    final d = _draft;
    if (d == null) return;
    setState(() => _draft = null);
    const m = CropRect.minSide;
    if (d.width < m || d.height < m) return;
    final l = AppLocalizations.of(context);
    unawaited(
      _ctrl.add(
        _ctrl.make(
          CropRect(d.left, d.top, d.width, d.height),
          l.layoutRegionN(_ctrl.regions.length + 1),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final edit = ref.watch(layoutEditProvider(widget.projectId));
    ref.listen(
      playbackControllerProvider(widget.projectId).select((p) => p.playing),
      (_, _) => _ask(),
    );
    final list = edit.live ?? widget.clip.regions;
    return LayoutBuilder(
      builder: (context, c) {
        final size = c.biggest;
        return MouseRegion(
          cursor: SystemMouseCursors.precise,
          child: GestureDetector(
            key: const ValueKey('layout-source'),
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              _onDown(d.localPosition, size);
              _ctrl.select(_from?.id);
            },
            onPanDown: (d) => _onDown(d.localPosition, size),
            onPanStart: (_) => _onStart(size),
            onPanUpdate: (d) => _onMove(d.localPosition, size),
            onPanEnd: (_) => _onEnd(),
            onPanCancel: () {
              if (_draft != null) setState(() => _draft = null);
            },
            child: CustomPaint(
              size: size,
              painter: _SourcePainter(
                image: _frame?.image,
                regions: list,
                selectedId: edit.selectedId,
                draft: _draft,
                source: widget.clip.sourceSize,
                palette: t.colors.layout,
                accent: t.colors.accent,
                warning: t.colors.warning,
                empty: t.colors.surface2,
                label: t.text.caption,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SourcePainter extends CustomPainter {
  _SourcePainter({
    required this.image,
    required this.regions,
    required this.selectedId,
    required this.draft,
    required this.source,
    required this.palette,
    required this.accent,
    required this.warning,
    required this.empty,
    required this.label,
  });

  final ui.Image? image;
  final List<RegionLayer> regions;
  final String? selectedId;
  final Rect? draft;
  final Size source;
  final List<Color> palette;
  final Color accent;
  final Color warning;
  final Color empty;
  final TextStyle label;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    final img = image;
    if (img == null) {
      canvas.drawRect(all, Paint()..color = empty);
    } else {
      canvas.drawImageRect(
        img,
        Offset.zero & Size(img.width.toDouble(), img.height.toDouble()),
        all,
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    final d = draft;
    final draftPx = d == null
        ? null
        : Rect.fromLTRB(
            d.left * size.width,
            d.top * size.height,
            d.right * size.width,
            d.bottom * size.height,
          );
    if (regions.isNotEmpty || draftPx != null) {
      var kept = Path();
      for (final r in [for (final r in regions) r.src.toRect(size), ?draftPx]) {
        kept = Path.combine(PathOperation.union, kept, Path()..addRect(r));
      }
      canvas.drawPath(
        Path.combine(PathOperation.difference, Path()..addRect(all), kept),
        Paint()..color = Colors.black.withValues(alpha: 0.55),
      );
    }
    for (final (i, r) in regions.indexed) {
      if (r.id != selectedId) _region(canvas, size, i, r, false);
    }
    for (final (i, r) in regions.indexed) {
      if (r.id == selectedId) _region(canvas, size, i, r, true);
    }
    if (d != null && draftPx != null) {
      final small = d.width < CropRect.minSide || d.height < CropRect.minSide;
      final color = small ? warning : accent;
      canvas.drawRect(
        draftPx,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      drawTag(
        canvas,
        draftPx.topLeft,
        '${(d.width * source.width).round()}×'
        '${(d.height * source.height).round()}',
        color,
        label,
      );
    }
  }

  void _region(Canvas canvas, Size size, int i, RegionLayer r, bool selected) {
    final color = regionColor(palette, regions, i);
    final k = r.src.toRect(size);
    canvas.drawRect(
      k.deflate(1),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 2.5 : 1.5,
    );
    drawTag(canvas, k.topLeft, r.name, color, label);
    if (selected) drawHandles(canvas, k, color);
  }

  @override
  bool shouldRepaint(_SourcePainter old) => true;
}

void drawHandles(Canvas canvas, Rect k, Color color) {
  for (final p in [k.topLeft, k.topRight, k.bottomRight, k.bottomLeft]) {
    canvas
      ..drawCircle(p, 5, Paint()..color = Colors.white)
      ..drawCircle(
        p,
        5,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
  }
}

void drawTag(
  Canvas canvas,
  Offset at,
  String text,
  Color color,
  TextStyle style,
) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: style.copyWith(color: Colors.black),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: 140);
  final r = at & Size(tp.width + 8, tp.height + 2);
  canvas.drawRect(r, Paint()..color = color);
  tp.paint(canvas, at + const Offset(4, 1));
  tp.dispose();
}

// ---------------------------------------------------------------- canvas

class CanvasPane extends ConsumerStatefulWidget {
  const CanvasPane({
    super.key,
    required this.projectId,
    required this.state,
    required this.clip,
  });

  final String projectId;
  final EditorState state;
  final TimelineClip clip;

  @override
  ConsumerState<CanvasPane> createState() => _CanvasPaneState();
}

class _CanvasPaneState extends ConsumerState<CanvasPane> {
  Offset _start = Offset.zero;
  RegionLayer? _from;
  bool _scale = false;
  List<double> _guideX = const [], _guideY = const [];

  LayoutEditController get _ctrl =>
      ref.read(layoutEditProvider(widget.projectId).notifier);

  Rect _px(RegionLayer r, Size size) => r.shownOn(size, widget.clip.sourceSize);

  void _onDown(Offset p, Size size) {
    _start = p;
    _from = null;
    _scale = false;
    final sel = _ctrl.selected;
    if (sel != null && !sel.hidden) {
      final g = _Grip.at(p, _px(sel, size));
      if (g != null && g.isCorner) {
        _from = sel;
        _scale = true;
        return;
      }
    }
    for (final r in _ctrl.regions.reversed) {
      if (!r.hidden && _px(r, size).contains(p)) {
        // The selected layer keeps the drag where layers overlap.
        _from = sel != null && !sel.hidden && _px(sel, size).contains(p)
            ? sel
            : r;
        return;
      }
    }
  }

  void _onMove(Offset p, Size size) {
    final from = _from;
    if (from == null) return;
    final b = from.box;
    if (_scale) {
      final c = _px(from, size);
      final fixed = Offset(
        _start.dx < c.center.dx ? c.right : c.left,
        _start.dy < c.center.dy ? c.bottom : c.top,
      );
      final d0 = (_start - fixed).distance;
      if (d0 < 1) return;
      final k = ((p - fixed).distance / d0).clamp(
        0.05 / b.width,
        5.0 / b.width,
      );
      final fx = fixed.dx / size.width, fy = fixed.dy / size.height;
      _ctrl.drag(
        from.id,
        (r) => r.copyWith(
          box: Rect.fromLTWH(
            fx + (b.left - fx) * k,
            fy + (b.top - fy) * k,
            b.width * k,
            b.height * k,
          ),
        ),
      );
      return;
    }
    var next = b.shift(
      Offset((p.dx - _start.dx) / size.width, (p.dy - _start.dy) / size.height),
    );
    final gx = <double>[], gy = <double>[];
    if (!HardwareKeyboard.instance.isAltPressed) {
      final others = [
        for (final r in _ctrl.regions)
          if (r.id != from.id && !r.hidden) r.box,
      ];
      double pull(
        List<double> mine,
        List<double> lines,
        double px,
        List<double> g,
      ) {
        for (final m in mine) {
          for (final x in lines) {
            if ((x - m).abs() * px < _snap) {
              g.add(x);
              return x - m;
            }
          }
        }
        return 0;
      }

      next = next.shift(
        Offset(
          pull(
            [next.center.dx, next.left, next.right],
            [
              0.5,
              0,
              1,
              for (final o in others) ...[o.left, o.right],
            ],
            size.width,
            gx,
          ),
          pull(
            [next.center.dy, next.top, next.bottom],
            [
              0.5,
              0,
              1,
              for (final o in others) ...[o.top, o.bottom],
            ],
            size.height,
            gy,
          ),
        ),
      );
    }
    setState(() {
      _guideX = gx;
      _guideY = gy;
    });
    _ctrl.drag(from.id, (r) => r.copyWith(box: next));
  }

  void _onEnd() {
    if (_from == null) return;
    _from = null;
    setState(() => _guideX = _guideY = const []);
    unawaited(_ctrl.endDrag());
  }

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final edit = ref.watch(layoutEditProvider(widget.projectId));
    final list = edit.live ?? widget.clip.regions;
    return LayoutBuilder(
      builder: (context, c) {
        final size = c.biggest;
        return GestureDetector(
          key: const ValueKey('layout-canvas'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            // A tap picks the topmost layer under the pointer.
            String? id;
            for (final r in list) {
              if (!r.hidden && _px(r, size).contains(d.localPosition)) {
                id = r.id;
              }
            }
            _ctrl.select(id);
          },
          onPanDown: (d) => _onDown(d.localPosition, size),
          onPanStart: (_) {
            if (_from case final r?) {
              _ctrl
                ..select(r.id)
                ..beginDrag();
            }
          },
          onPanUpdate: (d) => _onMove(d.localPosition, size),
          onPanEnd: (_) => _onEnd(),
          child: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              EnginePreviewView(
                projectId: widget.projectId,
                state: widget.state,
                size: size,
                fallback: const ColoredBox(color: Colors.black),
              ),
              CustomPaint(
                painter: _CanvasPainter(
                  regions: list,
                  selectedId: edit.selectedId,
                  source: widget.clip.sourceSize,
                  guideX: _guideX,
                  guideY: _guideY,
                  palette: t.colors.layout,
                  accent: t.colors.accent,
                  warning: t.colors.warning,
                  border: t.colors.border,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CanvasPainter extends CustomPainter {
  _CanvasPainter({
    required this.regions,
    required this.selectedId,
    required this.source,
    required this.guideX,
    required this.guideY,
    required this.palette,
    required this.accent,
    required this.warning,
    required this.border,
  });

  final List<RegionLayer> regions;
  final String? selectedId;
  final Size source;
  final List<double> guideX;
  final List<double> guideY;
  final List<Color> palette;
  final Color accent;
  final Color warning;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Offset.zero & size;
    Paint line(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;
    canvas.drawRect(frame, line(border, 1));
    for (final (i, r) in regions.indexed) {
      if (r.hidden) continue;
      final k = r.shownOn(size, source);
      final selected = r.id == selectedId;
      final color = regionColor(palette, regions, i);
      canvas.drawRect(k.deflate(0.5), line(color, selected ? 2 : 1));
      if (!frame.inflate(1).contains(k.topLeft) ||
          !frame.inflate(1).contains(k.bottomRight)) {
        // Part of the layer is outside the picture.
        canvas
          ..save()
          ..clipPath(
            Path()
              ..fillType = PathFillType.evenOdd
              ..addRect(k.expandToInclude(frame).inflate(4))
              ..addRect(frame),
          )
          ..drawRect(k, line(warning, 2))
          ..restore();
      }
      if (selected) drawHandles(canvas, k, color);
    }
    for (final x in guideX) {
      canvas.drawLine(
        Offset(x * size.width, 0),
        Offset(x * size.width, size.height),
        line(accent, 1),
      );
    }
    for (final y in guideY) {
      canvas.drawLine(
        Offset(0, y * size.height),
        Offset(size.width, y * size.height),
        line(accent, 1),
      );
    }
  }

  @override
  bool shouldRepaint(_CanvasPainter old) => true;
}
