// Child clips on the native engine (F-074): a highlight project from a
// range of a 16:9 project, titles, fonts, and files of exactly the range.

import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:autocut/features/editor/domain/subclip.dart';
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

  test('16:9 project -> highlight project -> file', skip: skip, () async {
    final root = Directory.systemTemp.createTempSync('autocut_subclips_');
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
    final projects = Directory(p.join(root.path, 'projects'))..createSync();
    final repo = ProjectRepository(engine, projects.path);
    final folder = await repo.create(
      name: 'Live 12-12',
      aspect: ProjectAspect.landscape,
      creatorId: 'PewPew',
    );
    final src = (await engine.openProject(repo.dirOf(folder))).handle;
    final probe = await engine.probe(fixture).result;
    final media = await engine.execute(src, {
      'cmd': 'media.add',
      'locator': fixture,
      'probe': probe.json,
    });
    for (var i = 0; i < 3; i++) {
      await engine.execute(src, {
        'cmd': 'clip.insert',
        'mediaId': media['mediaId'],
      });
    }
    final doc = await engine.getJson(src, 'project');
    expect(HighlightOptions.fromJson(doc).createdAt, isNotNull);

    final made = await repo.createFromRange(
      name: 'Live 12-12 Highlight',
      document: doc,
      startFl: Flicks.fromSeconds(1),
      endFl: Flicks.fromSeconds(5),
      title: 'Có nên\nnghỉ việc?',
    );
    expect(
      (await engine.getJson(src, 'project'))['tracks'],
      doc['tracks'],
      reason: 'the original stays',
    );
    await engine.closeProject(src);

    final h = (await engine.openProject(repo.dirOf(made))).handle;
    final now = await engine.getJson(h, 'project');
    expect((now['settings']! as Map)['aspect'], '9:16');
    expect(now['creatorId'], 'PewPew');
    expect(now['createdAt'], doc['createdAt']);
    final clip = Subclip.listFrom(now).single;
    expect(clip.durationFl, Flicks.fromSeconds(4));
    expect(clip.titleText, 'Có nên nghỉ việc?');
    expect(clip.titleClipId, isNotNull);

    final font = await engine.execute(h, {
      'cmd': 'subclip.set_title_font',
      'font': const FontRef(family: 'Be Vietnam Pro', weight: 700).toJson(),
    });
    expect(font['updated'], 1);

    final out = p.join(root.path, 'HL01.mp4');
    await engine
        .startExport(
          h,
          ExportSettings(
            shortSide: 720,
            fps: FrameRate.fps(30),
            quality: 'low',
            rangeFl: (Flicks.fromSeconds(1), Flicks.fromSeconds(3)),
            document: await engine.getJson(h, 'project'),
          ),
          out,
        )
        .result;
    final r = await engine.probe(out).result;
    expect(Flicks.toSeconds(r.durationFl), closeTo(2, 0.05));
    await engine.closeProject(h);
  });
}
