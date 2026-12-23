// Automatic captions (F-036): runs the speech recognition of one project and
// puts the result on the subtitle track. The user can keep editing meanwhile.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/domain/timeline_model.dart';

const defaultPhraseWords = 3;
const maxPhraseWords = 5;

/// State of the speech model on this machine.
class AsrInfo {
  const AsrInfo({
    required this.available,
    this.reason = '',
    this.cacheBytes = 0,
  });

  factory AsrInfo.fromJson(JsonMap j) => AsrInfo(
    available: j['available'] == true,
    reason: j['reason'] as String? ?? '',
    cacheBytes: j['cacheBytes'] as int? ?? 0,
  );

  final bool available;

  /// Why not: `bundle_missing`, `file_missing: x`, `file_damaged: x`,
  /// `unsupported_platform`.
  final String reason;
  final int cacheBytes;

  bool get unsupported => reason.startsWith('unsupported_platform');
}

final asrInfoProvider = FutureProvider.autoDispose<AsrInfo>((ref) async {
  final engine = await ref.watch(engineProvider.future);
  try {
    return AsrInfo.fromJson(await engine.asrInfo());
  } on EngineException {
    return const AsrInfo(available: false, reason: 'unsupported_platform');
  }
});

/// Words per caption used last (this session).
class PhraseWords extends Notifier<int> {
  @override
  int build() => defaultPhraseWords;
  void set(int n) => state = n.clamp(1, maxPhraseWords);
}

final phraseWordsProvider = NotifierProvider<PhraseWords, int>(PhraseWords.new);

class CaptionJob {
  const CaptionJob({
    this.running = false,
    this.loading = false,
    this.progress = 0,
    this.eta,
  });

  final bool running;

  /// The model is being loaded: no progress yet.
  final bool loading;
  final double progress;
  final Duration? eta;
}

class CaptionResult {
  const CaptionResult({
    this.count = 0,
    this.dropped = 0,
    this.stale = 0,
    this.question = '',
  });

  final int count;

  /// Not added: overlapping voices, or an edited caption was kept there.
  final int dropped;

  /// Clips changed while the recognition ran; they got no captions.
  final int stale;

  /// First question heard: a suggestion for the title.
  final String question;

  bool get noSpeech => count == 0 && dropped == 0 && stale == 0;
}

class CaptionJobController extends Notifier<CaptionJob> {
  CaptionJobController(this.projectFolder);

  final String projectFolder;
  EngineApi? _engine;
  int _taskId = 0;
  bool _stop = false;

  @override
  CaptionJob build() {
    ref.onDispose(cancel);
    return const CaptionJob();
  }

  EditorController get _editor =>
      ref.read(editorControllerProvider(projectFolder).notifier);

  /// Recognises [clipIds] or [range] (null = the whole project) and replaces
  /// the captions there. Null when cancelled or when the edit failed (already
  /// reported); throws [EngineException] when the recognition fails.
  /// [apply] runs the edit instead of the editor (AI channel).
  Future<CaptionResult?> generate({
    List<String>? clipIds,
    (int, int)? range,
    int? maxWords,
    bool keepEdited = true,
    Future<JsonMap?> Function(JsonMap command)? apply,
  }) async {
    if (state.running) {
      throw const EngineException(AcError.busy, 'asr_running');
    }
    _stop = false;
    state = const CaptionJob(running: true, loading: true);
    StreamSubscription<TaskProgress>? sub;
    try {
      final editor = _editor;
      final engine = _engine = editor.engine;
      final task = engine.startAsr(editor.handle, {
        'clipIds': ?clipIds,
        if (range != null)
          'rangeFl': {'startFl': range.$1, 'endFl': range.$2},
        'maxWords': maxWords ?? ref.read(phraseWordsProvider),
      });
      _taskId = task.id;
      sub = task.progress.listen((p) {
        if (!ref.mounted) return;
        state = CaptionJob(
          running: true,
          loading: p.detail?['stage'] == 'loading',
          progress: p.progress,
          eta: p.eta,
        );
      });
      final asr = await task.result;
      _taskId = 0;
      if (!ref.mounted || _stop) return null;
      final question = asr['question'] as String? ?? '';
      if ((asr['captions'] as List? ?? const []).isEmpty) {
        return const CaptionResult();
      }
      final command = <String, Object?>{
        'cmd': 'captions.apply',
        'asr': asr,
        'keepEdited': keepEdited,
      };
      final r = await (apply ?? editor.execute)(command);
      if (r == null) return null;
      return CaptionResult(
        count: r['count'] as int? ?? 0,
        dropped: r['dropped'] as int? ?? 0,
        stale: (r['staleClipIds'] as List?)?.length ?? 0,
        question: question,
      );
    } on TaskCancelledException {
      return null;
    } finally {
      _taskId = 0;
      unawaited(sub?.cancel());
      if (ref.mounted) {
        state = const CaptionJob();
        ref.invalidate(asrInfoProvider);
      }
    }
  }

  /// Finished parts stay stored: the next run continues from there.
  void cancel() {
    _stop = true;
    final id = _taskId;
    if (id == 0) return;
    _engine?.cancelTask(id).ignore();
  }
}

final captionJobProvider = NotifierProvider.autoDispose
    .family<CaptionJobController, CaptionJob, String>(
      CaptionJobController.new,
    );

extension CaptionTimeline on TimelineModel {
  List<TimelineClip> get captions =>
      tracks.where((t) => t.kind == TrackKind.subtitle).firstOrNull?.clips ??
      const [];

  /// Captions a run on [clipIds] or [range] would replace.
  List<TimelineClip> captionsIn({
    Iterable<String>? clipIds,
    (int, int)? range,
  }) {
    final parts = clipIds == null
        ? [range ?? (0, durationFl)]
        : [
            for (final id in clipIds)
              if (clipById(id) case final c?) (c.startFl, c.endFl),
          ];
    return [
      for (final c in captions)
        if (parts.any((p) {
          final mid = c.startFl + c.durationFl ~/ 2;
          return mid >= p.$1 && mid < p.$2;
        }))
          c,
    ];
  }
}
