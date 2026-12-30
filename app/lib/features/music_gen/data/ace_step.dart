// ACE-Step 1.5 through acestep.cpp: C++ without Python, on the processor of
// an ordinary computer or on its graphics (docs/03-architecture/
// m3-music-generation.md). Two steps: a language model plans the song, a
// second model turns the plan into sound.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import '../domain/music_request.dart';
import 'device_memory.dart';
import 'music_generator.dart';
import 'programs.dart';

class AceStep implements MusicGenerator {
  AceStep({
    required this.toolDir,
    required this.modelDir,
    this.memory = readDeviceMemory,
    this.start = startProgram,
  });

  /// Null = not on this computer.
  final String? toolDir;
  final String? modelDir;
  final DeviceMemory? Function() memory;
  final StartProgram start;

  /// The graphics failed once: the processor for as long as the app runs.
  bool _processorOnly = false;

  static final _graphics = RegExp(
    r'backend: (Vulkan|CUDA|MTL|Metal)|ggml_(vulkan|cuda|metal)',
    caseSensitive: false,
  );

  static const planner = 'acestep-5Hz-lm-0.6B-Q8_0.gguf';
  static const sound = 'acestep-v15-turbo-Q4_K_M.gguf';
  static const files = [
    planner,
    sound,
    'Qwen3-Embedding-0.6B-Q8_0.gguf',
    'vae-BF16.gguf',
  ];

  static const _gb = 1 << 30;

  /// Computers sold with 8 GB report a little less.
  static const minMemory = 7 * _gb;
  static const _steps = 8;
  static const _keys = ['C major', 'D major', 'F major', 'G major', 'A major'];

  static String _exe(String name) => Platform.isWindows ? '$name.exe' : name;

  static bool _hasTools(String dir) => [
    'ace-lm',
    'ace-synth',
  ].every((f) => File(p.join(dir, _exe(f))).existsSync());

  static bool _hasModels(String dir) =>
      files.every((f) => File(p.join(dir, f)).existsSync());

  /// `AUTOCUT_ACESTEP` (folder of the programs, models in `models` below it)
  /// while developing, else what comes with the app or was put into its data.
  static AceStep find(String appDataDir) {
    final env = Platform.environment['AUTOCUT_ACESTEP'];
    final exe = p.dirname(Platform.resolvedExecutable);
    final roots = [
      ?env,
      if (Platform.isMacOS)
        p.normalize(p.join(exe, '..', 'Resources', 'tools', 'acestep'))
      else
        p.join(exe, 'tools', 'acestep'),
      p.join(appDataDir, 'acestep'),
    ];
    return AceStep(
      toolDir: roots.where(_hasTools).firstOrNull,
      modelDir: roots
          .map((r) => p.join(r, 'models'))
          .where(_hasModels)
          .firstOrNull,
    );
  }

  @override
  String get name => 'ACE-Step 1.5';

  @override
  String get url => 'https://github.com/ace-step/ACE-Step-1.5';

  @override
  bool get exactLength => true;

  @override
  Map<GenPhase, (double, double)> get shares => const {
    GenPhase.compose: (0.0, 0.15),
    GenPhase.sound: (0.15, 0.6),
    GenPhase.finish: (0.6, 0.98),
  };

  @override
  GenBlock? check() {
    if (toolDir == null || modelDir == null) return GenBlock.missing;
    final m = memory();
    return m != null && m.total < minMemory ? GenBlock.memory : null;
  }

  static final _codes = RegExp(
    r'^\[LM-Phase2\] Step \d+, .* (\d+) total codes',
  );
  static final _step = RegExp(r'^\[DiT\] Step (\d+)/(\d+)');

  /// Where the work is by what the programs print; null = says nothing.
  static (GenPhase, double)? progressOf(String line, int seconds) {
    if (_codes.firstMatch(line) case final m?) {
      // Five codes a second of music.
      return (
        GenPhase.compose,
        (int.parse(m[1]!) / (5 * seconds)).clamp(0.0, 1.0),
      );
    }
    if (_step.firstMatch(line) case final m?) {
      return (
        GenPhase.sound,
        (int.parse(m[1]!) / int.parse(m[2]!)).clamp(0.0, 1.0),
      );
    }
    return line.startsWith('[DiT-Generate] Total')
        ? (GenPhase.finish, 0)
        : null;
  }

  @override
  GenRun generate(MusicRequest request, String dir, {GenProgress? onProgress}) {
    final programs = Programs(start);

    Future<void> once(String name, List<String> args) async {
      final code = await programs.run(
        p.join(toolDir!, _exe(name)),
        [
          '--models',
          modelDir!,
          // On its own it takes the graphics when there are any.
          if (_processorOnly) ...['--device', 'CPU'],
          ...args,
        ],
        dir,
        onLine: (line) {
          if (progressOf(line, request.seconds) case (final ph, final f)?) {
            onProgress?.call(ph, f);
          }
        },
      );
      if (code != 0) throw classify(programs.log, code);
    }

    /// A driver that gives up must not cost the song: once more without it.
    Future<void> run(String name, List<String> args) async {
      try {
        await once(name, args);
      } on GenFailure catch (e) {
        if (_processorOnly || e.error == GenError.missing) rethrow;
        if (!programs.log.any(_graphics.hasMatch)) rethrow;
        _processorOnly = true;
        await once(name, args);
      }
    }

    return programs.start(() async {
      if (toolDir == null || modelDir == null) {
        throw const GenFailure(GenError.missing);
      }
      await Directory(dir).create(recursive: true);
      onProgress?.call(GenPhase.compose, 0);
      final random = Random();
      final seed = random.nextInt(1 << 32);
      await File(p.join(dir, 'music.json')).writeAsString(
        jsonEncode({
          'caption': request.caption,
          // The words the model was taught for "nobody sings".
          'lyrics': '[Instrumental]',
          'duration': request.seconds,
          // With all of these given the planner does not think them up,
          // which takes it most of a minute.
          'bpm': request.mood?.bpm ?? 100,
          'keyscale': _keys[random.nextInt(_keys.length)],
          'timesignature': '4',
          'vocal_language': 'unknown',
          'seed': seed,
          'lm_seed': seed,
          'inference_steps': _steps,
          'lm_model': planner,
          'synth_model': sound,
          'output_format': 'wav16',
        }),
      );
      await run('ace-lm', [
        '--request',
        'music.json',
        // Its default of 8192 makes every step three times as slow.
        '--max-seq',
        '${request.seconds * 5 + 700}',
      ]);
      onProgress?.call(GenPhase.sound, 0);
      await run('ace-synth', [
        '--request',
        'music0.json',
        // Sound in small pieces: the same result, half the memory.
        '--vae-chunk',
        '512',
      ]);
      final out = Directory(dir)
          .listSync()
          .whereType<File>()
          .where((f) => p.extension(f.path) == '.wav' && f.lengthSync() > 44)
          .firstOrNull;
      if (out == null) throw classify(programs.log, 0);
      return out.path;
    });
  }

  static GenFailure classify(List<String> log, int code) {
    final tail = log
        .where((s) => s.contains('FATAL') || s.contains('ERROR'))
        .take(5)
        .join('\n');
    final memory = log.any(
      (s) =>
          s.contains('OOM') ||
          s.contains('failed to allocate') ||
          s.contains('graph alloc failed') ||
          s.contains('bad_alloc'),
    );
    return GenFailure(
      memory ? GenError.memory : GenError.failed,
      tail.isEmpty ? 'exit code $code' : tail,
    );
  }
}
