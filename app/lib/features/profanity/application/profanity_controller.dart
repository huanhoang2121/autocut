// Forbidden words (F-051..F-054): the word list of this machine, how muted
// words sound, the scan of a project and the edits made from its result.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/settings/prefs_store.dart';
import '../../captions/application/captions_controller.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/playback_controller.dart';
import '../../editor/domain/timeline_model.dart';
import '../domain/mute_region.dart';

const _styleKey = 'muteStyle';
const _wordsKey = 'profanityWords';

/// How the next muted words sound; kept between sessions.
class MuteStyleController extends Notifier<MuteStyle> {
  @override
  MuteStyle build() {
    final saved = ref
        .watch(prefsStoreProvider)
        .value
        ?.get<Map<Object?, Object?>>(_styleKey);
    return saved == null ? const MuteStyle() : MuteStyle.fromJson(saved);
  }

  void set(MuteStyle s) {
    ref.read(prefsStoreProvider).value?.set(_styleKey, s.toJson());
    state = s;
  }
}

final muteStyleProvider = NotifierProvider<MuteStyleController, MuteStyle>(
  MuteStyleController.new,
);

/// The word list, as the engine writes it (`entries`, tables).
class WordListController extends AsyncNotifier<JsonMap> {
  Future<EngineApi> get _engine => ref.read(engineProvider.future);

  @override
  Future<JsonMap> build() async {
    final engine = await ref.watch(engineProvider.future);
    final saved = (await ref.watch(prefsStoreProvider.future))
        .get<Map<Object?, Object?>>(_wordsKey);
    if (saved != null) {
      try {
        return await _checked(engine, saved.cast());
      } on EngineException {
        // Damaged: use the default list.
      }
    }
    return _checked(engine, null);
  }

  static Future<JsonMap> _checked(EngineApi e, JsonMap? list) async =>
      ((await e.matchProfanity(list: list))['wordlist']! as Map).cast();

  static List<JsonMap> entriesOf(JsonMap list) => [
    for (final e in list['entries']! as List)
      (e as Map).cast<String, Object?>(),
  ];

  /// Throws [EngineException] `bad_entry` / `duplicate_entry` and keeps the
  /// list as it was.
  Future<void> save(List<JsonMap> entries) async {
    final now = await future;
    final next = await _checked(await _engine, {...now, 'entries': entries});
    (await ref.read(prefsStoreProvider.future)).set(_wordsKey, next);
    state = AsyncData(next);
  }

  Future<void> reset() async {
    final next = await _checked(await _engine, null);
    (await ref.read(prefsStoreProvider.future)).set(_wordsKey, null);
    state = AsyncData(next);
  }
}

final wordListProvider = AsyncNotifierProvider<WordListController, JsonMap>(
  WordListController.new,
);

/// Places the user left out after a scan proposed them (F-053 item 6): the
/// next scan shows them unchecked. Kept by media file, on this machine.
class SkippedWords {
  const SkippedWords(this._prefs);

  static const _key = 'profanitySkipped';
  static const _limit = 2000; // the oldest go first

  final PrefsStore? _prefs;

  List<List<Object?>> get _all => [
    for (final r in _prefs?.get<List<Object?>>(_key) ?? const [])
      if (r case [String _, int _, int _]) r,
  ];

  static bool _covers(List<Object?> r, String file, int a, int b) {
    final mid = (a + b) ~/ 2;
    return r[0] == file && (r[1]! as int) <= mid && mid < (r[2]! as int);
  }

  bool contains(String file, int startFl, int endFl) =>
      _all.any((r) => _covers(r, file, startFl, endFl));

  void update({
    Iterable<(String, int, int)> skip = const [],
    Iterable<(String, int, int)> use = const [],
  }) {
    final changed = [...skip, ...use];
    if (changed.isEmpty) return;
    final kept = [
      for (final r in _all)
        if (!changed.any((x) => _covers(r, x.$1, x.$2, x.$3))) r,
      for (final (file, a, b) in skip) [file, a, b],
    ];
    _prefs?.set(
      _key,
      kept.length > _limit ? kept.sublist(kept.length - _limit) : kept,
    );
  }
}

final skippedWordsProvider = Provider<SkippedWords>(
  (ref) => SkippedWords(ref.watch(prefsStoreProvider).value),
);

class ScanState {
  const ScanState({
    this.job = const CaptionJob(),
    this.found,
    this.checked = const {},
    this.heavy = const [],
  });

  final CaptionJob job;

  /// Result of the last scan; null = not scanned yet.
  final List<BadWord>? found;
  final Set<BadWord> checked;

  /// Timeline ranges full of swearing, worth a listen.
  final List<(int, int)> heavy;

  ScanState copyWith({CaptionJob? job, Set<BadWord>? checked}) => ScanState(
    job: job ?? this.job,
    found: found,
    checked: checked ?? this.checked,
    heavy: heavy,
  );
}

class ScanController extends Notifier<ScanState> {
  ScanController(this.projectFolder);

  final String projectFolder;
  EngineApi? _engine;
  int _taskId = 0;
  bool _stop = false;

  @override
  ScanState build() {
    ref.onDispose(cancel);
    return const ScanState();
  }

  EditorController get _editor =>
      ref.read(editorControllerProvider(projectFolder).notifier);
  TimelineModel get _timeline =>
      ref.read(editorControllerProvider(projectFolder)).requireValue.timeline;

  /// Looks for forbidden words; changes nothing in the project. False when
  /// cancelled; throws [EngineException] when it fails.
  Future<bool> scan({List<String>? clipIds, (int, int)? range}) async {
    if (state.job.running) {
      throw const EngineException(AcError.busy, 'asr_running');
    }
    _stop = false;
    state = state.copyWith(job: const CaptionJob(running: true, loading: true));
    StreamSubscription<TaskProgress>? sub;
    try {
      final words = await ref.read(wordListProvider.future);
      if (!ref.mounted || _stop) return false;
      final editor = _editor;
      final engine = _engine = editor.engine;
      final task = engine.startAsr(editor.handle, {
        'clipIds': ?clipIds,
        if (range != null) 'rangeFl': {'startFl': range.$1, 'endFl': range.$2},
        'profanity': words,
      });
      _taskId = task.id;
      sub = task.progress.listen((p) {
        if (!ref.mounted) return;
        state = state.copyWith(
          job: CaptionJob(
            running: true,
            loading: p.detail?['stage'] == 'loading',
            progress: p.progress,
            eta: p.eta,
          ),
        );
      });
      final r = await task.result;
      if (!ref.mounted || _stop) return false;
      final found = [
        for (final m in r['matches'] as List? ?? const [])
          _known(BadWord((m as Map).cast())),
      ];
      state = ScanState(
        found: found,
        checked: found.where((m) => m.selected).toSet(),
        heavy: [
          for (final h in (r['heavy'] as List? ?? const []).cast<Map>())
            (h['startFl'] as int, h['endFl'] as int),
        ],
      );
      return true;
    } on TaskCancelledException {
      return false;
    } finally {
      _taskId = 0;
      unawaited(sub?.cancel());
      if (ref.mounted && state.job.running) {
        state = state.copyWith(job: const CaptionJob());
      }
    }
  }

  (String, int, int)? _place(BadWord m) {
    final file = _timeline.clipById(m.clipId)?.fingerprint;
    return file == null ? null : (file, m.srcStartFl, m.srcEndFl);
  }

  /// Not proposed again when the user left it out before.
  BadWord _known(BadWord m) {
    final p = _place(m);
    return m.selected &&
            p != null &&
            ref.read(skippedWordsProvider).contains(p.$1, p.$2, p.$3)
        ? BadWord({...m.json, 'selected': false, 'skipped': true})
        : m;
  }

  void cancel() {
    _stop = true;
    final id = _taskId;
    if (id != 0) _engine?.cancelTask(id).ignore();
  }

  void check(BadWord m, {required bool on}) => state = state.copyWith(
    checked: on ? {...state.checked, m} : ({...state.checked}..remove(m)),
  );

  void checkAll({required bool on}) => state = state.copyWith(
    checked: on ? _timeline.pending(state.found ?? const []).toSet() : const {},
  );

  /// The edit that mutes the checked words; null when none is left.
  JsonMap? applyCommand() {
    final list = _timeline
        .pending(state.found ?? const [])
        .where(state.checked.contains)
        .toList();
    if (list.isEmpty) return null;
    return {
      'cmd': 'regions.add',
      'regions': [for (final m in list) m.toRegion()],
      ...ref.read(muteStyleProvider).toJson(),
    };
  }

  /// Mutes the checked words in one undo step. Returns how many.
  Future<int> apply() async {
    final command = applyCommand();
    if (command == null) return 0;
    final left = _timeline.pending(state.found ?? const []);
    final use = left.where(state.checked.contains).map(_place).nonNulls;
    final skip = left
        .where((m) => m.selected && !state.checked.contains(m))
        .map(_place)
        .nonNulls;
    final skipped = ref.read(skippedWordsProvider);
    final (used, unused) = (use.toList(), skip.toList());
    final r = await _editor.execute(command);
    if (r != null) skipped.update(skip: unused, use: used);
    return r?['count'] as int? ?? 0;
  }
}

final scanProvider = NotifierProvider.autoDispose
    .family<ScanController, ScanState, String>(ScanController.new);

enum MuteOutcome { done, noSpeech, already, noClip, failed }

/// Edits of single regions, by hand (F-054).
class MuteEditor {
  MuteEditor(this.ref, this.projectFolder);

  final Ref ref;
  final String projectFolder;

  EditorController get _c =>
      ref.read(editorControllerProvider(projectFolder).notifier);

  /// Mutes the syllable being said at the playhead.
  Future<MuteOutcome> atPlayhead() async {
    final s = ref.read(editorControllerProvider(projectFolder)).requireValue;
    final at =
        (ref.read(playbackControllerProvider(projectFolder)).playing
            ? ref
                  .read(playbackControllerProvider(projectFolder).notifier)
                  .position()
            : null) ??
        s.playheadFl;
    final clip = s.timeline.audibleAt(at, s.selection);
    if (clip == null) return MuteOutcome.noClip;
    final src = clip.srcInFl + at - clip.startFl;
    if (clip.mutes.any((m) => m.srcStartFl <= src && src < m.srcEndFl)) {
      return MuteOutcome.already;
    }
    final b = await _bounds(clip.id, at);
    if (b == null) return MuteOutcome.failed;
    if (b['noSpeech'] == true) return MuteOutcome.noSpeech;
    final r = await _c.execute({
      'cmd': 'regions.add',
      'clipId': clip.id,
      'srcStartFl': b['srcStartFl'],
      'srcEndFl': b['srcEndFl'],
      'estimated': b['estimated'] == true,
      'count': 1,
      ...ref.read(muteStyleProvider).toJson(),
    });
    return r == null ? MuteOutcome.failed : MuteOutcome.done;
  }

  /// Takes in the syllable before or after the region.
  Future<MuteOutcome> extend(
    TimelineClip clip,
    MuteRegion m, {
    required bool right,
  }) async {
    final b = await _bounds(clip.id, clip.startFl, {
      'extend': right ? 'right' : 'left',
      'srcStartFl': m.srcStartFl,
      'srcEndFl': m.srcEndFl,
    });
    if (b == null) return MuteOutcome.failed;
    if (b['noSpeech'] == true ||
        (b['srcStartFl'] == m.srcStartFl && b['srcEndFl'] == m.srcEndFl)) {
      return MuteOutcome.noSpeech;
    }
    final r = await _c.execute({
      'cmd': 'regions.update',
      'clipId': clip.id,
      'regionId': m.id,
      'srcStartFl': b['srcStartFl'],
      'srcEndFl': b['srcEndFl'],
      'count': (m.count + 1).clamp(1, 10),
    });
    return r == null ? MuteOutcome.failed : MuteOutcome.done;
  }

  Future<JsonMap?> _bounds(String clipId, int at, [JsonMap? params]) async {
    try {
      return await _c.engine
          .findWordBounds(_c.handle, clipId, at, params: params)
          .result;
    } on EngineException catch (e) {
      _c.reportError(e);
      return null;
    }
  }

  /// Takes the mask off. One made by a scan is not proposed again.
  Future<void> remove(TimelineClip clip, MuteRegion m) async {
    final skipped = ref.read(skippedWordsProvider);
    final r = await _c.execute({
      'cmd': 'regions.remove',
      'clipId': clip.id,
      'regionId': m.id,
    });
    if (r == null || !m.auto) return;
    skipped.update(skip: [(clip.fingerprint, m.srcStartFl, m.srcEndFl)]);
  }

  Timer? _listen;

  /// Plays [startFl, endFl) with a second around it.
  Future<void> listen(int startFl, int endFl) async {
    final playback = ref.read(
      playbackControllerProvider(projectFolder).notifier,
    );
    _listen?.cancel();
    playback.stopForStep();
    _c.setPlayhead(startFl - Flicks.perSecond);
    // The preview seeks when the screen is built; then it can start.
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!ref.mounted) return;
    playback.play();
    final stop = endFl + Flicks.perSecond;
    _listen = Timer.periodic(const Duration(milliseconds: 40), (t) {
      if (!ref.mounted ||
          !ref.read(playbackControllerProvider(projectFolder)).playing) {
        t.cancel();
        return;
      }
      if ((playback.position() ?? stop) >= stop) {
        t.cancel();
        playback.pause();
      }
    });
  }
}

final muteEditorProvider = Provider.autoDispose.family<MuteEditor, String>((
  ref,
  folder,
) {
  final e = MuteEditor(ref, folder);
  ref.onDispose(() => e._listen?.cancel());
  return e;
});

/// A region with its place on the timeline.
class TimelineMute {
  const TimelineMute(this.clip, this.region, this.startFl, this.endFl);
  final TimelineClip clip;
  final MuteRegion region;
  final int startFl;
  final int endFl;
}

extension MuteTimeline on TimelineModel {
  /// Regions in use, by time.
  List<TimelineMute> get mutes => [
    for (final t in tracks)
      for (final c in t.clips)
        for (final m in c.mutes)
          if (m.srcEndFl > c.srcInFl && m.srcStartFl < c.srcOutFl)
            TimelineMute(
              c,
              m,
              c.startFl + (m.srcStartFl - c.srcInFl).clamp(0, c.durationFl),
              c.startFl + (m.srcEndFl - c.srcInFl).clamp(0, c.durationFl),
            ),
  ]..sort((a, b) => a.startFl.compareTo(b.startFl));

  /// Words found that are still on the timeline and not muted yet.
  List<BadWord> pending(List<BadWord> found) => [
    for (final m in found)
      if (clipById(m.clipId) case final c?)
        if (c.hasAudio &&
            m.srcStartFl >= c.srcInFl &&
            m.srcEndFl <= c.srcOutFl &&
            !c.mutes.any((r) {
              final mid = (m.srcStartFl + m.srcEndFl) ~/ 2;
              return r.srcStartFl <= mid && mid < r.srcEndFl;
            }))
          m,
  ];

  /// Sound at [fl]: the selected clip, else the main track, else the others.
  TimelineClip? audibleAt(int fl, Set<String> selection) {
    final here = [
      for (final t in tracks)
        if (t.clipAt(fl) case final c?)
          if (c.hasAudio && !c.muted) (t, c),
    ];
    return (here.where((x) => selection.contains(x.$2.id)).firstOrNull ??
            here.where((x) => x.$1.kind == TrackKind.main).firstOrNull ??
            here.firstOrNull)
        ?.$2;
  }
}
