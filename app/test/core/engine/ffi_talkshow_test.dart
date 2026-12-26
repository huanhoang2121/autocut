// Automatic talkshow on the native engine (F-063): analyse, propose, look at
// the edges, make the projects. Needs a DLL with ABI 0.15; an older one must
// say so and stay out of the way. The fixtures have no speech, so what is
// recognised is tested by the engine; here it is the way there and back.

import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/fake_talkshow.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

Matcher _fails(String m) =>
    throwsA(isA<EngineException>().having((e) => e.message, 'message', m));

void main() {
  final dll = findEngineDll(ffmpegOnly: true);
  const media = '../engine/tests/fixtures/media';

  group('real engine', skip: dll == null ? 'no engine DLL' : null, () {
    late Directory root;
    late FfiEngine engine;
    late ProbeResult probe;
    final path = File('$media/h264_aac_320x180_2s.mp4').absolute.path;

    bool tooOld() {
      if (engine.canTalkshow) return false;
      markTestSkipped('engine ${engine.abiVersion} is older than 0.15');
      return true;
    }

    /// False = no speech model beside this DLL.
    Future<bool> analyse() async {
      try {
        final done = await engine
            .analyzeTalkshow(
              locator: path,
              fingerprint: probe.fingerprint,
              durationFl: probe.durationFl,
            )
            .result;
        expect(done.fingerprint, probe.fingerprint);
        return true;
      } on EngineException catch (e) {
        if (e.error != AcError.modelMissing) rethrow;
        markTestSkipped('no speech model beside this DLL');
        return false;
      }
    }

    setUp(() async {
      root = makeTempRoot();
      engine = FfiEngine(libraryPath: dll);
      await engine.initialize(
        EngineConfig(
          appDataDir: p.join(root.path, 'Autocut'),
          cacheDir: p.join(root.path, 'Cache'),
        ),
      );
      probe = await engine.probe(path).result;
    });
    tearDown(() => engine.dispose());

    test('an older engine says that it cannot', () async {
      if (engine.canTalkshow) {
        expect(engine.abiVersion.$2, greaterThanOrEqualTo(15));
        return;
      }
      expect(engine.abiVersion.$2, lessThan(15));
      final calls = <Future<Object?> Function()>[
        engine.talkshowDefaultRules,
        () => engine.proposeTalkshow(probe.fingerprint),
        () => engine.talkshowOverview(probe.fingerprint, 100),
        () => engine
            .analyzeTalkshow(
              locator: path,
              fingerprint: probe.fingerprint,
              durationFl: probe.durationFl,
            )
            .result,
      ];
      for (final call in calls) {
        await expectLater(call, _fails('not_implemented'));
      }
    });

    test('every rule of the dialog is one of the engine', () async {
      if (tooOld()) return;
      final rules = await engine.talkshowDefaultRules();
      expect(rules.json.keys, containsAll(fakeTalkshowRules.keys));
      for (final list in TalkshowRules.lists) {
        expect(rules.words(list), isNotEmpty, reason: list);
        // What the dialog writes is what was read.
        expect(
          rules.putWords(list, rules.words(list)).changesFrom(rules),
          isEmpty,
          reason: list,
        );
      }
      for (final MapEntry(:key, :value) in fakeTalkshowRules.entries) {
        if (value is num) expect(rules.json[key], value, reason: key);
      }
    });

    test('nothing is proposed before the analysis; too long', () async {
      if (tooOld()) return;
      await expectLater(
        () => engine.proposeTalkshow(probe.fingerprint),
        _fails('not_analyzed'),
      );
      await expectLater(
        () => engine.talkshowOverview(probe.fingerprint, 100),
        _fails('not_analyzed'),
      );
      await expectLater(
        () async => engine
            .analyzeTalkshow(
              locator: path,
              fingerprint: probe.fingerprint,
              durationFl: talkshowMaxFl + 1,
            )
            .result,
        _fails('too_long'),
      );
    });

    test('analyse, propose, window, whole live', () async {
      if (tooOld() || !await analyse()) return;
      final rules = await engine.talkshowDefaultRules();
      final r = await engine.proposeTalkshow(
        probe.fingerprint,
        rules: rules,
        names: const [
          TalkshowName('Bi Bô', ['bi bo']),
        ],
      );
      expect(r.durationFl, probe.durationFl);
      expect(r.sections, isNotEmpty);
      final w = await engine.talkshowWindow(
        probe.fingerprint,
        SourceSpan(0, probe.durationFl),
      );
      expect(w.loudStepFl, Flicks.perSecond ~/ 100);
      expect(w.db.length, greaterThan(150));
      final o = await engine.talkshowOverview(probe.fingerprint, 100);
      expect(o.db, hasLength(100));
      expect(o.luma, isNotEmpty);
      await expectLater(
        () => engine.proposeTalkshow(
          probe.fingerprint,
          rules: rules.put('maxSec', 'x'),
        ),
        _fails('bad_rules'),
      );
      // A second time nothing is done again.
      final again = await engine
          .analyzeTalkshow(
            locator: path,
            fingerprint: probe.fingerprint,
            durationFl: probe.durationFl,
          )
          .result;
      expect(again.reusedTranscript && again.reusedMeasures, isTrue);
    });

    test('a project per mode, the hidden one again and again', () async {
      if (tooOld()) return;
      final h = await engine.createProject(p.join(root.path, 'P'), name: 'P');
      addTearDown(() => engine.closeProject(h));
      const s = Flicks.perSecond;
      JsonMap build(String mode, {bool replace = false}) => {
        'cmd': 'talkshow.build',
        'mode': mode,
        'replace': replace,
        'media': {'locator': path, 'probe': probe.json},
        'liveDate': '2027-03-14',
        'crop': {'x': 0.1, 'y': 0, 'w': 0.8, 'h': 1},
        'captions': false,
        'clips': [
          {
            'startFl': 0,
            'endFl': s * 18 ~/ 10,
            'cuts': [
              {'startFl': s * 6 ~/ 10, 'endFl': s, 'reason': 'donate'},
            ],
            'title': mode == 'highlight' ? 'Câu hỏi?' : '',
          },
        ],
      };
      final r = await engine.buildTalkshow(h, build('highlight'));
      final built = (r['clips']! as List).single as Map;
      expect(built['titleClipId'], isNotNull);
      expect(built['startFl'], 0);
      expect(built['endFl'], closeTo(1.4 * s, s / 15));
      JsonMap settings(JsonMap doc) => (doc['settings']! as Map).cast();
      var doc = await engine.getJson(h, 'project');
      expect(settings(doc)['aspect'], '9:16');
      expect(doc['subclips'], hasLength(1));
      List<Object?> main(JsonMap doc) =>
          ((doc['tracks']! as List).first as Map)['items']! as List;
      expect(main(doc), hasLength(2));

      await expectLater(
        () => engine.buildTalkshow(h, build('long')),
        _fails('project_not_empty'),
      );
      await engine.buildTalkshow(h, build('source', replace: true));
      doc = await engine.getJson(h, 'project');
      expect(settings(doc)['aspect'], '16:9');
      expect(main(doc), hasLength(1));
      expect(doc['media'], hasLength(1));
      await engine.execute(h, {
        'cmd': 'subclip.set_options',
        'liveDate': '03142027',
      });
    });
  });
}
