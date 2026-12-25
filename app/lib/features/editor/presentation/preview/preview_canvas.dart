// Preview stage (editor.html, clip-inspector.html A/C4). The frame is the
// real engine preview texture (FE-8) where available; otherwise (fake
// engine, platforms without the plugin) each visible clip is drawn as a
// coloured card with its name so position/scale/rotation/flip/crop are
// visible. The TransformBox edits the selected clip directly (F-013 1-3):
// drag = move (snaps to centre/edges, Alt disables), corners = uniform
// scale, top knob = rotate (snaps to 0/90/180/270 within 3°), two fingers =
// pinch/rotate. Each drag is one undo step.

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../application/editor_controller.dart';
import '../../application/inspector_ui.dart';
import '../../../region_layout/application/region_layout_controller.dart';
import '../../../region_layout/presentation/layout_stage.dart';
import '../../../region_layout/presentation/region_colors.dart';
import '../../domain/canvas_background.dart';
import '../../domain/clip_transform.dart';
import '../../domain/timeline_model.dart';
import '../../application/media_visuals.dart';
import 'crop_editor.dart';
import 'engine_preview_view.dart';

class PreviewCanvas extends ConsumerStatefulWidget {
  const PreviewCanvas({
    super.key,
    required this.projectId,
    required this.state,
  });

  final String projectId;
  final EditorState state;

  @override
  ConsumerState<PreviewCanvas> createState() => _PreviewCanvasState();
}

enum _Drag { none, move, scale, rotate, pinch }

class _PreviewCanvasState extends ConsumerState<PreviewCanvas> {
  _Drag _drag = _Drag.none;

  /// Live transform while dragging (engine updates arrive async).
  ClipTransform? _live;
  ClipTransform? _startT;
  Offset _startPos = Offset.zero;
  List<_Guide> _guides = const [];

  static const _snapPx = 6.0;
  static const _handle = 10.0;

  EditorController get _ctrl =>
      ref.read(editorControllerProvider(widget.projectId).notifier);

  /// Visual clips under the playhead, bottom to top (main, then overlays).
  List<TimelineClip> _visible() {
    final ph = widget.state.playheadFl;
    final out = <TimelineClip>[];
    for (final t in widget.state.timeline.tracks.reversed) {
      if (t.hidden) continue;
      if (t.kind != TrackKind.main && t.kind != TrackKind.overlay) continue;
      final c = t.clipAt(ph);
      if (c != null && c.hasVideo) out.add(c);
    }
    return out;
  }

  /// Text clips under the playhead (only the fallback frame draws them; the
  /// engine frame already contains them).
  List<TimelineClip> _visibleTexts() => [
    for (final t in widget.state.timeline.tracks.reversed)
      if (t.kind == TrackKind.text && !t.hidden)
        ?t.clipAt(widget.state.playheadFl),
  ];

  TimelineClip? get _selected {
    final sel = widget.state.selection;
    if (sel.length != 1) return null;
    for (final c in _visible()) {
      if (c.id == sel.first) return c;
    }
    return null;
  }

  ClipTransform _transformOf(TimelineClip c) =>
      (_drag != _Drag.none && c.id == _selected?.id ? _live : null) ??
      c.transform;

  // ---------------------------------------------------------- gestures

  void _onStart(ScaleStartDetails d, Size canvas) {
    final clip = _selected;
    if (clip == null || clip.regions.isNotEmpty) {
      _drag = _Drag.none;
      return;
    }
    final box = clip.transform.placeOn(canvas, clip.sourceSize);
    final p = d.localFocalPoint;
    final corners = box.corners;
    final top = (corners[0] + corners[1]) / 2;
    final knob = top + _knobOffset(box);
    if (d.pointerCount >= 2) {
      _drag = _Drag.pinch;
    } else if ((p - knob).distance <= _handle * 1.6) {
      _drag = _Drag.rotate;
    } else if (corners.any((c) => (p - c).distance <= _handle * 1.6)) {
      _drag = _Drag.scale;
    } else if (box.contains(p)) {
      _drag = _Drag.move;
    } else {
      _drag = _Drag.none;
      return;
    }
    _startT = clip.transform;
    _live = clip.transform;
    _startPos = p;
    _ctrl.beginGesture('Transform');
  }

  Offset _knobOffset(ClipPlacementBox box) {
    final r = box.radians;
    return Offset(math.sin(r), -math.cos(r)) * 22;
  }

  void _onUpdate(ScaleUpdateDetails d, Size canvas) {
    final clip = _selected;
    final start = _startT;
    if (clip == null || start == null || _drag == _Drag.none) return;
    final box0 = start.placeOn(canvas, clip.sourceSize);
    final p = d.localFocalPoint;
    var next = start;
    var guides = const <_Guide>[];
    switch (_drag) {
      case _Drag.move:
        final delta = p - _startPos;
        var cx = box0.center.dx + delta.dx;
        var cy = box0.center.dy + delta.dy;
        if (!HardwareKeyboard.instance.isAltPressed) {
          (cx, cy, guides) = _snap(cx, cy, box0, canvas);
        }
        next = start.copyWith(
          x: (cx - canvas.width / 2) / canvas.width,
          y: (cy - canvas.height / 2) / canvas.height,
        );
      case _Drag.scale:
        final d0 = (_startPos - box0.center).distance;
        final d1 = (p - box0.center).distance;
        if (d0 > 1) {
          next = start.copyWith(
            scale: (start.scale * d1 / d0).clamp(
              ClipTransform.minScale,
              ClipTransform.maxScale,
            ),
          );
        }
      case _Drag.rotate:
        final a0 = (_startPos - box0.center).direction;
        final a1 = (p - box0.center).direction;
        var deg = start.rotationDeg + (a1 - a0) * 180 / math.pi;
        deg = deg.roundToDouble().clamp(-360.0, 360.0);
        next = start.copyWith(rotationDeg: snapRotation(deg));
      case _Drag.pinch:
        final deg = (start.rotationDeg + d.rotation * 180 / math.pi)
            .roundToDouble()
            .clamp(-360.0, 360.0);
        next = start.copyWith(
          scale: (start.scale * d.scale).clamp(
            ClipTransform.minScale,
            ClipTransform.maxScale,
          ),
          rotationDeg: snapRotation(deg),
        );
      case _Drag.none:
        return;
    }
    setState(() {
      _live = next;
      _guides = guides;
    });
    _ctrl.setTransform(clip.id, next);
  }

  /// Snaps the box centre to the canvas centre lines and its edges to the
  /// canvas edges (F-013 1).
  (double, double, List<_Guide>) _snap(
    double cx,
    double cy,
    ClipPlacementBox box0,
    Size canvas,
  ) {
    final guides = <_Guide>[];
    final b = box0.bounds;
    final hw = b.width / 2, hh = b.height / 2;
    if ((cx - canvas.width / 2).abs() <= _snapPx) {
      cx = canvas.width / 2;
      guides.add(_Guide.centerH);
    } else if ((cx - hw).abs() <= _snapPx) {
      cx = hw;
      guides.add(_Guide.left);
    } else if ((cx + hw - canvas.width).abs() <= _snapPx) {
      cx = canvas.width - hw;
      guides.add(_Guide.right);
    }
    if ((cy - canvas.height / 2).abs() <= _snapPx) {
      cy = canvas.height / 2;
      guides.add(_Guide.centerV);
    } else if ((cy - hh).abs() <= _snapPx) {
      cy = hh;
      guides.add(_Guide.top);
    } else if ((cy + hh - canvas.height).abs() <= _snapPx) {
      cy = canvas.height - hh;
      guides.add(_Guide.bottom);
    }
    return (cx, cy, guides);
  }

  void _onEnd() {
    if (_drag == _Drag.none) return;
    _drag = _Drag.none;
    _startT = null;
    _ctrl.endGesture().whenComplete(() {
      if (mounted) setState(() => _live = null);
    });
    setState(() => _guides = const []);
  }

  void _onTapUp(TapUpDetails d, Size canvas) {
    // A click outside the font picker closes it and restores the font.
    final ui = ref.read(inspectorUiProvider(widget.projectId));
    if (ui.fontPickerClipId != null) {
      ref
          .read(inspectorUiProvider(widget.projectId).notifier)
          .closeFontPicker();
      return;
    }
    // Tap picks the top-most clip under the pointer (or clears selection).
    for (final c in _visible().reversed) {
      if (c.transform.placeOn(canvas, c.sourceSize).contains(d.localPosition)) {
        _ctrl.select({c.id});
        return;
      }
    }
  }

  // ---------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    final ui = ref.watch(inspectorUiProvider(widget.projectId));
    final cropClip = ui.cropClipId == null
        ? null
        : widget.state.timeline.clipById(ui.cropClipId!);
    final layoutClip = switch (ref.watch(
      layoutEditProvider(widget.projectId).select((s) => s.clipId),
    )) {
      final id? => widget.state.timeline.clipById(id),
      null => null,
    };
    if (layoutClip != null) {
      return LayoutStage(
        projectId: widget.projectId,
        state: widget.state,
        clip: layoutClip,
      );
    }
    if (cropClip != null) {
      return CropEditor(projectId: widget.projectId, clip: cropClip);
    }
    final aspect = widget.state.canvasSize;
    final visible = _visible();
    final texts = _visibleTexts();
    final selected = _selected;
    final touch =
        Theme.of(context).platform == TargetPlatform.iOS ||
        Theme.of(context).platform == TargetPlatform.android;

    return ColoredBox(
      color: t.colors.page,
      child: Padding(
        padding: const EdgeInsets.all(AcSpace.s4),
        child: Center(
          child: AspectRatio(
            key: const ValueKey('preview-canvas'),
            aspectRatio: aspect.width / aspect.height,
            child: LayoutBuilder(
              builder: (context, c) {
                final canvas = c.biggest;
                // Layers of a layout are moved in the layout mode (F-064).
                final sel = (selected?.regions.isEmpty ?? true)
                    ? selected
                    : null;
                final selBox = sel == null
                    ? null
                    : _transformOf(sel).placeOn(canvas, sel.sourceSize);
                final frame = (Offset.zero & canvas).inflate(0.5);
                final outside =
                    selBox != null &&
                    !(frame.contains(selBox.bounds.topLeft) &&
                        frame.contains(selBox.bounds.bottomRight));
                return GestureDetector(
                  key: const ValueKey('preview-gestures'),
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _onTapUp(d, canvas),
                  onScaleStart: (d) => _onStart(d, canvas),
                  onScaleUpdate: (d) => _onUpdate(d, canvas),
                  onScaleEnd: (_) => _onEnd(),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: EnginePreviewView(
                          projectId: widget.projectId,
                          state: widget.state,
                          size: canvas,
                          fallback: CustomPaint(
                            painter: _FramePainter(
                              clips: visible,
                              texts: texts,
                              background:
                                  widget.state.timeline
                                      .trackById('t_main')
                                      ?.clipAt(widget.state.playheadFl)
                                      ?.background ??
                                  widget.state.background,
                              transformOf: _transformOf,
                              selectedId: sel?.id,
                              brightness: t.brightness,
                              border: t.colors.border,
                              labelStyle: t.text.caption.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: CustomPaint(
                          foregroundPainter: selBox == null
                              ? null
                              : _BoxPainter(
                                  box: selBox,
                                  accent: t.colors.accent,
                                  guides: _guides,
                                  canvas: canvas,
                                ),
                        ),
                      ),
                      if (visible.isEmpty && texts.isEmpty)
                        Center(
                          child: Text(
                            l.previewLabel,
                            style: t.text.caption.copyWith(
                              color: t.colors.text3,
                            ),
                          ),
                        ),
                      if (sel != null && _drag == _Drag.none)
                        Positioned(
                          top: AcSpace.s2,
                          left: 0,
                          right: 0,
                          child: IgnorePointer(
                            child: Text(
                              touch ? l.previewHintTouch : l.previewHint,
                              textAlign: TextAlign.center,
                              style: t.text.caption.copyWith(
                                color: Colors.white70,
                              ),
                            ),
                          ),
                        ),
                      if (_drag != _Drag.none && _live != null)
                        Positioned(
                          bottom: AcSpace.s3,
                          left: 0,
                          right: 0,
                          child: IgnorePointer(
                            child: Center(
                              child: _Pill(
                                key: const ValueKey('preview-live-label'),
                                text: _liveLabel(l, aspect),
                              ),
                            ),
                          ),
                        ),
                      for (final (i, g) in _guides.indexed)
                        Positioned(
                          top: AcSpace.s7 + i * 22,
                          left: AcSpace.s3,
                          child: IgnorePointer(child: _Pill(text: g.label(l))),
                        ),
                      if (outside)
                        Positioned(
                          left: AcSpace.s2,
                          bottom: AcSpace.s2,
                          child: IgnorePointer(
                            child: _Pill(
                              key: const ValueKey('outside-frame'),
                              text: '◩ ${l.outsideFrame}',
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  String _liveLabel(AppLocalizations l, Size canvasPx) {
    final tr = _live!;
    return switch (_drag) {
      _Drag.rotate => '${tr.rotationDeg.round()}°',
      _Drag.pinch =>
        '${(tr.scale * 100).round()}% · ${tr.rotationDeg.round()}°',
      _ =>
        '${(tr.scale * 100).round()}% · X ${(tr.x * canvasPx.width).round()}'
            ' · Y ${(tr.y * canvasPx.height).round()} px',
    };
  }
}

enum _Guide {
  centerH,
  centerV,
  left,
  right,
  top,
  bottom;

  String label(AppLocalizations l) => switch (this) {
    centerH => l.snapCenterH,
    centerV => l.snapCenterV,
    left => l.snapEdgeLeft,
    right => l.snapEdgeRight,
    top => l.snapEdgeTop,
    bottom => l.snapEdgeBottom,
  };
}

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AcSpace.s3,
        vertical: AcSpace.s1,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(AcRadius.full),
      ),
      child: Text(text, style: t.text.caption.copyWith(color: Colors.white)),
    );
  }
}

/// Fake frames: one card per visible clip. Parts outside the canvas of the
/// selected clip are drawn at 20% (clip-inspector.html note 1).
class _FramePainter extends CustomPainter {
  _FramePainter({
    required this.clips,
    required this.texts,
    required this.transformOf,
    required this.selectedId,
    required this.brightness,
    required this.border,
    required this.labelStyle,
    required this.background,
  });

  final CanvasBackground background;
  final List<TimelineClip> clips;
  final List<TimelineClip> texts;
  final ClipTransform Function(TimelineClip) transformOf;
  final String? selectedId;
  final Brightness brightness;
  final Color border;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Offset.zero & size;
    canvas.drawRect(
      frame,
      Paint()
        ..color = switch (background.kind) {
          BackgroundKind.color => background.rgb,
          // Stand-ins; the engine draws the real ones.
          BackgroundKind.blur =>
            clips.isEmpty
                ? Colors.black
                : FakeVisuals.thumbColor(
                    FakeVisuals.seedOf(clips.first.fingerprint),
                    3,
                    brightness,
                  ),
          BackgroundKind.image => FakeVisuals.thumbColor(
            FakeVisuals.seedOf(background.mediaId!),
            0,
            brightness,
          ),
        },
    );
    for (final c in clips) {
      final tr = transformOf(c);
      if (c.regions.isNotEmpty) {
        for (final r in c.regions) {
          if (r.hidden) continue;
          canvas
            ..save()
            ..clipRect(frame)
            ..drawRect(
              r.shownOn(size, c.sourceSize),
              Paint()
                ..color = FakeVisuals.thumbColor(
                  FakeVisuals.seedOf(r.name),
                  0,
                  brightness,
                ),
            )
            ..restore();
        }
        continue;
      }
      if (c.id == selectedId) {
        canvas.saveLayer(null, Paint()..color = const Color(0x33000000));
        _card(canvas, size, c, tr);
        canvas.restore();
      }
      if (c.opacity <= 0) continue;
      canvas.save();
      canvas.clipRect(frame);
      if (c.opacity < 1) {
        canvas.saveLayer(
          frame,
          Paint()..color = Colors.black.withValues(alpha: c.opacity),
        );
      }
      _card(canvas, size, c, tr);
      if (c.opacity < 1) canvas.restore();
      canvas.restore();
    }
    for (final c in texts) {
      _title(canvas, size, c.text!);
    }
    canvas.drawRect(
      frame,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke,
    );
  }

  /// Rough stand-in for a title: a yellow strip per line above the 16:9
  /// source frame. The real look comes from the engine.
  void _title(Canvas canvas, Size size, ClipText text) {
    final lines = text.layout?.lines ?? text.content.split('\n');
    final unit = size.width / 1080;
    var bottom = size.height / 2 - size.width * 9 / 32 - 16 * unit;
    for (final line in lines.reversed) {
      final tp = TextPainter(
        text: TextSpan(
          text: line,
          style: labelStyle.copyWith(
            fontSize: 68 * unit,
            fontWeight: FontWeight.w700,
            shadows: const [Shadow(blurRadius: 2)],
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final strip = Rect.fromLTWH(
        (size.width - tp.width) / 2 - 20 * unit,
        bottom - tp.height,
        tp.width + 40 * unit,
        tp.height,
      );
      canvas.drawRect(strip, Paint()..color = const Color(0xFFF9D308));
      tp.paint(canvas, strip.topLeft + Offset(20 * unit, 0));
      bottom = strip.top - 8 * unit;
      tp.dispose();
    }
  }

  void _card(Canvas canvas, Size size, TimelineClip c, ClipTransform tr) {
    final box = tr.placeOn(size, c.sourceSize);
    final seed = FakeVisuals.seedOf(c.fingerprint);
    canvas.save();
    canvas.translate(box.center.dx, box.center.dy);
    canvas.rotate(box.radians);
    canvas.scale(tr.flipH ? -1 : 1, tr.flipV ? -1 : 1);
    final r = Rect.fromCenter(
      center: Offset.zero,
      width: box.size.width,
      height: box.size.height,
    );
    final unit = size.shortestSide / 1080;
    final shape = RRect.fromRectAndRadius(
      r,
      Radius.circular(c.frame.radius * unit),
    );
    if (c.frame.radius > 0) canvas.clipRRect(shape);
    canvas.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          colors: [
            FakeVisuals.thumbColor(seed, 0, brightness),
            FakeVisuals.thumbColor(seed, 7, brightness),
          ],
        ).createShader(r),
    );
    // Diagonal + name in the top-left corner make flips/rotation visible.
    final line = Paint()
      ..color = Colors.white24
      ..strokeWidth = 1;
    canvas.drawLine(r.topLeft, r.bottomRight, line);
    canvas.drawLine(r.topRight, r.bottomLeft, line);
    final tp = TextPainter(
      text: TextSpan(text: c.name, style: labelStyle),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: math.max(10, r.width - 12));
    tp.paint(canvas, r.topLeft + const Offset(6, 6));
    if (c.frame.border > 0) {
      final w = c.frame.border * unit;
      canvas.drawRRect(
        shape.deflate(w / 2),
        Paint()
          ..color = parseHexColor(c.frame.borderColor)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FramePainter old) => true;
}

/// Selection box: outline, 4 corner handles, rotate knob, snap guides.
class _BoxPainter extends CustomPainter {
  _BoxPainter({
    required this.box,
    required this.accent,
    required this.guides,
    required this.canvas,
  });

  final ClipPlacementBox box;
  final Color accent;
  final List<_Guide> guides;
  final Size canvas;

  @override
  void paint(Canvas c, Size size) {
    final cs = box.corners;
    final stroke = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    c.drawPath(Path()..addPolygon(cs, true), stroke);
    final fill = Paint()..color = Colors.white;
    for (final p in cs) {
      c.drawCircle(p, 5, fill);
      c.drawCircle(p, 5, stroke);
    }
    final top = (cs[0] + cs[1]) / 2;
    final r = box.radians;
    final knob = top + Offset(math.sin(r), -math.cos(r)) * 22;
    c.drawLine(top, knob, stroke);
    c.drawCircle(knob, 6, fill);
    c.drawCircle(knob, 6, stroke);

    final g = Paint()
      ..color = accent
      ..strokeWidth = 1;
    for (final guide in guides) {
      switch (guide) {
        case _Guide.centerH:
          c.drawLine(
            Offset(canvas.width / 2, 0),
            Offset(canvas.width / 2, canvas.height),
            g,
          );
        case _Guide.centerV:
          c.drawLine(
            Offset(0, canvas.height / 2),
            Offset(canvas.width, canvas.height / 2),
            g,
          );
        case _Guide.left:
          c.drawLine(Offset.zero, Offset(0, canvas.height), g..strokeWidth = 2);
        case _Guide.right:
          c.drawLine(
            Offset(canvas.width, 0),
            Offset(canvas.width, canvas.height),
            g..strokeWidth = 2,
          );
        case _Guide.top:
          c.drawLine(Offset.zero, Offset(canvas.width, 0), g..strokeWidth = 2);
        case _Guide.bottom:
          c.drawLine(
            Offset(0, canvas.height),
            Offset(canvas.width, canvas.height),
            g..strokeWidth = 2,
          );
      }
    }
  }

  @override
  bool shouldRepaint(_BoxPainter old) => true;
}
