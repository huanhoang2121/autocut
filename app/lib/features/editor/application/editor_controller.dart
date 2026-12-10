// Editor session: opens the project through EngineApi, mirrors its JSON into
// a TimelineModel, keeps selection/playhead, and sends edit commands.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Size;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/engine/fake_engine.dart';
import '../../../core/platform/app_paths.dart';
import '../../media/domain/media_item.dart';
import '../domain/clip_transform.dart';
import '../domain/timeline_model.dart';

class EditorState {
  const EditorState({
    required this.handle,
    required this.projectDocId,
    required this.name,
    required this.aspect,
    required this.timeline,
    this.media = const [],
    this.canvasSize = const Size(1080, 1920),
    this.selection = const {},
    this.playheadFl = 0,
    this.zoom = 1,
    this.canUndo = false,
    this.canRedo = false,
    this.revision = 0,
  });

  final ProjectHandle handle;
  final String projectDocId;
  final String name;
  final ProjectAspect aspect;
  final TimelineModel timeline;

  /// Project media pool (F-002 6), in import order.
  final List<MediaItem> media;

  /// Canvas in output pixels (`settings.canvas`, e.g. 1080×1920).
  final Size canvasSize;
  final Set<String> selection;
  final int playheadFl;

  /// Saved timeline zoom (px per second), restored on reopen (F-001 4).
  final double zoom;
  final bool canUndo;
  final bool canRedo;
  final int revision;

  EditorState copyWith({
    String? name,
    ProjectAspect? aspect,
    TimelineModel? timeline,
    List<MediaItem>? media,
    Size? canvasSize,
    Set<String>? selection,
    int? playheadFl,
    double? zoom,
    bool? canUndo,
    bool? canRedo,
    int? revision,
  }) => EditorState(
    handle: handle,
    projectDocId: projectDocId,
    name: name ?? this.name,
    aspect: aspect ?? this.aspect,
    timeline: timeline ?? this.timeline,
    media: media ?? this.media,
    canvasSize: canvasSize ?? this.canvasSize,
    selection: selection ?? this.selection,
    playheadFl: playheadFl ?? this.playheadFl,
    zoom: zoom ?? this.zoom,
    canUndo: canUndo ?? this.canUndo,
    canRedo: canRedo ?? this.canRedo,
    revision: revision ?? this.revision,
  );
}

class EditorController extends AsyncNotifier<EditorState> {
  EditorController(this.projectFolder);

  /// Folder name under `<AppData>/Autocut/projects/`.
  final String projectFolder;

  late EngineApi _engine;
  final _errors = StreamController<EngineException>.broadcast();

  /// Engine errors from user actions (UI shows a snackbar).
  Stream<EngineException> get errors => _errors.stream;

  @override
  Future<EditorState> build() async {
    _engine = await ref.watch(engineProvider.future);
    final paths = await ref.watch(appPathsProvider.future);
    final opened = await _engine.openProject(paths.projectDir(projectFolder));
    final handle = opened.handle;
    final engine = _engine;
    ref.onDispose(() {
      _errors.close();
      // The engine discards an open transaction on close: commit a gesture
      // or batch still in flight first, then save and release the lock.
      unawaited(closeProjectCommitting(engine, handle));
    });
    final doc = await engine.getJson(handle, 'project');
    final sub = engine.events
        .where(
          (e) =>
              e.type == EngineEventType.projectChanged &&
              e.objectId == doc['id'],
        )
        .listen((_) => _reload());
    ref.onDispose(sub.cancel);
    final ui = (doc['ui'] as Map?) ?? const {};
    return _fromDoc(
      EditorState(
        handle: handle,
        projectDocId: doc['id'] as String,
        name: doc['name'] as String,
        aspect: ProjectAspect.portrait,
        timeline: TimelineModel.empty,
        playheadFl: (ui['playheadFl'] as int?) ?? 0,
        zoom: (ui['timelineZoom'] as num?)?.toDouble() ?? 1,
      ),
      doc,
      await engine.getHistory(handle),
    );
  }

  EditorState _fromDoc(EditorState s, JsonMap doc, JsonMap history) {
    final timeline = TimelineModel.fromProjectJson(doc);
    final canvas = (doc['settings'] as Map?)?['canvas'];
    final ids = <String>{
      for (final t in timeline.tracks)
        for (final c in t.clips) c.id,
    };
    return s.copyWith(
      name: doc['name'] as String,
      aspect: ProjectAspect.tryParse(
        (doc['settings'] as Map?)?['aspect'] as String?,
      ),
      timeline: timeline,
      media: MediaItem.listFromProjectJson(doc),
      canvasSize: canvas is List && canvas.length == 2
          ? Size((canvas[0] as num).toDouble(), (canvas[1] as num).toDouble())
          : null,
      selection: s.selection.where(ids.contains).toSet(),
      canUndo: history['canUndo'] as bool? ?? false,
      canRedo: history['canRedo'] as bool? ?? false,
    );
  }

  Future<void>? _pendingReload;

  /// Coalesces bursts of PROJECT_CHANGED events into one re-read.
  Future<void> _reload() => _pendingReload ??= Future(() async {
    _pendingReload = null;
    await _doReload();
  });

  Future<void> _doReload() async {
    if (!ref.mounted) return;
    final s = state.value;
    if (s == null) return;
    try {
      final doc = await _engine.getJson(s.handle, 'project');
      final history = await _engine.getHistory(s.handle);
      final rev = await _engine.getRevision(s.handle);
      final cur = state.value;
      if (cur == null || !ref.mounted) return;
      state = AsyncData(_fromDoc(cur, doc, history).copyWith(revision: rev));
    } on EngineException {
      // Project closed underneath (disposing); ignore.
    }
  }

  EditorState get _s => state.requireValue;

  /// Engine and handle for collaborators (media import).
  EngineApi get engine => _engine;
  ProjectHandle get handle => _s.handle;

  /// Reports an error to the UI (snackbar) without running a command.
  void reportError(EngineException e) {
    if (!_errors.isClosed) _errors.add(e);
  }

  /// Re-reads the project after commands sent by collaborators.
  Future<void> refresh() => _reload();

  /// Runs one edit command; reports failures on [errors] and returns null.
  Future<JsonMap?> execute(JsonMap command) async {
    final begin = _gestureBegin;
    if (begin != null) await begin;
    try {
      final r = await _engine.execute(_s.handle, command);
      await _reload();
      return r;
    } on EngineException catch (e) {
      if (!_errors.isClosed) _errors.add(e);
      return null;
    }
  }

  Future<void> undo() => _history(_engine.undo);
  Future<void> redo() => _history(_engine.redo);

  Future<void> _history(Future<void> Function(ProjectHandle) f) async {
    try {
      await f(_s.handle);
      await _reload();
    } on EngineException catch (e) {
      if (e.error != AcError.invalidState && !_errors.isClosed) {
        _errors.add(e);
      }
    }
  }

  // ------------------------------------------------------------ selection

  void select(Set<String> ids) =>
      state = AsyncData(_s.copyWith(selection: Set.unmodifiable(ids)));

  void toggleSelection(String id) {
    final next = {..._s.selection};
    if (!next.remove(id)) next.add(id);
    select(next);
  }

  void clearSelection() => select(const {});

  // ------------------------------------------------------------ playhead

  void setPlayhead(int fl) {
    final v = fl < 0 ? 0 : fl;
    if (v == _s.playheadFl) return;
    state = AsyncData(_s.copyWith(playheadFl: v));
  }

  /// Moves the playhead by [frames] on the project frame grid (F-007 step,
  /// same rule as `ac_preview_step`: round down to the grid, then ±n). Clamped
  /// to [0, last frame]. The preview follows through the playhead seek.
  void stepFrames(int frames) {
    final fps = _s.timeline.fps;
    final flPerFrame = Flicks.perSecond * fps.den / fps.num;
    final cur = (_s.playheadFl / flPerFrame + 1e-6).floor();
    final lastFrame = math.max(
      0,
      (_s.timeline.durationFl / flPerFrame - 1e-6).ceil() - 1,
    );
    final next = (cur + frames).clamp(0, lastFrame);
    setPlayhead((next * flPerFrame).round());
  }

  /// Persists playhead/zoom (not part of undo, F-006).
  Future<void> saveUiState({double? zoom}) async {
    if (zoom != null) state = AsyncData(_s.copyWith(zoom: zoom));
    try {
      await _engine.execute(_s.handle, {
        'cmd': 'project.set_ui_state',
        'playheadFl': _s.playheadFl,
        'zoom': _s.zoom,
      });
    } on EngineException {
      // Non-critical.
    }
  }

  // ------------------------------------------------------------ gestures

  bool _inGesture = false;

  /// Pending `beginTransaction` of a gesture; commands wait for it so the
  /// first live value lands inside the transaction.
  Future<void>? _gestureBegin;

  /// Starts a continuous edit (slider, drag on preview): every command until
  /// [endGesture] coalesces into one undo step (F-006 5).
  Future<void> beginGesture(String label) {
    if (_inGesture) return _gestureBegin ?? Future.value();
    _inGesture = true;
    return _gestureBegin = () async {
      try {
        await _engine.beginTransaction(_s.handle, label, coalesce: true);
      } on EngineException catch (e) {
        _inGesture = false;
        reportError(e);
      }
    }();
  }

  Future<void> endGesture() async {
    await _gestureBegin;
    _gestureBegin = null;
    if (!_inGesture) return;
    _inGesture = false;
    try {
      await _engine.commitTransaction(_s.handle);
    } on EngineException catch (e) {
      reportError(e);
    }
    await _reload();
  }

  /// Interrupted gesture: back to the state before it began (F-005).
  Future<void> cancelGesture() async {
    await _gestureBegin;
    _gestureBegin = null;
    if (!_inGesture) return;
    _inGesture = false;
    try {
      await _engine.rollbackTransaction(_s.handle);
    } on EngineException catch (e) {
      reportError(e);
    }
    await _reload();
  }

  /// Runs [commands] as one undo step.
  Future<bool> batch(String label, List<JsonMap> commands) async {
    final h = _s.handle;
    try {
      await _engine.beginTransaction(h, label);
      for (final c in commands) {
        await _engine.execute(h, c);
      }
      await _engine.commitTransaction(h);
      return true;
    } on EngineException catch (e) {
      try {
        await _engine.rollbackTransaction(h);
      } on EngineException {
        // No open transaction.
      }
      reportError(e);
      return false;
    } finally {
      await _reload();
    }
  }

  // ------------------------------------------------------------ edits

  /// Split at the playhead: the single selected clip, else the main-track
  /// clip under the playhead (F-008 1).
  Future<void> splitAtPlayhead() => execute({
    'cmd': 'clip.split',
    if (_s.selection.length == 1) 'clipId': _s.selection.first,
    'atFl': _s.playheadFl,
  });

  Future<void> duplicateSelection() async {
    if (_s.selection.length != 1) return;
    await execute({'cmd': 'clip.duplicate', 'clipId': _s.selection.first});
  }

  Future<void> setVolume(List<String> clipIds, double volume) => execute({
    'cmd': 'clip.set_volume',
    'clipIds': clipIds,
    'volume': volume.clamp(0.0, 4.0),
  });

  Future<void> setMuted(List<String> clipIds, bool muted) =>
      execute({'cmd': 'clip.set_muted', 'clipIds': clipIds, 'muted': muted});

  /// Returns the new audio clip id (F-014 3).
  Future<String?> detachAudio(String clipId) async {
    final r = await execute({'cmd': 'clip.detach_audio', 'clipId': clipId});
    return r?['clipId'] as String?;
  }

  Future<void> setTransform(String clipId, ClipTransform t) => execute({
    'cmd': 'clip.set_transform',
    'clipIds': [clipId],
    ...t.toCommandArgs(),
  });

  Future<void> setFit(String clipId, bool fill) => execute({
    'cmd': 'clip.set_fit',
    'clipIds': [clipId],
    'fit': fill ? 'fill' : 'fit',
  });

  Future<void> setCrop(String clipId, CropRect? rect) => execute({
    'cmd': 'clip.set_crop',
    'clipId': clipId,
    'rect': rect == null || rect.isFull ? null : rect.toJson(),
  });

  Future<void> resetTransform(String clipId) => execute({
    'cmd': 'clip.reset_transform',
    'clipIds': [clipId],
  });

  /// Returns how many clips received the transform (F-013 8).
  Future<int?> applyTransformToTrack(String fromClipId) async {
    final r = await execute({
      'cmd': 'clip.apply_transform_to_track',
      'fromClipId': fromClipId,
    });
    return r == null ? null : ((r['updated'] as List?)?.length ?? 0);
  }

  /// Inserts [mediaId] on the timeline (drag from the media panel, F-002 6).
  /// Without [trackId], audio goes to an audio track and the rest to the
  /// main track.
  Future<String?> insertMedia(
    String mediaId, {
    String? trackId,
    int? atFl,
  }) async {
    final audio = _s.media.any(
      (m) => m.id == mediaId && m.kind == MediaKind.audio,
    );
    final r = await execute({
      'cmd': 'clip.insert',
      'mediaId': mediaId,
      'trackId': ?trackId,
      'atFl': atFl ?? (audio ? _s.playheadFl : insertPointAtPlayhead()),
    });
    final created = (r?['created'] as List?)?.cast<String>();
    return created == null || created.isEmpty ? null : created.first;
  }

  /// Main-track insert point for "add at playhead" (F-002 m2): right after
  /// the clip under the playhead (no split); exactly at a boundary when the
  /// playhead is on one.
  int insertPointAtPlayhead() {
    final main = _s.timeline.trackById('t_main');
    final ph = _s.playheadFl;
    if (main == null || main.clips.isEmpty) return 0;
    final c = main.clipAt(ph);
    if (c == null) return main.clips.last.endFl;
    return c.startFl == ph ? ph : c.endFl;
  }

  Future<void> deleteSelection() async {
    if (_s.selection.isEmpty) return;
    await execute({'cmd': 'clip.delete', 'clipIds': _s.selection.toList()});
  }

  Future<void> moveClip(String clipId, String toTrackId, int atFl) => execute({
    'cmd': 'clip.move',
    'clipId': clipId,
    'toTrackId': toTrackId,
    'atFl': atFl,
  });

  Future<void> moveClips(List<String> clipIds, int deltaFl) => execute({
    'cmd': 'clip.move_many',
    'clipIds': clipIds,
    'deltaFl': deltaFl,
    'trackDelta': 0,
  });

  Future<void> trimClip(String clipId, String edge, int deltaFl) => execute({
    'cmd': 'clip.trim',
    'clipId': clipId,
    'edge': edge,
    'deltaFl': deltaFl,
  });

  /// Fake-engine helper until import (FE-5) exists: adds [count] sample
  /// clips (every 4th is music on an audio track), each [seconds] long or
  /// 3-12 s. Only works with [FakeEngine].
  Future<void> addSampleClips(int count, {int? seconds}) async {
    final engine = _engine;
    if (engine is! FakeEngine) return;
    final handle = _s.handle;
    final tag = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    var atMain = _s.timeline.trackById('t_main')?.clips.lastOrNull?.endFl ?? 0;
    var atAudio = 0;
    for (final t in _s.timeline.tracks) {
      if (t.kind == TrackKind.audio && t.clips.isNotEmpty) {
        atAudio = t.clips.last.endFl;
      }
    }
    try {
      await engine.beginTransaction(handle, 'Add samples');
      for (var i = 0; i < count; i++) {
        final audio = i % 4 == 3;
        final locator = 'sample/$tag/${audio ? 'nhac_$i.mp3' : 'clip_$i.mp4'}';
        final dur = Flicks.fromSeconds(seconds ?? 3 + (i * 7) % 10);
        engine.registerMedia(locator, {'durationFl': dur});
        final r = await engine.execute(handle, {
          'cmd': 'media.add',
          'locator': locator,
          'probe': engine.probeSync(locator),
        });
        final mediaId = (r['created'] as List).single as String;
        await engine.execute(handle, {
          'cmd': 'clip.insert',
          'mediaId': mediaId,
          'atFl': audio ? atAudio : atMain,
        });
        if (audio) {
          atAudio += dur;
        } else {
          atMain += dur;
        }
      }
      await engine.commitTransaction(handle);
    } on EngineException catch (e) {
      try {
        await engine.rollbackTransaction(handle);
      } on EngineException {
        // No open transaction.
      }
      if (!_errors.isClosed) _errors.add(e);
    }
    await _reload();
  }
}

final editorControllerProvider = AsyncNotifierProvider.autoDispose
    .family<EditorController, EditorState, String>(EditorController.new);

/// Commits a transaction left open (gesture, import, batch) and closes the
/// project. Errors are swallowed: this runs while the editor is disposed.
Future<void> closeProjectCommitting(
  EngineApi engine,
  ProjectHandle handle,
) async {
  try {
    await engine.commitTransaction(handle);
  } on EngineException {
    // No transaction open (the usual case).
  }
  try {
    await engine.closeProject(handle);
  } on EngineException {
    // Already closed, or the save failed (reported by PROJECT_SAVE_FAILED).
  }
}
