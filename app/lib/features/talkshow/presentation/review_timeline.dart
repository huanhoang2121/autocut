// Lower part of the review: the whole live, the detail tier and the two edge
// loupes (talkshow-auto.html A3-10..11, C10). Everything is drawn from what
// the engine measured; times are source times.

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/presentation/inspector/inspector_fields.dart'
    show formatDecimal;
import '../application/review_controller.dart';
import '../application/talkshow_controller.dart';
import '../domain/heard.dart';
import '../domain/review.dart';
import '../domain/times.dart';
import 'talkshow_text.dart';

/// Maps a span of the source onto a width.
class SpanScale {
  const SpanScale(this.span, this.width);

  final SourceSpan span;
  final double width;

  double x(int fl) =>
      span.lengthFl == 0 ? 0 : (fl - span.startFl) / span.lengthFl * width;
  int at(double x) =>
      span.startFl + (width <= 0 ? 0 : (x / width * span.lengthFl).round());
}

class ReviewTimeline extends ConsumerWidget {
  const ReviewTimeline({
    super.key,
    required this.id,
    required this.onOpen,
    required this.onSeek,
    required this.onHear,
    required this.onAgain,
    required this.onCut,
    this.singleLoupe = false,
  });

  final String id;
  final ValueChanged<String> onOpen;
  final ValueChanged<int> onSeek;
  final ValueChanged<ClipEdge> onHear;

  /// The stored analysis is gone: run it again.
  final VoidCallback onAgain;
  final VoidCallback onCut;

  /// Narrow windows show one loupe at a time.
  final bool singleLoupe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final ui = ref.watch(reviewUiProvider(id));
    final uiCtrl = ref.read(reviewUiProvider(id).notifier);
    final ctrl = ref.read(reviewControllerProvider(id).notifier);
    final (review, clip, snap, edge) = ref.watch(
      reviewControllerProvider(id)
          .select((s) => (s.review, s.current, s.snap, s.edge)),
    );
    final fp =
        ref.watch(
          talkshowControllerProvider.select((s) => s[id]?.fingerprint),
        ) ??
        '';
    final heard = ref.watch(
      heardWindowProvider((fp, windowAround(ui.view, review.durationFl))),
    );
    final gone = switch (heard.error) {
      EngineException(message: 'not_analyzed') => true,
      _ => false,
    };
    final overview = ref.watch(liveOverviewProvider(fp)).value;
    final talk = review.talk;

    return AcPanel(
      border: const AcBorderSides(top: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 32,
            child: Row(
              children: [
                const SizedBox(width: AcSpace.s4),
                Expanded(
                  child: Tooltip(
                    message: review.warnings.contains('no_talk_layout')
                        ? l.tsNoTalk
                        : l.tsTalkRangeNote,
                    child: Text(
                      talk == null
                          ? l.tsWholeLive
                          : l.tsTalkRange(
                              hmsText(talk.startFl),
                              hmsText(talk.endFl),
                            ),
                      key: const ValueKey('rv-talk'),
                      overflow: TextOverflow.ellipsis,
                      style: t.text.caption.copyWith(color: t.colors.text2),
                    ),
                  ),
                ),
                if (ui.range != null && clip != null)
                  TextButton.icon(
                    key: const ValueKey('rv-cut'),
                    onPressed: onCut,
                    icon: const Icon(Icons.content_cut, size: 14),
                    label: Text(l.tsCutDo),
                  ),
                AcIconButton(
                  key: const ValueKey('rv-snap'),
                  icon: Icons.join_inner,
                  tooltip: l.tsSnap,
                  selected: snap,
                  onPressed: () => ctrl.setSnap(!snap),
                ),
                AcIconButton(
                  icon: Icons.zoom_out,
                  tooltip: l.tsZoomOut,
                  onPressed: () =>
                      uiCtrl.zoom(1.5, ui.view.startFl + ui.view.lengthFl ~/ 2),
                ),
                AcIconButton(
                  icon: Icons.zoom_in,
                  tooltip: l.tsZoomIn,
                  onPressed: () => uiCtrl.zoom(
                    1 / 1.5,
                    ui.view.startFl + ui.view.lengthFl ~/ 2,
                  ),
                ),
                AcIconButton(
                  key: const ValueKey('rv-fit'),
                  icon: Icons.fit_screen_outlined,
                  tooltip: l.tsZoomClip,
                  onPressed: clip == null ? null : () => uiCtrl.fit(clip),
                ),
                const SizedBox(width: AcSpace.s3),
              ],
            ),
          ),
          SizedBox(
            height: 64,
            child: _OverviewTier(
              id: id,
              review: review,
              overview: overview,
              view: ui.view,
              onOpen: onOpen,
              onSeek: onSeek,
            ),
          ),
          Expanded(
            flex: 5,
            child: gone
                ? Padding(
                    padding: const EdgeInsets.all(AcSpace.s4),
                    child: AcNoteBox(
                      l.tsGone,
                      color: t.colors.warning,
                      action: TextButton(
                        key: const ValueKey('rv-again'),
                        onPressed: onAgain,
                        child: Text(l.tsAgain),
                      ),
                    ),
                  )
                : _DetailTier(id: id, heard: heard.value, onSeek: onSeek),
          ),
          if (clip != null && !gone)
            Expanded(
              flex: singleLoupe ? 7 : 4,
              child: singleLoupe
                  ? Column(
                      children: [
                        SegmentedButton<ClipEdge>(
                          key: const ValueKey('rv-loupe-edge'),
                          showSelectedIcon: false,
                          style: SegmentedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          segments: [
                            ButtonSegment(
                              value: ClipEdge.start,
                              label: Text(l.tsEdgeStart),
                            ),
                            ButtonSegment(
                              value: ClipEdge.end,
                              label: Text(l.tsEdgeEnd),
                            ),
                          ],
                          selected: {edge},
                          onSelectionChanged: (s) => ctrl.switchEdge(s.first),
                        ),
                        Expanded(
                          child: EdgeLoupe(
                            key: ValueKey('loupe-${edge.name}'),
                            id: id,
                            fingerprint: fp,
                            clip: clip,
                            edge: edge,
                            onHear: () => onHear(edge),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        for (final e in ClipEdge.values)
                          Expanded(
                            child: EdgeLoupe(
                              key: ValueKey('loupe-${e.name}'),
                              id: id,
                              fingerprint: fp,
                              clip: clip,
                              edge: e,
                              onHear: () => onHear(e),
                            ),
                          ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- whole live

class _OverviewTier extends ConsumerStatefulWidget {
  const _OverviewTier({
    required this.id,
    required this.review,
    required this.overview,
    required this.view,
    required this.onOpen,
    required this.onSeek,
  });

  final String id;
  final Review review;
  final TalkshowOverview? overview;
  final SourceSpan view;
  final ValueChanged<String> onOpen;
  final ValueChanged<int> onSeek;

  @override
  ConsumerState<_OverviewTier> createState() => _OverviewTierState();
}

class _OverviewTierState extends ConsumerState<_OverviewTier> {
  static const _grab = 8.0;

  /// The bracket being dragged.
  ClipEdge? _drag;

  void _tap(double x, SpanScale scale) {
    ReviewClip? best;
    for (final c in widget.review.clips) {
      if (c.list == ProposalList.dropped) continue;
      final a = scale.x(c.startFl), b = scale.x(c.endFl);
      final d = x < a ? a - x : (x > b ? x - b : 0.0);
      if (d > 4) continue;
      if (best == null || (scale.x(best.startFl) - x).abs() > (a - x).abs()) {
        best = c;
      }
    }
    if (best != null) return widget.onOpen(best.id);
    final fl = scale.at(x);
    ref.read(reviewUiProvider(widget.id).notifier).centerOn(fl);
    widget.onSeek(fl);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    final ctrl = ref.read(reviewControllerProvider(widget.id).notifier);
    final r = widget.review;
    return LayoutBuilder(
      builder: (context, box) {
        final scale = SpanScale(SourceSpan(0, r.durationFl), box.maxWidth);
        return GestureDetector(
          key: const ValueKey('rv-overview'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _tap(d.localPosition.dx, scale),
          onHorizontalDragDown: (d) {
            final talk = r.talk;
            _drag = null;
            if (talk == null) return;
            final x = d.localPosition.dx;
            if ((x - scale.x(talk.startFl)).abs() < _grab) {
              _drag = ClipEdge.start;
            } else if ((x - scale.x(talk.endFl)).abs() < _grab) {
              _drag = ClipEdge.end;
            }
          },
          onHorizontalDragStart: (_) {
            if (_drag != null) ctrl.beginGesture();
          },
          onHorizontalDragUpdate: (d) {
            final fl = scale.at(d.localPosition.dx);
            final talk = r.talk;
            if (_drag == null || talk == null) {
              ref.read(reviewUiProvider(widget.id).notifier).centerOn(fl);
              return;
            }
            ctrl.apply(
              (x) => x.setTalk(
                _drag == ClipEdge.start
                    ? SourceSpan(fl, talk.endFl)
                    : SourceSpan(talk.startFl, fl),
              ),
            );
          },
          onHorizontalDragEnd: (_) {
            _drag = null;
            ctrl.endGesture();
          },
          child: CustomPaint(
            size: Size.infinite,
            painter: _OverviewPainter(
              review: r,
              overview: widget.overview,
              view: widget.view,
              currentId: ref.watch(
                reviewControllerProvider(widget.id).select((s) => s.currentId),
              ),
              colors: t.colors,
              talkLabel: l.tsTalk,
              otherLabel: l.tsGame,
              labelStyle: t.text.caption.copyWith(
                fontSize: 10,
                color: t.colors.text3,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _OverviewPainter extends CustomPainter {
  _OverviewPainter({
    required this.review,
    required this.overview,
    required this.view,
    required this.currentId,
    required this.colors,
    required this.talkLabel,
    required this.otherLabel,
    required this.labelStyle,
  });

  final Review review;
  final TalkshowOverview? overview;
  final SourceSpan view;
  final String? currentId;
  final AcColors colors;
  final String talkLabel;
  final String otherLabel;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = SpanScale(SourceSpan(0, review.durationFl), size.width);
    final band = Rect.fromLTWH(0, 14, size.width, size.height - 20);
    final paint = Paint();
    canvas.drawRect(band, paint..color = colors.surface2);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final s in review.sections) {
      final r = Rect.fromLTRB(
        scale.x(s.span.startFl),
        band.top,
        scale.x(s.span.endFl),
        band.bottom,
      );
      if (s.isTalk) {
        canvas
          ..drawRect(r, paint..color = colors.info.withValues(alpha: 0.18))
          ..drawRect(
            Rect.fromLTWH(r.left, r.top, r.width, 2),
            paint..color = colors.info,
          );
      } else {
        _hatch(canvas, r, colors.text3.withValues(alpha: 0.5));
      }
      // A live may go in and out of talking: every part says what it is.
      if (r.width > 60) {
        _text(
          canvas,
          s.isTalk ? talkLabel : otherLabel,
          // On the right: marks of the open proposal are mostly on the left.
          Offset(r.right - 4, 0),
          labelStyle,
          toRight: true,
          maxWidth: r.width - 8,
        );
      }
    }
    if (overview?.db case final db? when db.isNotEmpty) {
      final wave = Paint()
        ..color = colors.waveform.withValues(alpha: 0.5)
        ..strokeWidth = 1;
      for (var x = 0.0; x < size.width; x++) {
        final v =
            db[(x / size.width * db.length).floor().clamp(0, db.length - 1)];
        final h = _level(v) * band.height * 0.8;
        canvas.drawLine(
          Offset(x, band.bottom - h),
          Offset(x, band.bottom),
          wave,
        );
      }
    }
    for (final c in review.clips) {
      final dropped = c.list == ProposalList.dropped;
      final a = scale.x(c.startFl);
      final w = math.max(2.0, scale.x(c.endFl) - a);
      final r = dropped
          ? Rect.fromLTWH(a, band.bottom - 6, w, 6)
          : Rect.fromLTWH(a, band.top + 4, w, band.height - 8);
      if (dropped || c.selected) {
        paint
          ..style = PaintingStyle.fill
          ..color = dropped ? colors.text3 : colors.accent;
      } else {
        paint
          ..style = PaintingStyle.stroke
          ..color = c.list == ProposalList.short ? colors.text2 : colors.accent;
      }
      canvas.drawRect(r, paint);
      paint.style = PaintingStyle.fill;
      if (c.id == currentId) {
        canvas.drawPath(
          Path()
            ..moveTo(a + w / 2 - 4, 6)
            ..lineTo(a + w / 2 + 4, 6)
            ..lineTo(a + w / 2, 12)
            ..close(),
          paint..color = colors.text1,
        );
      }
    }
    if (review.talk case final talk?) {
      final p = Paint()
        ..color = colors.text1
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      for (final (x, d) in [
        (scale.x(talk.startFl).clamp(1.0, size.width - 1), 5.0),
        (scale.x(talk.endFl).clamp(1.0, size.width - 1), -5.0),
      ]) {
        canvas.drawPath(
          Path()
            ..moveTo(x + d, band.top - 2)
            ..lineTo(x, band.top - 2)
            ..lineTo(x, band.bottom + 2)
            ..lineTo(x + d, band.bottom + 2),
          p,
        );
      }
    }
    canvas
      ..drawRect(
        Rect.fromLTRB(
          scale.x(view.startFl),
          band.top - 1,
          math.max(scale.x(view.endFl), scale.x(view.startFl) + 3),
          band.bottom + 1,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.white,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_OverviewPainter o) =>
      o.review != review ||
      o.overview != overview ||
      o.view != view ||
      o.currentId != currentId ||
      o.colors != colors;
}

/// −60…−12 dB as 0…1.
double _level(double db) => ((db + 60) / 48).clamp(0.02, 1);

void _hatch(Canvas canvas, Rect r, Color color) {
  canvas
    ..save()
    ..clipRect(r);
  final p = Paint()
    ..color = color
    ..strokeWidth = 1;
  // Only what is on screen: a long cut may reach far outside.
  final clip = canvas.getLocalClipBounds();
  final from = math.max(r.left, clip.left) - r.height;
  for (var x = from; x < math.min(r.right, clip.right); x += 7) {
    canvas.drawLine(Offset(x, r.bottom), Offset(x + r.height, r.top), p);
  }
  canvas.restore();
}

/// Loudness between two times, one bar per pixel.
void _wave(
  Canvas canvas,
  TalkshowWindow w,
  SpanScale scale,
  Rect area,
  Color color,
) {
  if (w.loudStepFl <= 0 || w.db.isEmpty) return;
  final p = Paint()
    ..color = color
    ..strokeWidth = 1;
  int index(double x) => ((scale.at(x) - w.loudStartFl) / w.loudStepFl).floor();
  for (var x = 0.0; x < scale.width; x++) {
    final a = index(x);
    final b = math.max(a + 1, index(x + 1));
    if (b <= 0 || a >= w.db.length) continue;
    var loud = -120.0;
    for (var i = math.max(0, a); i < math.min(b, w.db.length); i++) {
      loud = math.max(loud, w.db[i]);
    }
    final h = _level(loud) * area.height / 2;
    canvas.drawLine(
      Offset(area.left + x, area.center.dy - h),
      Offset(area.left + x, area.center.dy + h),
      p,
    );
  }
}

void _text(
  Canvas canvas,
  String text,
  Offset at,
  TextStyle style, {
  double maxWidth = double.infinity,
  bool toRight = false,
}) {
  final p = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);
  p
    ..paint(canvas, toRight ? at - Offset(p.width, 0) : at)
    ..dispose();
}

// ----------------------------------------------------------------- detail

enum _Grab { start, end, range }

class _DetailTier extends ConsumerStatefulWidget {
  const _DetailTier({
    required this.id,
    required this.heard,
    required this.onSeek,
  });

  final String id;
  final TalkshowWindow? heard;
  final ValueChanged<int> onSeek;

  @override
  ConsumerState<_DetailTier> createState() => _DetailTierState();
}

class _DetailTierState extends ConsumerState<_DetailTier> {
  static const _handle = 8.0;

  _Grab? _grab;
  int _from = 0;

  /// The last picture that was read stays until the next one is there.
  TalkshowWindow? _heard;

  ReviewController get _ctrl =>
      ref.read(reviewControllerProvider(widget.id).notifier);
  ReviewUiController get _ui => ref.read(reviewUiProvider(widget.id).notifier);

  void _down(double x, SpanScale scale, ReviewClip? c) {
    _from = scale.at(x);
    _grab = _Grab.range;
    if (c == null) return;
    final a = (x - scale.x(c.startFl)).abs();
    final b = (x - scale.x(c.endFl)).abs();
    if (math.min(a, b) <= _handle) _grab = a <= b ? _Grab.start : _Grab.end;
  }

  void _move(double x, SpanScale scale, ReviewClip? c) {
    final fl = scale.at(x.clamp(0, scale.width));
    if (_grab == _Grab.range) {
      final a = math.min(_from, fl), b = math.max(_from, fl);
      if (b - a >= minCutFl) _ui.setRange(SourceSpan(a, b));
      return;
    }
    if (c == null || _grab == null) return;
    final start = _grab == _Grab.start;
    final snap =
        ref.read(reviewControllerProvider(widget.id)).snap &&
        !HardwareKeyboard.instance.isAltPressed;
    _ctrl.moveEdge(
      c.id,
      start ? ClipEdge.start : ClipEdge.end,
      snap ? snapToWord(_heard?.words ?? const [], fl, start: start) : fl,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    final s = ref.watch(reviewControllerProvider(widget.id));
    final ui = ref.watch(reviewUiProvider(widget.id));
    _heard = widget.heard ?? _heard;
    final c = s.current;
    return LayoutBuilder(
      builder: (context, box) {
        final scale = SpanScale(ui.view, box.maxWidth);
        return Listener(
          onPointerSignal: (e) {
            if (e is! PointerScrollEvent) return;
            GestureBinding.instance.pointerSignalResolver.register(e, (_) {
              final keys = HardwareKeyboard.instance;
              if (keys.isControlPressed || keys.isMetaPressed) {
                _ui.zoom(
                  e.scrollDelta.dy > 0 ? 1.2 : 1 / 1.2,
                  scale.at(e.localPosition.dx),
                );
              } else {
                final d = e.scrollDelta.dx + e.scrollDelta.dy;
                _ui.scroll((d / box.maxWidth * ui.view.lengthFl).round());
              }
            });
          },
          child: GestureDetector(
            key: const ValueKey('rv-tier'),
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onTapUp: (d) {
              final fl = scale.at(d.localPosition.dx);
              final cut = c?.cuts.where((x) => x.span.holds(fl)).firstOrNull;
              _ui.setRange(cut?.span);
              widget.onSeek(fl);
            },
            onHorizontalDragDown: (d) => _down(d.localPosition.dx, scale, c),
            onHorizontalDragStart: (_) {
              if (_grab != _Grab.range) _ctrl.beginGesture();
              _ctrl.switchEdge(switch (_grab) {
                _Grab.start => ClipEdge.start,
                _Grab.end => ClipEdge.end,
                _ => s.edge,
              });
            },
            onHorizontalDragUpdate: (d) => _move(d.localPosition.dx, scale, c),
            onHorizontalDragEnd: (_) {
              if (_grab != _Grab.range) _ctrl.endGesture();
              _grab = null;
            },
            child: ClipRect(
              child: CustomPaint(
                size: Size.infinite,
                painter: _DetailPainter(
                  state: s,
                  ui: ui,
                  heard: _heard,
                  tokens: t,
                  cutLabel: (x) => cutText(l, x.reason),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DetailPainter extends CustomPainter {
  _DetailPainter({
    required this.state,
    required this.ui,
    required this.heard,
    required this.tokens,
    required this.cutLabel,
  });

  final ReviewState state;
  final ReviewUi ui;
  final TalkshowWindow? heard;
  final AcTokens tokens;
  final String Function(TalkshowCut c) cutLabel;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = tokens.colors;
    final scale = SpanScale(ui.view, size.width);
    const ruler = 16.0, wordsH = 20.0;
    final area = Rect.fromLTRB(0, ruler, size.width, size.height - wordsH);
    final small = tokens.text.caption.copyWith(
      fontSize: 10,
      color: colors.text3,
    );
    canvas.drawRect(area, Paint()..color = colors.surface2);

    // Ruler.
    const steps = [1, 2, 5, 10, 15, 30, 60, 120];
    final perSecond = size.width / Flicks.toSeconds(ui.view.lengthFl);
    final step = steps.firstWhere(
      (s) => s * perSecond >= 70,
      orElse: () => 120,
    );
    final stepFl = step * Flicks.perSecond;
    for (
      var fl = (ui.view.startFl / stepFl).ceil() * stepFl;
      fl < ui.view.endFl;
      fl += stepFl
    ) {
      final x = scale.x(fl);
      canvas.drawLine(
        Offset(x, ruler - 4),
        Offset(x, ruler),
        Paint()..color = colors.text3,
      );
      _text(canvas, hmsText(fl), Offset(x + 3, 1), small);
    }

    if (heard case final h?) _wave(canvas, h, scale, area, colors.waveform);

    final c = state.current;
    final dark = Paint()..color = colors.bg.withValues(alpha: 0.6);
    if (c != null) {
      final a = scale.x(c.startFl), b = scale.x(c.endFl);
      canvas
        ..drawRect(Rect.fromLTRB(0, area.top, a, area.bottom), dark)
        ..drawRect(Rect.fromLTRB(b, area.top, size.width, area.bottom), dark);
      for (final x in c.cuts) {
        final r = Rect.fromLTRB(
          scale.x(x.startFl),
          area.top,
          scale.x(x.endFl),
          area.bottom,
        );
        canvas.drawRect(r, dark);
        _hatch(canvas, r, colors.warning.withValues(alpha: 0.6));
        if (r.width > 40) {
          _text(
            canvas,
            cutLabel(x),
            r.topLeft + const Offset(3, 1),
            small.copyWith(color: colors.warning),
            maxWidth: r.width - 6,
          );
        }
      }
      final frame = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = colors.accent;
      canvas.drawRect(Rect.fromLTRB(a, area.top, b, area.bottom), frame);
      for (final (x, on) in [
        (a, state.edge == ClipEdge.start),
        (b, state.edge == ClipEdge.end),
      ]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(x, area.center.dy),
              width: on ? 7 : 5,
              height: area.height * 0.6,
            ),
            const Radius.circular(3),
          ),
          Paint()..color = on ? colors.accent : colors.text2,
        );
      }
    }
    for (final m in [state.markIn, state.markOut]) {
      if (m == null) continue;
      canvas.drawLine(
        Offset(scale.x(m), area.top),
        Offset(scale.x(m), area.bottom),
        Paint()
          ..color = colors.accent
          ..strokeWidth = 2,
      );
    }
    if (ui.range case final r?) {
      canvas.drawRect(
        Rect.fromLTRB(
          scale.x(r.startFl),
          area.top,
          scale.x(r.endFl),
          area.bottom,
        ),
        Paint()..color = colors.info.withValues(alpha: 0.3),
      );
    }

    // Words, as many as fit.
    var free = 0.0;
    for (final w in heard?.words ?? const <HeardWord>[]) {
      final x = scale.x(w.startFl);
      if (x < free || x > size.width) continue;
      final out =
          c != null &&
          (w.startFl < c.startFl ||
              w.endFl > c.endFl ||
              c.cuts.any((k) => k.span.holds(w.startFl)));
      final p = TextPainter(
        text: TextSpan(
          text: w.text,
          style: small.copyWith(
            color: out ? colors.text3 : colors.text1,
            fontStyle: out ? FontStyle.italic : null,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      p.paint(canvas, Offset(x, area.bottom + 3));
      free = x + p.width + 4;
      p.dispose();
    }

    final x = scale.x(state.playheadFl);
    if (x >= 0 && x <= size.width) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = colors.text1
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(_DetailPainter o) =>
      o.state != state || o.ui != ui || o.heard != heard || o.tokens != tokens;
}

// ----------------------------------------------------------------- loupes

/// Three seconds on both sides of an edge, word by word: where one sees that
/// nothing is cut off.
class EdgeLoupe extends ConsumerStatefulWidget {
  const EdgeLoupe({
    super.key,
    required this.id,
    required this.fingerprint,
    required this.clip,
    required this.edge,
    required this.onHear,
  });

  static const halfFl = 3 * Flicks.perSecond;

  final String id;
  final String fingerprint;
  final ReviewClip clip;
  final ClipEdge edge;
  final VoidCallback onHear;

  @override
  ConsumerState<EdgeLoupe> createState() => _EdgeLoupeState();
}

class _EdgeLoupeState extends ConsumerState<EdgeLoupe> {
  /// Middle of the view while the edge is dragged: it must not run away.
  int? _held;

  bool get _start => widget.edge == ClipEdge.start;
  int get _fl => _start ? widget.clip.startFl : widget.clip.endFl;
  ReviewController get _ctrl =>
      ref.read(reviewControllerProvider(widget.id).notifier);

  void _set(int fl) => _ctrl.moveEdge(widget.clip.id, widget.edge, fl);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final review = ref.watch(
      reviewControllerProvider(widget.id).select((s) => s.review),
    );
    final active =
        ref.watch(reviewControllerProvider(widget.id).select((s) => s.edge)) ==
        widget.edge;
    final middle = _held ?? _fl;
    final view = SourceSpan(
      middle - EdgeLoupe.halfFl,
      middle + EdgeLoupe.halfFl,
    );
    final heard = ref
        .watch(
          heardWindowProvider((
            widget.fingerprint,
            windowAround(view, review.durationFl),
          )),
        )
        .value;
    final words = heard?.words ?? const <HeardWord>[];
    final near = edgeWords(words, _fl, start: _start);
    String sec(int fl) => formatDecimal(context, Flicks.toSeconds(fl), 2);
    bool close(HeardWord? w) =>
        w != null &&
        (w.startFl - _fl).abs() < 2 * EdgeLoupe.halfFl &&
        (w.endFl - _fl).abs() < 2 * EdgeLoupe.halfFl;

    // What is wrong comes first, with the way out.
    final cut = near.cut;
    final next = near.outside;
    final touches =
        !_start && widget.clip.flags.contains(TalkshowFlags.touchesNext);
    final (String note, String? fix, int to) = cut != null
        ? (
            l.tsCutsWord(cut.text),
            _start ? l.tsMoveBefore(cut.text) : l.tsMoveAfter(cut.text),
            _start ? cut.startFl : cut.endFl,
          )
        : touches && next != null
        ? (l.tsTouches, l.tsMoveBefore(next.text), endBefore(words, next))
        : (
            [
              if (close(near.inside))
                _start
                    ? l.tsPadStart(
                        near.inside!.text,
                        sec(near.inside!.startFl - _fl),
                      )
                    : l.tsPadEnd(
                        near.inside!.text,
                        sec(_fl - near.inside!.endFl),
                      ),
              if (!_start && close(next)) l.tsGapNext(sec(next!.startFl - _fl)),
              if (!close(near.inside) && !close(next) && heard != null)
                l.tsNoWords,
            ].join(' · '),
            null,
            0,
          );
    final bad = cut != null || touches;

    return Container(
      margin: const EdgeInsets.all(AcSpace.s2),
      decoration: BoxDecoration(
        color: t.colors.surface2,
        border: Border.all(color: active ? t.colors.accent : t.colors.border),
        borderRadius: BorderRadius.circular(AcRadius.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: AcSpace.s3),
            child: Row(
              children: [
                Expanded(
                  child: Tooltip(
                    message: note,
                    child: Text(
                      '${_start ? l.tsEdgeStart : l.tsEdgeEnd} '
                      '${hmsMsText(_fl)}${note.isEmpty ? '' : ' · $note'}',
                      key: ValueKey('rv-loupe-note-${widget.edge.name}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.text.caption.copyWith(
                        color: bad ? t.colors.warning : t.colors.text2,
                      ),
                    ),
                  ),
                ),
                if (fix != null)
                  TextButton(
                    key: ValueKey('rv-loupe-fix-${widget.edge.name}'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => _set(to),
                    child: Text(fix, overflow: TextOverflow.ellipsis),
                  ),
                AcIconButton(
                  key: ValueKey('rv-minus-${widget.edge.name}'),
                  icon: Icons.remove,
                  tooltip: l.tsMinus10,
                  shortcut: 'Alt+←',
                  onPressed: () => _ctrl.nudge(-10, widget.edge),
                ),
                AcIconButton(
                  key: ValueKey('rv-plus-${widget.edge.name}'),
                  icon: Icons.add,
                  tooltip: l.tsPlus10,
                  shortcut: 'Alt+→',
                  onPressed: () => _ctrl.nudge(10, widget.edge),
                ),
                AcIconButton(
                  icon: Icons.hearing,
                  tooltip: l.tsHear,
                  shortcut: 'P',
                  onPressed: widget.onHear,
                ),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final scale = SpanScale(view, box.maxWidth);
                return GestureDetector(
                  key: ValueKey('rv-loupe-${widget.edge.name}'),
                  behavior: HitTestBehavior.opaque,
                  dragStartBehavior: DragStartBehavior.down,
                  onTap: () => _ctrl.switchEdge(widget.edge),
                  onHorizontalDragStart: (_) {
                    _held = _fl;
                    _ctrl
                      ..switchEdge(widget.edge)
                      ..beginGesture();
                  },
                  onHorizontalDragUpdate: (d) => _set(
                    _fl + (d.delta.dx / box.maxWidth * view.lengthFl).round(),
                  ),
                  onHorizontalDragEnd: (_) {
                    _ctrl.endGesture();
                    setState(() => _held = null);
                  },
                  child: ClipRect(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _LoupePainter(
                        scale: scale,
                        heard: heard,
                        edgeFl: _fl,
                        start: _start,
                        next: touches ? next : null,
                        tokens: t,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _LoupePainter extends CustomPainter {
  _LoupePainter({
    required this.scale,
    required this.heard,
    required this.edgeFl,
    required this.start,
    required this.next,
    required this.tokens,
  });

  final SpanScale scale;
  final TalkshowWindow? heard;
  final int edgeFl;
  final bool start;

  /// First word of the next question, when the edge is too close to it.
  final HeardWord? next;
  final AcTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = tokens.colors;
    const wordsH = 22.0;
    final area = Rect.fromLTRB(0, 8, size.width, size.height - wordsH);
    final h = heard;
    if (h != null) _wave(canvas, h, scale, area, colors.waveform);
    final x = scale.x(edgeFl);
    canvas.drawRect(
      start
          ? Rect.fromLTRB(0, 0, x, size.height)
          : Rect.fromLTRB(x, 0, size.width, size.height),
      Paint()..color = colors.bg.withValues(alpha: 0.55),
    );
    for (final d in h?.dips ?? const <int>[]) {
      final dx = scale.x(d);
      if (dx < 0 || dx > size.width) continue;
      canvas.drawPath(
        Path()
          ..moveTo(dx - 4, 0)
          ..lineTo(dx + 4, 0)
          ..lineTo(dx, 6)
          ..close(),
        Paint()..color = colors.text2,
      );
    }
    for (final w in h?.words ?? const <HeardWord>[]) {
      final a = scale.x(w.startFl), b = scale.x(w.endFl);
      if (b < 0 || a > size.width) continue;
      final out = start ? w.endFl <= edgeFl : w.startFl >= edgeFl;
      final cut = w.startFl < edgeFl && w.endFl > edgeFl;
      final r = Rect.fromLTRB(a, size.height - wordsH + 2, b, size.height - 2);
      final color = cut || w == next
          ? colors.warning
          : out
          ? colors.text3
          : colors.info;
      _box(canvas, r, color, dashed: cut || w == next);
      _text(
        canvas,
        w.text,
        r.topLeft + const Offset(3, 2),
        tokens.text.caption.copyWith(
          fontSize: 11,
          color: out ? colors.text3 : colors.text1,
        ),
        maxWidth: math.max(8, r.width - 4),
      );
    }
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, size.height),
      Paint()
        ..color = colors.accent
        ..strokeWidth = 2,
    );
  }

  /// Dashes as well as colour: a word that is cut must not be missed.
  static void _box(Canvas c, Rect r, Color color, {required bool dashed}) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke;
    if (!dashed) return c.drawRect(r, p);
    p.strokeWidth = 2;
    for (var x = r.left; x < r.right; x += 6) {
      final e = math.min(x + 3, r.right);
      c
        ..drawLine(Offset(x, r.top), Offset(e, r.top), p)
        ..drawLine(Offset(x, r.bottom), Offset(e, r.bottom), p);
    }
    c
      ..drawLine(r.topLeft, r.bottomLeft, p)
      ..drawLine(r.topRight, r.bottomRight, p);
  }

  @override
  bool shouldRepaint(_LoupePainter o) =>
      o.scale.span != scale.span ||
      o.scale.width != scale.width ||
      o.heard != heard ||
      o.edgeFl != edgeFl ||
      o.next != next ||
      o.tokens != tokens;
}
