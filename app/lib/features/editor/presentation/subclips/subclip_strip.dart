// "Clip con" strip above the tracks (F-074 1, 5; editor.html part E). Drag on
// an empty place marks a range; drag an edge to resize; tap to select.

import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/engine/engine_api.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../application/editor_controller.dart';
import '../../domain/subclip.dart';
import '../../domain/timeline_geometry.dart';

enum _Drag { none, range, rangeStart, rangeEnd, clipStart, clipEnd }

class SubclipStrip extends StatefulWidget {
  const SubclipStrip({
    super.key,
    required this.state,
    required this.controller,
    required this.viewport,
    required this.snap,
    this.touch = false,
  });

  final EditorState state;
  final EditorController controller;
  final TimelineViewport viewport;

  /// Snapped time, or the same one.
  final int Function(int fl) snap;
  final bool touch;

  @override
  State<SubclipStrip> createState() => _SubclipStripState();
}

class _SubclipStripState extends State<SubclipStrip> {
  _Drag _drag = _Drag.none;
  double _downX = 0;

  /// Fixed end of the drag, and the clip being resized.
  int _anchor = 0;
  Subclip? _clip;
  (int, int)? _live;
  bool _held = false;

  EditorController get _c => widget.controller;
  double _x(int fl) => widget.viewport.xOf(fl);

  void _release() {
    if (_held) _c.releaseDrag();
    _held = false;
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  Subclip? _at(double x) {
    for (final s in widget.state.subclips) {
      if (x >= _x(s.startFl) && x < _x(s.endFl)) return s;
    }
    return null;
  }

  void _start(DragStartDetails d) {
    final slop = widget.touch ? 22.0 : 8.0;
    bool near(int fl) => (_downX - _x(fl)).abs() <= slop;
    final range = widget.state.range;
    _clip = null;
    _live = null;
    if (range != null && (near(range.$1) || near(range.$2))) {
      final atStart =
          (_downX - _x(range.$1)).abs() < (_downX - _x(range.$2)).abs();
      _drag = atStart ? _Drag.rangeStart : _Drag.rangeEnd;
      _anchor = atStart ? range.$2 : range.$1;
      return;
    }
    // The selected child clip first: neighbours share an edge.
    final sel = widget.state.subclip;
    for (final s in [?sel, ...widget.state.subclips]) {
      final start = near(s.startFl), end = near(s.endFl);
      if (!start && !end) continue;
      final atStart =
          start &&
          (!end ||
              (_downX - _x(s.startFl)).abs() < (_downX - _x(s.endFl)).abs());
      _drag = atStart ? _Drag.clipStart : _Drag.clipEnd;
      // The ends of a divided talkshow stay.
      if (s.part &&
          (atStart
              ? s.startFl == 0
              : s.endFl == widget.state.subclips.last.endFl)) {
        continue;
      }
      _anchor = atStart ? s.endFl : s.startFl;
      _clip = s;
      _held = true;
      _c
        ..selectSubclip(s.id)
        ..holdForDrag();
      return;
    }
    if (_at(_downX) != null) {
      _drag = _Drag.none;
      return;
    }
    _drag = _Drag.range;
    _anchor = widget.snap(widget.viewport.flAt(_downX));
  }

  void _update(DragUpdateDetails d) {
    if (_drag == _Drag.none) return;
    final at = widget.snap(widget.viewport.flAt(d.localPosition.dx));
    final clip = _clip;
    if (clip == null) {
      _c.setRange((_anchor, at));
      return;
    }
    const min = Flicks.perSecond;
    var from = 0, end = widget.state.timeline.durationFl;
    if (clip.part) {
      // The neighbour gives the room and keeps a second for itself.
      for (final s in widget.state.subclips) {
        if (s.endFl == clip.startFl) from = s.startFl + min;
        if (s.startFl == clip.endFl) end = s.endFl - min;
      }
    }
    setState(
      () => _live = _drag == _Drag.clipStart
          ? (_c.snapToFrame(at).clamp(from, clip.endFl - min), clip.endFl)
          : (clip.startFl, _c.snapToFrame(at).clamp(clip.startFl + min, end)),
    );
  }

  Future<void> _end() async {
    final clip = _clip, live = _live;
    _drag = _Drag.none;
    _clip = null;
    _release();
    if (clip != null && live != null) {
      if (live != (clip.startFl, clip.endFl)) {
        await _c.resizeSubclip(clip.id, live.$1, live.$2);
      }
      if (mounted) setState(() => _live = null);
    }
  }

  void _cancel() {
    _release();
    setState(() {
      _drag = _Drag.none;
      _clip = null;
      _live = null;
    });
  }

  void _tap(TapUpDetails d) {
    final hit = _at(d.localPosition.dx);
    if (hit == null) {
      _c.clearSelection();
      return;
    }
    _c
      ..selectSubclip(hit.id, seek: true)
      ..saveUiState();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    final s = widget.state;
    final range = s.range;
    return LayoutBuilder(
      builder: (context, box) {
        Widget? block(Subclip c) {
          var (start, end) = (c.startFl, c.endFl);
          if ((_clip, _live) case (final moving?, final live?)) {
            if (moving.id == c.id) {
              (start, end) = live;
            } else if (moving.part) {
              if (end == moving.startFl) end = live.$1;
              if (start == moving.endFl) start = live.$2;
            }
          }
          final a = _x(start), b = _x(end);
          if (b < 0 || a > box.maxWidth) return null;
          final selected = c.id == s.subclipId;
          return Positioned(
            key: ValueKey('subclip-${c.id}'),
            left: a,
            width: (b - a).clamp(2.0, double.infinity),
            top: 5,
            bottom: 5,
            child: Container(
              margin: const EdgeInsets.only(right: 1),
              padding: const EdgeInsets.symmetric(horizontal: AcSpace.s2),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: selected ? t.colors.accentSoft : t.colors.surface3,
                borderRadius: BorderRadius.circular(AcRadius.sm),
                border: Border.all(
                  color: selected
                      ? t.colors.accent
                      : switch (c.status) {
                          SubclipStatus.failed => t.colors.danger,
                          SubclipStatus.modified => t.colors.warning,
                          SubclipStatus.exported => t.colors.success,
                          SubclipStatus.never => t.colors.borderStrong,
                        },
                  width: selected ? 2 : 1,
                ),
              ),
              child: b - a < 28
                  ? null
                  : Text(
                      c.titleText.isEmpty
                          ? c.shownCode
                          : '${c.shownCode} · ${c.titleText}',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: t.text.caption.copyWith(color: t.colors.text1),
                    ),
            ),
          );
        }

        return MouseRegion(
          cursor: SystemMouseCursors.text,
          child: GestureDetector(
            key: const ValueKey('subclip-strip'),
            behavior: HitTestBehavior.opaque,
            onTapUp: _tap,
            onHorizontalDragDown: (d) => _downX = d.localPosition.dx,
            onHorizontalDragStart: _start,
            onHorizontalDragUpdate: _update,
            onHorizontalDragEnd: (_) => _end(),
            onHorizontalDragCancel: _cancel,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: t.colors.surface1,
                border: Border(bottom: BorderSide(color: t.colors.border)),
              ),
              child: Stack(
                clipBehavior: Clip.hardEdge,
                fit: StackFit.expand,
                children: [
                  if (s.subclips.isEmpty &&
                      range == null &&
                      s.timeline.clipCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: AcSpace.s4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          l.subclipStripHint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.text.caption.copyWith(color: t.colors.text3),
                        ),
                      ),
                    ),
                  for (final c in s.subclips) ?block(c),
                  if (range != null)
                    RangeOverlay(viewport: widget.viewport, range: range),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The marked range: light fill between two dashed edges. For a [Stack].
class RangeOverlay extends StatelessWidget {
  const RangeOverlay({super.key, required this.viewport, required this.range});

  final TimelineViewport viewport;
  final (int, int) range;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: IgnorePointer(
      child: CustomPaint(
        painter: _RangePainter(
          viewport.xOf(range.$1),
          viewport.xOf(range.$2),
          context.ac.colors.accent,
        ),
      ),
    ),
  );
}

class _RangePainter extends CustomPainter {
  const _RangePainter(this.a, this.b, this.color);

  final double a;
  final double b;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(
        Rect.fromLTRB(a, 0, b, size.height),
        Paint()..color = color.withValues(alpha: 0.12),
      );
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    for (final x in [a, b]) {
      if (x < 0 || x > size.width) continue;
      for (var y = 0.0; y < size.height; y += 7) {
        canvas.drawLine(Offset(x, y), Offset(x, y + 4), p);
      }
    }
  }

  @override
  bool shouldRepaint(_RangePainter o) =>
      o.a != a || o.b != b || o.color != color;
}
