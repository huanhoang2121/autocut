// Music from a description (F-081): rules, what the programs print, and the
// window on a made-up generator.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:autocut/features/music/domain/song.dart';
import 'package:autocut/features/music_gen/application/music_gen_controller.dart';
import 'package:autocut/features/music_gen/data/ace_step.dart';
import 'package:autocut/features/music_gen/data/device_memory.dart';
import 'package:autocut/features/music_gen/data/music_generator.dart';
import 'package:autocut/features/music_gen/data/yue2.dart';
import 'package:autocut/features/music_gen/domain/music_request.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../audio_harness.dart';

class FakeGenerator implements MusicGenerator {
  GenBlock? block;
  MusicRequest? asked;
  GenProgress? tell;
  int stops = 0;
  var _file = Completer<String>();

  void finish(String path) => _file.complete(path);
  void fail(GenError e) => _file.completeError(GenFailure(e));

  @override
  String get name => 'Fake model';
  @override
  String get url => 'https://example.com/model';
  @override
  GenBlock? check() => block;
  @override
  bool exactLength = true;
  @override
  Map<GenPhase, (double, double)> get shares => const {
    GenPhase.compose: (0, 0.2),
    GenPhase.sound: (0.2, 0.6),
    GenPhase.finish: (0.6, 0.98),
  };

  @override
  GenRun generate(MusicRequest request, String dir, {GenProgress? onProgress}) {
    asked = request;
    tell = onProgress;
    final file = _file = Completer<String>();
    return GenRun(file.future, () async {
      stops++;
      if (!file.isCompleted) file.completeError(const GenStopped());
    });
  }
}

class FakeProgram implements Process {
  FakeProgram(this.code, this.line);
  final int code;
  final String line;

  @override
  Future<int> get exitCode async => code;
  @override
  Stream<List<int>> get stdout => const Stream.empty();
  @override
  Stream<List<int>> get stderr => Stream.value(utf8.encode('$line\n'));
  @override
  late final IOSink stdin = IOSink(
    StreamController<List<int>>()..stream.drain<void>(),
  );
  @override
  int get pid => 0;
  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) => true;
}

void main() {
  group('request', () {
    test('Vietnamese words also go in as English, longest first', () {
      expect(englishHints('Vui tươi, có đàn guitar, đi biển mùa hè'), [
        'cheerful',
        'guitar',
        'beach, ocean',
        'summer',
      ]);
      expect(englishHints('trong trẻo như mưa đêm'), contains('rainy night'));
      expect(englishHints('jazz'), isEmpty);
    });

    test('the model is always told that nobody sings', () {
      for (final m in [null, ...MusicMood.values]) {
        final c = MusicRequest(text: 'du lịch', mood: m).caption;
        expect(c, startsWith('Instrumental'));
        expect(c, contains('no vocals'));
        expect(c, endsWith('travel, du lịch'));
      }
    });

    test('needs words or a kind; kept over a restart', () {
      expect(const MusicRequest(text: ' ', mood: null).valid, isFalse);
      expect(const MusicRequest(text: 'x', mood: null).valid, isTrue);
      for (final r in const [
        MusicRequest(text: 'x', mood: null, seconds: 180),
        MusicRequest(mood: MusicMood.calm, seconds: 30),
      ]) {
        expect(MusicRequest.fromJson(r.toJson()), r);
      }
      expect(
        MusicRequest.fromJson(const {'seconds': 7, 'mood': '?'}),
        const MusicRequest(),
      );
    });
  });

  group('ACE-Step', () {
    test('progress out of its lines', () {
      (GenPhase, double)? of(String s) => AceStep.progressOf(s, 60);
      expect(of('[LM-Phase2] Step 100, 1 active, 150 total codes, 4.4 tok/s'), (
        GenPhase.compose,
        0.5,
      ));
      expect(of('[DiT] Step 2/8 t=0.900'), (GenPhase.sound, 0.25));
      expect(of('[DiT-Generate] Total: 81000.0 ms (81000.0 ms/sample)'), (
        GenPhase.finish,
        0,
      ));
      expect(of('[Registry] vae-BF16.gguf -> VAE'), isNull);
    });

    test('a computer without it, or with too little memory', () {
      final dir = Directory.systemTemp.createTempSync('ac_gen');
      addTearDown(() => dir.deleteSync(recursive: true));
      expect(
        AceStep(toolDir: null, modelDir: dir.path).check(),
        GenBlock.missing,
      );
      AceStep on(int gb) => AceStep(
        toolDir: dir.path,
        modelDir: dir.path,
        memory: () => (total: gb << 30, free: 1 << 30),
      );
      expect(on(4).check(), GenBlock.memory);
      expect(on(8).check(), isNull);
      expect(AceStep.find(dir.path).toolDir, isNull);
    });

    test('says so when memory ran out', () {
      GenError of(String line) => AceStep.classify([line], 1).error;
      expect(of('[VAE] FATAL: graph alloc failed for T=750'), GenError.memory);
      expect(of('[Ace-Synth] FATAL: caption is empty'), GenError.failed);
    });

    test('a program that is not there', () async {
      final dir = Directory.systemTemp.createTempSync('ac_gen');
      addTearDown(() => dir.deleteSync(recursive: true));
      final run = AceStep(
        toolDir: dir.path,
        modelDir: dir.path,
      ).generate(const MusicRequest(), p.join(dir.path, 'nhạc'));
      await expectLater(
        run.file,
        throwsA(
          isA<GenFailure>().having((e) => e.error, 'error', GenError.missing),
        ),
      );
    });

    group('graphics', () {
      late Directory dir;
      late List<List<String>> calls;
      setUp(() {
        dir = Directory.systemTemp.createTempSync('ac_gen');
        calls = [];
      });
      tearDown(() => dir.deleteSync(recursive: true));

      AceStep on(FakeProgram Function(List<String> args) program) => AceStep(
        toolDir: dir.path,
        modelDir: dir.path,
        start: (exe, args, cwd, _) async {
          calls.add([p.basenameWithoutExtension(exe), ...args]);
          final out = program(args);
          if (out.code == 0 && exe.contains('synth')) {
            File(p.join(cwd, 'music0.wav'))
                .writeAsBytesSync(List.filled(99, 0));
          }
          return out;
        },
      );
      Future<String> make(AceStep a) =>
          a.generate(const MusicRequest(), p.join(dir.path, 'x')).file;

      test('gives up: the same step again on the processor', () async {
        final a = on(
          (args) => args.contains('CPU') || !args.contains('music0.json')
              ? FakeProgram(0, '[Load] LM backend: Vulkan0 (CPU threads: 4)')
              : FakeProgram(1, '[Load] DiT backend: Vulkan0 (CPU threads: 4)'),
        );
        expect(await make(a), endsWith('music0.wav'));
        expect(calls.map((c) => (c.first, c.contains('CPU'))), [
          ('ace-lm', false),
          ('ace-synth', false),
          ('ace-synth', true),
        ]);
        // It is not tried again.
        calls.clear();
        await make(a);
        expect(calls.map((c) => c.contains('CPU')), [true, true]);
      });

      test('was not used: a failure is not repeated', () async {
        await expectLater(
          make(on((_) => FakeProgram(1, '[Load] LM backend: CPU'))),
          throwsA(isA<GenFailure>()),
        );
        expect(calls, hasLength(1));
      });
    });

    test('memory of this computer', () {
      final m = readDeviceMemory();
      if (Platform.isWindows || Platform.isMacOS) {
        expect(m!.total, greaterThan(1 << 30));
        expect(m.free, inInclusiveRange(1, m.total));
      }
    });
  });

  group('YuE2', () {
    late Directory dir;
    late List<List<String>> calls;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('ac_yue');
      calls = [];
      for (final f in ['.venv/bin/python', 'work/instrumental_mac.py']) {
        File(p.join(dir.path, f)).createSync(recursive: true);
      }
      for (final m in ['YuE2-3B', 'YuE2-Vae']) {
        Directory(p.join(dir.path, 'models', m)).createSync(recursive: true);
      }
    });
    tearDown(() => dir.deleteSync(recursive: true));

    /// [lengths] of the scores it writes, null = one that breaks off.
    Yue2 on(List<double?> lengths, {bool apple = true, int gb = 16}) {
      var n = 0;
      return Yue2(
        root: dir.path,
        appleChip: apple,
        memory: () => (total: gb << 30, free: 1 << 30),
        seed: () => 7,
        start: (exe, args, cwd, env) async {
          calls.add(args);
          expect(env['PYTORCH_ENABLE_MPS_FALLBACK'], '1');
          final out = args[args.indexOf('--output') + 1];
          if (args[1] == 'generate') {
            File(p.join(out, 'native', 'audio.flac'))
                .createSync(recursive: true);
            return FakeProgram(0, '{"status": "complete"}');
          }
          final length = lengths[n++];
          if (length == null) {
            return FakeProgram(
              2,
              'ValueError: Model score is empty or truncated',
            );
          }
          File(p.join(out, 'prepared', 'score-check.json'))
            ..createSync(recursive: true)
            ..writeAsStringSync('{"nominal_duration_seconds": $length}');
          return FakeProgram(0, '{"status": "prepared"}');
        },
      );
    }

    Future<String> make(Yue2 y) =>
        y.generate(const MusicRequest(), p.join(dir.path, 'w')).file;
    String played() => calls.last[calls.last.indexOf('--prepared') + 1];

    test('only on an Apple chip with the memory and all of its files', () {
      expect(on([]).check(), isNull);
      expect(on([], apple: false).check(), GenBlock.missing);
      expect(on([], gb: 8).check(), GenBlock.memory);
      Directory(p.join(dir.path, 'models', 'YuE2-Vae')).deleteSync();
      expect(on([]).check(), GenBlock.missing);
    });

    test('a score near the length asked for is played at once', () async {
      expect(await make(on([70])), endsWith('audio.flac'));
      expect(calls.map((c) => c[1]), ['run', 'generate']);
      expect(calls.first, contains('--prepare-only'));
      final w = p.join(dir.path, 'w');
      final style = File(p.join(w, 'style.txt')).readAsStringSync();
      expect(style, allOf(startsWith('Instrumental'), contains('no singing')));
      expect(
        File(p.join(w, 'parts.txt')).readAsStringSync(),
        '[Intro]\n\n[Verse]\n\n[Chorus]\n\n[Outro]\n',
      );
    });

    test('three tries, then the nearest; a broken one is left out', () async {
      await make(on([24, null, 100]));
      expect(calls, hasLength(4));
      expect(played(), contains('score2'));
      calls.clear();
      await make(on([24, 40, 200]));
      expect(played(), contains('score1'));
    });

    test('no score at all: failed, nothing is played', () async {
      await expectLater(
        make(on([null, null, null])),
        throwsA(
          isA<GenFailure>().having((e) => e.error, 'error', GenError.failed),
        ),
      );
      expect(calls.map((c) => c[1]).toSet(), {'run'});
    });

    test('says so when memory ran out', () {
      expect(
        Yue2.classify(['RuntimeError: MPS backend out of memory'], 2).error,
        GenError.memory,
      );
    });
  });

  testWidgets('describe, wait, listen, add: a song with its source', (
    tester,
  ) async {
    final gen = FakeGenerator();
    final r = await Rig.open(tester, generator: gen);
    await r.addSongs({});
    await r.tap('rail-music');
    r.ctrl.setPlayhead(0);
    await r.tap('music-generate');
    expect(find.textContaining('Mỗi phút nhạc cần khoảng'), findsOneWidget);
    await tester.enterText(r.key('mgen-text'), 'đi biển có guitar');
    await r.tap('mgen-mood-chill');
    await r.tap('mgen-length-30');
    await r.press('mgen-make');
    await r.run(0.3);
    expect(
      gen.asked,
      const MusicRequest(
        text: 'đi biển có guitar',
        mood: MusicMood.chill,
        seconds: 30,
      ),
    );
    gen.tell!(GenPhase.sound, 0.5);
    await r.run(0.3);
    // In the window and in the panel behind it.
    expect(find.textContaining('Đang tạo âm thanh'), findsNWidgets(2));
    expect(tester.widget<ChoiceChip>(r.key('mgen-length-60')).onSelected, null);
    // A step back would look like a fault.
    final at = r.c.read(musicGenProvider).fraction;
    gen.tell!(GenPhase.compose, 0.1);
    expect(r.c.read(musicGenProvider).fraction, at);

    r.engine.registerMedia('/gen/music00.wav', {
      'durationFl': sec(30),
      'fingerprint': 'gen:1',
      'video': null,
    });
    gen.finish('/gen/music00.wav');
    await r.run(4);
    await tester.pumpAndSettle();
    final s = r.songs.single;
    expect((s.title, s.origin), ('đi biển có guitar', SongOrigin.made));
    expect(s.license, contains('no vocals'));
    expect(r.engine.lastExtract!.endFl, sec(30));
    final record = r.log.byFingerprint(s.fingerprint)!;
    expect(record.sourceName, 'Fake model');
    expect(record.sourceUrl, 'https://example.com/model');

    // From now on it knows how fast this computer is.
    expect(find.textContaining('Máy này cần khoảng'), findsOneWidget);
    await r.tap('mgen-add-${s.id}');
    expect(r.key('mgen-dialog'), findsNothing);
    expect(r.audio.single.isMusic, isTrue);
    await r.tap('music-filter-made');
    expect(r.key('song-${s.title}'), findsOneWidget);
    await r.tap('music-filter-clips');
    expect(r.key('song-${s.title}'), findsNothing);
    await r.close();
  });

  testWidgets('goes on in the background; stopped, nothing is left', (
    tester,
  ) async {
    final gen = FakeGenerator();
    final r = await Rig.open(tester, generator: gen);
    await r.addSongs({});
    await r.tap('rail-music');
    await r.tap('music-generate');
    await r.press('mgen-make');
    await r.run(0.3);
    await r.press('mgen-close');
    await r.run(0.5);
    expect(r.key('mgen-dialog'), findsNothing);
    expect(r.key('mgen-progress'), findsOneWidget);
    await r.press('music-generate');
    await r.run(0.5);
    await r.press('mgen-stop');
    await tester.pumpAndSettle();
    expect(gen.stops, 1);
    expect(r.key('mgen-progress'), findsNothing);
    expect(r.key('mgen-error'), findsNothing);
    expect(r.songs, isEmpty);

    await r.press('mgen-make');
    await r.run(0.3);
    gen.fail(GenError.memory);
    await tester.pumpAndSettle();
    expect(find.textContaining('Không đủ bộ nhớ trống'), findsOneWidget);
    expect(r.key('mgen-make'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await r.close();
  });

  for (final phone in [false, true]) {
    testWidgets('says why this machine cannot, phone: $phone', (tester) async {
      final r = await Rig.open(
        tester,
        phone: phone,
        generator: phone ? null : (FakeGenerator()..block = GenBlock.memory),
      );
      await r.addSongs({});
      await r.tap(phone ? 'mobile-music' : 'rail-music');
      await r.tap('music-generate');
      expect(r.key('mgen-block'), findsOneWidget);
      expect(
        find.textContaining(phone ? 'chưa có bộ tạo nhạc' : 'RAM từ 8 GB'),
        findsOneWidget,
      );
      expect(r.key('mgen-make'), findsNothing);
      await r.tap('mgen-close');
      await r.close();
    });
  }
}
