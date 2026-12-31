// Real engine over dart:ffi (engine/include/autocut_engine.h, ABI 0.6).
//
// - The library is shipped by packages/autocut_engine_native (Windows today).
// - Events: NativeCallable.listener wakeup -> drain ac_engine_poll_event on
//   the UI isolate, copy into EngineEvent, ac_event_dispose.
// - Strings returned through `char**` are copied and released with
//   ac_string_free; ac_last_error_message() is read right after a failure on
//   the same thread.
// - BLOCKING calls (engine create/destroy, project create/open/close/save,
//   duplicate, delete) run in a short-lived helper isolate (Isolate.run) so
//   the UI isolate never waits on disk I/O. Everything else is in-memory and
//   called directly.
// - Parts the engine does not implement yet (probe, thumbnails, export,
//   package) return AC_ERR_NOT_IMPLEMENTED from the engine itself; they are
//   surfaced as EngineException(notImplemented) like any other error.

import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

import 'engine_api.dart';
import 'ffi/ac_bindings.dart';

/// Where the engine library is loaded from. `AUTOCUT_ENGINE_LIB` (process
/// environment) overrides it, e.g. for host tests against
/// `engine/build/windows-msvc-debug/bin/autocut_engine.dll`.
String defaultEngineLibraryPath() {
  final env = Platform.environment['AUTOCUT_ENGINE_LIB'];
  if (env != null && env.isNotEmpty) return env;
  if (Platform.isWindows) return 'autocut_engine.dll';
  if (Platform.isMacOS) {
    return p.normalize(
      p.join(
        p.dirname(Platform.resolvedExecutable),
        '../Frameworks/autocut_engine.framework/autocut_engine',
      ),
    );
  }
  if (Platform.isIOS) {
    return 'autocut_engine.framework/autocut_engine';
  }
  return 'libautocut_engine.so';
}

/// Machine-readable reason from an engine error message such as
/// `clip_too_short: split point closer than 0.1 s to an edge`.
String? engineReasonOf(String message) {
  if (message.isEmpty) return null;
  final m = RegExp(r'^([a-z][a-z0-9_]*)(?::|$)').firstMatch(message);
  return m?.group(1) ?? message;
}

class FfiEngine implements EngineApi {
  FfiEngine({String? libraryPath})
    : _libraryPath = libraryPath ?? defaultEngineLibraryPath();

  final String _libraryPath;
  AcBindings? _bindings;
  AcEnginePtr _engine = nullptr;
  NativeCallable<AcWakeupNative>? _wakeup;
  Pointer<AcEvent> _eventBuf = nullptr;
  final _events = StreamController<EngineEvent>.broadcast();
  late final TaskTracker _tasks = TaskTracker(_events.stream);
  final Map<int, AcProjectPtr> _projects = {};
  int _nextHandle = 1;

  // ------------------------------------------------------------ plumbing

  AcBindings get _lib => _bindings ??= _load(_libraryPath);

  static AcBindings _load(String path) {
    _preloadFfmpeg(path);
    try {
      return AcBindings(DynamicLibrary.open(path));
    } on ArgumentError catch (e) {
      throw EngineException(
        AcError.notFound,
        'engine_library_not_found',
        '$path: $e',
      );
    }
  }

  /// Windows resolves a DLL's imports from the exe folder and PATH, not
  /// from the DLL's own folder. When the engine is loaded by absolute path
  /// (host tests, AUTOCUT_ENGINE_LIB) the FFmpeg DLLs beside it are loaded
  /// first, in dependency order, so the engine's imports bind to them. The
  /// app bundle has them next to the exe and needs nothing.
  static void _preloadFfmpeg(String enginePath) {
    if (!Platform.isWindows) return;
    final dir = File(enginePath).parent;
    if (!File(enginePath).isAbsolute || !dir.existsSync()) return;
    final files = dir.listSync().whereType<File>().toList();
    for (final name in const [
      'avutil',
      'swresample',
      'swscale',
      'avcodec',
      'avformat',
    ]) {
      for (final f in files) {
        final base = f.uri.pathSegments.last.toLowerCase();
        if (base.startsWith('$name-') && base.endsWith('.dll')) {
          try {
            DynamicLibrary.open(f.path);
          } on ArgumentError {
            // Missing dependency: the engine load reports the real error.
          }
        }
      }
    }
  }

  AcEnginePtr get _e {
    if (_engine == nullptr) {
      throw const EngineException(
        AcError.invalidState,
        'engine_not_initialized',
      );
    }
    return _engine;
  }

  AcProjectPtr _p(ProjectHandle h) =>
      _projects[h.id] ??
      (throw const EngineException(AcError.invalidArgument, 'unknown_project'));

  static EngineException _error(int rc, String message, [JsonMap? data]) =>
      EngineException(
        AcError.fromCode(rc),
        engineReasonOf(message),
        message.isEmpty ? null : message,
        data,
      );

  /// Throws for a non-OK result; reads the thread-local message first.
  void _check(int rc) {
    if (rc != 0) {
      throw _error(rc, _lib.ac_last_error_message().toDartString());
    }
  }

  String? _take(AcBindings b, Pointer<Pointer<Utf8>> out) {
    final s = out.value;
    if (s == nullptr) return null;
    final text = s.toDartString();
    b.ac_string_free(s);
    return text;
  }

  static JsonMap _decode(String? json) {
    if (json == null || json.isEmpty) return <String, Object?>{};
    final v = jsonDecode(json);
    // The only query answered with a bare list (engine-api.md 6.2).
    if (v is List) return {'media': v};
    return (v as Map).cast<String, Object?>();
  }

  /// Calls [f] with a `char**` and returns the decoded JSON it produced.
  JsonMap _json(int Function(Pointer<Pointer<Utf8>> out, Arena a) f) =>
      using((a) {
        final out = a<Pointer<Utf8>>()..value = nullptr;
        final rc = f(out, a);
        if (rc != 0) {
          final msg = _lib.ac_last_error_message().toDartString();
          // Some refusals come with numbers, e.g. `user_points_exist`.
          final data = _take(_lib, out);
          throw _error(
            rc,
            msg,
            data == null || data.isEmpty ? null : _decode(data),
          );
        }
        return _decode(_take(_lib, out));
      });

  // ------------------------------------------------------------ identity

  @override
  (int, int) get abiVersion {
    final v = _lib.ac_get_abi_version();
    return (v >> 16, v & 0xffff);
  }

  @override
  String get versionString => _lib.ac_get_version_string().toDartString();

  @override
  Stream<EngineEvent> get events => _events.stream;

  // ------------------------------------------------------------ lifecycle

  @override
  Future<void> initialize(EngineConfig config) async {
    if (_engine != nullptr) {
      throw const EngineException(AcError.invalidState, 'already_initialized');
    }
    final (major, _) = abiVersion; // loads the library (throws if missing)
    if (major != kExpectedAbiMajor) {
      throw const EngineException(AcError.abiMismatch, 'abi_major_mismatch');
    }
    final temp = '${config.cacheDir}${Platform.pathSeparator}tmp';
    Directory(config.appDataDir).createSync(recursive: true);
    Directory(temp).createSync(recursive: true);
    final level = switch (config.logLevel) {
      'error' => 0,
      'warn' => 1,
      'debug' => 3,
      'trace' => 4,
      _ => 2,
    };
    final lib = _libraryPath;
    final appData = config.appDataDir;
    final cache = config.cacheDir;
    final resources = config.resourcesDir;
    final (rc, address, msg) = await Isolate.run(
      () => _nativeCreateEngine(lib, appData, cache, temp, level, resources),
    );
    if (rc != 0) throw _error(rc, msg);
    _engine = Pointer.fromAddress(address);
    _eventBuf = calloc<AcEvent>();
    _wakeup = NativeCallable<AcWakeupNative>.listener((Pointer<Void> _) {
      _drainEvents();
    });
    _check(
      _lib.ac_engine_set_wakeup_callback(
        _engine,
        _wakeup!.nativeFunction,
        nullptr,
      ),
    );
    // Events queued before the callback was installed.
    _drainEvents();
  }

  void _drainEvents() {
    if (_engine == nullptr || _eventBuf == nullptr) return;
    final b = _lib;
    while (true) {
      final n = b.ac_engine_poll_event(_engine, _eventBuf);
      if (n <= 0) break;
      final e = _eventBuf.ref;
      final size = e.buffer.size;
      final event = EngineEvent(
        type: EngineEventType.fromCode(e.type),
        error: AcError.fromCode(e.error),
        taskId: e.taskId,
        progress: e.progress,
        etaMs: e.etaMs,
        valueI64: e.valueI64,
        value2I64: e.value2I64,
        objectId: e.objectId == nullptr ? null : e.objectId.toDartString(),
        json: e.json == nullptr ? null : e.json.toDartString(),
        buffer: e.buffer.data == nullptr || size == 0
            ? null
            : Uint8List.fromList(e.buffer.data.asTypedList(size)),
      );
      b.ac_event_dispose(_eventBuf);
      if (!_events.isClosed) _events.add(event);
    }
  }

  @override
  Future<void> dispose() async {
    if (_engine == nullptr) {
      await _events.close();
      return;
    }
    final engine = _engine;
    _lib.ac_engine_set_wakeup_callback(engine, nullptr, nullptr);
    // The microphone goes off before anything else.
    await _closeRecorders((_) => true);
    _engine = nullptr;
    _projects.clear();
    // Previews must go before their projects/engine (5: output → preview →
    // project → engine).
    final previews = _previews.values.map((p) => p.address).toList();
    _previews.clear();
    for (final p in previews) {
      final lib = _libraryPath;
      await Isolate.run(() => _nativeDestroyPreview(lib, p));
    }
    // Handles stay readable after destroy but must still be closed (8).
    for (final w in _waveforms.values) {
      _lib.ac_waveform_close(w);
    }
    _waveforms.clear();
    if (_bufCap > 0) {
      calloc.free(_peakBuf);
      calloc.free(_readyBuf);
      _bufCap = 0;
    }
    final lib = _libraryPath;
    final address = engine.address;
    // Closes projects still open and joins engine threads (BLOCKING).
    await Isolate.run(() => _nativeDestroyEngine(lib, address));
    _wakeup?.close();
    _wakeup = null;
    calloc.free(_eventBuf);
    _eventBuf = nullptr;
    await _tasks.dispose();
    await _events.close();
  }

  @override
  Future<void> setAppState(EngineAppState state) async =>
      _check(_lib.ac_engine_set_app_state(_e, state.code));

  JsonMap? _caps;

  /// The first call probes the OS encoders (~100–300 ms, engine-api 4.4):
  /// run off the UI isolate, then cached.
  @override
  Future<JsonMap> getCapabilities() async {
    final cached = _caps;
    if (cached != null) return cached;
    final lib = _libraryPath;
    final engine = _e.address;
    final (rc, json, msg) = await Isolate.run(
      () => _nativeCapabilities(lib, engine),
    );
    if (rc != 0) throw _error(rc, msg);
    return _caps = _decode(json);
  }

  // ------------------------------------------------------------ tasks

  @override
  Future<void> cancelTask(int taskId) async =>
      _check(_lib.ac_task_cancel(_e, taskId));

  @override
  Future<void> setTaskPriority(int taskId, TaskPriority priority) async =>
      _check(_lib.ac_task_set_priority(_e, taskId, priority.code));

  /// Starts a task through [start]; a synchronous failure (e.g.
  /// NOT_IMPLEMENTED) becomes a task whose result fails.
  EngineTask<T> _startTask<T>(
    int Function(Pointer<Uint64> out, Arena a) start,
    T Function(JsonMap? result) parse,
  ) {
    try {
      final id = using((a) {
        final out = a<Uint64>()..value = 0;
        _check(start(out, a));
        return out.value;
      });
      return _tasks.track<T>(id, parse);
    } on EngineException catch (e) {
      return EngineTask<T>(
        id: 0,
        progress: const Stream.empty(),
        result: Future<T>.error(e),
      );
    }
  }

  // ------------------------------------------------------------ media

  @override
  EngineTask<ProbeResult> probe(String locator) => _startTask(
    (out, a) =>
        _lib.ac_media_probe_start(_e, locator.toNativeUtf8(allocator: a), out),
    (json) => ProbeResult(json ?? const {}),
  );

  @override
  EngineTask<void> thumbnails(ThumbnailRequest request) => _startTask((out, a) {
    final times = a<Int64>(request.timesFl.length);
    for (var i = 0; i < request.timesFl.length; i++) {
      times[i] = request.timesFl[i];
    }
    final req = a<AcThumbnailRequest>();
    req.ref
      ..structSize = sizeOf<AcThumbnailRequest>()
      ..locator = request.locator.toNativeUtf8(allocator: a)
      ..times = times
      ..timeCount = request.timesFl.length
      ..maxWidth = request.maxWidth
      ..maxHeight = request.maxHeight
      ..pixelFormat = 0
      ..accurate = request.accurate ? 1 : 0;
    return _lib.ac_thumbnails_start(_e, req, out);
  }, (_) {});

  // ------------------------------------------------------------ text, fonts

  AcTextBindings? _textBindings;

  AcTextBindings get _tx {
    final b = _textBindings;
    if (b != null) return b;
    _lib; // loads FFmpeg + the engine first
    try {
      return _textBindings = AcTextBindings(DynamicLibrary.open(_libraryPath));
    } on ArgumentError {
      // Engine older than ABI 0.6.
      throw const EngineException(AcError.notImplemented, 'not_implemented');
    }
  }

  @override
  EngineTask<List<FontFamilyInfo>> listFonts({bool system = false}) =>
      _startTask(
        (out, _) => _tx.ac_font_list_start(
          _e,
          system ? acFontListSystem | acFontListRescan : 0,
          out,
        ),
        FontFamilyInfo.listFromJson,
      );

  @override
  Future<TextLayoutInfo> measureText(JsonMap text) async =>
      TextLayoutInfo.fromJson(
        _json(
          (out, a) => _tx.ac_text_measure(
            _e,
            jsonEncode(text).toNativeUtf8(allocator: a),
            out,
          ),
        ),
      );

  // ------------------------------------------------------------ speech

  AcAsrBindings? _asrBindings;

  AcAsrBindings get _asr {
    final b = _asrBindings;
    if (b != null) return b;
    _lib; // loads FFmpeg + the engine first
    try {
      return _asrBindings = AcAsrBindings(DynamicLibrary.open(_libraryPath));
    } on ArgumentError {
      // Engine older than ABI 0.7.
      throw const EngineException(AcError.notImplemented, 'not_implemented');
    }
  }

  @override
  EngineTask<JsonMap> startAsr(ProjectHandle project, JsonMap scope) {
    final ptr = _p(project);
    return _startTask(
      (out, a) => _asr.ac_asr_start(
        ptr,
        jsonEncode(scope).toNativeUtf8(allocator: a),
        out,
      ),
      (json) => json ?? const {},
    );
  }

  @override
  Future<JsonMap> asrInfo({bool clearCache = false}) async =>
      _json((out, _) => _asr.ac_asr_info(_e, clearCache ? 1 : 0, out));

  AcProfanityBindings? _profanityBindings;

  AcProfanityBindings get _pf {
    _lib; // loads FFmpeg + the engine first
    return _profanityBindings ??= AcProfanityBindings(
      DynamicLibrary.open(_libraryPath),
    );
  }

  @override
  Future<JsonMap> matchProfanity({List<JsonMap>? words, JsonMap? list}) async =>
      _json(
        (out, a) => _pf.ac_profanity_match(
          _e,
          words == null
              ? nullptr
              : jsonEncode(words).toNativeUtf8(allocator: a),
          list == null ? nullptr : jsonEncode(list).toNativeUtf8(allocator: a),
          out,
        ),
      );

  @override
  EngineTask<JsonMap> findWordBounds(
    ProjectHandle project,
    String clipId,
    int timelineFl, {
    JsonMap? params,
  }) {
    final ptr = _p(project);
    return _startTask(
      (out, a) => _pf.ac_audio_find_word_bounds_start(
        ptr,
        clipId.toNativeUtf8(allocator: a),
        timelineFl,
        params == null
            ? nullptr
            : jsonEncode(params).toNativeUtf8(allocator: a),
        out,
      ),
      (json) => json ?? const {},
    );
  }

  // ------------------------------------------------------------ sound

  /// Loads a group of functions; older engines do not have it.
  T _optional<T>(T Function(DynamicLibrary lib) load) {
    _lib; // loads FFmpeg + the engine first
    try {
      return load(DynamicLibrary.open(_libraryPath));
    } on ArgumentError {
      throw const EngineException(AcError.notImplemented, 'not_implemented');
    }
  }

  AcAuditionBindings? _auditionBindings;
  AcAuditionBindings get _au => _auditionBindings ??=
      _optional<AcAuditionBindings>(AcAuditionBindings.new);

  /// Opening a file takes a moment: off the UI isolate, one after another.
  /// The engine opens the file on a thread of its own.
  @override
  Future<void> playAudition(String locator, {int startFl = 0}) async => using(
    (a) => _check(
      _au.ac_audition_play(_e, locator.toNativeUtf8(allocator: a), startFl),
    ),
  );

  @override
  Future<void> stopAudition() async {
    if (_engine != nullptr) _au.ac_audition_stop(_engine);
  }

  @override
  AuditionState auditionState() =>
      AuditionState.fromJson(_json((out, _) => _au.ac_audition_get(_e, out)));

  /// Looked up once; null = this engine does not have it.
  late final AcExtractBindings? _extract = () {
    try {
      return _optional<AcExtractBindings>(AcExtractBindings.new);
    } on EngineException {
      return null;
    }
  }();

  @override
  bool get canExtractAudio => _extract != null;

  @override
  EngineTask<ExtractedAudio> extractAudio(AudioExtractRequest request) =>
      _startTask((out, a) {
        final x = _extract;
        if (x == null) {
          throw const EngineException(
            AcError.notImplemented,
            'not_implemented',
          );
        }
        return x.ac_audio_extract_start(
          _e,
          jsonEncode(request.toJson()).toNativeUtf8(allocator: a),
          out,
        );
      }, (json) => ExtractedAudio.fromJson(json ?? const {}));

  late final AcRemuxBindings? _remux = () {
    final (major, minor) = abiVersion;
    if (major == 0 && minor < 16) return null;
    try {
      return _optional<AcRemuxBindings>(AcRemuxBindings.new);
    } on EngineException {
      return null;
    }
  }();

  @override
  bool get canRemux => _remux != null;

  @override
  EngineTask<RemuxResult> remux(List<String> inputs, String outPath) =>
      _startTask((out, a) {
        final x = _remux;
        if (x == null) {
          throw const EngineException(
            AcError.notImplemented,
            'not_implemented',
          );
        }
        return x.ac_media_remux_start(
          _e,
          jsonEncode(inputs).toNativeUtf8(allocator: a),
          outPath.toNativeUtf8(allocator: a),
          out,
        );
      }, (json) => RemuxResult.fromJson(json ?? const {}));

  late final AcAutoVolumeBindings? _autoVolume = () {
    final (major, minor) = abiVersion;
    if (major == 0 && minor < 14) return null;
    try {
      return _optional<AcAutoVolumeBindings>(AcAutoVolumeBindings.new);
    } on EngineException {
      return null;
    }
  }();

  AcAutoVolumeBindings get _av =>
      _autoVolume ??
      (throw const EngineException(AcError.notImplemented, 'not_implemented'));

  @override
  bool get canAutoVolume => _autoVolume != null;

  @override
  EngineTask<JsonMap> analyzeMusicScenes(ProjectHandle project, String mode) {
    final ptr = _p(project);
    return _startTask(
      (out, a) => _av.ac_music_scene_analyze_start(
        ptr,
        jsonEncode({'mode': mode}).toNativeUtf8(allocator: a),
        out,
      ),
      (json) => json ?? const {},
    );
  }

  @override
  Float32List sampleVolume(
    ProjectHandle project,
    String clipId,
    int t0,
    int t1,
    int count,
  ) {
    final ptr = _p(project);
    return using((a) {
      final out = a<Float>(count);
      _check(
        _av.ac_clip_sample_volume_keyframes(
          ptr,
          clipId.toNativeUtf8(allocator: a),
          t0,
          t1,
          count,
          out,
        ),
      );
      return Float32List.fromList(out.asTypedList(count));
    });
  }

  // ------------------------------------------------------------ talkshow

  /// Null = this engine is older than 0.15.
  late final AcTalkshowBindings? _talkshow = () {
    final (major, minor) = abiVersion;
    if (major == 0 && minor < 15) return null;
    try {
      return _optional<AcTalkshowBindings>(AcTalkshowBindings.new);
    } on EngineException {
      return null;
    }
  }();

  AcTalkshowBindings get _ts =>
      _talkshow ??
      (throw const EngineException(AcError.notImplemented, 'not_implemented'));

  @override
  bool get canTalkshow => _talkshow != null;

  static List<JsonMap>? _names(List<TalkshowName> names) =>
      names.isEmpty ? null : [for (final n in names) n.toJson()];

  @override
  EngineTask<TalkshowAnalysis> analyzeTalkshow({
    required String locator,
    required String fingerprint,
    required int durationFl,
    List<TalkshowName> names = const [],
  }) => _startTask(
    (out, a) => _ts.ac_talkshow_analyze_start(
      _e,
      jsonEncode({
        'locator': locator,
        'fingerprint': fingerprint,
        'durationFl': durationFl,
        'names': ?_names(names),
      }).toNativeUtf8(allocator: a),
      out,
    ),
    (json) => TalkshowAnalysis.fromJson(json ?? const {}),
  );

  /// These read files or run the rules: off the UI isolate.
  Future<JsonMap> _talkshowCall(
    _TalkshowCall call, [
    String text = '',
    int count = 0,
  ]) async {
    _ts;
    final lib = _libraryPath;
    final engine = _e.address;
    final (rc, out) = await Isolate.run(
      () => _nativeTalkshow(lib, engine, call, text, count),
    );
    if (rc != 0) throw _error(rc, out);
    return _decode(out);
  }

  @override
  Future<TalkshowRules> talkshowDefaultRules() async =>
      TalkshowRules(await _talkshowCall(_TalkshowCall.defaultRules));

  @override
  Future<TalkshowResult> proposeTalkshow(
    String fingerprint, {
    TalkshowRules? rules,
    List<TalkshowName> names = const [],
  }) async => TalkshowResult.fromJson(
    await _talkshowCall(
      _TalkshowCall.propose,
      jsonEncode({
        'fingerprint': fingerprint,
        'rules': ?rules?.json,
        'names': ?_names(names),
      }),
    ),
  );

  @override
  Future<TalkshowWindow> talkshowWindow(
    String fingerprint,
    SourceSpan span,
  ) async => TalkshowWindow.fromJson(
    await _talkshowCall(
      _TalkshowCall.window,
      jsonEncode({'fingerprint': fingerprint, ...span.toJson()}),
    ),
    span,
  );

  @override
  Future<TalkshowOverview> talkshowOverview(
    String fingerprint,
    int count,
  ) async => TalkshowOverview.fromJson(
    await _talkshowCall(_TalkshowCall.overview, fingerprint, count),
  );

  @override
  Future<JsonMap> buildTalkshow(ProjectHandle project, JsonMap command) async {
    _ts;
    final lib = _libraryPath;
    final address = _p(project).address;
    final text = jsonEncode(command);
    final (rc, out) = await Isolate.run(
      () => _nativeExecute(lib, address, text),
    );
    if (rc != 0) throw _error(rc, out);
    return _decode(out);
  }

  AcRecorderBindings? _recorderBindings;
  AcRecorderBindings get _rc => _recorderBindings ??=
      _optional<AcRecorderBindings>(AcRecorderBindings.new);
  final Map<int, _Recorder> _recorders = {};
  int _nextRecorder = 1;

  _Recorder _r(int id) =>
      _recorders[id] ??
      (throw const EngineException(
        AcError.invalidArgument,
        'unknown_recorder',
      ));

  @override
  Future<AudioInputs> audioInputs() async {
    _rc;
    final lib = _libraryPath;
    final engine = _e.address;
    final (rc, text) = await Isolate.run(() => _nativeInputs(lib, engine));
    if (rc != 0) throw _error(rc, text);
    return AudioInputs.fromJson(_decode(text));
  }

  @override
  Future<int> openRecorder(
    ProjectHandle project, {
    String deviceId = '',
  }) async {
    _rc;
    final lib = _libraryPath;
    final address = _p(project).address;
    final config = jsonEncode({'deviceId': deviceId});
    final (rc, recorder, msg) = await Isolate.run(
      () => _nativeOpenRecorder(lib, address, config),
    );
    if (rc != 0) throw _error(rc, msg);
    final id = _nextRecorder++;
    final r = _Recorder(project.id, Pointer.fromAddress(recorder));
    if (_projects[project.id]?.address != address) {
      // The project was closed meanwhile.
      _rc.ac_recorder_close(r.ptr);
      throw const EngineException(AcError.invalidState, 'unknown_project');
    }
    _recorders[id] = r;
    return id;
  }

  @override
  Future<void> closeRecorder(int recorder) async {
    final r = _recorders.remove(recorder);
    if (r == null) return;
    // Never free it under a start or stop that still runs.
    await r.busy;
    _rc.ac_recorder_close(r.ptr);
  }

  Future<void> _closeRecorders(bool Function(_Recorder r) test) async {
    final ids = [
      for (final e in _recorders.entries)
        if (test(e.value)) e.key,
    ];
    for (final id in ids) {
      await closeRecorder(id);
    }
  }

  @override
  Future<void> startRecorder(
    int recorder, {
    int? preview,
    required int atFl,
    required int maxFl,
    bool playProject = false,
  }) => _onRecorder(recorder, 'start', () {
    final pv = preview == null ? 0 : _pr(preview).address;
    return (
      pv,
      jsonEncode({'atFl': atFl, 'playProject': playProject, 'maxFl': maxFl}),
    );
  });

  @override
  Future<Recording> stopRecorder(int recorder) async => Recording.fromJson(
    _decode(await _onRecorder(recorder, 'stop', () => (0, ''))),
  );

  Future<String> _onRecorder(
    int recorder,
    String call,
    (int, String) Function() args,
  ) async {
    final r = _r(recorder);
    final lib = _libraryPath;
    final address = r.ptr.address;
    final (preview, params) = args();
    final run = r.busy.then(
      (_) => Isolate.run(
        () => _nativeRecorderCall(lib, address, call, preview, params),
      ),
    );
    r.busy = run.then((_) {}, onError: (_) {});
    final (rc, text) = await run;
    if (rc != 0) throw _error(rc, text);
    return text;
  }

  @override
  RecorderStatus recorderStatus(int recorder) => using((a) {
    final s = a<AcRecorderStatus>()
      ..ref.structSize = sizeOf<AcRecorderStatus>();
    _check(_rc.ac_recorder_get(_r(recorder).ptr, s));
    return RecorderStatus(
      state: RecorderState.fromCode(s.ref.state),
      elapsedFl: s.ref.elapsed,
      peakDb: s.ref.peakDb,
      reason: RecordStop.fromCode(s.ref.reason),
    );
  });

  @override
  Future<List<Recording>> listRecordings(ProjectHandle project) async {
    _rc;
    final ptr = _p(project);
    // The only query that answers with a list.
    final text = using((a) {
      final out = a<Pointer<Utf8>>()..value = nullptr;
      _check(
        _lib.ac_project_get_json(
          ptr,
          'recordings'.toNativeUtf8(allocator: a),
          out,
        ),
      );
      return _take(_lib, out);
    });
    return [
      for (final r in jsonDecode(text ?? '[]') as List)
        Recording.fromJson(r as Map),
    ];
  }

  @override
  Future<void> discardRecording(
    ProjectHandle project,
    String recordingId,
  ) async {
    final ptr = _p(project);
    using(
      (a) => _check(
        _rc.ac_recording_discard(ptr, recordingId.toNativeUtf8(allocator: a)),
      ),
    );
  }

  // ------------------------------------------------------------ waveform

  final Map<int, AcWaveformPtr> _waveforms = {};
  int _nextWaveform = 1;
  Pointer<Uint16> _peakBuf = nullptr;
  Pointer<Uint8> _readyBuf = nullptr;
  int _bufCap = 0;

  AcWaveformPtr _w(int id) =>
      _waveforms[id] ??
      (throw const EngineException(
        AcError.invalidArgument,
        'unknown_waveform',
      ));

  @override
  Future<int> openWaveform(String locator) async {
    final lib = _libraryPath;
    final engine = _e.address;
    final (rc, address, msg) = await Isolate.run(
      () => _nativeOpenWaveform(lib, engine, locator),
    );
    if (rc != 0) throw _error(rc, msg);
    final id = _nextWaveform++;
    _waveforms[id] = Pointer.fromAddress(address);
    return id;
  }

  @override
  WaveformInfo waveformInfo(int waveform) => using((a) {
    final info = a<AcWaveformInfo>();
    info.ref.structSize = sizeOf<AcWaveformInfo>();
    _check(_lib.ac_waveform_get_info(_w(waveform), info));
    final i = info.ref;
    return WaveformInfo(
      sampleRate: i.sampleRate,
      levelCount: i.levelCount,
      baseSamplesPerBucket: i.baseSamplesPerBucket,
      bucketCountLevel0: i.bucketCountLevel0,
      durationFl: i.duration,
      readyFraction: i.readyFraction,
    );
  });

  @override
  void prioritizeWaveform(int waveform, int startFl, int endFl) =>
      _check(_lib.ac_waveform_prioritize(_w(waveform), startFl, endFl));

  @override
  void readWaveform(
    int waveform,
    int level,
    int first,
    int count,
    Uint16List peaks,
    Uint8List ready,
  ) {
    final w = _w(waveform);
    if (count <= 0) return;
    if (count > _bufCap) {
      if (_bufCap > 0) {
        calloc.free(_peakBuf);
        calloc.free(_readyBuf);
      }
      _bufCap = count < 4096 ? 4096 : count;
      _peakBuf = calloc<Uint16>(_bufCap);
      _readyBuf = calloc<Uint8>(_bufCap);
    }
    _check(_lib.ac_waveform_read(w, level, first, count, _peakBuf, _readyBuf));
    peaks.setRange(0, count, _peakBuf.asTypedList(count));
    ready.setRange(0, count, _readyBuf.asTypedList(count));
  }

  @override
  void closeWaveform(int waveform) {
    final w = _waveforms.remove(waveform);
    if (w != null) _lib.ac_waveform_close(w);
  }
  // ------------------------------------------------------------ preview

  AcPreviewBindings? _previewBindings;
  final Map<int, AcPreviewPtr> _previews = {};
  int _nextPreview = 1;

  AcPreviewBindings get _pv {
    final b = _previewBindings;
    if (b != null) return b;
    _lib; // loads FFmpeg + the engine first
    try {
      return _previewBindings = AcPreviewBindings(
        DynamicLibrary.open(_libraryPath),
      );
    } on ArgumentError {
      throw const EngineException(AcError.notImplemented, 'not_implemented');
    }
  }

  AcPreviewPtr _pr(int id) =>
      _previews[id] ??
      (throw const EngineException(AcError.invalidArgument, 'unknown_preview'));

  @override
  Future<int> createPreview(
    ProjectHandle project, {
    int maxWidth = 0,
    int maxHeight = 0,
    bool enableAudio = true,
  }) async {
    _pv;
    final lib = _libraryPath;
    final address = _p(project).address;
    final (rc, preview, msg) = await Isolate.run(
      () =>
          _nativeCreatePreview(lib, address, maxWidth, maxHeight, enableAudio),
    );
    if (rc != 0) throw _error(rc, msg);
    final id = _nextPreview++;
    _previews[id] = Pointer.fromAddress(preview);
    return id;
  }

  @override
  int previewAddress(int preview) => _pr(preview).address;

  @override
  void seekPreview(int preview, int timeFl, {bool scrub = false}) =>
      _check(_pv.ac_preview_seek(_pr(preview), timeFl, scrub ? 1 : 0));

  @override
  void stepPreview(int preview, int frames) =>
      _check(_pv.ac_preview_step(_pr(preview), frames));

  @override
  void playPreview(int preview) => _check(_pv.ac_preview_play(_pr(preview)));

  @override
  void pausePreview(int preview) => _check(_pv.ac_preview_pause(_pr(preview)));

  /// Looked up once; null = this engine does not have it.
  late final AcPreviewRangeBindings? _range = () {
    try {
      return _optional<AcPreviewRangeBindings>(AcPreviewRangeBindings.new);
    } on EngineException {
      return null;
    }
  }();

  @override
  bool playPreviewRange(
    int preview,
    int startFl,
    int endFl, {
    required int returnToFl,
    bool mute = false,
  }) {
    final p = _pr(preview);
    final range = _range;
    // Before ABI 0.10 a stub of this name took other arguments.
    if (range == null || abiVersion.$2 < 10) return false;
    _check(
      range.ac_preview_play_range(p, startFl, endFl, returnToFl, mute ? 1 : 0),
    );
    return true;
  }

  @override
  void setPreviewRate(int preview, double rate) =>
      _check(_pv.ac_preview_set_rate(_pr(preview), rate));

  @override
  PlaybackState previewState(int preview) =>
      PlaybackState.fromCode(_pv.ac_preview_get_state(_pr(preview)));

  @override
  int previewPosition(int preview) => _pv.ac_preview_get_position(_pr(preview));

  @override
  void setPreviewOutputCpu(int preview, int width, int height) => using((a) {
    final t = a<AcOutputTarget>()
      ..ref.structSize = sizeOf<AcOutputTarget>()
      ..ref.kind = AcOutputKind.cpuRgba
      ..ref.width = width
      ..ref.height = height
      ..ref.nativeWindow = nullptr
      ..ref.adapterLuid = 0;
    _check(_pv.ac_preview_set_output(_pr(preview), t));
  });

  @override
  Future<Uint8List> readPreviewPixels(
    int preview,
    int width,
    int height,
  ) async {
    // Short blocking GPU readback; fine on the calling isolate for tests and
    // the CPU fallback sizes.
    final p = _pr(preview);
    final size = width * height * 4;
    final buf = calloc<Uint8>(size);
    try {
      _check(_pv.ac_preview_read_pixels(p, buf, width * 4, width, height));
      return Uint8List.fromList(buf.asTypedList(size));
    } finally {
      calloc.free(buf);
    }
  }

  @override
  JsonMap previewStats(int preview) => using((a) {
    final st = a<AcPreviewStats>()..ref.structSize = sizeOf<AcPreviewStats>();
    _check(_pv.ac_preview_get_stats(_pr(preview), st));
    final r = st.ref;
    return {
      'framesPresented': r.framesPresented,
      'framesDropped': r.framesDropped,
      'renderMsP95': r.renderMsP95,
      'decodeMsP95': r.decodeMsP95,
      'hwDecodeActive': r.hwDecodeActive == 1,
      'fpsActual': r.fpsActual,
      'avOffsetMs': r.avOffsetMs,
    };
  });

  @override
  Future<void> destroyPreview(int preview) async {
    final p = _previews.remove(preview);
    if (p == null) return;
    final lib = _libraryPath;
    final address = p.address;
    await Isolate.run(() => _nativeDestroyPreview(lib, address));
  }

  // ------------------------------------------------------------ projects

  ProjectHandle _register(int address, String dir) {
    final h = ProjectHandle(_nextHandle++, dir);
    _projects[h.id] = Pointer.fromAddress(address);
    return h;
  }

  @override
  Future<ProjectHandle> createProject(
    String dir, {
    required String name,
    ProjectAspect aspect = ProjectAspect.portrait,
    FrameRate fps = const FrameRate.fps(30),
    String? creatorId,
  }) async {
    final init = jsonEncode({
      'name': name,
      'aspect': aspect.wire,
      'fps': fps.toJson(),
      'creatorId': ?creatorId,
    });
    final lib = _libraryPath;
    final engine = _e.address;
    final (rc, address, msg) = await Isolate.run(
      () => _nativeCreateProject(lib, engine, dir, init),
    );
    if (rc != 0) throw _error(rc, msg);
    return _register(address, dir);
  }

  @override
  Future<OpenProjectResult> openProject(String dir) async {
    final lib = _libraryPath;
    final engine = _e.address;
    final (rc, address, text) = await Isolate.run(
      () => _nativeOpenProject(lib, engine, dir),
    );
    if (rc != 0) throw _error(rc, text);
    final warnings = text.isEmpty ? null : jsonDecode(text);
    return OpenProjectResult(_register(address, dir), switch (warnings) {
      final List<Object?> l => l,
      final Map<String, Object?> m => (m['warnings'] as List?) ?? const [],
      _ => const [],
    });
  }

  @override
  Future<void> closeProject(ProjectHandle project) async {
    final ptr = _p(project);
    await _closeRecorders((r) => r.project == project.id);
    final lib = _libraryPath;
    final address = ptr.address;
    final (rc, msg) = await Isolate.run(
      () => _nativeProjectCall(lib, address, _ProjectCall.close),
    );
    // On failure (e.g. disk full) the handle stays valid (header).
    if (rc != 0) throw _error(rc, msg);
    _projects.remove(project.id);
  }

  @override
  Future<void> saveProjectNow(ProjectHandle project) async {
    final lib = _libraryPath;
    final address = _p(project).address;
    final (rc, msg) = await Isolate.run(
      () => _nativeProjectCall(lib, address, _ProjectCall.save),
    );
    if (rc != 0) throw _error(rc, msg);
  }

  @override
  Future<void> setAutosaveDelay(ProjectHandle project, Duration delay) async =>
      _check(
        _lib.ac_project_set_autosave_delay(_p(project), delay.inMilliseconds),
      );

  @override
  Future<JsonMap> readProjectSummary(String dir) async => _json(
    (out, a) =>
        _lib.ac_project_read_summary(_e, dir.toNativeUtf8(allocator: a), out),
  );

  @override
  Future<void> duplicateProject(
    String srcDir,
    String newDir,
    String newName,
  ) async {
    final lib = _libraryPath;
    final engine = _e.address;
    final (rc, msg) = await Isolate.run(
      () => _nativeDuplicate(lib, engine, srcDir, newDir, newName),
    );
    if (rc != 0) throw _error(rc, msg);
  }

  @override
  Future<void> deleteProject(
    String dir, {
    bool deleteOwnedMedia = false,
  }) async {
    final lib = _libraryPath;
    final engine = _e.address;
    final (rc, msg) = await Isolate.run(
      () => _nativeDelete(lib, engine, dir, deleteOwnedMedia),
    );
    if (rc != 0) throw _error(rc, msg);
  }

  // ------------------------------------------------------------ packages

  /// Null = this engine does not make packages. Older ones have the functions
  /// but only answer NOT_IMPLEMENTED.
  late final AcPackageBindings? _package = () {
    if (abiVersion.$2 < 12) return null;
    try {
      return _optional<AcPackageBindings>(AcPackageBindings.new);
    } on EngineException {
      return null;
    }
  }();

  AcPackageBindings get _pk =>
      _package ??
      (throw const EngineException(AcError.notImplemented, 'not_implemented'));

  @override
  bool get canPackage => _package != null;

  /// Room left free on the drive after an import (F-073 6).
  static const _reserveBytes = 1 << 30;

  @override
  EngineTask<PackageEstimate> estimatePackage(
    String projectDir, {
    String? destination,
  }) => _startTask(
    (out, a) => _pk.ac_package_export_estimate_start(
      _e,
      projectDir.toNativeUtf8(allocator: a),
      jsonEncode({'destination': destination, 'includeStems': false})
          .toNativeUtf8(allocator: a),
      out,
    ),
    (json) => PackageEstimate.fromJson(json ?? const {}),
  );

  @override
  EngineTask<PackageExportResult> exportPackage(
    String projectDir,
    PackageExportRequest request,
  ) => _startTask(
    (out, a) => _pk.ac_package_export_start(
      _e,
      projectDir.toNativeUtf8(allocator: a),
      jsonEncode(request.toJson()).toNativeUtf8(allocator: a),
      request.outputPath.toNativeUtf8(allocator: a),
      out,
    ),
    (json) => PackageExportResult.fromJson(json ?? const {}),
  );

  @override
  EngineTask<PackageInspection> inspectPackage(
    String locator, {
    required String projectsDir,
  }) => _startTask(
    (out, a) => _pk.ac_package_inspect_start(
      _e,
      locator.toNativeUtf8(allocator: a),
      jsonEncode({
        'projectsDir': projectsDir,
        'reserveBytes': _reserveBytes,
        'mediaStoreDir': null,
      }).toNativeUtf8(allocator: a),
      out,
    ),
    (json) => PackageInspection.fromJson(json ?? const {}),
  );

  @override
  EngineTask<PackageImportResult> importPackage(
    String locator, {
    required String projectsDir,
    String? name,
  }) => _startTask(
    (out, a) => _pk.ac_package_import_start(
      _e,
      locator.toNativeUtf8(allocator: a),
      jsonEncode({
        'projectsDir': projectsDir,
        'name': name,
        'reserveBytes': _reserveBytes,
        'mediaStoreDir': null,
        'onDamagedMedia': 'ask',
      }).toNativeUtf8(allocator: a),
      out,
    ),
    (json) => PackageImportResult.fromJson(json ?? const {}),
  );

  @override
  Future<PackageImportResult> finishPackageImport(
    String stagingId, {
    required bool accept,
  }) async {
    _pk;
    final lib = _libraryPath;
    final engine = _e.address;
    final (rc, text) = await Isolate.run(
      () => _nativeFinishImport(lib, engine, stagingId, accept),
    );
    if (rc != 0) throw _error(rc, text);
    return PackageImportResult.fromJson(_decode(text));
  }

  /// Reads every project here: off the UI isolate.
  @override
  Future<OwnedMedia> queryOwnedMedia(String dir) async {
    _pk;
    final lib = _libraryPath;
    final engine = _e.address;
    final (rc, text) = await Isolate.run(
      () => _nativeOwnedMedia(lib, engine, dir),
    );
    if (rc != 0) throw _error(rc, text);
    return OwnedMedia.fromJson(_decode(text));
  }

  // ------------------------------------------------------------ editing

  @override
  Future<JsonMap> execute(ProjectHandle project, JsonMap command) async {
    final ptr = _p(project);
    return _json(
      (out, a) => _lib.ac_project_execute(
        ptr,
        jsonEncode(command).toNativeUtf8(allocator: a),
        out,
      ),
    );
  }

  @override
  Future<void> beginTransaction(
    ProjectHandle project,
    String label, {
    bool coalesce = false,
  }) async {
    final ptr = _p(project);
    using(
      (a) => _check(
        _lib.ac_project_begin_transaction(
          ptr,
          label.toNativeUtf8(allocator: a),
          coalesce ? 1 : 0,
        ),
      ),
    );
  }

  @override
  Future<void> commitTransaction(ProjectHandle project) async =>
      _check(_lib.ac_project_commit_transaction(_p(project)));

  @override
  Future<void> rollbackTransaction(ProjectHandle project) async =>
      _check(_lib.ac_project_rollback_transaction(_p(project)));

  @override
  Future<void> undo(ProjectHandle project) async =>
      _check(_lib.ac_project_undo(_p(project)));

  @override
  Future<void> redo(ProjectHandle project) async =>
      _check(_lib.ac_project_redo(_p(project)));

  @override
  Future<JsonMap> getHistory(ProjectHandle project) async {
    final ptr = _p(project);
    return _json((out, _) => _lib.ac_project_get_history(ptr, out));
  }

  @override
  Future<int> getRevision(ProjectHandle project) async =>
      _lib.ac_project_get_revision(_p(project));

  @override
  Future<JsonMap> getJson(ProjectHandle project, String query) async {
    final ptr = _p(project);
    return _json(
      (out, a) =>
          _lib.ac_project_get_json(ptr, query.toNativeUtf8(allocator: a), out),
    );
  }

  // ------------------------------------------------------------ export

  @override
  Future<JsonMap> estimateExport(
    ProjectHandle project,
    ExportSettings settings,
  ) async {
    final ptr = _p(project);
    return _json(
      (out, a) => _lib.ac_export_estimate(
        ptr,
        jsonEncode(settings.toJson()).toNativeUtf8(allocator: a),
        out,
      ),
    );
  }

  @override
  EngineTask<JsonMap> startExport(
    ProjectHandle project,
    ExportSettings settings,
    String outputPath,
  ) {
    final ptr = _p(project);
    return _startTask(
      (out, a) => _lib.ac_export_start(
        ptr,
        jsonEncode(settings.toJson()).toNativeUtf8(allocator: a),
        outputPath.toNativeUtf8(allocator: a),
        out,
      ),
      (json) => json ?? const {},
    );
  }
}

class _Recorder {
  _Recorder(this.project, this.ptr);

  final int project;
  final Pointer<Void> ptr;

  /// Ends with the call that runs now; never fails.
  Future<void> busy = Future.value();
}

// --------------------------------------------------------------------------
// Helper-isolate entry points. They receive only sendable values (strings,
// ints) and re-open the already loaded library (same module, same engine).
// Each returns the result code plus the thread-local error message read on
// the same thread right after the call.

final Map<String, AcBindings> _isolateBindings = {};

AcBindings _bindingsIn(String path) =>
    _isolateBindings[path] ??= AcBindings(DynamicLibrary.open(path));

String _lastError(AcBindings b) => b.ac_last_error_message().toDartString();

(int, int, String) _nativeCreateEngine(
  String lib,
  String appData,
  String cache,
  String temp,
  int logLevel,
  String? resources,
) {
  final b = _bindingsIn(lib);
  return using((a) {
    final cfg = a<AcEngineConfig>();
    cfg.ref
      ..structSize = sizeOf<AcEngineConfig>()
      ..appDataDir = appData.toNativeUtf8(allocator: a)
      ..cacheDir = cache.toNativeUtf8(allocator: a)
      ..tempDir = temp.toNativeUtf8(allocator: a)
      ..cacheQuotaBytes = 0
      ..maxWorkerThreads = 0
      ..logLevel = logLevel
      ..logFn = nullptr
      ..logUserData = nullptr
      ..platformOpenFn = nullptr
      ..platformCloseFn = nullptr
      ..platformUserData = nullptr
      ..androidJavaVm = nullptr
      ..resourcesDir = resources == null
          ? nullptr
          : resources.toNativeUtf8(allocator: a);
    final out = a<AcEnginePtr>()..value = nullptr;
    final rc = b.ac_engine_create(cfg, out);
    return (rc, out.value.address, rc == 0 ? '' : _lastError(b));
  });
}

void _nativeDestroyEngine(String lib, int engine) =>
    _bindingsIn(lib).ac_engine_destroy(Pointer.fromAddress(engine));

(int, int, String) _nativeCreateProject(
  String lib,
  int engine,
  String dir,
  String init,
) {
  final b = _bindingsIn(lib);
  return using((a) {
    final out = a<AcProjectPtr>()..value = nullptr;
    final rc = b.ac_project_create(
      Pointer.fromAddress(engine),
      dir.toNativeUtf8(allocator: a),
      init.toNativeUtf8(allocator: a),
      out,
    );
    return (rc, out.value.address, rc == 0 ? '' : _lastError(b));
  });
}

/// Returns (rc, project address, warnings JSON or error message).
(int, int, String) _nativeOpenProject(String lib, int engine, String dir) {
  final b = _bindingsIn(lib);
  return using((a) {
    final out = a<AcProjectPtr>()..value = nullptr;
    final warnings = a<Pointer<Utf8>>()..value = nullptr;
    final rc = b.ac_project_open(
      Pointer.fromAddress(engine),
      dir.toNativeUtf8(allocator: a),
      out,
      warnings,
    );
    final msg = rc == 0 ? '' : _lastError(b);
    var text = '';
    if (warnings.value != nullptr) {
      text = warnings.value.toDartString();
      b.ac_string_free(warnings.value);
    }
    return (rc, out.value.address, rc == 0 ? text : msg);
  });
}

enum _ProjectCall { close, save }

(int, String) _nativeProjectCall(String lib, int project, _ProjectCall call) {
  final b = _bindingsIn(lib);
  final p = Pointer<Void>.fromAddress(project);
  final rc = switch (call) {
    _ProjectCall.close => b.ac_project_close(p),
    _ProjectCall.save => b.ac_project_save_now(p),
  };
  return (rc, rc == 0 ? '' : _lastError(b));
}

(int, String) _nativeDuplicate(
  String lib,
  int engine,
  String src,
  String dst,
  String name,
) {
  final b = _bindingsIn(lib);
  return using((a) {
    final rc = b.ac_project_duplicate(
      Pointer.fromAddress(engine),
      src.toNativeUtf8(allocator: a),
      dst.toNativeUtf8(allocator: a),
      name.toNativeUtf8(allocator: a),
    );
    return (rc, rc == 0 ? '' : _lastError(b));
  });
}

(int, String) _nativeDelete(String lib, int engine, String dir, bool owned) {
  final b = _bindingsIn(lib);
  return using((a) {
    final rc = b.ac_project_delete(
      Pointer.fromAddress(engine),
      dir.toNativeUtf8(allocator: a),
      owned ? 1 : 0,
    );
    return (rc, rc == 0 ? '' : _lastError(b));
  });
}

/// JSON on success, else the error message.
(int, String) _nativeFinishImport(
  String lib,
  int engine,
  String stagingId,
  bool accept,
) => _nativePackageJson(
  lib,
  (k, a, out) => k.ac_package_import_finish(
    Pointer.fromAddress(engine),
    stagingId.toNativeUtf8(allocator: a),
    accept ? 1 : 0,
    out,
  ),
);

(int, String) _nativeOwnedMedia(String lib, int engine, String dir) =>
    _nativePackageJson(
      lib,
      (k, a, out) => k.ac_project_query_owned_media(
        Pointer.fromAddress(engine),
        dir.toNativeUtf8(allocator: a),
        out,
      ),
    );

(int, String) _nativePackageJson(
  String lib,
  int Function(AcPackageBindings k, Arena a, Pointer<Pointer<Utf8>> out) call,
) {
  final b = _bindingsIn(lib);
  final k = AcPackageBindings(DynamicLibrary.open(lib));
  return using((a) {
    final out = a<Pointer<Utf8>>()..value = nullptr;
    final rc = call(k, a, out);
    if (rc != 0) return (rc, _lastError(b));
    final s = out.value;
    if (s == nullptr) return (rc, '');
    final text = s.toDartString();
    b.ac_string_free(s);
    return (rc, text);
  });
}

(int, int, String) _nativeOpenWaveform(String lib, int engine, String locator) {
  final b = _bindingsIn(lib);
  return using((a) {
    final out = a<AcWaveformPtr>()..value = nullptr;
    final rc = b.ac_waveform_open(
      Pointer.fromAddress(engine),
      locator.toNativeUtf8(allocator: a),
      out,
    );
    return (rc, out.value.address, rc == 0 ? '' : _lastError(b));
  });
}

(int, int, String) _nativeCreatePreview(
  String lib,
  int project,
  int maxWidth,
  int maxHeight,
  bool enableAudio,
) {
  final b = _bindingsIn(lib);
  final pv = AcPreviewBindings(DynamicLibrary.open(lib));
  return using((a) {
    final cfg = a<AcPreviewConfig>()
      ..ref.structSize = sizeOf<AcPreviewConfig>()
      ..ref.maxWidth = maxWidth
      ..ref.maxHeight = maxHeight
      ..ref.enableAudio = enableAudio ? 1 : 0;
    final out = a<AcPreviewPtr>()..value = nullptr;
    final rc = pv.ac_preview_create(Pointer.fromAddress(project), cfg, out);
    return (rc, out.value.address, rc == 0 ? '' : _lastError(b));
  });
}

void _nativeDestroyPreview(String lib, int preview) {
  AcPreviewBindings(DynamicLibrary.open(lib))
      .ac_preview_destroy(Pointer.fromAddress(preview));
}

(int, String?, String) _nativeCapabilities(String lib, int engine) {
  final b = _bindingsIn(lib);
  return using((a) {
    final out = a<Pointer<Utf8>>()..value = nullptr;
    final rc = b.ac_engine_get_capabilities(Pointer.fromAddress(engine), out);
    if (rc != 0) return (rc, null, _lastError(b));
    final s = out.value;
    if (s == nullptr) return (rc, null, '');
    final text = s.toDartString();
    b.ac_string_free(s);
    return (rc, text, '');
  });
}

(int, String) _textCall(
  AcBindings b,
  int Function(Arena a, Pointer<Pointer<Utf8>> out) f,
) => using((a) {
  final out = a<Pointer<Utf8>>()..value = nullptr;
  final rc = f(a, out);
  if (rc != 0) return (rc, _lastError(b));
  final s = out.value;
  if (s == nullptr) return (rc, '');
  final text = s.toDartString();
  b.ac_string_free(s);
  return (rc, text);
});

(int, String) _nativeInputs(String lib, int engine) {
  final b = _bindingsIn(lib);
  final r = AcRecorderBindings(DynamicLibrary.open(lib));
  return _textCall(
    b,
    (_, out) => r.ac_audio_inputs(Pointer.fromAddress(engine), out),
  );
}

(int, int, String) _nativeOpenRecorder(String lib, int project, String config) {
  final b = _bindingsIn(lib);
  final r = AcRecorderBindings(DynamicLibrary.open(lib));
  return using((a) {
    final out = a<Pointer<Void>>()..value = nullptr;
    final rc = r.ac_recorder_open(
      Pointer.fromAddress(project),
      config.toNativeUtf8(allocator: a),
      out,
    );
    return (rc, out.value.address, rc == 0 ? '' : _lastError(b));
  });
}

(int, String) _nativeRecorderCall(
  String lib,
  int recorder,
  String call,
  int preview,
  String params,
) {
  final b = _bindingsIn(lib);
  final r = AcRecorderBindings(DynamicLibrary.open(lib));
  final ptr = Pointer<Void>.fromAddress(recorder);
  return _textCall(
    b,
    (a, out) => call == 'start'
        ? r.ac_recorder_start(
            ptr,
            Pointer.fromAddress(preview),
            params.toNativeUtf8(allocator: a),
          )
        : r.ac_recorder_stop(ptr, out),
  );
}

enum _TalkshowCall { defaultRules, propose, window, overview }

(int, String) _nativeTalkshow(
  String lib,
  int engine,
  _TalkshowCall call,
  String text,
  int count,
) {
  final b = _bindingsIn(lib);
  final t = AcTalkshowBindings(DynamicLibrary.open(lib));
  final e = AcEnginePtr.fromAddress(engine);
  return _textCall(b, (a, out) {
    final p = text.toNativeUtf8(allocator: a);
    return switch (call) {
      _TalkshowCall.defaultRules => t.ac_talkshow_default_rules(e, out),
      _TalkshowCall.propose => t.ac_talkshow_propose(e, p, out),
      _TalkshowCall.window => t.ac_talkshow_window(e, p, out),
      _TalkshowCall.overview => t.ac_talkshow_overview(e, p, count, out),
    };
  });
}

(int, String) _nativeExecute(String lib, int project, String command) {
  final b = _bindingsIn(lib);
  return _textCall(
    b,
    (a, out) => b.ac_project_execute(
      AcProjectPtr.fromAddress(project),
      command.toNativeUtf8(allocator: a),
      out,
    ),
  );
}
