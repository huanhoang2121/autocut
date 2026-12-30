// YuE2 on a Mac with an Apple chip (docs/03-architecture/
// m3-music-generation.md). Not part of the app, because of its licence: it
// runs only where somebody put it into the app's data as `yue2`. It writes a
// score first and plays that; how long the piece gets is up to the model.

import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import '../domain/music_request.dart';
import 'device_memory.dart';
import 'music_generator.dart';
import 'programs.dart';

class Yue2 implements MusicGenerator {
  Yue2({
    required this.root,
    this.memory = readDeviceMemory,
    this.start = startProgram,
    bool? appleChip,
    int Function()? seed,
  }) : appleChip = appleChip ?? Abi.current() == Abi.macosArm64,
       _seed = seed ?? (() => Random().nextInt(1 << 31));

  /// `AUTOCUT_YUE2` while developing, else `<app data>/yue2`: the folder of
  /// the YuE repository, or a link to it.
  factory Yue2.find(String appDataDir) => Yue2(
    root: Platform.environment['AUTOCUT_YUE2'] ?? p.join(appDataDir, 'yue2'),
  );

  final String root;
  final DeviceMemory? Function() memory;
  final StartProgram start;
  final bool appleChip;
  final int Function() _seed;

  /// It took 10 GB for a piece of 90 seconds, on a Mac with 16.
  static const minMemory = 15 << 30;

  /// Scores to write until one is about as long as asked for.
  static const attempts = 3;

  String get python => p.join(root, '.venv', 'bin', 'python');
  String get script => p.join(root, 'work', 'instrumental_mac.py');
  String get models => p.join(root, 'models');

  @override
  String get name => 'YuE2-3B';

  @override
  String get url => 'https://github.com/multimodal-art-projection/YuE';

  @override
  bool get exactLength => false;

  @override
  Map<GenPhase, (double, double)> get shares => const {
    GenPhase.compose: (0.0, 0.25),
    GenPhase.sound: (0.25, 0.96),
    GenPhase.finish: (0.96, 0.98),
  };

  @override
  GenBlock? check() {
    if (!appleChip ||
        !File(python).existsSync() ||
        !File(script).existsSync() ||
        !Directory(p.join(models, 'YuE2-3B')).existsSync() ||
        !Directory(p.join(models, 'YuE2-Vae')).existsSync()) {
      return GenBlock.missing;
    }
    final m = memory();
    return m != null && m.total < minMemory ? GenBlock.memory : null;
  }

  /// The parts of the piece; nothing in them is sung.
  static List<String> sections(int seconds) => switch (seconds) {
    <= 30 => const ['Intro', 'Verse', 'Outro'],
    <= 60 => const ['Intro', 'Verse', 'Chorus', 'Outro'],
    <= 120 => const ['Intro', 'Verse', 'Chorus', 'Verse', 'Chorus', 'Outro'],
    _ => const [
      'Intro',
      'Verse',
      'Chorus',
      'Verse',
      'Chorus',
      'Verse',
      'Chorus',
      'Outro',
    ],
  };

  /// How far [got] is from [wanted]: twice as long is as bad as half.
  static double distance(double got, int wanted) => (log(got / wanted)).abs();

  /// Near enough not to write another score.
  static final near = log(1.3);

  @override
  GenRun generate(MusicRequest request, String dir, {GenProgress? onProgress}) {
    final programs = Programs(start);

    // It says nothing on the way: shown by the time it usually takes.
    Future<int> run(
      List<String> args,
      GenPhase phase,
      double Function(double seconds) at,
    ) async {
      final clock = Stopwatch()..start();
      final timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (programs.stopped) return;
        onProgress?.call(phase, at(clock.elapsedMilliseconds / 1000));
      });
      try {
        return await programs.run(
          python,
          [script, ...args],
          dir,
          environment: {'PYTORCH_ENABLE_MPS_FALLBACK': '1', 'PYTHONUTF8': '1'},
        );
      } finally {
        timer.cancel();
      }
    }

    return programs.start(() async {
      final block = check();
      if (block == GenBlock.missing) throw const GenFailure(GenError.missing);
      if (block == GenBlock.memory) throw const GenFailure(GenError.memory);
      await Directory(dir).create(recursive: true);
      onProgress?.call(GenPhase.compose, 0);
      final style = p.join(dir, 'style.txt');
      final parts = p.join(dir, 'parts.txt');
      await File(style).writeAsString(
        'Instrumental, ${request.caption}, ${request.mood?.bpm ?? 100} BPM, '
        'no singing, no choir, no spoken words.',
      );
      await File(parts).writeAsString(
        '${sections(request.seconds).map((s) => '[$s]').join('\n\n')}\n',
      );
      final device = ['--models-root', models, '--offline', '--device', 'mps'];

      (String, double)? best;
      for (var i = 0; i < attempts; i++) {
        final out = p.join(dir, 'score$i');
        final code = await run(
          [
            'run',
            '--style-file',
            style,
            '--planning-lyrics-file',
            parts,
            ...device,
            '--seed',
            '${_seed()}',
            '--id',
            'autocut',
            '--output',
            out,
            '--prepare-only',
          ],
          GenPhase.compose,
          (s) => (i + 1 - exp(-s / 60)) / attempts,
        );
        if (code != 0) {
          // The model lost its way; another seed usually does not.
          if (programs.log.any((s) => s.contains('empty or truncated'))) {
            continue;
          }
          throw classify(programs.log, code);
        }
        final prepared = p.join(out, 'prepared');
        final seconds = await _lengthOf(prepared);
        if (best == null ||
            distance(seconds, request.seconds) <
                distance(best.$2, request.seconds)) {
          best = (prepared, seconds);
        }
        if (distance(seconds, request.seconds) <= near) break;
      }
      if (best == null) {
        throw const GenFailure(GenError.failed, 'no usable score');
      }

      final (prepared, seconds) = best;
      onProgress?.call(GenPhase.sound, 0);
      final out = p.join(dir, 'sound');
      final code = await run(
        ['generate', '--prepared', prepared, '--output', out, ...device],
        GenPhase.sound,
        // Four to six and a half times as long as the music.
        (s) => min(1, s / (5.3 * seconds)),
      );
      if (code != 0) throw classify(programs.log, code);
      onProgress?.call(GenPhase.finish, 0);
      final file = File(p.join(out, 'native', 'audio.flac'));
      if (!file.existsSync()) throw classify(programs.log, 0);
      return file.path;
    });
  }

  static Future<double> _lengthOf(String prepared) async {
    try {
      final v = jsonDecode(
        await File(p.join(prepared, 'score-check.json')).readAsString(),
      );
      if (v case {'nominal_duration_seconds': final num n} when n > 0) {
        return n.toDouble();
      }
    } on FormatException {
      // Said below.
    }
    throw const GenFailure(GenError.failed, 'score without a length');
  }

  static GenFailure classify(List<String> log, int code) {
    final memory = log.any(
      (s) => s.contains('out of memory') || s.contains('MemoryError'),
    );
    final said = log.where((s) => s.trim().isNotEmpty).toList();
    return GenFailure(
      memory ? GenError.memory : GenError.failed,
      said.isEmpty ? 'exit code $code' : said.last,
    );
  }
}
