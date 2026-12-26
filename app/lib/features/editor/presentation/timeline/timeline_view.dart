// Timeline widget (F-005): toolbar, ruler, track headers, CustomPainter
// canvas, overview bar. Gestures: wheel/trackpad/pinch zoom + scroll,
// click/Ctrl/Shift select, marquee, drag-move with snap, edge trim.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/design_system/widgets.dart';
import '../../../../core/engine/engine_api.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../captions/presentation/caption_actions.dart';
import '../../../music_volume/application/auto_volume.dart';
import '../../../music_volume/domain/volume_geometry.dart';
import '../../../music_volume/domain/volume_points.dart';
import '../../../music_volume/presentation/auto_volume_actions.dart';
import '../../../music_volume/presentation/scene_strip.dart';
import '../../../profanity/domain/mute_region.dart';
import '../../../profanity/presentation/profanity_actions.dart';
import '../../../music/application/music_edit.dart';
import '../../../music/application/music_library.dart';
import '../../../music/presentation/extract_dialog.dart';
import '../../../music/presentation/music_actions.dart';
import '../../../voiceover/presentation/voice_page.dart';
import '../../../media/domain/media_item.dart';
import '../../../media/presentation/relink_actions.dart';
import '../../../music_region/application/region_edit.dart';
import '../../../music_region/application/region_ui.dart';
import '../../../music_region/domain/music_region.dart';
import '../../../music_region/presentation/region_actions.dart';
import '../../application/editor_controller.dart';
import '../../application/inspector_ui.dart';
import '../../application/media_visuals.dart';
import '../../application/playback_controller.dart';
import '../../domain/clip_transform.dart';
import '../../domain/timeline_geometry.dart';
import '../../domain/timeline_model.dart';
import '../../domain/trim_limits.dart';
import '../subclips/subclip_strip.dart';
import '../../../region_layout/presentation/layout_actions.dart';
import '../inspector/inspector_fields.dart';
import '../inspector/overlay_group.dart' show anchorName;
import '../inspector/speed_tab.dart' show trackName;
import 'timeline_painter.dart';

enum _DragMode {
  none,
  pan,
  pinch,
  move,
  trimStart,
  trimEnd,
  marquee,
  mute,
  fade,

  /// A music region being drawn, or a handle of the phone's one.
  region,

  /// A point of the volume line of a music clip (F-071).
  volume,
}

class TimelineView extends ConsumerStatefulWidget {
  const TimelineView({
    super.key,
    required this.projectFolder,
    this.compact = false,
    this.emptyState,
    this.onAddTitle,
    this.onRecord,
  });

  /// Opens the voiceover page (F-020).
  final VoidCallback? onRecord;

  final String projectFolder;
  final bool compact;

  /// Shown over the tracks while the project has no clips (editor.html C8:
  /// drop/import entry). Defaults to a short hint.
  final Widget? emptyState;

  /// Adds a highlight title at the playhead (F-074).
  final VoidCallback? onAddTitle;

  @override
  ConsumerState<TimelineView> createState() => TimelineViewState();
}

class TimelineViewState extends ConsumerState<TimelineView> {
  static const double defaultPxPerSecond = 50; // editor.html scale.

  TimelineViewport? _vp;
  TimelinePreview _preview = TimelinePreview.none;
  bool snapEnabled = true;
  Size _canvasSize = Size.zero;
  Timer? _saveUiTimer;

  // Gesture session.
  _DragMode _mode = _DragMode.none;
  Offset _start = Offset.zero;

  /// Where the last pointer went down. The scale recognizer reports its
  /// focal point only after the pan slop is exceeded, so hit tests (edge vs
  /// body) must use the original down position instead.
  Offset? _downPos;
  double _lastScale = 1;
  ClipHit? _hit;
  Set<String> _dragIds = const {};
  Set<String> _baseSelection = const {};

  /// Set while a clip is moved or trimmed: other writers wait.
  EditorController? _held;

  void _hold() => _held ??= _ctrl..holdForDrag();

  void _release() {
    _held?.releaseDrag();
    _held = null;
  }

  /// x of a media tile being dragged over the tracks (drop indicator).
  double? _dropX;

  /// Letting go here makes a layer: the line above the main track is shown.
  bool _newLayer = false;

  /// Height at the top of the main track that counts as above it: with no
  /// other track there, nothing else is.
  static const _aboveMain = 16.0;

  /// The place for a layer at canvas [y]: on an overlay track, or above the
  /// main track. Null = elsewhere.
  ({String? trackId})? _layerAt(double y, EditorState s) {
    final layout = _layoutOf(s);
    final at = y + (_vp?.scrollY ?? 0);
    final lane = layout.laneAt(at);
    if (lane?.track.kind == TrackKind.overlay) {
      return (trackId: lane!.track.id);
    }
    final main = layout.laneOf('t_main');
    return main != null && at < main.top + _aboveMain ? (trackId: null) : null;
  }

  /// Files dragged in from outside (global position): where a layer would go.
  ({int atFl, String? trackId})? layerDropAt(Offset global) {
    final s = ref.read(editorControllerProvider(widget.projectFolder)).value;
    final box = _canvasKey.currentContext?.findRenderObject() as RenderBox?;
    if (s == null || box == null || s.timeline.clipCount == 0) return null;
    final p = box.globalToLocal(global);
    if (!(Offset.zero & box.size).contains(p)) return null;
    final place = _layerAt(p.dy, s);
    return place == null
        ? null
        : (atFl: _dropFl(p.dx, s), trackId: place.trackId);
  }

  final _canvasKey = GlobalKey();

  EditorController get _ctrl =>
      ref.read(editorControllerProvider(widget.projectFolder).notifier);

  bool get _mobile => context.ac.mobile;
  TrackMetrics get _metrics =>
      widget.compact || _mobile ? TrackMetrics.mobile : TrackMetrics.medium;

  /// With the scenes above the main track while they are shown.
  TrackLayout _layoutOf(EditorState s) =>
      TrackLayout(s.timeline, _metrics, strip: _strip);
  double _strip = 0;

  /// Current viewport (exposed for tests and keyboard shortcuts).
  TimelineViewport? get viewport => _vp;

  @override
  void dispose() {
    _saveUiTimer?.cancel();
    _release();
    super.dispose();
  }

  ZoomLimits _limits(EditorState s) => ZoomLimits.forProject(
    durationFl: s.timeline.durationFl,
    viewWidth: _canvasSize.width,
    fps: s.timeline.fps,
    mobile: _mobile,
  );

  double _maxScrollSeconds(EditorState s, TimelineViewport vp) =>
      Flicks.toSeconds(s.timeline.durationFl) +
      _canvasSize.width / vp.pxPerSecond * 0.5;

  void _setViewport(TimelineViewport vp, {bool persist = true}) {
    setState(() => _vp = vp);
    if (persist) {
      _saveUiTimer?.cancel();
      _saveUiTimer = Timer(const Duration(milliseconds: 600), () {
        if (mounted) _ctrl.saveUiState(zoom: _vp!.pxPerSecond);
      });
    }
  }

  // ------------------------------------------------------------ commands

  /// Zoom by [factor] around the playhead (keyboard, 7.2).
  void zoomBy(double factor) {
    final s = ref.read(editorControllerProvider(widget.projectFolder)).value;
    final vp = _vp;
    if (s == null || vp == null) return;
    final anchor = vp.xOf(s.playheadFl).clamp(0.0, _canvasSize.width);
    _setViewport(vp.zoomAt(factor, anchor, _limits(s)));
  }

  /// Turns the page when the playhead plays out of view. Someone who scrolled
  /// away from it is left alone.
  void _followPlayhead(int? before, int? now) {
    final vp = _vp;
    final width = _canvasSize.width;
    if (vp == null || before == null || now == null || width <= 0) return;
    bool inView(int fl) => vp.xOf(fl) >= 0 && vp.xOf(fl) <= width;
    if (_held != null || !inView(before) || inView(now)) return;
    if (!ref.read(playbackControllerProvider(widget.projectFolder)).playing) {
      return;
    }
    final lead = width * 0.1 / vp.pxPerSecond;
    _setViewport(
      vp.copyWith(scrollSeconds: math.max(0, Flicks.toSeconds(now) - lead)),
      persist: false,
    );
  }

  /// Fit the whole project in view (Shift+Z).
  void zoomToFit() {
    final s = ref.read(editorControllerProvider(widget.projectFolder)).value;
    final vp = _vp;
    if (s == null || vp == null) return;
    _setViewport(vp.copyWith(pxPerSecond: _limits(s).minPx, scrollSeconds: 0));
  }

  // ------------------------------------------------------------ input

  bool get _ctrlDown =>
      HardwareKeyboard.instance.isControlPressed ||
      HardwareKeyboard.instance.isMetaPressed;
  bool get _shiftDown => HardwareKeyboard.instance.isShiftPressed;
  bool get _altDown => HardwareKeyboard.instance.isAltPressed;

  void _onPointerSignal(PointerSignalEvent event, EditorState s) {
    if (event is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (e) {
      final ev = e as PointerScrollEvent;
      final vp = _vp!;
      final d = ev.scrollDelta;
      if (_ctrlDown) {
        final factor = math.exp(-d.dy * 0.002);
        _setViewport(vp.zoomAt(factor, ev.localPosition.dx, _limits(s)));
        return;
      }
      final layout = _layoutOf(s);
      final vScrollable = layout.contentHeight > _canvasSize.height;
      final horizontal = _shiftDown || d.dx.abs() > d.dy.abs() || !vScrollable;
      if (horizontal) {
        final dx = d.dx != 0 ? d.dx : d.dy;
        _setViewport(
          vp.scrollByPx(dx, maxSeconds: _maxScrollSeconds(s, vp)),
          persist: false,
        );
      } else {
        final maxY = math.max(0.0, layout.contentHeight - _canvasSize.height);
        _setViewport(
          vp.copyWith(scrollY: (vp.scrollY + d.dy).clamp(0.0, maxY)),
          persist: false,
        );
      }
    });
  }

  // --------------------------------------------------------------- fades

  FadeHandle? _fade;
  (int, int)? _fadeResult;
  String? _hovered;

  bool get _touchFades =>
      _mobile &&
      ref.read(
        inspectorUiProvider(widget.projectFolder).select((u) => u.fadeDrag),
      );

  /// A fade handle at [_start]: a 16 px square with the mouse; with touch
  /// the whole height, on the selected clip, while the mode is on.
  bool _beginFade(EditorState s, {required bool touch}) {
    if (touch && !_touchFades) return false;
    FadeHandle? found;
    var nearest = touch ? 22.0 : 8.0;
    for (final lane in _layoutOf(s).lanes) {
      final y = _start.dy + _vp!.scrollY;
      if (y < lane.top || y >= lane.bottom) continue;
      for (final c in lane.track.clips) {
        if (!(s.selection.contains(c.id) || (!touch && c.id == _hovered))) {
          continue;
        }
        final at = fadeHandles(
          lane: lane,
          clip: c,
          metrics: _metrics,
          viewport: _vp!,
          minWidth: touch ? touchFadeMinWidth : fadeMinWidth,
        );
        if (at == null) continue;
        for (final (p, atStart) in [(at.$1, true), (at.$2, false)]) {
          final d = (_start.dx - p.dx).abs();
          if (d > nearest || (!touch && (_start.dy - p.dy).abs() > 8)) continue;
          nearest = d;
          found = (clip: c, atStart: atStart);
        }
      }
    }
    if (found == null) return false;
    _fade = found;
    _mode = _DragMode.fade;
    _hold();
    return true;
  }

  void _updateFade(Offset pos, EditorState s) {
    final (clip: c, :atStart) = _fade!;
    final (a, b) = c.fades;
    final moved = Flicks.fromSeconds((pos.dx - _start.dx) / _vp!.pxPerSecond);
    var v = atStart ? a + moved : b - moved;
    if (snapEnabled && !_altDown) v = _ctrl.snapToFrame(v);
    v = v.clamp(0, EditorController.maxFadeOf(c, atStart ? b : a));
    final next = atStart ? (v, b) : (a, v);
    _fadeResult = next;
    final l = AppLocalizations.of(context);
    final text = formatDecimal(context, Flicks.toSeconds(v), 2);
    setState(
      () => _preview = TimelinePreview(
        fade: (
          c.id,
          next.$1,
          next.$2,
          atStart,
          atStart ? l.fadeInChip(text) : l.fadeOutChip(text),
        ),
      ),
    );
  }

  void _onHover(Offset p, EditorState s) {
    if (_mobile || _mode != _DragMode.none) return;
    final hit = hitTestClip(
      layout: _layoutOf(s),
      viewport: _vp!,
      point: p,
      edgeSlop: 0,
    );
    final id = hit?.clip.id;
    final cursor = !_regionUi.tool || hit == null
        ? MouseCursor.defer
        : _onWave(hit, p)
        ? SystemMouseCursors.precise
        : hit.clip.hasAudio
        ? MouseCursor.defer
        : SystemMouseCursors.forbidden;
    if (id != _hovered || cursor != _cursor) {
      setState(() {
        _hovered = id;
        _cursor = cursor;
      });
    }
  }

  // ------------------------------------------------------- volume points

  AutoVolumeController get _volumes =>
      ref.read(autoVolumeProvider(widget.projectFolder).notifier);

  late final _curves = VolumeCurves(
    (id, t0, t1, count) =>
        _ctrl.engine.sampleVolume(_ctrl.handle, id, t0, t1, count),
  );

  VolumePointHit? _point;

  /// What the drag wants next, and the command on its way.
  ({double gain, int fl})? _pointNext;
  Future<void>? _pointSending;
  bool _pointMoved = false;

  /// Point at [at]: on the selected clip, with the mouse also on the one
  /// under it.
  VolumePointHit? _pointAt(Offset at, EditorState s, {required bool touch}) {
    if (_touchFades || !ref.read(canAutoVolumeProvider)) return null;
    return hitTestVolumePoint(
      layout: _layoutOf(s),
      metrics: _metrics,
      viewport: _vp!,
      at: at,
      slop: touch ? 22 : 7,
      on: (c) =>
          (c.volumeKf?.enabled ?? false) &&
          (s.selection.contains(c.id) || (!touch && c.id == _hovered)),
    );
  }

  /// Scrolls to the track of the selected music: its points are what the
  /// panel is about.
  void _showMusic() {
    final s = ref.read(editorControllerProvider(widget.projectFolder)).value;
    final vp = _vp;
    if (!mounted || s == null || vp == null) return;
    final clip = s.selection.map(s.timeline.clipById).nonNulls.firstOrNull;
    if (clip == null || !clip.isMusic) return;
    final lane = _layoutOf(s).laneOf(clip.trackId);
    if (lane == null) return;
    final low = lane.top + lane.height - _canvasSize.height;
    final y = math.max(0.0, vp.scrollY.clamp(low, math.max(low, lane.top)));
    if (y != vp.scrollY) _setViewport(vp.copyWith(scrollY: y.toDouble()));
  }

  bool _beginPoint(EditorState s, {required bool touch}) {
    final hit = _pointAt(_start, s, touch: touch);
    if (hit == null) return false;
    if (!s.selection.contains(hit.clip.id)) _ctrl.select({hit.clip.id});
    _volumes.selectPoint(hit.clip.id, hit.point.id);
    _point = hit;
    _pointMoved = false;
    _mode = _DragMode.volume;
    _hold();
    return true;
  }

  void _updatePoint(Offset pos, EditorState s) {
    final (:clip, :point) = _point!;
    final lane = _layoutOf(s).laneOf(clip.trackId);
    final band = lane == null
        ? null
        : volumeBand(lane, clip, _metrics, _vp!.scrollY);
    if (band == null) return;
    var d = pos - _start;
    // A hand that goes up or down does not go sideways, and the other way
    // round.
    if (d.dx.abs() < 5) d = Offset(0, d.dy);
    if (d.dy.abs() < 5 && d.dx != 0) d = Offset(d.dx, 0);
    if (d == Offset.zero && !_pointMoved) return;
    final top = volumeTop(clip);
    final gain = (point.gain - d.dy / (band.$2 - band.$1) * top)
        .clamp(0.0, top)
        .toDouble();
    var at = clip.lineOfPoint(point);
    if (d.dx != 0) {
      at += Flicks.fromSeconds(d.dx / _vp!.pxPerSecond);
      final scenes = ref
          .read(autoVolumeProvider(widget.projectFolder))
          .analysis
          ?.scenes;
      final edges = _snapPoints(s, const {})
        ..addAll([for (final x in scenes ?? const <Scene>[]) x.startFl])
        ..sort();
      at = (_snap(at, edges) ?? _ctrl.snapToFrame(at)).clamp(
        clip.startFl,
        clip.endFl,
      );
    }
    _pointNext = (gain: (gain * 100).round() / 100, fl: at);
    final time = formatTimecode(Flicks.toSeconds(at), s.timeline.fps);
    setState(
      () => _preview = TimelinePreview(
        volume: (
          clip.id,
          point.id,
          '$time · ${formatDecimal(context, _pointNext!.gain, 2)} · '
              '${dbText(context, _pointNext!.gain)}',
        ),
      ),
    );
    _pointSending ??= _sendPoint();
  }

  /// The newest place wins; one command at a time.
  Future<void> _sendPoint() async {
    final hit = _point;
    if (hit != null && !_pointMoved) {
      _pointMoved = true;
      await _ctrl.beginGesture('Volume point');
    }
    while (hit != null && _pointNext != null && mounted) {
      final next = _pointNext!;
      _pointNext = null;
      await _volumes.updatePoint(
        hit.clip.id,
        hit.point.id,
        gain: next.gain,
        timelineFl: next.fl == hit.clip.lineOfPoint(hit.point) ? null : next.fl,
      );
    }
    _pointSending = null;
  }

  /// Near enough to the line of a music clip to add a point to it.
  bool _onLine(TimelineClip c, TrackLane lane, Offset p, double slop) {
    final kf = c.volumeKf;
    final band = volumeBand(lane, c, _metrics, _vp!.scrollY);
    if (band == null || kf == null || !kf.enabled) return false;
    final fl = _vp!.flAt(p.dx);
    final gain = _curves.gainAt(c, fl);
    return gain != null &&
        (volumeY(band, gain, volumeTop(c)) - p.dy).abs() <= slop;
  }

  // ------------------------------------------------------- music regions

  MouseCursor _cursor = MouseCursor.defer;

  RegionUi get _regionUi => ref.read(regionUiProvider(widget.projectFolder));
  RegionUiController get _regions =>
      ref.read(regionUiProvider(widget.projectFolder).notifier);
  RegionActions get _regionActions =>
      RegionActions(context, ref, widget.projectFolder);

  bool _onWave(ClipHit hit, Offset p) {
    final band = waveBand(hit.lane, hit.clip, _metrics, _vp!.scrollY);
    return band != null && p.dy >= band.$1 && p.dy <= band.$2;
  }

  /// Which handle of the phone's draft is dragged; null = one is drawn.
  bool? _handleAtStart;

  /// Start of the drag when a region is drawn.
  int _regionFrom = 0;

  int _regionTime(double x, EditorState s) {
    final fl = math.max(0, _vp!.flAt(x));
    return _snap(fl, _snapPoints(s, const {})) ?? _ctrl.snapToFrame(fl);
  }

  /// The two handles of a phone: true = this drag moves one.
  bool _beginHandle(RegionDraft d, EditorState s) {
    final lane = _layoutOf(s).laneOf(d.trackId);
    final y = _start.dy + _vp!.scrollY;
    if (lane == null || y < lane.top - 8 || y > lane.bottom + 8) return false;
    // The bars lie outside of the region.
    final a = (_start.dx - (_vp!.xOf(d.startFl) - 6)).abs();
    final b = (_start.dx - (_vp!.xOf(d.endFl) + 6)).abs();
    if (math.min(a, b) > 24) return false;
    _handleAtStart = a <= b;
    _mode = _DragMode.region;
    return true;
  }

  void _updateRegion(Offset pos, EditorState s) {
    final d = _regionUi.draft;
    if (_handleAtStart case final atStart?) {
      final c = s.timeline.clipById(d?.clipId ?? '');
      if (d == null || c == null) return;
      final edge = atStart ? d.startFl : d.endFl;
      final moved = Flicks.fromSeconds((pos.dx - _start.dx) / _vp!.pxPerSecond);
      _start = Offset(pos.dx, _start.dy);
      final least = math.min(minMusicRegionFl, c.durationFl);
      _regions.setDraft(
        atStart
            ? d.moved((edge + moved).clamp(c.startFl, d.endFl - least), d.endFl)
            : d.moved(
                d.startFl,
                (edge + moved).clamp(d.startFl + least, c.endFl),
              ),
      );
      return;
    }
    final to = _regionTime(pos.dx, s);
    _regions.setDraft(
      RegionDraft(
        trackId: _hit!.lane.track.id,
        startFl: math.min(_regionFrom, to),
        endFl: math.max(_regionFrom, to),
      ),
    );
  }

  double _edgeSlop(PointerDeviceKind? kind) =>
      kind == PointerDeviceKind.touch ? 22 : 8;

  void _onTapUp(TapUpDetails d, EditorState s) {
    // The two handles wait for their button.
    if (_regionUi.draft?.handles ?? false) return;
    final hit = hitTestClip(
      layout: _layoutOf(s),
      viewport: _vp!,
      point: d.localPosition,
      edgeSlop: 0,
    );
    final region = hit == null
        ? null
        : hitTestRegion(
            hit: hit,
            metrics: _metrics,
            viewport: _vp!,
            point: d.localPosition,
          );
    final touch = d.kind == PointerDeviceKind.touch;
    if (!_ctrlDown && !_shiftDown) {
      final point = _pointAt(d.localPosition, s, touch: touch);
      if (point != null) {
        if (!s.selection.contains(point.clip.id)) {
          _ctrl.select({point.clip.id});
        }
        _volumes.selectPoint(point.clip.id, point.point.id);
        // Phones: the level is changed in the sheet.
        if (touch) _volumes.openPanel();
        return;
      }
      if (_altDown &&
          hit != null &&
          hit.clip.isMusic &&
          ref.read(canAutoVolumeProvider)) {
        _ctrl.select({hit.clip.id});
        unawaited(
          _volumes.addPoint(hit.clip.id, _vp!.flAt(d.localPosition.dx)),
        );
        return;
      }
    }
    if (region != null) {
      final it = (clipId: hit!.clip.id, regionId: region.id);
      if (!_ctrlDown && !_shiftDown) {
        if (region.isMusic) return _regions.select({it});
      } else if (_regionUi.selected.isNotEmpty) {
        return _regions.toggle(it);
      }
    }
    if (hit != null) {
      if (_ctrlDown || _shiftDown) {
        _ctrl.toggleSelection(hit.clip.id);
      } else {
        _ctrl.select({hit.clip.id});
        _volumes.selectPoint(null, null);
      }
    } else {
      _ctrl.clearSelection();
      _regions.clear();
      _ctrl.setPlayhead(_vp!.flAt(d.localPosition.dx));
      _ctrl.saveUiState();
    }
  }

  void _onScaleStart(ScaleStartDetails d, EditorState s) {
    _start = d.pointerCount == 1
        ? (_downPos ?? d.localFocalPoint)
        : d.localFocalPoint;
    _lastScale = 1;
    final kind = d.kind;
    if (d.pointerCount >= 2 || kind == PointerDeviceKind.trackpad) {
      _mode = _DragMode.pinch;
      return;
    }
    final layout = _layoutOf(s);
    final hit = hitTestClip(
      layout: layout,
      viewport: _vp!,
      point: _start,
      edgeSlop: _edgeSlop(kind),
    );
    _hit = hit;
    if (_regionUi.draft case final draft? when draft.handles) {
      if (!_beginHandle(draft, s)) _mode = _DragMode.pan;
      return;
    }
    if (_regionUi.tool && kind != PointerDeviceKind.touch) {
      if (hit == null) return;
      if (!hit.clip.hasAudio) return _regionActions.say(_noSoundText);
      if (_onWave(hit, _start)) {
        if (_beginMute(hit, 5)) return;
        _mode = _DragMode.region;
        _regionFrom = _regionTime(_start.dx, s);
        _hold();
        return;
      }
    }
    if (_beginPoint(s, touch: kind == PointerDeviceKind.touch)) return;
    if (_beginFade(s, touch: kind == PointerDeviceKind.touch)) return;
    if (kind == PointerDeviceKind.touch) {
      // Touch: trim only on the handles of a selected clip; otherwise pan.
      // Moving a clip needs a 300 ms long press (screens/README.md).
      if (hit != null &&
          (s.selection.contains(hit.clip.id) ||
              _regionUi.selected.any((r) => r.clipId == hit.clip.id)) &&
          _beginMute(hit, 16)) {
        return;
      }
      if (hit != null &&
          hit.zone != ClipZone.body &&
          !(_touchFades && hit.clip.hasAudio) &&
          s.selection.contains(hit.clip.id)) {
        _mode = hit.zone == ClipZone.startEdge
            ? _DragMode.trimStart
            : _DragMode.trimEnd;
        _hold();
      } else {
        _mode = _DragMode.pan;
      }
      return;
    }
    if (hit == null) {
      _mode = _DragMode.marquee;
      _baseSelection = _ctrlDown || _shiftDown ? s.selection : const {};
      return;
    }
    if (_beginMute(hit, 5)) return;
    switch (hit.zone) {
      case ClipZone.startEdge:
        _mode = _DragMode.trimStart;
        _hold();
      case ClipZone.endEdge:
        _mode = _DragMode.trimEnd;
        _hold();
      case ClipZone.body:
        _beginMove(hit, s);
    }
  }

  /// Region being resized, its edge and the pending bounds.
  (MuteRegion, ClipZone)? _mute;
  (int, int)? _muteResult;

  bool _beginMute(ClipHit hit, double slop) {
    _mute = hitTestMuteEdge(
      hit: hit,
      metrics: _metrics,
      viewport: _vp!,
      point: _start,
      edgeSlop: slop,
    );
    if (_mute == null) return false;
    _mode = _DragMode.mute;
    _hold();
    return true;
  }

  String get _noSoundText => AppLocalizations.of(context).mregNoSound;

  void _updateMute(Offset pos, EditorState s) {
    final (m, edge) = _mute!;
    final c = _hit!.clip;
    final delta = c.toSource(
      Flicks.fromSeconds((pos.dx - _start.dx) / _vp!.pxPerSecond),
    );
    // The engine refuses shorter ones, or makes them longer.
    final min = m.isMusic
        ? math.min(c.toSource(minMusicRegionFl), m.srcEndFl - m.srcStartFl)
        : Flicks.fromSeconds(0.02);
    // Music and words may lie over each other.
    final others = c.mutes.where((o) => o.isMusic == m.isMusic && o.id != m.id);
    int near(int src) {
      if (!m.isMusic) return src;
      final fl = _snap(c.lineAt(src), _snapPoints(s, const {}));
      return fl == null ? src : c.sourceAt(fl);
    }

    final gap = Flicks.fromSeconds(0.001); // touching regions would join
    var a = m.srcStartFl, b = m.srcEndFl;
    if (edge == ClipZone.startEdge) {
      var low = c.srcInFl;
      for (final o in others) {
        if (o.srcEndFl <= a) low = math.max(low, o.srcEndFl + gap);
      }
      a = math.max(low, math.min(near(a + delta), b - min));
    } else {
      var high = c.srcOutFl;
      for (final o in others) {
        if (o.srcStartFl >= b) high = math.min(high, o.srcStartFl - gap);
      }
      b = math.min(high, math.max(near(b + delta), a + min));
    }
    _muteResult = (a, b);
    setState(() => _preview = TimelinePreview(mute: (m.id, a, b)));
  }

  void _beginMove(ClipHit hit, EditorState s) {
    _mode = _DragMode.move;
    _hold();
    _hit = hit;
    if (!s.selection.contains(hit.clip.id)) {
      final next = _ctrlDown || _shiftDown
          ? {...s.selection, hit.clip.id}
          : {hit.clip.id};
      _ctrl.select(next);
      _dragIds = next;
    } else {
      _dragIds = s.selection;
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails d, EditorState s) {
    final vp = _vp!;
    switch (_mode) {
      case _DragMode.pinch:
        var next = vp;
        if (d.scale != _lastScale && d.scale > 0) {
          next = next.zoomAt(
            d.scale / _lastScale,
            d.localFocalPoint.dx,
            _limits(s),
          );
          _lastScale = d.scale;
        }
        next = next.scrollByPx(
          -d.focalPointDelta.dx,
          maxSeconds: _maxScrollSeconds(s, next),
        );
        _setViewport(next);
      case _DragMode.pan:
        final layout = _layoutOf(s);
        final maxY = math.max(0.0, layout.contentHeight - _canvasSize.height);
        _setViewport(
          vp
              .scrollByPx(
                -d.focalPointDelta.dx,
                maxSeconds: _maxScrollSeconds(s, vp),
              )
              .copyWith(
                scrollY: (vp.scrollY - d.focalPointDelta.dy).clamp(0.0, maxY),
              ),
          persist: false,
        );
      case _DragMode.move:
        _updateMove(d.localFocalPoint, s);
      case _DragMode.trimStart:
      case _DragMode.trimEnd:
        _updateTrim(d.localFocalPoint, s);
      case _DragMode.marquee:
        final rect = Rect.fromPoints(_start, d.localFocalPoint);
        final hits = clipsInRect(
          layout: _layoutOf(s),
          viewport: vp,
          rect: rect,
        );
        _ctrl.select({..._baseSelection, ...hits});
        setState(() => _preview = TimelinePreview(marquee: rect));
      case _DragMode.mute:
        _updateMute(d.localFocalPoint, s);
      case _DragMode.region:
        _updateRegion(d.localFocalPoint, s);
      case _DragMode.fade:
        _updateFade(d.localFocalPoint, s);
      case _DragMode.volume:
        _updatePoint(d.localFocalPoint, s);
      case _DragMode.none:
        break;
    }
  }

  List<int> _snapPoints(EditorState s, Set<String> exclude) =>
      (s.timeline.edgePoints(exclude: exclude)..add(s.playheadFl))..sort();

  int? _snap(int fl, List<int> points) => snapEnabled && !_altDown
      ? snapTime(
          fl: fl,
          points: points,
          thresholdPx: _mobile ? 12 : 8,
          pxPerSecond: _vp!.pxPerSecond,
        )
      : null;

  /// Pending result of a move gesture: (delta, target track; null = a new
  /// layer).
  (int, String?)? _moveResult;

  void _updateMove(Offset pos, EditorState s) {
    final hit = _hit!;
    final vp = _vp!;
    final anchor = hit.clip;
    final clips = [for (final id in _dragIds) ?s.timeline.clipById(id)];
    if (clips.isEmpty) return;
    var delta = Flicks.fromSeconds((pos.dx - _start.dx) / vp.pxPerSecond);
    final minStart = clips.map((c) => c.startFl).reduce(math.min);
    if (minStart + delta < 0) delta = -minStart;

    // Snap the anchor's start or end, whichever is closer.
    final points = _snapPoints(s, _dragIds);
    int? snapped;
    final ss = _snap(anchor.startFl + delta, points);
    final se = _snap(anchor.endFl + delta, points);
    if (ss != null &&
        (se == null ||
            (ss - anchor.startFl - delta).abs() <=
                (se - anchor.endFl - delta).abs())) {
      delta = ss - anchor.startFl;
      snapped = ss;
    } else if (se != null) {
      delta = se - anchor.endFl;
      snapped = se;
    }
    if (minStart + delta < 0) delta = -minStart;

    // Single clip may change track (compatible kinds only).
    var targetTrack = anchor.trackId;
    var lift = false;
    if (clips.length == 1) {
      final layout = _layoutOf(s);
      final lane = layout.laneAt(pos.dy + vp.scrollY);
      if (lane != null && _accepts(lane.track.kind, anchor.kind)) {
        targetTrack = lane.track.id;
      } else if (anchor.hasVideo &&
          anchor.trackId == 't_main' &&
          pos.dy + vp.scrollY < layout.laneOf('t_main')!.top) {
        // Above the main track, on no layer: the top one takes it, or a new
        // one.
        final top = s.timeline.numbered(TrackKind.overlay).lastOrNull;
        lift = top == null;
        targetTrack = top?.id ?? anchor.trackId;
      }
    }
    _moveResult = (delta, lift ? null : targetTrack);
    setState(() {
      _newLayer = lift;
      _preview = TimelinePreview(
        placements: {
          for (final c in clips)
            c.id: ClipPlacement(
              trackId: clips.length == 1 ? targetTrack : c.trackId,
              startFl: c.startFl + delta,
              durationFl: c.durationFl,
              srcInFl: c.srcInFl,
            ),
        },
        ghosts: {for (final c in clips) c.id},
        snapFl: snapped,
      );
    });
  }

  static bool _accepts(TrackKind track, String clipKind) => switch (track) {
    TrackKind.main ||
    TrackKind.overlay => clipKind == 'video' || clipKind == 'image',
    TrackKind.audio => clipKind == 'audio',
    TrackKind.text => clipKind == 'text',
    TrackKind.subtitle => false,
  };

  /// Pending trim delta (timeline flicks).
  int? _trimDelta;

  /// The end of a partial media was reached in this drag.
  bool _limitTold = false;

  void _updateTrim(Offset pos, EditorState s) {
    final hit = _hit;
    if (hit == null) return;
    final c = hit.clip;
    final vp = _vp!;
    final wanted = Flicks.fromSeconds((pos.dx - _start.dx) / vp.pxPerSecond);
    final clips = hit.lane.track.clips;
    final i = clips.indexWhere((x) => x.id == c.id);
    final isMain = hit.lane.track.kind == TrackKind.main;
    final limits = trimLimitsOf(
      c,
      frameFl: s.timeline.frameFl,
      ripples: isMain,
      previousEndFl: i > 0 ? clips[i - 1].endFl : 0,
      nextStartFl: i >= 0 && i + 1 < clips.length ? clips[i + 1].startFl : null,
    );
    final points = _snapPoints(s, {c.id});
    int? snapped;
    late int delta, newIn, newDuration, newStart;
    late bool atLimit;
    if (_mode == _DragMode.trimStart) {
      delta = limits.clampStart(wanted);
      if (!isMain) {
        final sn = _snap(c.startFl + delta, points);
        if (sn != null) {
          delta = limits.clampStart(sn - c.startFl);
          if (c.startFl + delta == sn) snapped = sn;
        }
      }
      atLimit =
          limits.startPartial && delta == limits.start.$1 && wanted <= delta;
      newIn = c.srcInFl + c.toSource(delta);
      newDuration = c.durationFl - delta;
      // Main track ripples: the clip keeps its start, the rest shifts.
      newStart = isMain ? c.startFl : c.startFl + delta;
    } else {
      delta = limits.clampEnd(wanted);
      final sn = _snap(c.endFl + delta, points);
      if (sn != null) {
        delta = limits.clampEnd(sn - c.endFl);
        if (c.endFl + delta == sn) snapped = sn;
      }
      atLimit = limits.endPartial && delta == limits.end.$2 && wanted >= delta;
      newIn = c.srcInFl;
      newDuration = c.durationFl + delta;
      newStart = c.startFl;
    }
    if (atLimit && !_limitTold) {
      // Once for the whole drag.
      _limitTold = true;
      if (_mobile) HapticFeedback.lightImpact();
      _ctrl.reportPartialMedia();
    }
    _trimDelta = delta;
    final placements = <String, ClipPlacement>{
      c.id: ClipPlacement(
        trackId: c.trackId,
        startFl: newStart,
        durationFl: newDuration,
        srcInFl: newIn,
      ),
    };
    if (isMain) {
      final shift = newDuration - c.durationFl;
      for (final o in hit.lane.track.clips) {
        if (o.startFl > c.startFl) {
          placements[o.id] = ClipPlacement(
            trackId: o.trackId,
            startFl: o.startFl + shift,
            durationFl: o.durationFl,
            srcInFl: o.srcInFl,
          );
        }
      }
    }
    setState(
      () => _preview = TimelinePreview(
        placements: placements,
        snapFl: snapped,
        trim: c.isPartial
            ? _trimPreview(c, limits, delta, newStart, newDuration, atLimit)
            : null,
      ),
    );
  }

  /// What is left of a partial media around the clip being trimmed.
  TrimPreview _trimPreview(
    TimelineClip c,
    TrimLimits limits,
    int delta,
    int startFl,
    int durationFl,
    bool atLimit,
  ) {
    final l = AppLocalizations.of(context);
    final atStart = _mode == _DragMode.trimStart;
    final endFl = startFl + durationFl;
    return TrimPreview(
      clipId: c.id,
      atStart: atStart,
      fromFl: startFl + limits.start.$1 - (atStart ? delta : 0),
      // A song that repeats has no far end to show.
      toFl: limits.endPartial || !c.loop
          ? endFl + limits.end.$2 - (atStart ? 0 : delta)
          : endFl,
      edgeWasFl: atStart ? c.startFl : c.endFl,
      limitLabel: !atLimit
          ? null
          : delta == 0
          ? l.trimPackageEnd
          : l.trimPackageEndBy(
              formatDecimal(context, Flicks.toSeconds(delta.abs()), 2),
            ),
    );
  }

  Future<void> _onScaleEnd(EditorState s) async {
    final mode = _mode;
    _mode = _DragMode.none;
    final hit = _hit;
    switch (mode) {
      case _DragMode.move:
        final r = _moveResult;
        if (r != null && hit != null) {
          final (delta, track) = r;
          if (_dragIds.length == 1 &&
              (delta != 0 || track != hit.clip.trackId)) {
            final at = hit.clip.startFl + delta;
            await (track == null
                ? _ctrl.liftToOverlay(hit.clip.id, at)
                : _ctrl.moveClip(hit.clip.id, track, at));
          } else if (_dragIds.length > 1 && delta != 0) {
            await _ctrl.moveClips(_dragIds.toList(), delta);
          }
        }
      case _DragMode.trimStart:
      case _DragMode.trimEnd:
        final delta = _trimDelta;
        if (delta != null && delta != 0 && hit != null) {
          await _ctrl.trimClip(
            hit.clip.id,
            mode == _DragMode.trimStart ? 'start' : 'end',
            delta,
            quiet: _limitTold,
          );
        }
      case _DragMode.mute:
        final r = _muteResult;
        final m = _mute?.$1;
        if (r != null &&
            m != null &&
            hit != null &&
            r != (m.srcStartFl, m.srcEndFl)) {
          final done = await ref
              .read(regionEditorProvider(widget.projectFolder))
              .setSource(hit.clip.id, m.id, r.$1, r.$2);
          if (mounted && m.isMusic) _regionActions.report(done);
        }
      case _DragMode.region:
        final d = _regionUi.draft;
        if (_handleAtStart == null && d != null) {
          await _regionActions.create(d.startFl, d.endFl, trackId: d.trackId);
          if (mounted) _regions.setDraft(null);
        }
      case _DragMode.fade:
        final r = _fadeResult;
        final f = _fade;
        if (r != null && f != null && r != f.clip.fades) {
          await _ctrl.setFade(
            [f.clip.id],
            inFl: f.atStart ? r.$1 : null,
            outFl: f.atStart ? null : r.$2,
          );
        }
      case _DragMode.volume:
        await _pointSending;
        if (_pointMoved) await _ctrl.endGesture();
      case _DragMode.pan:
      case _DragMode.pinch:
        _setViewport(_vp!);
      default:
        break;
    }
    _release();
    _moveResult = null;
    _trimDelta = null;
    _limitTold = false;
    _mute = null;
    _muteResult = null;
    _handleAtStart = null;
    _fade = null;
    _fadeResult = null;
    _point = null;
    _pointNext = null;
    _hit = null;
    if (mounted) {
      setState(() {
        _preview = TimelinePreview.none;
        _newLayer = false;
      });
    }
  }

  Future<void> _pointMenu(VolumePointHit hit, Offset global) {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final p = overlay.globalToLocal(global);
    return AutoVolumeActions(context, ref, widget.projectFolder).pointMenu(
      hit.clip,
      hit.point,
      RelativeRect.fromLTRB(p.dx, p.dy, p.dx, p.dy),
    );
  }

  // Touch long-press move.
  void _onLongPressStart(LongPressStartDetails d, EditorState s) {
    final hit = hitTestClip(
      layout: _layoutOf(s),
      viewport: _vp!,
      point: d.localPosition,
      edgeSlop: 0,
    );
    if (hit == null) return;
    final point = _pointAt(d.localPosition, s, touch: true);
    if (point != null) {
      HapticFeedback.mediumImpact();
      unawaited(_pointMenu(point, d.globalPosition));
      return;
    }
    if (s.selection.contains(hit.clip.id) &&
        _onLine(hit.clip, hit.lane, d.localPosition, 14)) {
      HapticFeedback.mediumImpact();
      _volumes.openPanel();
      unawaited(_volumes.addPoint(hit.clip.id, _vp!.flAt(d.localPosition.dx)));
      return;
    }
    HapticFeedback.mediumImpact();
    _start = d.localPosition;
    _beginMove(hit, s);
  }

  // ------------------------------------------------------------ build

  void _scrubRuler(double x, EditorState s) {
    final fps = s.timeline.fps.value;
    // Snap the playhead to whole frames.
    final frames = (_vp!.secondsAt(x) * fps).round();
    _ctrl.setPlayhead(Flicks.fromSeconds(math.max(0, frames) / fps));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(editorControllerProvider(widget.projectFolder));
    ref.listen<int?>(
      editorControllerProvider(widget.projectFolder)
          .select((a) => a.value?.playheadFl),
      _followPlayhead,
    );
    ref.listen(
      autoVolumeProvider(widget.projectFolder).select((v) => v.panel),
      (_, open) {
        if (!open) return;
        // The panel takes room from the timeline: measured after that.
        WidgetsBinding.instance.addPostFrameCallback((_) => _showMusic());
      },
    );
    final s = async.value;
    final t = context.ac;
    if (s == null) {
      return ColoredBox(color: t.colors.bg, child: const SizedBox.expand());
    }
    _vp ??= TimelineViewport(
      pxPerSecond: s.zoom > 1 ? s.zoom : defaultPxPerSecond,
    );
    final vp = _vp!;
    final regionUi = ref.watch(regionUiProvider(widget.projectFolder));
    final palette = TimelinePalette(t.colors, t.brightness);
    final stripMode = ref.watch(sceneStripProvider(widget.projectFolder));
    _strip = stripMode == null ? 0 : sceneStripHeight(mobile: _mobile);
    final layout = _layoutOf(s);
    final music = [
      for (final id in s.selection)
        if (s.timeline.clipById(id) case final c? when c.isMusic) c,
    ];
    final point = ref.watch(
      autoVolumeProvider(widget.projectFolder).select((v) => v.point),
    );
    final labelStyle = t.text.caption.copyWith(color: t.colors.text1);
    final rulerStyle = t.text.caption.copyWith(
      color: t.colors.text3,
      fontSize: 10,
    );
    final headerWidth = widget.compact ? 28.0 : AcLayout.trackHeader;

    return ColoredBox(
      key: const ValueKey('timeline'),
      color: t.colors.bg,
      child: LayoutBuilder(
        builder: (context, box) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.compact)
              SizedBox(
                height: AcLayout.timelineToolbar,
                child: _TimelineToolbar(
                  state: s,
                  snapEnabled: snapEnabled,
                  onSnap: () => setState(() => snapEnabled = !snapEnabled),
                  onZoomIn: () => zoomBy(1.5),
                  onZoomOut: () => zoomBy(1 / 1.5),
                  onFit: zoomToFit,
                  onRecord: widget.onRecord,
                  regionTool: regionUi.tool,
                  onRegionTool: _regions.setTool,
                  onAddTitle: widget.onAddTitle,
                  onSplit: () => _split(s),
                  onDelete: () {
                    if (!_volumes.deletePoint()) _ctrl.deleteSelection();
                  },
                  autoVolume: music.isEmpty || music.length < s.selection.length
                      ? null
                      : _AutoVolumeTools(
                          projectId: widget.projectFolder,
                          clip: music.first,
                          playheadFl: s.playheadFl,
                          levelAt: (c, fl) => _curves.gainAt(c, fl),
                        ),
                  onDuplicate: () => _duplicate(s),
                ),
              ),
            SizedBox(
              height: AcLayout.timelineRuler,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: headerWidth,
                    child: AcPanel(
                      border: const AcBorderSides(right: true, bottom: true),
                      child: const SizedBox.expand(),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      key: const ValueKey('timeline-ruler'),
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) => _scrubRuler(d.localPosition.dx, s),
                      onHorizontalDragUpdate: (d) =>
                          _scrubRuler(d.localPosition.dx, s),
                      onHorizontalDragEnd: (_) => _ctrl.saveUiState(),
                      child: CustomPaint(
                        painter: TimeRulerPainter(
                          viewport: vp,
                          fps: s.timeline.fps,
                          playheadFl: s.playheadFl,
                          palette: palette,
                          labelStyle: rulerStyle,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Phone with a sheet open: the little height left goes to the tracks.
            if (!widget.compact || box.maxHeight >= 120)
              SizedBox(
                height: widget.compact ? 28 : AcLayout.subclipStrip,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: headerWidth,
                      child: AcPanel(
                        border: const AcBorderSides(right: true, bottom: true),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AcSpace.s3,
                        ),
                        child: widget.compact
                            ? const SizedBox.expand()
                            : Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  AppLocalizations.of(context).subclips,
                                  style: t.text.caption.copyWith(
                                    color: t.colors.text2,
                                  ),
                                ),
                              ),
                      ),
                    ),
                    Expanded(
                      child: SubclipStrip(
                        state: s,
                        controller: _ctrl,
                        viewport: vp,
                        touch: _mobile,
                        snap: (fl) => _snap(fl, _snapPoints(s, const {})) ?? fl,
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: headerWidth,
                    child: ClipRect(
                      child: _TrackHeaders(
                        timeline: s.timeline,
                        layout: layout,
                        scrollY: vp.scrollY,
                        compact: widget.compact,
                        palette: palette,
                        onToggleMute: (track) => _ctrl.execute({
                          'cmd': 'track.set_muted',
                          'trackId': track.id,
                          'muted': !track.muted,
                        }),
                      ),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        _canvasSize = constraints.biggest;
                        return DragTarget<Object>(
                          key: _canvasKey,
                          onWillAcceptWithDetails: (d) =>
                              d.data is MediaDragData ||
                              d.data is MusicDragData,
                          onMove: (d) {
                            final box =
                                context.findRenderObject() as RenderBox?;
                            if (box == null) return;
                            final at = box.globalToLocal(d.offset);
                            final data = d.data;
                            setState(() {
                              _dropX = at.dx;
                              _newLayer =
                                  data is MediaDragData &&
                                  data.kind != MediaKind.audio &&
                                  _isNewLayer(at.dy, s);
                            });
                          },
                          onLeave: (_) => setState(() {
                            _dropX = null;
                            _newLayer = false;
                          }),
                          onAcceptWithDetails: (d) {
                            final box =
                                context.findRenderObject() as RenderBox?;
                            setState(() {
                              _dropX = null;
                              _newLayer = false;
                            });
                            if (box == null) return;
                            final at = box.globalToLocal(d.offset);
                            switch (d.data) {
                              case final MediaDragData m:
                                _dropMedia(m, at, s);
                              case final MusicDragData m:
                                addSongs(
                                  this.context,
                                  ref,
                                  widget.projectFolder,
                                  m.songs,
                                  atFl: _dropFl(at.dx, s),
                                );
                            }
                          },
                          builder: (context, _, _) => Listener(
                            onPointerSignal: (e) => _onPointerSignal(e, s),
                            onPointerDown: (e) => _downPos = e.localPosition,
                            onPointerHover: (e) => _onHover(e.localPosition, s),
                            child: MouseRegion(
                              cursor: _cursor,
                              child: RawGestureDetector(
                                behavior: HitTestBehavior.opaque,
                                gestures: _gestures(s),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    RepaintBoundary(
                                      child: CustomPaint(
                                        key: const ValueKey('timeline-canvas'),
                                        painter: TimelineTracksPainter(
                                          model: s.timeline,
                                          layout: layout,
                                          viewport: vp,
                                          selection: s.selection,
                                          aiTouched: ref.watch(
                                            aiTouchedProvider(
                                              widget.projectFolder,
                                            ),
                                          ),
                                          playheadFl: s.playheadFl,
                                          palette: palette,
                                          metrics: _metrics,
                                          labelStyle: labelStyle,
                                          preview: _preview,
                                          visuals: ref.watch(
                                            mediaVisualsProvider(
                                              widget.projectFolder,
                                            ),
                                          ),
                                          mutedLabel: AppLocalizations.of(
                                            context,
                                          ).chipMuted,
                                          longerLabel: (seconds) =>
                                              AppLocalizations.of(context)
                                                  .musicChipLonger(seconds),
                                          gapLabel: AppLocalizations.of(context)
                                              .layerGapChip,
                                          bannedLabel: AppLocalizations.of(
                                            context,
                                          ).musicChipBanned,
                                          banned: ref.watch(
                                            bannedSongsProvider,
                                          ),
                                          hovered: _hovered,
                                          regions: regionUi.selected,
                                          draft: regionUi.draft,
                                          volumes: _curves,
                                          volumePoint: point == null
                                              ? null
                                              : (point.clipId, point.pointId),
                                          volumeLabel: (c) =>
                                              _volumeLabel(c, s),
                                          touchFades:
                                              _mobile &&
                                              ref.watch(
                                                inspectorUiProvider(
                                                  widget.projectFolder,
                                                ).select((u) => u.fadeDrag),
                                              ),
                                          decimalComma:
                                              Localizations.localeOf(context)
                                                  .languageCode ==
                                              'vi',
                                        ),
                                      ),
                                    ),
                                    VoiceGrowingClip(
                                      projectId: widget.projectFolder,
                                      timeline: s.timeline,
                                      layout: layout,
                                      viewport: vp,
                                      height: _metrics.heightOf(
                                        TrackKind.audio,
                                      ),
                                    ),
                                    if (stripMode != null)
                                      Positioned(
                                        left: 0,
                                        right: 0,
                                        top: layout.stripTop - vp.scrollY,
                                        height: layout.strip,
                                        child: SceneStrip(
                                          projectId: widget.projectFolder,
                                          mode: stripMode,
                                          viewport: vp,
                                          width: _canvasSize.width,
                                          levels: _stripLevels(
                                            stripMode,
                                            music.firstOrNull,
                                          ),
                                        ),
                                      ),
                                    if (s.range case final r?)
                                      RangeOverlay(viewport: vp, range: r),
                                    if (_dropX != null)
                                      Positioned(
                                        left: _dropX! - 1,
                                        top: 0,
                                        bottom: 0,
                                        width: 2,
                                        child: ColoredBox(
                                          color: t.colors.accent,
                                        ),
                                      ),
                                    if (_newLayer)
                                      _NewLayerLine(
                                        top:
                                            layout.laneOf('t_main')!.top -
                                            vp.scrollY,
                                      ),
                                    if (s.timeline.clipCount == 0)
                                      widget.emptyState ??
                                          IgnorePointer(
                                            child: Center(
                                              child: Text(
                                                AppLocalizations.of(context)
                                                    .timelineEmpty,
                                                style: t.text.caption.copyWith(
                                                  color: t.colors.text3,
                                                ),
                                              ),
                                            ),
                                          ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            if (!widget.compact)
              SizedBox(
                height: AcLayout.timelineOverview,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: headerWidth,
                      child: AcPanel(
                        border: const AcBorderSides(top: true, right: true),
                        child: const SizedBox.expand(),
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, c) => GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (d) =>
                              _jumpOverview(d.localPosition.dx, c.maxWidth, s),
                          onHorizontalDragUpdate: (d) =>
                              _jumpOverview(d.localPosition.dx, c.maxWidth, s),
                          child: Semantics(
                            label: AppLocalizations.of(context).overviewBar,
                            child: CustomPaint(
                              painter: TimelineOverviewPainter(
                                model: s.timeline,
                                viewport: vp,
                                viewWidth: _canvasSize.width,
                                palette: palette,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The levels the clip was made with, else those of the settings.
  VolumeLevels _stripLevels(VolumeMode mode, TimelineClip? c) {
    final now = ref.watch(volumeLevelsProvider)[mode]!;
    final kf = c?.volumeKf;
    return kf?.mode == mode ? kf!.levels ?? now : now;
  }

  String _volumeLabel(TimelineClip c, EditorState s) {
    final l = AppLocalizations.of(context);
    final kf = c.volumeKf!;
    final n = kf.inside.length;
    return [
      switch (kf.mode) {
        VolumeMode.voice => l.avolChipVoice(n),
        VolumeMode.scenes => l.avolChipScenes(n),
        null => l.avolChipManual(n),
      },
      if (s.volumeStatus[c.id]?.stale ?? false) l.avolChipStale,
    ].join(' · ');
  }

  void _jumpOverview(double x, double width, EditorState s) {
    final vp = _vp!;
    final span = TimelineOverviewPainter.spanSeconds(
      s.timeline,
      vp,
      _canvasSize.width,
    );
    final center = x / width * span;
    final half = _canvasSize.width / vp.pxPerSecond / 2;
    _setViewport(
      vp.copyWith(scrollSeconds: math.max(0, center - half)),
      persist: false,
    );
  }

  Map<Type, GestureRecognizerFactory> _gestures(EditorState s) => {
    TapGestureRecognizer:
        GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
          TapGestureRecognizer.new,
          (r) => r
            ..onTapUp = ((d) => _onTapUp(d, s))
            ..onSecondaryTapUp = ((d) => _onSecondaryTap(d, s)),
        ),
    LongPressGestureRecognizer:
        GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
          () => LongPressGestureRecognizer(
            duration: const Duration(milliseconds: 300),
            supportedDevices: {PointerDeviceKind.touch},
          ),
          (r) => r
            ..onLongPressStart = ((d) => _onLongPressStart(d, s))
            ..onLongPressMoveUpdate = ((d) {
              if (_mode == _DragMode.move) _updateMove(d.localPosition, s);
            })
            ..onLongPressEnd = ((_) => _onScaleEnd(s)),
        ),
    ScaleGestureRecognizer:
        GestureRecognizerFactoryWithHandlers<ScaleGestureRecognizer>(
          ScaleGestureRecognizer.new,
          (r) => r
            ..onStart = ((d) => _onScaleStart(d, s))
            ..onUpdate = ((d) => _onScaleUpdate(d, s))
            ..onEnd = ((_) => _onScaleEnd(s)),
        ),
  };

  /// Media tile dropped at [local] (canvas coords): insert on the lane under
  /// the pointer when it accepts the media, else on the default track.
  void _dropMedia(MediaDragData data, Offset local, EditorState s) {
    final vp = _vp;
    if (vp == null) return;
    final lane = _layoutOf(s).laneAt(local.dy + vp.scrollY);
    final audio = data.kind == MediaKind.audio;
    final place = audio || s.timeline.clipCount == 0
        ? null
        : _layerAt(local.dy, s);
    if (place != null) {
      _ctrl.addOverlay(
        data.mediaId,
        atFl: _dropFl(local.dx, s),
        trackId: place.trackId,
      );
      return;
    }
    final kind = lane?.track.kind;
    final accepts = audio
        ? kind == TrackKind.audio
        : kind == TrackKind.main || kind == TrackKind.overlay;
    _ctrl.insertMedia(
      data.mediaId,
      trackId: accepts ? lane!.track.id : null,
      atFl: _dropFl(local.dx, s),
    );
  }

  bool _isNewLayer(double y, EditorState s) {
    if (s.timeline.clipCount == 0) return false;
    final place = _layerAt(y, s);
    return place != null && place.trackId == null;
  }

  /// Whole frame under canvas x.
  int _dropFl(double x, EditorState s) {
    final fps = s.timeline.fps.value;
    final frames = ((_vp?.secondsAt(x) ?? 0) * fps).round();
    return Flicks.fromSeconds(math.max(0, frames) / fps);
  }

  /// Right-click menu on a clip (editor.html "Menu ngữ cảnh").
  Future<void> _onSecondaryTap(TapUpDetails d, EditorState s) async {
    final hit = hitTestClip(
      layout: _layoutOf(s),
      viewport: _vp!,
      point: d.localPosition,
      edgeSlop: 0,
    );
    if (hit == null) return;
    final clip = hit.clip;
    if (_pointAt(d.localPosition, s, touch: false) case final point?) {
      if (!s.selection.contains(clip.id)) _ctrl.select({clip.id});
      return _pointMenu(point, d.globalPosition);
    }
    if (!s.selection.contains(clip.id)) _ctrl.select({clip.id});
    final sel = s.selection.contains(clip.id) ? s.selection : {clip.id};
    final l = AppLocalizations.of(context);
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final pos = overlay.globalToLocal(d.globalPosition);
    final clips = [for (final id in sel) ?s.timeline.clipById(id)];
    final layer = hit.lane.track.kind == TrackKind.overlay;
    final audible = clips.where((c) => c.hasAudio).toList();
    final allMuted = audible.isNotEmpty && audible.every((c) => c.muted);
    PopupMenuItem<String> item(String v, String text, {bool on = true}) =>
        PopupMenuItem(
          value: v,
          enabled: on,
          height: 32,
          child: Text(text, key: ValueKey('clip-menu-$v')),
        );
    final position = RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx, pos.dy);
    final region = hitTestRegion(
      hit: hit,
      metrics: _metrics,
      viewport: _vp!,
      point: d.localPosition,
    );
    if (region != null && region.isMusic) {
      return _regionMenu(clip, region, position, (v, text) => item(v, text));
    }
    final canVolume = ref.read(canAutoVolumeProvider);
    final needsFile = s.media.any((m) => m.id == clip.mediaId && m.needsFile);
    final action = await showMenu<String>(
      context: context,
      position: position,
      items: [
        item('split', l.actionSplit, on: sel.length == 1),
        item('duplicate', l.actionDuplicate, on: sel.length == 1),
        item('delete', l.actionDelete),
        if (needsFile) item('relink', l.relinkMenu),
        const PopupMenuDivider(),
        item(
          'mute',
          allMuted ? l.menuUnmute : l.menuMute,
          on: audible.isNotEmpty,
        ),
        item(
          'detach',
          l.toolDetach,
          on: sel.length == 1 && clip.canDetachAudio,
        ),
        item(
          'extract',
          l.musicExtract,
          on: sel.length == 1 && clip.hasAudioTab && clip.sourceHasAudio,
        ),
        item('volume', l.menuVolume, on: audible.isNotEmpty),
        if (clips.every((c) => c.isMusic)) ...[
          item(
            'auto-voice',
            '${clips.every((c) => c.volumeKf?.mode == VolumeMode.voice) ? '✓ ' : ''}${l.avolVoice}',
            on: canVolume,
          ),
          item(
            'auto-scenes',
            canVolume ? l.musicScenes : l.avolNeedUpdate,
            on: canVolume,
          ),
        ],
        item('speed', l.menuSpeed, on: clips.any((c) => c.hasSpeed)),
        if (region != null) item('to-music', l.mregToMusic),
        item('music-region', l.mregCreate, on: clip.hasAudio),
        item('captions', l.capAuto, on: audible.isNotEmpty),
        item('profanity', l.badScan, on: audible.isNotEmpty),
        if (clip.isText)
          item('font', l.menuFont, on: sel.length == 1)
        else
          item('picture', l.menuPicture, on: sel.length == 1 && clip.hasVideo),
        if (clip.hasVideo) item('layout', l.layoutMenu),
        if (layer) ...[
          const PopupMenuDivider(),
          item('corner', l.layerMenuPlace, on: clip.regions.isEmpty),
          item('up', l.layerUp, on: sel.length == 1),
          item('down', l.layerDown, on: sel.length == 1),
          item('top', l.layerTop, on: sel.length == 1),
          item('bottom', l.layerBottom, on: sel.length == 1),
          item(
            'cover',
            l.layerCover,
            on:
                sel.length == 1 &&
                clip.kind == 'image' &&
                s.timeline.mainEndFl > 0,
          ),
          item('to-main', l.layerToMain, on: sel.length == 1),
        ],
        if (hit.lane.track.kind == TrackKind.main)
          item('background', l.menuBackground),
      ],
    );
    if (!mounted || action == null) return;
    final ui = ref.read(inspectorUiProvider(widget.projectFolder).notifier);
    switch (action) {
      case 'corner':
        final anchor = await showMenu<Anchor>(
          context: context,
          position: position,
          items: [
            for (final a in Anchor.values)
              PopupMenuItem(
                value: a,
                height: 32,
                child: Text(
                  anchorName(l, a),
                  key: ValueKey('clip-menu-anchor-${a.name}'),
                ),
              ),
          ],
        );
        if (anchor == null || !mounted) return;
        await _ctrl.placeOverlay([
          for (final c in clips)
            if (c.regions.isEmpty && s.timeline.isOverlay(c)) c.id,
        ], anchor);
      case 'up' || 'down' || 'top' || 'bottom':
        await _ctrl.reorderOverlay(clip.id, action);
      case 'cover':
        await _ctrl.coverVideo(clip.id);
      case 'to-main':
        await _ctrl.moveClip(clip.id, 't_main', clip.startFl);
      case 'to-music':
        final it = (clipId: clip.id, regionId: region!.id);
        _regions.select({it});
        await _regionActions.update(s.timeline.regionsOf({it}), {
          'purpose': 'music',
        });
      case 'music-region':
        // The marked range when it is here, else 5 s around the click.
        final range = s.range;
        final (
          from,
          to,
        ) = range != null && range.$1 < clip.endFl && range.$2 > clip.startFl
            ? range
            : () {
                final length = math.min(5 * Flicks.perSecond, clip.durationFl);
                final a = (_vp!.flAt(d.localPosition.dx) - length ~/ 2).clamp(
                  clip.startFl,
                  clip.endFl - length,
                );
                return (a, a + length);
              }();
        await _regionActions.create(from, to, trackId: clip.trackId);
      case 'layout':
        await openLayout(context, ref, widget.projectFolder, clip);
      case 'split':
        await _ctrl.execute({
          'cmd': 'clip.split',
          'clipId': clip.id,
          'atFl': s.playheadFl,
        });
      case 'duplicate':
        await _ctrl.execute({'cmd': 'clip.duplicate', 'clipId': clip.id});
      case 'delete':
        await _ctrl.deleteSelection();
      case 'relink':
        await relinkInEditor(
          context,
          widget.projectFolder,
          only: {clip.mediaId},
        );
      case 'mute':
        await _ctrl.setMuted([for (final c in audible) c.id], !allMuted);
      case 'detach':
        final id = await _ctrl.detachAudio(clip.id);
        if (id != null) _ctrl.select({id});
      case 'extract':
        await showExtractDialog(
          context,
          ref,
          clipId: clip.id,
          purpose: ExtractPurpose.library,
        );
      case 'volume':
        ui.open(sel.length == 1 ? clip.kind : 'multi', InspectorTab.audio);
      case 'auto-voice':
        final act = AutoVolumeActions(context, ref, widget.projectFolder);
        final ids = [for (final c in clips) c.id];
        await (clips.every((c) => c.volumeKf?.mode == VolumeMode.voice)
            ? act.clear(ids)
            : act.apply(VolumeMode.voice, clipIds: ids));
      case 'auto-scenes':
        _volumes.openPanel();
      case 'speed':
        ui.openSpeed(sel.length == 1 ? clip.kind : 'multi');
      case 'background':
        ui.openBackground(project: false);
      case 'captions':
        await CaptionActions(
          context,
          ref,
          widget.projectFolder,
        ).generate(clipIds: [for (final c in audible) c.id]);
      case 'profanity':
        await ProfanityActions(
          context,
          ref,
          widget.projectFolder,
        ).scan(clipIds: [for (final c in audible) c.id]);
      case 'font':
        ui.openFontPicker(clip.id);
      case 'picture':
        ui.open(clip.kind, InspectorTab.picture);
    }
  }

  /// Right-click on a music region (F-055 2a).
  Future<void> _regionMenu(
    TimelineClip clip,
    MuteRegion region,
    RelativeRect position,
    PopupMenuItem<String> Function(String value, String text) item,
  ) async {
    final it = (clipId: clip.id, regionId: region.id);
    if (!_regionUi.selected.contains(it)) _regions.select({it});
    final l = AppLocalizations.of(context);
    List<TimelineMute> chosen() =>
        ref.read(selectedRegionsProvider(widget.projectFolder));
    final one = chosen().length == 1 ? chosen().single : null;
    final music = one == null
        ? null
        : ref
              .read(editorControllerProvider(widget.projectFolder))
              .requireValue
              .timeline
              .musicOf(one);
    final action = await showMenu<String>(
      context: context,
      position: position,
      items: [
        if (one != null) item('region-replace', l.mregReplace),
        item('region-listen', l.mregListen),
        if (music != null) ...[
          if (music.drift) item('region-realign', l.mregRealign),
          item('region-clear', l.mregClear),
        ],
        const PopupMenuDivider(),
        item('region-to-word', l.mregToWord),
        item(
          'region-delete',
          one != null ? l.mregDelete : l.mregDeleteMany('${chosen().length}'),
        ),
      ],
    );
    if (!mounted || action == null) return;
    final act = _regionActions;
    final edit = ref.read(regionEditorProvider(widget.projectFolder));
    switch (action) {
      case 'region-replace':
        await act.replace();
      case 'region-listen':
        act.listen();
      case 'region-realign':
        await edit.realign(one!);
      case 'region-clear':
        await edit.clearMusic(one!);
      case 'region-to-word':
        await act.update(
          [
            for (final m in chosen())
              if (m.region.isMusic) m,
          ],
          {'purpose': 'word'},
        );
      case 'region-delete':
        act.remove();
    }
  }

  Future<void> _split(EditorState s) async {
    final sel = s.selection.length == 1 ? s.selection.first : null;
    await _ctrl.execute({
      'cmd': 'clip.split',
      'clipId': ?sel,
      'atFl': s.playheadFl,
    });
  }

  Future<void> _duplicate(EditorState s) async {
    if (s.selection.length != 1) return;
    await _ctrl.execute({'cmd': 'clip.duplicate', 'clipId': s.selection.first});
  }
}

/// Drop line above the main track: "＋ Lớp mới".
class _NewLayerLine extends StatelessWidget {
  const _NewLayerLine({required this.top});

  final double top;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Positioned(
      key: const ValueKey('drop-new-layer'),
      left: 0,
      right: 0,
      top: (top - 1).clamp(0.0, double.infinity),
      child: IgnorePointer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(height: 2, color: t.colors.accent),
            AcChip('＋ ${AppLocalizations.of(context).layerNew}', accent: true),
          ],
        ),
      ),
    );
  }
}

class _TrackHeaders extends StatelessWidget {
  const _TrackHeaders({
    required this.timeline,
    required this.layout,
    required this.scrollY,
    required this.compact,
    required this.palette,
    required this.onToggleMute,
  });

  final TimelineModel timeline;
  final TrackLayout layout;
  final double scrollY;
  final bool compact;
  final TimelinePalette palette;
  final ValueChanged<TimelineTrack> onToggleMute;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    String nameOf(TimelineTrack track) => track.kind == TrackKind.main
        ? l.trackMain
        : trackName(l, timeline, track.id);

    return Stack(
      children: [
        if (layout.strip > 0)
          Positioned(
            key: const ValueKey('scene-strip-header'),
            left: 0,
            right: 0,
            top: layout.stripTop - scrollY,
            height: layout.strip,
            child: AcPanel(
              color: t.colors.surface1,
              border: const AcBorderSides(right: true, bottom: true),
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 0 : AcSpace.s3,
              ),
              child: compact
                  ? Center(
                      child: Tooltip(
                        message: l.avolStrip,
                        child: Icon(
                          Icons.movie_filter_outlined,
                          size: 14,
                          color: t.colors.text2,
                        ),
                      ),
                    )
                  : Row(
                      children: [
                        Text(
                          l.avolStrip,
                          style: t.text.caption.copyWith(color: t.colors.text2),
                        ),
                        const SizedBox(width: AcSpace.s3),
                        Expanded(
                          child: Text(
                            l.avolSceneAuto,
                            overflow: TextOverflow.ellipsis,
                            style: t.text.caption.copyWith(
                              color: t.colors.text3,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        for (final lane in layout.lanes)
          Positioned(
            left: 0,
            right: 0,
            top: lane.top - scrollY,
            height: lane.height,
            child: Builder(
              builder: (context) {
                final name = nameOf(lane.track);
                final dot = Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: palette.trackColor(lane.track.kind),
                    shape: BoxShape.circle,
                  ),
                );
                return AcPanel(
                  color: t.colors.surface2,
                  border: const AcBorderSides(right: true, bottom: true),
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 0 : AcSpace.s3,
                  ),
                  child: compact
                      ? Center(
                          child: Tooltip(message: name, child: dot),
                        )
                      : Row(
                          children: [
                            dot,
                            const SizedBox(width: AcSpace.s3),
                            Expanded(
                              child: Text(
                                name,
                                style: t.text.caption.copyWith(
                                  color: t.colors.text2,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (lane.track.kind == TrackKind.main ||
                                lane.track.kind == TrackKind.audio)
                              AcIconButton(
                                icon: lane.track.muted
                                    ? Icons.volume_off
                                    : Icons.volume_up_outlined,
                                tooltip: l.muteTrack,
                                selected: lane.track.muted,
                                onPressed: () => onToggleMute(lane.track),
                              ),
                          ],
                        ),
                );
              },
            ),
          ),
      ],
    );
  }
}

/// "Âm lượng theo cảnh" and the level at the playhead.
class _AutoVolumeTools extends ConsumerWidget {
  const _AutoVolumeTools({
    required this.projectId,
    required this.clip,
    required this.playheadFl,
    required this.levelAt,
  });

  final String projectId;
  final TimelineClip clip;
  final int playheadFl;
  final double? Function(TimelineClip c, int fl) levelAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final can = ref.watch(canAutoVolumeProvider);
    final open = ref.watch(
      autoVolumeProvider(projectId).select((s) => s.panel),
    );
    final ctrl = ref.read(autoVolumeProvider(projectId).notifier);
    final inside = playheadFl >= clip.startFl && playheadFl < clip.endFl;
    final level = inside && (clip.volumeKf?.enabled ?? false)
        ? levelAt(clip, playheadFl)
        : null;
    return Row(
      children: [
        AcIconButton(
          key: const ValueKey('timeline-auto-volume'),
          icon: Icons.auto_graph,
          tooltip: can ? l.avolTitle : l.avolNeedUpdate,
          selected: open,
          onPressed: !can
              ? null
              : open
              ? ctrl.closePanel
              : ctrl.openPanel,
        ),
        if (level != null)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: AcSpace.s3),
              child: Text(
                l.avolLevelAt(formatDecimal(context, level, 2)),
                key: const ValueKey('timeline-music-level'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.text.caption.copyWith(color: t.colors.text2),
              ),
            ),
          ),
      ],
    );
  }
}

class _TimelineToolbar extends StatelessWidget {
  const _TimelineToolbar({
    required this.state,
    required this.snapEnabled,
    required this.onSnap,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onFit,
    required this.onSplit,
    required this.onDelete,
    required this.onDuplicate,
    required this.regionTool,
    required this.onRegionTool,
    this.onAddTitle,
    this.onRecord,
    this.autoVolume,
  });

  /// Shown while music is selected (F-071).
  final Widget? autoVolume;

  final bool regionTool;
  final ValueChanged<bool> onRegionTool;
  final VoidCallback? onRecord;
  final VoidCallback? onAddTitle;

  final EditorState state;
  final bool snapEnabled;
  final VoidCallback onSnap;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onFit;
  final VoidCallback onSplit;
  final VoidCallback onDelete;
  final VoidCallback onDuplicate;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final hasSel = state.selection.isNotEmpty;
    Widget divider() => Container(
      width: 1,
      height: 20,
      margin: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
      color: t.colors.border,
    );
    return AcPanel(
      border: const AcBorderSides(top: true, bottom: true),
      padding: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
      child: Row(
        children: [
          AcIconButton(
            icon: Icons.near_me_outlined,
            tooltip: l.toolSelect,
            shortcut: 'V',
            selected: !regionTool,
            onPressed: () => onRegionTool(false),
          ),
          AcIconButton(
            icon: Icons.volume_off_outlined,
            tooltip: l.toolMuteWord,
            shortcut: 'B',
          ),
          AcIconButton(
            key: const ValueKey('timeline-region-tool'),
            icon: Icons.music_note_outlined,
            tooltip: l.toolMusicRegion,
            shortcut: 'G',
            selected: regionTool,
            onPressed: state.timeline.clipCount > 0
                ? () => onRegionTool(!regionTool)
                : null,
          ),
          divider(),
          AcIconButton(
            icon: Icons.content_cut,
            tooltip: l.actionSplit,
            shortcut: 'S',
            onPressed: state.timeline.clipCount > 0 ? onSplit : null,
          ),
          AcIconButton(
            icon: Icons.delete_outline,
            tooltip: l.actionDelete,
            shortcut: 'Del',
            onPressed: hasSel ? onDelete : null,
          ),
          AcIconButton(
            icon: Icons.copy_outlined,
            tooltip: l.actionDuplicate,
            shortcut: 'Mod+D',
            onPressed: state.selection.length == 1 ? onDuplicate : null,
          ),
          divider(),
          AcIconButton(
            key: const ValueKey('add-title'),
            icon: Icons.title,
            tooltip: l.addTitle,
            onPressed: onAddTitle,
          ),
          Tooltip(
            message: '${l.voiceTitle}  Shift+V',
            child: TextButton.icon(
              key: const ValueKey('timeline-record'),
              onPressed: onRecord,
              icon: Icon(
                Icons.fiber_manual_record,
                size: 12,
                color: t.colors.danger,
              ),
              label: Text(l.voiceTitle),
            ),
          ),
          if (autoVolume case final tools?) ...[
            divider(),
            Expanded(child: tools),
          ] else
            const Spacer(),
          if (hasSel)
            Padding(
              padding: const EdgeInsets.only(right: AcSpace.s3),
              child: AcChip(l.selectedCount(state.selection.length)),
            ),
          AcIconButton(
            key: const ValueKey('timeline-snap'),
            icon: Icons.align_horizontal_center,
            tooltip: l.snap,
            selected: snapEnabled,
            onPressed: onSnap,
          ),
          AcIconButton(
            key: const ValueKey('timeline-zoom-out'),
            icon: Icons.remove,
            tooltip: l.zoomOut,
            shortcut: 'Mod+-',
            onPressed: onZoomOut,
          ),
          AcIconButton(
            key: const ValueKey('timeline-zoom-in'),
            icon: Icons.add,
            tooltip: l.zoomIn,
            shortcut: 'Mod+=',
            onPressed: onZoomIn,
          ),
          AcIconButton(
            icon: Icons.fit_screen_outlined,
            tooltip: l.zoomFit,
            shortcut: 'Shift+Z',
            onPressed: onFit,
          ),
        ],
      ),
    );
  }
}
