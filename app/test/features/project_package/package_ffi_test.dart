// A project packed and unpacked again by the native engine (F-073). Skips
// itself while the engine has no packages yet.

import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:autocut/core/engine/media_ranges.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/editor/domain/trim_limits.dart';
import 'package:autocut/features/projects/data/project_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

void main() {
  final dll = findEngineDll(ffmpegOnly: true);
  final fixture = File('../engine/tests/fixtures/media/h264_aac_320x180_2s.mp4')
      .absolute
      .path;
  final skip = dll == null || !File(fixture).existsSync()
      ? 'no FFmpeg engine DLL or fixture'
      : null;

  test('export -> import -> delete', skip: skip, () async {
    final root = Directory.systemTemp.createTempSync('autocut_package_');
    final engine = FfiEngine(libraryPath: dll);
    await engine.initialize(
      EngineConfig(
        appDataDir: p.join(root.path, 'Autocut'),
        cacheDir: p.join(root.path, 'Cache'),
      ),
    );
    addTearDown(() async {
      await engine.dispose();
      try {
        root.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows may hold a handle briefly.
      }
    });
    if (!engine.canPackage) {
      // An engine from before ABI 0.12: refused in words the app knows.
      await expectLater(
        engine.estimatePackage(root.path).result,
        throwsA(
          isA<EngineException>().having(
            (e) => e.error,
            'error',
            AcError.notImplemented,
          ),
        ),
      );
      return markTestSkipped('engine without packages (ABI < 0.12)');
    }

    final projects = Directory(p.join(root.path, 'Autocut', 'projects'))
      ..createSync(recursive: true);
    final out = Directory(p.join(root.path, 'out'))..createSync();
    // A copy of its own: the source is taken away below.
    final media = File(fixture).copySync(p.join(root.path, 'Cảnh 1.mp4'));
    final repo = ProjectRepository(engine, projects.path);
    final folder = await repo.create(
      name: 'Cáo Đỏ',
      aspect: ProjectAspect.landscape,
    );
    final h = (await engine.openProject(repo.dirOf(folder))).handle;
    final probe = await engine.probe(media.path).result;
    final added = await engine.execute(h, {
      'cmd': 'media.add',
      'locator': media.path,
      'probe': probe.json,
    });
    for (var i = 0; i < 2; i++) {
      await engine.execute(h, {
        'cmd': 'clip.insert',
        'mediaId': added['mediaId'],
      });
    }
    await engine.saveProjectNow(h);

    final PackageEstimate estimate;
    try {
      estimate = await engine
          .estimatePackage(repo.dirOf(folder), destination: out.path)
          .result;
    } on EngineException catch (e) {
      if (e.error != AcError.notImplemented) rethrow;
      return markTestSkipped('packages are not implemented yet');
    }
    expect(estimate.clipCount, 2);
    expect(estimate.missingMedia, isEmpty);
    expect(
      estimate.bytes[PackageKind.full],
      greaterThanOrEqualTo(media.lengthSync()),
    );
    expect(estimate.destination!.fits, contains(PackageKind.full));

    // Exported while the project is open.
    final target = p.join(out.path, 'goi.acpkg');
    final task = engine.exportPackage(
      repo.dirOf(folder),
      PackageExportRequest(outputPath: target, thorough: true),
    );
    final result = await task.result;
    expect(result.verified, PackageVerified.full);
    expect(File(result.path).lengthSync(), result.bytes);
    final again = await engine
        .exportPackage(
          repo.dirOf(folder),
          PackageExportRequest(outputPath: target),
        )
        .result;
    expect(p.basename(again.path), 'goi (2).acpkg');

    final seen = await engine
        .inspectPackage(result.path, projectsDir: projects.path)
        .result;
    expect(seen.projectName, 'Cáo Đỏ');
    expect(seen.mediaCount, 1);
    expect(seen.existingProjects, ['Cáo Đỏ']);
    expect(seen.fits, isTrue);
    await engine.closeProject(h);

    // The original is gone: the import must live on its own copy.
    media.deleteSync();
    final imported = await engine
        .importPackage(
          result.path,
          projectsDir: projects.path,
          name: 'Cáo Đỏ (nhập)',
        )
        .result;
    expect(imported.awaiting, isFalse);
    expect(imported.name, 'Cáo Đỏ (nhập)');
    expect(imported.missingMedia, isEmpty);
    final list = await repo.list();
    expect(list, hasLength(2));
    final entry = list.singleWhere((s) => s.name == 'Cáo Đỏ (nhập)');
    expect(entry.importedFrom, isNotNull);
    expect(entry.clipCount, 2);
    final h2 = (await engine.openProject(imported.projectDir)).handle;
    await engine.closeProject(h2);

    final owned = await engine.queryOwnedMedia(imported.projectDir);
    expect(owned.complete, isTrue);
    expect(owned.count, 1);
    await engine.deleteProject(imported.projectDir, deleteOwnedMedia: true);
    expect(await repo.list(), hasLength(1));

    // Not a package, and one cut short.
    final other = File(p.join(out.path, 'x.acpkg'))..writeAsStringSync('no');
    await expectLater(
      engine.inspectPackage(other.path, projectsDir: projects.path).result,
      throwsA(
        isA<EngineException>().having(
          (e) => e.error,
          'error',
          AcError.unsupportedFormat,
        ),
      ),
    );
  }, timeout: const Timeout(Duration(minutes: 3)));

  test(
    'used parts only: export -> import -> trim -> relink',
    skip: skip,
    () async {
      final root = Directory.systemTemp.createTempSync('autocut_parts_');
      final engine = FfiEngine(libraryPath: dll);
      await engine.initialize(
        EngineConfig(
          appDataDir: p.join(root.path, 'Autocut'),
          cacheDir: p.join(root.path, 'Cache'),
        ),
      );
      addTearDown(() async {
        await engine.dispose();
        try {
          root.deleteSync(recursive: true);
        } on FileSystemException {
          // Windows may hold a handle briefly.
        }
      });
      if (engine.abiVersion.$2 < 13) {
        return markTestSkipped(
          'engine without used-ranges packages (ABI < 0.13)',
        );
      }
      int fl(num s) => Flicks.fromSeconds(s);
      final projects = Directory(p.join(root.path, 'Autocut', 'projects'))
        ..createSync(recursive: true);
      final out = Directory(p.join(root.path, 'out'))..createSync();
      final repo = ProjectRepository(engine, projects.path);

      Future<String> add(ProjectHandle h, String path) async {
        final probe = await engine.probe(path).result;
        final r = await engine.execute(h, {
          'cmd': 'media.add',
          'locator': path,
          'probe': probe.json,
        });
        return r['mediaId']! as String;
      }

      // The fixture lasts 2 s, no more than the padding: 30 s are made of it.
      final maker = await repo.create(
        name: 'Dài',
        aspect: ProjectAspect.landscape,
      );
      final hm = (await engine.openProject(repo.dirOf(maker))).handle;
      final short = await add(hm, fixture);
      for (var i = 0; i < 15; i++) {
        await engine.execute(hm, {'cmd': 'clip.insert', 'mediaId': short});
      }
      final original = p.join(root.path, 'Buổi live.mp4');
      await engine
          .startExport(hm, const ExportSettings(shortSide: 360), original)
          .result
          .timeout(const Duration(minutes: 2));
      await engine.closeProject(hm);

      final folder = await repo.create(
        name: 'Từng đoạn',
        aspect: ProjectAspect.landscape,
      );
      final h = (await engine.openProject(repo.dirOf(folder))).handle;
      final media = await add(h, original);
      // Never used: stays behind.
      await add(h, fixture);
      for (final (a, b) in [(8, 10), (20, 22)]) {
        await engine.execute(h, {
          'cmd': 'clip.insert',
          'mediaId': media,
          'srcInFl': fl(a),
          'srcOutFl': fl(b),
        });
      }
      await engine.saveProjectNow(h);
      await engine.closeProject(h);

      const used = PackageKind.usedRanges;
      final estimate = await engine
          .estimatePackage(repo.dirOf(folder), destination: out.path)
          .result;
      expect(estimate.partialMedia, isFalse);
      expect(estimate.wholeMedia, isEmpty);
      expect(estimate.bytes[used], lessThan(estimate.bytes[PackageKind.full]!));

      final made = await engine
          .exportPackage(
            repo.dirOf(folder),
            PackageExportRequest(
              outputPath: p.join(out.path, 'doan.acpkg'),
              kind: used,
              thorough: true,
            ),
          )
          .result;
      expect(made.partialMedia, isTrue);
      expect(made.verified, PackageVerified.full);
      expect(made.bytes, closeTo(estimate.bytes[used]!, made.bytes * 0.1));

      final seen = await engine
          .inspectPackage(made.path, projectsDir: projects.path)
          .result;
      expect(seen.kind, used);
      expect(seen.partialMedia, isTrue);
      expect(seen.mediaCount, 1);

      final r = await engine
          .importPackage(made.path, projectsDir: projects.path, name: 'Nhập')
          .result;
      expect(r.partialMedia, isTrue);
      final entry = (await repo.list()).singleWhere((s) => s.name == 'Nhập');
      expect(entry.partialMedia, isTrue);

      final h2 = (await engine.openProject(r.projectDir)).handle;
      Future<TimelineModel> model() async =>
          TimelineModel.fromProjectJson(await engine.getJson(h2, 'project'));
      final clips = (await model()).trackById('t_main')!.clips;
      expect(clips, hasLength(2));
      for (final (c, (a, b)) in [(clips[0], (6, 12)), (clips[1], (18, 24))]) {
        expect(c.available, isNotNull);
        expect(Flicks.toSeconds(c.available!.$1), closeTo(a, 0.1));
        expect(Flicks.toSeconds(c.available!.$2), closeTo(b, 0.1));
      }
      Future<JsonMap> trim(int delta) => engine.execute(h2, {
        'cmd': 'clip.trim',
        'clipId': clips.first.id,
        'edge': 'end',
        'deltaFl': delta,
      });
      // As far as the app lets the handle go, the engine holds nothing back.
      final limit = trimLimitsOf(
        clips.first,
        ripples: true,
        frameFl: (await model()).frameFl,
      ).end.$2;
      expect((await trim(limit))['clamped'], isNull);
      expect((await trim(fl(5)))['clamped'], partialMediaRange);
      expect(
        (await model()).trackById('t_main')!.clips.first.endFl,
        clips.first.endFl + limit,
      );
      await expectLater(
        engine.execute(h2, {
          'cmd': 'clip.insert',
          'mediaId': clips.first.mediaId,
          'srcInFl': fl(26),
          'srcOutFl': fl(28),
        }),
        throwsA(
          isA<EngineException>()
              .having((e) => e.error, 'error', AcError.mediaOffline)
              .having((e) => e.message, 'message', partialMediaRange),
        ),
      );

      await engine.execute(h2, {
        'cmd': 'media.relink',
        'mediaId': clips.first.mediaId,
        'locator': original,
        'probe': (await engine.probe(original).result).json,
      });
      expect((await model()).clipById(clips.first.id)!.isPartial, isFalse);
      expect((await trim(fl(5)))['clamped'], isNull);
      await engine.saveProjectNow(h2);
      await engine.closeProject(h2);
      expect(
        (await repo.list()).singleWhere((s) => s.name == 'Nhập').partialMedia,
        isFalse,
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
