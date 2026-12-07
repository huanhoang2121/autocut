// Editor session: opens the project through EngineApi, mirrors its JSON into
// a TimelineModel, keeps selection/playhead, and sends edit commands.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/engine/fake_engine.dart';
import '../../../core/platform/app_paths.dart';
import '../domain/timeline_model.dart';

class EditorState {
  const EditorState({
    required this.handle,
    required this.projectDocId,
    required this.name,
    required this.aspect,
    required this.timeline,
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
      // Saves if dirty and releases the lock.
      unawaited(engine.closeProject(handle).catchError((_) {}));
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

  /// Runs one edit command; reports failures on [errors] and returns null.
  Future<JsonMap?> execute(JsonMap command) async {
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

  // ------------------------------------------------------------ edits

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
