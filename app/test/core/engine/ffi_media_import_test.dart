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
import 'package:autocut/features/media/application/media_relink.dart';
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

    test('a file that is gone is told and can be relinked (F-001 6)', () async {
      final container = ProviderContainer(
        overrides: [
          ...tempAppOverrides(Directory(p.join(root.path, 'app2'))),
          engineProvider.overrideWith((ref) async => engine),
        ],
      );
      addTearDown(container.dispose);
      final paths = await container.read(appPathsProvider.future);
      final repo = ProjectRepository(engine, paths.projectsDir);
      final folder = await repo.create(
        name: 'Thiếu tệp',
        aspect: ProjectAspect.landscape,
      );
      final old = Directory(p.join(root.path, 'cu'))..createSync();
      final moved = Directory(p.join(root.path, 'moi'))..createSync();
      const names = ['h264_aac_320x180_2s.mp4', 'tone_pcm_1s.wav'];
      for (final n in names) {
        File(_fixture(n)).copySync(p.join(old.path, n));
        File(_fixture(n)).copySync(p.join(moved.path, n));
      }
      final provider = editorControllerProvider(folder);
      var sub = container.listen(provider, (_, _) {});
      await container.read(provider.future);
      final importSub = container.listen(
        mediaImportProvider(folder),
        (_, _) {},
      );
      await container.read(mediaImportProvider(folder).notifier).importLocators(
        [for (final n in names) p.join(old.path, n)],
        toTimeline: true,
      );
      importSub.close();
      sub.close();
      container.invalidate(provider);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      old.deleteSync(recursive: true);

      sub = container.listen(provider, (_, _) {});
      addTearDown(sub.close);
      await container.read(provider.future);
      List<MediaItem> media() => container.read(provider).requireValue.media;
      Future<void> until(bool Function() done) async {
        for (var i = 0; i < 100 && !done(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      }

      await until(() => media().every((m) => m.offline));
      expect(media().map((m) => m.offline), [true, true]);

      final relinker = MediaRelinker(container.read(provider.notifier));
      final file = p.join(moved.path, names.first);
      final probe = await relinker.probe(file);
      expect(relinkMatch(media().first, probe), RelinkMatch.same);
      final others = await relinker.others([media().last], file);
      expect(others.single.mediaId, media().last.id);
      final cut = await relinker.apply([
        (mediaId: media().first.id, locator: file, probe: probe, force: false),
        ...others,
      ]);
      expect(cut, 0);
      await until(() => media().every((m) => !m.offline));
      expect(media().map((m) => m.offline), [false, false]);
      expect(media().first.locator, file);

      // One step back: both are gone again.
      await container.read(provider.notifier).undo();
      await until(() => media().every((m) => m.offline));
      expect(media().map((m) => m.offline), [true, true]);
    });
  });
}
