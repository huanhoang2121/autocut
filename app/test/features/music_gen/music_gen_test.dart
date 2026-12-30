// Music from a description (F-081): rules, what the programs print, and the
// window on a made-up generator.

import 'dart:async';
import 'dart:io';

import 'package:autocut/features/music/domain/song.dart';
import 'package:autocut/features/music_gen/application/music_gen_controller.dart';
import 'package:autocut/features/music_gen/data/ace_step.dart';
import 'package:autocut/features/music_gen/data/device_memory.dart';
import 'package:autocut/features/music_gen/data/music_generator.dart';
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

    test('memory of this computer', () {
      final m = readDeviceMemory();
      if (Platform.isWindows || Platform.isMacOS) {
        expect(m!.total, greaterThan(1 << 30));
        expect(m.free, inInclusiveRange(1, m.total));
      }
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
    expect(find.textContaining('10 phút cho mỗi phút'), findsOneWidget);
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
