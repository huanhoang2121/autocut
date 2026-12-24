// Playback transport (F-007, engine-api.md 5.3): play/pause/rate on the
// editor's engine preview. The preview widget attaches its `ac_preview`;
// the transport bar and keys drive it. State follows
// AC_EVENT_PLAYBACK_STATE (PAUSED → BUFFERING → PLAYING).

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';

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

  /// Called by the preview widget once its preview is live.
  void attach(EngineApi engine, int preview) {
    _sub?.cancel();
    _engine = engine;
    _preview = preview;
    _sub = engine.events
        .where((e) => e.type == EngineEventType.playbackState)
        .listen((e) {
          if (_preview != preview) return;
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

  void play() {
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
    if (e == null || p == null) return null;
    try {
      return e.previewPosition(p);
    } on EngineException {
      return null;
    }
  }
}

final playbackControllerProvider = NotifierProvider.autoDispose
    .family<PlaybackController, PlaybackUi, String>(PlaybackController.new);
