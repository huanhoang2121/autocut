// The lives of this machine (F-063): adding files, one analysis at a time
// with the others waiting, and what became of each. It belongs to the app:
// leaving the screen stops nothing.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/platform/app_paths.dart';
import '../../../core/platform/system_shell.dart';
import '../../editor/domain/subclip_names.dart';
import '../../projects/application/projects_controller.dart';
import '../data/session_store.dart';
import '../domain/live_date.dart';
import '../domain/review.dart';
import '../domain/session.dart';
import 'talkshow_settings.dart';

/// Most child clips a project can hold.
const maxHighlights = 200;

/// How long to wait before asking again while other speech is recognised.
final talkshowRetryProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 5),
);

@immutable
class AnalysisRun {
  const AnalysisRun({
    required this.id,
    this.progress = 0,
    this.eta,
    this.stage,
    this.cancelling = false,
    this.waiting = false,
  });

  final String id;
  final double progress;
  final Duration? eta;

  /// `transcribing` | `measuring` | `saving`; null before the first news.
  final String? stage;
  final bool cancelling;

  /// Another recognition of the app has to end first.
  final bool waiting;

  int get percent => (progress * 100).floor().clamp(0, 100);
}

@immutable
class TalkshowState {
  const TalkshowState({
    this.loaded = false,
    this.sessions = const [],
    this.damaged = const [],
    this.queue = const [],
    this.run,
    this.news,
  });

  final bool loaded;

  /// Newest first.
  final List<TalkshowSession> sessions;

  /// Folders that cannot be read.
  final List<String> damaged;

  /// Ids that run after [run], in order.
  final List<String> queue;
  final AnalysisRun? run;

  /// Analysis that ended and was not looked at yet, for the status bar.
  final String? news;

  TalkshowSession? operator [](String? id) =>
      sessions.where((s) => s.id == id).firstOrNull;

  /// `MMDDYYYY`, with the time where two lives share a day.
  String labelOf(String id) {
    // By age, so that adding one never renames those before it.
    final old = sessions.reversed.toList();
    final labels = liveLabels([for (final s in old) s.date]);
    final i = old.indexWhere((s) => s.id == id);
    return i < 0 ? '' : labels[i];
  }

  int get readyCount =>
      sessions.where((s) => s.status == SessionStatus.ready).length;

  TalkshowState copyWith({
    List<TalkshowSession>? sessions,
    List<String>? damaged,
    List<String>? queue,
    AnalysisRun? Function()? run,
    String? Function()? news,
  }) => TalkshowState(
    loaded: true,
    sessions: sessions ?? this.sessions,
    damaged: damaged ?? this.damaged,
    queue: queue ?? this.queue,
    run: run == null ? this.run : run(),
    news: news == null ? this.news : news(),
  );
}

/// What came of adding files.
class AddResult {
  final List<String> added = [];

  /// Files that are a live already, by the id of it.
  final List<String> known = [];

  /// File name and reason.
  final List<(String, EngineException)> failed = [];

  /// What the screen should show.
  String? get first => added.firstOrNull ?? known.firstOrNull;
}

/// What came of making projects.
class BuildResult {
  MadeProject? highlight;
  int clips = 0;
  int captions = 0;
  Duration? highlightTime;
  MadeProject? long;
  Duration? longTime;
  MadeProject? source;

  /// Code of a clip without a title, e.g. `HL03`.
  final List<String> untitled = [];

  /// Names that were taken: wanted, used.
  final List<(String, String)> renamed = [];
  EngineException? error;
}

class TalkshowController extends Notifier<TalkshowState> {
  SessionStore? _store;
  EngineApi? _engine;
  int _taskId = 0;
  Timer? _retry;
  bool _awake = false;
  final Map<String, (Timer, TalkshowSession)> _saves = {};

  SessionStore get store => _store!;

  @override
  TalkshowState build() {
    final paths = ref.watch(appPathsProvider).value;
    ref.onDispose(() {
      _retry?.cancel();
      // Changes that wait for their timer are written before the app goes.
      for (final (t, s) in _saves.values.toList()) {
        t.cancel();
        _write(s);
      }
    });
    if (paths == null) return const TalkshowState();
    final store = _store = SessionStore(p.join(paths.appDataDir, 'talkshow'));
    final (good, bad) = store.load();
    return TalkshowState(
      loaded: true,
      sessions: good.reversed.toList(),
      damaged: bad,
    );
  }

  // ----------------------------------------------------------- sessions

  /// [soon] = many small changes follow each other: write once they stop.
  void _put(TalkshowSession s, {bool soon = false}) {
    state = state.copyWith(
      sessions: [for (final x in state.sessions) x.id == s.id ? s : x],
    );
    if (soon) {
      _saves[s.id]?.$1.cancel();
      _saves[s.id] = (
        Timer(const Duration(milliseconds: 400), () => flush(s.id)),
        s,
      );
    } else {
      _write(s);
    }
  }

  /// The last write of a live that could not be done; it is tried again with
  /// the next change.
  final ValueNotifier<EngineException?> saveError = ValueNotifier(null);

  void _write(TalkshowSession s) {
    _saves.remove(s.id)?.$1.cancel();
    try {
      store.save(s);
      saveError.value = null;
    } on EngineException catch (e) {
      saveError.value = e;
    }
  }

  /// Writes what still waits.
  void flush(String id) {
    if (_saves[id] case (_, final s)) _write(s);
  }

  /// One live per file (F-063 1).
  Future<AddResult> addFiles(List<String> locators) async {
    final out = AddResult();
    final engine = await ref.read(engineProvider.future);
    final creator = await ref.read(selectedCreatorProvider.future);
    for (final locator in locators) {
      final name = p.basename(locator);
      try {
        final probe = await engine.probe(locator).result;
        if (!ref.mounted) return out;
        if (!probe.hasVideo) {
          throw const EngineException(AcError.invalidArgument, 'no_video');
        }
        if (!probe.hasAudio) {
          throw const EngineException(AcError.invalidArgument, 'no_audio');
        }
        final same = state.sessions
            .where((s) => s.fingerprint == probe.fingerprint)
            .firstOrNull;
        if (same != null) {
          out.known.add(same.id);
          continue;
        }
        final session = TalkshowSession(
          id: store.newId(),
          createdAt: DateTime.now(),
          locator: locator,
          probe: probe.json,
          date: LiveDate.guess(name, _modified(locator)),
          creatorId: creator,
        );
        store.save(session);
        state = state.copyWith(sessions: [session, ...state.sessions]);
        out.added.add(session.id);
      } on EngineException catch (e) {
        out.failed.add((name, e));
      }
    }
    return out;
  }

  static DateTime _modified(String locator) {
    try {
      return File(locator).statSync().modified;
    } on FileSystemException {
      return DateTime.now();
    }
  }

  void setDate(String id, LiveDate date) {
    final s = state[id];
    if (s != null && s.date != date) _put(s.copyWith(date: date));
  }

  void setCreator(String id, String? creator) {
    final s = state[id];
    if (s != null) _put(s.copyWith(creatorId: () => creator));
  }

  /// Another place of the same file. A live that has proposals takes only the
  /// same content: its times would not fit any other.
  Future<void> relink(String id, String locator) async {
    final s = state[id];
    if (s == null) return;
    final engine = await ref.read(engineProvider.future);
    final probe = await engine.probe(locator).result;
    if (!ref.mounted) return;
    if (s.review != null && probe.fingerprint != s.fingerprint) {
      throw const EngineException(AcError.invalidArgument, 'other_source');
    }
    if (!probe.hasAudio || !probe.hasVideo) {
      throw const EngineException(AcError.invalidArgument, 'no_audio');
    }
    _put(
      s.copyWith(
        locator: locator,
        probe: probe.json,
        error: () => null,
        status: s.status == SessionStatus.failed
            ? (s.review == null ? SessionStatus.waiting : SessionStatus.ready)
            : null,
      ),
    );
  }

  /// Projects that were made stay.
  Future<void> delete(String id) async {
    if (state.run?.id == id) await cancel(id);
    _saves.remove(id)?.$1.cancel();
    store.delete(id);
    if (!ref.mounted) return;
    state = state.copyWith(
      sessions: [
        for (final s in state.sessions)
          if (s.id != id) s,
      ],
      damaged: [
        for (final d in state.damaged)
          if (d != id) d,
      ],
      queue: [
        for (final q in state.queue)
          if (q != id) q,
      ],
      news: state.news == id ? () => null : null,
    );
  }

  void putReview(String id, Review review) {
    final s = state[id];
    if (s != null) _put(s.copyWith(review: () => review), soon: true);
  }

  void newsSeen([String? id]) {
    if (state.news != null && (id == null || state.news == id)) {
      state = state.copyWith(news: () => null);
    }
  }

  // ----------------------------------------------------------- analysis

  /// Starts it, or puts it in line. Also for a live that was analysed before:
  /// what was changed by hand stays.
  void start(String id) {
    final s = state[id];
    if (s == null || s.tooLong || s.status.running) return;
    _put(s.copyWith(status: SessionStatus.queued, error: () => null));
    state = state.copyWith(queue: [...state.queue, id]);
    newsSeen(id);
    unawaited(_pump());
  }

  void startAll() {
    for (final s in state.sessions.reversed.toList()) {
      if (s.status == SessionStatus.waiting ||
          s.status == SessionStatus.interrupted) {
        start(s.id);
      }
    }
  }

  void runNext(String id) {
    if (!state.queue.contains(id)) return;
    state = state.copyWith(queue: [id, ...state.queue.where((q) => q != id)]);
  }

  static SessionStatus _before(TalkshowSession s) => s.review == null
      ? SessionStatus.waiting
      : s.made
      ? SessionStatus.created
      : SessionStatus.ready;

  Future<void> cancel(String id) async {
    final s = state[id];
    if (s == null) return;
    if (state.queue.contains(id)) {
      state = state.copyWith(
        queue: [
          for (final q in state.queue)
            if (q != id) q,
        ],
      );
      _put(s.copyWith(status: _before(s)));
      _sleepWhenIdle();
      return;
    }
    final run = state.run;
    if (run == null || run.id != id || run.cancelling) return;
    state = state.copyWith(
      run: () => AnalysisRun(
        id: id,
        progress: run.progress,
        stage: run.stage,
        cancelling: true,
      ),
    );
    try {
      if (_taskId != 0) await _engine?.cancelTask(_taskId);
    } on EngineException {
      // It has just ended; the result says how.
    }
  }

  void _keepAwake(bool on) {
    if (_awake == on) return;
    _awake = on;
    ref.read(systemShellProvider).keepAwake(on);
  }

  void _sleepWhenIdle() {
    if (state.run == null && state.queue.isEmpty) _keepAwake(false);
  }

  void _setQueue(String id, {required bool inFront}) => state = state.copyWith(
    queue: [
      if (inFront) id,
      for (final q in state.queue)
        if (q != id) q,
    ],
  );

  Future<void> _pump() async {
    if (state.run != null || state.queue.isEmpty) return _sleepWhenIdle();
    final id = state.queue.first;
    final s = state[id];
    _setQueue(id, inFront: false);
    if (s == null) return _pump();
    _retry?.cancel();
    _keepAwake(true);
    state = state.copyWith(run: () => AnalysisRun(id: id));
    _put(s.copyWith(status: SessionStatus.analyzing));
    try {
      final engine = await ref.read(engineProvider.future);
      if (!ref.mounted) return;
      _engine = engine;
      final settings = ref.read(talkshowSettingsProvider);
      final task = engine.analyzeTalkshow(
        locator: s.locator,
        fingerprint: s.fingerprint,
        durationFl: s.durationFl,
        names: settings.names,
      );
      _taskId = task.id;
      final sub = task.progress.listen((e) {
        final run = state.run;
        if (run?.id != id) return;
        state = state.copyWith(
          run: () => AnalysisRun(
            id: id,
            progress: e.progress,
            eta: e.eta,
            stage: e.detail?['stage'] as String? ?? run!.stage,
            cancelling: run!.cancelling,
          ),
        );
      });
      final TalkshowAnalysis done;
      try {
        done = await task.result;
      } finally {
        unawaited(sub.cancel());
      }
      if (!ref.mounted) return;
      final (result, rules) = await _propose(s.fingerprint);
      if (!ref.mounted) return;
      final now = state[id];
      if (now != null) {
        final maxSec = rules.maxSec;
        final review =
            now.review?.rerun(result, keepEdits: true, maxSec: maxSec) ??
            Review.of(result, maxSec: maxSec);
        final hasAny = review.clips.any((c) => c.list != ProposalList.dropped);
        _put(
          now.copyWith(
            review: () => review,
            rules: settings.ruleChanges,
            status: !done.hasSpeech || !result.hasSpeech
                ? SessionStatus.noSpeech
                : !hasAny
                ? SessionStatus.noQuestions
                : now.made
                ? SessionStatus.created
                : SessionStatus.ready,
          ),
        );
      }
      state = state.copyWith(news: () => id);
    } on TaskCancelledException {
      if (!ref.mounted) return;
      final now = state[id];
      if (now != null) _put(now.copyWith(status: _before(now)));
    } on EngineException catch (e) {
      if (!ref.mounted) return;
      if (e.error == AcError.busy) return _waitForOther(id);
      final now = state[id];
      if (now != null) {
        _put(
          now.copyWith(
            status: SessionStatus.failed,
            error: () => e.message ?? e.error.wireName,
          ),
        );
      }
      state = state.copyWith(news: () => id);
    }
    _taskId = 0;
    state = state.copyWith(run: () => null);
    unawaited(_pump());
  }

  /// Captions or swear words are being recognised: this one keeps its place.
  void _waitForOther(String id) {
    _taskId = 0;
    final cancelled = state.run?.cancelling ?? false;
    state = state.copyWith(run: () => null);
    final s = state[id];
    if (s == null || cancelled) {
      if (s != null) _put(s.copyWith(status: _before(s)));
      unawaited(_pump());
      return;
    }
    _put(s.copyWith(status: SessionStatus.queued));
    _setQueue(id, inFront: true);
    _retry = Timer(ref.read(talkshowRetryProvider), () => unawaited(_pump()));
  }

  Future<(TalkshowResult, TalkshowRules)> _propose(String fingerprint) async {
    final engine = await ref.read(engineProvider.future);
    final base = await ref.read(defaultRulesProvider.future);
    final settings = ref.read(talkshowSettingsProvider);
    final rules = base.merged(settings.ruleChanges);
    return (
      await engine.proposeTalkshow(
        fingerprint,
        rules: rules,
        names: settings.names,
      ),
      rules,
    );
  }

  /// Runs the rules again on the stored analysis; reason `not_analyzed` when
  /// it was cleared. The caller keeps the result (it can be undone).
  Future<Review> rerun(String id, Review now, {required bool keepEdits}) async {
    final s = state[id]!;
    final (result, rules) = await _propose(s.fingerprint);
    final after = state[id];
    if (after != null) {
      _put(
        after.copyWith(rules: ref.read(talkshowSettingsProvider).ruleChanges),
        soon: true,
      );
    }
    return now.rerun(result, keepEdits: keepEdits, maxSec: rules.maxSec);
  }

  // ----------------------------------------------------------- projects

  JsonMap _media(TalkshowSession s) => {'locator': s.locator, 'probe': s.probe};

  JsonMap? _crop(TalkshowSession s) =>
      FrameCrop.ofProbe(s.media, ref.read(talkshowSettingsProvider).crop);

  static JsonMap clipJson(ReviewClip c) => {
    'startFl': c.startFl,
    'endFl': c.endFl,
    'cuts': [for (final x in c.cuts) x.toJson()],
    'title': c.title,
  };

  /// `talkshow.build` for [mode] of one live.
  JsonMap buildCommand(
    TalkshowSession s,
    String mode, {
    bool replace = false,
    List<JsonMap> clips = const [],
    bool captions = false,
  }) {
    final names = ref.read(talkshowSettingsProvider).names;
    return {
      'cmd': 'talkshow.build',
      'mode': mode,
      'replace': replace,
      'media': _media(s),
      'liveDate': s.date.iso,
      'crop': _crop(s),
      'clips': clips,
      'captions': captions,
      if (names.isNotEmpty) 'names': [for (final n in names) n.toJson()],
    };
  }

  /// Names the projects would get, with ` (2)` where taken.
  Future<({String highlight, String long})> projectNames(String id) async {
    final repo = await ref.read(projectRepositoryProvider.future);
    final taken = {for (final x in await repo.list()) x.name};
    final label = state.labelOf(id);
    return (
      highlight: freeName('${label}Talkshow', taken),
      long: freeName('${label}Talkshow_Full', taken),
    );
  }

  /// Makes the projects that were asked for. What was made before an error
  /// stays, and is told with it.
  Future<BuildResult> makeProjects(
    String id, {
    bool highlight = false,
    bool long = false,
    bool source = false,
  }) async {
    final out = BuildResult();
    final s = state[id];
    if (s == null) return out;
    flush(id);
    final label = state.labelOf(id);
    try {
      final repo = await ref.read(projectRepositoryProvider.future);
      final names = await projectNames(id);
      Future<(MadeProject, JsonMap, Duration)> make(
        String wanted,
        String name,
        JsonMap command, {
        JsonMap? options,
      }) async {
        final watch = Stopwatch()..start();
        final (folder, r) = await repo.createTalkshow(
          name: name,
          creatorId: s.creatorId,
          command: command,
          options: options,
        );
        if (name != wanted) out.renamed.add((wanted, name));
        return (MadeProject(folder, name), r, watch.elapsed);
      }

      if (highlight) {
        final clips = s.review!.selected;
        if (clips.length > maxHighlights) {
          throw const EngineException(
            AcError.invalidArgument,
            'too_many_highlights',
          );
        }
        final (made, r, took) = await make(
          '${label}Talkshow',
          names.highlight,
          buildCommand(
            s,
            'highlight',
            clips: [for (final c in clips) clipJson(c)],
            captions: true,
          ),
          options: {
            'cmd': 'subclip.set_options',
            'nameTemplate': defaultNameTemplate,
            'liveDate': s.date.code,
          },
        );
        out
          ..highlight = made
          ..highlightTime = took
          ..clips = clips.length
          ..captions = (r['captions'] as num?)?.round() ?? 0;
        final built = (r['clips'] as List?) ?? const [];
        for (var i = 0; i < clips.length; i++) {
          final b = i < built.length ? built[i] as Map : const {};
          if (clips[i].noTitle || b['titleClipId'] == null) {
            out.untitled.add('HL${'${i + 1}'.padLeft(2, '0')}');
          }
        }
        ref.read(pendingScansProvider.notifier).add(made.folder);
        _made(id, (x) => x.copyWith(highlight: made));
      }
      if (long) {
        final (made, _, took) = await make(
          '${label}Talkshow_Full',
          names.long,
          buildCommand(
            s,
            'long',
            clips: [
              for (final r in s.review!.longRanges)
                {...r.toJson(), 'cuts': const <Object?>[], 'title': ''},
            ],
          ),
        );
        out
          ..long = made
          ..longTime = took;
        _made(id, (x) => x.copyWith(long: made));
      }
      if (source) {
        final (made, _, _) = await make(
          '${label}Talkshow',
          names.highlight,
          buildCommand(s, 'source'),
        );
        out.source = made;
        _made(id, (x) => x.copyWith(source: made));
      }
    } on EngineException catch (e) {
      out.error = e;
    } finally {
      if (ref.mounted) {
        await ref.read(projectsControllerProvider.notifier).refresh();
      }
    }
    return out;
  }

  void _made(String id, TalkshowSession Function(TalkshowSession s) f) {
    final s = state[id];
    if (s == null) return;
    final next = f(s);
    _put(
      // A live without questions stays one.
      next.status == SessionStatus.ready
          ? next.copyWith(status: SessionStatus.created)
          : next,
    );
  }
}

final talkshowControllerProvider =
    NotifierProvider<TalkshowController, TalkshowState>(TalkshowController.new);

/// Talkshow screens on top: the status bar is not needed there.
final talkshowScreensProvider = Provider<ValueNotifier<int>>(
  // Not disposed here: a screen may go in the same frame as the app.
  (ref) => ValueNotifier(0),
);

// --------------------------------------------------------------- preflight

enum CheckKind { engine, tooLong, model, disk }

enum CheckLevel { ok, block }

class PreflightItem {
  const PreflightItem(this.kind, this.level, [this.bytes]);

  final CheckKind kind;
  final CheckLevel level;

  /// Free bytes, for [CheckKind.disk].
  final int? bytes;
}

/// Room the transcript and the measures of the longest live may take. The
/// engine gives no estimate; this is well above it.
const analysisBytes = 200 << 20;

/// What stands in the way of analysing one live (F-063 1, C3).
final preflightProvider = FutureProvider.autoDispose
    .family<List<PreflightItem>, String>((ref, id) async {
      final s = ref.watch(talkshowControllerProvider.select((x) => x[id]));
      final engine = await ref.watch(engineProvider.future);
      final paths = await ref.watch(appPathsProvider.future);
      if (s == null) return const [];
      if (!engine.canTalkshow) {
        return const [PreflightItem(CheckKind.engine, CheckLevel.block)];
      }
      final info = await engine.asrInfo();
      final free = ref.read(systemShellProvider).freeBytes(paths.appDataDir);
      return [
        if (s.tooLong) const PreflightItem(CheckKind.tooLong, CheckLevel.block),
        PreflightItem(
          CheckKind.model,
          info['available'] == true ? CheckLevel.ok : CheckLevel.block,
        ),
        if (free != null)
          PreflightItem(
            CheckKind.disk,
            free < analysisBytes ? CheckLevel.block : CheckLevel.ok,
            free,
          ),
      ];
    }, retry: (_, _) => null);

/// The live that is open on the talkshow screen.
class SelectedLive extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? id) => state = id;
}

final talkshowSelectedProvider = NotifierProvider<SelectedLive, String?>(
  SelectedLive.new,
);
