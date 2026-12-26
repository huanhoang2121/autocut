// CustomPainters for the timeline (design-system.md 2.2, 7). Everything per
// clip is drawn here (no widget per clip) so 200+ clips stay >= 30 fps:
// only clips inside the visible time range are visited (binary search), the
// waveform is one drawRawPoints call per clip, labels are cached.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/partial_media_chip.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/engine/engine_api.dart';
import '../../application/media_visuals.dart';
import '../../../music/domain/song_loop.dart';
import '../../../music_volume/domain/volume_geometry.dart';
import '../../../music_volume/domain/volume_points.dart';
import '../../../music_region/application/region_ui.dart';
import '../../../music_region/domain/music_region.dart';
import '../../../profanity/domain/mute_region.dart';
import '../../domain/clip_speed.dart';
import '../../domain/timeline_geometry.dart';
import '../../domain/timeline_model.dart';

/// Where a clip is drawn while a drag/trim is in progress.
class ClipPlacement {
  const ClipPlacement({
    required this.trackId,
    required this.startFl,
    required this.durationFl,
    required this.srcInFl,
  });

  final String trackId;
  final int startFl;
  final int durationFl;
  final int srcInFl;
}

/// Transient visual state of a gesture.
class TimelinePreview {
  const TimelinePreview({
    this.placements = const {},
    this.ghosts = const {},
    this.snapFl,
    this.marquee,
    this.mute,
    this.fade,
    this.trim,
    this.volume,
  });

  /// Volume point being dragged: (clip id, point id, floating label).
  final (String, String, String)? volume;

  static const none = TimelinePreview();

  /// Clips drawn at a different place than in the model.
  final Map<String, ClipPlacement> placements;

  /// Clips being dragged: 60% opacity + shadow (8.2 ClipVideo).
  final Set<String> ghosts;
  final int? snapFl;

  /// Marquee rectangle in canvas coordinates.
  final Rect? marquee;

  /// Muted region being resized: (region id, source start, source end).
  final (String, int, int)? mute;

  /// Fades being dragged: (clip id, in, out, start edge, floating label).
  final (String, int, int, bool, String)? fade;

  /// Clip of a partial media being trimmed.
  final TrimPreview? trim;
}

/// `PartialMediaLimit` (F-073 7b): how far a clip can still grow in the part
/// of the media that came with the package. Timeline flicks.
class TrimPreview {
  const TrimPreview({
    required this.clipId,
    required this.atStart,
    required this.fromFl,
    required this.toFl,
    required this.edgeWasFl,
    this.limitLabel,
  });

  final String clipId;

  /// The edge being dragged.
  final bool atStart;

  /// Where the media that is there begins and ends.
  final int fromFl;
  final int toFl;

  /// The dragged edge before the drag.
  final int edgeWasFl;

  /// Set while the edge is held at the end of the media.
  final String? limitLabel;
}

class TimelinePalette {
  TimelinePalette(this.colors, this.brightness);

  final AcColors colors;
  final Brightness brightness;

  Color trackColor(TrackKind k) => switch (k) {
    TrackKind.main => colors.trackMain,
    TrackKind.overlay => colors.trackOverlay,
    TrackKind.audio => colors.trackAudio,
    TrackKind.text => colors.trackText,
    TrackKind.subtitle => colors.trackSubtitle,
  };

  late final Map<TrackKind, Color> _fills = {
    for (final k in TrackKind.values)
      k: colors.clipFill(trackColor(k), brightness),
  };

  Color clipFill(TrackKind k) => _fills[k]!;
}

/// Small LRU of laid-out labels (layout is the expensive part).
class _LabelCache {
  static final Map<String, TextPainter> _cache = {};

  static TextPainter get(String text, TextStyle style) {
    final key = '$text|${style.fontSize}|${style.color?.toARGB32()}';
    final hit = _cache.remove(key);
    if (hit != null) {
      _cache[key] = hit;
      return hit;
    }
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    _cache[key] = tp;
    if (_cache.length > 600) {
      _cache.remove(_cache.keys.first)?.dispose();
    }
    return tp;
  }
}

class TimelineTracksPainter extends CustomPainter {
  TimelineTracksPainter({
    required this.model,
    required this.layout,
    required this.viewport,
    required this.selection,
    required this.playheadFl,
    required this.palette,
    required this.metrics,
    required this.labelStyle,
    required this.visuals,
    this.preview = TimelinePreview.none,
    this.aiTouched = const {},
    this.mutedLabel = 'Muted',
    this.hovered,
    this.touchFades = false,
    this.decimalComma = false,
    this.banned = const {},
    this.bannedLabel = 'Banned',
    this.longerLabel,
    this.gapLabel = '',
    this.regions = const {},
    this.draft,
    this.volumes,
    this.volumePoint,
    this.volumeLabel,
  }) : super(repaint: visuals);

  /// The volume line of music clips (F-071), sampled by the engine.
  final VolumeCurves? volumes;

  /// Selected volume point: (clip id, point id).
  final (String, String)? volumePoint;

  /// "by scene · 9 points".
  final String Function(TimelineClip clip)? volumeLabel;

  /// Thumbnails and waveform peaks (engine or fake).
  final MediaVisuals visuals;

  final TimelineModel model;
  final TrackLayout layout;
  final TimelineViewport viewport;
  final Set<String> selection;

  /// Clips an AI assistant just changed (F-075).
  final Set<String> aiTouched;
  final int playheadFl;
  final TimelinePalette palette;
  final TrackMetrics metrics;
  final TextStyle labelStyle;
  final TimelinePreview preview;

  /// Localised text of the muted chip ("◖✕ Đã tắt tiếng").
  final String mutedLabel;

  /// Clip under the mouse: shows its fade handles like a selected one.
  final String? hovered;

  /// Phones: the trim handles of the selected clip are fade handles (F-021).
  final bool touchFades;
  final bool decimalComma;

  /// Fingerprints of songs that may not be used (F-058).
  final Set<String> banned;
  final String bannedLabel;

  /// "3,5 s longer" for music past the end of the video.
  final String Function(String seconds)? longerLabel;

  /// For a layer that no longer ends with the video (F-031).
  final String gapLabel;

  /// Selected regions (F-055).
  final Set<RegionRef> regions;
  final RegionDraft? draft;

  static const double _barStep = 2.6; // 2 px bar + 0.6 px gap (2.2).

  @override
  void paint(Canvas canvas, Size size) {
    final c = palette.colors;
    visuals.beginTimelineFrame();
    canvas.clipRect(Offset.zero & size);
    final visibleFrom = viewport.flAt(-8);
    final visibleTo = viewport.flAt(size.width + 8);
    final border = Paint()..color = c.border;

    for (final lane in layout.lanes) {
      final top = lane.top - viewport.scrollY;
      if (top > size.height || top + lane.height < 0) continue;
      final laneRect = Rect.fromLTWH(0, top, size.width, lane.height);
      canvas.drawRect(
        laneRect,
        Paint()..color = lane.track.kind == TrackKind.main ? c.surface1 : c.bg,
      );
      canvas.drawRect(
        Rect.fromLTWH(0, top + lane.height - 1, size.width, 1),
        border,
      );
      final clips = lane.track.clips;
      for (
        var i = lane.track.firstEndingAfter(visibleFrom);
        i < clips.length;
        i++
      ) {
        final clip = clips[i];
        if (clip.startFl > visibleTo) break;
        if (preview.placements.containsKey(clip.id)) continue;
        _drawClip(
          canvas,
          size,
          clip,
          lane,
          clip.startFl,
          clip.durationFl,
          clip.srcInFl,
          ghost: false,
        );
      }
    }

    // Clips with a preview placement (dragged / trimmed / rippled).
    for (final entry in preview.placements.entries) {
      final clip = model.clipById(entry.key);
      final place = entry.value;
      final lane = layout.laneOf(place.trackId);
      if (clip == null || lane == null) continue;
      _drawClip(
        canvas,
        size,
        clip,
        lane,
        place.startFl,
        place.durationFl,
        place.srcInFl,
        ghost: preview.ghosts.contains(clip.id),
      );
    }

    _drawDraft(canvas);
    if (preview.trim case final trim?) _drawTrim(canvas, size, trim);

    // Snap guide: 1 px accent line + 6 px diamond (7.3).
    final snap = preview.snapFl;
    if (snap != null) {
      final x = viewport.xOf(snap);
      canvas.drawRect(
        Rect.fromLTWH(x - 0.5, 0, 1, size.height),
        Paint()..color = c.accent,
      );
      final d = Path()
        ..moveTo(x, 0)
        ..lineTo(x + 3, 3)
        ..lineTo(x, 6)
        ..lineTo(x - 3, 3)
        ..close();
      canvas.drawPath(d, Paint()..color = c.accent);
    }

    final m = preview.marquee;
    if (m != null) {
      canvas.drawRect(m, Paint()..color = c.accentSoft);
      canvas.drawRect(
        m,
        Paint()
          ..color = c.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }

    // Playhead.
    final px = viewport.xOf(playheadFl);
    if (px >= -1 && px <= size.width + 1) {
      canvas.drawRect(
        Rect.fromLTWH(px - 1, 0, 2, size.height),
        Paint()..color = c.accent,
      );
    }
  }

  void _drawClip(
    Canvas canvas,
    Size size,
    TimelineClip clip,
    TrackLane lane,
    int startFl,
    int durationFl,
    int srcInFl, {
    required bool ghost,
  }) {
    final c = palette.colors;
    final x0 = viewport.xOf(startFl);
    final x1 = viewport.xOf(startFl + durationFl);
    if (x1 < -4 || x0 > size.width + 4) return;
    final top = lane.top - viewport.scrollY + 1;
    final bottom = lane.top - viewport.scrollY + lane.height - 2;
    // Clamp huge rects to the view (zoomed-in long clips).
    final rect = Rect.fromLTRB(
      math.max(x0, -4),
      top,
      math.min(x1, size.width + 4),
      bottom,
    );
    if (rect.width <= 0) return;
    final kind = lane.track.kind;
    final trackColor = palette.trackColor(kind);
    final rrect = RRect.fromRectAndRadius(
      rect,
      const Radius.circular(AcRadius.xs),
    );

    // Muted clip: whole clip at 75% (clip-inspector.html note 12).
    final dimmed = !ghost && clip.hasAudio && clip.muted;
    if (ghost) {
      canvas.saveLayer(
        rect.inflate(8),
        Paint()..color = const Color(0x99000000), // 60% opacity
      );
      canvas.drawShadow(Path()..addRRect(rrect), Colors.black, 4, false);
    } else if (dimmed) {
      canvas.saveLayer(
        rect.inflate(2),
        Paint()..color = const Color(0xBF000000),
      );
    }
    canvas.drawRRect(rrect, Paint()..color = palette.clipFill(kind));

    canvas.save();
    canvas.clipRRect(rrect);
    final media = VisualMedia.ofClip(clip);
    final pps = viewport.pxPerSecond;
    final srcInS = Flicks.toSeconds(srcInFl);
    final speed = clip.speed;
    final dragged = preview.fade?.$1 == clip.id ? preview.fade : null;
    final (fadeIn, fadeOut) = dragged == null
        ? clip.fadesWithin(durationFl)
        : (dragged.$2, dragged.$3);
    final fadeInW = viewport.widthOf(fadeIn);
    final fadeOutW = viewport.widthOf(fadeOut);
    double fadeAt(double x) => math.min(
      fadeInW <= 0 ? 1 : ((x - x0) / fadeInW).clamp(0.0, 1.0),
      fadeOutW <= 0 ? 1 : ((x1 - x) / fadeOutW).clamp(0.0, 1.0),
    );

    var waveTop = top + 2;
    if (clip.hasVideo &&
        (kind == TrackKind.main || kind == TrackKind.overlay)) {
      final thumbH = kind == TrackKind.main
          ? metrics.mainThumb
          : rect.height - 2;
      final tileW = math.max(thumbH * 16 / 9, 24.0);
      final first = math.max(0, ((rect.left - x0) / tileW).floor());
      final paint = Paint();
      final imagePaint = Paint()..filterQuality = FilterQuality.low;
      final tileS = tileW / pps * speed; // source seconds
      for (var i = first; ; i++) {
        final tx = x0 + i * tileW;
        if (tx > rect.right) break;
        final tSrc = srcInS + (i + 0.5) * tileS;
        final tile = Rect.fromLTWH(tx, top + 2, tileW - 1, thumbH - 2);
        final image = visuals.thumbnail(media, tSrc, tileSeconds: tileS);
        if (image != null) {
          // Cover: centre-crop the picture to the tile aspect.
          final iw = image.width.toDouble();
          final ih = image.height.toDouble();
          final scale = math.max(tile.width / iw, tile.height / ih);
          final sw = tile.width / scale;
          final sh = tile.height / scale;
          canvas.drawImageRect(
            image,
            Rect.fromLTWH((iw - sw) / 2, (ih - sh) / 2, sw, sh),
            tile,
            imagePaint,
          );
        } else {
          paint.color =
              visuals.placeholder(media, tSrc, palette.brightness) ??
              c.surface2;
          canvas.drawRect(tile, paint);
        }
      }
      waveTop = top + thumbH;
    }

    // Waveform: symmetric bars, one drawRawPoints per clip (2.2).
    final waveBottom = bottom - 1;
    if (clip.hasAudio && waveBottom - waveTop > 8) {
      final mid = (waveTop + waveBottom) / 2;
      final half = (waveBottom - waveTop) / 2 - 1;
      final gain = clip.muted || lane.track.muted
          ? 0.0
          : clip.volume.clamp(0.0, 4.0);
      final from = math.max(rect.left, 0.0);
      final to = math.min(rect.right, size.width);
      // Align bars to the timeline so they don't shimmer while scrolling.
      final startX = from - ((from - x0) % _barStep);
      final count = ((to - startX) / _barStep).ceil();
      final peaks = count > 0
          ? _peaks(
              clip,
              media,
              srcInS + (startX - x0) / pps * speed,
              _barStep / pps * speed,
              count,
            )
          : null;
      if (peaks != null) {
        final pts = Float32List(count * 4);
        var n = 0;
        var b = 0;
        for (var x = startX; x < to && b < count; x += _barStep, b++) {
          final peak = peaks[b];
          // Not generated yet: thin centre line only.
          final h = gain == 0 || peak < 0
              ? 0.5
              : math.max(
                  0.5,
                  half * math.min(1.0, peak * gain * fadeAt(x + 1)),
                );
          if (n + 4 > pts.length) break;
          pts[n++] = x + 1;
          pts[n++] = mid - h;
          pts[n++] = x + 1;
          pts[n++] = mid + h;
        }
        canvas.drawRawPoints(
          ui.PointMode.lines,
          Float32List.sublistView(pts, 0, n),
          Paint()
            ..color = gain == 0
                ? palette.colors.text3
                : clip.isMusic && clip.volumeKf != null
                ? palette.colors.waveform.withValues(alpha: 0.35)
                : palette.colors.waveform
            ..strokeWidth = 2,
        );
      }
    }

    // Where a looping song starts over (F-018 10).
    if (clip.loop && waveBottom - waveTop > 8) {
      final every = viewport.widthOf(
        clip.toLine(loopPeriodFl(clip.srcDurationFl)),
      );
      final line = Paint()
        ..color = c.text1.withValues(alpha: 0.7)
        ..strokeWidth = 1;
      final to = srcInFl + clip.toSource(durationFl);
      if (every >= 4) {
        for (final v in loopMarks(clip.srcDurationFl, srcInFl, to)) {
          final x = viewport.xOf(startFl + clip.toLine(v - srcInFl));
          if (x < rect.left - 12) continue;
          if (x > rect.right) break;
          for (var y = waveTop; y < waveBottom; y += 5) {
            canvas.drawLine(Offset(x, y), Offset(x, y + 3), line);
          }
          if (every < 18) continue;
          final tp = _LabelCache.get('↻', labelStyle);
          tp.paint(canvas, Offset(x + 2, waveBottom - tp.height));
        }
      }
    }

    // Fades (F-021): a slope from the corner, the part cut off darkened.
    if (clip.hasAudio && waveBottom - waveTop > 8) {
      final shade = Paint()..color = c.bg.withValues(alpha: 0.45);
      final slope = Paint()
        ..color = c.text1.withValues(alpha: 0.8)
        ..strokeWidth = 1;
      for (final (w, edge, dir) in [(fadeInW, x0, 1), (fadeOutW, x1, -1)]) {
        if (w <= 0) continue;
        final low = Offset(edge, waveBottom);
        final high = Offset(edge + dir * w, waveTop);
        canvas
          ..drawPath(
            Path()..addPolygon([low, Offset(edge, waveTop), high], true),
            shade,
          )
          ..drawLine(low, high, slope);
      }
    }

    // Text motion (F-016): a slope as long as it runs. Only to look at.
    if (kind == TrackKind.text) {
      final (a, b) = clip.motionsWithin(durationFl);
      final fill = Paint()..color = c.text1.withValues(alpha: 0.25);
      for (final (w, edge, dir, glyph) in [
        (viewport.widthOf(a), x0, 1, '▸'),
        (viewport.widthOf(b), x1, -1, '◂'),
      ]) {
        if (w <= 0) continue;
        canvas.drawPath(
          Path()..addPolygon([
            Offset(edge, bottom),
            Offset(edge, top),
            Offset(edge + dir * w, top),
          ], true),
          fill,
        );
        if (w < 14) continue;
        final tp = _LabelCache.get(glyph, labelStyle.copyWith(fontSize: 9));
        tp.paint(
          canvas,
          Offset(
            dir > 0 ? edge + 2 : edge - 2 - tp.width,
            bottom - tp.height - 1,
          ),
        );
      }
    }

    // Muted words (F-051): the sound there is not the one drawn. Music
    // regions (F-055) lie below them.
    for (final m in clip.mutes) {
      if (!m.isMusic || waveBottom - waveTop <= 8) continue;
      _drawMusicRegion(
        canvas,
        clip,
        m,
        rect,
        (waveTop, waveBottom),
        (startFl, durationFl, srcInFl),
      );
    }
    for (final m in clip.mutes) {
      if (m.isMusic) continue;
      final moved = preview.mute?.$1 == m.id ? preview.mute : null;
      final a = math.max(moved?.$2 ?? m.srcStartFl, srcInFl);
      final b = math.min(
        moved?.$3 ?? m.srcEndFl,
        srcInFl + clip.toSource(durationFl),
      );
      if (b <= a) continue;
      final left = viewport.xOf(startFl + clip.toLine(a - srcInFl));
      final right = math.max(
        left + 2,
        viewport.xOf(startFl + clip.toLine(b - srcInFl)),
      );
      if (right < rect.left || left > rect.right) continue;
      final band = Rect.fromLTRB(left, waveTop, right, waveBottom);
      canvas
        ..drawRect(band, Paint()..color = c.danger.withValues(alpha: 0.45))
        ..drawRect(
          Rect.fromLTRB(left, waveBottom - 3, right, waveBottom),
          Paint()..color = m.estimated ? c.warning : c.danger,
        );
      if (regions.contains((clipId: clip.id, regionId: m.id))) {
        canvas.drawRect(band.deflate(0.5), _regionOutline);
      }
    }

    if (clip.isMusic && clip.volumeKf != null) {
      _drawVolume(canvas, size, clip, lane, rect, (
        startFl,
        durationFl,
        srcInFl,
      ));
    }

    // Music and layers past the end of the video are not exported: dim and
    // hatched.
    final mainEnd = model.mainEndFl;
    final over = (clip.isMusic || kind == TrackKind.overlay) && mainEnd > 0
        ? startFl + durationFl - mainEnd
        : 0;
    final isOver = over > model.frameFl;
    if (isOver) {
      final from = math.max(rect.left, viewport.xOf(mainEnd));
      if (from < rect.right) {
        final cut = Rect.fromLTRB(from, top, rect.right, bottom);
        canvas
          ..save()
          ..clipRect(cut)
          ..drawRect(cut, Paint()..color = c.bg.withValues(alpha: 0.55));
        final line = Paint()
          ..color = c.text3.withValues(alpha: 0.6)
          ..strokeWidth = 1;
        final h = bottom - top;
        // Tied to the timeline, so the lines do not shimmer in a scroll.
        final first = from - ((from - x0) % 8) - h;
        for (var x = first; x < rect.right; x += 8) {
          canvas.drawLine(Offset(x, bottom), Offset(x + h, top), line);
        }
        canvas.restore();
      }
    }
    final isBanned = clip.isMusic && banned.contains(clip.fingerprint);

    // Top bar 2 px in track colour.
    canvas.drawRect(
      Rect.fromLTWH(rect.left, top, rect.width, 2),
      Paint()..color = trackColor,
    );

    // Text clip too narrow for its label: a dot still tells it needs a look.
    final text = clip.text;
    if (text != null &&
        rect.width < 40 &&
        (text.fontReplaced || text.tooLong)) {
      canvas.drawCircle(
        Offset(rect.right - 5, top + 6),
        2,
        Paint()..color = c.warning,
      );
    }

    // Label (kept visible when the clip starts off-screen).
    if (rect.width > 24) {
      final tp = _LabelCache.get(
        text != null
            ? 'T  ${clip.name}'
            : [
                if (clip.isPartial) '$partialGlyph ',
                if (clip.kind == 'audio') '${clip.role.glyph}  ',
                clip.name,
              ].join(),
        labelStyle,
      );
      final lx = math.max(x0, 0.0) + 6;
      final ly = top + 4;
      final bg = Rect.fromLTWH(
        lx - 3,
        ly - 1,
        math.min(tp.width + 6, rect.right - lx),
        tp.height + 2,
      );
      if (bg.width > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(bg, const Radius.circular(2)),
          Paint()..color = c.surface1.withValues(alpha: 0.72),
        );
        tp.paint(canvas, Offset(lx, ly));
        // Status chips after the name (F-014 4, F-013): volume, mute,
        // transform.
        var cx = lx + tp.width + 8;
        // Warnings go first and stay visible on long titles.
        final warnings = [
          if (text != null && rect.width >= 40) ...[
            if (text.fontReplaced) '⇄',
            if (text.tooLong) '⇿',
          ],
          if (isBanned) '⊘ $bannedLabel',
          if (kind == TrackKind.overlay && model.coverGap(clip) != null)
            '↦ $gapLabel'
          else if (isOver && longerLabel != null)
            '↦ ${longerLabel!(_seconds(over))}',
          // Always in sight too (F-009 6).
          if (clip.speedNum != clip.speedDen)
            speedChip(clip.speed, comma: decimalComma),
        ];
        var wx = rect.right - 6;
        for (final glyph in warnings.reversed) {
          final cp = _LabelCache.get(
            glyph,
            glyph.startsWith('⊘')
                ? labelStyle.copyWith(color: c.danger)
                : text != null || glyph.startsWith('↦')
                ? labelStyle.copyWith(color: c.warning)
                : labelStyle,
          );
          wx -= cp.width;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(wx - 3, ly - 1, cp.width + 6, cp.height + 2),
              const Radius.circular(2),
            ),
            Paint()..color = c.surface1,
          );
          cp.paint(canvas, Offset(wx, ly));
          wx -= 8;
        }
        final chipsEnd = warnings.isEmpty ? rect.right - 2 : wx;
        for (final chip in _chipsOf(clip)) {
          final cp = _LabelCache.get(chip, labelStyle);
          final r = Rect.fromLTWH(cx - 3, ly - 1, cp.width + 6, cp.height + 2);
          if (r.right > chipsEnd) break;
          canvas.drawRRect(
            RRect.fromRectAndRadius(r, const Radius.circular(2)),
            Paint()..color = c.surface3.withValues(alpha: 0.85),
          );
          cp.paint(canvas, Offset(cx, ly));
          cx = r.right + 6;
        }
      }
    }
    canvas.restore();

    if (isBanned) _dashedBorder(canvas, rrect.deflate(1), c.danger);
    if (aiTouched.contains(clip.id)) {
      canvas
        ..drawRRect(rrect, Paint()..color = c.success.withValues(alpha: 0.22))
        ..drawRRect(
          rrect.deflate(1),
          Paint()
            ..color = c.success
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
    }
    if (selection.contains(clip.id)) {
      canvas.drawRRect(
        rrect.deflate(1),
        Paint()
          ..color = c.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      // Trim handles: 4 px bars on both edges (7.3).
      final hp = Paint()..color = c.accent;
      final fading = touchFades && clip.hasAudio;
      if (!fading && x0 >= -4) {
        canvas.drawRect(Rect.fromLTWH(x0, top, 4, bottom - top), hp);
      }
      if (!fading && x1 <= size.width + 4) {
        canvas.drawRect(Rect.fromLTWH(x1 - 4, top, 4, bottom - top), hp);
      }
    }
    if (ghost || dimmed) canvas.restore();
    if (ghost || preview.placements.containsKey(clip.id)) return;
    if (dragged != null ||
        (touchFades
            ? selection.contains(clip.id)
            : selection.contains(clip.id) || hovered == clip.id)) {
      _drawFadeHandles(canvas, size, clip, lane, (fadeIn, fadeOut), dragged);
    }
  }

  /// VolumeKeyframeLine: the line as the engine plays it, and its points.
  void _drawVolume(
    Canvas canvas,
    Size size,
    TimelineClip clip,
    TrackLane lane,
    Rect rect,
    (int, int, int) place,
  ) {
    final kf = clip.volumeKf!;
    final band = volumeBand(lane, clip, metrics, viewport.scrollY);
    if (band == null) return;
    final c = palette.colors;
    final (startFl, durationFl, srcInFl) = place;
    // A clip being dragged takes its line along.
    final shift = startFl - clip.startFl - clip.toLine(srcInFl - clip.srcInFl);
    final top = volumeTop(clip);
    final step = math.max(1, Flicks.fromSeconds(2 / viewport.pxPerSecond));
    final left = math.max(rect.left, 0.0);
    final right = math.min(rect.right, size.width);
    final curve = volumes?.of(
      clip,
      viewport.flAt(left - 4) - shift,
      viewport.flAt(right + 4) - shift,
      step,
    );
    if (curve != null && right > left) {
      final n = curve.gains.length;
      final from = ((viewport.flAt(left) - shift - curve.fromFl) ~/ step - 1)
          .clamp(0, n - 1);
      final to = ((viewport.flAt(right) - shift - curve.fromFl) ~/ step + 2)
          .clamp(0, n - 1);
      if (to > from) {
        final pts = Float32List((to - from + 1) * 2);
        final x0 = viewport.xOf(curve.fromFl + shift);
        final dx = viewport.widthOf(step);
        for (var i = from; i <= to; i++) {
          pts[(i - from) * 2] = x0 + i * dx;
          pts[(i - from) * 2 + 1] = volumeY(band, curve.gains[i], top);
        }
        canvas.drawRawPoints(
          ui.PointMode.polygon,
          pts,
          Paint()
            ..color = kf.enabled ? c.text1 : c.text3
            ..strokeWidth = 1.5
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    if (!kf.enabled) return;
    final active = selection.contains(clip.id) || hovered == clip.id;
    final r = metrics.main < TrackMetrics.medium.main ? 4.0 : 3.5;
    var lastX = double.negativeInfinity;
    for (final p in kf.points) {
      final at = clip.lineOfPoint(p) + shift;
      if (at < startFl || at > startFl + durationFl) continue;
      final o = Offset(viewport.xOf(at), volumeY(band, p.gain, top));
      if (o.dx < -8 || o.dx > size.width + 8) continue;
      final chosen = volumePoint == (clip.id, p.id);
      // Points that would run into each other: the line is enough.
      if (!active && !chosen && o.dx - lastX < 6) continue;
      lastX = o.dx;
      if (chosen) {
        canvas
          ..drawCircle(o, 6.5, Paint()..color = c.bg)
          ..drawCircle(o, 5, Paint()..color = c.accent);
      } else if (p.user) {
        canvas
          ..drawCircle(o, r, Paint()..color = c.bg)
          ..drawCircle(
            o,
            r - 0.75,
            Paint()
              ..color = c.text1
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5,
          );
      } else {
        canvas.drawCircle(o, r, Paint()..color = c.text1);
      }
      if (p.gain < minSpeechLevel - 1e-6) {
        canvas.drawCircle(
          o,
          r + 2.5,
          Paint()
            ..color = c.warning
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }
    final dragged = preview.volume;
    if (dragged == null || dragged.$1 != clip.id) return;
    final p = kf.byId(dragged.$2);
    if (p == null) return;
    final tp = _LabelCache.get(dragged.$3, labelStyle);
    final o = Offset(
      viewport.xOf(clip.lineOfPoint(p)),
      volumeY(band, p.gain, top),
    );
    // Beside the finger, not under it.
    final w = tp.width + 10;
    final x = o.dx + 12 + w <= size.width ? o.dx + 12 : o.dx - 12 - w;
    final box = Rect.fromLTWH(x, band.$1 - 2, w, tp.height + 4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(3)),
      Paint()..color = c.surface4,
    );
    tp.paint(canvas, box.topLeft + const Offset(5, 2));
  }

  Paint get _regionOutline => Paint()
    ..color = palette.colors.text1
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  /// Peaks of [count] bars from [fromS] on; those of a looping song are
  /// found in the pass they belong to.
  List<double>? _peaks(
    TimelineClip clip,
    VisualMedia media,
    double fromS,
    double stepS,
    int count,
  ) {
    if (!clip.loop || clip.srcDurationFl < minLoopFl || stepS <= 0) {
      return visuals.peaks(media, fromS, stepS, count);
    }
    final period = Flicks.toSeconds(loopPeriodFl(clip.srcDurationFl));
    final out = <double>[];
    while (out.length < count) {
      final v = fromS + out.length * stepS;
      final k = (v / period).floor();
      final n = math.max(1, (((k + 1) * period - v) / stepS).ceil());
      final part = math.min(n, count - out.length);
      final p = visuals.peaks(media, v - k * period, stepS, part);
      if (p == null) return null;
      out.addAll(p.take(part));
    }
    return out;
  }

  /// A yellow, hatched band with a note, the fades outside of it and what is
  /// put in its place: not to be told by colour alone.
  void _drawMusicRegion(
    Canvas canvas,
    TimelineClip clip,
    MuteRegion m,
    Rect rect,
    (double, double) wave,
    (int, int, int) place,
  ) {
    final c = palette.colors;
    final (waveTop, waveBottom) = wave;
    final (startFl, durationFl, srcInFl) = place;
    final moved = preview.mute?.$1 == m.id ? preview.mute : null;
    final a = math.max(moved?.$2 ?? m.srcStartFl, srcInFl);
    final b = math.min(
      moved?.$3 ?? m.srcEndFl,
      srcInFl + clip.toSource(durationFl),
    );
    if (b <= a) return;
    final left = viewport.xOf(startFl + clip.toLine(a - srcInFl));
    final right = math.max(
      left + 2,
      viewport.xOf(startFl + clip.toLine(b - srcInFl)),
    );
    final fade = viewport.widthOf(m.fadeFl);
    if (right + fade < rect.left || left - fade > rect.right) return;
    final band = Rect.fromLTRB(left, waveTop, right, waveBottom);
    _hatched(canvas, band.intersect(rect.inflate(2)), left, c.regionMusic);
    // The sound of the clip goes down to what is left of it, and back.
    if (fade >= 1) {
      final kept = m.style.mode == 'reduce' ? m.style.percent / 100 : 0.0;
      final low = waveBottom - (waveBottom - waveTop) * kept;
      final fill = Paint()..color = c.regionMusic.withValues(alpha: 0.3);
      final slope = Paint()
        ..color = c.regionMusic
        ..strokeWidth = 1.5;
      for (final (edge, dir) in [(left, -1), (right, 1)]) {
        final from = Offset(edge + dir * fade, waveTop);
        final to = Offset(edge, low);
        canvas
          ..drawPath(
            Path()..addPolygon([from, Offset(edge, waveTop), to], true),
            fill,
          )
          ..drawLine(from, to, slope);
      }
    }
    if (regions.contains((clipId: clip.id, regionId: m.id))) {
      canvas.drawRect(band.deflate(0.5), _regionOutline);
    }
    final music = model.musicById(m.musicClipId);
    var x = math.max(left, 0.0) + 4;
    for (final (glyph, back, color) in [
      ('♫', c.regionMusic, c.onRegionMusic),
      if (music != null)
        (
          '⇄',
          music.drift ? c.warning : c.surface1,
          music.drift ? c.onRegionMusic : c.text1,
        ),
    ]) {
      final tp = _LabelCache.get(glyph, labelStyle.copyWith(color: color));
      final chip = Rect.fromLTWH(
        x,
        waveBottom - tp.height - 5,
        tp.width + 6,
        tp.height + 1,
      );
      if (chip.right > right - 1 || chip.top < waveTop) break;
      canvas.drawRRect(
        RRect.fromRectAndRadius(chip, const Radius.circular(2)),
        Paint()..color = back,
      );
      tp.paint(canvas, chip.topLeft + const Offset(3, 0));
      x = chip.right + 3;
    }
  }

  void _hatched(Canvas canvas, Rect band, double origin, Color color) {
    if (band.width <= 0) return;
    canvas
      ..save()
      ..clipRect(band)
      ..drawRect(band, Paint()..color = color.withValues(alpha: 0.32));
    final line = Paint()
      ..color = color.withValues(alpha: 0.75)
      ..strokeWidth = 1;
    final h = band.height;
    for (
      var x = band.left - ((band.left - origin) % 7) - h;
      x < band.right;
      x += 7
    ) {
      canvas.drawLine(Offset(x, band.top), Offset(x + h, band.bottom), line);
    }
    canvas
      ..drawRect(
        Rect.fromLTRB(band.left, band.bottom - 3, band.right, band.bottom),
        Paint()..color = color,
      )
      ..restore();
  }

  void _drawDraft(Canvas canvas) {
    final d = draft;
    final lane = d == null ? null : layout.laneOf(d.trackId);
    if (d == null || lane == null) return;
    final color = palette.colors.regionMusic;
    for (final clip in lane.track.clips) {
      if (clip.endFl <= d.startFl || clip.startFl >= d.endFl) continue;
      final wave = waveBand(lane, clip, metrics, viewport.scrollY);
      if (wave == null) continue;
      final left = viewport.xOf(math.max(clip.startFl, d.startFl));
      final right = viewport.xOf(math.min(clip.endFl, d.endFl));
      _hatched(
        canvas,
        Rect.fromLTRB(left, wave.$1, right, wave.$2),
        left,
        color,
      );
      if (!d.handles) continue;
      final bar = Paint()..color = color;
      final grip = Paint()
        ..color = palette.colors.onRegionMusic
        ..strokeWidth = 2;
      for (final (fl, x, dir) in [(d.startFl, left, -1), (d.endFl, right, 1)]) {
        if (fl < clip.startFl || fl > clip.endFl) continue;
        final r = Rect.fromLTRB(
          dir < 0 ? x - 12 : x,
          wave.$1,
          dir < 0 ? x : x + 12,
          wave.$2,
        );
        final mid = r.center;
        canvas
          ..drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), bar)
          ..drawLine(mid - const Offset(0, 6), mid + const Offset(0, 6), grip);
      }
    }
  }

  /// Width of one ready-made piece of hatching.
  static const double _hatchW = 420;

  /// Lines of [_hatchW] by the height of a lane, made once per height.
  static final Map<double, Path> _hatches = {};
  static final Paint _hatchPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  static Path _hatch(double height) => _hatches.putIfAbsent(height, () {
    if (_hatches.length > 8) _hatches.clear();
    final path = Path();
    // The step divides the width, so pieces join up.
    for (var x = 0.0; x < _hatchW; x += 7) {
      path
        ..moveTo(x, height)
        ..lineTo(x + height, 0);
    }
    return path;
  });

  /// Hatching over [area], tied to [anchor] so it stands still while the
  /// edge moves. Only what is in the view is drawn.
  void _drawHatch(Canvas canvas, Size size, Rect area, double anchor) {
    final seen = area.intersect(
      Rect.fromLTRB(-2, area.top, size.width + 2, area.bottom),
    );
    if (seen.width <= 0 || seen.height <= 0) return;
    final c = palette.colors;
    canvas
      ..save()
      ..clipRect(seen);
    final path = _hatch(area.height);
    _hatchPaint.color = c.text3.withValues(alpha: 0.35);
    // The lines lean over to the right by the height of the lane.
    var x =
        anchor +
        ((seen.left - area.height - anchor) / _hatchW).floor() * _hatchW;
    for (; x < seen.right; x += _hatchW) {
      canvas
        ..save()
        ..translate(x, area.top)
        ..drawPath(path, _hatchPaint)
        ..restore();
    }
    canvas
      ..restore()
      ..drawRect(
        seen.deflate(0.5),
        Paint()
          ..color = c.borderStrong
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
  }

  void _drawTrim(Canvas canvas, Size size, TrimPreview trim) {
    final place = preview.placements[trim.clipId];
    final lane = place == null ? null : layout.laneOf(place.trackId);
    if (place == null || lane == null) return;
    final c = palette.colors;
    final top = lane.top - viewport.scrollY + 1;
    final bottom = lane.top - viewport.scrollY + lane.height - 2;
    if (bottom < 0 || top > size.height) return;
    final x0 = viewport.xOf(place.startFl);
    final x1 = viewport.xOf(place.startFl + place.durationFl);
    final from = viewport.xOf(trim.fromFl);
    final to = viewport.xOf(trim.toFl);
    if (x0 - from >= 1) {
      _drawHatch(canvas, size, Rect.fromLTRB(from, top, x0, bottom), from);
    }
    if (to - x1 >= 1) {
      _drawHatch(canvas, size, Rect.fromLTRB(x1, top, to, bottom), to);
    }

    final edge = trim.atStart ? x0 : x1;
    final was = viewport.xOf(trim.edgeWasFl);
    if ((was - edge).abs() >= 2) {
      final line = Paint()
        ..color = c.text2
        ..strokeWidth = 1.5;
      for (var y = top + 1; y < bottom; y += 7) {
        canvas.drawLine(
          Offset(was, y),
          Offset(was, math.min(y + 4, bottom)),
          line,
        );
      }
    }
    final label = trim.limitLabel;
    if (label == null) return;
    canvas.drawRect(
      Rect.fromLTRB(edge - 1.5, top - 4, edge + 1.5, bottom + 4),
      Paint()..color = c.warning,
    );
    final tp = _LabelCache.get(label, labelStyle);
    final w = tp.width + 12, h = tp.height + 6;
    final below = bottom + 6 + h <= size.height;
    final box = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        (edge - w / 2).clamp(0.0, math.max(0.0, size.width - w)),
        below ? bottom + 6 : math.max(0, top - 6 - h),
        w,
        h,
      ),
      const Radius.circular(AcRadius.xs),
    );
    canvas
      ..drawRRect(box, Paint()..color = c.surface4)
      ..drawRRect(
        box.deflate(0.5),
        Paint()
          ..color = c.warning
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    tp.paint(canvas, Offset(box.left + 6, box.top + 3));
  }

  void _drawFadeHandles(
    Canvas canvas,
    Size size,
    TimelineClip clip,
    TrackLane lane,
    (int, int) fades,
    (String, int, int, bool, String)? dragged,
  ) {
    final at = fadeHandles(
      lane: lane,
      clip: clip,
      metrics: metrics,
      viewport: viewport,
      minWidth: touchFades ? touchFadeMinWidth : fadeMinWidth,
      fades: fades,
    );
    if (at == null) return;
    final c = palette.colors;
    final radius = touchFades ? 7.0 : 4.0;
    for (final p in [at.$1, at.$2]) {
      canvas
        ..drawCircle(p, radius, Paint()..color = c.text1)
        ..drawCircle(
          p,
          radius,
          Paint()
            ..color = c.accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
    }
    if (dragged == null) return;
    final tp = _LabelCache.get(dragged.$5, labelStyle);
    final p = dragged.$4 ? at.$1 : at.$2;
    final box = Rect.fromLTWH(
      (p.dx - tp.width / 2 - 5).clamp(
        0.0,
        math.max(0.0, size.width - tp.width - 10),
      ),
      p.dy + radius + 4,
      tp.width + 10,
      tp.height + 4,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(3)),
      Paint()..color = c.surface4,
    );
    tp.paint(canvas, box.topLeft + const Offset(5, 2));
  }

  String _seconds(int fl) {
    final s = Flicks.toSeconds(fl).toStringAsFixed(1);
    return decimalComma ? s.replaceFirst('.', ',') : s;
  }

  static void _dashedBorder(Canvas canvas, RRect r, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final m in (Path()..addRRect(r)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
      }
    }
  }

  /// "2x", "1.5x", "12.3x".
  static String speedChip(double speed, {bool comma = false}) {
    // One decimal, unless that would say "1x" or turn 0.25x into 0.3x.
    final digits = (speed - 1).abs() < 0.05 || speed == 0.25 ? 3 : 1;
    return '${ClipSpeed.text(speed, digits: digits, comma: comma)}x';
  }

  List<String> _chipsOf(TimelineClip clip) {
    final out = <String>[];
    if (clip.hasAudio) {
      if (clip.muted) {
        out.add('◖✕ $mutedLabel');
      } else {
        final pct = (clip.volume * 100).round();
        if (pct != 100) out.add('◖ $pct%');
      }
      if (clip.isMusic && clip.volumeKf != null && volumeLabel != null) {
        out.add('◢ ${volumeLabel!(clip)}');
      }
    }
    if (clip.regions.isNotEmpty) out.add('▦ ${clip.regions.length}');
    if (clip.hasVideo && clip.transform.isTransformed) {
      final pct = (clip.transform.scale * 100).round();
      out.add(pct == 100 ? '⤢' : '⤢ $pct%');
    }
    return out;
  }

  @override
  bool shouldRepaint(TimelineTracksPainter old) =>
      old.model != model ||
      old.viewport.pxPerSecond != viewport.pxPerSecond ||
      old.viewport.scrollSeconds != viewport.scrollSeconds ||
      old.viewport.scrollY != viewport.scrollY ||
      old.selection != selection ||
      old.aiTouched != aiTouched ||
      old.hovered != hovered ||
      old.touchFades != touchFades ||
      old.decimalComma != decimalComma ||
      old.banned != banned ||
      old.bannedLabel != bannedLabel ||
      old.playheadFl != playheadFl ||
      old.preview != preview ||
      old.regions != regions ||
      old.draft != draft ||
      old.volumePoint != volumePoint ||
      old.layout.strip != layout.strip ||
      old.visuals != visuals ||
      old.palette.colors != palette.colors;
}

/// Time ruler with labels >= 64 px apart and the playhead head (7.2, 7.3).
class TimeRulerPainter extends CustomPainter {
  TimeRulerPainter({
    required this.viewport,
    required this.fps,
    required this.playheadFl,
    required this.palette,
    required this.labelStyle,
  });

  final TimelineViewport viewport;
  final FrameRate fps;
  final int playheadFl;
  final TimelinePalette palette;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final c = palette.colors;
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = c.surface1);
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - 1, size.width, 1),
      Paint()..color = c.border,
    );
    final step = rulerStepSeconds(viewport.pxPerSecond, fps);
    final minor = step / 5;
    final startS = viewport.secondsAt(0);
    final endS = viewport.secondsAt(size.width);
    final tick = Paint()..color = c.text3;
    final withFrames = step < 1;
    var s = (startS / minor).floor() * minor;
    var i = (startS / minor).floor();
    for (; s <= endS; i++, s = i * minor) {
      final x = viewport.xOfSeconds(s);
      final major = i % 5 == 0;
      final h = major ? 8.0 : 4.0;
      canvas.drawRect(Rect.fromLTWH(x, size.height - h, 1, h), tick);
      if (major) {
        final tp = _LabelCache.get(
          formatTimecode(s, fps, withFrames: withFrames),
          labelStyle,
        );
        tp.paint(canvas, Offset(x + 3, 2));
      }
    }
    // Playhead head 12 x 14.
    final px = viewport.xOf(playheadFl);
    final head = Path()
      ..moveTo(px - 6, 0)
      ..lineTo(px + 6, 0)
      ..lineTo(px + 6, 9)
      ..lineTo(px, 14)
      ..lineTo(px - 6, 9)
      ..close();
    canvas.drawPath(head, Paint()..color = c.accent);
    canvas.drawRect(
      Rect.fromLTWH(px - 1, 14, 2, size.height - 14),
      Paint()..color = c.accent,
    );
  }

  @override
  bool shouldRepaint(TimeRulerPainter old) =>
      old.viewport.pxPerSecond != viewport.pxPerSecond ||
      old.viewport.scrollSeconds != viewport.scrollSeconds ||
      old.playheadFl != playheadFl ||
      old.palette.colors != palette.colors ||
      old.fps.value != fps.value;
}

/// Whole-project overview with the visible window outlined (7.4).
class TimelineOverviewPainter extends CustomPainter {
  TimelineOverviewPainter({
    required this.model,
    required this.viewport,
    required this.viewWidth,
    required this.palette,
  });

  final TimelineModel model;
  final TimelineViewport viewport;
  final double viewWidth;
  final TimelinePalette palette;

  /// Seconds represented by the overview width.
  static double spanSeconds(
    TimelineModel model,
    TimelineViewport vp,
    double w,
  ) => math.max(
    math.max(Flicks.toSeconds(model.durationFl), 10),
    vp.secondsAt(w),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final c = palette.colors;
    canvas.drawRect(Offset.zero & size, Paint()..color = c.surface1);
    final span = spanSeconds(model, viewport, viewWidth);
    final k = size.width / span;
    final lanes = model.tracks.length;
    if (lanes > 0) {
      final laneH = (size.height - 4) / lanes;
      for (var li = 0; li < lanes; li++) {
        final t = model.tracks[li];
        final paint = Paint()
          ..color = palette.trackColor(t.kind).withValues(alpha: 0.7);
        for (final clip in t.clips) {
          canvas.drawRect(
            Rect.fromLTWH(
              Flicks.toSeconds(clip.startFl) * k,
              2 + li * laneH,
              math.max(1, Flicks.toSeconds(clip.durationFl) * k - 0.5),
              math.max(1, laneH - 1),
            ),
            paint,
          );
        }
      }
    }
    final win = Rect.fromLTRB(
      viewport.scrollSeconds * k,
      0.5,
      math.min(size.width, viewport.secondsAt(viewWidth) * k),
      size.height - 0.5,
    );
    canvas.drawRect(
      win,
      Paint()
        ..color = c.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(TimelineOverviewPainter old) =>
      old.model != model ||
      old.viewport.pxPerSecond != viewport.pxPerSecond ||
      old.viewport.scrollSeconds != viewport.scrollSeconds ||
      old.viewWidth != viewWidth ||
      old.palette.colors != palette.colors;
}
