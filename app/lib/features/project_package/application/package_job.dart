// The one package task of the app (F-073): export or import. It belongs to
// the app, not to a dialog: closing the dialog leaves it running.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/platform/app_paths.dart';
import '../../../core/platform/system_shell.dart';
import '../../ai_control/application/ai_control.dart';
import '../../editor/application/editor_controller.dart';
import '../../export/application/export_controller.dart';
import '../../export/application/subclip_batch_controller.dart';
import '../../projects/application/projects_controller.dart';

/// This engine makes and reads packages; null while it starts. False also
/// after it answered NOT_IMPLEMENTED.
class PackageSupport extends Notifier<bool?> {
  bool _refused = false;

  @override
  bool? build() {
    final engine = ref.watch(engineProvider).value;
    return engine == null ? null : engine.canPackage && !_refused;
  }

  void refused() {
    _refused = true;
    state = false;
  }
}

final packageSupportProvider = NotifierProvider<PackageSupport, bool?>(
  PackageSupport.new,
);

enum PackagePhase {
  /// The open project is saved first (export).
  saving,
  running,

  /// Some media are damaged: import the rest or drop everything?
  asking,

  /// The answer is being carried out.
  finishing,
  done,
  failed;

  /// No other task may start.
  bool get busy => index <= finishing.index;
}

/// What the engine does now.
enum PackageStep {
  copy,
  finalize,
  verify;

  static PackageStep fromWire(Object? s) => switch (s) {
    'finalize' => finalize,
    'verify' => verify,
    _ => copy,
  };
}

/// What was asked for; kept to try again.
sealed class PackageOrder {
  const PackageOrder(this.projectName);

  /// Of the exported project, or of the one the import makes.
  final String projectName;
}

class ExportOrder extends PackageOrder {
  const ExportOrder({
    required this.folder,
    required String projectName,
    required this.request,
  }) : super(projectName);

  /// Folder name under `projects/`.
  final String folder;
  final PackageExportRequest request;
}

class ImportOrder extends PackageOrder {
  const ImportOrder({
    required this.locator,
    required this.inspection,
    required String projectName,
    this.newName,
  }) : super(projectName);

  final String locator;
  final PackageInspection inspection;

  /// Null = as in the package.
  final String? newName;
}

@immutable
class PackageJob {
  const PackageJob({
    required this.order,
    required this.phase,
    this.step = PackageStep.copy,
    this.progress = 0,
    this.eta,
    this.bytesDone = 0,
    this.bytesTotal = 0,
    this.cancelling = false,
    this.exported,
    this.imported,
    this.error,
  });

  final PackageOrder order;
  final PackagePhase phase;
  final PackageStep step;
  final double progress;
  final Duration? eta;
  final int bytesDone;
  final int bytesTotal;
  final bool cancelling;
  final PackageExportResult? exported;

  /// Also holds the damaged media while [PackagePhase.asking].
  final PackageImportResult? imported;
  final EngineException? error;

  bool get busy => phase.busy;
  bool get isExport => order is ExportOrder;

  /// Bytes per second, from what is left and the time it takes.
  int? get speed {
    final s = (eta?.inMilliseconds ?? 0) / 1000;
    return s < 1 || bytesTotal <= bytesDone
        ? null
        : ((bytesTotal - bytesDone) / s).round();
  }

  PackageJob copyWith({
    PackagePhase? phase,
    PackageStep? step,
    double? progress,
    Duration? Function()? eta,
    int? bytesDone,
    int? bytesTotal,
    bool? cancelling,
    PackageExportResult? exported,
    PackageImportResult? imported,
    EngineException? error,
  }) => PackageJob(
    order: order,
    phase: phase ?? this.phase,
    step: step ?? this.step,
    progress: progress ?? this.progress,
    eta: eta == null ? this.eta : eta(),
    bytesDone: bytesDone ?? this.bytesDone,
    bytesTotal: bytesTotal ?? this.bytesTotal,
    cancelling: cancelling ?? this.cancelling,
    exported: exported ?? this.exported,
    imported: imported ?? this.imported,
    error: error ?? this.error,
  );
}

/// The open project could not be saved: no package is made of an old state.
const packageSaveFailed = 'package_save_failed';

/// Null = nothing going on and nothing to report.
class PackageJobController extends Notifier<PackageJob?> {
  int _taskId = 0;
  int _run = 0;
  EngineApi? _engine;

  @override
  PackageJob? build() => null;

  /// The editor of [folder] when it is the project on screen.
  EditorController? _editorOf(String folder) {
    final c = ref.read(openEditorsProvider).current;
    return c?.projectFolder == folder ? c : null;
  }

  /// [folder] is being packed: it must not be deleted now.
  bool packing(String folder) {
    final job = state;
    final order = job?.order;
    return job != null &&
        job.busy &&
        order is ExportOrder &&
        order.folder == folder;
  }

  /// Saves the project when it is open. Throws when that fails.
  Future<void> saveIfOpen(String folder) async {
    final editor = _editorOf(folder);
    if (editor == null) return;
    await editor.settleText();
    await editor.engine.saveProjectNow(editor.handle);
  }

  /// False when another package task is not over yet. The future ends when
  /// the task has started or could not.
  bool export(ExportOrder order) {
    if (state?.busy ?? false) return false;
    unawaited(_export(order));
    return true;
  }

  bool import(ImportOrder order) {
    if (state?.busy ?? false) return false;
    unawaited(_import(order));
    return true;
  }

  /// The same again after a failure.
  bool retry() => switch (state?.order) {
    final ExportOrder o => export(o),
    final ImportOrder o => import(o),
    null => false,
  };

  Future<void> _export(ExportOrder order) async {
    final run = _begin(order, PackagePhase.saving);
    await _guard(run, () async {
      _engine = await ref.read(engineProvider.future);
      final paths = await ref.read(appPathsProvider.future);
      try {
        await saveIfOpen(order.folder);
      } on EngineException catch (e) {
        throw EngineException(e.error, packageSaveFailed, e.message);
      }
      if (!_mine(run)) return;
      if (state!.cancelling) return _clear();
      final result = await _follow(
        run,
        _engine!.exportPackage(paths.projectDir(order.folder), order.request),
      );
      if (!_mine(run)) return;
      _end();
      state = state!.copyWith(
        phase: PackagePhase.done,
        progress: 1,
        cancelling: false,
        exported: result,
      );
    });
  }

  Future<void> _import(ImportOrder order) async {
    final run = _begin(order, PackagePhase.running);
    await _guard(run, () async {
      _engine = await ref.read(engineProvider.future);
      final paths = await ref.read(appPathsProvider.future);
      if (!_mine(run)) return;
      if (state!.cancelling) return _clear();
      final result = await _follow(
        run,
        _engine!.importPackage(
          order.locator,
          projectsDir: paths.projectsDir,
          name: order.newName,
        ),
      );
      if (!_mine(run)) return;
      if (!result.awaiting) return _imported(result);
      final cancelled = state!.cancelling;
      state = state!.copyWith(
        phase: PackagePhase.asking,
        cancelling: false,
        imported: result,
      );
      // Cancelled just as the copy ended.
      if (cancelled) await decide(accept: false);
    });
  }

  void _imported(PackageImportResult r) {
    _end();
    state = state!.copyWith(
      phase: PackagePhase.done,
      progress: 1,
      cancelling: false,
      imported: r,
    );
    unawaited(ref.read(projectsControllerProvider.notifier).refresh());
  }

  /// Answers [PackagePhase.asking]: import the rest, or drop everything.
  Future<void> decide({required bool accept}) async {
    final job = state;
    if (job == null || job.phase != PackagePhase.asking) return;
    final run = _run;
    state = job.copyWith(phase: PackagePhase.finishing, cancelling: !accept);
    await _guard(run, () async {
      final PackageImportResult r;
      try {
        r = await _engine!.finishPackageImport(
          job.imported!.stagingId!,
          accept: accept,
        );
      } on EngineException {
        // The engine drops what is left the next time it starts.
        if (!accept && _mine(run)) return _clear();
        rethrow;
      }
      if (_mine(run)) accept ? _imported(r) : _clear();
    });
  }

  /// Stops the task; the engine removes what it wrote.
  Future<void> cancel() async {
    final job = state;
    if (job == null || job.cancelling) return;
    if (job.phase == PackagePhase.asking) return decide(accept: false);
    if (job.phase != PackagePhase.saving && job.phase != PackagePhase.running) {
      return;
    }
    state = job.copyWith(cancelling: true);
    await _cancelTask();
  }

  Future<void> _cancelTask() async {
    if (_taskId == 0) return; // Seen as soon as the task has started.
    try {
      await _engine!.cancelTask(_taskId);
    } on EngineException {
      // Over already: its result is on the way.
    }
  }

  /// Forgets a task that is over.
  void dismiss() {
    if (!(state?.busy ?? true)) state = null;
  }

  // ---------------------------------------------------------------- running

  bool _mine(int run) => ref.mounted && run == _run && state != null;

  int _begin(PackageOrder order, PackagePhase phase) {
    _taskId = 0;
    state = PackageJob(order: order, phase: phase);
    ref.read(systemShellProvider).keepAwake(true);
    return ++_run;
  }

  Future<void> _guard(int run, Future<void> Function() f) async {
    try {
      await f();
    } on TaskCancelledException {
      if (_mine(run)) _clear();
    } on Object catch (x) {
      if (!_mine(run)) return;
      // Whatever it was: the next task must be able to start.
      final e = x is EngineException
          ? x
          : EngineException(AcError.internal, 'internal', '$x');
      _end();
      if (e.error == AcError.notImplemented) {
        ref.read(packageSupportProvider.notifier).refused();
      }
      state = state!.copyWith(
        phase: PackagePhase.failed,
        cancelling: false,
        error: e,
      );
    }
  }

  Future<T> _follow<T>(int run, EngineTask<T> task) async {
    _taskId = task.id;
    state = state!.copyWith(phase: PackagePhase.running);
    final sub = task.progress.listen((x) {
      if (!_mine(run) || state!.phase != PackagePhase.running) return;
      final d = x.detail ?? const {};
      state = state!.copyWith(
        progress: x.progress,
        eta: () => x.eta,
        step: PackageStep.fromWire(d['phase']),
        bytesDone: (d['bytesDone'] as num?)?.toInt(),
        bytesTotal: (d['bytesTotal'] as num?)?.toInt(),
      );
    });
    try {
      return await task.result;
    } finally {
      _taskId = 0;
      unawaited(sub.cancel());
    }
  }

  void _clear() {
    _end();
    state = null;
  }

  void _end() => ref.read(systemShellProvider).keepAwake(false);
}

final packageJobProvider = NotifierProvider<PackageJobController, PackageJob?>(
  PackageJobController.new,
);

/// Tells whether a video of the open project is being exported (by the user
/// or an AI).
final videoExportRunningProvider = Provider<bool Function()>(
  (ref) => () {
    if (ref.read(aiControlProvider.exists) &&
        ref.read(aiControlProvider).exports.any((e) => e.running)) {
      return true;
    }
    final open = ref.read(openEditorsProvider).current?.projectFolder;
    if (open == null) return false;
    final one = exportControllerProvider(open);
    final many = subclipBatchProvider(open);
    return ref.read(one.exists) &&
            ref.read(one).value?.phase == ExportPhase.running ||
        ref.read(many.exists) && ref.read(many).phase == BatchPhase.running;
  },
);

/// How many package dialogs are on screen: a task shows its own bar only
/// while there is none.
final packageDialogsProvider = Provider<ValueNotifier<int>>((ref) {
  final n = ValueNotifier(0);
  ref.onDispose(n.dispose);
  return n;
});

/// Folder name of the project an import made.
String importedFolder(PackageImportResult r) =>
    p.basename(r.projectDir.replaceAll(r'\', '/'));
