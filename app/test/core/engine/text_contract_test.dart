// Text layer contract (engine-api.md 6.7, F-015 / F-074) on FakeEngine and
// the real engine: text.add / text.update, layout flags, fonts, trimming
// both edges, coalesced edits, missing fonts on open. With an FFmpeg engine
// the preview pixels prove that the title is drawn.

import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

const _families = [
  'Anton', 'Baloo 2', 'Be Vietnam Pro', 'Dancing Script', //
  'Francois One',
  'Lexend',
  'Lobster',
  'Lora',
  'Merriweather',
  'Montserrat',
  'Nunito',
  'Oswald',
  'Patrick Hand', 'Paytone One', 'Playfair Display', 'Roboto', 'Texturina',
];

/// An engine DLL with the text layer and its fonts next to it.
String? _textDll() {
  final dll = findEngineDll();
  return dll != null &&
          Directory(p.join(p.dirname(dll), 'resources', 'fonts')).existsSync()
      ? dll
      : null;
}

void main() {
  final dll = _textDll();
  final backends = <(String, EngineApi Function(), String?)>[
    (
      'FakeEngine',
      () => FakeEngine(options: const FakeEngineOptions(persistToDisk: true)),
      null,
    ),
    (
      'FfiEngine',
      () => FfiEngine(libraryPath: dll),
      dll == null ? 'no engine DLL with resources/fonts' : null,
    ),
  ];

  for (final (name, create, skip) in backends) {
    group(name, skip: skip, () {
      late EngineApi e;
      late Directory root;
      late ProjectHandle h;

      setUpAll(() async {
        root = Directory.systemTemp.createTempSync('autocut_text_');
        e = create();
        await e.initialize(
          EngineConfig(
            appDataDir: p.join(root.path, 'Autocut'),
            cacheDir: p.join(root.path, 'Cache'),
          ),
        );
      });
      tearDownAll(() async {
        await e.dispose();
        try {
          root.deleteSync(recursive: true);
        } on FileSystemException {
          // Windows may hold a handle briefly.
        }
      });

      var n = 0;
      setUp(() async {
        h = await e.createProject(p.join(root.path, 'P${n++}'), name: 'T');
      });
      tearDown(() => e.closeProject(h));

      Future<TimelineClip> clip(String id) async =>
          TimelineModel.fromProjectJson(await e.getJson(h, 'project'))
              .clipById(id)!;
      Future<String> add(String content, {int atFl = 0}) async {
        final r = await e.execute(h, {
          'cmd': 'text.add',
          'content': content,
          'atFl': atFl,
        });
        return r['clipId']! as String;
      }

      Matcher fails(String code) => throwsA(
        isA<EngineException>().having((x) => x.message, 'code', contains(code)),
      );

      test('the 17 app fonts are listed, all with Vietnamese', () async {
        final fonts = await e.listFonts().result;
        expect([for (final f in fonts) f.family]..sort(), _families);
        for (final f in fonts) {
          expect(f.source, FontSource.bundled);
          expect(f.supportsVietnamese, isTrue, reason: f.family);
          expect(f.weights, isNotEmpty);
        }
      });

      test('text.add makes a text clip, undo removes it', () async {
        final id = await add('Tiêu đề\nhai dòng', atFl: Flicks.fromSeconds(1));
        final c = await clip(id);
        expect(c.isText, isTrue);
        expect(c.hasAudio, isFalse);
        expect(c.hasVideo, isFalse);
        expect(c.name, 'Tiêu đề hai dòng');
        expect(c.startFl, Flicks.fromSeconds(1));
        expect(c.durationFl, Flicks.fromSeconds(3));
        final o = await e.getJson(h, 'object:$id');
        final layout = TextLayoutInfo.fromJson(o['textLayout']! as Map);
        expect(layout.lines, ['Tiêu đề', 'hai dòng']);
        expect(layout.font.family, 'Texturina');
        expect(layout.fontFallback, isFalse);
        await e.undo(h);
        expect(
          TimelineModel.fromProjectJson(await e.getJson(h, 'project'))
              .clipCount,
          0,
        );
      });

      test('blank text is refused', () async {
        await expectLater(add('  \n '), fails('empty_text'));
        final id = await add('A');
        await expectLater(
          e.execute(h, {'cmd': 'text.update', 'clipId': id, 'content': ' '}),
          fails('empty_text'),
        );
      });

      test('long title is flagged', () async {
        Future<TextLayoutInfo> m(String s) => e.measureText({'content': s});
        expect((await m('Anh chúc mừng')).titleTooLong, isFalse);
        final long = await m('mười hai chữ dài ' * 8);
        expect(long.titleTooLong, isTrue);
        expect(long.lines, hasLength(2));
      });

      test('font: update, back to the preset, missing', () async {
        final id = await add('Phượng');
        final lora = (await e.listFonts().result).firstWhere(
          (f) => f.family == 'Lora',
        );
        await e.execute(h, {
          'cmd': 'text.update',
          'clipId': id,
          'font': lora.refFor(700).toJson(),
        });
        expect((await clip(id)).text!.font, lora.refFor(700));
        final gone = await e.measureText({
          'content': 'Phượng',
          'font': const FontRef(
            family: 'No Such Font 123',
            weight: 400,
          ).toJson(),
        });
        expect(gone.fontFallback, isTrue);
        await e.execute(h, {'cmd': 'text.update', 'clipId': id, 'font': null});
        expect((await clip(id)).text!.font, isNull);
      });

      test('both edges can grow; neighbours stop them', () async {
        final a = await add('A', atFl: Flicks.fromSeconds(2));
        final b = await add('B', atFl: Flicks.fromSeconds(6));
        Future<void> trim(String id, String edge, num s) => e.execute(h, {
          'cmd': 'clip.trim',
          'clipId': id,
          'edge': edge,
          'deltaFl': Flicks.fromSeconds(s),
        });
        await trim(a, 'start', -9);
        expect((await clip(a)).startFl, 0);
        expect((await clip(a)).endFl, Flicks.fromSeconds(5));
        await trim(b, 'start', -9);
        expect((await clip(b)).startFl, Flicks.fromSeconds(5));
        await trim(a, 'end', 9);
        expect((await clip(a)).endFl, Flicks.fromSeconds(5));
      });

      test('coalesced edits: one step, none when nothing changed', () async {
        final id = await add('A');
        Future<int> depth() async => (await e.getHistory(h))['depth']! as int;
        Future<void> type(String s) =>
            e.execute(h, {'cmd': 'text.update', 'clipId': id, 'content': s});
        final before = await depth();
        await e.beginTransaction(h, 'Edit text', coalesce: true);
        await type('AB');
        await type('ABC');
        await e.commitTransaction(h);
        expect(await depth(), before + 1);
        await e.beginTransaction(h, 'Edit text', coalesce: true);
        await type('X');
        await type('ABC');
        await e.commitTransaction(h);
        expect(await depth(), before + 1);
        await e.undo(h);
        expect((await clip(id)).text!.content, 'A');
      });

      test('opening a project reports fonts not on this machine', () async {
        final dir = p.join(root.path, 'Missing');
        final m = await e.createProject(dir, name: 'M');
        final r = await e.execute(m, {
          'cmd': 'text.add',
          'content': 'Phượng',
          'font': const FontRef(
            family: 'Only On Another Machine',
            weight: 700,
            source: FontSource.system,
            path: 'Z:/none.ttf',
          ).toJson(),
        });
        await e.closeProject(m);
        final opened = await e.openProject(dir);
        final missing = MissingFont.fromWarnings(opened.warnings);
        expect(missing, hasLength(1));
        expect(missing.single.font.family, 'Only On Another Machine');
        expect(missing.single.clipIds, [r['clipId']]);
        expect(missing.single.fallback.family, isNotEmpty);
        await e.closeProject(opened.handle);
      });
    });
  }

  final previewDll = dll != null && engineDllHasFfmpeg(dll) ? dll : null;
  test('FfiEngine draws the title on the preview', () async {
    final root = Directory.systemTemp.createTempSync('autocut_text_px_');
    final e = FfiEngine(libraryPath: previewDll);
    await e.initialize(
      EngineConfig(
        appDataDir: p.join(root.path, 'Autocut'),
        cacheDir: p.join(root.path, 'Cache'),
      ),
    );
    final h = await e.createProject(p.join(root.path, 'P'), name: 'T');
    final preview = await e.createPreview(h, enableAudio: false);
    const w = 270, hh = 480;
    e.setPreviewOutputCpu(preview, w, hh);
    Future<int> yellow() async {
      final before = e.previewStats(preview)['framesPresented']! as int;
      e.seekPreview(preview, Flicks.fromSeconds(1));
      final sw = Stopwatch()..start();
      while (e.previewStats(preview)['framesPresented']! as int <= before) {
        if (sw.elapsed > const Duration(seconds: 10)) fail('no frame');
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      final b = await e.readPreviewPixels(preview, w, hh);
      var count = 0;
      for (var i = 0; i < b.length; i += 4) {
        if (b[i] > 200 && b[i + 1] > 160 && b[i + 2] < 90) count++;
      }
      return count;
    }

    expect(await yellow(), 0);
    await e.execute(h, {
      'cmd': 'text.add',
      'content': 'Anh chúc mừng sinh nhật',
    });
    // The strip colour of hl_yellow_v1 (#F9D308).
    expect(await yellow(), greaterThan(500));
    await e.destroyPreview(preview);
    await e.closeProject(h);
    await e.dispose();
    try {
      root.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may hold a handle briefly.
    }
  }, skip: previewDll == null ? 'no FFmpeg engine DLL with fonts' : null);
}
