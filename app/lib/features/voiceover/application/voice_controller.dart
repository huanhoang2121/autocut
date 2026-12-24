// Recording a voiceover (F-020, m2-music-voice.md 4). The microphone is open
// only between [open] and [close], which follow the voiceover page; the
// project cannot be edited while counting down or recording.

import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/platform/app_paths.dart';
import '../../../core/platform/system_shell.dart';
import '../../../core/settings/prefs_store.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/playback_controller.dart';
import '../../editor/domain/timeline_model.dart';

enum VoicePhase {
  closed,
  opening,

  /// Microphone on, level shown.
  ready,
  counting,
  recording,

  /// Recording ended, its clip is being placed.
  saving,

  /// No microphone: see [VoiceState.problem].
  failed;

  /// The project cannot be edited.
  bool get locks => this == counting || this == recording || this == saving;
}

enum VoiceProblem { denied, noMic, busy, unsupported, other }

/// Told once after a recording.
enum VoiceNotice {
  tooShort,
  silent,
  maxLength,
  micLost,
  diskFull,
  writeError,
  interrupted,
}

/// The clip made last.
class VoiceTake {
  const VoiceTake({
    required this.recordingId,
    required this.clipId,
    required this.name,
    required this.atFl,
    required this.durationFl,
    required this.revision,
  });

  final String recordingId;
  final String clipId;
  final String name;
  final int atFl;
  final int durationFl;

  /// Project revision right after it was added.
  final int revision;
}

class VoiceState {
  const VoiceState({
    this.phase = VoicePhase.closed,
    this.problem,
    this.inputs = const [],
    this.deviceId = '',
    this.countIn = true,
    this.hearProject = false,
    this.countdown = 0,
    this.levelDb = silenceDb,
    this.peakDb = silenceDb,
    this.startFl = 0,
    this.elapsedFl = 0,
    this.take,
    this.notice,
    this.noticeAtFl = 0,
    this.lost = const [],
    this.freeBytes,
  });

  static const silenceDb = -60.0;
  static const tooLoudDb = -1.0;

  final VoicePhase phase;
  final VoiceProblem? problem;
  final List<AudioInput> inputs;

  /// '' = the default microphone of the system.
  final String deviceId;
  final bool countIn;
  final bool hearProject;

  /// Seconds left, 3 to 1.
  final int countdown;

  /// Level now, and the peak held for a moment (dBFS).
  final double levelDb;
  final double peakDb;

  /// Where the recording starts, and its length so far.
  final int startFl;
  final int elapsedFl;
  final VoiceTake? take;
  final VoiceNotice? notice;
  final int noticeAtFl;

  /// Recordings found in the project folder that are not on the timeline.
  final List<Recording> lost;

  /// Free space when the page was opened; null = unknown.
  final int? freeBytes;

  bool get tooLoud => peakDb >= tooLoudDb;

  AudioInput? get input =>
      inputs.where((i) => i.id == deviceId).firstOrNull ??
      inputs.where((i) => i.isDefault).firstOrNull ??
      inputs.firstOrNull;

  VoiceState copyWith({
    VoicePhase? phase,
    VoiceProblem? Function()? problem,
    List<AudioInput>? inputs,
    String? deviceId,
    bool? countIn,
    bool? hearProject,
    int? countdown,
    double? levelDb,
    double? peakDb,
    int? startFl,
    int? elapsedFl,
    VoiceTake? Function()? take,
    VoiceNotice? Function()? notice,
    int? noticeAtFl,
    List<Recording>? lost,
    int? Function()? freeBytes,
  }) => VoiceState(
    phase: phase ?? this.phase,
    problem: problem == null ? this.problem : problem(),
    inputs: inputs ?? this.inputs,
    deviceId: deviceId ?? this.deviceId,
    countIn: countIn ?? this.countIn,
    hearProject: hearProject ?? this.hearProject,
    countdown: countdown ?? this.countdown,
    levelDb: levelDb ?? this.levelDb,
    peakDb: peakDb ?? this.peakDb,
    startFl: startFl ?? this.startFl,
    elapsedFl: elapsedFl ?? this.elapsedFl,
    take: take == null ? this.take : take(),
    notice: notice == null ? this.notice : notice(),
    noticeAtFl: noticeAtFl ?? this.noticeAtFl,
    lost: lost ?? this.lost,
    freeBytes: freeBytes == null ? this.freeBytes : freeBytes(),
  );
}

class VoiceController extends Notifier<VoiceState> {
  VoiceController(this.projectFolder);

  static final int maxFl = Flicks.fromSeconds(60 * 60);
  static const maxTracks = 10;
  static const lowDiskBytes = 200 * 1024 * 1024;

  /// 48 kHz, 16 bit, mono.
  static const bytesPerMinute = 48000 * 2 * 60;
  static const _poll = Duration(milliseconds: 100);
  static const _hold = 10; // polls: one second
  static const _hearKey = 'voice.hearProject';
  static const _deviceKey = 'voice.device';

  final String projectFolder;

  /// Changes whenever the page opens or closes: late answers are dropped.
  int _session = 0;
  int? _recorder;
  EngineApi? _engine;
  Timer? _timer;
  Timer? _count;
  Timer? _look;
  int _sincePeak = 0;
  EditorController? _held;
  Future<void>? _finishing;

  /// The microphone goes on again after a recording.
  bool _reopen = true;

  Future<void>? _closing;

  /// Opening right now; answers of an older one come first.
  Future<void> _opening = Future.value();

  /// The engine took the start of this recording: its status counts.
  bool _started = false;

  /// Off because the app is not on screen.
  bool _away = false;

  @override
  VoiceState build() {
    ref.onDispose(() {
      _session++;
      _stopTimers();
      _release();
      _closeMic();
    });
    return const VoiceState();
  }

  EditorController get _editor =>
      ref.read(editorControllerProvider(projectFolder).notifier);
  EditorState? get _project =>
      ref.read(editorControllerProvider(projectFolder)).value;
  PlaybackController get _playback =>
      ref.read(playbackControllerProvider(projectFolder).notifier);

  void _stopTimers() {
    _timer?.cancel();
    _count?.cancel();
    _look?.cancel();
  }

  void _lock() => _held ??= _editor..holdForDrag();

  void _release() {
    _held?.releaseDrag();
    _held = null;
  }

  /// Off at once. The engine allows one open microphone: the next one waits
  /// for [_closing].
  void _closeMic() {
    _timer?.cancel();
    _started = false;
    final r = _recorder;
    _recorder = null;
    if (r != null) _close(_engine!, r);
  }

  void _close(EngineApi engine, int recorder) {
    final before = _closing;
    final now = engine
        .closeRecorder(recorder)
        .then<void>((_) {}, onError: (Object _) {});
    _closing = before == null ? now : Future.wait([before, now]);
  }

  // ---------------------------------------------------------------- page

  /// The page opened: microphone on.
  Future<void> open() async {
    if (state.phase != VoicePhase.closed) return;
    final prefs = await ref.read(prefsStoreProvider.future);
    if (!ref.mounted || state.phase != VoicePhase.closed) return;
    state = state.copyWith(
      hearProject: prefs.get<bool>(_hearKey) ?? false,
      deviceId: prefs.get<String>(_deviceKey) ?? '',
      take: () => null,
      notice: () => null,
      freeBytes: _freeBytes,
    );
    _playback.pause();
    await _openMic();
  }

  int? _freeBytes() {
    final paths = ref.read(appPathsProvider).value;
    return paths == null
        ? null
        : ref.read(systemShellProvider).freeBytes(paths.projectsDir);
  }

  Future<void> _openMic() async {
    final session = ++_session;
    _reopen = true;
    _away = false;
    _closeMic();
    _look?.cancel();
    final engine = _engine = _editor.engine;
    final handle = _editor.handle;
    state = state.copyWith(
      phase: VoicePhase.opening,
      problem: () => null,
      levelDb: VoiceState.silenceDb,
      peakDb: VoiceState.silenceDb,
    );
    try {
      final found = await engine.audioInputs();
      if (session != _session) return;
      final known = found.inputs.any((i) => i.id == state.deviceId);
      state = state.copyWith(inputs: found.inputs, deviceId: known ? null : '');
      if (found.access == MicAccess.denied) {
        throw const EngineException(AcError.io, 'mic_denied');
      }
      if (found.inputs.isEmpty) {
        throw const EngineException(AcError.notFound, 'no_mic');
      }
      final before = _opening;
      final turn = Completer<void>();
      _opening = turn.future;
      final int r;
      try {
        await before;
        await _closing;
        if (session != _session) return;
        r = await engine.openRecorder(handle, deviceId: state.deviceId);
        if (session != _session) {
          // Closed while it was opening: off again at once.
          _close(engine, r);
          return;
        }
      } finally {
        turn.complete();
      }
      _recorder = r;
      state = state.copyWith(phase: VoicePhase.ready);
      _timer = Timer.periodic(_poll, (_) => _onPoll());
    } on EngineException catch (e) {
      if (session != _session) return;
      _fail(e);
    }
  }

  void _fail(EngineException e) {
    final problem = switch (e.message) {
      'mic_denied' => VoiceProblem.denied,
      'no_mic' => VoiceProblem.noMic,
      'mic_busy' => VoiceProblem.busy,
      _ =>
        e.error == AcError.notImplemented
            ? VoiceProblem.unsupported
            : VoiceProblem.other,
    };
    state = state.copyWith(phase: VoicePhase.failed, problem: () => problem);
    // A microphone plugged in later works without another click.
    if (problem == VoiceProblem.noMic) {
      final session = _session;
      _look = Timer.periodic(const Duration(seconds: 2), (_) async {
        try {
          final now = await _engine!.audioInputs();
          if (session == _session && now.inputs.isNotEmpty) await _openMic();
        } on EngineException {
          // Asked again in a moment.
        }
      });
    }
  }

  Future<void> retry() async {
    if (state.phase == VoicePhase.failed) await _openMic();
  }

  /// The page closes, or the project: a recording is kept, the microphone
  /// goes off.
  Future<void> close() async {
    if (state.phase == VoicePhase.closed) return;
    _reopen = false;
    cancelCountdown();
    if (state.phase == VoicePhase.recording) await _finish();
    await _finishing;
    if (!ref.mounted) return;
    _session++;
    _stopTimers();
    _closeMic();
    state = state.copyWith(
      phase: VoicePhase.closed,
      problem: () => null,
      notice: () => null,
      take: () => null,
    );
  }

  /// The app left the screen: same as closing, but the page stays and goes on
  /// when the app is back.
  Future<void> onAppState(AppLifecycleState app) async {
    if (state.phase == VoicePhase.closed) return;
    switch (app) {
      case AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached:
        if (_away) return;
        _reopen = false;
        _away = true;
        cancelCountdown();
        if (state.phase == VoicePhase.recording) {
          await _finish(interrupted: true);
        }
        await _finishing;
        if (!ref.mounted || !_away || state.phase == VoicePhase.closed) return;
        _session++;
        _stopTimers();
        _closeMic();
        state = state.copyWith(phase: VoicePhase.opening);
      case AppLifecycleState.resumed:
        if (_away || state.problem == VoiceProblem.denied) {
          _away = false;
          await _finishing;
          if (!ref.mounted || state.phase == VoicePhase.closed) return;
          await _openMic();
        }
      case AppLifecycleState.inactive:
        break;
    }
  }

  // ------------------------------------------------------------- settings

  Future<void> selectDevice(String id) async {
    if (state.phase.locks || state.phase == VoicePhase.closed) return;
    state = state.copyWith(deviceId: id);
    (await ref.read(prefsStoreProvider.future)).set(_deviceKey, id);
    if (ref.mounted && state.phase != VoicePhase.closed) await _openMic();
  }

  void setCountIn(bool on) {
    if (!state.phase.locks) state = state.copyWith(countIn: on);
  }

  Future<void> setHearProject(bool on) async {
    if (state.phase.locks) return;
    state = state.copyWith(hearProject: on);
    (await ref.read(prefsStoreProvider.future)).set(_hearKey, on);
  }

  // ------------------------------------------------------------ recording

  /// Every audio track has a clip at the playhead and no track can be added.
  static bool tracksFull(EditorState s) {
    final audio = s.timeline.tracks.where((t) => t.kind == TrackKind.audio);
    return audio.length >= maxTracks &&
        audio.every((t) => t.clipAt(s.playheadFl) != null);
  }

  /// Shift+V.
  Future<void> toggle() async {
    switch (state.phase) {
      case VoicePhase.ready:
        record();
      case VoicePhase.counting:
        cancelCountdown();
      case VoicePhase.recording:
        await stop();
      default:
        break;
    }
  }

  void record() {
    final s = _project;
    if (state.phase != VoicePhase.ready || s == null || tracksFull(s)) return;
    _playback.pause();
    _lock();
    state = state.copyWith(
      startFl: s.playheadFl,
      elapsedFl: 0,
      notice: () => null,
    );
    if (!state.countIn) {
      unawaited(_start());
      return;
    }
    state = state.copyWith(phase: VoicePhase.counting, countdown: 3);
    _count = Timer.periodic(const Duration(seconds: 1), (t) {
      if (state.countdown > 1) {
        state = state.copyWith(countdown: state.countdown - 1);
      } else {
        t.cancel();
        unawaited(_start());
      }
    });
  }

  void cancelCountdown() {
    if (state.phase != VoicePhase.counting) return;
    _count?.cancel();
    _release();
    state = state.copyWith(phase: VoicePhase.ready);
  }

  Future<void> _start() async {
    final r = _recorder;
    final session = _session;
    if (r == null) {
      _release();
      return;
    }
    _started = false;
    // Shown (and locked) from the first sample on.
    state = state.copyWith(
      phase: VoicePhase.recording,
      peakDb: VoiceState.silenceDb,
    );
    try {
      await _engine!.startRecorder(
        r,
        preview: _playback.preview,
        atFl: state.startFl,
        maxFl: maxFl,
        playProject: state.hearProject,
      );
      if (session == _session) _started = true;
    } on EngineException catch (e) {
      if (session != _session) return;
      _release();
      _closeMic();
      _fail(e);
    }
  }

  void _onPoll() {
    final r = _recorder;
    if (r == null) return;
    final RecorderStatus s;
    try {
      s = _engine!.recorderStatus(r);
    } on EngineException {
      return;
    }
    final db = s.peakDb.clamp(VoiceState.silenceDb, 0.0);
    var peak = state.peakDb;
    if (db >= peak || ++_sincePeak >= _hold) {
      peak = db;
      _sincePeak = 0;
    }
    final recording = state.phase == VoicePhase.recording && _started;
    final elapsed = recording ? s.elapsedFl : state.elapsedFl;
    if (db != state.levelDb ||
        peak != state.peakDb ||
        elapsed != state.elapsedFl) {
      state = state.copyWith(levelDb: db, peakDb: peak, elapsedFl: elapsed);
    }
    if (recording) {
      _movePlayhead();
      if (s.state == RecorderState.stopped) unawaited(_finish());
      return;
    }
    if (state.phase == VoicePhase.ready &&
        s.state == RecorderState.stopped &&
        s.reason == RecordStop.micLost) {
      unawaited(_openMic()); // says what is wrong, or takes the next one
    }
  }

  /// With an engine preview the picture leads and the playhead follows it.
  void _movePlayhead() {
    if (_playback.preview != null) return;
    final end = _project?.timeline.mainEndFl ?? 0;
    final at = state.startFl + state.elapsedFl;
    _editor.setPlayhead(at < end || state.startFl >= end ? at : end);
  }

  Future<void> stop() async {
    if (state.phase == VoicePhase.recording) await _finish();
  }

  Future<void> _finish({bool interrupted = false}) =>
      _finishing ??= _save(interrupted).whenComplete(() => _finishing = null);

  Future<void> _save(bool interrupted) async {
    final r = _recorder;
    if (r == null) return;
    final at = state.startFl;
    final editor = _editor;
    final playback = _playback;
    state = state.copyWith(phase: VoicePhase.saving);
    Recording? made;
    VoiceNotice? notice;
    // The same microphone goes on for the next one, unless something broke.
    var again = true;
    try {
      made = await _engine!.stopRecorder(r);
      again = made.reason != RecordStop.micLost;
      notice = switch (made.reason) {
        RecordStop.maxLength => VoiceNotice.maxLength,
        RecordStop.micLost => VoiceNotice.micLost,
        RecordStop.diskFull => VoiceNotice.diskFull,
        RecordStop.writeError => VoiceNotice.writeError,
        RecordStop.user => interrupted ? VoiceNotice.interrupted : null,
      };
      if (notice == null &&
          made.peakDb != null &&
          made.peakDb! < VoiceState.silenceDb) {
        notice = VoiceNotice.silent;
      }
    } on EngineException catch (e) {
      if (e.message == 'too_short') {
        notice = VoiceNotice.tooShort;
      } else {
        again = false;
        if (e.message != 'not_recording') editor.reportError(e);
      }
    }
    // The engine moved its preview; put it back under our playhead.
    if (ref.mounted) playback.pause();
    _started = false;
    if (!again || !_reopen) _closeMic();
    _release();
    if (!ref.mounted) return;
    final take = made == null ? null : await _place(made);
    if (!ref.mounted) return;
    if (made == null) _editor.setPlayhead(at);
    if (made != null && take == null) await findLost();
    if (!ref.mounted) return;
    state = state.copyWith(
      take: () => take,
      notice: () => notice,
      noticeAtFl: made?.durationFl ?? 0,
      elapsedFl: 0,
    );
    if (!_reopen || state.phase != VoicePhase.saving) return;
    if (again) {
      state = state.copyWith(
        phase: VoicePhase.ready,
        peakDb: VoiceState.silenceDb,
      );
    } else {
      await _openMic();
    }
  }

  /// `voice.add`: one undo step.
  Future<VoiceTake?> _place(Recording r) async {
    final editor = _editor;
    final names = {
      for (final t in _project?.timeline.tracks ?? const <TimelineTrack>[])
        for (final c in t.clips) c.name,
    };
    final name = nameOf(names);
    final added = await editor.execute({
      'cmd': 'voice.add',
      'recordingId': r.id,
      'atFl': r.atFl,
      'name': name,
    });
    final id = added?['clipId'] as String?;
    if (id == null) return null;
    return VoiceTake(
      recordingId: r.id,
      clipId: id,
      name: name,
      atFl: r.atFl,
      durationFl: r.durationFl,
      revision: (added!['revision'] as num?)?.toInt() ?? -1,
    );
  }

  /// "Thu âm 1", "Thu âm 2"…: the first one not on the timeline. The page
  /// sets it, since it depends on the language.
  String Function(Set<String> taken) nameOf = (taken) {
    var n = 1;
    while (taken.any((t) => t == 'Voice $n' || t == 'Voice $n.wav')) {
      n++;
    }
    return 'Voice $n';
  };

  // ------------------------------------------------------------- afterwards

  void listen() {
    final t = state.take;
    if (t == null || state.phase.locks) return;
    _editor.setPlayhead(t.atFl);
    _playback.play();
  }

  /// "Bỏ và thu lại": the clip and its file go, the playhead returns.
  Future<void> redo() async {
    final t = state.take;
    if (t == null || state.phase.locks) return;
    state = state.copyWith(take: () => null, notice: () => null);
    _playback.pause();
    final editor = _editor;
    try {
      if (await editor.engine.getRevision(editor.handle) == t.revision) {
        await editor.undo();
        await editor.engine.discardRecording(editor.handle, t.recordingId);
      } else {
        // Something else was edited since: take only this clip out. The file
        // stays for undo.
        await editor.execute({
          'cmd': 'clip.delete',
          'clipIds': [t.clipId],
        });
      }
    } on EngineException catch (e) {
      editor.reportError(e);
    }
    if (ref.mounted) editor.setPlayhead(t.atFl);
  }

  /// Recordings left behind when the app ended unexpectedly.
  Future<void> findLost() async {
    try {
      final list = await _editor.engine.listRecordings(_editor.handle);
      if (ref.mounted) state = state.copyWith(lost: list);
    } on EngineException {
      // Engine without recording.
    }
  }

  Future<void> addLost(Recording r) async {
    final take = await _place(r);
    if (take == null || !ref.mounted) return;
    _editor.select({take.clipId});
    await findLost();
  }

  Future<void> dropLost(Recording r) async {
    try {
      await _editor.engine.discardRecording(_editor.handle, r.id);
    } on EngineException catch (e) {
      _editor.reportError(e);
    }
    if (ref.mounted) await findLost();
  }
}

final voiceProvider = NotifierProvider.autoDispose
    .family<VoiceController, VoiceState, String>(VoiceController.new);
