// Making music (F-081). It belongs to the app: closing the window it was
// started from stops nothing. One at a time, as it takes most of the
// computer. The finished piece is a song of "Nhạc của tôi".

import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/platform/app_paths.dart';
import '../../../core/platform/system_shell.dart';
import '../../../core/settings/prefs_store.dart';
import '../../music/application/music_library.dart';
import '../../music/domain/song.dart';
import '../data/ace_step.dart';
import '../data/music_generator.dart';
import '../domain/music_request.dart';

final musicGeneratorProvider = Provider<MusicGenerator?>((ref) {
  if (kIsWeb || !(Platform.isWindows || Platform.isMacOS)) return null;
  final paths = ref.watch(appPathsProvider).value;
  return paths == null ? null : AceStep.find(paths.appDataDir);
});

@immutable
class MusicGenState {
  const MusicGenState({
    this.request = const MusicRequest(),
    this.phase,
    this.fraction = 0,
    this.startedAt,
    this.error,
    this.made = const [],
    this.pace,
  });

  /// The last one asked for; also after a restart of the app.
  final MusicRequest request;

  /// Null = nothing is being made.
  final GenPhase? phase;

  /// Of the whole work.
  final double fraction;
  final DateTime? startedAt;
  final GenFailure? error;

  /// Songs made since the app started, newest first.
  final List<String> made;

  /// Seconds of work for a second of music, the last time on this computer.
  final double? pace;

  bool get running => phase != null;

  /// Minutes the work will take, once this computer has done one.
  int? get estimate =>
      pace == null ? null : (pace! * request.seconds / 60).ceil();

  /// Seconds left, once enough is done to tell.
  int? remaining(DateTime now) {
    final from = startedAt;
    if (from == null || fraction < 0.08) return null;
    final spent = now.difference(from).inMilliseconds / 1000;
    return (spent * (1 - fraction) / fraction).round();
  }

  MusicGenState copyWith({
    MusicRequest? request,
    GenPhase? Function()? phase,
    double? fraction,
    DateTime? startedAt,
    GenFailure? Function()? error,
    List<String>? made,
    double? pace,
  }) => MusicGenState(
    request: request ?? this.request,
    phase: phase == null ? this.phase : phase(),
    fraction: fraction ?? this.fraction,
    startedAt: startedAt ?? this.startedAt,
    error: error == null ? this.error : error(),
    made: made ?? this.made,
    pace: pace ?? this.pace,
  );
}

class MusicGenController extends Notifier<MusicGenState> {
  static const _key = 'musicGen.last';
  static const _paceKey = 'musicGen.pace';

  /// How much of the time each step takes (m3-music-generation.md).
  static const _ends = {
    GenPhase.compose: (0.0, 0.13),
    GenPhase.sound: (0.13, 0.48),
    GenPhase.finish: (0.48, 0.98),
  };

  /// The last step says nothing until it is done; it takes about this many
  /// times as long as the one before.
  static const _finishRatio = 1.4;

  GenRun? _run;
  bool _stopped = false;

  @override
  MusicGenState build() {
    ref.onDispose(() => _run?.stop());
    return MusicGenState(
      request: MusicRequest.fromJson(
        ref.read(prefsStoreProvider).value?.get<Map<Object?, Object?>>(_key),
      ),
      pace: ref.read(prefsStoreProvider).value?.get<num>(_paceKey)?.toDouble(),
    );
  }

  void edit(MusicRequest r) {
    if (state.running) return;
    state = state.copyWith(request: r, error: () => null);
  }

  /// The new song, or null when it was stopped or failed.
  Future<Song?> make(String title) async {
    final gen = ref.read(musicGeneratorProvider);
    final r = state.request;
    if (state.running || gen == null || !r.valid) return null;
    ref.read(prefsStoreProvider).value?.set(_key, r.toJson());
    _stopped = false;
    state = state.copyWith(
      phase: () => GenPhase.compose,
      fraction: 0,
      startedAt: DateTime.now(),
      error: () => null,
    );
    final shell = ref.read(systemShellProvider)..keepAwake(true);
    final library = ref.read(musicLibraryProvider.notifier);
    // The program must not go on without the app.
    final life = AppLifecycleListener(
      onExitRequested: () async {
        await stop();
        return AppExitResponse.exit;
      },
    );
    final clock = Stopwatch()..start();
    Duration? soundAt;
    Timer? finishing;
    void show(GenPhase phase, double f) {
      if (!ref.mounted || _stopped || !state.running) return;
      final (from, to) = _ends[phase]!;
      final at = from + (to - from) * f;
      state = state.copyWith(
        phase: () => phase,
        fraction: at < state.fraction ? state.fraction : at,
      );
    }

    String? dir;
    GenFailure? error;
    Song? song;
    try {
      final paths = await ref.read(appPathsProvider.future);
      final root = p.join(paths.appDataDir, 'music-gen');
      await _clear(root);
      dir = p.join(root, '${DateTime.now().millisecondsSinceEpoch}');
      final engine = await ref.read(engineProvider.future);
      if (_stopped) throw const GenStopped();
      final run = _run = gen.generate(
        r,
        dir,
        onProgress: (phase, f) {
          show(phase, f);
          if (phase == GenPhase.sound) soundAt ??= clock.elapsed;
          if (phase != GenPhase.finish || finishing != null) return;
          final start = clock.elapsed;
          final took = (start - (soundAt ?? Duration.zero)).inMilliseconds;
          finishing = Timer.periodic(const Duration(seconds: 1), (_) {
            final now = (clock.elapsed - start).inMilliseconds;
            show(phase, (now / (took * _finishRatio + 1)).clamp(0.0, 1.0));
          });
        },
      );
      final file = await run.file;
      final length = (await engine.probe(file).result).durationFl;
      if (_stopped) throw const GenStopped();
      song = await library.extract(
        locator: file,
        startFl: 0,
        endFl: length,
        title: title,
        sourceName: gen.name,
        sourceUrl: gen.url,
        license: r.caption,
        origin: SongOrigin.made,
        cancelled: () => _stopped,
      );
      final pace = clock.elapsedMilliseconds / 1000 / r.seconds;
      ref.read(prefsStoreProvider).value?.set(_paceKey, pace);
      state = state.copyWith(pace: pace);
    } on GenStopped {
      // As asked.
    } on GenFailure catch (e) {
      error = e;
    } on TaskCancelledException {
      // As asked.
    } on EngineException catch (e) {
      error = GenFailure(
        e.error == AcError.diskFull ? GenError.disk : GenError.failed,
        e.message ?? '',
      );
    } on FileSystemException catch (e) {
      error = GenFailure(GenError.disk, e.message);
    } finally {
      _run = null;
      finishing?.cancel();
      shell.keepAwake(false);
      life.dispose();
      if (dir != null) unawaited(_clear(dir));
      if (ref.mounted) {
        state = MusicGenState(
          request: r,
          error: error,
          made: [?song?.id, ...state.made],
          pace: state.pace,
        );
      }
    }
    return song;
  }

  Future<void> stop() async {
    _stopped = true;
    await _run?.stop();
  }

  static Future<void> _clear(String dir) async {
    try {
      final d = Directory(dir);
      if (d.existsSync()) await d.delete(recursive: true);
    } on FileSystemException {
      // Next time.
    }
  }
}

final musicGenProvider = NotifierProvider<MusicGenController, MusicGenState>(
  MusicGenController.new,
);
