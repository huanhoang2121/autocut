// Playback transport (F-007, engine-api.md 5.3): play/pause/rate on the
// editor's engine preview. The preview widget attaches its `ac_preview`;
// the transport bar and keys drive it. State follows
// AC_EVENT_PLAYBACK_STATE (PAUSED → BUFFERING → PLAYING).

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import 'editor_controller.dart';

class PlaybackUi {
  const PlaybackUi({
    this.available = false,
    this.state = PlaybackState.paused,
    this.rate = 1.0,
  });

  /// An engine preview is attached (false on the fake engine).
  final bool available;
  final PlaybackState state;
  final double rate;

  bool get playing => state.isActive;

  PlaybackUi copyWith({bool? available, PlaybackState? state, double? rate}) =>
      PlaybackUi(
        available: available ?? this.available,
        state: state ?? this.state,
        rate: rate ?? this.rate,
      );
}

class PlaybackController extends Notifier<PlaybackUi> {
  PlaybackController(this.projectFolder);

  final String projectFolder;
  EngineApi? _engine;
  int? _preview;
  StreamSubscription<EngineEvent>? _sub;

  @override
  PlaybackUi build() {
    ref.onDispose(() => _sub?.cancel());
    return const PlaybackUi();
  }

  /// A piece is being tried ([playRange]): the playhead stays where it is.
  bool _trying = false;
  static const _ended = EngineException(AcError.invalidState, 'ended');

  /// Called by the preview widget once its preview is live.
  void attach(EngineApi engine, int preview) {
    _sub?.cancel();
    _engine = engine;
    _preview = preview;
    _trying = false;
    _sub = engine.events
        .where((e) => e.type == EngineEventType.playbackState)
        .listen((e) {
          if (_preview != preview) return;
          if (_trying) {
            // Its own start and end are not playback to the app. The event
            // may be an old one: the engine knows.
            _trying = _call((e, p) {
              if (!e.previewState(p).isActive) throw _ended;
            });
            if (!_trying) _nextRange();
            return;
          }
          state = state.copyWith(state: PlaybackState.fromCode(e.valueI64));
        });
    try {
      if (state.rate != 1.0) engine.setPreviewRate(preview, state.rate);
      state = state.copyWith(
        available: true,
        state: engine.previewState(preview),
      );
    } on EngineException {
      state = state.copyWith(available: true);
    }
  }

  /// Before the preview is destroyed.
  void detach(int preview) {
    if (_preview != preview) return;
    _sub?.cancel();
    _sub = null;
    _engine = null;
    _preview = null;
    // Called from widget dispose: update the state outside the tree
    // finalization.
    scheduleMicrotask(() {
      if (ref.mounted) {
        state = state.copyWith(available: false, state: PlaybackState.paused);
      }
    });
  }

  /// The engine preview on screen, if any (recording runs it itself).
  int? get preview => _preview;

  bool _call(void Function(EngineApi e, int p) f) {
    final e = _engine, p = _preview;
    if (e == null || p == null) return false;
    try {
      f(e, p);
      return true;
    } on EngineException {
      return false;
    }
  }

  /// Plays a piece once, silently unless [mute] is off, and shows the frame
  /// at the playhead again (F-016). [then] is played after it. False = no
  /// engine preview, or an engine that cannot do it.
  bool playRange(int startFl, int endFl, {bool mute = true, (int, int)? then}) {
    pause();
    final back = _playhead;
    _then = null;
    if (back == null) return false;
    var done = false;
    _call((e, p) {
      done = e.playPreviewRange(
        p,
        startFl,
        endFl,
        returnToFl: back,
        mute: mute,
      );
    });
    if (done && then != null) _then = (then.$1, then.$2, mute, back);
    return _trying = done;
  }

  /// Second piece of [playRange]: start, end, mute, playhead back then.
  (int, int, bool, int)? _then;

  void _nextRange() {
    final next = _then;
    _then = null;
    // The playhead was moved meanwhile: the user is done listening.
    if (next == null || next.$4 != _playhead) return;
    playRange(next.$1, next.$2, mute: next.$3);
  }

  int? get _playhead =>
      ref.read(editorControllerProvider(projectFolder)).value?.playheadFl;

  void play() {
    _then = null;
    if (_trying) {
      // The engine is somewhere in the piece: play from the playhead.
      _trying = false;
      if (_playhead case final at?) _call((e, p) => e.seekPreview(p, at));
    }
    if (_call((e, p) => e.playPreview(p))) {
      // The event confirms; show the pause button at once.
      state = state.copyWith(state: PlaybackState.buffering);
    }
  }

  void pause() {
    if (!state.playing) return;
    if (_call((e, p) => e.pausePreview(p))) {
      state = state.copyWith(state: PlaybackState.paused);
    }
  }

  void toggle() => state.playing ? pause() : play();

  /// Frame step and jumps stop playback first (engine step does too, 5.3).
  void stopForStep() => pause();

  /// 0.25–4 (Q-F007-2 uses 0.5/1/1.5/2). Kept for the next preview too.
  void setRate(double rate) {
    final r = rate.clamp(0.25, 4.0).toDouble();
    _call((e, p) => e.setPreviewRate(p, r));
    state = state.copyWith(rate: r);
  }

  /// Engine playhead while playing (lock-free read), else null.
  int? position() {
    final e = _engine, p = _preview;
    if (e == null || p == null || _trying) return null;
    try {
      return e.previewPosition(p);
    } on EngineException {
      return null;
    }
  }
}

final playbackControllerProvider = NotifierProvider.autoDispose
    .family<PlaybackController, PlaybackUi, String>(PlaybackController.new);
