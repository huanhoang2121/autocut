// Media import (F-002): probe picked/dropped files through the engine with
// bounded concurrency, report progress "x/N" with cancel, collect failures
// with a reason, then add everything that probed fine to the project media
// pool (and optionally the timeline) as ONE undo step.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../editor/application/editor_controller.dart';
import '../domain/media_item.dart';

/// One file that could not be imported (F-002 5).
class ImportFailure {
  const ImportFailure(this.name, this.error);

  final String name;

  /// `UNSUPPORTED_FORMAT`, `CORRUPT_FILE`, `DRM_PROTECTED`, `NOT_FOUND`, `IO`
  /// (engine-api.md 7.1); anything else is shown as "cannot read".
  final AcError error;
}

class ImportState {
  const ImportState({
    this.running = false,
    this.total = 0,
    this.done = 0,
    this.failures = const [],
  });

  final bool running;
  final int total;
  final int done;

  /// Failures of the recent imports, shown in the media panel until
  /// dismissed (session only).
  final List<ImportFailure> failures;

  ImportState copyWith({
    bool? running,
    int? total,
    int? done,
    List<ImportFailure>? failures,
  }) => ImportState(
    running: running ?? this.running,
    total: total ?? this.total,
    done: done ?? this.done,
    failures: failures ?? this.failures,
  );
}

/// Summary of one finished import, for a snackbar.
class ImportResult {
  const ImportResult({
    required this.added,
    required this.reused,
    required this.failed,
    required this.skippedOverLimit,
    required this.cancelled,
    this.reusedName,
    this.layerIds = const [],
    this.soundOnlyId,
  });

  /// Layers made of the pictures and videos (F-031).
  final List<String> layerIds;

  /// Media id of a file without a picture that was meant to be a layer.
  final String? soundOnlyId;

  final int added;
  final int reused;
  final int failed;

  /// Files beyond [MediaImportController.maxFiles] (F-002 m1).
  final int skippedOverLimit;
  final bool cancelled;
  final String? reusedName;
}

class MediaImportController extends Notifier<ImportState> {
  MediaImportController(this.projectFolder);

  final String projectFolder;

  /// Most files accepted at once (F-002 1, m1).
  static const maxFiles = 200;

  /// Probes running at the same time.
  static const concurrency = 4;

  final Set<int> _runningTasks = {};
  bool _cancelled = false;

  @override
  ImportState build() {
    return const ImportState();
  }

  EditorController get _editor =>
      ref.read(editorControllerProvider(projectFolder).notifier);

  /// Imports [locators] in the given order. With [toTimeline], new clips go
  /// after the clip under the playhead on the main track (audio-only files
  /// on an audio track at the playhead), keeping that order (F-002 2, m2).
  /// With [layersAt], pictures and videos become layers at that time instead,
  /// in the same undo step (F-031).
  Future<ImportResult?> importLocators(
    List<String> locators, {
    bool toTimeline = false,
    int? layersAt,
    String? layerTrackId,
  }) async {
    if (state.running || locators.isEmpty) return null;
    final skipped = math.max(0, locators.length - maxFiles);
    final list = locators.take(maxFiles).toList(growable: false);
    final editor = _editor;
    final engine = editor.engine;
    _cancelled = false;
    state = state.copyWith(running: true, total: list.length, done: 0);

    final probes = List<ProbeResult?>.filled(list.length, null);
    final failures = <ImportFailure>[];
    var next = 0;
    Future<void> worker() async {
      while (!_cancelled && next < list.length) {
        final i = next++;
        final task = engine.probe(list[i]);
        _runningTasks.add(task.id);
        try {
          probes[i] = await task.result;
        } on TaskCancelledException {
          // Cancelled by the user: neither imported nor failed.
        } on EngineException catch (e) {
          failures.add(ImportFailure(_nameOf(list[i]), e.error));
        } finally {
          _runningTasks.remove(task.id);
        }
        if (ref.mounted) state = state.copyWith(done: state.done + 1);
      }
    }

    await Future.wait([
      for (var i = 0; i < math.min(concurrency, list.length); i++) worker(),
    ]);
    if (!ref.mounted) return null;

    // Add what probed fine (also after a cancel: finished files are kept).
    var added = 0;
    var reused = 0;
    String? reusedName;
    final layerIds = <String>[];
    String? soundOnlyId;
    final ok = [
      for (final (i, pr) in probes.indexed)
        if (pr != null) (list[i], pr),
    ];
    if (ok.isNotEmpty) {
      final h = editor.handle;
      try {
        await editor.settleText();
        await engine.beginTransaction(h, 'Import media');
        final mediaIds = <(String, ProbeResult)>[];
        for (final (locator, pr) in ok) {
          final r = await engine.execute(h, {
            'cmd': 'media.add',
            'locator': locator,
            'probe': pr.json,
          });
          if (r['existing'] == true) {
            reused++;
            reusedName = _nameOf(locator);
          } else {
            added++;
          }
          mediaIds.add((r['mediaId'] as String, pr));
        }
        EngineException? full;
        final answers = <JsonMap>[];
        if (layersAt != null) {
          for (final (id, pr) in mediaIds) {
            if (!pr.hasVideo && !pr.isImage) {
              soundOnlyId ??= id;
              continue;
            }
            try {
              final r = await engine.execute(h, {
                'cmd': 'overlay.add',
                'mediaId': id,
                'atFl': layersAt,
                'trackId': ?layerTrackId,
              });
              answers.add(r);
              layerIds.add(r['clipId'] as String);
            } on EngineException catch (e) {
              // No room for more layers: the files still are imported.
              if (!(e.message ?? '').startsWith('track_limit')) rethrow;
              full = EngineException(e.error, 'layer_limit');
              break;
            }
          }
        } else if (toTimeline) {
          answers.addAll(await _insertAll(engine, h, mediaIds));
        }
        await engine.commitTransaction(h);
        if (full != null) editor.reportError(full);
        if (EditorController.heldToPartial(answers)) {
          editor.reportPartialMedia();
        }
      } on EngineException catch (e) {
        try {
          await engine.rollbackTransaction(h);
        } on EngineException {
          // No open transaction.
        }
        added = 0;
        reused = 0;
        layerIds.clear();
        soundOnlyId = null;
        editor.reportError(e);
      }
      await editor.refresh();
    }

    final result = ImportResult(
      added: added,
      reused: reused,
      failed: failures.length,
      skippedOverLimit: skipped,
      cancelled: _cancelled,
      reusedName: reused == 1 ? reusedName : null,
      layerIds: layerIds,
      soundOnlyId: soundOnlyId,
    );
    if (!ref.mounted) return result;
    state = state.copyWith(
      running: false,
      failures: [...failures, ...state.failures],
    );
    return result;
  }

  Future<List<JsonMap>> _insertAll(
    EngineApi engine,
    ProjectHandle h,
    List<(String, ProbeResult)> media,
  ) async {
    final s = ref.read(editorControllerProvider(projectFolder)).requireValue;
    var mainAt = _editor.insertPointAtPlayhead();
    var audioAt = s.playheadFl;
    final answers = <JsonMap>[];
    for (final (mediaId, pr) in media) {
      final audioOnly = !pr.hasVideo && !pr.isImage;
      final r = await engine.execute(h, {
        'cmd': 'clip.insert',
        'mediaId': mediaId,
        'atFl': audioOnly ? audioAt : mainAt,
      });
      answers.add(r);
      final created = (r['created'] as List).cast<String>();
      if (created.isEmpty) continue;
      final clip = await engine.getJson(h, 'object:${created.first}');
      final dur = (clip['srcOutFl'] as int) - (clip['srcInFl'] as int);
      if (audioOnly) {
        audioAt += dur;
      } else {
        mainAt += dur;
      }
    }
    return answers;
  }

  /// Stops probing; files already probed are still added (F-002 3).
  Future<void> cancel() async {
    if (!state.running) return;
    _cancelled = true;
    final engine = _editor.engine;
    for (final id in _runningTasks.toList()) {
      try {
        await engine.cancelTask(id);
      } on EngineException {
        // Already finished.
      }
    }
  }

  void dismissFailures() => state = state.copyWith(failures: const []);

  static String _nameOf(String locator) => MediaItem(
    id: '',
    kind: MediaKind.video,
    locator: locator,
    fingerprint: '',
  ).name;
}

final mediaImportProvider = NotifierProvider.autoDispose
    .family<MediaImportController, ImportState, String>(
      MediaImportController.new,
    );
