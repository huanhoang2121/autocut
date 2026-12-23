// FE-9 through FfiEngine (engine BE-8, Windows, FFmpeg): capabilities off
// the UI isolate, estimate, a real MP4 export with progress and the encoder
// result, cancel. Skipped without an FFmpeg engine DLL.

import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:autocut/features/export/application/export_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

String _fixture(String name) =>
    File('../engine/tests/fixtures/media/$name').absolute.path;

const _mp4 = 'h264_aac_320x180_2s.mp4';

/// Pixels in the colour of the title strip in a frame of [video] at 0.5 s.
Future<int> _yellowPixels(FfiEngine engine, String video) async {
  final frame = engine.events.firstWhere(
    (e) => e.type == EngineEventType.thumbnailReady,
  );
  await engine
      .thumbnails(
        ThumbnailRequest(
          locator: video,
          timesFl: [Flicks.fromSeconds(0.5)],
          maxWidth: 360,
          maxHeight: 640,
        ),
      )
      .result;
  final e = await frame;
  final d = e.data!;
  final px = e.buffer!;
  final stride = d['stride']! as int;
  var n = 0;
  for (var y = 0; y < (d['height']! as int); y++) {
    for (var x = 0; x < (d['width']! as int); x++) {
      final i = y * stride + x * 4;
      if (px[i] > 200 && px[i + 1] > 160 && px[i + 2] < 90) n++;
    }
  }
  return n;
}

void main() {
  final dll = findEngineDll(ffmpegOnly: true);
  final skip = dll == null
      ? 'no FFmpeg engine DLL (engine/build/windows-msvc-*-ffmpeg)'
      : (!File(_fixture(_mp4)).existsSync() ? 'fixtures missing' : null);

  late FfiEngine engine;
  late Directory root;
  late ProjectHandle project;

  setUpAll(() async {
    if (skip != null) return;
    root = Directory.systemTemp.createTempSync('autocut_export_');
    engine = FfiEngine(libraryPath: dll);
    await engine.initialize(
      EngineConfig(
        appDataDir: p.join(root.path, 'Autocut'),
        cacheDir: p.join(root.path, 'Cache'),
      ),
    );
    project = await engine.createProject(
      p.join(root.path, 'P'),
      name: 'Xuất thử',
      aspect: ProjectAspect.landscape,
    );
    final probe = await engine.probe(_fixture(_mp4)).result;
    final added = await engine.execute(project, {
      'cmd': 'media.add',
      'locator': _fixture(_mp4),
      'probe': probe.json,
    });
    await engine.execute(project, {
      'cmd': 'clip.insert',
      'mediaId': added['mediaId'],
    });
  });

  tearDownAll(() async {
    if (skip != null) return;
    await engine.closeProject(project);
    await engine.dispose();
    try {
      root.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may hold a handle briefly.
    }
  });

  group('FfiEngine export (BE-8)', skip: skip, () {
    test('capabilities: system H.264 encoder reported', () async {
      final caps = ExportCaps.fromJson(await engine.getCapabilities());
      expect(caps.fast, isTrue);
      // Cached afterwards.
      expect(
        identical(
          await engine.getCapabilities(),
          await engine.getCapabilities(),
        ),
        isTrue,
      );
    });

    test('estimate follows the canvas aspect', () async {
      final r = await engine.estimateExport(
        project,
        const ExportSettings(shortSide: 360),
      );
      expect(r['width'], 640);
      expect(r['height'], 360);
      expect((r['estimatedBytes'] as num), greaterThan(0));
    });

    test('export writes an MP4 with progress and encoder info', () async {
      final out = uniqueExportPath(root.path, 'Xuất thử');
      final task = engine.startExport(
        project,
        const ExportSettings(shortSide: 360),
        out,
      );
      final progress = <double>[];
      final sub = task.progress.listen((e) => progress.add(e.progress));
      final r = await task.result.timeout(const Duration(seconds: 60));
      await sub.cancel();
      expect(r['path'], out);
      expect(File(out).existsSync(), isTrue);
      expect(File(out).lengthSync(), greaterThan(1000));
      expect(r['width'], 640);
      final enc = (r['encoder'] as Map).cast<String, Object?>();
      expect(enc['requested'], 'system');
      expect(enc['used'], isNotEmpty);
      expect(enc['fallback'], isA<bool>());
      // Next export of the same name gets _v2 (engine would overwrite).
      expect(
        p.basename(uniqueExportPath(root.path, 'Xuất thử')),
        'Xuất thử_v2.mp4',
      );
    });

    test('title over a video is exported', () async {
      final dir = p.join(root.path, 'T');
      final h = await engine.createProject(dir, name: 'T');
      final src = _fixture(_mp4);
      final probe = await engine.probe(src).result;
      final added = await engine.execute(h, {
        'cmd': 'media.add',
        'locator': src,
        'probe': probe.json,
      });
      await engine.execute(h, {
        'cmd': 'clip.insert',
        'mediaId': added['mediaId'],
      });
      Future<String> export(String name) async {
        final out = p.join(root.path, '$name.mp4');
        await engine
            .startExport(h, const ExportSettings(shortSide: 360), out)
            .result
            .timeout(const Duration(minutes: 2));
        return out;
      }

      final plain = await _yellowPixels(engine, await export('plain'));
      await engine.execute(h, {
        'cmd': 'text.add',
        'preset': TextPresets.highlightTitle,
        'content': 'Người yêu cũ nhắn tin\nlúc nửa đêm',
        'atFl': 0,
      });
      final out = await export('title');
      expect(await _yellowPixels(engine, out), greaterThan(plain + 500));
      await engine.closeProject(h);
    });

    test('cancel stops the export and leaves no file', () async {
      final out = p.join(root.path, 'cancel.mp4');
      final task = engine.startExport(
        project,
        const ExportSettings(shortSide: 1080, fps: FrameRate.fps(60)),
        out,
      );
      await engine.cancelTask(task.id);
      await expectLater(task.result, throwsA(isA<TaskCancelledException>()));
      expect(File(out).existsSync(), isFalse);
      expect(File('$out.part').existsSync(), isFalse);
    });

    test('empty timeline: readable INVALID_STATE', () async {
      final empty = await engine.createProject(
        p.join(root.path, 'E'),
        name: 'Rỗng',
      );
      await expectLater(
        engine
            .startExport(
              empty,
              const ExportSettings(),
              p.join(root.path, 'e.mp4'),
            )
            .result,
        throwsA(
          isA<EngineException>().having(
            (e) => e.error,
            'error',
            AcError.invalidState,
          ),
        ),
      );
      await engine.closeProject(empty);
    });
  });
}
