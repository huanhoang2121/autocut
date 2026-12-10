// FE-3 + BE-2: real probe through FfiEngine (engine built with FFmpeg) and
// the app's import flow (MediaImportController -> probe -> media.add ->
// clip.insert) on engine/tests/fixtures/media. Skipped when no FFmpeg engine
// DLL is built.

import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:autocut/core/platform/app_paths.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/media/application/media_import_controller.dart';
import 'package:autocut/features/media/domain/media_item.dart';
import 'package:autocut/features/projects/data/project_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

String _fixture(String name) =>
    File('../engine/tests/fixtures/media/$name').absolute.path;

void main() {
  final dll = findEngineDll(ffmpegOnly: true);
  final haveFixtures = File(_fixture('h264_aac_320x180_2s.mp4')).existsSync();
  final skip = dll == null
      ? 'no FFmpeg engine DLL (engine/build/windows-msvc-*-ffmpeg)'
      : (!haveFixtures ? 'engine/tests/fixtures/media missing' : null);

  group('FfiEngine + FFmpeg', skip: skip, () {
    late FfiEngine engine;
    late Directory root;

    setUpAll(() async {
      root = Directory.systemTemp.createTempSync('autocut_ffmpeg_');
      engine = FfiEngine(libraryPath: dll);
      await engine.initialize(
        EngineConfig(
          appDataDir: p.join(root.path, 'Autocut'),
          cacheDir: p.join(root.path, 'Autocut', 'Cache'),
        ),
      );
    });
    tearDownAll(() async {
      await engine.dispose();
      try {
        root.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows may hold a handle briefly.
      }
    });

    test('probe fixtures: video+audio, image, audio only', () async {
      final mp4 = await engine
          .probe(_fixture('h264_aac_320x180_2s.mp4'))
          .result;
      expect(mp4.hasVideo, isTrue);
      expect(mp4.hasAudio, isTrue);
      expect(mp4.video!['width'], 320);
      expect(mp4.video!['height'], 180);
      expect(Flicks.toSeconds(mp4.durationFl), closeTo(2, 0.1));
      expect(mp4.fingerprint, isNotEmpty);

      final png = await engine.probe(_fixture('still_64x48.png')).result;
      expect(png.isImage, isTrue);
      expect(png.hasAudio, isFalse);

      final wav = await engine.probe(_fixture('tone_pcm_1s.wav')).result;
      expect(wav.hasVideo, isFalse);
      expect(wav.hasAudio, isTrue);
      final mka = await engine.probe(_fixture('tone_flac_1s.mka')).result;
      expect(mka.hasAudio, isTrue);
    });

    test('probe failures map to F-002 reasons', () async {
      await expectLater(
        engine.probe(p.join(root.path, 'khong-co.mp4')).result,
        throwsA(
          isA<EngineException>().having(
            (e) => e.error,
            'error',
            AcError.notFound,
          ),
        ),
      );
      final junk = File(p.join(root.path, 'hong.mp4'))
        ..writeAsStringSync('not a video ' * 100);
      await expectLater(
        engine.probe(junk.path).result,
        throwsA(
          isA<EngineException>().having(
            (e) => e.error,
            'error',
            anyOf(AcError.corruptFile, AcError.unsupportedFormat),
          ),
        ),
      );
    });

    test('app import flow: probe -> media.add -> timeline, reuse', () async {
      final container = ProviderContainer(
        overrides: [
          ...tempAppOverrides(Directory(p.join(root.path, 'app'))),
          engineProvider.overrideWith((ref) async => engine),
        ],
      );
      addTearDown(container.dispose);
      final paths = await container.read(appPathsProvider.future);
      final repo = ProjectRepository(engine, paths.projectsDir);
      final folder = await repo.create(
        name: 'Nhập thật',
        aspect: ProjectAspect.landscape,
      );

      final sub = container.listen(editorControllerProvider(folder), (_, _) {});
      addTearDown(sub.close);
      await container.read(editorControllerProvider(folder).future);
      final importSub = container.listen(
        mediaImportProvider(folder),
        (_, _) {},
      );
      addTearDown(importSub.close);
      final importer = container.read(mediaImportProvider(folder).notifier);

      final files = [
        _fixture('h264_aac_320x180_2s.mp4'),
        _fixture('tone_pcm_1s.wav'),
        _fixture('still_64x48.png'),
        p.join(root.path, 'khong-co.mp4'),
      ];
      final r = (await importer.importLocators(files, toTimeline: true))!;
      expect(r.added, 3);
      expect(r.failed, 1);
      expect(
        container.read(mediaImportProvider(folder)).failures.single.error,
        AcError.notFound,
      );

      final s = container.read(editorControllerProvider(folder)).requireValue;
      final main = s.timeline.trackById('t_main')!.clips;
      expect(main.map((c) => c.name), [
        'h264_aac_320x180_2s.mp4',
        'still_64x48.png',
      ]);
      expect(main.first.hasAudio, isTrue);
      expect(main.first.sourceSize.width, 320);
      expect(main.first.sourceSize.height, 180);
      expect(Flicks.toSeconds(main[1].durationFl), closeTo(3, 0.01));
      final audio = s.timeline.tracks
          .firstWhere((t) => t.kind == TrackKind.audio)
          .clips;
      expect(audio.single.name, 'tone_pcm_1s.wav');
      expect(s.media.map((m) => m.kind), [
        MediaKind.video,
        MediaKind.audio,
        MediaKind.image,
      ]);

      // Same content again: reused, no second media entry (F-002 3).
      final again = (await importer.importLocators([
        _fixture('h264_aac_320x180_2s.mp4'),
      ]))!;
      expect(again.reused, 1);
      expect(
        container.read(editorControllerProvider(folder)).requireValue.media,
        hasLength(3),
      );
    });
  });
}
