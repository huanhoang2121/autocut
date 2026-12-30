// Listening to a song of the library outside the project (F-018 6): one at a
// time, and never together with the project preview.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';

/// Id of the song being played, or null.
class AuditionController extends Notifier<String?> {
  static const _poll = Duration(milliseconds: 300);

  EngineApi? _engine;
  Timer? _timer;
  int _seq = 0;

  @override
  String? build() {
    ref.onDispose(() {
      _timer?.cancel();
      if (_playing) _engine?.stopAudition().ignore();
    });
    return null;
  }

  bool _playing = false;

  /// Throws [EngineException] when the file cannot be played.
  /// [onError] tells about a file that turns out later not to play.
  Future<void> play(
    String songId,
    String path, {
    int startFl = 0,
    void Function(EngineException e)? onError,
  }) async {
    final seq = ++_seq;
    final engine = await ref.read(engineProvider.future);
    _engine = engine;
    state = songId;
    _playing = true;
    try {
      await engine.playAudition(path, startFl: startFl);
    } on EngineException {
      if (seq == _seq && ref.mounted) stop();
      rethrow;
    }
    if (seq != _seq || !ref.mounted) return;
    _timer?.cancel();
    _timer = Timer.periodic(_poll, (_) {
      try {
        final s = engine.auditionState();
        if (s.error case final code?) {
          onError?.call(EngineException(AcError.invalidState, code));
        } else if (s.playing) {
          return;
        }
      } on EngineException {
        // The engine is gone.
      }
      stop();
    });
  }

  void stop() {
    // Its last listener went first; onDispose has stopped the sound.
    if (!ref.mounted) return;
    _seq++;
    _timer?.cancel();
    if (_playing) _engine?.stopAudition().ignore();
    _playing = false;
    if (state != null) state = null;
  }
}

final auditionProvider =
    NotifierProvider.autoDispose<AuditionController, String?>(
      AuditionController.new,
    );
