// Dart mirrors of the constants in engine/include/autocut_engine.h (ABI 0.6).
// Keep values in sync with the header; engine-api.md is the contract.

/// ABI version this app was written against.
const int kExpectedAbiMajor = 0;
const int kExpectedAbiMinor = 6;

/// `ac_result` codes.
enum AcError {
  ok(0),
  invalidArgument(1),
  invalidState(2),
  notFound(3),
  io(4),
  diskFull(5),
  noMemory(6),
  unsupportedFormat(7),
  corruptFile(8),
  drmProtected(9),
  mediaOffline(10),
  versionTooNew(11),
  projectLocked(12),
  cancelled(13),
  busy(14),
  decoder(15),
  encoder(16),
  gpu(17),
  unsupportedOnDevice(18),
  modelMissing(19),
  abiMismatch(20),
  notImplemented(21),
  fileTooLarge(22),
  internal(99);

  const AcError(this.code);
  final int code;

  static AcError fromCode(int code) => AcError.values.firstWhere(
    (e) => e.code == code,
    orElse: () => AcError.internal,
  );

  /// Name used in task failure JSON (`TASK_FAILED.error`, engine-api.md 7.1),
  /// e.g. `UNSUPPORTED_FORMAT`.
  String get wireName => switch (this) {
    ok => 'OK',
    invalidArgument => 'INVALID_ARGUMENT',
    invalidState => 'INVALID_STATE',
    notFound => 'NOT_FOUND',
    io => 'IO',
    diskFull => 'DISK_FULL',
    noMemory => 'NO_MEMORY',
    unsupportedFormat => 'UNSUPPORTED_FORMAT',
    corruptFile => 'CORRUPT_FILE',
    drmProtected => 'DRM_PROTECTED',
    mediaOffline => 'MEDIA_OFFLINE',
    versionTooNew => 'VERSION_TOO_NEW',
    projectLocked => 'PROJECT_LOCKED',
    cancelled => 'CANCELLED',
    busy => 'BUSY',
    decoder => 'DECODER',
    encoder => 'ENCODER',
    gpu => 'GPU',
    unsupportedOnDevice => 'UNSUPPORTED_ON_DEVICE',
    modelMissing => 'MODEL_MISSING',
    abiMismatch => 'ABI_MISMATCH',
    notImplemented => 'NOT_IMPLEMENTED',
    fileTooLarge => 'FILE_TOO_LARGE',
    internal => 'INTERNAL',
  };
}

/// `AC_EVENT_*` types.
enum EngineEventType {
  none(0),
  taskProgress(1),
  taskCompleted(2),
  taskFailed(3),
  taskCancelled(4),
  projectChanged(10),
  projectSaved(11),
  projectSaveFailed(12),
  mediaStatus(13),
  fontMissing(14),
  playbackState(20),
  previewError(21),
  waveformUpdated(30),
  thumbnailReady(31),
  stemReady(40),
  modelState(41),
  exportJobState(50),
  exportJobProgress(51),
  exportItemDone(52),
  exportEncoderFallback(53);

  const EngineEventType(this.code);
  final int code;

  static EngineEventType fromCode(int code) => EngineEventType.values
      .firstWhere((e) => e.code == code, orElse: () => EngineEventType.none);
}

/// `AC_APP_STATE_*` (lifecycle hint for pausing export jobs, ADR-011).
enum EngineAppState {
  foreground(0),
  background(1),
  backgroundGranted(2);

  const EngineAppState(this.code);
  final int code;
}

/// `AC_PRIORITY_*`.
enum TaskPriority {
  interactive(0),
  user(1),
  background(2);

  const TaskPriority(this.code);
  final int code;
}

/// Engine time unit: 1 s = 705 600 000 flicks. JSON fields end in `Fl`.
abstract final class Flicks {
  static const int perSecond = 705600000;

  static int fromSeconds(num seconds) => (seconds * perSecond).round();
  static int fromDuration(Duration d) =>
      (d.inMicroseconds * perSecond / Duration.microsecondsPerSecond).round();
  static double toSeconds(int flicks) => flicks / perSecond;
  static Duration toDuration(int flicks) => Duration(
    microseconds: (flicks * Duration.microsecondsPerSecond / perSecond).round(),
  );

  /// [fl] * [num] / [den] to the nearest flick, in whole numbers (clip speed,
  /// same rounding as the engine).
  static int scale(int fl, int num, int den) {
    if (num == den || den <= 0) return fl;
    final v = (fl.abs() * num + den ~/ 2) ~/ den;
    return fl < 0 ? -v : v;
  }
}

/// Error thrown by every [EngineApi] call that maps to a non-OK `ac_result`.
class EngineException implements Exception {
  const EngineException(this.error, [this.message, this.detail, this.data]);

  final AcError error;

  /// Machine-readable reason, e.g. `clip_too_short`: the part of
  /// `ac_last_error_message()` before the first ':' (or the `message` of a
  /// TASK_FAILED event). The UI maps it to localized text.
  final String? message;

  /// Full engine message for logs (not for end users).
  final String? detail;

  /// JSON of the TASK_FAILED event, e.g. the damaged entries of a package.
  final Map<String, Object?>? data;

  @override
  String toString() =>
      'EngineException(${error.wireName}'
      '${message == null ? '' : ': $message'}'
      '${detail == null || detail == message ? '' : ' ($detail)'})';
}

/// Thrown when a task ends with TASK_CANCELLED.
class TaskCancelledException extends EngineException {
  const TaskCancelledException(this.taskId)
    : super(AcError.cancelled, 'task_cancelled');

  final int taskId;
}
