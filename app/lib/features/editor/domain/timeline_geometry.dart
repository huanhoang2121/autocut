// Pure timeline math: viewport (zoom/scroll), track layout, hit testing and
// snapping (design-system.md 7.1-7.3). No Flutter widgets, unit-testable.

import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import '../../../core/engine/engine_api.dart';
import '../../profanity/domain/mute_region.dart';
import 'timeline_model.dart';

/// Horizontal view: [pxPerSecond] zoom and [scrollSeconds] left edge.
class TimelineViewport {
  const TimelineViewport({
    required this.pxPerSecond,
    this.scrollSeconds = 0,
    this.scrollY = 0,
  });

  final double pxPerSecond;
  final double scrollSeconds;

  /// Vertical offset of the track area in px.
  final double scrollY;

  double xOf(int fl) => (Flicks.toSeconds(fl) - scrollSeconds) * pxPerSecond;
  double xOfSeconds(double s) => (s - scrollSeconds) * pxPerSecond;
  double secondsAt(double x) => scrollSeconds + x / pxPerSecond;
  int flAt(double x) => Flicks.fromSeconds(secondsAt(x));
  double widthOf(int durationFl) => Flicks.toSeconds(durationFl) * pxPerSecond;

  TimelineViewport copyWith({
    double? pxPerSecond,
    double? scrollSeconds,
    double? scrollY,
  }) => TimelineViewport(
    pxPerSecond: pxPerSecond ?? this.pxPerSecond,
    scrollSeconds: scrollSeconds ?? this.scrollSeconds,
    scrollY: scrollY ?? this.scrollY,
  );

  /// Zooms by [factor] keeping the time under [anchorX] fixed (cursor or
  /// pinch focal point, 7.2), clamped to [limits].
  TimelineViewport zoomAt(double factor, double anchorX, ZoomLimits limits) {
    final anchorS = secondsAt(anchorX);
    final px = (pxPerSecond * factor).clamp(limits.minPx, limits.maxPx);
    return copyWith(
      pxPerSecond: px,
      scrollSeconds: math.max(0, anchorS - anchorX / px),
    );
  }

  TimelineViewport scrollByPx(double dx, {double maxSeconds = 1e9}) => copyWith(
    scrollSeconds: (scrollSeconds + dx / pxPerSecond).clamp(
      0,
      math.max(0, maxSeconds),
    ),
  );
}

/// Zoom range (7.2): min = whole project fits, max = 16 px/frame desktop,
/// 24 px/frame mobile.
class ZoomLimits {
  const ZoomLimits(this.minPx, this.maxPx);

  final double minPx;
  final double maxPx;

  factory ZoomLimits.forProject({
    required int durationFl,
    required double viewWidth,
    required FrameRate fps,
    required bool mobile,
  }) {
    final maxPx = (mobile ? 24 : 16) * fps.value;
    final seconds = math.max(Flicks.toSeconds(durationFl), 10.0);
    final fit = math.max(viewWidth, 100) / (seconds * 1.05);
    return ZoomLimits(math.min(fit, maxPx), maxPx);
  }
}

/// Track heights per density (design-system.md 7.1).
class TrackMetrics {
  const TrackMetrics({
    required this.main,
    required this.mainThumb,
    required this.overlay,
    required this.audio,
    required this.text,
  });

  static const medium = TrackMetrics(
    main: 112,
    mainThumb: 40,
    overlay: 48,
    audio: 56,
    text: 28,
  );
  static const mobile = TrackMetrics(
    main: 72,
    mainThumb: 28,
    overlay: 36,
    audio: 44,
    text: 28,
  );

  final double main;
  final double mainThumb;
  final double overlay;
  final double audio;
  final double text;

  double heightOf(TrackKind k) => switch (k) {
    TrackKind.main => main,
    TrackKind.overlay => overlay,
    TrackKind.audio => audio,
    TrackKind.text || TrackKind.subtitle => text,
  };
}

class TrackLane {
  const TrackLane(this.track, this.top, this.height);

  final TimelineTrack track;
  final double top;
  final double height;

  double get bottom => top + height;
}

/// Vertical layout of the tracks (content coordinates, before scrollY).
class TrackLayout {
  /// [strip] is left free above the main track, for the scenes (F-071).
  TrackLayout(TimelineModel model, TrackMetrics metrics, {this.strip = 0}) {
    var y = 0.0;
    for (final t in model.tracks) {
      if (t.kind == TrackKind.main) {
        stripTop = y;
        y += strip;
      }
      final h = metrics.heightOf(t.kind);
      lanes.add(TrackLane(t, y, h));
      y += h;
    }
    contentHeight = y;
  }

  final List<TrackLane> lanes = [];
  final double strip;
  double stripTop = 0;
  late final double contentHeight;

  TrackLane? laneAt(double contentY) {
    for (final l in lanes) {
      if (contentY >= l.top && contentY < l.bottom) return l;
    }
    return null;
  }

  TrackLane? laneOf(String trackId) {
    for (final l in lanes) {
      if (l.track.id == trackId) return l;
    }
    return null;
  }
}

enum ClipZone { body, startEdge, endEdge }

class ClipHit {
  const ClipHit(this.clip, this.lane, this.zone);

  final TimelineClip clip;
  final TrackLane lane;
  final ClipZone zone;
}

/// Hit-tests a point in the track canvas (x in canvas px, y in canvas px).
/// [edgeSlop]: half width of the trim zone (8 px desktop, 22 px touch).
ClipHit? hitTestClip({
  required TrackLayout layout,
  required TimelineViewport viewport,
  required Offset point,
  required double edgeSlop,
}) {
  final lane = layout.laneAt(point.dy + viewport.scrollY);
  if (lane == null) return null;
  final clips = lane.track.clips;
  // Candidates near the point, including the edge slop on both sides.
  final from = viewport.flAt(point.dx - edgeSlop);
  final to = viewport.flAt(point.dx + edgeSlop);
  TimelineClip? best;
  ClipZone zone = ClipZone.body;
  for (var i = lane.track.firstEndingAfter(from); i < clips.length; i++) {
    final c = clips[i];
    if (c.startFl > to) break;
    final x0 = viewport.xOf(c.startFl);
    final x1 = viewport.xOf(c.endFl);
    // Keep at least a third of a tiny clip as body.
    final slop = math.min(edgeSlop, (x1 - x0) / 3);
    // Start edge; inside the previous clip its end edge keeps priority.
    if ((point.dx - x0).abs() <= slop && (best == null || point.dx >= x0)) {
      best = c;
      zone = ClipZone.startEdge;
      break;
    }
    if ((point.dx - x1).abs() <= slop) {
      best = c;
      zone = ClipZone.endEdge;
      // A following clip starting here may claim the point as its start.
      continue;
    }
    if (point.dx > x0 && point.dx < x1) {
      best = c;
      zone = ClipZone.body;
      break;
    }
  }
  return best == null ? null : ClipHit(best, lane, zone);
}

/// y range of a clip's waveform in the canvas, as painted; null when too low.
(double, double)? waveBand(
  TrackLane lane,
  TimelineClip clip,
  TrackMetrics metrics,
  double scrollY,
) {
  if (!clip.hasAudio) return null;
  final top = lane.top - scrollY + 1;
  final bottom = lane.top - scrollY + lane.height - 3;
  final video =
      clip.hasVideo &&
      (lane.track.kind == TrackKind.main ||
          lane.track.kind == TrackKind.overlay);
  final waveTop = !video
      ? top + 2
      : lane.track.kind == TrackKind.main
      ? top + metrics.mainThumb
      : bottom;
  return bottom - waveTop > 8 ? (waveTop, bottom) : null;
}

/// Region of [hit]'s clip under [point], on the waveform; music lies below
/// the words.
MuteRegion? hitTestRegion({
  required ClipHit hit,
  required TrackMetrics metrics,
  required TimelineViewport viewport,
  required Offset point,
}) {
  final c = hit.clip;
  if (c.mutes.isEmpty) return null;
  final band = waveBand(hit.lane, c, metrics, viewport.scrollY);
  if (band == null || point.dy < band.$1 || point.dy > band.$2) return null;
  MuteRegion? best;
  for (final m in c.mutes) {
    if (point.dx < viewport.xOf(c.lineAt(m.srcStartFl)) ||
        point.dx > viewport.xOf(c.lineAt(m.srcEndFl))) {
      continue;
    }
    if (best == null || best.isMusic) best = m;
  }
  return best;
}

/// Muted region of [hit]'s clip whose edge is at [point], on the waveform.
/// A region narrower than 6 px has no handles: zoom in first.
(MuteRegion, ClipZone)? hitTestMuteEdge({
  required ClipHit hit,
  required TrackMetrics metrics,
  required TimelineViewport viewport,
  required Offset point,
  required double edgeSlop,
}) {
  final c = hit.clip;
  if (hit.zone != ClipZone.body || c.mutes.isEmpty) return null;
  final band = waveBand(hit.lane, c, metrics, viewport.scrollY);
  if (band == null || point.dy < band.$1 || point.dy > band.$2) return null;
  (MuteRegion, ClipZone)? best;
  var nearest = edgeSlop;
  for (final m in c.mutes) {
    final x0 = viewport.xOf(c.lineAt(m.srcStartFl));
    final x1 = viewport.xOf(c.lineAt(m.srcEndFl));
    if (x1 - x0 < 6) continue;
    final inside = point.dx > x0 && point.dx < x1;
    for (final (x, zone) in [
      (x0, ClipZone.startEdge),
      (x1, ClipZone.endEdge),
    ]) {
      final d = (point.dx - x).abs();
      // The middle third still moves the clip.
      if (d > nearest || (inside && d > (x1 - x0) / 3)) continue;
      nearest = d;
      best = (m, zone);
    }
  }
  return best;
}

/// A clip's fade being dragged: at its start or at its end (F-021).
typedef FadeHandle = ({TimelineClip clip, bool atStart});

/// Clips narrower than this have no fade handles on the desktop, and on
/// phones [touchFadeMinWidth].
const fadeMinWidth = 48.0;
const touchFadeMinWidth = 96.0;

/// Handles never sit on the edge itself: that is for trimming.
const _fadeInset = 10.0;

/// Centres of the two fade handles of [clip] in the canvas, for fades of
/// [fades] flicks; null when the clip has none.
(Offset, Offset)? fadeHandles({
  required TrackLane lane,
  required TimelineClip clip,
  required TrackMetrics metrics,
  required TimelineViewport viewport,
  double minWidth = fadeMinWidth,
  (int, int)? fades,
}) {
  final band = waveBand(lane, clip, metrics, viewport.scrollY);
  final x0 = viewport.xOf(clip.startFl), x1 = viewport.xOf(clip.endFl);
  if (band == null || x1 - x0 < minWidth) return null;
  final (a, b) = fades ?? clip.fades;
  final y = band.$1 + 5;
  final left = math.min(
    x0 + math.max(_fadeInset, viewport.widthOf(a)),
    x1 - _fadeInset,
  );
  final right = math.max(
    x1 - math.max(_fadeInset, viewport.widthOf(b)),
    x0 + _fadeInset,
  );
  return (Offset(left, y), Offset(right, y));
}

/// Clips intersecting a canvas-space rectangle (marquee selection).
Set<String> clipsInRect({
  required TrackLayout layout,
  required TimelineViewport viewport,
  required Rect rect,
}) {
  final out = <String>{};
  final from = viewport.flAt(rect.left);
  final to = viewport.flAt(rect.right);
  for (final lane in layout.lanes) {
    final top = lane.top - viewport.scrollY;
    if (top + lane.height < rect.top || top > rect.bottom) continue;
    final clips = lane.track.clips;
    for (var i = lane.track.firstEndingAfter(from); i < clips.length; i++) {
      if (clips[i].startFl > to) break;
      out.add(clips[i].id);
    }
  }
  return out;
}

/// Snaps [fl] to the nearest of [points] (sorted) within [thresholdPx].
/// Returns the snapped time or null.
int? snapTime({
  required int fl,
  required List<int> points,
  required double thresholdPx,
  required double pxPerSecond,
}) {
  if (points.isEmpty) return null;
  final maxFl = Flicks.fromSeconds(thresholdPx / pxPerSecond);
  // Binary search for the insertion point.
  var lo = 0;
  var hi = points.length;
  while (lo < hi) {
    final mid = (lo + hi) >> 1;
    if (points[mid] < fl) {
      lo = mid + 1;
    } else {
      hi = mid;
    }
  }
  int? best;
  for (final i in [lo - 1, lo]) {
    if (i < 0 || i >= points.length) continue;
    final d = (points[i] - fl).abs();
    if (d <= maxFl && (best == null || d < (best - fl).abs())) best = points[i];
  }
  return best;
}

/// Ruler tick step in seconds so labels are >= [minLabelPx] apart (7.2).
double rulerStepSeconds(
  double pxPerSecond,
  FrameRate fps, {
  double minLabelPx = 64,
}) {
  final frame = 1 / fps.value;
  final candidates = <double>[
    frame,
    2 * frame,
    5 * frame,
    10 * frame,
    0.5,
    1,
    2,
    5,
    10,
    15,
    30,
    60,
    120,
    300,
    600,
    900,
    1800,
    3600,
  ];
  for (final c in candidates) {
    if (c * pxPerSecond >= minLabelPx) return c;
  }
  return 7200;
}

/// `mm:ss`, `h:mm:ss`, plus `:ff` frames when [withFrames].
String formatTimecode(double seconds, FrameRate fps, {bool withFrames = true}) {
  final totalFrames = (seconds * fps.value + 1e-6).floor();
  final fpsInt = fps.value.round();
  final ff = totalFrames % fpsInt;
  final totalSeconds = totalFrames ~/ fpsInt;
  final s = totalSeconds % 60;
  final m = (totalSeconds ~/ 60) % 60;
  final h = totalSeconds ~/ 3600;
  String two(int v) => v.toString().padLeft(2, '0');
  final base = h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  return withFrames ? '$base:${two(ff)}' : base;
}
