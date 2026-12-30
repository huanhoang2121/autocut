// Frames of the native engine for thumbnails (F-066 2): the source file at
// its own size, and the project as it is built.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:autocut/features/projects/data/project_repository.dart';
import 'package:autocut/features/thumbnail/application/frame_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final dll = findEngineDll(ffmpegOnly: true);
  final fixture = File('../engine/tests/fixtures/media/h264_aac_320x180_2s.mp4')
      .absolute
      .path;
  final skip = dll == null || !File(fixture).existsSync()
      ? 'no FFmpeg engine DLL or fixture'
      : null;

  test('source frame and built frame', skip: skip, () async {
    final root = Directory.systemTemp.createTempSync('autocut_thumb_');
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
    Future<List<int>> bytes(ui.Image i) async =>
        (await i.toByteData())!.buffer.asUint8List();
    int light(List<int> px) => px.fold(0, (a, b) => a + b);

    final at = Flicks.fromSeconds(1);
    final a = await grabSourceFrame(engine, fixture, at);
    expect((a.width, a.height), (320, 180), reason: 'its own size');
    final again = await grabSourceFrame(engine, fixture, at);
    expect(await bytes(again), await bytes(a));
    final other = await grabSourceFrame(
      engine,
      fixture,
      at + Flicks.perSecond ~/ 2,
    );
    expect(await bytes(other), isNot(await bytes(a)));
    await expectLater(
      grabSourceFrame(engine, p.join(root.path, 'none.mp4'), at),
      throwsA(isA<EngineException>()),
    );

    final repo = ProjectRepository(
      engine,
      (Directory(p.join(root.path, 'projects'))..createSync()).path,
    );
    final folder = await repo.create(
      name: 'x',
      aspect: ProjectAspect.landscape,
    );
    final h = (await engine.openProject(repo.dirOf(folder))).handle;
    final media = await engine.execute(h, {
      'cmd': 'media.add',
      'locator': fixture,
      'probe': (await engine.probe(fixture).result).json,
    });
    await engine.execute(h, {
      'cmd': 'clip.insert',
      'mediaId': media['mediaId'],
    });
    final frames = BuiltFrames(engine, h, const ui.Size(1920, 1080));
    final full = await frames.grab(at);
    expect((full.width, full.height), (1920, 1080));
    expect(light(await bytes(full)), greaterThan(1920 * 1080 * 255));
    // Several asked at once: each gets its own time.
    final many = await Future.wait([
      for (final t in [0.2, 0.9, 1.6])
        frames.grab(Flicks.fromSeconds(t), maxSide: 480),
    ]);
    expect(many.map((i) => (i.width, i.height)).toSet(), {(480, 270)});
    expect(await bytes(many[0]), isNot(await bytes(many[2])));
    await frames.dispose();
    await engine.closeProject(h);
  });
}
