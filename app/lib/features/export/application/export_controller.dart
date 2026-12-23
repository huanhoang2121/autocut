// Export of one project to MP4 (F-023, engine-api.md 4.4 / 7.2): options,
// encoder availability from capabilities, size estimate, pre-export check
// (offline media), progress/ETA, cancel, encoder fallback notice, result.
// The background job queue (ADR-011) is not used yet: one `ac_export_start`.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/platform/system_shell.dart';
import '../../../core/settings/prefs_store.dart';
import '../../editor/application/editor_controller.dart';

enum ExportPhase { options, running, done, failed }

/// "Nhanh (phần cứng)" = engine `system`; "Chất lượng cao" = x264.
enum ExportEncoder {
  fast('system'),
  quality('x264');

  const ExportEncoder(this.wire);
  final String wire;
}

/// Encoder availability from `capabilities.encode.h264.encoders`.
class ExportCaps {
  const ExportCaps({
    required this.fast,
    required this.quality,
    this.maxShortSide,
  });

  factory ExportCaps.fromJson(JsonMap caps) {
    final enc =
        ((caps['encode'] as Map?)?['h264'] as Map?)?['encoders'] as Map? ??
        const {};
    bool ok(String k) => (enc[k] as Map?)?['available'] == true;
    final max = (enc['system'] as Map?)?['maxShortSide'];
    return ExportCaps(
      fast: ok('system'),
      quality: ok('x264'),
      maxShortSide: max is int ? max : null,
    );
  }

  final bool fast;
  final bool quality;

  /// Hardware limit (not reported by the engine yet).
  final int? maxShortSide;
}

const exportShortSides = [720, 1080, 1440, 2160];
const exportFpsOptions = [24, 25, 30, 50, 60];

class ExportUi {
  const ExportUi({
    required this.projectName,
    required this.fileStem,
    required this.folder,
    this.phase = ExportPhase.options,
    this.shortSide = 1080,
    this.fps = 30,
    this.quality = 'recommended',
    this.encoder = ExportEncoder.fast,
    this.encoderForced = false,
    this.caps,
    this.estimate,
    this.estimateError,
    this.offlineNames = const [],
    this.offlineAccepted = false,
    this.timelineEmpty = false,
    this.freeBytes,
    this.progress = 0,
    this.eta,
    this.fallback,
    this.fallbackAtPct,
    this.cancelConfirm = false,
    this.result,
    this.error,
    this.outputPath,
  });

  final String projectName;
  final String fileStem;
  final String folder;
  final ExportPhase phase;
  final int shortSide;
  final int fps;
  final String quality;
  final ExportEncoder encoder;

  /// Fast is unavailable on this device: quality was picked for this
  /// export only (export.html B).
  final bool encoderForced;
  final ExportCaps? caps;
  final JsonMap? estimate;
  final EngineException? estimateError;

  /// Media used on the timeline whose file is missing (F-001 6).
  final List<String> offlineNames;
  final bool offlineAccepted;
  final bool timelineEmpty;
  final int? freeBytes;

  // Running.
  final double progress;
  final Duration? eta;

  /// `AC_EVENT_EXPORT_ENCODER_FALLBACK` json (engine-api 7.2).
  final JsonMap? fallback;
  final int? fallbackAtPct;
  final bool cancelConfirm;

  // Done / failed.
  final JsonMap? result;
  final EngineException? error;
  final String? outputPath;

  int? get estimatedBytes => (estimate?['estimatedBytes'] as num?)?.toInt();

  /// Output size from the estimate (canvas aspect, even numbers).
  (int, int)? get frameSize {
    final w = estimate?['width'], h = estimate?['height'];
    return w is int && h is int ? (w, h) : null;
  }

  bool get diskLow {
    final need = estimatedBytes, free = freeBytes;
    return need != null && free != null && free < need * 1.5;
  }

  /// Result says the engine switched encoders (or the event arrived).
  bool get usedFallback =>
      fallback != null || ((result?['encoder'] as Map?)?['fallback'] == true);

  bool get canStart =>
      phase == ExportPhase.options &&
      !timelineEmpty &&
      caps != null &&
      (encoder == ExportEncoder.fast ? caps!.fast : caps!.quality) &&
      (offlineNames.isEmpty || offlineAccepted) &&
      exportFileNameValid(fileStem);

  ExportUi copyWith({
    String? fileStem,
    String? folder,
    ExportPhase? phase,
    int? shortSide,
    int? fps,
    String? quality,
    ExportEncoder? encoder,
    bool? encoderForced,
    ExportCaps? caps,
    JsonMap? estimate,
    EngineException? estimateError,
    bool clearEstimate = false,
    bool? offlineAccepted,
    int? freeBytes,
    double? progress,
    Duration? eta,
    bool clearEta = false,
    JsonMap? fallback,
    int? fallbackAtPct,
    bool clearFallback = false,
    bool? cancelConfirm,
    JsonMap? result,
    EngineException? error,
    String? outputPath,
  }) => ExportUi(
    projectName: projectName,
    fileStem: fileStem ?? this.fileStem,
    folder: folder ?? this.folder,
    phase: phase ?? this.phase,
    shortSide: shortSide ?? this.shortSide,
    fps: fps ?? this.fps,
    quality: quality ?? this.quality,
    encoder: encoder ?? this.encoder,
    encoderForced: encoderForced ?? this.encoderForced,
    caps: caps ?? this.caps,
    estimate: clearEstimate ? null : (estimate ?? this.estimate),
    estimateError: clearEstimate ? null : (estimateError ?? this.estimateError),
    offlineNames: offlineNames,
    offlineAccepted: offlineAccepted ?? this.offlineAccepted,
    timelineEmpty: timelineEmpty,
    freeBytes: freeBytes ?? this.freeBytes,
    progress: progress ?? this.progress,
    eta: clearEta ? null : (eta ?? this.eta),
    fallback: clearFallback ? null : (fallback ?? this.fallback),
    fallbackAtPct: clearFallback ? null : (fallbackAtPct ?? this.fallbackAtPct),
    cancelConfirm: cancelConfirm ?? this.cancelConfirm,
    result: result ?? this.result,
    error: error ?? this.error,
    outputPath: outputPath ?? this.outputPath,
  );
}

final _invalidChars = RegExp(r'[<>:"/\\|?*\x00-\x1F]');

/// Removes characters Windows/macOS reject and trailing dots/spaces.
String sanitizeExportStem(String s) => s
    .replaceAll(_invalidChars, ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim()
    .replaceAll(RegExp(r'[. ]+$'), '');

bool exportFileNameValid(String stem) =>
    stem.trim().isNotEmpty && sanitizeExportStem(stem) == stem.trim();

/// `<stem>.mp4`, or `<stem>_v2.mp4`, `_v3`… when taken: the engine
/// overwrites existing files (engine-api 7.2), the app never does (F-023 5).
String uniqueExportPath(
  String folder,
  String stem, {
  String extension = '.mp4',
}) {
  var path = p.join(folder, '$stem$extension');
  for (var v = 2; File(path).existsSync(); v++) {
    path = p.join(folder, '${stem}_v$v$extension');
  }
  return path;
}

String defaultExportStem(String projectName, DateTime now) {
  String two(int v) => v.toString().padLeft(2, '0');
  final stamp =
      '${two(now.day)}-${two(now.month)}-${now.year} '
      '${two(now.hour)}-${two(now.minute)}';
  final name = sanitizeExportStem(projectName);
  return name.isEmpty ? stamp : '$name · $stamp';
}

class ExportController extends AsyncNotifier<ExportUi> {
  ExportController(this.projectId);

  final String projectId;

  static const _prefEncoder = 'export.encoder';
  static const _prefFolder = 'export.folder';

  late EngineApi _engine;
  late ProjectHandle _handle;
  PrefsStore? _prefs;
  EngineTask<JsonMap>? _task;
  StreamSubscription<TaskProgress>? _progressSub;
  StreamSubscription<EngineEvent>? _eventSub;
  int _estimateSeq = 0;

  SystemShell get _shell => ref.read(systemShellProvider);

  @override
  Future<ExportUi> build() async {
    ref.onDispose(() {
      _progressSub?.cancel();
      _eventSub?.cancel();
      if (_task != null) _shell.keepAwake(false);
    });
    _engine = await ref.read(engineProvider.future);
    final editor = await ref.read(editorControllerProvider(projectId).future);
    _handle = editor.handle;
    try {
      _prefs = await ref.read(prefsStoreProvider.future);
    } on Object {
      _prefs = null;
    }
    final fpsValue = editor.timeline.fps.num / editor.timeline.fps.den;
    final fps =
        exportFpsOptions.contains(fpsValue.round()) &&
            (fpsValue - fpsValue.round()).abs() < 0.01
        ? fpsValue.round()
        : 30;
    final storedFolder = _prefs?.get<String>(_prefFolder);
    final folder = storedFolder != null && Directory(storedFolder).existsSync()
        ? storedFolder
        : _shell.defaultExportFolder();
    final ui = ExportUi(
      projectName: editor.name,
      fileStem: defaultExportStem(editor.name, DateTime.now()),
      folder: folder,
      fps: fps,
      encoder: _prefs?.get<String>(_prefEncoder) == 'quality'
          ? ExportEncoder.quality
          : ExportEncoder.fast,
      offlineNames: [
        for (final m in editor.media)
          if (m.offline && m.inUse) m.name,
      ],
      timelineEmpty: editor.timeline.durationFl <= 0,
      freeBytes: _shell.freeBytes(folder),
    );
    unawaited(_loadCaps());
    return ui;
  }

  ExportUi get _s => state.requireValue;

  void _set(ExportUi ui) {
    if (ref.mounted) state = AsyncData(ui);
  }

  Future<void> _loadCaps() async {
    ExportCaps caps;
    try {
      caps = ExportCaps.fromJson(await _engine.getCapabilities());
    } on EngineException {
      caps = const ExportCaps(fast: false, quality: false);
    }
    if (!ref.mounted) return;
    var s = _s.copyWith(caps: caps);
    // Fast unavailable → quality for this export only (export.html B).
    if (!caps.fast && caps.quality && s.encoder == ExportEncoder.fast) {
      s = s.copyWith(encoder: ExportEncoder.quality, encoderForced: true);
    } else if (!caps.quality && s.encoder == ExportEncoder.quality) {
      s = s.copyWith(encoder: ExportEncoder.fast);
    }
    _set(s);
    await _estimate();
  }

  ExportSettings _settings(ExportUi s) => ExportSettings(
    shortSide: s.shortSide,
    fps: FrameRate.fps(s.fps),
    encoder: s.encoder.wire,
    quality: s.quality,
  );

  Future<void> _estimate() async {
    final s = _s;
    if (s.timelineEmpty) return;
    final seq = ++_estimateSeq;
    try {
      final r = await _engine.estimateExport(_handle, _settings(s));
      if (seq != _estimateSeq || !ref.mounted) return;
      _set(_s.copyWith(estimate: r));
    } on EngineException catch (e) {
      if (seq != _estimateSeq || !ref.mounted) return;
      _set(_s.copyWith(clearEstimate: true, estimateError: e));
    }
  }

  void _update(ExportUi next) {
    if (_s.phase != ExportPhase.options) return;
    _set(next.copyWith(clearEstimate: true));
    unawaited(_estimate());
  }

  void setShortSide(int v) => _update(_s.copyWith(shortSide: v));
  void setFps(int v) => _update(_s.copyWith(fps: v));
  void setQuality(String v) => _update(_s.copyWith(quality: v));

  void setEncoder(ExportEncoder v) {
    final caps = _s.caps;
    if (caps != null && !(v == ExportEncoder.fast ? caps.fast : caps.quality)) {
      return;
    }
    // Remembered at app level (F-023 9); a forced pick is not.
    _prefs?.set(_prefEncoder, v.name);
    _update(_s.copyWith(encoder: v, encoderForced: false));
  }

  void setFileStem(String v) => _set(_s.copyWith(fileStem: v.trim()));

  void setFolder(String dir) {
    _prefs?.set(_prefFolder, dir);
    _set(_s.copyWith(folder: dir, freeBytes: _shell.freeBytes(dir)));
  }

  void acceptOffline(bool v) => _set(_s.copyWith(offlineAccepted: v));

  /// The file name the export will get (never overwrites).
  String plannedPath() => uniqueExportPath(_s.folder, _s.fileStem);

  Future<void> start() async {
    final s = _s;
    if (!s.canStart) return;
    final path = plannedPath();
    final task = _engine.startExport(_handle, _settings(s), path);
    _task = task;
    _shell.keepAwake(true);
    _set(
      s.copyWith(
        phase: ExportPhase.running,
        progress: 0,
        clearEta: true,
        clearFallback: true,
        cancelConfirm: false,
        outputPath: path,
      ),
    );
    _progressSub = task.progress.listen((pr) {
      if (!ref.mounted || _task != task) return;
      _set(
        _s.copyWith(
          progress: pr.progress,
          eta: pr.eta,
          clearEta: pr.eta == null,
        ),
      );
    });
    _eventSub = _engine.events
        .where(
          (e) =>
              e.type == EngineEventType.exportEncoderFallback &&
              e.taskId == task.id,
        )
        .listen((e) {
          if (!ref.mounted || _task != task) return;
          JsonMap info;
          try {
            info = (jsonDecode(e.json ?? '{}') as Map).cast<String, Object?>();
          } on FormatException {
            info = {};
          }
          _set(
            _s.copyWith(
              fallback: info,
              fallbackAtPct: (_s.progress * 100).round(),
              // Runtime fallback restarts the file: progress back to 0.
              progress: info['stage'] == 'runtime' ? 0 : null,
              clearEta: true,
            ),
          );
        });
    try {
      final r = await task.result;
      if (_task != task) return;
      _finish();
      _set(_s.copyWith(phase: ExportPhase.done, result: r, progress: 1));
    } on TaskCancelledException {
      if (_task != task) return;
      _finish();
      _set(_s.copyWith(phase: ExportPhase.options, cancelConfirm: false));
    } on EngineException catch (e) {
      if (_task != task) return;
      _finish();
      _set(_s.copyWith(phase: ExportPhase.failed, error: e));
    }
  }

  void _finish() {
    _task = null;
    _progressSub?.cancel();
    _eventSub?.cancel();
    _progressSub = null;
    _eventSub = null;
    _shell.keepAwake(false);
  }

  void askCancel(bool v) {
    if (_s.phase == ExportPhase.running) _set(_s.copyWith(cancelConfirm: v));
  }

  Future<void> cancel() async {
    final t = _task;
    if (t == null) return;
    try {
      await _engine.cancelTask(t.id);
    } on EngineException {
      // Already finished.
    }
  }

  /// Back to the options after a failure (Thử lại / Đổi thư mục).
  void backToOptions() {
    _set(_s.copyWith(phase: ExportPhase.options, cancelConfirm: false));
    unawaited(_estimate());
  }
}

final exportControllerProvider = AsyncNotifierProvider.autoDispose
    .family<ExportController, ExportUi, String>(ExportController.new);
