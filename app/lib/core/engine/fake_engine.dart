// In-memory engine used for UI work and tests until the native engine exists
// (M1 plan FE-2). Simulates events, task progress, project JSON (overview
// §5.2), the M1 command subset, undo/redo and export. Not a reference
// implementation of business rules: the native engine is the source of truth.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'engine_api.dart';
import 'fake_audio.dart';
import 'fake_auto_volume.dart';
import 'fake_captions.dart';
import 'fake_clip_props.dart';
import 'fake_layout.dart';
import 'fake_motion.dart';
import 'fake_overlay.dart';
import 'fake_packages.dart';
import 'fake_partial.dart';
import 'media_ranges.dart';
import 'fake_regions.dart' hide FakeMap;
import 'fake_subclips.dart';
import 'fake_talkshow.dart';
import 'fake_text.dart';

/// Timing knobs; tests use small values.
class FakeEngineOptions {
  const FakeEngineOptions({
    this.probeDelay = const Duration(milliseconds: 300),
    this.exportDuration = const Duration(seconds: 3),
    this.progressInterval = const Duration(milliseconds: 100),
    this.autosaveDelay = const Duration(milliseconds: 1500),
    this.thumbnailInterval = const Duration(milliseconds: 20),
    this.simulateEncoderFallback = false,
    this.persistToDisk = false,
    this.systemFonts,
    this.asrDuration = const Duration(seconds: 2),
    this.asrMissing,
  });

  final Duration probeDelay;
  final Duration exportDuration;
  final Duration progressInterval;
  final Duration autosaveDelay;
  final Duration thumbnailInterval;

  /// Emit AC_EVENT_EXPORT_ENCODER_FALLBACK at ~30% of every export and
  /// report `encoder.fallback:true` in the result (F-023).
  final bool simulateEncoderFallback;

  final Duration asrDuration;

  /// Reason reported when the speech model is missing; null = installed.
  final String? asrMissing;

  /// Write `project.acproj` (+ `.prev`) and `summary.json` into the project
  /// directory like the real engine (overview §5.1), and read them back on
  /// open/summary. Uses synchronous IO (small JSON files; keeps widget tests
  /// deterministic). When false, projects live in memory only.
  final bool persistToDisk;

  /// Fonts "installed on the machine"; default [fakeSystemFonts].
  final List<FontFamilyInfo>? systemFonts;
}

class FakeEngine implements EngineApi {
  FakeEngine({this.options = const FakeEngineOptions()}) {
    _tracker = TaskTracker(_events.stream);
  }

  final FakeEngineOptions options;
  final StreamController<EngineEvent> _events =
      StreamController<EngineEvent>.broadcast();
  late final TaskTracker _tracker;

  bool _initialized = false;
  bool _disposed = false;
  int _nextTaskId = 1;
  int _nextHandle = 1;
  int _nextObjectId = 1;
  int? _runningExport;
  EngineAppState appState = EngineAppState.foreground;

  /// Stored projects by directory (survive close, like files on disk).
  final Map<String, JsonMap> _stored = {};

  /// Open projects by handle id.
  final Map<int, _OpenProject> _open = {};

  /// Running timers per task id (cancel support).
  final Map<int, Timer> _taskTimers = {};

  /// Media registered by tests: locator -> probe JSON, or an [AcError].
  final Map<String, Object> _mediaOverrides = {};

  // ---------------------------------------------------------------- test API

  final FakeMic mic = FakeMic();
  final FakePackages packages = FakePackages();
  final FakeAutoVolume autoVolume = FakeAutoVolume();
  final FakeTalkshow talkshow = FakeTalkshow();

  /// Error of every [saveProjectNow], e.g. a full disk.
  AcError? saveError;

  /// Locator being listened to, null = none.
  String? audition;

  /// Where it is; stands still unless a test moves it.
  int auditionFl = 0;

  /// False plays an engine from before ABI 0.11.
  @override
  bool canExtractAudio = true;

  /// Error of the next [extractAudio], e.g. a full disk.
  AcError? extractError;
  AudioExtractRequest? lastExtract;

  /// Makes [probe] of [locator] return [probeJson] (merged over defaults).
  void registerMedia(String locator, JsonMap probeJson) =>
      _mediaOverrides[locator] = probeJson;

  /// Makes [probe] of [locator] fail with [error].
  void registerMediaError(String locator, AcError error) =>
      _mediaOverrides[locator] = error;

  /// Synchronous probe JSON (debug/sample helpers; no task, no delay).
  JsonMap probeSync(String locator) {
    final base = _fakeProbe(locator);
    final override = _mediaOverrides[locator];
    if (override is Map) base.addAll(override.cast<String, Object?>());
    return base;
  }

  /// Directories of all stored projects (helper for the project list UI
  /// until FE-4 scans the real projects folder).
  List<String> get storedProjectDirs => _stored.keys.toList(growable: false);

  // ---------------------------------------------------------------- basics

  @override
  (int, int) get abiVersion => (kExpectedAbiMajor, kExpectedAbiMinor);

  @override
  String get versionString => '0.6.0-fake';

  @override
  Stream<EngineEvent> get events => _events.stream;

  @override
  Future<void> initialize(EngineConfig config) async {
    if (_disposed) throw const EngineException(AcError.invalidState);
    _initialized = true;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    for (final t in _taskTimers.values) {
      t.cancel();
    }
    _taskTimers.clear();
    mic.recorder?.close();
    mic.recorder = null;
    for (final p in _open.values) {
      p.autosave?.cancel();
    }
    _open.clear();
    _disposed = true;
    await _tracker.dispose();
    await _events.close();
  }

  void _check() {
    if (_disposed) {
      throw const EngineException(AcError.invalidState, 'engine_disposed');
    }
    if (!_initialized) {
      throw const EngineException(AcError.invalidState, 'not_initialized');
    }
  }

  void _emit(EngineEvent e) {
    if (!_events.isClosed) _events.add(e);
  }

  @override
  Future<void> setAppState(EngineAppState state) async {
    _check();
    appState = state;
  }

  @override
  Future<JsonMap> getCapabilities() async {
    _check();
    return {
      'platform': 'fake',
      'gpu': {'backend': 'none', 'adapter': 'FakeEngine'},
      'decode': {'h264': 'hw', 'hevc': 'hw', 'vp9': 'sw', 'av1': 'sw'},
      'build': {'ffmpegFlavor': 'gpl'},
      'encode': {
        'h264': {
          'encoders': {
            'system': {
              'available': true,
              'hw': true,
              'name': 'fake_h264',
              'maxShortSide': 2160,
            },
            'x264': {'available': true, 'hw': false, 'speedHint': 'slow'},
          },
        },
        'hevc': {
          'encoders': {
            'system': {'available': true, 'hw': true, 'name': 'fake_hevc'},
            'x265': {'available': true, 'hw': false, 'speedHint': 'very_slow'},
          },
        },
      },
      'ai': {'asr': 'unsupported', 'separation': 'unsupported'},
      'export': {
        'background': {'mode': 'continue', 'segmentSeconds': 10},
      },
    };
  }

  // ---------------------------------------------------------------- tasks

  int _newTask() => _nextTaskId++;

  /// Cleans up after a cancelled task; true = it ended in another way.
  final Map<int, bool Function()> _onCancel = {};

  @override
  Future<void> cancelTask(int taskId) async {
    _check();
    final timer = _taskTimers.remove(taskId);
    if (timer == null) {
      throw const EngineException(AcError.notFound, 'unknown_task');
    }
    timer.cancel();
    if (_onCancel.remove(taskId) case final f?) {
      if (f()) return;
    }
    if (_runningExport == taskId) _runningExport = null;
    if (_runningAsr == taskId) _runningAsr = null;
    scheduleMicrotask(
      () => _emit(
        EngineEvent(type: EngineEventType.taskCancelled, taskId: taskId),
      ),
    );
  }

  @override
  Future<void> setTaskPriority(int taskId, TaskPriority priority) async {
    _check();
    if (!_tracker.isPending(taskId)) {
      throw const EngineException(AcError.notFound, 'unknown_task');
    }
  }

  void _completeTask(int id, Object? result) {
    _taskTimers.remove(id);
    _onCancel.remove(id);
    _emit(
      EngineEvent(
        type: EngineEventType.taskCompleted,
        taskId: id,
        progress: 1,
        json: jsonEncode(result),
      ),
    );
  }

  void _failTask(int id, AcError error, String message, [JsonMap? extra]) {
    _taskTimers.remove(id);
    _onCancel.remove(id);
    _emit(
      EngineEvent(
        type: EngineEventType.taskFailed,
        taskId: id,
        error: error,
        json: jsonEncode({'message': message, ...?extra}),
      ),
    );
  }

  // ---------------------------------------------------------------- media

  static const _videoExt = {'mp4', 'mov', 'm4v', 'mkv', 'flv', 'ts', 'webm'};
  static const _audioExt = {'mp3', 'wav', 'm4a', 'aac', 'flac', 'ogg'};
  static const _imageExt = {'jpg', 'jpeg', 'png', 'heic', 'webp'};

  /// Deterministic fake probe derived from the locator.
  JsonMap _fakeProbe(String locator) {
    final lower = locator.toLowerCase();
    final dot = lower.lastIndexOf('.');
    final ext = dot < 0 ? '' : lower.substring(dot + 1);
    // Stable pseudo-random duration 10 s .. 10 min.
    final h = _fnv1a(locator);
    final seconds = 10 + h % 590;
    final fingerprint = 'fake:${h.toRadixString(16).padLeft(8, '0')}';
    if (_imageExt.contains(ext)) {
      return {
        'locator': locator,
        'fingerprint': fingerprint,
        'container': ext,
        'durationFl': 0,
        'video': null,
        'audio': null,
        'image': {'width': 1080, 'height': 1920, 'rotation': 0},
        'warnings': <String>[],
      };
    }
    final container = switch (ext) {
      'mkv' || 'webm' => 'matroska',
      'flv' => 'flv',
      'ts' => 'mpegts',
      'mp3' => 'mp3',
      'wav' => 'wav',
      _ => 'mov,mp4',
    };
    final audio = {
      'codec': 'aac',
      'channels': 2,
      'sampleRate': 48000,
      'streamCount': 1,
    };
    return {
      'locator': locator,
      'fingerprint': fingerprint,
      'container': container,
      'durationFl': Flicks.fromSeconds(seconds),
      'video': _audioExt.contains(ext)
          ? null
          : {
              'codec': 'h264',
              'width': 1920,
              'height': 1080,
              'rotation': 0,
              'fps': {'num': 30, 'den': 1},
              'vfr': false,
              'hdr': false,
              'hwDecodable': true,
            },
      'audio': audio,
      'image': null,
      'warnings': <String>[],
    };
  }

  @override
  EngineTask<ProbeResult> probe(String locator) {
    _check();
    final id = _newTask();
    final task = _tracker.track<ProbeResult>(id, (j) => ProbeResult(j!));
    _taskTimers[id] = Timer(options.probeDelay, () {
      final override = _mediaOverrides[locator];
      if (override is AcError) {
        _failTask(id, override, override.wireName);
        return;
      }
      final lower = locator.toLowerCase();
      final dot = lower.lastIndexOf('.');
      final ext = dot < 0 ? '' : lower.substring(dot + 1);
      final known =
          _videoExt.contains(ext) ||
          _audioExt.contains(ext) ||
          _imageExt.contains(ext);
      if (override == null && !known) {
        _failTask(id, AcError.unsupportedFormat, 'UNSUPPORTED_FORMAT');
        return;
      }
      final base = _fakeProbe(locator);
      if (override is Map) base.addAll(override.cast<String, Object?>());
      _completeTask(id, base);
    });
    return task;
  }

  @override
  bool canRemux = true;

  /// What the next [remux] ends with: an error, or other numbers.
  AcError? remuxError;
  RemuxResult Function(RemuxResult)? remuxChange;

  /// Joins the bytes of the files; each byte counts as one second.
  @override
  EngineTask<RemuxResult> remux(List<String> inputs, String outPath) {
    _check();
    final id = _newTask();
    final task = _tracker.track<RemuxResult>(id, (j) {
      final r = RemuxResult.fromJson(j!);
      return remuxChange?.call(r) ?? r;
    });
    _taskTimers[id] = Timer(options.probeDelay, () {
      if (remuxError case final e?) {
        remuxError = null;
        return _failTask(id, e, e.wireName);
      }
      if (File(outPath).existsSync()) {
        return _failTask(id, AcError.invalidArgument, 'target_exists');
      }
      final bytes = [for (final i in inputs) File(i).lengthSync()];
      File(outPath).writeAsBytesSync([
        for (final i in inputs) ...File(i).readAsBytesSync(),
      ]);
      final sound = inputs.last.endsWith('.m4a');
      final video = inputs.first.endsWith('.mp4');
      final v = video ? bytes.first * Flicks.perSecond : 0;
      final a = sound ? bytes.last * Flicks.perSecond : v;
      _completeTask(id, {
        'path': outPath,
        'bytes': File(outPath).lengthSync(),
        'durationFl': max(v, a),
        'videoFl': v,
        'audioFl': a,
      });
    });
    return task;
  }

  static const _extractSteps = 10;

  /// Writes a small file in place of the sound.
  @override
  EngineTask<ExtractedAudio> extractAudio(AudioExtractRequest request) {
    _check();
    lastExtract = request;
    final id = _newTask();
    final task = _tracker.track<ExtractedAudio>(
      id,
      (j) => ExtractedAudio.fromJson(j!),
    );
    final source = probeSync(request.locator);
    final end = min(request.endFl, source['durationFl']! as int);
    final length = end - request.startFl;
    final problem = !canExtractAudio
        ? (AcError.notImplemented, 'not_implemented')
        : _mediaOverrides[request.locator] is AcError
        ? (_mediaOverrides[request.locator]! as AcError, 'media')
        : source['audio'] == null
        ? (AcError.invalidArgument, 'no_audio')
        : request.startFl < 0 ||
              length < Flicks.perSecond ||
              length > Flicks.perSecond * 3600
        ? (AcError.invalidArgument, 'bad_range')
        : null;
    var step = 0;
    void next() {
      if (problem != null) return _failTask(id, problem.$1, problem.$2);
      if (extractError case final e? when step == _extractSteps ~/ 2) {
        extractError = null;
        return _failTask(id, e, e.wireName);
      }
      if (step == _extractSteps) {
        final path = '${request.outPath}.wav';
        final print = _fnv1a(
          '${request.locator}@${request.startFl}-$end'
          '/${request.fadeInFl}/${request.fadeOutFl}',
        );
        try {
          File(path).writeAsStringSync('fake sound $print');
        } on FileSystemException {
          return _failTask(id, AcError.io, 'IO');
        }
        final probe = <String, Object?>{
          'durationFl': length,
          'fingerprint': 'fake:extract:${print.toRadixString(16)}',
          'video': null,
        };
        registerMedia(path, probe);
        return _completeTask(id, {
          ...probe,
          'path': path,
          'sampleRate': 48000,
          'channels': 2,
          'bytes': File(path).lengthSync(),
        });
      }
      _emit(
        EngineEvent(
          type: EngineEventType.taskProgress,
          taskId: id,
          progress: step / _extractSteps,
        ),
      );
      step++;
      _taskTimers[id] = Timer(options.probeDelay, next);
    }

    _taskTimers[id] = Timer(options.probeDelay, next);
    return task;
  }

  @override
  EngineTask<void> thumbnails(ThumbnailRequest request) {
    _check();
    final id = _newTask();
    final task = _tracker.track<void>(id, (_) {});
    final w = request.maxWidth;
    final h = request.maxHeight;
    var index = 0;
    void next() {
      if (index >= request.timesFl.length) {
        _completeTask(id, {'count': request.timesFl.length});
        return;
      }
      final t = request.timesFl[index];
      final shade = (_fnv1a('${request.locator}@$t') & 0x7F) + 0x40;
      final pixels = Uint8List(w * h * 4);
      for (var i = 0; i < pixels.length; i += 4) {
        pixels[i] = shade;
        pixels[i + 1] = shade ~/ 2;
        pixels[i + 2] = 0xC0 - shade ~/ 2;
        pixels[i + 3] = 0xFF;
      }
      _emit(
        EngineEvent(
          type: EngineEventType.thumbnailReady,
          taskId: id,
          valueI64: index,
          json: jsonEncode({
            'width': w,
            'height': h,
            'stride': w * 4,
            'time': t,
          }),
          buffer: pixels,
        ),
      );
      index++;
      _taskTimers[id] = Timer(options.thumbnailInterval, next);
    }

    _taskTimers[id] = Timer(options.thumbnailInterval, next);
    return task;
  }

  // ---------------------------------------------------------------- text

  List<FontFamilyInfo> get _allFonts => [
    ...fakeBundledFonts,
    ...options.systemFonts ?? fakeSystemFonts,
  ];

  @override
  EngineTask<List<FontFamilyInfo>> listFonts({bool system = false}) {
    _check();
    final id = _newTask();
    final fonts = system ? _allFonts : fakeBundledFonts;
    final task = _tracker.track<List<FontFamilyInfo>>(id, (_) => fonts);
    _taskTimers[id] = Timer(
      system ? options.probeDelay : Duration.zero,
      () => _completeTask(id, const <String, Object?>{}),
    );
    return task;
  }

  JsonMap _layoutOf(JsonMap text) => fakeTextLayout(text, _allFonts);

  @override
  Future<TextLayoutInfo> measureText(JsonMap text) async {
    _check();
    return TextLayoutInfo.fromJson(_layoutOf(fakeCheckedText(text)));
  }

  /// `font_missing` warnings of a document (engine-api.md 6.7).
  List<JsonMap> _missingFonts(JsonMap doc) {
    final out = <String, JsonMap>{};
    for (final t in _tracks(doc)) {
      for (final c in (t['items'] as List).cast<JsonMap>()) {
        if (c['type'] != 'text') continue;
        final text = (c['text'] as Map).cast<String, Object?>();
        final layout = _layoutOf(text);
        if (layout['fontFallback'] != true) continue;
        final w = out.putIfAbsent(
          jsonEncode(text['font']),
          () => {
            'code': 'font_missing',
            'clipIds': <String>[],
            'font': text['font'],
            'fallback': layout['font'],
            'reason': 'font_not_found',
          },
        );
        (w['clipIds'] as List).add(c['id']);
      }
    }
    return out.values.toList();
  }

  void _textAdd(JsonMap doc, JsonMap a, _Change ch) {
    final text = fakeCheckedText(fakeTextFields(a, const {}));
    final dur = (a['durationFl'] as int?) ?? _imageDefaultFl;
    if (dur < _minClipFl) {
      throw const EngineException(AcError.invalidArgument, 'clip_too_short');
    }
    final trackId = a['trackId'] as String?;
    final track = trackId != null
        ? _track(doc, trackId)
        : _tracks(doc).firstWhere(
            (t) => t['type'] == 'text',
            orElse: () {
              final t = <String, Object?>{
                'id': _newId('t'),
                'type': 'text',
                'items': <Object?>[],
              };
              (doc['tracks'] as List).insert(0, t);
              ch.structure = true;
              return t;
            },
          );
    if (!_trackAccepts(track['type'] as String, 'text')) {
      throw const EngineException(
        AcError.invalidArgument,
        'track_type_mismatch',
      );
    }
    final id = _newId('c');
    final start = max(0, (a['atFl'] as int?) ?? 0);
    _placeOnSecondary(doc, track, {
      'id': id,
      'type': 'text',
      'startFl': start,
      'srcInFl': 0,
      'srcOutFl': dur,
      'text': text,
    }, ch);
    ch.created.add(id);
    ch.result
      ..['clipId'] = id
      ..['trackId'] = _findClip(doc, id)!.$1['id']
      ..['startFl'] = start
      ..['textLayout'] = _layoutOf(text);
  }

  void _textUpdate(JsonMap doc, JsonMap a, _Change ch) {
    final id = _arg<String>(a, 'clipId');
    final found = _findClip(doc, id);
    if (found == null) {
      throw const EngineException(AcError.notFound, 'clip_not_found');
    }
    final clip = found.$2;
    if (clip['type'] != 'text') {
      throw const EngineException(AcError.invalidArgument, 'not_text');
    }
    final before = (clip['text'] as Map).cast<String, Object?>();
    final text = fakeCheckedText(fakeTextFields(a, before));
    ch.noop = jsonEncode(text) == jsonEncode(before);
    clip['text'] = text;
    ch.changed.add(id);
    ch.result
      ..['clipId'] = id
      ..['textLayout'] = _layoutOf(text);
  }

  // ---------------------------------------------------------------- projects

  _OpenProject _get(ProjectHandle h) {
    _check();
    final p = _open[h.id];
    if (p == null || p.dir != h.dir) {
      throw const EngineException(AcError.invalidArgument, 'closed_handle');
    }
    return p;
  }

  /// Per-run tag so ids stay unique across app restarts when projects are
  /// persisted (the counter restarts every run).
  final String _runTag = Random().nextInt(36 * 36 * 36).toRadixString(36);

  String _newId(String prefix) =>
      '${prefix}_$_runTag${(_nextObjectId++).toString().padLeft(2, '0')}';

  // ---------------------------------------------------------------- disk

  static const _docFile = 'project.acproj';
  static const _prevFile = 'project.acproj.prev';
  static const _summaryFile = 'summary.json';

  bool _existsOnDisk(String dir) =>
      options.persistToDisk &&
      (File('$dir/$_docFile').existsSync() ||
          File('$dir/$_prevFile').existsSync());

  /// Stored document from memory, else from disk (main file, then `.prev`).
  JsonMap? _load(String dir) {
    final mem = _stored[dir];
    if (mem != null) return mem;
    if (!_existsOnDisk(dir)) return null;
    for (final name in [_docFile, _prevFile]) {
      final f = File('$dir/$name');
      if (!f.existsSync()) continue;
      try {
        final doc = (jsonDecode(f.readAsStringSync()) as Map)
            .cast<String, Object?>();
        _stored[dir] = doc;
        return doc;
      } on FormatException {
        continue; // Damaged main file: fall back to .prev (F-001).
      }
    }
    throw const EngineException(AcError.corruptFile, 'project_unreadable');
  }

  void _store(String dir, JsonMap doc) {
    _stored[dir] = _deepCopy(doc);
    if (!options.persistToDisk) return;
    final d = Directory(dir)..createSync(recursive: true);
    final tmp = File('${d.path}/$_docFile.tmp')
      ..writeAsStringSync(jsonEncode(doc), flush: true);
    final main = File('${d.path}/$_docFile');
    final prev = File('${d.path}/$_prevFile');
    if (main.existsSync()) {
      if (prev.existsSync()) prev.deleteSync();
      main.renameSync(prev.path);
    }
    tmp.renameSync(main.path);
    File('${d.path}/$_summaryFile')
        .writeAsStringSync(jsonEncode(_summaryOf(doc)), flush: true);
  }

  // ---------------------------------------------------------------- sound

  @override
  Future<void> playAudition(String locator, {int startFl = 0}) async {
    _check();
    audition = locator;
    auditionFl = startFl;
  }

  @override
  Future<void> stopAudition() async => audition = null;

  @override
  AuditionState auditionState() => audition == null
      ? const AuditionState()
      : AuditionState(
          playing: true,
          positionFl: auditionFl,
          durationFl: probeSync(audition!)['durationFl']! as int,
        );

  @override
  Future<AudioInputs> audioInputs() async =>
      AudioInputs(inputs: mic.inputs, access: mic.access);

  @override
  Future<int> openRecorder(
    ProjectHandle project, {
    String deviceId = '',
  }) async {
    _get(project);
    if (mic.access == MicAccess.denied) {
      throw const EngineException(AcError.io, 'mic_denied');
    }
    if (mic.inputs.isEmpty) {
      throw const EngineException(AcError.notFound, 'no_mic');
    }
    if (mic.openError case final e?) throw EngineException(AcError.busy, e);
    if (mic.recorder != null) {
      throw const EngineException(AcError.busy, 'mic_busy');
    }
    mic
      ..openCount += 1
      ..device = deviceId
      ..recorder = FakeRecorder(mic.openCount, project);
    return mic.openCount;
  }

  FakeRecorder _recorder(int id) {
    final r = mic.recorder;
    if (r == null || r.id != id) {
      throw const EngineException(AcError.invalidArgument, 'unknown_recorder');
    }
    return r;
  }

  @override
  Future<void> closeRecorder(int recorder) async {
    if (mic.recorder?.id != recorder) return;
    mic.recorder!.close();
    mic.recorder = null;
  }

  @override
  Future<void> startRecorder(
    int recorder, {
    int? preview,
    required int atFl,
    required int maxFl,
    bool playProject = false,
  }) async => _recorder(recorder).start(atFl, maxFl, withProject: playProject);

  @override
  Future<Recording> stopRecorder(int recorder) async {
    final r = _recorder(recorder);
    r.end(RecordStop.user);
    if (!r.pending) {
      throw const EngineException(AcError.invalidState, 'not_recording');
    }
    r.pending = false;
    if (r.elapsedFl < Flicks.perSecond ~/ 2) {
      throw const EngineException(AcError.invalidArgument, 'too_short');
    }
    final made = Recording(
      id: _newId('rec'),
      atFl: r.atFl,
      durationFl: r.elapsedFl,
      peakDb: mic.peakDb,
      reason: r.reason,
    );
    (_recordings[r.project.dir] ??= []).add(made);
    return made;
  }

  @override
  RecorderStatus recorderStatus(int recorder) {
    final r = _recorder(recorder);
    return RecorderStatus(
      state: r.state,
      elapsedFl: r.elapsedFl,
      peakDb: mic.peakDb,
      reason: r.reason,
    );
  }

  /// Recordings by project folder (files of the real engine).
  final Map<String, List<Recording>> _recordings = {};

  /// Leaves a recording behind, as after a crash.
  void addLostRecording(String dir, Recording r) =>
      (_recordings[dir] ??= []).add(r);

  @override
  Future<List<Recording>> listRecordings(ProjectHandle project) async {
    final placed = {
      for (final m in (_get(project).doc['media'] as List).cast<Map>())
        m['recordingId'],
    };
    return [
      for (final r in _recordings[project.dir] ?? const <Recording>[])
        if (!placed.contains(r.id)) r,
    ];
  }

  @override
  Future<void> discardRecording(
    ProjectHandle project,
    String recordingId,
  ) async {
    if ((_get(project).doc['media'] as List).any(
      (m) => (m as Map)['recordingId'] == recordingId,
    )) {
      throw const EngineException(AcError.invalidState, 'recording_in_use');
    }
    final list = _recordings[project.dir] ?? [];
    final before = list.length;
    list.removeWhere((r) => r.id == recordingId);
    if (list.length == before) {
      throw const EngineException(AcError.notFound, 'recording_not_found');
    }
  }

  // Waveforms: the fake engine has no audio; the UI draws fake peaks
  // (FakeVisuals) for the fake backend.
  static const _noWaveform = EngineException(
    AcError.notImplemented,
    'fake_engine_no_waveform',
  );

  // Preview: the fake engine has no renderer; the UI paints fake frames.
  static const _noPreview = EngineException(
    AcError.notImplemented,
    'not_implemented',
  );

  @override
  Future<int> createPreview(
    ProjectHandle project, {
    int maxWidth = 0,
    int maxHeight = 0,
    bool enableAudio = true,
  }) async => throw _noPreview;

  @override
  int previewAddress(int preview) => throw _noPreview;

  @override
  void seekPreview(int preview, int timeFl, {bool scrub = false}) =>
      throw _noPreview;

  @override
  void stepPreview(int preview, int frames) => throw _noPreview;

  @override
  void playPreview(int preview) => throw _noPreview;

  @override
  void pausePreview(int preview) => throw _noPreview;

  @override
  bool playPreviewRange(
    int preview,
    int startFl,
    int endFl, {
    required int returnToFl,
    bool mute = false,
  }) => throw _noPreview;

  @override
  void setPreviewRate(int preview, double rate) => throw _noPreview;

  @override
  PlaybackState previewState(int preview) => throw _noPreview;

  @override
  int previewPosition(int preview) => throw _noPreview;

  @override
  void setPreviewOutputCpu(int preview, int width, int height) =>
      throw _noPreview;

  @override
  Future<Uint8List> readPreviewPixels(
    int preview,
    int width,
    int height,
  ) async => throw _noPreview;

  @override
  JsonMap previewStats(int preview) => throw _noPreview;

  @override
  Future<void> destroyPreview(int preview) async {}

  @override
  Future<int> openWaveform(String locator) async => throw _noWaveform;

  @override
  WaveformInfo waveformInfo(int waveform) => throw _noWaveform;

  @override
  void prioritizeWaveform(int waveform, int startFl, int endFl) =>
      throw _noWaveform;

  @override
  void readWaveform(
    int waveform,
    int level,
    int first,
    int count,
    Uint16List peaks,
    Uint8List ready,
  ) => throw _noWaveform;

  @override
  void closeWaveform(int waveform) {}

  @override
  Future<ProjectHandle> createProject(
    String dir, {
    required String name,
    ProjectAspect aspect = ProjectAspect.portrait,
    FrameRate fps = const FrameRate.fps(30),
    String? creatorId,
  }) async {
    _check();
    if (_stored.containsKey(dir) || _existsOnDisk(dir)) {
      throw const EngineException(AcError.invalidArgument, 'dir_exists');
    }
    _validateName(name);
    final doc = <String, Object?>{
      'format': 'autocut.project',
      'formatVersion': 1,
      'minReaderVersion': 1,
      'writer': {'app': '0.1.0', 'engine': versionString},
      'id':
          'p_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
          '$_runTag',
      'name': name.trim(),
      // Absent until set (engine-api.md 6.3 `project.set_creator`).
      'creatorId': ?creatorId,
      'settings': {
        'aspect': aspect.wire,
        'canvas': [aspect.canvasWidth, aspect.canvasHeight],
        'fps': fps.toJson(),
        'background': {'type': 'color', 'rgba': '#000000FF'},
      },
      'timebase': 'flicks',
      'media': <Object?>[],
      'tracks': <Object?>[
        {'id': 't_main', 'type': 'main', 'items': <Object?>[]},
      ],
      'ui': {'playheadFl': 0, 'timelineZoom': 1.0},
      'modifiedAt': DateTime.now().toUtc().toIso8601String(),
    };
    _store(dir, doc);
    return _openInternal(dir);
  }

  ProjectHandle _openInternal(String dir) {
    if (_open.values.any((p) => p.dir == dir)) {
      throw const EngineException(AcError.projectLocked, 'already_open');
    }
    final handle = ProjectHandle(_nextHandle++, dir);
    _open[handle.id] = _OpenProject(
      dir: dir,
      doc: _deepCopy(_load(dir)!),
      autosaveDelay: options.autosaveDelay,
    );
    return handle;
  }

  @override
  Future<OpenProjectResult> openProject(String dir) async {
    _check();
    if (_load(dir) == null) {
      throw const EngineException(AcError.notFound, 'project_not_found');
    }
    final handle = _openInternal(dir);
    final doc = _open[handle.id]!.doc;
    final missing = _missingFonts(doc);
    for (final w in missing) {
      _emit(
        EngineEvent(
          type: EngineEventType.fontMissing,
          objectId: doc['id'] as String,
          json: jsonEncode({...w}..remove('code')),
        ),
      );
    }
    return OpenProjectResult(handle, missing);
  }

  @override
  Future<void> closeProject(ProjectHandle project) async {
    final p = _get(project);
    p.autosave?.cancel();
    // Like the engine: an open transaction is discarded on close, so the
    // app must commit first (EditorController does).
    final t = p.transaction;
    if (t != null) {
      p.transaction = null;
      if (p.revision != p.transactionRevision) _restore(p, t.snapshot);
    }
    if (p.dirty) _save(project, p);
    _open.remove(project.id);
  }

  void _save(ProjectHandle h, _OpenProject p) {
    p.autosave?.cancel();
    p.autosave = null;
    p.doc['modifiedAt'] = DateTime.now().toUtc().toIso8601String();
    try {
      _store(p.dir, p.doc);
    } on FileSystemException {
      _emit(
        EngineEvent(
          type: EngineEventType.projectSaveFailed,
          error: AcError.io,
          objectId: p.doc['id'] as String,
        ),
      );
      return;
    }
    p.dirty = false;
    _emit(
      EngineEvent(
        type: EngineEventType.projectSaved,
        objectId: p.doc['id'] as String,
        valueI64: p.revision,
      ),
    );
  }

  @override
  Future<void> saveProjectNow(ProjectHandle project) async {
    final p = _get(project);
    if (saveError case final e?) throw EngineException(e, 'save_failed');
    _save(project, p);
  }

  @override
  Future<void> setAutosaveDelay(ProjectHandle project, Duration delay) async {
    final p = _get(project);
    if (delay.isNegative || delay > const Duration(seconds: 5)) {
      throw const EngineException(AcError.invalidArgument, 'delay_range');
    }
    p.autosaveDelay = delay;
  }

  JsonMap _summaryOf(JsonMap doc) {
    final settings = doc['settings'] as Map;
    final main = _tracks(doc).firstWhere((t) => t['type'] == 'main');
    final items = (main['items'] as List).cast<JsonMap>();
    var clipCount = 0;
    for (final t in _tracks(doc)) {
      clipCount += (t['items'] as List).length;
    }
    return {
      'id': doc['id'],
      'name': doc['name'],
      'creatorId': doc['creatorId'],
      'aspect': settings['aspect'],
      'durationFl': items.isEmpty ? 0 : _endOf(items.last),
      'clipCount': clipCount,
      'mediaCount': (doc['media'] as List).length,
      'modifiedAt': doc['modifiedAt'],
      'importedFrom': ?doc['importedFrom'],
      if (fakeHasPartial(doc)) 'partialMedia': true,
    };
  }

  @override
  Future<JsonMap> readProjectSummary(String dir) async {
    _check();
    final doc = _load(dir);
    if (doc == null) {
      throw const EngineException(AcError.notFound, 'project_not_found');
    }
    return _summaryOf(doc);
  }

  @override
  Future<void> deleteProject(
    String dir, {
    bool deleteOwnedMedia = false,
  }) async {
    _check();
    if (_open.values.any((p) => p.dir == dir)) {
      throw const EngineException(AcError.projectLocked, 'project_open');
    }
    if (deleteOwnedMedia && packages.supported) {
      packages.deletedMedia.addAll(_ownedMedia(dir).map(_mediaFingerprint));
    }
    final known = _stored.remove(dir) != null;
    if (options.persistToDisk && Directory(dir).existsSync()) {
      // Project folder only: original media is never deleted (F-001 5).
      for (var tries = 10; ; tries--) {
        try {
          Directory(dir).deleteSync(recursive: true);
          return;
        } on FileSystemException catch (e) {
          // Windows may hold a file for a moment (virus scan, indexing).
          if (!Directory(dir).existsSync()) return;
          if (tries == 0) {
            throw EngineException(AcError.io, 'project_not_deleted', e.message);
          }
          sleep(const Duration(milliseconds: 30));
        }
      }
    }
    if (!known) {
      throw const EngineException(AcError.notFound, 'project_not_found');
    }
  }

  @override
  Future<void> duplicateProject(
    String srcDir,
    String newDir,
    String newName,
  ) async {
    _check();
    // An open project is copied from its last saved state.
    final src = _load(srcDir);
    if (src == null) {
      throw const EngineException(AcError.notFound, 'project_not_found');
    }
    if (_stored.containsKey(newDir) || _existsOnDisk(newDir)) {
      throw const EngineException(AcError.invalidArgument, 'dir_exists');
    }
    _validateName(newName);
    final copy = _deepCopy(src)
      ..['id'] =
          'p_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
          '$_runTag'
      ..['name'] = newName.trim()
      ..['modifiedAt'] = DateTime.now().toUtc().toIso8601String()
      // Another project from now on.
      ..remove('lineageId');
    _store(newDir, copy);
  }

  // ---------------------------------------------------------------- packages

  @override
  bool get canPackage => packages.supported;

  static String _mediaFingerprint(Map<Object?, Object?> m) =>
      m['fingerprint'] as String? ?? '${m['id']}';

  /// Media of the store (they came with a package) no other project uses.
  List<Map<Object?, Object?>> _ownedMedia(String dir) {
    final doc = _load(dir);
    if (doc == null) {
      throw const EngineException(AcError.notFound, 'project_not_found');
    }
    final used = {
      for (final other in _siblings(Directory(dir).parent.path))
        if (other.$1 != _slashes(dir))
          for (final m in FakePackages.mediaOf(other.$2)) _mediaFingerprint(m),
    };
    return [
      for (final m in FakePackages.mediaOf(doc))
        if (m['inStore'] == true && !used.contains(_mediaFingerprint(m))) m,
    ];
  }

  static String _slashes(String path) => path.replaceAll(r'\', '/');

  /// Saved projects of a folder.
  List<(String, JsonMap)> _siblings(String projectsDir) {
    final root = _slashes(projectsDir);
    final dirs = {
      for (final d in _stored.keys)
        if (_slashes(d).startsWith('$root/')) _slashes(d): d,
      if (options.persistToDisk && Directory(projectsDir).existsSync())
        for (final d in Directory(projectsDir).listSync())
          if (d is Directory) _slashes(d.path): d.path,
    };
    return [
      for (final MapEntry(:key, :value) in dirs.entries)
        if (_load(value) case final doc?) (key, doc),
    ];
  }

  @override
  Future<OwnedMedia> queryOwnedMedia(String dir) async {
    _check();
    if (!packages.supported) throw _noPackages;
    final items = packages.ownedIncomplete
        ? const <Map<Object?, Object?>>[]
        : _ownedMedia(dir);
    return OwnedMedia(
      bytes: items.length * packages.bytesPerMedia,
      count: items.length,
      complete: !packages.ownedIncomplete,
    );
  }

  static const _noPackages = EngineException(
    AcError.notImplemented,
    'not_implemented',
  );

  /// A task that works out [run] after one step.
  EngineTask<T> _packageTask<T>(
    T Function(JsonMap json) parse,
    void Function(int id) run,
  ) {
    _check();
    final id = _newTask();
    final task = _tracker.track<T>(id, (j) => parse(j!));
    _taskTimers[id] = Timer(packages.step, () {
      try {
        if (!packages.supported) throw _noPackages;
        run(id);
      } on EngineException catch (e) {
        _failTask(id, e.error, e.message ?? e.error.wireName, e.data);
      }
    });
    return task;
  }

  /// Reports the steps of [phase], then goes on with [done].
  void _packageSteps(
    int id,
    String phase,
    int bytes,
    void Function() done, {
    int from = 0,
    int? total,
  }) {
    var step = 0;
    void next() {
      try {
        if (packages.failNext case final e?
            when step == FakePackages.steps ~/ 2) {
          packages.failNext = null;
          _onCancel[id]?.call();
          throw e;
        }
        if (step == FakePackages.steps) return done();
      } on EngineException catch (e) {
        return _failTask(id, e.error, e.message ?? e.error.wireName, e.data);
      }
      final all = total ?? bytes;
      final at = from + bytes * step ~/ FakePackages.steps;
      _emit(
        EngineEvent(
          type: EngineEventType.taskProgress,
          taskId: id,
          progress: all == 0 ? 0 : at / all,
          etaMs:
              packages.step.inMilliseconds *
              (all == 0 ? 0 : (all - at) * FakePackages.steps ~/ all),
          json: jsonEncode({
            'phase': phase,
            'bytesDone': at,
            'bytesTotal': all,
            'entry': 'media/m_01/source.mp4',
          }),
        ),
      );
      step++;
      _taskTimers[id] = Timer(packages.step, next);
    }

    next();
  }

  /// Last saved state of a project.
  JsonMap savedDoc(String dir) =>
      _load(dir) ??
      (throw const EngineException(AcError.notFound, 'project_not_found'));

  @override
  EngineTask<PackageEstimate> estimatePackage(
    String projectDir, {
    String? destination,
  }) => _packageTask(
    PackageEstimate.fromJson,
    (id) =>
        _completeTask(id, packages.estimate(savedDoc(projectDir), destination)),
  );

  @override
  EngineTask<PackageExportResult> exportPackage(
    String projectDir,
    PackageExportRequest request,
  ) {
    packages.exports.add((projectDir, request));
    return _packageTask(PackageExportResult.fromJson, (id) {
      final saved = savedDoc(projectDir);
      final used = request.kind == PackageKind.usedRanges;
      if (used && !packages.usedRanges) throw _noPackages;
      if (!used && fakeHasPartial(saved)) {
        throw const EngineException(AcError.invalidState, partialMediaRange);
      }
      final doc = used ? packages.usedOf(saved).$1 : _deepCopy(saved);
      if (packages.missingIn(doc).isNotEmpty && !request.acceptMissing) {
        throw const EngineException(AcError.mediaOffline, 'media_offline');
      }
      final bytes = packages.sizeOf(doc);
      final part = File('${request.outputPath}.part');
      try {
        part.writeAsStringSync(
          FakePackages.pack(doc, bytes, kind: request.kind),
        );
      } on FileSystemException {
        throw const EngineException(AcError.io, 'open_failed');
      }
      _onCancel[id] = () {
        part.deleteSync();
        return false;
      };
      void finish(String verified) {
        final path = FakePackages.freePath(request.outputPath);
        part.renameSync(path);
        _completeTask(id, {
          'path': path,
          'bytes': bytes,
          'kind': request.kind.wire,
          'partialMedia': fakeHasPartial(doc),
          'verified': verified,
        });
      }

      final total = request.thorough ? bytes * 2 : bytes;
      _packageSteps(id, 'copy', bytes, total: total, () {
        if (!request.thorough) return finish('structure');
        // Cancelling only the check keeps the package.
        _onCancel[id] = () {
          scheduleMicrotask(() => finish('skipped'));
          return true;
        };
        _packageSteps(id, 'verify', bytes, from: bytes, total: total, () {
          if (!packages.verifyMismatch) return finish('full');
          packages.verifyMismatch = false;
          final dot = request.outputPath.lastIndexOf('.');
          final bad = FakePackages.freePath(
            '${request.outputPath.substring(0, dot)}_HONG'
            '${request.outputPath.substring(dot)}',
          );
          part.renameSync(bad);
          throw EngineException(AcError.corruptFile, 'verify_mismatch', null, {
            'path': bad,
            'entries': ['media/m_01/source.mp4'],
          });
        });
      });
    });
  }

  @override
  EngineTask<PackageInspection> inspectPackage(
    String locator, {
    required String projectsDir,
  }) => _packageTask(PackageInspection.fromJson, (id) {
    if (packages.inspectError case final e?) {
      packages.inspectError = null;
      throw e;
    }
    final package = FakePackages.unpack(locator);
    final doc = (package['project']! as Map).cast<String, Object?>();
    final lineage = doc['lineageId'] ?? doc['id'];
    final need = package['bytes']! as int;
    _completeTask(id, {
      'valid': true,
      'formatVersion': 1,
      'kind': package['kind'] ?? 'full',
      'partialMedia': fakeHasPartial(doc),
      'writer': package['writer'],
      'createdAt': package['createdAt'],
      'project': {'name': doc['name'], 'lineageId': lineage},
      'mediaCount': FakePackages.mediaOf(doc).length,
      'packageBytes': need,
      'requiredBytes': need,
      'freeBytes': packages.freeBytes,
      'fits': packages.freeBytes >= need + (1 << 30),
      'existingProjects': [
        for (final (dir, d) in _siblings(projectsDir))
          if ((d['lineageId'] ?? d['id']) == lineage)
            {'dir': dir, 'name': d['name']},
      ],
      'unsupportedFeatures': packages.unsupported,
      'missingMedia': packages.missingIn(doc).length,
      'integrity': packages.truncated ? 'truncated' : 'structure_ok',
    });
  });

  @override
  EngineTask<PackageImportResult> importPackage(
    String locator, {
    required String projectsDir,
    String? name,
  }) {
    packages.imports.add((locator: locator, name: name));
    return _packageTask(PackageImportResult.fromJson, (id) {
      final package = FakePackages.unpack(locator);
      final doc = (package['project']! as Map).cast<String, Object?>();
      _packageSteps(id, 'copy', package['bytes']! as int, () {
        final staging = FakeStaging(package, projectsDir, name);
        final damaged = packages.damagedIn(doc);
        if (damaged.isEmpty) {
          return _completeTask(id, _importStaged(staging, const []));
        }
        final stagingId = _newId('st');
        packages.staging[stagingId] = staging;
        _completeTask(id, {
          'state': 'awaiting_confirmation',
          'stagingId': stagingId,
          'damaged': damaged,
          'packageReleased': true,
        });
      });
    });
  }

  @override
  Future<PackageImportResult> finishPackageImport(
    String stagingId, {
    required bool accept,
  }) async {
    _check();
    final staging = packages.staging.remove(stagingId);
    if (staging == null) {
      throw const EngineException(AcError.notFound, 'staging_not_found');
    }
    packages.finished.add(accept);
    if (!accept) return const PackageImportResult();
    final doc = (staging.package['project']! as Map).cast<String, Object?>();
    return PackageImportResult.fromJson(
      _importStaged(staging, packages.damagedIn(doc)),
    );
  }

  JsonMap _importStaged(FakeStaging s, List<JsonMap> damaged) {
    final doc = _deepCopy(
      (s.package['project']! as Map).cast<String, Object?>(),
    );
    final missing = packages.missingIn(doc);
    final id =
        'p_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
        '${_newId('i')}';
    for (final m in FakePackages.mediaOf(doc)) {
      m['inStore'] = true;
    }
    doc
      ..['lineageId'] ??= doc['id']
      ..['id'] = id
      ..['name'] = s.name ?? doc['name']
      ..['modifiedAt'] = DateTime.now().toUtc().toIso8601String()
      ..['importedFrom'] = {
        'packageCreatedAt': s.package['createdAt'],
        'writerPlatform': (s.package['writer']! as Map)['platform'],
        'kind': s.package['kind'] ?? 'full',
        'importedAt': DateTime.now().toUtc().toIso8601String(),
      };
    final dir = '${s.projectsDir}/$id';
    _store(dir, doc);
    return {
      'state': 'done',
      'projectDir': dir,
      'projectId': id,
      'name': doc['name'],
      'kind': s.package['kind'] ?? 'full',
      'partialMedia': fakeHasPartial(doc),
      'importedBytes': s.package['bytes'],
      'reusedMedia': <Object?>[],
      'missingMedia': [...missing, ...damaged],
      'missingFonts': packages.missingFonts,
      'packageBytes': s.package['bytes'],
      'packageReleased': true,
    };
  }

  /// For tests: the file of a media item is gone.
  void setOffline(ProjectHandle h, String mediaId) {
    final doc = _get(h).doc;
    _media(doc, mediaId)['status'] = 'offline';
    _emit(
      EngineEvent(
        type: EngineEventType.mediaStatus,
        objectId: mediaId,
        json: jsonEncode({
          'projectId': doc['id'],
          'mediaId': mediaId,
          'status': 'offline',
        }),
      ),
    );
  }

  /// For tests: only [ranges] of a media file are on this machine.
  void setPartial(ProjectHandle h, String mediaId, List<SourceRange> ranges) {
    _media(_get(h).doc, mediaId)['partial'] = {
      'ranges': [
        for (final (a, b) in ranges) [a, b],
      ],
      'originalBytes': packages.bytesPerMedia,
    };
  }

  // ---------------------------------------------------------------- editing

  @override
  Future<JsonMap> execute(ProjectHandle project, JsonMap command) async {
    final p = _get(project);
    final cmd = command['cmd'];
    if (cmd is! String) {
      throw const EngineException(AcError.invalidArgument, 'missing_cmd');
    }
    if (cmd == 'project.set_ui_state') {
      final ui = (p.doc['ui'] as Map).cast<String, Object?>();
      if (command['playheadFl'] is int) {
        ui['playheadFl'] = command['playheadFl'];
      }
      if (command['zoom'] is num) ui['timelineZoom'] = command['zoom'];
      p.dirty = true;
      _scheduleAutosave(project, p);
      return {'ok': true, 'created': <String>[], 'revision': p.revision};
    }
    if (cmd == 'subclip.set_export' || cmd == 'subclip.renumber') {
      fakeExportRecord(p.exports, cmd, command);
      return {'ok': true, 'changed': false, 'revision': p.revision};
    }

    final before = _deepCopy(p.doc);
    final change = _Change();
    try {
      _apply(p.doc, cmd, command, change);
      if (fakeHoldToRanges(
        before,
        p.doc,
        explicit: () => jsonEncode(command).contains('"srcInFl"'),
        ripple: _ripple,
      )) {
        change.result['clamped'] = partialMediaRange;
      }
      if (!cmd.startsWith('subclip.') &&
          cmd != 'clip.split' &&
          fakeSubclips(p.doc).isNotEmpty) {
        final gone = fakeFollow(before, p.doc);
        if (gone.isNotEmpty) change.result['removedSubclips'] = gone;
      }
    } catch (_) {
      p.doc
        ..clear()
        ..addAll(before);
      rethrow;
    }
    if (change.noop) {
      return {
        'ok': true,
        'changed': false,
        'created': change.created,
        'revision': p.revision,
        ...change.result,
      };
    }
    if (p.transaction == null) {
      p.undo.add(_HistoryStep(_labelOf(cmd), before));
      p.redo.clear();
    }
    _afterChange(project, p, change);
    return {
      'ok': true,
      'changed': true,
      'created': change.created,
      'revision': p.revision,
      ...change.result,
    };
  }

  void _afterChange(ProjectHandle h, _OpenProject p, _Change change) {
    p.revision++;
    p.dirty = true;
    _emit(
      EngineEvent(
        type: EngineEventType.projectChanged,
        objectId: p.doc['id'] as String,
        valueI64: p.revision,
        json: jsonEncode({
          'changed': change.changed.toList(),
          'removed': change.removed.toList(),
          'structure': change.structure,
        }),
      ),
    );
    _scheduleAutosave(h, p);
  }

  void _scheduleAutosave(ProjectHandle h, _OpenProject p) {
    p.autosave?.cancel();
    p.autosave = Timer(p.autosaveDelay, () {
      if (_open[h.id] == p && !_disposed) _save(h, p);
    });
  }

  @override
  Future<void> beginTransaction(
    ProjectHandle project,
    String label, {
    bool coalesce = false,
  }) async {
    final p = _get(project);
    if (p.transaction != null) {
      throw const EngineException(AcError.invalidState, 'transaction_open');
    }
    p.transaction = _HistoryStep(label, _deepCopy(p.doc));
    p.transactionRevision = p.revision;
  }

  @override
  Future<void> commitTransaction(ProjectHandle project) async {
    final p = _get(project);
    final t = p.transaction;
    if (t == null) {
      throw const EngineException(AcError.invalidState, 'no_transaction');
    }
    p.transaction = null;
    // Ending in the starting state is no undo step (engine-api.md 6.6).
    if (p.revision != p.transactionRevision && !_sameDoc(t.snapshot, p.doc)) {
      p.undo.add(t);
      p.redo.clear();
    }
  }

  @override
  Future<void> rollbackTransaction(ProjectHandle project) async {
    final p = _get(project);
    final t = p.transaction;
    if (t == null) {
      throw const EngineException(AcError.invalidState, 'no_transaction');
    }
    p.transaction = null;
    if (p.revision != p.transactionRevision) {
      _restore(p, t.snapshot);
      _afterChange(project, p, _Change()..structure = true);
    }
  }

  /// Equal apart from the UI state (not part of history).
  static bool _sameDoc(JsonMap a, JsonMap b) =>
      jsonEncode({...a}..remove('ui')) == jsonEncode({...b}..remove('ui'));

  void _restore(_OpenProject p, JsonMap snapshot) {
    // ui state is not part of undo history (F-006).
    final ui = p.doc['ui'];
    p.doc
      ..clear()
      ..addAll(_deepCopy(snapshot))
      ..['ui'] = ui;
  }

  @override
  Future<void> undo(ProjectHandle project) async {
    final p = _get(project);
    if (p.transaction != null) {
      throw const EngineException(AcError.invalidState, 'transaction_open');
    }
    if (p.undo.isEmpty) {
      throw const EngineException(AcError.invalidState, 'nothing_to_undo');
    }
    final step = p.undo.removeLast();
    p.redo.add(_HistoryStep(step.label, _deepCopy(p.doc)));
    _restore(p, step.snapshot);
    _afterChange(project, p, _Change()..structure = true);
  }

  @override
  Future<void> redo(ProjectHandle project) async {
    final p = _get(project);
    if (p.transaction != null) {
      throw const EngineException(AcError.invalidState, 'transaction_open');
    }
    if (p.redo.isEmpty) {
      throw const EngineException(AcError.invalidState, 'nothing_to_redo');
    }
    final step = p.redo.removeLast();
    p.undo.add(_HistoryStep(step.label, _deepCopy(p.doc)));
    _restore(p, step.snapshot);
    _afterChange(project, p, _Change()..structure = true);
  }

  @override
  Future<JsonMap> getHistory(ProjectHandle project) async {
    final p = _get(project);
    return {
      'canUndo': p.undo.isNotEmpty,
      'canRedo': p.redo.isNotEmpty,
      'undoLabel': p.undo.isEmpty ? null : p.undo.last.label,
      'redoLabel': p.redo.isEmpty ? null : p.redo.last.label,
      'depth': p.undo.length,
    };
  }

  @override
  Future<int> getRevision(ProjectHandle project) async =>
      _get(project).revision;

  @override
  Future<JsonMap> getJson(ProjectHandle project, String query) async {
    final p = _get(project);
    final doc = p.doc;
    if (query == 'project') {
      final view = _deepCopy({
        ...doc,
        'subclips': fakeSubclipsView(doc, p.exports),
      });
      for (final t in _tracks(view)) {
        (t['items'] as List).cast<JsonMap>()
          ..forEach(fakeMotionActive)
          ..forEach(fakeVolumeView);
      }
      // Like the engine: only the "media" query says which files are there.
      for (final m in (view['media'] as List).cast<Map>()) {
        m.remove('status');
      }
      return view;
    }
    if (query == 'regions') return {'regions': fakeRegionsQuery(doc)};
    if (query == 'music_volume' && autoVolume.available) {
      return fakeMusicVolume(doc);
    }
    if (query == 'captions.srt') return {'srt': fakeSrt(doc)};
    if (query == 'summary') return _summaryOf(doc);
    if (query == 'media') return {'media': _deepCopy(doc)['media']};
    if (query.startsWith('track:')) {
      final id = query.substring(6);
      for (final t in _tracks(doc)) {
        if (t['id'] != id) continue;
        final view = _deepCopy(t);
        (view['items'] as List).cast<JsonMap>()
          ..forEach(fakeMotionActive)
          ..forEach(fakeVolumeView);
        return view;
      }
      throw const EngineException(AcError.notFound, 'track_not_found');
    }
    if (query.startsWith('object:')) {
      final id = query.substring(7);
      final found = _findClip(doc, id);
      if (found != null) {
        final clip = _deepCopy(found.$2);
        fakeMotionActive(clip);
        fakeVolumeView(clip);
        if (clip['type'] == 'text') {
          clip['textLayout'] = _layoutOf(
            (clip['text'] as Map).cast<String, Object?>(),
          );
        }
        return clip;
      }
      for (final m in (doc['media'] as List).cast<JsonMap>()) {
        if (m['id'] == id) return _deepCopy(m);
      }
      for (final t in _tracks(doc)) {
        if (t['id'] == id) return _deepCopy(t);
      }
      throw const EngineException(AcError.notFound, 'unknown_object');
    }
    throw const EngineException(AcError.invalidArgument, 'unknown_query');
  }

  // ---------------------------------------------------------------- export

  @override
  Future<JsonMap> estimateExport(
    ProjectHandle project,
    ExportSettings settings,
  ) async {
    final p = _get(project);
    _validateExport(settings);
    final (w, h) = _outputSize(p.doc, settings.shortSide);
    final durationS = Flicks.toSeconds(_summaryOf(p.doc)['durationFl'] as int);
    final mbps =
        switch (settings.quality) {
          'low' => 4.0,
          'high' => 16.0,
          _ => 8.0,
        } *
        (settings.shortSide / 1080) *
        (settings.shortSide / 1080);
    final bytes = (durationS * (mbps + 0.192) * 1000000 / 8).round();
    final software = settings.encoder != 'system';
    return {
      'supported': true,
      'reason': null,
      'estimatedBytes': bytes,
      'width': w,
      'height': h,
      'encoder': settings.encoder,
      'rateControl': software ? 'crf_capped' : 'vbr',
      'estimateConfidence': software ? 'medium' : 'high',
      'relativeSpeed': software ? 'slow' : 'fast',
    };
  }

  void _validateExport(ExportSettings s) {
    final ok =
        s.encoder == 'system' ||
        (s.encoder == 'x264' && s.videoCodec == 'h264') ||
        (s.encoder == 'x265' && s.videoCodec == 'hevc');
    if (!ok) {
      throw const EngineException(
        AcError.invalidArgument,
        'encoder_codec_mismatch',
      );
    }
  }

  (int, int) _outputSize(JsonMap doc, int shortSide) {
    final canvas = ((doc['settings'] as Map)['canvas'] as List).cast<int>();
    final cw = canvas[0];
    final ch = canvas[1];
    if (cw <= ch) {
      return (shortSide, (shortSide * ch / cw / 2).round() * 2);
    }
    return ((shortSide * cw / ch / 2).round() * 2, shortSide);
  }

  @override
  bool get canAutoVolume => autoVolume.available;

  @override
  Float32List sampleVolume(
    ProjectHandle project,
    String clipId,
    int t0,
    int t1,
    int count,
  ) {
    autoVolume.samples++;
    return fakeSampleVolume(_get(project).doc, clipId, t0, t1, count);
  }

  @override
  EngineTask<JsonMap> analyzeMusicScenes(ProjectHandle project, String mode) {
    final reason = !autoVolume.available
        ? (AcError.notImplemented, 'not_implemented')
        : autoVolume.modelMissing
        ? (AcError.modelMissing, 'model_missing')
        : null;
    // Of the project as it is now: later edits make it outdated.
    final result = fakeAnalyzeScenes(_get(project).doc, mode, autoVolume);
    if (reason != null || (result['scenes']! as List).isEmpty) {
      final (code, message) = reason ?? (AcError.invalidState, 'no_main_clip');
      return EngineTask(
        id: 0,
        progress: const Stream.empty(),
        result: Future.error(EngineException(code, message)),
      );
    }
    autoVolume.analyses++;
    final id = _newTask();
    final task = _tracker.track<JsonMap>(id, (j) => j!);
    var elapsed = 0;
    void tick() {
      elapsed += options.progressInterval.inMilliseconds;
      final total = autoVolume.duration.inMilliseconds;
      if (elapsed >= total) return _completeTask(id, result);
      _emit(
        EngineEvent(
          type: EngineEventType.taskProgress,
          taskId: id,
          progress: elapsed / total,
          etaMs: total - elapsed,
        ),
      );
      _taskTimers[id] = Timer(options.progressInterval, tick);
    }

    _taskTimers[id] = Timer(options.progressInterval, tick);
    return task;
  }

  // --- Automatic talkshow (F-063) ---

  @override
  bool get canTalkshow => talkshow.available;

  void _needTalkshow() {
    _check();
    if (!talkshow.available) {
      throw const EngineException(AcError.notImplemented, 'not_implemented');
    }
  }

  int _analysed(String fingerprint) =>
      talkshow.analysed[fingerprint] ??
      (throw const EngineException(AcError.invalidState, 'not_analyzed'));

  @override
  EngineTask<TalkshowAnalysis> analyzeTalkshow({
    required String locator,
    required String fingerprint,
    required int durationFl,
    List<TalkshowName> names = const [],
  }) {
    EngineTask<TalkshowAnalysis> fail(AcError e, String m) => EngineTask(
      id: 0,
      progress: const Stream.empty(),
      result: Future.error(EngineException(e, m)),
    );
    if (!talkshow.available) {
      return fail(AcError.notImplemented, 'not_implemented');
    }
    if (durationFl > talkshowMaxFl) {
      return fail(AcError.invalidArgument, 'too_long');
    }
    if (talkshow.modelMissing || options.asrMissing != null) {
      return fail(AcError.modelMissing, 'model_missing');
    }
    if (_runningAsr != null) return fail(AcError.busy, 'asr_running');
    talkshow.analyses++;
    final reused = talkshow.analysed.containsKey(fingerprint);
    final id = _newTask();
    _runningAsr = id;
    final task = _tracker.track<TalkshowAnalysis>(
      id,
      (j) => TalkshowAnalysis.fromJson(j!),
    );
    final total = reused ? 0 : talkshow.duration.inMilliseconds;
    var elapsed = 0;
    void tick() {
      elapsed += options.progressInterval.inMilliseconds;
      if (talkshow.failWith case final error? when elapsed * 2 >= total) {
        talkshow.failWith = null;
        _runningAsr = null;
        return _failTask(id, error.$1, error.$2);
      }
      if (elapsed >= total) {
        _runningAsr = null;
        talkshow.analysed[fingerprint] = durationFl;
        return _completeTask(id, {
          'fingerprint': fingerprint,
          'reused': {'transcript': reused, 'measures': reused},
          'wordCount': talkshow.noSpeech ? 0 : 1200,
          'hasSpeech': !talkshow.noSpeech,
        });
      }
      final p = elapsed / total;
      _emit(
        EngineEvent(
          type: EngineEventType.taskProgress,
          taskId: id,
          progress: p,
          etaMs: total - elapsed,
          json: jsonEncode({
            'stage': p < 0.7
                ? 'transcribing'
                : p < 0.95
                ? 'measuring'
                : 'saving',
          }),
        ),
      );
      _taskTimers[id] = Timer(options.progressInterval, tick);
    }

    _taskTimers[id] = Timer(options.progressInterval, tick);
    return task;
  }

  @override
  Future<TalkshowRules> talkshowDefaultRules() async {
    _needTalkshow();
    return TalkshowRules(_deepCopy(fakeTalkshowRules));
  }

  @override
  Future<TalkshowResult> proposeTalkshow(
    String fingerprint, {
    TalkshowRules? rules,
    List<TalkshowName> names = const [],
  }) async {
    _needTalkshow();
    return fakePropose(talkshow, _analysed(fingerprint), rules, names);
  }

  @override
  Future<TalkshowWindow> talkshowWindow(
    String fingerprint,
    SourceSpan span,
  ) async {
    _needTalkshow();
    if (span.lengthFl > talkshowWindowMaxFl) {
      throw const EngineException(AcError.invalidArgument, 'bad_range');
    }
    return fakeTalkshowWindow(talkshow, _analysed(fingerprint), span);
  }

  @override
  Future<TalkshowOverview> talkshowOverview(
    String fingerprint,
    int count,
  ) async {
    _needTalkshow();
    return fakeTalkshowOverview(talkshow, _analysed(fingerprint), count);
  }

  @override
  Future<JsonMap> buildTalkshow(ProjectHandle project, JsonMap command) async {
    _needTalkshow();
    // Like the wire: what is not JSON does not get through.
    return execute(project, _deepCopy(command));
  }

  int? _runningAsr;
  int _transcriptBytes = 0;

  @override
  EngineTask<JsonMap> startAsr(ProjectHandle project, JsonMap scope) {
    EngineTask<JsonMap> fail(AcError e, String m) => EngineTask(
      id: 0,
      progress: const Stream.empty(),
      result: Future.error(EngineException(e, m)),
    );
    if (options.asrMissing case final reason?) {
      return fail(AcError.modelMissing, reason);
    }
    if (_runningAsr != null) return fail(AcError.busy, 'asr_running');
    asrRuns++;
    final JsonMap result;
    try {
      final heard = fakeRecognize(_deepCopy(_get(project).doc), scope);
      result = scope['profanity'] == null ? heard : fakeScan(heard);
    } on EngineException catch (e) {
      return fail(e.error, e.message ?? '');
    }
    final id = _newTask();
    _runningAsr = id;
    final task = _tracker.track<JsonMap>(id, (j) => j!);
    var elapsed = 0;
    void tick() {
      elapsed += options.progressInterval.inMilliseconds;
      final total = options.asrDuration.inMilliseconds;
      if (elapsed >= total) {
        _runningAsr = null;
        _transcriptBytes += 20000;
        _completeTask(id, result);
        return;
      }
      _emit(
        EngineEvent(
          type: EngineEventType.taskProgress,
          taskId: id,
          progress: elapsed / total,
          etaMs: total - elapsed,
          json: '{"stage":"recognizing"}',
        ),
      );
      _taskTimers[id] = Timer(options.progressInterval, tick);
    }

    _taskTimers[id] = Timer(options.progressInterval, tick);
    return task;
  }

  /// Recognitions and swear word scans that were started.
  int asrRuns = 0;

  @override
  Future<JsonMap> asrInfo({bool clearCache = false}) async {
    if (clearCache) _transcriptBytes = 0;
    return {
      'available': options.asrMissing == null && !talkshow.modelMissing,
      'reason':
          options.asrMissing ?? (talkshow.modelMissing ? 'no_model' : null),
      'version': 'fake',
      'cacheBytes': _transcriptBytes,
    };
  }

  @override
  Future<JsonMap> matchProfanity({List<JsonMap>? words, JsonMap? list}) async =>
      {
        'wordlist': _deepCopy(fakeCheckWords(list)),
        'matches': <Object?>[],
        'heavy': <Object?>[],
      };

  /// Syllables of 0.25 s on a fixed grid; silence in every fourth second.
  @override
  EngineTask<JsonMap> findWordBounds(
    ProjectHandle project,
    String clipId,
    int timelineFl, {
    JsonMap? params,
  }) {
    final clip = _findClip(_get(project).doc, clipId)!.$2;
    const step = Flicks.perSecond ~/ 4;
    var s = params?['srcStartFl'] as int? ?? 0;
    var e = params?['srcEndFl'] as int? ?? 0;
    switch (params?['extend']) {
      case 'left':
        s -= step;
      case 'right':
        e += step;
      default:
        final src =
            (clip['srcInFl']! as int) +
            fakeToSrc(clip, timelineFl - (clip['startFl']! as int));
        s = src ~/ step * step;
        e = s + step;
    }
    return EngineTask(
      id: 0,
      progress: const Stream.empty(),
      result: Future.value({
        'clipId': clipId,
        'srcStartFl': s,
        'srcEndFl': e,
        'estimated': false,
        'noSpeech': s < 0 || s ~/ Flicks.perSecond % 4 == 3,
      }),
    );
  }

  @override
  EngineTask<JsonMap> startExport(
    ProjectHandle project,
    ExportSettings settings,
    String outputPath,
  ) {
    final p = _get(project);
    _validateExport(settings);
    if (_runningExport != null) {
      throw const EngineException(AcError.busy, 'export_running');
    }
    final id = _newTask();
    _runningExport = id;
    final task = _tracker.track<JsonMap>(id, (j) => j!);
    final range = settings.rangeFl;
    final durationFl = range != null
        ? range.$2 - range.$1
        : _summaryOf(p.doc)['durationFl'] as int;
    final fps = settings.fps.value;
    final frames = (Flicks.toSeconds(durationFl) * fps).round();
    final totalMs = options.exportDuration.inMilliseconds;
    // Counted in timer ticks, not wall time: tests drive a fake clock.
    var elapsed = 0;
    var fallbackSent = false;

    void tick() {
      elapsed += options.progressInterval.inMilliseconds;
      final progress = totalMs == 0 ? 1.0 : (elapsed / totalMs).clamp(0, 1);
      if (options.simulateEncoderFallback && !fallbackSent && progress >= .3) {
        fallbackSent = true;
        _emit(
          EngineEvent(
            type: EngineEventType.exportEncoderFallback,
            taskId: id,
            error: AcError.encoder,
            json: jsonEncode({
              'itemId': null,
              'requested': settings.encoder,
              'failed': 'fake_h264',
              'used': 'x264',
              'stage': 'init',
              'reasonCode': 'init_failed',
              'restartedFromFl': 0,
            }),
          ),
        );
      }
      if (progress >= 1) {
        _runningExport = null;
        _completeTask(id, {
          'path': outputPath,
          'bytes': frames * 4000,
          'durationFl': durationFl,
          'elapsedMs': elapsed,
          'encoder': {
            'requested': settings.encoder,
            'used': options.simulateEncoderFallback ? 'x264' : 'fake_h264',
            'fallback': options.simulateEncoderFallback,
            if (options.simulateEncoderFallback) ...{
              'failed': 'fake_h264',
              'fallbackStage': 'init',
              'fallbackReason': 'init_failed',
            },
          },
        });
        return;
      }
      // ETA only after 5% (F-023).
      final eta = progress < 0.05 ? -1 : (elapsed / progress - elapsed).round();
      _emit(
        EngineEvent(
          type: EngineEventType.taskProgress,
          taskId: id,
          progress: progress.toDouble(),
          etaMs: eta,
          json: jsonEncode({
            'frame': (frames * progress).floor(),
            'frames': frames,
          }),
        ),
      );
      _taskTimers[id] = Timer(options.progressInterval, tick);
    }

    _taskTimers[id] = Timer(options.progressInterval, tick);
    return task;
  }

  // ---------------------------------------------------------------- commands

  static String _labelOf(String cmd) => cmd;

  void _validateName(String name) {
    final n = name.trim();
    if (n.isEmpty || n.length > 100) {
      throw const EngineException(AcError.invalidArgument, 'name_length');
    }
  }

  static List<JsonMap> _tracks(JsonMap doc) =>
      (doc['tracks'] as List).cast<JsonMap>();

  static int _durOf(JsonMap clip) => fakeDurOf(clip);

  static int _endOf(JsonMap clip) => (clip['startFl'] as int) + _durOf(clip);

  static (JsonMap, JsonMap)? _findClip(JsonMap doc, String clipId) {
    for (final t in _tracks(doc)) {
      for (final c in (t['items'] as List).cast<JsonMap>()) {
        if (c['id'] == clipId) return (t, c);
      }
    }
    return null;
  }

  static void _ripple(JsonMap track) {
    if (track['type'] != 'main') return;
    var t = 0;
    for (final c in (track['items'] as List).cast<JsonMap>()) {
      c['startFl'] = t;
      t += _durOf(c);
    }
  }

  JsonMap _media(JsonMap doc, String mediaId) {
    for (final m in (doc['media'] as List).cast<JsonMap>()) {
      if (m['id'] == mediaId) return m;
    }
    throw const EngineException(AcError.notFound, 'media_not_found');
  }

  JsonMap _track(JsonMap doc, String trackId) {
    for (final t in _tracks(doc)) {
      if (t['id'] == trackId) return t;
    }
    throw const EngineException(AcError.notFound, 'track_not_found');
  }

  static T _arg<T>(JsonMap cmd, String key) {
    final v = cmd[key];
    if (v is! T) {
      throw EngineException(AcError.invalidArgument, 'bad_arg:$key');
    }
    return v;
  }

  static final int _minClipFl = Flicks.fromSeconds(0.1);
  static final int _imageDefaultFl = Flicks.fromSeconds(3);

  void _apply(JsonMap doc, String cmd, JsonMap a, _Change ch) {
    switch (cmd) {
      case 'project.set_name':
        final name = _arg<String>(a, 'name');
        _validateName(name);
        doc['name'] = name.trim();
        ch.changed.add(doc['id'] as String);
      case 'project.set_aspect':
        final aspect = ProjectAspect.tryParse(a['aspect'] as String?);
        if (aspect == null) {
          throw const EngineException(AcError.invalidArgument, 'bad_aspect');
        }
        final s = (doc['settings'] as Map).cast<String, Object?>();
        s['aspect'] = aspect.wire;
        s['canvas'] = [aspect.canvasWidth, aspect.canvasHeight];
        ch.changed.add(doc['id'] as String);
      case 'project.set_creator':
        final id = a['creatorId'];
        if (id != null && (id is! String || id.isEmpty || id.length > 200)) {
          throw const EngineException(AcError.invalidArgument, 'bad_creator');
        }
        if (id == null) {
          doc.remove('creatorId');
        } else {
          doc['creatorId'] = id;
        }
        ch.changed.add(doc['id'] as String);
      case 'project.set_fps':
        final fps = FrameRate.fromJson(a['fps']);
        if (fps.num <= 0 || fps.den <= 0) {
          throw const EngineException(AcError.invalidArgument, 'bad_fps');
        }
        (doc['settings'] as Map)['fps'] = fps.toJson();
        ch.changed.add(doc['id'] as String);
      case 'media.add':
        final locator = _arg<String>(a, 'locator');
        final probe = _arg<Map>(a, 'probe').cast<String, Object?>();
        final fp = probe['fingerprint'];
        for (final m in (doc['media'] as List).cast<JsonMap>()) {
          if (m['fingerprint'] == fp) {
            // Same content already in the project: reuse (F-002 6, m6).
            ch.noop = true;
            ch.result
              ..['mediaId'] = m['id']
              ..['existing'] = true;
            return;
          }
        }
        final id = _newId('m');
        final kind = probe['image'] != null
            ? 'image'
            : probe['video'] != null
            ? 'video'
            : 'audio';
        (doc['media'] as List).add({
          'id': id,
          'kind': kind,
          'locator': {
            'relative': null,
            'absolute': locator,
            'platformRef': null,
          },
          'fingerprint': fp,
          'probe': _deepCopy(probe),
          'status': 'online',
        });
        ch.created.add(id);
        ch.result
          ..['mediaId'] = id
          ..['existing'] = false;
        ch.structure = true;
      case 'media.relink':
        final media = _media(doc, _arg<String>(a, 'mediaId'));
        final was = FakePackages.nameOf(media);
        ch.result['truncatedClips'] = fakeRelink(doc, media, a, _ripple);
        packages.missing = {...packages.missing}..remove(was);
        ch.structure = true;
      case 'clip.insert':
        _insertClip(doc, a, ch);
      case 'clip.insert_many':
        final items = _arg<List>(a, 'items').cast<Map>();
        var at = a['atFl'] as int?;
        for (final item in items) {
          final args = item.cast<String, Object?>();
          if (at != null) args['atFl'] = at;
          final id = _insertClip(doc, args, ch);
          final (_, clip) = _findClip(doc, id)!;
          if (at != null) at = _endOf(clip);
        }
      case 'clip.move':
        _move(doc, a, ch);
      case 'clip.move_many':
        _moveMany(doc, a, ch);
      case 'clip.split':
        _split(doc, a, ch);
      case 'clip.trim':
        _trim(doc, a, ch);
      case 'clip.delete':
        final ids = _arg<List>(a, 'clipIds').cast<String>();
        for (final id in ids) {
          final found = _findClip(doc, id);
          if (found == null) {
            throw const EngineException(AcError.notFound, 'clip_not_found');
          }
          final (track, clip) = found;
          (track['items'] as List).remove(clip);
          ch.removed.add(id);
          ch.changed.add(track['id'] as String);
          _ripple(track);
        }
      case 'clip.duplicate':
        final found = _findClip(doc, _arg<String>(a, 'clipId'));
        if (found == null) {
          throw const EngineException(AcError.notFound, 'clip_not_found');
        }
        final (track, clip) = found;
        final copy = _deepCopy(clip)..['id'] = _newId('c');
        for (final r in copy['muteRegions'] as List? ?? const []) {
          (r as Map).remove('musicClipId');
        }
        final items = track['items'] as List;
        if (track['type'] == 'main') {
          items.insert(items.indexOf(clip) + 1, copy);
          _ripple(track);
        } else {
          copy['startFl'] = _endOf(clip);
          items.add(copy);
        }
        ch.created.add(copy['id'] as String);
        ch.changed.add(track['id'] as String);
      case 'clip.set_volume':
        final v = _arg<num>(a, 'volume').toDouble();
        if (v < 0 || v > 4) {
          throw const EngineException(
            AcError.invalidArgument,
            'volume_out_of_range',
          );
        }
        _forClips(doc, a, ch, (c) => (c['audio'] as Map)['volume'] = v);
      case 'clip.set_transform':
        _forVisualClips(doc, a, ch, (c) {
          fakeRequireWhole(c);
          _setTransform(c, a);
        });
      case 'clip.set_fit':
        final fit = _arg<String>(a, 'fit');
        if (fit != 'fit' && fit != 'fill') {
          throw const EngineException(AcError.invalidArgument, 'bad_fit');
        }
        _forVisualClips(
          doc,
          a,
          ch,
          (c) => (c['transform'] as Map)['fit'] = fit,
        );
      case 'clip.set_crop':
        final rect = a['rect'];
        _forVisualClips(doc, a, ch, (c) {
          fakeRequireWhole(c);
          (c['transform'] as Map)['crop'] = rect == null
              ? null
              : _checkCrop((rect as Map).cast<String, Object?>());
        });
      case 'clip.reset_transform':
        _forVisualClips(doc, a, ch, (c) {
          final t = c['transform'] as Map;
          t
            ..['x'] = 0.0
            ..['y'] = 0.0
            ..['scale'] = 1.0
            ..['rotationDeg'] = 0
            ..['flipH'] = false
            ..['flipV'] = false
            ..['crop'] = null;
        });
      case 'clip.apply_transform_to_track':
        _applyTransformToTrack(doc, a, ch);
      case 'clip.detach_audio':
        _detachAudio(doc, a, ch);
      case 'text.add':
        _textAdd(doc, a, ch);
      case 'text.update':
        _textUpdate(doc, a, ch);
      case _ when cmd.startsWith('captions.'):
        fakeCaptionCommand(doc, cmd, a, ch.result, newId: _newId);
        ch.structure = true;
      case 'layout.set':
        fakeLayoutSet(doc, a, ch.result, newId: _newId);
        ch.structure = true;
      case _ when cmd.startsWith('regions.'):
        ch.created.addAll(
          fakeRegionCommand(doc, cmd, a, ch.result, newId: _newId),
        );
        ch.structure = true;
      case _ when cmd.startsWith('subclip.'):
        fakeSubclipCommand(
          doc,
          cmd,
          a,
          ch.result,
          newId: _newId,
          addTitle: (content, start, dur) {
            final c = _Change();
            _textAdd(doc, {
              'content': content,
              'atFl': start,
              'durationFl': dur,
            }, c);
            ch.created.addAll(c.created);
            return c.created.single;
          },
          setTitle: (id, content) =>
              _textUpdate(doc, {'clipId': id, 'content': content}, ch),
        );
        if (cmd == 'subclip.autocut') {
          // The title of the format stands still (F-016 7).
          final title = ch.result['titleClipId'];
          if (title is String) _findClip(doc, title)?.$2.remove('motion');
        }
      case 'talkshow.build':
        if (!talkshow.available) {
          throw const EngineException(AcError.notImplemented, 'unknown_cmd');
        }
        fakeTalkshowBuild(
          talkshow,
          doc,
          a,
          ch.result,
          newId: _newId,
          addMedia: (m) {
            final c = _Change();
            _apply(doc, 'media.add', m, c);
            return c.result['mediaId']! as String;
          },
          addClip: (media, s, e) => _insertClip(doc, {
            'mediaId': media,
            'srcInFl': s,
            'srcOutFl': e,
          }, _Change()),
          addTitle: (content, start, dur) {
            final c = _Change();
            _textAdd(doc, {
              'content': content,
              'atFl': start,
              'durationFl': dur,
            }, c);
            return c.created.single;
          },
        );
        ch.structure = true;
      case 'text.set_motion' || 'text.apply_motion_to_track':
        ch.noop = !fakeMotionCommand(doc, cmd, a, ch.result);
        ch.structure = true;
      case 'clip.set_opacity' || 'clip.set_frame':
      case _ when cmd.startsWith('overlay.'):
        ch.noop = !fakeOverlayCommand(
          doc,
          cmd,
          a,
          ch.result,
          newId: _newId,
          created: ch.created,
        );
        ch.structure = true;
      case 'clip.set_speed':
      case 'clip.fit_duration':
      case 'clip.set_fade':
      case 'background.set':
        ch.noop = !fakeClipPropCommand(
          doc,
          cmd,
          a,
          ch.result,
          settle: (track, clip) {
            ch.changed.add(clip['id'] as String);
            if (track['type'] == 'main') return _ripple(track);
            final items = (track['items'] as List).cast<JsonMap>();
            final start = clip['startFl'] as int;
            items.remove(clip);
            // Longer than the room it had: another track.
            if (_overlaps(items, start, _endOf(clip))) {
              _placeOnSecondary(doc, track, clip, ch);
            } else {
              items
                ..add(clip)
                ..sort(
                  (x, y) =>
                      (x['startFl'] as int).compareTo(y['startFl'] as int),
                );
            }
          },
        );
      case 'music.auto_volume.apply':
      case _ when cmd.startsWith('clip.volume_kf.') || cmd.startsWith('scene.'):
        if (!autoVolume.available) {
          throw EngineException(AcError.notImplemented, 'fake:$cmd');
        }
        ch.noop = !fakeAutoVolumeCommand(doc, cmd, a, ch.result);
        ch.structure = true;
      case 'clip.set_role' || 'voice.add':
      case _ when cmd.startsWith('music.'):
        ch.created.addAll(
          fakeAudioCommand(
            doc,
            cmd,
            a,
            ch.result,
            newId: _newId,
            recording: (id) => _recordings.values
                .expand((l) => l)
                .where((r) => r.id == id)
                .firstOrNull,
          ),
        );
        ch.structure = true;
      case 'clip.set_muted':
        final m = _arg<bool>(a, 'muted');
        _forClips(doc, a, ch, (c) => (c['audio'] as Map)['muted'] = m);
      case 'track.set_muted':
      case 'track.set_hidden':
        final t = _track(doc, _arg<String>(a, 'trackId'));
        final key = cmd == 'track.set_muted' ? 'muted' : 'hidden';
        t[key] = a[key] ?? a['value'];
        ch.changed.add(t['id'] as String);
      default:
        throw EngineException(AcError.notImplemented, 'fake:$cmd');
    }
  }

  void _forClips(
    JsonMap doc,
    JsonMap a,
    _Change ch,
    void Function(JsonMap clip) f,
  ) {
    for (final id in _arg<List>(a, 'clipIds').cast<String>()) {
      final found = _findClip(doc, id);
      if (found == null) {
        throw const EngineException(AcError.notFound, 'clip_not_found');
      }
      f(found.$2);
      ch.changed.add(id);
    }
  }

  /// Runs [f] on `clipId` or every id in `clipIds`; audio clips have no
  /// picture (`not_visual`).
  void _forVisualClips(
    JsonMap doc,
    JsonMap a,
    _Change ch,
    void Function(JsonMap clip) f,
  ) {
    final ids = a['clipIds'] is List
        ? (a['clipIds'] as List).cast<String>()
        : [_arg<String>(a, 'clipId')];
    for (final id in ids) {
      final found = _findClip(doc, id);
      if (found == null) {
        throw const EngineException(AcError.notFound, 'clip_not_found');
      }
      final clip = found.$2;
      if (clip['type'] == 'audio' || clip['type'] == 'text') {
        throw const EngineException(AcError.invalidArgument, 'not_visual');
      }
      f(clip);
      ch.changed.add(id);
    }
  }

  static void _setTransform(JsonMap clip, JsonMap a) {
    final t = (clip['transform'] as Map).cast<String, Object?>();
    double? num_(String k) => (a[k] as num?)?.toDouble();
    final scale = num_('scale');
    if (scale != null) {
      if (scale < 0.1 - 1e-9 || scale > 5 + 1e-9) {
        throw const EngineException(
          AcError.invalidArgument,
          'scale_out_of_range',
        );
      }
      t['scale'] = scale;
    }
    final rot = num_('rotationDeg');
    if (rot != null) {
      if (rot < -360 || rot > 360) {
        throw const EngineException(
          AcError.invalidArgument,
          'rotation_out_of_range',
        );
      }
      t['rotationDeg'] = rot;
    }
    for (final k in const ['x', 'y']) {
      final v = num_(k);
      if (v == null) continue;
      if (v.abs() > 10) {
        throw const EngineException(
          AcError.invalidArgument,
          'position_out_of_range',
        );
      }
      t[k] = v;
    }
    for (final k in const ['flipH', 'flipV']) {
      if (a[k] is bool) t[k] = a[k];
    }
    (clip['transform'] as Map).addAll(t);
  }

  /// Crop rect in source fractions; each side >= 5% (F-013 4).
  static JsonMap _checkCrop(JsonMap r) {
    final x = (r['x'] as num?)?.toDouble();
    final y = (r['y'] as num?)?.toDouble();
    final w = (r['w'] as num?)?.toDouble();
    final h = (r['h'] as num?)?.toDouble();
    if (x == null || y == null || w == null || h == null) {
      throw const EngineException(AcError.invalidArgument, 'bad_arg:rect');
    }
    if (w < 0.05 - 1e-9 || h < 0.05 - 1e-9) {
      throw const EngineException(AcError.invalidArgument, 'crop_too_small');
    }
    if (x < -1e-9 || y < -1e-9 || x + w > 1 + 1e-9 || y + h > 1 + 1e-9) {
      throw const EngineException(AcError.invalidArgument, 'crop_out_of_range');
    }
    return {'x': x, 'y': y, 'w': w, 'h': h};
  }

  void _applyTransformToTrack(JsonMap doc, JsonMap a, _Change ch) {
    final found = _findClip(doc, _arg<String>(a, 'fromClipId'));
    if (found == null) {
      throw const EngineException(AcError.notFound, 'clip_not_found');
    }
    final (track, from) = found;
    if (from['type'] == 'audio') {
      throw const EngineException(AcError.invalidArgument, 'not_visual');
    }
    final src = from['transform'] as Map;
    final updated = <String>[];
    for (final c in (track['items'] as List).cast<JsonMap>()) {
      if (c['type'] == 'audio' || identical(c, from)) continue;
      final t = c['transform'] as Map;
      // Position/scale/rotation/flip only; crop is per clip (F-013 8).
      for (final k in const [
        'x',
        'y',
        'scale',
        'rotationDeg',
        'flipH',
        'flipV',
      ]) {
        t[k] = src[k];
      }
      ch.changed.add(c['id'] as String);
      updated.add(c['id'] as String);
    }
    // Same shape as the engine: ids of the clips that were changed.
    ch.result['updated'] = updated;
    if (updated.isEmpty) ch.noop = true;
  }

  void _detachAudio(JsonMap doc, JsonMap a, _Change ch) {
    final found = _findClip(doc, _arg<String>(a, 'clipId'));
    if (found == null) {
      throw const EngineException(AcError.notFound, 'clip_not_found');
    }
    final (_, clip) = found;
    final audio = clip['audio'] as Map;
    if (clip['type'] != 'video') {
      throw EngineException(
        AcError.invalidArgument,
        clip['detachedFrom'] != null ? 'already_detached' : 'no_audio',
      );
    }
    final media = _media(doc, clip['mediaId'] as String);
    if ((media['probe'] as Map)['audio'] == null) {
      throw const EngineException(AcError.invalidArgument, 'no_audio');
    }
    if (audio['detached'] == true) {
      throw const EngineException(AcError.invalidArgument, 'already_detached');
    }
    audio['detached'] = true;
    final id = _newId('c');
    final detached = <String, Object?>{
      'id': id,
      'type': 'audio',
      'mediaId': clip['mediaId'],
      'startFl': clip['startFl'],
      'srcInFl': clip['srcInFl'],
      'srcOutFl': clip['srcOutFl'],
      'speed': _deepCopy((clip['speed'] as Map).cast<String, Object?>()),
      'audio': {
        'volume': audio['volume'],
        'muted': audio['muted'],
        'detached': false,
        'fadeInFl': ?audio.remove('fadeInFl'),
        'fadeOutFl': ?audio.remove('fadeOutFl'),
      },
      'muteRegions': _deepCopy({'r': clip['muteRegions']})['r'],
      'detachedFrom': clip['id'],
    };
    clip['muteRegions'] = <Object?>[];
    _placeOnSecondary(doc, _audioTrack(doc, ch), detached, ch);
    ch.created.add(id);
    ch.changed.add(clip['id'] as String);
    ch.result['clipId'] = id;
  }

  /// First audio track, created when the project has none.
  JsonMap _audioTrack(JsonMap doc, _Change ch) => _tracks(doc).firstWhere(
    (t) => t['type'] == 'audio',
    orElse: () {
      final t = <String, Object?>{
        'id': _newId('t'),
        'type': 'audio',
        'items': <Object?>[],
      };
      (doc['tracks'] as List).add(t);
      ch.structure = true;
      return t;
    },
  );

  String _insertClip(JsonMap doc, JsonMap a, _Change ch) {
    final media = _media(doc, _arg<String>(a, 'mediaId'));
    final probe = (media['probe'] as Map).cast<String, Object?>();
    final mediaKind = media['kind'] as String;
    // `kind:"audio"` inserts the sound of a video on an audio track.
    final audioOnly = a['kind'] == 'audio';
    if (audioOnly && probe['audio'] == null) {
      throw const EngineException(AcError.invalidArgument, 'no_audio');
    }
    final clipKind = audioOnly ? 'audio' : mediaKind;
    final atFl = a['atFl'] as int?;
    if (atFl != null && atFl < 0) {
      throw const EngineException(AcError.invalidArgument, 'negative_time');
    }
    final srcDur = probe['durationFl'] as int;
    final int srcIn;
    final int srcOut;
    if (mediaKind == 'image') {
      final d = (a['durationFl'] as int?) ?? _imageDefaultFl;
      if (d < _minClipFl) {
        throw const EngineException(AcError.invalidArgument, 'clip_too_short');
      }
      srcIn = 0;
      srcOut = d;
    } else {
      srcIn = ((a['srcInFl'] as int?) ?? 0).clamp(0, srcDur);
      srcOut = ((a['srcOutFl'] as int?) ?? srcDur).clamp(srcIn, srcDur);
      if (srcOut - srcIn < _minClipFl) {
        throw const EngineException(AcError.invalidArgument, 'clip_too_short');
      }
    }

    JsonMap track;
    final trackId = a['trackId'] as String?;
    final trackType = a['trackType'] as String?;
    if (trackId != null) {
      track = _track(doc, trackId);
    } else if (clipKind == 'audio' || trackType == 'audio') {
      // Audio-only media goes to an audio track (engine-api.md 6.3).
      track = _audioTrack(doc, ch);
    } else if (trackType == 'overlay') {
      track = _tracks(doc).firstWhere(
        (t) => t['type'] == 'overlay',
        orElse: () {
          final t = <String, Object?>{
            'id': _newId('t'),
            'type': 'overlay',
            'items': <Object?>[],
          };
          final tracks = doc['tracks'] as List;
          tracks.insert(tracks.indexOf(_track(doc, 't_main')), t);
          ch.structure = true;
          return t;
        },
      );
    } else {
      track = _track(doc, 't_main');
    }
    if (!_trackAccepts(track['type'] as String, clipKind)) {
      throw const EngineException(
        AcError.invalidArgument,
        'track_type_mismatch',
      );
    }

    final id = _newId('c');
    final clip = <String, Object?>{
      'id': id,
      'type': clipKind,
      'mediaId': media['id'],
      'startFl': atFl ?? 0,
      'srcInFl': srcIn,
      'srcOutFl': srcOut,
      'speed': {'num': 10, 'den': 10, 'keepPitch': true},
      if (clipKind != 'audio')
        'transform': {
          'fit': 'fit',
          'x': 0.0,
          'y': 0.0,
          'scale': 1.0,
          'rotationDeg': 0,
          'flipH': false,
          'flipV': false,
          'crop': null,
        },
      'audio': {'volume': 1.0, 'muted': false, 'detached': false},
      'muteRegions': <Object?>[],
      'layout': null,
    };
    final items = (track['items'] as List).cast<JsonMap>();
    if (track['type'] == 'main') {
      // Missing atFl appends; otherwise the nearest boundary (midpoint
      // rule), then ripple.
      final index = atFl == null
          ? items.length
          : _mainInsertIndexAfter(items, atFl);
      items.insert(index, clip);
      _ripple(track);
      ch.changed.add(track['id'] as String);
    } else {
      if (atFl == null) {
        clip['startFl'] = items.isEmpty ? 0 : _endOf(items.last);
      }
      _placeOnSecondary(doc, track, clip, ch);
    }
    ch.created.add(id);
    return id;
  }

  /// Insert index for a main-track drop at [atFl]: the boundary nearest
  /// to [atFl] inside the clip under it.
  static int _mainInsertIndexAfter(List<JsonMap> items, int atFl) {
    for (var i = 0; i < items.length; i++) {
      if (_endOf(items[i]) > atFl) {
        final c = items[i];
        final mid = (c['startFl'] as int) + _durOf(c) ~/ 2;
        return atFl <= mid ? i : i + 1;
      }
    }
    return items.length;
  }

  static bool _trackAccepts(String trackType, String clipKind) =>
      switch (trackType) {
        'main' || 'overlay' => clipKind != 'audio' && clipKind != 'text',
        'audio' => clipKind == 'audio',
        _ => clipKind == 'text',
      };

  /// Index in a main track where a clip dropped at [atFl] is inserted:
  /// before the first clip whose midpoint is at/after [atFl].
  static int _mainInsertIndex(List<JsonMap> items, int atFl) {
    for (var i = 0; i < items.length; i++) {
      final c = items[i];
      final mid = (c['startFl'] as int) + _durOf(c) ~/ 2;
      if (atFl <= mid) return i;
    }
    return items.length;
  }

  static bool _overlaps(List<JsonMap> items, int start, int end) =>
      items.any((c) => (c['startFl'] as int) < end && _endOf(c) > start);

  void _placeOnSecondary(
    JsonMap doc,
    JsonMap target,
    JsonMap clip,
    _Change ch,
  ) {
    var track = target;
    final start = clip['startFl'] as int;
    final items = (track['items'] as List).cast<JsonMap>();
    if (_overlaps(items, start, start + _durOf(clip))) {
      // No overlap on secondary tracks: create a new track (engine-api 6.3).
      final tracks = doc['tracks'] as List;
      track = <String, Object?>{
        'id': _newId('t'),
        'type': target['type'],
        'items': <Object?>[],
      };
      tracks.insert(tracks.indexOf(target) + 1, track);
      ch.structure = true;
    }
    final list = (track['items'] as List).cast<JsonMap>()..add(clip);
    list.sort((x, y) => (x['startFl'] as int).compareTo(y['startFl'] as int));
    ch.changed.add(track['id'] as String);
  }

  void _move(JsonMap doc, JsonMap a, _Change ch) {
    final found = _findClip(doc, _arg<String>(a, 'clipId'));
    if (found == null) {
      throw const EngineException(AcError.notFound, 'clip_not_found');
    }
    final (from, clip) = found;
    final target = _track(
      doc,
      (a['toTrackId'] as String?) ?? from['id'] as String,
    );
    if (!_trackAccepts(target['type'] as String, clip['type'] as String)) {
      throw const EngineException(
        AcError.invalidArgument,
        'track_type_mismatch',
      );
    }
    final atFl = max(0, _arg<int>(a, 'atFl'));
    (from['items'] as List).remove(clip);
    _ripple(from);
    ch.changed
      ..add(clip['id'] as String)
      ..add(from['id'] as String);
    if (target['type'] == 'main') {
      final items = (target['items'] as List).cast<JsonMap>();
      items.insert(_mainInsertIndex(items, atFl), clip);
      _ripple(target);
      ch.changed.add(target['id'] as String);
    } else {
      clip['startFl'] = atFl;
      _placeOnSecondary(doc, target, clip, ch);
    }
  }

  void _moveMany(JsonMap doc, JsonMap a, _Change ch) {
    final ids = _arg<List>(a, 'clipIds').cast<String>();
    var delta = _arg<int>(a, 'deltaFl');
    final trackDelta = a['trackDelta'] as int? ?? 0;
    final found = <(JsonMap, JsonMap)>[];
    for (final id in ids) {
      final f = _findClip(doc, id);
      if (f == null) {
        throw const EngineException(AcError.notFound, 'clip_not_found');
      }
      found.add(f);
    }
    // Keep relative spacing; never move before 0.
    final minStart = found
        .map((f) => f.$2['startFl'] as int)
        .fold<int>(1 << 62, min);
    if (minStart + delta < 0) delta = -minStart;
    found.sort(
      (x, y) => (x.$2['startFl'] as int).compareTo(y.$2['startFl'] as int),
    );
    final main = found.where((f) => f.$1['type'] == 'main').toList();
    if (main.isNotEmpty && trackDelta != 0) {
      // Only secondary-track clips change track (engine-api.md 6.3, BE-3).
      throw const EngineException(
        AcError.invalidArgument,
        'track_type_mismatch',
      );
    }
    if (main.isNotEmpty) {
      final track = main.first.$1;
      final items = (track['items'] as List).cast<JsonMap>();
      final targets = [
        for (final (_, c) in main) (c, (c['startFl'] as int) + delta),
      ];
      for (final (c, _) in targets) {
        items.remove(c);
      }
      _ripple(track);
      // Re-insert as one contiguous block at the first clip's target.
      final at = _mainInsertIndex(items, targets.first.$2);
      items.insertAll(at, [for (final (c, _) in targets) c]);
      _ripple(track);
      ch.changed.add(track['id'] as String);
    }
    final secondary = found.where((f) => f.$1['type'] != 'main').toList();
    // Remove all first so moved clips never collide with each other.
    for (final (track, clip) in secondary) {
      (track['items'] as List).remove(clip);
    }
    for (final (track, clip) in secondary) {
      var target = track;
      if (trackDelta != 0) {
        final same = _tracks(doc)
            .where((t) => t['type'] == track['type'])
            .toList();
        final index = same.indexOf(track) + trackDelta;
        if (index < 0 || index >= same.length) {
          // Past the last/first track of this type: a new track.
          target = <String, Object?>{
            'id': _newId('t'),
            'type': track['type'],
            'items': <Object?>[],
          };
          final tracks = doc['tracks'] as List;
          tracks.insert(
            index < 0
                ? tracks.indexOf(same.first)
                : tracks.indexOf(same.last) + 1,
            target,
          );
          ch.structure = true;
        } else {
          target = same[index];
        }
      }
      final items = (target['items'] as List).cast<JsonMap>();
      final start = (clip['startFl'] as int) + delta;
      if (_overlaps(items, start, start + _durOf(clip))) {
        throw const EngineException(AcError.invalidState, 'overlap');
      }
      clip['startFl'] = start;
      items
        ..add(clip)
        ..sort((x, y) => (x['startFl'] as int).compareTo(y['startFl'] as int));
      ch.changed
        ..add(track['id'] as String)
        ..add(target['id'] as String);
    }
    ch.changed.addAll(ids);
  }

  void _split(JsonMap doc, JsonMap a, _Change ch) {
    final atFl = _arg<int>(a, 'atFl');
    final clipId = a['clipId'] as String?;
    (JsonMap, JsonMap)? found;
    if (clipId != null) {
      found = _findClip(doc, clipId);
    } else {
      final main = _track(doc, 't_main');
      for (final c in (main['items'] as List).cast<JsonMap>()) {
        if ((c['startFl'] as int) < atFl && _endOf(c) > atFl) {
          found = (main, c);
          break;
        }
      }
    }
    if (found == null) {
      throw const EngineException(AcError.invalidArgument, 'no_clip_at_time');
    }
    final (track, clip) = found;
    final start = clip['startFl'] as int;
    if (atFl - start < _minClipFl || _endOf(clip) - atFl < _minClipFl) {
      throw const EngineException(AcError.invalidArgument, 'clip_too_short');
    }
    final srcCut = (clip['srcInFl'] as int) + fakeToSrc(clip, atFl - start);
    final right = _deepCopy(clip)
      ..['id'] = _newId('c')
      ..['startFl'] = atFl
      ..['srcInFl'] = srcCut;
    clip['srcOutFl'] = srcCut;
    // The cut itself stays seamless (F-021 7).
    (clip['audio'] as Map?)?.remove('fadeOutFl');
    (right['audio'] as Map?)?.remove('fadeInFl');
    fakeSplitMotion(clip, right);
    final items = track['items'] as List;
    items.insert(items.indexOf(clip) + 1, right);
    _ripple(track); // lengths are rounded each on its own
    ch.created.add(right['id'] as String);
    ch.changed
      ..add(clip['id'] as String)
      ..add(track['id'] as String);
  }

  void _trim(JsonMap doc, JsonMap a, _Change ch) {
    final found = _findClip(doc, _arg<String>(a, 'clipId'));
    if (found == null) {
      throw const EngineException(AcError.notFound, 'clip_not_found');
    }
    final (track, clip) = found;
    final edge = _arg<String>(a, 'edge');
    var delta = _arg<int>(a, 'deltaFl');
    if (clip['type'] == 'text') {
      _trimText(track, clip, edge, delta, ch);
      return;
    }
    final media = _media(doc, clip['mediaId'] as String);
    final srcDur =
        media['kind'] == 'image'
            // A looping song goes on for ever (F-018 10).
            ||
            clip['loop'] == true
        ? 1 << 52
        : ((media['probe'] as Map)['durationFl'] as int);
    final srcIn = clip['srcInFl'] as int;
    final srcOut = clip['srcOutFl'] as int;
    if (track['type'] != 'main') {
      // Such clips stay between their neighbours, and after the beginning.
      final (lo, hi) = _room(track, clip);
      final start = clip['startFl'] as int;
      final held = edge == 'start'
          ? max(delta, lo - start)
          : min(delta, hi - _endOf(clip));
      if (held != delta) {
        ch.result['clamped'] = edge == 'start' && lo == 0
            ? 'timeline_start'
            : 'neighbor';
        delta = held;
      }
    }
    switch (edge) {
      case 'start':
        // Positive delta moves the start later (shorter clip).
        final v = (srcIn + fakeToSrc(clip, delta)).clamp(
          0,
          srcOut - fakeToSrc(clip, _minClipFl),
        );
        clip['srcInFl'] = v;
        if (track['type'] != 'main') {
          clip['startFl'] =
              (clip['startFl'] as int) + fakeToLine(clip, v - srcIn);
        }
      case 'end':
        clip['srcOutFl'] = (srcOut + fakeToSrc(clip, delta)).clamp(
          srcIn + fakeToSrc(clip, _minClipFl),
          srcDur,
        );
      default:
        throw const EngineException(AcError.invalidArgument, 'bad_arg:edge');
    }
    _ripple(track);
    ch.changed
      ..add(clip['id'] as String)
      ..add(track['id'] as String);
  }

  /// Free time around [clip] on its track.
  static (int, int) _room(JsonMap track, JsonMap clip) {
    final start = clip['startFl'] as int;
    final end = _endOf(clip);
    var lo = 0;
    var hi = 1 << 52;
    for (final c in (track['items'] as List).cast<JsonMap>()) {
      if (identical(c, clip)) continue;
      if (_endOf(c) <= start) lo = max(lo, _endOf(c));
      if ((c['startFl'] as int) >= end) hi = min(hi, c['startFl'] as int);
    }
    return (lo, hi);
  }

  /// Text has no source: both edges are free up to the neighbours.
  void _trimText(
    JsonMap track,
    JsonMap clip,
    String edge,
    int delta,
    _Change ch,
  ) {
    final start = clip['startFl'] as int;
    final end = _endOf(clip);
    final (lo, hi) = _room(track, clip);
    var s = start;
    var e = end;
    if (edge == 'start') {
      s = (start + delta).clamp(lo, end - _minClipFl);
    } else {
      e = (end + delta).clamp(start + _minClipFl, hi);
    }
    clip
      ..['startFl'] = s
      ..['srcInFl'] = 0
      ..['srcOutFl'] = e - s;
    ch.changed
      ..add(clip['id'] as String)
      ..add(track['id'] as String);
  }

  // ---------------------------------------------------------------- helpers

  static JsonMap _deepCopy(Map map) =>
      (jsonDecode(jsonEncode(map)) as Map).cast<String, Object?>();

  static int _fnv1a(String s) {
    var h = 0x811c9dc5;
    for (final b in utf8.encode(s)) {
      h ^= b;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return h;
  }
}

class _OpenProject {
  _OpenProject({
    required this.dir,
    required this.doc,
    required this.autosaveDelay,
  });

  final String dir;
  final JsonMap doc;

  /// Export records of child clips (not undone).
  final JsonMap exports = {};
  Duration autosaveDelay;
  int revision = 1;
  bool dirty = false;
  Timer? autosave;
  final List<_HistoryStep> undo = [];
  final List<_HistoryStep> redo = [];
  _HistoryStep? transaction;
  int transactionRevision = 0;
}

class _HistoryStep {
  _HistoryStep(this.label, this.snapshot);
  final String label;
  final JsonMap snapshot;
}

class _Change {
  final Set<String> changed = {};
  final Set<String> removed = {};
  final List<String> created = [];
  bool structure = false;

  /// Valid command that changed nothing (`changed:false`, no undo step).
  bool noop = false;

  /// Command-specific result fields (`mediaId`, `existing`, `updated`...).
  final JsonMap result = {};
}
