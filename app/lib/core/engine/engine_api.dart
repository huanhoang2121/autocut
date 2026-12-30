// Dart-side contract for the video engine (docs/03-architecture/engine-api.md
// §11). The whole app talks to the engine only through [EngineApi]; the two
// implementations are FakeEngine (UI work/tests before the native engine
// exists) and FfiEngine (dart:ffi over autocut_engine.h).

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'engine_audio.dart';
import 'engine_package.dart';
import 'engine_talkshow.dart';
import 'engine_text.dart';
import 'engine_types.dart';

export 'engine_audio.dart';
export 'engine_package.dart';
export 'engine_talkshow.dart';
export 'engine_text.dart';
export 'engine_types.dart';

typedef JsonMap = Map<String, Object?>;

/// Copy of one `ac_event`, already detached from engine memory.
class EngineEvent {
  const EngineEvent({
    required this.type,
    this.error = AcError.ok,
    this.taskId = 0,
    this.progress = 0,
    this.etaMs = -1,
    this.valueI64 = 0,
    this.value2I64 = 0,
    this.objectId,
    this.json,
    this.buffer,
  });

  final EngineEventType type;
  final AcError error;
  final int taskId;
  final double progress;
  final int etaMs;
  final int valueI64;
  final int value2I64;
  final String? objectId;
  final String? json;
  final Uint8List? buffer;

  /// Decoded [json] (null when absent).
  JsonMap? get data =>
      json == null ? null : (jsonDecode(json!) as Map).cast<String, Object?>();

  @override
  String toString() =>
      'EngineEvent(${type.name}, task=$taskId, err=${error.name}, '
      'p=${progress.toStringAsFixed(2)}, obj=$objectId, json=$json)';
}

/// Progress update of a long-running task.
class TaskProgress {
  const TaskProgress({required this.progress, this.eta, this.detail});

  /// 0..1.
  final double progress;

  /// Remaining time, null when unknown (`eta_ms = -1`).
  final Duration? eta;

  /// Optional per-task detail JSON, e.g. `{"frame":1234,"frames":1800}`.
  final JsonMap? detail;
}

/// A started engine task (`ac_task_id`). [result] completes on
/// TASK_COMPLETED, errors with [EngineException] on TASK_FAILED and with
/// [TaskCancelledException] on TASK_CANCELLED.
class EngineTask<T> {
  EngineTask({required this.id, required this.progress, required this.result});

  final int id;
  final Stream<TaskProgress> progress;
  final Future<T> result;
}

/// Opaque handle of an open project (`ac_project*`). Never store native
/// pointers in Riverpod state; this handle is just an id.
class ProjectHandle {
  const ProjectHandle(this.id, this.dir);

  final int id;
  final String dir;

  @override
  bool operator ==(Object other) =>
      other is ProjectHandle && other.id == id && other.dir == dir;

  @override
  int get hashCode => Object.hash(id, dir);

  @override
  String toString() => 'ProjectHandle($id, $dir)';
}

/// Allowed project aspect ratios (F-003).
enum ProjectAspect {
  portrait('9:16', 1080, 1920),
  landscape('16:9', 1920, 1080),
  square('1:1', 1080, 1080),
  social('4:5', 1080, 1350);

  const ProjectAspect(this.wire, this.canvasWidth, this.canvasHeight);
  final String wire;
  final int canvasWidth;
  final int canvasHeight;

  double get ratio => canvasWidth / canvasHeight;

  static ProjectAspect? tryParse(String? s) {
    for (final a in values) {
      if (a.wire == s) return a;
    }
    return null;
  }
}

/// Rational frame rate.
class FrameRate {
  const FrameRate(this.num, this.den);
  const FrameRate.fps(int fps) : num = fps, den = 1;

  final int num;
  final int den;

  double get value => num / den;
  JsonMap toJson() => {'num': num, 'den': den};

  static FrameRate fromJson(Object? json) {
    final m = (json as Map).cast<String, Object?>();
    return FrameRate(m['num'] as int, m['den'] as int);
  }
}

/// Result of `ac_project_open`.
class OpenProjectResult {
  const OpenProjectResult(this.handle, this.warnings);

  final ProjectHandle handle;

  /// Recoveries/migrations performed (`out_warnings_json`).
  final List<Object?> warnings;
}

/// `ac_media_probe_start` result (engine-api.md 7.1). Raw JSON plus typed
/// accessors for the fields the UI needs.
class ProbeResult {
  const ProbeResult(this.json);

  final JsonMap json;

  String get locator => json['locator'] as String;
  String get fingerprint => json['fingerprint'] as String;
  int get durationFl => json['durationFl'] as int;
  JsonMap? get video => (json['video'] as Map?)?.cast<String, Object?>();
  JsonMap? get audio => (json['audio'] as Map?)?.cast<String, Object?>();
  JsonMap? get image => (json['image'] as Map?)?.cast<String, Object?>();
  bool get hasVideo => video != null;
  bool get hasAudio => audio != null;
  bool get isImage => image != null;
  List<String> get warnings =>
      ((json['warnings'] as List?) ?? const []).cast<String>();
}

/// Export settings (engine-api.md 7.2, DRAFT).
class ExportSettings {
  const ExportSettings({
    this.shortSide = 1080,
    this.fps = const FrameRate.fps(30),
    this.videoCodec = 'h264',
    this.encoder = 'system',
    this.encoderPreset = 'balanced',
    this.quality = 'recommended',
    this.allowFallback = true,
    this.rangeFl,
    this.document,
  });

  /// Part of the timeline to export (start, end); null = all of it.
  final (int, int)? rangeFl;

  /// Project JSON read earlier with `getJson('project')`: exported instead of
  /// the current state, so edits made meanwhile do not get in (F-074 10).
  final JsonMap? document;

  final int shortSide;
  final FrameRate fps;

  /// `h264` | `hevc`.
  final String videoCodec;

  /// `system` | `x264` | `x265`.
  final String encoder;

  /// `fast` | `balanced` | `best`.
  final String encoderPreset;

  /// `low` | `recommended` | `high`.
  final String quality;
  final bool allowFallback;

  JsonMap toJson() => {
    'shortSide': shortSide,
    'fps': fps.toJson(),
    'videoCodec': videoCodec,
    'encoder': encoder,
    'encoderPreset': encoderPreset,
    'quality': quality,
    'allowFallback': allowFallback,
    'audio': {'codec': 'aac', 'sampleRate': 48000, 'channels': 2},
    if (rangeFl case final (int, int) r) 'rangeFl': [r.$1, r.$2],
    'document': ?document,
  };
}

/// Engine-wide configuration (`ac_engine_create`).
class EngineConfig {
  const EngineConfig({
    required this.appDataDir,
    required this.cacheDir,
    this.logLevel = 'info',
    this.resourcesDir,
  });

  final String appDataDir;
  final String cacheDir;
  final String logLevel;

  /// Folder with `fonts/<family>/*.ttf` (ABI 0.6). Null = the `resources`
  /// folder next to the engine library, which is where the Windows plugin
  /// installs it. TODO(macOS/iOS): pass the path inside the app bundle.
  final String? resourcesDir;
}

/// One thumbnail request (`ac_thumbnail_request`).
class ThumbnailRequest {
  const ThumbnailRequest({
    required this.locator,
    required this.timesFl,
    this.maxWidth = 160,
    this.maxHeight = 90,
    this.accurate = false,
  });

  final String locator;
  final List<int> timesFl;
  final int maxWidth;
  final int maxHeight;
  final bool accurate;
}

/// `ac_waveform_info` (engine-api.md 8).
class WaveformInfo {
  const WaveformInfo({
    required this.sampleRate,
    required this.levelCount,
    required this.baseSamplesPerBucket,
    required this.bucketCountLevel0,
    required this.durationFl,
    required this.readyFraction,
  });

  final int sampleRate;
  final int levelCount;

  /// Samples per bucket at level 0 (64); level k = base * 4^k.
  final int baseSamplesPerBucket;
  final int bucketCountLevel0;
  final int durationFl;

  /// 0..1 of level 0 generated.
  final double readyFraction;

  int samplesPerBucket(int level) => baseSamplesPerBucket << (2 * level);

  /// `ceil(count0 / 4^level)`.
  int bucketCount(int level) {
    final div = 1 << (2 * level);
    return (bucketCountLevel0 + div - 1) ~/ div;
  }

  double secondsPerBucket(int level) => samplesPerBucket(level) / sampleRate;
}

/// The engine contract. All calls are asynchronous so that blocking engine
/// functions (open/close/save) can move off the UI isolate without changing
/// callers. Every non-OK result throws [EngineException].
/// `AC_PLAYBACK_*`.
enum PlaybackState {
  stopped,
  playing,
  paused,
  buffering;

  static PlaybackState fromCode(int c) => switch (c) {
    1 => playing,
    2 => paused,
    3 => buffering,
    _ => stopped,
  };

  /// Playing or about to (buffering).
  bool get isActive => this == playing || this == buffering;
}

abstract interface class EngineApi {
  /// `ac_get_abi_version()` split into major/minor.
  (int major, int minor) get abiVersion;

  /// `ac_get_version_string()`.
  String get versionString;

  /// All engine events (wakeup + poll), broadcast. Task events are also
  /// routed into the matching [EngineTask].
  Stream<EngineEvent> get events;

  /// `ac_engine_create`. Must complete before any other call.
  Future<void> initialize(EngineConfig config);

  /// `ac_engine_destroy`. Callers close previews/projects first.
  Future<void> dispose();

  Future<void> setAppState(EngineAppState state);

  /// `ac_engine_get_capabilities` (engine-api.md 4.4).
  Future<JsonMap> getCapabilities();

  // --- Tasks --------------------------------------------------------------

  Future<void> cancelTask(int taskId);
  Future<void> setTaskPriority(int taskId, TaskPriority priority);

  // --- Media --------------------------------------------------------------

  EngineTask<ProbeResult> probe(String locator);

  /// Thumbnails arrive as [EngineEventType.thumbnailReady] events on
  /// [events] (buffer = RGBA8, json = width/height/stride/time); the task
  /// result completes after the last one.
  EngineTask<void> thumbnails(ThumbnailRequest request);

  // --- Text and fonts (engine-api.md 6.7) -----------------------------------

  /// `ac_font_list_start`: fonts shipped with the app, plus the fonts
  /// installed on the machine with [system]. Every [system] call looks for
  /// fonts added or removed since the last one (known files are not reread).
  EngineTask<List<FontFamilyInfo>> listFonts({bool system = false});

  /// `ac_text_measure`: lays out a `text` object (see [TextLayoutInfo])
  /// without a project.
  Future<TextLayoutInfo> measureText(JsonMap text);

  // --- Speech recognition (engine-api.md 9, F-036) --------------------------

  /// `ac_asr_start`: words with times for the clips in [scope], offline. The
  /// project is not changed; pass the result to `captions.apply`. Throws
  /// MODEL_MISSING, BUSY or INVALID_STATE `no_audio` through the task.
  EngineTask<JsonMap> startAsr(ProjectHandle project, JsonMap scope);

  /// `ac_asr_info`: `{available, reason, version, cacheBytes}`; [clearCache]
  /// first deletes the stored transcripts of every project.
  Future<JsonMap> asrInfo({bool clearCache = false});

  /// `ac_profanity_match` (F-052): checks [list] (null = the default word
  /// list) and matches [words] against it: `{wordlist, matches, heavy}`.
  /// Throws INVALID_ARGUMENT `bad_entry` / `duplicate_entry`.
  Future<JsonMap> matchProfanity({List<JsonMap>? words, JsonMap? list});

  /// `ac_audio_find_word_bounds_start` (F-054): the syllable said at
  /// [timelineFl] in a clip, or a region grown by one syllable with [params]
  /// `{extend: left|right, srcStartFl, srcEndFl}`. Result `{clipId,
  /// srcStartFl, srcEndFl, estimated, noSpeech}`.
  EngineTask<JsonMap> findWordBounds(
    ProjectHandle project,
    String clipId,
    int timelineFl, {
    JsonMap? params,
  });

  // --- Listening to a file (m2-music-voice.md 3) ---------------------------

  /// `ac_audition_play`: plays [locator] outside any project; replaces the
  /// file being played. The caller pauses the project preview first.
  Future<void> playAudition(String locator, {int startFl = 0});
  Future<void> stopAudition();
  AuditionState auditionState();

  // --- Sound of a file as a song (m2-music-regions.md 3) -------------------

  /// This engine has [extractAudio] (ABI 0.11).
  bool get canExtractAudio;

  /// `ac_audio_extract_start`: 1 s to 60 min of the sound of a file, as it is
  /// in the source. Reasons: `bad_range`, `no_audio`; DISK_FULL. Leaves no
  /// file behind when it fails or is cancelled.
  EngineTask<ExtractedAudio> extractAudio(AudioExtractRequest request);

  // --- Picture and sound of two files in one (F-062) -----------------------

  /// This engine has [remux] (ABI 0.16).
  bool get canRemux;

  /// `ac_media_remux_start`: one MP4 of one or two files without encoding
  /// again. Reasons: `target_exists`, `media_not_found`, `bad_media`;
  /// DISK_FULL. Leaves no file behind when it fails or is cancelled.
  EngineTask<RemuxResult> remux(List<String> inputs, String outPath);

  // --- Automatic music volume (m3-music-auto-volume.md, F-071) -------------

  /// This engine has volume points and [analyzeMusicScenes] (ABI 0.14).
  bool get canAutoVolume;

  /// `ac_music_scene_analyze_start` with [mode] `voice` or `scenes`: what
  /// happens when, `{signature, speechSource, scenes, cutsFl}`. The project is
  /// not changed. Reason: `model_missing`.
  EngineTask<JsonMap> analyzeMusicScenes(ProjectHandle project, String mode);

  /// `ac_clip_sample_volume_keyframes`: the volume points of a clip at [count]
  /// evenly spaced timeline times from [t0] to [t1]. Fast enough for painting.
  Float32List sampleVolume(
    ProjectHandle project,
    String clipId,
    int t0,
    int t1,
    int count,
  );

  // --- Automatic talkshow (m3-talkshow-auto.md, F-063) ---------------------

  /// This engine finds the questions of a live (ABI 0.15).
  bool get canTalkshow;

  /// `ac_talkshow_analyze_start`: recognises and measures a source once; later
  /// calls reuse it. Progress detail: `{"stage": transcribing | measuring |
  /// saving}`. Reasons: `too_long`, `no_audio`, `model_missing`,
  /// `media_not_found`; DISK_FULL; BUSY while other speech is recognised.
  EngineTask<TalkshowAnalysis> analyzeTalkshow({
    required String locator,
    required String fingerprint,
    required int durationFl,
    List<TalkshowName> names = const [],
  });

  /// `ac_talkshow_default_rules`.
  Future<TalkshowRules> talkshowDefaultRules();

  /// `ac_talkshow_propose`, off the UI isolate. Reason: `not_analyzed`.
  Future<TalkshowResult> proposeTalkshow(
    String fingerprint, {
    TalkshowRules? rules,
    List<TalkshowName> names = const [],
  });

  /// `ac_talkshow_window`: at most [talkshowWindowMaxFl] long.
  Future<TalkshowWindow> talkshowWindow(String fingerprint, SourceSpan span);

  /// `ac_talkshow_overview`: [count] values over the whole live.
  Future<TalkshowOverview> talkshowOverview(String fingerprint, int count);

  /// [execute] of `talkshow.build`, off the UI isolate: it may take seconds.
  Future<JsonMap> buildTalkshow(ProjectHandle project, JsonMap command);

  // --- Microphone (m2-music-voice.md 4) --------------------------------------

  /// `ac_audio_inputs`; does not open the microphone.
  Future<AudioInputs> audioInputs();

  /// `ac_recorder_open`: opens the microphone and measures its level until
  /// [closeRecorder]. '' = the default device. Reasons: `mic_denied`,
  /// `mic_busy`, `no_mic`.
  Future<int> openRecorder(ProjectHandle project, {String deviceId = ''});

  /// `ac_recorder_close`: the microphone is off when this completes.
  Future<void> closeRecorder(int recorder);

  /// `ac_recorder_start`: the engine runs [preview] from [atFl] itself.
  Future<void> startRecorder(
    int recorder, {
    int? preview,
    required int atFl,
    required int maxFl,
    bool playProject = false,
  });

  /// `ac_recorder_stop`; also fetches the result after the engine stopped by
  /// itself. Reason `too_short` below half a second.
  Future<Recording> stopRecorder(int recorder);

  /// `ac_recorder_get` (non-blocking).
  RecorderStatus recorderStatus(int recorder);

  /// Recordings that are not on the timeline (`recordings` query).
  Future<List<Recording>> listRecordings(ProjectHandle project);

  /// `ac_recording_discard`.
  Future<void> discardRecording(ProjectHandle project, String recordingId);

  // --- Waveform (engine-api.md 8) -------------------------------------------

  /// `ac_waveform_open` (short blocking: opens the media header). Returns a
  /// handle id; generation continues in the background and is reported by
  /// [EngineEventType.waveformUpdated] (json: fingerprint, locator, tiles,
  /// readyFraction).
  Future<int> openWaveform(String locator);
  WaveformInfo waveformInfo(int waveform);

  /// Generate source range [startFl, endFl) first; `end <= start` clears.
  void prioritizeWaveform(int waveform, int startFl, int endFl);

  /// Non-blocking read of `count` buckets of [level] from [first] into
  /// [peaks] (0..65535) and [ready] (1 = generated). Throws
  /// INVALID_ARGUMENT when `first + count` exceeds the level.
  void readWaveform(
    int waveform,
    int level,
    int first,
    int count,
    Uint16List peaks,
    Uint8List ready,
  );
  void closeWaveform(int waveform);

  // --- Preview (engine-api.md 5) -------------------------------------------

  /// `ac_preview_create` for [project]. Returns a preview id. The platform
  /// texture plugin is attached with [previewAddress]. Throws
  /// NOT_IMPLEMENTED where the engine has no preview (fake engine, engine
  /// without FFmpeg, non-Windows for now).
  Future<int> createPreview(
    ProjectHandle project, {
    int maxWidth = 0,
    int maxHeight = 0,
    bool enableAudio = true,
  });

  /// Native `ac_preview*` address for the texture plugin.
  int previewAddress(int preview);

  /// `ac_preview_seek` (returns immediately; the frame is rendered on the
  /// engine's render thread).
  void seekPreview(int preview, int timeFl, {bool scrub = false});

  /// `ac_preview_step`: rounds down to the frame grid, then ±[frames].
  void stepPreview(int preview, int frames);

  /// `ac_preview_play`: PAUSED → BUFFERING → PLAYING (reported by
  /// [EngineEventType.playbackState]); at the end it restarts from 0.
  void playPreview(int preview);
  void pausePreview(int preview);

  /// Plays [startFl]..[endFl] once, then shows the frame [returnToFl] again.
  /// Playing, pausing or seeking ends it without going back. False = this
  /// engine cannot do it.
  bool playPreviewRange(
    int preview,
    int startFl,
    int endFl, {
    required int returnToFl,
    bool mute = false,
  });

  /// `ac_preview_set_rate`, 0.25–4 (INVALID_ARGUMENT outside).
  void setPreviewRate(int preview, double rate);

  /// `ac_preview_get_state`.
  PlaybackState previewState(int preview);

  /// `ac_preview_get_position` (lock-free).
  int previewPosition(int preview);

  /// `AC_OUTPUT_CPU_RGBA` output of [width]×[height] (tests / CPU readback
  /// without the plugin).
  void setPreviewOutputCpu(int preview, int width, int height);

  /// `ac_preview_read_pixels`: latest frame as RGBA8, `width*4` per row.
  /// Throws NOT_FOUND while no frame has been rendered.
  Future<Uint8List> readPreviewPixels(int preview, int width, int height);

  /// `ac_preview_get_stats` as a map (framesPresented, framesDropped,
  /// renderMsP95, decodeMsP95, hwDecodeActive, fpsActual, avOffsetMs).
  JsonMap previewStats(int preview);

  /// `ac_preview_destroy` (BLOCKING, run off the UI isolate). The texture
  /// plugin must have released its output first (5.2 step 6).
  Future<void> destroyPreview(int preview);

  // --- Project lifecycle ---------------------------------------------------

  Future<ProjectHandle> createProject(
    String dir, {
    required String name,
    ProjectAspect aspect = ProjectAspect.portrait,
    FrameRate fps = const FrameRate.fps(30),

    /// `init_json.creatorId` (F-051 4c, engine-api.md 6.3 BE-4).
    String? creatorId,
  });
  Future<OpenProjectResult> openProject(String dir);
  Future<void> closeProject(ProjectHandle project);
  Future<void> saveProjectNow(ProjectHandle project);
  Future<void> setAutosaveDelay(ProjectHandle project, Duration delay);
  Future<JsonMap> readProjectSummary(String dir);
  Future<void> duplicateProject(String srcDir, String newDir, String newName);

  /// `ac_project_delete` (engine-api.md §9/§13, DRAFT): deletes a CLOSED
  /// project folder; never the user's original media.
  Future<void> deleteProject(String dir, {bool deleteOwnedMedia = false});

  /// `ac_project_query_owned_media`: what [deleteProject] with
  /// `deleteOwnedMedia` would delete besides the project.
  Future<OwnedMedia> queryOwnedMedia(String dir);

  // --- Project packages (m3-project-package.md, F-073) ----------------------

  /// This engine makes and reads packages (ABI 0.12).
  bool get canPackage;

  /// `ac_package_export_estimate_start`: size of the package of [projectDir]
  /// and whether it can be written to the folder [destination].
  EngineTask<PackageEstimate> estimatePackage(
    String projectDir, {
    String? destination,
  });

  /// `ac_package_export_start`: packs the last saved state of [projectDir].
  /// Reasons: MEDIA_OFFLINE, DISK_FULL, FILE_TOO_LARGE, IO `source_changed`,
  /// CORRUPT_FILE `verify_mismatch` (data: `path`, `entries`).
  EngineTask<PackageExportResult> exportPackage(
    String projectDir,
    PackageExportRequest request,
  );

  /// `ac_package_inspect_start`: reads the table of contents only. Reasons:
  /// UNSUPPORTED_FORMAT, VERSION_TOO_NEW (data: `writer`), CORRUPT_FILE.
  EngineTask<PackageInspection> inspectPackage(
    String locator, {
    required String projectsDir,
  });

  /// `ac_package_import_start`: makes a NEW project in [projectsDir], called
  /// [name] (null = as in the package). With damaged media the result is a
  /// question for [finishPackageImport]. Leaves nothing behind when it fails
  /// or is cancelled.
  EngineTask<PackageImportResult> importPackage(
    String locator, {
    required String projectsDir,
    String? name,
  });

  /// `ac_package_import_finish`: imports the rest, or drops everything.
  Future<PackageImportResult> finishPackageImport(
    String stagingId, {
    required bool accept,
  });

  // --- Project editing -----------------------------------------------------

  /// `ac_project_execute`. [command] = `{"cmd": "clip.split", ...}`; returns
  /// `out_result_json`, e.g. `{"ok":true,"created":[],"revision":57}`.
  Future<JsonMap> execute(ProjectHandle project, JsonMap command);
  Future<void> beginTransaction(
    ProjectHandle project,
    String label, {
    bool coalesce = false,
  });
  Future<void> commitTransaction(ProjectHandle project);
  Future<void> rollbackTransaction(ProjectHandle project);
  Future<void> undo(ProjectHandle project);
  Future<void> redo(ProjectHandle project);

  /// `{"canUndo":..,"canRedo":..,"undoLabel":..,"redoLabel":..,"depth":..}`.
  Future<JsonMap> getHistory(ProjectHandle project);
  Future<int> getRevision(ProjectHandle project);

  /// [query]: `project`, `summary`, `media`, `object:<id>`, `track:<id>`.
  Future<JsonMap> getJson(ProjectHandle project, String query);

  // --- Export --------------------------------------------------------------

  Future<JsonMap> estimateExport(
    ProjectHandle project,
    ExportSettings settings,
  );
  EngineTask<JsonMap> startExport(
    ProjectHandle project,
    ExportSettings settings,
    String outputPath,
  );
}

/// Routes task events from an engine event stream into [EngineTask]s. Shared
/// by Fake and FFI implementations.
class TaskTracker {
  TaskTracker(Stream<EngineEvent> events) {
    _sub = events.listen(_onEvent);
  }

  late final StreamSubscription<EngineEvent> _sub;
  final Map<int, _PendingTask> _pending = {};

  /// Registers [taskId]; must be called synchronously after the task was
  /// started (before any event of it can be delivered).
  EngineTask<T> track<T>(int taskId, T Function(JsonMap? result) parse) {
    final progress = StreamController<TaskProgress>.broadcast();
    final completer = Completer<T>();
    _pending[taskId] = _PendingTask(
      progress: progress,
      complete: (json) => completer.complete(parse(json)),
      fail: (e) => completer.completeError(e),
    );
    return EngineTask<T>(
      id: taskId,
      progress: progress.stream,
      result: completer.future,
    );
  }

  bool isPending(int taskId) => _pending.containsKey(taskId);

  void _onEvent(EngineEvent e) {
    if (e.taskId == 0) return;
    final p = _pending[e.taskId];
    if (p == null) return;
    switch (e.type) {
      case EngineEventType.taskProgress:
        p.progress.add(
          TaskProgress(
            progress: e.progress,
            eta: e.etaMs < 0 ? null : Duration(milliseconds: e.etaMs),
            detail: e.data,
          ),
        );
      case EngineEventType.taskCompleted:
        _finish(e.taskId);
        try {
          p.complete(e.data);
        } catch (err) {
          p.fail(EngineException(AcError.internal, 'bad_result_json: $err'));
        }
      case EngineEventType.taskFailed:
        _finish(e.taskId);
        final data = e.data;
        p.fail(
          EngineException(e.error, data?['message'] as String?, null, data),
        );
      case EngineEventType.taskCancelled:
        _finish(e.taskId);
        p.fail(TaskCancelledException(e.taskId));
      default:
        break;
    }
  }

  void _finish(int taskId) {
    _pending.remove(taskId)?.progress.close();
  }

  Future<void> dispose() async {
    await _sub.cancel();
    for (final p in _pending.values) {
      p.fail(const EngineException(AcError.invalidState, 'engine_disposed'));
      await p.progress.close();
    }
    _pending.clear();
  }
}

class _PendingTask {
  _PendingTask({
    required this.progress,
    required this.complete,
    required this.fail,
  });

  final StreamController<TaskProgress> progress;
  final void Function(JsonMap? json) complete;
  final void Function(Object error) fail;
}
