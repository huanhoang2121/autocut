// Export of selected child clips, one file each (F-074 7-11). The clips are
// exported one after another with `ac_export_start` on the project as it was
// when the user pressed "Xuất"; the durable job queue (ADR-011) will replace
// this loop when it exists.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import '../../../core/platform/system_shell.dart';
import '../../../core/settings/prefs_store.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/domain/subclip.dart';
import '../../editor/domain/subclip_names.dart';
import 'export_controller.dart';

enum BatchItemState { waiting, running, done, skipped, failed, cancelled }

/// Reasons kept in the project next to engine error codes.
abstract final class SubclipExportError {
  static const cancelled = 'cancelled';
  static const nameTaken = 'name_taken';
  static const mediaOffline = 'media_offline';
}

class BatchItem {
  const BatchItem({
    required this.clip,
    this.state = BatchItemState.waiting,
    this.progress = 0,
    this.path,
    this.bytes = 0,
    this.error,
    this.fallback = false,
  });

  final Subclip clip;
  final BatchItemState state;
  final double progress;
  final String? path;
  final int bytes;

  /// [SubclipExportError] or an engine error name.
  final String? error;
  final bool fallback;

  BatchItem copyWith({
    BatchItemState? state,
    double? progress,
    String? path,
    int? bytes,
    String? error,
    bool? fallback,
  }) => BatchItem(
    clip: clip,
    state: state ?? this.state,
    progress: progress ?? this.progress,
    path: path ?? this.path,
    bytes: bytes ?? this.bytes,
    error: error ?? this.error,
    fallback: fallback ?? this.fallback,
  );
}

enum BatchPhase { options, running, done }

class SubclipBatch {
  const SubclipBatch({
    this.phase = BatchPhase.options,
    this.selected = const {},
    this.shortSide = 1080,
    this.fps = 30,
    this.quality = 'recommended',
    this.bytesPerSecond,
    this.estimateError,
    this.items = const [],
    this.eta,
    this.cancelConfirm = false,
    this.stopped = false,
    this.elapsed = Duration.zero,
  });

  final BatchPhase phase;
  final Set<String> selected;
  final int shortSide;
  final int fps;
  final String quality;
  final double? bytesPerSecond;
  final EngineException? estimateError;

  /// The running or finished batch, in timeline order.
  final List<BatchItem> items;
  final Duration? eta;
  final bool cancelConfirm;

  /// The batch ended early (disk full, or another export is running).
  final bool stopped;
  final Duration elapsed;

  int count(BatchItemState s) => items.where((i) => i.state == s).length;
  int get running => items.indexWhere((i) => i.state == BatchItemState.running);

  /// Part of the whole batch done, by clip length.
  double get progress {
    var all = 0, done = 0.0;
    for (final i in items) {
      final d = i.clip.durationFl;
      all += d;
      done += switch (i.state) {
        BatchItemState.waiting => 0,
        BatchItemState.running => d * i.progress,
        _ => d,
      };
    }
    return all == 0 ? 0 : done / all;
  }

  /// Clips "Xuất lại các clip lỗi" would take.
  Set<String> get retry => {
    for (final i in items)
      if (i.state == BatchItemState.failed ||
          i.state == BatchItemState.cancelled ||
          i.state == BatchItemState.waiting)
        i.clip.id,
  };

  SubclipBatch copyWith({
    BatchPhase? phase,
    Set<String>? selected,
    int? shortSide,
    int? fps,
    String? quality,
    double? Function()? bytesPerSecond,
    EngineException? Function()? estimateError,
    List<BatchItem>? items,
    Duration? Function()? eta,
    bool? cancelConfirm,
    bool? stopped,
    Duration? elapsed,
  }) => SubclipBatch(
    phase: phase ?? this.phase,
    selected: selected ?? this.selected,
    shortSide: shortSide ?? this.shortSide,
    fps: fps ?? this.fps,
    quality: quality ?? this.quality,
    bytesPerSecond: bytesPerSecond == null
        ? this.bytesPerSecond
        : bytesPerSecond(),
    estimateError: estimateError == null ? this.estimateError : estimateError(),
    items: items ?? this.items,
    eta: eta == null ? this.eta : eta(),
    cancelConfirm: cancelConfirm ?? this.cancelConfirm,
    stopped: stopped ?? this.stopped,
    elapsed: elapsed ?? this.elapsed,
  );
}

/// Longest path Windows programs open without special settings.
const _maxPath = 255;

/// File name (no extension) of [clip] and its version. [version] > 1 adds
/// `_v<n>`; [fits] says whether the full path is short enough.
String stemFor(
  Subclip clip,
  EditorState s, {
  required int version,
  required bool Function(String stem) fits,
}) {
  final created = s.highlight.createdAt ?? DateTime.now();
  final suffix = version > 1 ? '_v$version' : '';
  for (var max = maxTitleInName; ; max -= 8) {
    final stem =
        subclipFileName(
          template:
              s.highlight.nameTemplate ?? (clip.part ? partNameTemplate : null),
          liveDate: s.highlight.liveDate ?? liveDateOf(created),
          code: clip.code,
          title: clip.titleText,
          projectName: s.name,
          maxTitle: math.max(8, max),
        ) +
        suffix;
    if (max <= 8 || fits(stem)) return stem;
  }
}

/// Where [clip] goes in [folder]; `path` is null when a file that Autocut did
/// not write for it has the name (never overwritten).
({String name, String? path, int version}) planFile(
  Subclip clip,
  EditorState s,
  String folder, {
  Set<String> taken = const {},
}) {
  bool fits(String stem) =>
      p.join(folder, '$stem.mp4').length <= _maxPath &&
      utf8.encode(stem).length <= 240;
  var version = clip.modified ? clip.lastVersion + 1 : 1;
  if (clip.part && version > 1) {
    // Parts change their number: the versions count per name.
    final own = stemFor(clip, s, version: 1, fits: fits);
    if (!(clip.lastFile ?? '').startsWith(own)) version = 1;
  }
  while (true) {
    final base = stemFor(clip, s, version: version, fits: fits);
    var stem = base;
    // Two clips of this batch with the same name: ` (2)`, ` (3)`…
    for (var i = 2; taken.contains(stem.toLowerCase()); i++) {
      stem = '$base ($i)';
    }
    final path = p.join(folder, '$stem.mp4');
    if (FileSystemEntity.typeSync(path) == FileSystemEntityType.notFound) {
      return (name: stem, path: path, version: version);
    }
    // The name may be that of another part, exported before it was divided.
    if (version == 1 && !clip.part) {
      return (name: stem, path: null, version: 1);
    }
    version++;
  }
}

class SubclipBatchController extends Notifier<SubclipBatch> {
  SubclipBatchController(this.projectId);

  final String projectId;

  // What suits a highlight does not suit a part of a talkshow.
  String get _prefs0 => editor.hasParts ? 'export.parts' : 'export.subclips';
  String get _prefSide => '$_prefs0.shortSide';
  String get _prefQuality => '$_prefs0.quality';

  EngineTask<JsonMap>? _task;
  EngineApi? _engine;
  bool _cancelAll = false;
  bool _awake = false;
  int _estimateSeq = 0;
  PrefsStore? _prefs;

  late final SystemShell _shell = ref.read(systemShellProvider);

  EditorController get _editor =>
      ref.read(editorControllerProvider(projectId).notifier);
  EditorState get editor =>
      ref.read(editorControllerProvider(projectId)).requireValue;
  ExportUi? get _common => ref.read(exportControllerProvider(projectId)).value;

  @override
  SubclipBatch build() {
    ref.onDispose(() {
      if (_awake) _shell.keepAwake(false);
      // The project was left: the unfinished file goes away.
      final task = _task, engine = _engine;
      if (task != null && engine != null) {
        unawaited(engine.cancelTask(task.id).catchError((Object _) {}));
      }
    });
    final s = ref.read(editorControllerProvider(projectId)).value;
    if (s == null) return const SubclipBatch();
    final fps = s.timeline.fps.value.round();
    Timer.run(_restore);
    return SubclipBatch(
      selected: {
        for (final c in s.subclips)
          if (c.needsExport) c.id,
      },
      fps: exportFpsOptions.contains(fps) ? fps : 30,
      // F-074 4a: highlight clips are about 6 Mbps.
      quality: s.aspect == ProjectAspect.portrait ? 'low' : 'recommended',
    );
  }

  Future<void> _restore() async {
    try {
      _prefs = await ref.read(prefsStoreProvider.future);
    } on Object {
      _prefs = null;
    }
    if (!ref.mounted) return;
    final side = _prefs?.get<int>(_prefSide);
    final quality = _prefs?.get<String>(_prefQuality);
    state = state.copyWith(
      shortSide: exportShortSides.contains(side) ? side : null,
      quality: const ['low', 'recommended', 'high'].contains(quality)
          ? quality
          : null,
    );
    await _estimate();
  }

  // ------------------------------------------------------------ options

  void select(Set<String> ids) => state = state.copyWith(selected: ids);

  void toggle(String id) {
    final next = {...state.selected};
    if (!next.remove(id)) next.add(id);
    select(next);
  }

  void pickNeeded() => select({
    for (final c in editor.subclips)
      if (c.needsExport) c.id,
  });
  void pickAll() => select({for (final c in editor.subclips) c.id});

  void setShortSide(int v) {
    _prefs?.set(_prefSide, v);
    state = state.copyWith(shortSide: v);
    unawaited(_estimate());
  }

  void setFps(int v) {
    state = state.copyWith(fps: v);
    unawaited(_estimate());
  }

  void setQuality(String v) {
    _prefs?.set(_prefQuality, v);
    state = state.copyWith(quality: v);
    unawaited(_estimate());
  }

  ExportSettings _settings({(int, int)? range, JsonMap? document}) =>
      ExportSettings(
        shortSide: state.shortSide,
        fps: FrameRate.fps(state.fps),
        encoder: (_common?.encoder ?? ExportEncoder.fast).wire,
        quality: state.quality,
        rangeFl: range,
        document: document,
      );

  /// Size per second, from the longest clip.
  Future<void> _estimate() async {
    final clips = editor.subclips;
    if (clips.isEmpty) return;
    final longest = clips.reduce(
      (a, b) => a.durationFl >= b.durationFl ? a : b,
    );
    final seq = ++_estimateSeq;
    double? rate;
    EngineException? error;
    try {
      final r = await _editor.engine.estimateExport(
        _editor.handle,
        _settings(range: (longest.startFl, longest.endFl)),
      );
      final bytes = (r['estimatedBytes'] as num?)?.toDouble();
      rate = bytes == null
          ? null
          : bytes / Flicks.toSeconds(longest.durationFl);
    } on EngineException catch (e) {
      error = e;
    }
    if (!ref.mounted || seq != _estimateSeq) return;
    state = state.copyWith(
      bytesPerSecond: () => rate,
      estimateError: () => error,
    );
  }

  /// Codes of the selected clips that use a missing file.
  List<Subclip> offline(EditorState s) => [
    for (final c in s.subclips)
      if (state.selected.contains(c.id) && _usesOffline(c, s)) c,
  ];

  static bool _usesOffline(Subclip c, EditorState s) {
    final missing = {
      for (final m in s.media)
        if (m.offline) m.id,
    };
    return missing.isNotEmpty &&
        s.timeline.tracks.any(
          (t) => t.clips.any(
            (k) =>
                missing.contains(k.mediaId) &&
                k.startFl < c.endFl &&
                k.endFl > c.startFl,
          ),
        );
  }

  // ------------------------------------------------------------ batch

  /// Exports the selected clips into [folder].
  Future<void> start(String folder) async {
    if (state.phase == BatchPhase.running || state.selected.isEmpty) return;
    await _editor.settleText();
    final wanted = state.selected;
    final engine = _engine = _editor.engine;
    final handle = _editor.handle;
    // The picture of the project every clip is made from, and the child
    // clips as they are in it.
    final doc = await engine.getJson(handle, 'project');
    if (!ref.mounted) return;
    final s = editor;
    final clips = [
      for (final c in Subclip.listFrom(doc))
        if (wanted.contains(c.id)) c,
    ]..sort((a, b) => a.startFl.compareTo(b.startFl));
    if (clips.isEmpty) return;

    _cancelAll = false;
    final clock = Stopwatch()..start();
    _shell.keepAwake(true);
    _awake = true;
    state = state.copyWith(
      phase: BatchPhase.running,
      items: [for (final c in clips) BatchItem(clip: c)],
      eta: () => null,
      cancelConfirm: false,
      stopped: false,
    );
    final taken = <String>{};
    var stopped = false;
    for (var i = 0; i < clips.length && !_cancelAll && !stopped; i++) {
      final clip = clips[i];
      if (state.items[i].state != BatchItemState.waiting) continue;
      final last = clip.lastFile;
      if (clip.status == SubclipStatus.exported &&
          last != null &&
          File(p.join(folder, last)).existsSync()) {
        _put(
          i,
          (x) => x.copyWith(
            state: BatchItemState.skipped,
            path: p.join(folder, last),
          ),
        );
        continue;
      }
      if (_usesOffline(clip, s)) {
        await _fail(i, SubclipExportError.mediaOffline);
        continue;
      }
      final plan = planFile(clip, s, folder, taken: taken);
      final path = plan.path;
      if (path == null) {
        await _fail(i, SubclipExportError.nameTaken);
        continue;
      }
      taken.add(plan.name.toLowerCase());
      _put(i, (x) => x.copyWith(state: BatchItemState.running, path: path));
      try {
        final r = await _run(i, clip, doc, path, clock);
        if (!ref.mounted) return;
        await _record({
          'subclipId': clip.id,
          'status': 'exported',
          'file': p.basename(path),
          'number': clip.number,
          'version': plan.version,
          'at': DateTime.now().toUtc().toIso8601String(),
          'contentHash': clip.contentHash,
        });
        if (!ref.mounted) return;
        _put(
          i,
          (x) => x.copyWith(
            state: BatchItemState.done,
            bytes: (r['bytes'] as num?)?.toInt() ?? 0,
            fallback: (r['encoder'] as Map?)?['fallback'] == true,
          ),
        );
      } on TaskCancelledException {
        if (!ref.mounted) return;
        await _fail(
          i,
          SubclipExportError.cancelled,
          state: BatchItemState.cancelled,
        );
      } on EngineException catch (e) {
        if (!ref.mounted) return;
        if (e.error == AcError.busy) {
          // Someone else is exporting: nothing wrong with this clip.
          _put(i, (x) => x.copyWith(state: BatchItemState.waiting));
          stopped = true;
        } else {
          await _fail(i, e.error.wireName);
          stopped = e.error == AcError.diskFull;
        }
      }
      if (!ref.mounted) return;
    }
    _shell.keepAwake(false);
    _awake = false;
    state = state.copyWith(
      phase: BatchPhase.done,
      eta: () => null,
      cancelConfirm: false,
      stopped: stopped,
      elapsed: clock.elapsed,
    );
    await _editor.refresh();
  }

  Future<JsonMap> _run(
    int i,
    Subclip clip,
    JsonMap doc,
    String path,
    Stopwatch clock,
  ) async {
    final task = _editor.engine.startExport(
      _editor.handle,
      _settings(range: (clip.startFl, clip.endFl), document: doc),
      path,
    );
    _task = task;
    final before = clock.elapsed;
    final sub = task.progress.listen((e) {
      if (!ref.mounted || _task != task) return;
      _put(i, (x) => x.copyWith(progress: e.progress));
      // Speed of this clip, for the rest of the batch.
      final done = clip.durationFl * e.progress;
      if (e.progress < 0.05 || done <= 0) return;
      final spent = (clock.elapsed - before).inMilliseconds;
      final left = [
        for (final x in state.items)
          if (x.state == BatchItemState.waiting) x.clip.durationFl,
      ].fold<double>(clip.durationFl - done, (a, b) => a + b);
      state = state.copyWith(
        eta: () => Duration(milliseconds: (spent * left / done).round()),
      );
    });
    try {
      return await task.result;
    } finally {
      _task = null;
      unawaited(sub.cancel());
    }
  }

  void _put(int i, BatchItem Function(BatchItem) f) => state = state.copyWith(
    items: [for (final (k, x) in state.items.indexed) k == i ? f(x) : x],
  );

  Future<void> _fail(
    int i,
    String error, {
    BatchItemState state = BatchItemState.failed,
  }) async {
    _put(i, (x) => x.copyWith(state: state, error: error));
    await _record({
      'subclipId': this.state.items[i].clip.id,
      'status': 'failed',
      'error': error,
    });
  }

  Future<void> _record(JsonMap fields) async {
    try {
      await _editor.engine.execute(_editor.handle, {
        'cmd': 'subclip.set_export',
        ...fields,
      });
    } on EngineException {
      // The child clip was removed meanwhile: nothing to mark.
    }
  }

  /// Cancels the clip being exported, or drops a waiting one.
  Future<void> cancelItem(int i) async {
    if (state.phase != BatchPhase.running) return;
    switch (state.items[i].state) {
      case BatchItemState.waiting:
        await _fail(
          i,
          SubclipExportError.cancelled,
          state: BatchItemState.cancelled,
        );
      case BatchItemState.running:
        await _cancelTask();
      default:
        break;
    }
  }

  Future<void> _cancelTask() async {
    final t = _task;
    if (t == null) return;
    try {
      await _editor.engine.cancelTask(t.id);
    } on EngineException {
      // Already finished.
    }
  }

  void askCancel(bool v) => state = state.copyWith(cancelConfirm: v);

  Future<void> cancelAll() async {
    _cancelAll = true;
    await _cancelTask();
  }

  /// Back to the list with the clips that did not make it ticked.
  void retryFailed() => state = state.copyWith(
    phase: BatchPhase.options,
    selected: state.retry,
    items: const [],
  );
}

final subclipBatchProvider = NotifierProvider.autoDispose
    .family<SubclipBatchController, SubclipBatch, String>(
      SubclipBatchController.new,
    );
