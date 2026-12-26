// Automatic music volume of one project (F-071): finds the scenes, puts the
// points on the music, and what the editor shows of it. Editing goes on
// meanwhile; the engine refuses a result that no longer fits.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/settings/prefs_store.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/inspector_ui.dart';
import '../../editor/domain/timeline_model.dart';
import '../domain/volume_points.dart';

/// The engine has it (ABI 0.14).
final canAutoVolumeProvider = Provider.autoDispose<bool>(
  (ref) => ref.watch(engineProvider).value?.canAutoVolume ?? false,
);

/// Level tables of the app, one per mode.
class VolumeLevelsStore extends Notifier<Map<VolumeMode, VolumeLevels>> {
  static const _key = 'musicAutoVolumeLevels';

  @override
  Map<VolumeMode, VolumeLevels> build() {
    final saved = ref
        .watch(prefsStoreProvider)
        .value
        ?.get<Map<Object?, Object?>>(_key);
    return {
      for (final m in VolumeMode.values)
        m: VolumeLevels.fromJson(
          saved?[m.name],
          or: VolumeLevels.defaultsOf(m),
        )!,
    };
  }

  void setLevel(VolumeMode m, SceneKind k, double v) =>
      _put(m, state[m]!.withLevel(k, v.clamp(0, maxVolumeGain)));

  void reset(VolumeMode m) => _put(m, VolumeLevels.defaultsOf(m));

  void _put(VolumeMode m, VolumeLevels levels) {
    state = {...state, m: levels};
    ref.read(prefsStoreProvider).value?.set(_key, {
      for (final MapEntry(:key, :value) in state.entries)
        // Untouched tables follow the defaults of later versions.
        if (value != VolumeLevels.defaultsOf(key)) key.name: value.toJson(),
    });
  }
}

final volumeLevelsProvider =
    NotifierProvider<VolumeLevelsStore, Map<VolumeMode, VolumeLevels>>(
      VolumeLevelsStore.new,
    );

/// What the engine found, kept as it came for `music.auto_volume.apply`.
class SceneAnalysis {
  SceneAnalysis(this.mode, this.json)
    : scenes = Scene.listFrom(json['scenes']),
      unheard = [
        for (final s in (json['skipped'] as List? ?? const []).cast<Map>())
          (clipId: '${s['clipId']}', reason: '${s['reason']}'),
      ];

  final VolumeMode mode;
  final JsonMap json;
  final List<Scene> scenes;

  /// Clips that could not be listened to (`offline` | `unreadable`): their
  /// parts count as silent.
  final List<({String clipId, String reason})> unheard;

  bool get noSpeech => !scenes.any((s) => s.kind == SceneKind.speech);

  Scene? at(int fl) => scenes.where((s) => s.holds(fl)).firstOrNull;
}

class AutoVolumeResult {
  const AutoVolumeResult({
    required this.clips,
    required this.points,
    required this.kept,
    required this.skipped,
    required this.clamped,
    required this.noSpeech,
    this.unheard = const [],
  });

  final int clips;
  final int points;

  /// Points made by hand that stayed.
  final int kept;

  /// Music of a region (F-055), left alone.
  final int skipped;

  /// The speech level was raised to [minSpeechLevel].
  final bool clamped;
  final bool noSpeech;

  /// See [SceneAnalysis.unheard].
  final List<({String clipId, String reason})> unheard;
}

class AutoVolumeState {
  const AutoVolumeState({
    this.panel = false,
    this.mode = VolumeMode.scenes,
    this.allClips = false,
    this.applying = false,
    this.searching = false,
    this.progress = 0,
    this.analysis,
    this.error,
    this.point,
    this.sceneFl,
    this.focusLevel = false,
  });

  /// The level field of the selected point takes the focus once.
  final bool focusLevel;

  /// The panel (phone: sheet) is open.
  final bool panel;

  /// Mode chosen there.
  final VolumeMode mode;

  /// Every music clip, not only the selected ones.
  final bool allClips;

  /// Points are being made for the user.
  final bool applying;

  /// The engine is looking for speech.
  final bool searching;
  final double progress;

  /// Last scenes found; they may be of an earlier state of the video.
  final SceneAnalysis? analysis;

  /// Why the scenes could not be found.
  final EngineException? error;

  /// Selected point.
  final ({String clipId, String pointId})? point;

  /// Start of the scene picked on the strip.
  final int? sceneFl;

  AutoVolumeState copyWith({
    bool? panel,
    VolumeMode? mode,
    bool? allClips,
    bool? applying,
    bool? searching,
    double? progress,
    SceneAnalysis? Function()? analysis,
    EngineException? Function()? error,
    ({String clipId, String pointId})? Function()? point,
    int? Function()? sceneFl,
    bool? focusLevel,
  }) => AutoVolumeState(
    panel: panel ?? this.panel,
    mode: mode ?? this.mode,
    allClips: allClips ?? this.allClips,
    applying: applying ?? this.applying,
    searching: searching ?? this.searching,
    progress: progress ?? this.progress,
    analysis: analysis == null ? this.analysis : analysis(),
    error: error == null ? this.error : error(),
    point: point == null ? this.point : point(),
    sceneFl: sceneFl == null ? this.sceneFl : sceneFl(),
    focusLevel: focusLevel ?? this.focusLevel,
  );
}

class AutoVolumeController extends Notifier<AutoVolumeState> {
  AutoVolumeController(this.projectId);

  final String projectId;

  /// How often a result that came too late is looked for again.
  static const retries = 2;

  EngineApi? _engine;
  int _taskId = 0;
  bool _stop = false;
  Future<SceneAnalysis>? _search;
  VolumeMode? _searchMode;
  Timer? _refresh;
  int? _video;

  @override
  AutoVolumeState build() {
    ref.onDispose(() {
      _refresh?.cancel();
      cancel();
    });
    final editor = editorControllerProvider(projectId);
    ref.listen(editor.select((s) => s.value?.selection), (_, ids) {
      if (ids == null) return;
      final timeline = ref.read(editor).value?.timeline;
      final music =
          ids.isNotEmpty &&
          ids.every((id) => timeline?.clipById(id)?.isMusic ?? false);
      if (!music) closePanel();
      if (state.point case final p? when !ids.contains(p.clipId)) {
        selectPoint(null, null);
      }
      _keepScenes();
    });
    // "Âm lượng…" and the like: the inspector takes the place of the panel.
    ref.listen(
      inspectorUiProvider(projectId).select((u) => u.tabByKind),
      (_, _) => closePanel(),
    );
    // The strip follows the video.
    ref.listen(editor.select((s) => s.value?.timeline), (_, timeline) {
      if (timeline == null) return;
      final now = _videoOf(timeline);
      final changed = _video != null && _video != now;
      _video = now;
      if (changed) _keepScenes(moved: true);
    }, fireImmediately: true);
    return const AutoVolumeState();
  }

  EditorController get _editor =>
      ref.read(editorControllerProvider(projectId).notifier);
  EditorState? get _s => ref.read(editorControllerProvider(projectId)).value;

  /// Changes when the scenes may have changed.
  static int _videoOf(TimelineModel t) => Object.hashAll([
    for (final track in t.tracks)
      for (final c in track.clips)
        if (c.hasSpeed && !c.isMusic || track.kind == TrackKind.main) ...[
          Object.hash(
            c.mediaId,
            c.startFl,
            c.srcInFl,
            c.srcOutFl,
            c.speed,
            c.audioDetached,
            track.muted || c.muted || c.volume == 0,
          ),
          for (final k in c.sceneKinds) (k.srcInFl, k.srcOutFl, k.kind),
          for (final m in c.mutes)
            if (m.isMusic) (m.srcStartFl, m.srcEndFl),
        ],
  ]);

  // ---------------------------------------------------------------- showing

  void openPanel({VolumeMode? mode}) {
    ref.read(inspectorUiProvider(projectId).notifier)
      ..closeBackground()
      ..closeVoice()
      ..setFadeDrag(false);
    final id = _s?.selection.firstOrNull;
    final kf = id == null ? null : _s?.timeline.clipById(id)?.volumeKf;
    state = state.copyWith(
      panel: true,
      mode: mode ?? kf?.mode ?? VolumeMode.scenes,
      error: () => null,
    );
    _keepScenes();
  }

  void closePanel() {
    if (state.panel) {
      state = state.copyWith(
        panel: false,
        allClips: false,
        sceneFl: () => null,
      );
    }
  }

  void setMode(VolumeMode m) {
    if (m == state.mode) return;
    state = state.copyWith(mode: m, error: () => null, sceneFl: () => null);
    _keepScenes();
  }

  void setAllClips(bool all) => state = state.copyWith(allClips: all);

  void selectPoint(String? clipId, String? pointId) {
    final next = clipId == null || pointId == null
        ? null
        : (clipId: clipId, pointId: pointId);
    if (next != state.point) state = state.copyWith(point: () => next);
  }

  /// As [selectedPointProvider], which cannot be read from here.
  ({TimelineClip clip, VolumePoint point})? get _selected {
    final p = state.point;
    final clip = p == null ? null : _s?.timeline.clipById(p.clipId);
    final point = clip?.volumeKf?.byId(p!.pointId);
    return point == null ? null : (clip: clip!, point: point);
  }

  /// "Đặt mức…": the panel with the level field of the selected point.
  void editLevel() {
    openPanel();
    state = state.copyWith(focusLevel: true);
  }

  void levelFocused() {
    if (state.focusLevel) state = state.copyWith(focusLevel: false);
  }

  /// `Esc`: the point goes first, then the panel. False = neither.
  bool back() {
    if (_selected != null) {
      selectPoint(null, null);
      return true;
    }
    if (!state.panel) return false;
    closePanel();
    return true;
  }

  /// Click on the strip: the playhead goes to the start of the scene.
  void pickScene(Scene s) {
    state = state.copyWith(sceneFl: () => s.startFl);
    _editor.setPlayhead(s.startFl);
  }

  /// The strip is shown with the panel, and with music that has points made
  /// by a mode; this is that mode.
  VolumeMode? get stripMode {
    if (state.panel) return state.mode;
    final s = _s;
    if (s == null) return null;
    for (final id in s.selection) {
      final c = s.timeline.clipById(id);
      if (c != null && c.isMusic && c.volumeKf?.mode != null) {
        return c.volumeKf!.mode;
      }
    }
    return null;
  }

  // ---------------------------------------------------------------- scenes

  /// Finds the scenes for the strip when they are missing or [moved].
  void _keepScenes({bool moved = false}) {
    if (!ref.read(canAutoVolumeProvider)) return;
    final mode = stripMode;
    if (mode == null || state.applying) return;
    if (!moved && state.analysis?.mode == mode) return;
    _refresh?.cancel();
    _refresh = Timer(Duration(milliseconds: moved ? 250 : 0), () async {
      if (!ref.mounted || state.applying || stripMode != mode) return;
      if (_search != null) {
        if (!moved && _searchMode == mode) return;
        await _search?.then((_) {}, onError: (_) {});
        if (!ref.mounted || state.applying || stripMode != mode) return;
      }
      if (_s?.timeline.mainEndFl == 0) return;
      try {
        await _find(mode);
      } on EngineException {
        // Shown in the panel.
      }
    });
  }

  /// One search at a time; the same one is shared.
  Future<SceneAnalysis> _find(VolumeMode mode) async {
    while (_search != null) {
      if (_searchMode == mode) return _search!;
      _cancelTask();
      await _search?.then((_) {}, onError: (_) {});
    }
    _searchMode = mode;
    final f = _search = _run(mode);
    f.ignore();
    try {
      return await f;
    } finally {
      if (identical(_search, f)) _search = null;
    }
  }

  Future<SceneAnalysis> _run(VolumeMode mode) async {
    state = state.copyWith(searching: true, progress: 0, error: () => null);
    StreamSubscription<TaskProgress>? sub;
    try {
      final editor = _editor;
      final engine = _engine = editor.engine;
      final task = engine.analyzeMusicScenes(editor.handle, mode.name);
      _taskId = task.id;
      sub = task.progress.listen((p) {
        if (ref.mounted) state = state.copyWith(progress: p.progress);
      });
      final found = SceneAnalysis(mode, await task.result);
      if (ref.mounted) state = state.copyWith(analysis: () => found);
      return found;
    } on TaskCancelledException {
      rethrow;
    } on EngineException catch (e) {
      if (ref.mounted) state = state.copyWith(error: () => e);
      rethrow;
    } finally {
      _taskId = 0;
      unawaited(sub?.cancel());
      _search = null;
      if (ref.mounted) state = state.copyWith(searching: false);
    }
  }

  void cancel() {
    _stop = true;
    _cancelTask();
  }

  void _cancelTask() {
    final id = _taskId;
    if (id != 0) _engine?.cancelTask(id).ignore();
  }

  // ---------------------------------------------------------------- applying

  /// Finds the scenes and puts the points on [clipIds] (null = every music
  /// clip but the ones of a region) as one undo step. Null = cancelled.
  /// Throws `user_points_exist` when there are points made by hand and
  /// [userPoints] (`keep` | `overwrite`) does not say what to do.
  /// [run] runs the command instead of the editor (AI channel).
  Future<AutoVolumeResult?> apply({
    required VolumeMode mode,
    List<String>? clipIds,
    bool resetVolume = false,
    String? userPoints,
    Future<JsonMap> Function(JsonMap command)? run,
  }) async {
    if (state.applying) {
      throw const EngineException(AcError.busy, 'auto_volume_running');
    }
    _refresh?.cancel();
    _stop = false;
    state = state.copyWith(applying: true, error: () => null);
    final editor = _editor;
    try {
      // Scenes on screen may still fit: the engine knows.
      var found = state.searching ? null : state.analysis;
      // A clip that was missing may have been linked again since.
      if (found?.mode != mode || found!.unheard.isNotEmpty) found = null;
      var left = found == null ? retries : retries + 1;
      while (true) {
        found ??= await _find(mode);
        if (_stop || !ref.mounted) return null;
        // Not in the middle of a drag: it would become part of that edit.
        while (run == null && editor.userBusy) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          if (_stop || !ref.mounted) return null;
        }
        final command = <String, Object?>{
          'cmd': 'music.auto_volume.apply',
          'clipIds': ?clipIds,
          'mode': mode.name,
          'signature': found.json['signature'],
          'scenes': found.json['scenes'],
          'cutsFl': found.json['cutsFl'],
          'levels': ref.read(volumeLevelsProvider)[mode]!.toJson(),
          if (resetVolume) 'resetVolume': true,
          'userPoints': ?userPoints,
        };
        try {
          final r = await (run ?? editor.tryExecute)(command);
          return AutoVolumeResult(
            clips: r['count'] as int? ?? 0,
            points: r['points'] as int? ?? 0,
            kept: r['keptUserPoints'] as int? ?? 0,
            skipped: r['skipped'] as int? ?? 0,
            clamped: r['clamped'] == true,
            noSpeech: found.noSpeech,
            unheard: found.unheard,
          );
        } on EngineException catch (e) {
          if (e.message != 'scenes_outdated' || left-- == 0) rethrow;
          found = null;
        }
      }
    } on TaskCancelledException {
      return null;
    } finally {
      if (ref.mounted) {
        state = state.copyWith(applying: false);
        _keepScenes();
      }
    }
  }

  // ---------------------------------------------------------------- editing

  Future<bool> clear(List<String> clipIds) async =>
      await _editor.execute({
        'cmd': 'clip.volume_kf.clear',
        'clipIds': clipIds,
      }) !=
      null;

  Future<void> setEnabled(List<String> clipIds, bool on) => _editor.execute({
    'cmd': 'clip.volume_kf.set_enabled',
    'clipIds': clipIds,
    'enabled': on,
  });

  Future<void> addPoint(String clipId, int timelineFl) async {
    final r = await _editor.execute({
      'cmd': 'clip.volume_kf.add',
      'clipId': clipId,
      'timelineFl': timelineFl,
    });
    if (r?['pointId'] case final String id when ref.mounted) {
      selectPoint(clipId, id);
    }
  }

  Future<void> updatePoint(
    String clipId,
    String pointId, {
    double? gain,
    int? timelineFl,
  }) => _editor.execute({
    'cmd': 'clip.volume_kf.update',
    'clipId': clipId,
    'pointId': pointId,
    'gain': ?gain?.clamp(0.0, maxVolumeGain),
    'timelineFl': ?timelineFl,
  });

  /// Deletes the selected point; false = none is selected.
  bool deletePoint() {
    final p = _selected;
    if (p == null) return false;
    unawaited(
      _editor.execute({
        'cmd': 'clip.volume_kf.delete',
        'clipId': p.clip.id,
        'pointIds': [p.point.id],
      }),
    );
    selectPoint(null, null);
    return true;
  }

  /// Level of the scene under [p] in the table it was made with; null = not
  /// known.
  double? sceneLevel(TimelineClip clip, VolumePoint p) {
    final kf = clip.volumeKf;
    final found = state.analysis;
    if (kf?.levels == null || found == null || found.mode != kf!.mode) {
      return null;
    }
    // Right between two scenes the lower one counts: the music comes up only
    // after the last word.
    final at = clip.lineOfPoint(p);
    const slack = Flicks.perSecond ~/ 100;
    final levels = [
      for (final fl in [at - slack, at + slack])
        if (found.at(fl) case final s?) kf.levels![s.kind],
    ];
    return levels.isEmpty ? null : levels.reduce(math.min);
  }

  /// Sets the kind of a scene by hand; null = as found.
  Future<void> setKind(Scene s, SceneKind? kind) => _editor.execute({
    'cmd': kind == null ? 'scene.clear_kind' : 'scene.set_kind',
    'startFl': s.startFl,
    'endFl': s.endFl,
    'kind': ?kind?.name,
  });
}

final autoVolumeProvider = NotifierProvider.autoDispose
    .family<AutoVolumeController, AutoVolumeState, String>(
      AutoVolumeController.new,
    );

/// The selected point, while it is there.
final selectedPointProvider = Provider.autoDispose
    .family<({TimelineClip clip, VolumePoint point})?, String>((ref, id) {
      final p = ref.watch(autoVolumeProvider(id).select((s) => s.point));
      if (p == null) return null;
      final clip = ref.watch(
        editorControllerProvider(id)
            .select((s) => s.value?.timeline.clipById(p.clipId)),
      );
      final point = clip?.volumeKf?.byId(p.pointId);
      return point == null ? null : (clip: clip!, point: point);
    });

/// Kind of strip to show, null = none.
final sceneStripProvider = Provider.autoDispose.family<VolumeMode?, String>((
  ref,
  id,
) {
  if (!ref.watch(canAutoVolumeProvider)) return null;
  ref.watch(autoVolumeProvider(id).select((s) => (s.panel, s.mode)));
  final has = ref.watch(
    editorControllerProvider(id)
        .select((s) => (s.value?.selection, s.value?.timeline)),
  );
  if ((has.$2?.mainEndFl ?? 0) == 0) return null;
  return ref.read(autoVolumeProvider(id).notifier).stripMode;
});
