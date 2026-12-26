// Picture and sound of the review (F-063 2): plays the hidden project of the
// live, which holds exactly what the open proposal would become, or the whole
// source. Positions are given in source time.
//
// Work on the project goes one after another: a build must not meet another
// one or the closing of the project. Teardown keeps the engine's order:
// texture → preview → project.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/engine/preview_texture.dart';
import '../../editor/presentation/preview/engine_preview_view.dart'
    show previewTextureChannelProvider;
import '../domain/review.dart';
import 'review_controller.dart';
import 'talkshow_controller.dart';

enum PlayerMode { highlight, source }

/// A piece of the hidden project: where it is and what of the source it shows.
class PlayedPiece {
  const PlayedPiece(this.lineFl, this.source);

  final int lineFl;
  final SourceSpan source;

  int get lineEndFl => lineFl + source.lengthFl;
}

int sourceAt(List<PlayedPiece> pieces, int lineFl) {
  for (final p in pieces) {
    if (lineFl < p.lineEndFl) {
      return p.source.startFl + (lineFl - p.lineFl).clamp(0, p.source.lengthFl);
    }
  }
  return pieces.lastOrNull?.source.endFl ?? 0;
}

/// A time that was cut out goes to what comes after it.
int lineAt(List<PlayedPiece> pieces, int sourceFl) {
  for (final p in pieces) {
    if (sourceFl < p.source.startFl) return p.lineFl;
    if (sourceFl < p.source.endFl) {
      return p.lineFl + sourceFl - p.source.startFl;
    }
  }
  return pieces.lastOrNull?.lineEndFl ?? 0;
}

@immutable
class PlayerState {
  const PlayerState({
    this.mode = PlayerMode.highlight,
    this.pieces = const [],
    this.playing = false,
    this.building = false,
    this.texture,
    this.simulated = false,
    this.error,
  });

  final PlayerMode mode;
  final List<PlayedPiece> pieces;
  final bool playing;
  final bool building;
  final PreviewTextureInfo? texture;

  /// No picture on this platform or engine: only the position moves.
  final bool simulated;
  final EngineException? error;

  int get lengthFl => pieces.lastOrNull?.lineEndFl ?? 0;

  /// Which piece is shown at [sourceFl], from 1.
  int pieceAt(int sourceFl) {
    final i = pieces.lastIndexWhere((p) => sourceFl >= p.source.startFl);
    return i < 0 ? 1 : i + 1;
  }

  PlayerState copyWith({
    PlayerMode? mode,
    List<PlayedPiece>? pieces,
    bool? playing,
    bool? building,
    PreviewTextureInfo? texture,
    bool? simulated,
    EngineException? Function()? error,
  }) => PlayerState(
    mode: mode ?? this.mode,
    pieces: pieces ?? this.pieces,
    playing: playing ?? this.playing,
    building: building ?? this.building,
    texture: texture ?? this.texture,
    simulated: simulated ?? this.simulated,
    error: error == null ? this.error : error(),
  );
}

class ReviewPlayer extends Notifier<PlayerState> {
  ReviewPlayer(this.id);

  final String id;

  EngineApi? _engine;
  ProjectHandle? _project;
  int? _preview;
  PreviewTextureInfo? _texture;
  late PreviewTextureChannel _channel;
  Future<void> _work = Future.value();
  Timer? _soon;
  Timer? _hearing;
  bool _gone = false;

  /// What the project holds now, to skip builds that change nothing.
  String? _shown;
  (int, int) _size = (540, 960);

  /// Position without a preview.
  double _simFl = 0;

  @override
  PlayerState build() {
    _channel = ref.read(previewTextureChannelProvider);
    ref.onDispose(() {
      _gone = true;
      _soon?.cancel();
      _hearing?.cancel();
      _work = _work.then((_) => _close());
      unawaited(_work);
    });
    return const PlayerState();
  }

  Future<void> _queue(Future<void> Function() f) => _work = _work.then((
    _,
  ) async {
    if (_gone) return;
    try {
      await f();
      if (!_gone && state.error != null) {
        state = state.copyWith(error: () => null);
      }
    } on EngineException catch (e) {
      if (!_gone) {
        state = state.copyWith(error: () => e, building: false, playing: false);
      }
    }
  });

  Future<ProjectHandle> _open() async {
    if (_project case final p?) return p;
    final engine = await ref.read(engineProvider.future);
    _engine = engine;
    final dir = ref
        .read(talkshowControllerProvider.notifier)
        .store
        .reviewDir(id);
    try {
      return _project = (await engine.openProject(dir)).handle;
    } on EngineException catch (e) {
      if (e.error == AcError.projectLocked) rethrow;
      // Nothing of the user is in it: made again when it is not usable.
      if (Directory(dir).existsSync()) await engine.deleteProject(dir);
      return _project = await engine.createProject(dir, name: 'review');
    }
  }

  /// Shows [clip] as it would be exported, or the whole source, at the
  /// playhead of the review.
  void show(PlayerMode mode, ReviewClip? clip) {
    _soon?.cancel();
    if (mode != state.mode) state = state.copyWith(mode: mode);
    // Dragging an edge asks many times a second.
    _soon = Timer(
      const Duration(milliseconds: 300),
      () => _queue(() => _build(mode, clip)),
    );
  }

  int get _playhead => ref.read(reviewControllerProvider(id)).playheadFl;

  Future<void> _build(PlayerMode mode, ReviewClip? clip) async {
    final sessions = ref.read(talkshowControllerProvider.notifier);
    final s = ref.read(talkshowControllerProvider)[id];
    if (s == null) return;
    if (mode == PlayerMode.highlight && clip == null) return;
    final command = mode == PlayerMode.source
        ? sessions.buildCommand(s, 'source', replace: true)
        : sessions.buildCommand(
            s,
            'highlight',
            replace: true,
            clips: [TalkshowController.clipJson(clip!)],
            captions: true,
          );
    final key = '$command';
    if (key == _shown) return seek(_playhead);
    pause();
    state = state.copyWith(building: true);
    final project = await _open();
    final engine = _engine!;
    await engine.buildTalkshow(project, command);
    _shown = key;
    final doc = await engine.getJson(project, 'project');
    if (_gone) return;
    state = state.copyWith(pieces: _piecesOf(doc), building: false, mode: mode);
    await _startPreview(engine, project);
    if (!_gone) seek(_playhead);
  }

  static List<PlayedPiece> _piecesOf(JsonMap doc) => [
    for (final t in (doc['tracks']! as List).cast<Map>())
      if (t['type'] == 'main')
        for (final c in (t['items']! as List).cast<Map>())
          PlayedPiece(
            c['startFl']! as int,
            SourceSpan(c['srcInFl']! as int, c['srcOutFl']! as int),
          ),
  ];

  Future<void> _startPreview(EngineApi engine, ProjectHandle project) async {
    if (_preview != null || state.simulated) return;
    final int preview;
    try {
      preview = await engine.createPreview(project);
    } on EngineException {
      if (!_gone) state = state.copyWith(simulated: true);
      return;
    }
    _preview = preview;
    try {
      final t = _texture = await _channel.create(
        engine.previewAddress(preview),
        _size.$1,
        _size.$2,
      );
      if (!_gone) state = state.copyWith(texture: t);
    } on Exception catch (e) {
      if (e is! MissingPluginException && e is! PlatformException) rethrow;
      _preview = null;
      await engine.destroyPreview(preview);
      if (!_gone) state = state.copyWith(simulated: true);
    }
  }

  /// Size of the picture in physical pixels.
  void resize(int width, int height) {
    int even(int v) => (v ~/ 2 * 2).clamp(2, 1920);
    final size = (even(width), even(height));
    if (size == _size) return;
    _size = size;
    unawaited(
      _queue(() async {
        final t = _texture;
        if (t == null) return;
        try {
          await _channel.resize(t.textureId, size.$1, size.$2);
        } on PlatformException {
          // Keeps the size it had.
        }
      }),
    );
  }

  void seek(int sourceFl) {
    final line = lineAt(state.pieces, sourceFl);
    _simFl = line.toDouble();
    if (_preview case final p?) {
      try {
        _engine!.seekPreview(p, line);
      } on EngineException {
        // Closing.
      }
    }
  }

  void toggle() => state.playing ? pause() : play();

  void play() {
    if (state.pieces.isEmpty || state.building) return;
    stopHearing();
    if (_preview case final p?) {
      _engine!.playPreview(p);
    } else if (_simFl >= state.lengthFl) {
      _simFl = 0;
    }
    state = state.copyWith(playing: true);
  }

  void pause() {
    if (!state.playing) return;
    if (_preview case final p?) _engine!.pausePreview(p);
    state = state.copyWith(playing: false);
  }

  /// Once per frame while playing; the position in source time.
  int tick(Duration elapsed) {
    int line;
    if (_preview case final p?) {
      line = _engine!.previewPosition(p);
      if (!_engine!.previewState(p).isActive) {
        state = state.copyWith(playing: false);
      }
    } else {
      _simFl += Flicks.fromDuration(elapsed);
      if (_simFl >= state.lengthFl) {
        _simFl = state.lengthFl.toDouble();
        state = state.copyWith(playing: false);
      }
      line = _simFl.round();
    }
    return sourceAt(state.pieces, line);
  }

  // ------------------------------------------------------- hearing an edge

  /// A second before and after [sourceFl], from the source itself: what lies
  /// outside of the clip is heard too.
  Future<void> hear(int sourceFl) async {
    pause();
    final s = ref.read(talkshowControllerProvider)[id];
    if (s == null) return;
    final from = (sourceFl - Flicks.perSecond).clamp(0, s.durationFl);
    final engine = await ref.read(engineProvider.future);
    _engine = engine;
    await engine.playAudition(s.locator, startFl: from);
    _hearing?.cancel();
    if (_gone) return unawaited(engine.stopAudition());
    _hearing = Timer(const Duration(seconds: 2), stopHearing);
  }

  void stopHearing() {
    if (_hearing == null) return;
    _hearing?.cancel();
    _hearing = null;
    unawaited(_engine?.stopAudition());
  }

  Future<void> _close() async {
    final engine = _engine;
    if (engine == null) return;
    final (preview, texture, project) = (_preview, _texture, _project);
    _preview = null;
    _texture = null;
    _project = null;
    Future<void> quietly(Future<void> Function() f) async {
      try {
        await f();
      } on Object {
        // The app or the engine is going away.
      }
    }

    if (_hearing != null) await quietly(engine.stopAudition);
    if (preview != null) {
      final address = engine.previewAddress(preview);
      if (texture != null) {
        await quietly(() => _channel.dispose(texture.textureId));
      }
      await quietly(() => engine.destroyPreview(preview));
      if (texture != null) {
        await quietly(() => _channel.releasePreview(address));
      }
    }
    if (project != null) await quietly(() => engine.closeProject(project));
  }
}

final reviewPlayerProvider = NotifierProvider.autoDispose
    .family<ReviewPlayer, PlayerState, String>(ReviewPlayer.new);
