// Thumbnail editor on the fake engine (F-066): making, changing, undo,
// saving and export through the real screens.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:autocut/app.dart';
import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/platform/media_picker.dart';
import 'package:autocut/core/platform/system_shell.dart';
import 'package:autocut/core/router/app_router.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/projects/application/projects_controller.dart';
import 'package:autocut/features/thumbnail/application/thumb_assets.dart';
import 'package:autocut/features/thumbnail/application/thumb_controller.dart';
import 'package:autocut/features/thumbnail/data/thumb_store.dart';
import 'package:autocut/features/thumbnail/domain/thumb_model.dart';
import 'package:autocut/features/thumbnail/domain/thumb_templates.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../audio_harness.dart' show FakeShell;
import '../../helpers.dart';

/// Swear words like the real engine finds them.
class _Engine extends FakeEngine {
  _Engine() : super(options: const FakeEngineOptions(persistToDisk: true));

  final asked = <ThumbnailRequest>[];
  bool failFrames = false;

  @override
  EngineTask<void> thumbnails(ThumbnailRequest request) {
    if (request.accurate) asked.add(request);
    if (failFrames && request.maxWidth == maxPictureSide) {
      throw const EngineException(AcError.decoder, 'test');
    }
    // A frame as large as a video, not as the limit.
    final small = request.maxWidth > 960;
    return super.thumbnails(
      ThumbnailRequest(
        locator: request.locator,
        timesFl: request.timesFl,
        maxWidth: small ? 192 : 32,
        maxHeight: small ? 108 : 18,
        accurate: request.accurate,
      ),
    );
  }

  @override
  Future<JsonMap> matchProfanity({List<JsonMap>? words, JsonMap? list}) async =>
      {
        ...await super.matchProfanity(words: words, list: list),
        'matches': [
          for (final (i, w) in (words ?? const <JsonMap>[]).indexed)
            if ('${w['text']}'.toLowerCase().startsWith('bậy'))
              {'first': i, 'count': 1, 'entry': 'x', 'selected': true},
        ],
      };
}

class _App {
  _App(this.tester, this.c, this.folder, this.engine, this.picker, this.root);

  final WidgetTester tester;
  final ProviderContainer c;
  final String folder;
  final _Engine engine;
  final FakeMediaPicker picker;
  final Directory root;

  ThumbState get s => c.read(thumbProvider(folder));
  ThumbController get ctrl => c.read(thumbProvider(folder).notifier);
  ThumbVariant get v => s.current!;
  ThumbLayer slot(String name) => v.layers.firstWhere((l) => l.slot == name);
  String get dir => p.join(
    c.read(projectRepositoryProvider).requireValue.dirOf(folder),
    'thumbnails',
  );

  /// Files and pictures need real time, the fake engine needs pumps.
  Future<void> until(bool Function() ok) async {
    for (final sw = Stopwatch()..start(); !ok() && sw.elapsed.inSeconds < 20;) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(ok(), isTrue);
    await tester.pump();
  }

  Finder key(String k) => find.byKey(ValueKey(k));

  Future<void> tap(String k) async {
    await tester.ensureVisible(key(k).first);
    await tester.pump();
    await tester.tap(key(k).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> press(LogicalKeyboardKey k, {bool ctrl = false}) async {
    if (ctrl) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(k);
    if (ctrl) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> template(String id, {bool apply = false}) async {
    await tap('thumb-template-$id');
    await tap('thumb-${apply ? 'apply' : 'new'}-$id');
    await until(() => s.current?.template == id);
  }

  Future<void> picture(String name, int w, int h, {bool alpha = false}) async {
    final path = p.join(root.path, name);
    await tester.runAsync(() async {
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      canvas.drawRect(
        alpha
            ? Rect.fromLTWH(w * .3, 0, w * .4, h * 1.0)
            : Rect.fromLTWH(0, 0, w * 1.0, h * 1.0),
        Paint()..color = const Color(0xFF3366CC),
      );
      final img = rec.endRecording().toImageSync(w, h);
      File(path).writeAsBytesSync(await pngOf(img));
    });
    picker.next = [path];
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    c.dispose();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }
}

Future<_App> _open(
  WidgetTester tester, {
  Size size = const Size(1440, 1000),
  String? route,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final root = makeTempRoot();
  final engine = _Engine();
  final picker = FakeMediaPicker();
  final video = File(p.join(root.path, '12252026_live.mp4'))
    ..writeAsStringSync('x');
  final c = ProviderContainer(
    overrides: [
      ...tempAppOverrides(root),
      engineProvider.overrideWith((ref) async {
        ref.onDispose(engine.dispose);
        await engine.initialize(await ref.watch(engineConfigProvider.future));
        return engine;
      }),
      mediaPickerProvider.overrideWithValue(picker),
      systemShellProvider.overrideWithValue(FakeShell()),
    ],
  );
  late String folder;
  await tester.runAsync(() async {
    await c.read(engineProvider.future);
    folder = await c
        .read(projectsControllerProvider.notifier)
        .create(name: 'Buổi live', aspect: ProjectAspect.landscape);
    final h = await engine.openProject(
      (await c.read(projectRepositoryProvider.future)).dirOf(folder),
    );
    final m = await engine.execute(h.handle, {
      'cmd': 'media.add',
      'locator': video.path,
      'probe': engine.probeSync(video.path),
    });
    await engine.execute(h.handle, {
      'cmd': 'clip.insert', 'mediaId': m['mediaId'], //
    });
    await engine.closeProject(h.handle);
  });
  await tester.pumpWidget(
    UncontrolledProviderScope(container: c, child: const AutocutApp()),
  );
  c.read(appRouterProvider).go(route ?? AppRoutes.thumbnail(folder));
  final app = _App(tester, c, folder, engine, picker, root);
  await tester.pump();
  await app.until(
    () => c.read(editorControllerProvider(folder)).hasValue && !app.s.loading,
  );
  return app;
}

void main() {
  testWidgets('from nothing to a finished picture', (tester) async {
    final a = await _open(tester);
    expect(a.key('thumb-start-blank'), findsOneWidget);
    await a.template(templateOutdoor);
    expect(a.v.name, 'Phương án 1');
    expect(a.v.emptySlots, 2);

    // The frame under the marker, at the size of the source.
    await a.tap('thumb-step-sn');
    await a.tap('thumb-step-fn');
    await a.tap('thumb-take');
    await a.until(() => a.slot('photo').file != null && !a.s.busy);
    final src = a.slot('photo').source!;
    expect(src.kind, 'raw');
    final frame = Flicks.perSecond ~/ 30;
    expect(src.timeFl ~/ frame, 31);
    expect(a.engine.asked.last.maxWidth, maxPictureSide);
    expect(File(p.join(a.dir, a.slot('photo').file!)).existsSync(), isTrue);

    a.ctrl.select(a.slot('title').id);
    await tester.pump();
    await tester.enterText(a.key('thumb-text'), 'nhiệm vụ\ntân thủ');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(a.v.emptySlots, 0);

    // Saved by itself, and there again with a new start.
    final file = File(p.join(a.dir, 'thumbnails.json'));
    await a.until(
      () => file.existsSync() && file.readAsStringSync().contains('tân thủ'),
    );
    final saved = jsonDecode(
      File(p.join(a.dir, 'thumbnails.json')).readAsStringSync(),
    );
    expect(saved['variants'][0]['layers'][3]['text'], 'nhiệm vụ\ntân thủ');
    a.c.invalidate(thumbProvider(a.folder));
    await tester.pump();
    await a.until(() => !a.s.loading);
    expect(a.slot('title').text, 'nhiệm vụ\ntân thủ');
    expect(a.s.canUndo, isFalse);

    // Export: beside the video, never over another file.
    for (var i = 0; i < 2; i++) {
      await a.tap('thumb-export');
      await a.tap('thumb-export-run');
      await a.until(
        () =>
            tester
                .widgetList<TextButton>(a.key('thumb-export-close'))
                .every((b) => b.onPressed != null) &&
            find.textContaining('Đã lưu').evaluate().isNotEmpty,
      );
      await a.tap('thumb-export-close');
    }
    for (final n in ['', '_2']) {
      final f = File(p.join(a.root.path, 'Buổi live_thumb_Phương án 1$n.jpg'));
      expect(f.existsSync(), isTrue, reason: n);
      final img = (await tester.runAsync(
        () => decodePicture(f.readAsBytesSync()),
      ))!;
      expect((img.width, img.height), (1280, 720));
    }
    expect(tester.takeException(), isNull);
    await a.close();
  });

  testWidgets('dragging, keys and undo', (tester) async {
    final a = await _open(tester);
    await a.tap('thumb-start-blank');
    await a.until(() => a.s.current != null);
    await a.tap('thumb-add-shape');
    await tester.tap(find.text('Hình chữ nhật'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final id = a.s.selectedId!;
    expect(a.v.layer(id)!.x, .5);

    final canvas = tester.getCenter(a.key('thumb-canvas'));
    final g = await tester.startGesture(canvas);
    for (var i = 1; i <= 10; i++) {
      await g.moveBy(const Offset(12, 4));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final moved = a.v.layer(id)!;
    expect(moved.x, greaterThan(.55));
    await a.press(LogicalKeyboardKey.keyZ, ctrl: true);
    expect(a.v.layer(id)!.x, .5, reason: 'one drag, one step');
    await a.press(LogicalKeyboardKey.keyY, ctrl: true);
    expect(a.v.layer(id)!.x, moved.x);

    final before = a.v.layer(id)!.x;
    await a.press(LogicalKeyboardKey.arrowRight);
    expect((a.v.layer(id)!.x - before) * 1280, closeTo(1, 1e-6));

    await a.press(LogicalKeyboardKey.keyD, ctrl: true);
    expect(a.v.layers, hasLength(2));
    await a.press(LogicalKeyboardKey.bracketLeft, ctrl: true);
    expect(a.v.layers.first.id, a.s.selectedId);
    await a.press(LogicalKeyboardKey.keyH);
    expect(a.s.selected!.hidden, isTrue);
    await a.press(LogicalKeyboardKey.delete);
    expect(a.v.layers, hasLength(1));
    await a.press(LogicalKeyboardKey.escape);
    expect(a.s.selectedId, isNull);

    // A locked layer does not move.
    a.ctrl.editLayer(id, {'locked': true});
    a.ctrl.select(id);
    final x = a.v.layer(id)!.x;
    await a.press(LogicalKeyboardKey.arrowRight);
    expect(a.v.layer(id)!.x, x);
    await a.close();
  });

  testWidgets('words: own colours, banned words', (tester) async {
    final a = await _open(tester);
    await a.template(templateLive);
    a.ctrl.select(a.slot('title').id);
    await tester.pump();
    await tester.enterText(a.key('thumb-text'), 'cảm giác mạnh');
    await tester.pump(const Duration(milliseconds: 100));
    expect(a.slot('title').wordFills.keys, [2]);
    await a.tap('thumb-word-0');
    await a.tap('thumb-gradient-Màu từng từ');
    expect(a.slot('title').wordFills.keys.toSet(), {0, 2});
    // One more word in front: the colours move with theirs.
    await tester.enterText(a.key('thumb-text'), 'một cảm giác mạnh');
    await tester.pump(const Duration(milliseconds: 100));
    expect(a.slot('title').wordFills.keys.toSet(), {1, 3});

    await tester.enterText(a.key('thumb-text'), 'nói bậy, ghê');
    await a.until(() => a.s.badWords.isNotEmpty);
    await a.tap('thumb-cover');
    expect(a.slot('title').text, 'nói piu ghê');
    await a.until(() => a.s.badWords.isEmpty);
    a.ctrl.undo();
    await a.until(() => a.s.badWords.isNotEmpty);
    await a.tap('thumb-ignore');
    await a.until(() => a.s.badWords.isEmpty);
    expect(a.slot('title').text, 'nói bậy, ghê');
    await a.close();
  });

  testWidgets('pictures from the machine: person, logo, broken file', (
    tester,
  ) async {
    final a = await _open(tester);
    await a.template(templateNight);
    await a.picture('nguoi.png', 400, 500, alpha: true);
    await a.tap('thumb-add-image');
    await a.until(() => a.slot('cutout').file != null && !a.s.busy);
    expect(a.slot('cutout').alpha, isTrue);
    expect(a.slot('cutout').h, 720);

    await a.picture('logo.png', 100, 100, alpha: true);
    await a.tap('thumb-add-image');
    await a.until(() => a.v.layers.length == 5 && !a.s.busy);
    expect(a.v.layers.last.slot, isNull);
    expect(a.v.layers.last.w, 100, reason: 'a small logo is not blown up');

    final bad = File(p.join(a.root.path, 'x.png'))..writeAsStringSync('no');
    a.picker.next = [bad.path];
    await a.tap('thumb-add-image');
    await a.until(() => a.s.failure != null && !a.s.busy);
    expect(find.text('Không mở được ảnh này'), findsOneWidget);
    expect(a.v.layers, hasLength(5));
    await a.close();
  });

  testWidgets('a frame that cannot be read says so and changes nothing', (
    tester,
  ) async {
    final a = await _open(tester);
    await a.template(templateOutdoor);
    a.engine.failFrames = true;
    await a.tap('thumb-take');
    await a.until(() => a.s.failure != null && !a.s.busy);
    expect(a.slot('photo').file, isNull);
    a.engine.failFrames = false;
    await a.tap('thumb-take');
    await a.until(() => a.slot('photo').file != null && !a.s.busy);
    // Another frame for the same layer.
    final was = a.slot('photo');
    a.ctrl.editLayer(was.id, {'scale': 1.3, 'x': .4});
    a.ctrl.select(was.id);
    await a.tap('thumb-step-sn');
    await a.tap('thumb-swap');
    await a.until(() => a.slot('photo').file != was.file && !a.s.busy);
    expect((a.slot('photo').scale, a.slot('photo').x), (1.3, .4));
    await a.close();
  });

  testWidgets('variants: limit, star, copy, size, compare', (tester) async {
    final a = await _open(tester);
    await a.template(templateNight);
    await a.tap('thumb-star-${a.v.id}');
    expect(a.s.doc.chosenId, a.v.id);
    for (var i = 0; i < 14; i++) {
      a.ctrl.duplicateVariant(a.v.id, 'c$i');
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(a.s.doc.variants, hasLength(maxVariants));
    await a.tap('thumb-size-menu');
    await tester.tap(find.text('9:16 · 1080×1920'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(a.v.size, const Size(1080, 1920));
    await a.tap('thumb-compare');
    expect(find.textContaining('168 px'), findsOneWidget);
    await a.tap('thumb-compare-168');
    expect(
      tester
          .getSize(a.key('thumb-compared-${a.s.doc.variants.first.id}'))
          .width,
      168,
    );
    await a.tap('thumb-compare-close');
    expect(tester.takeException(), isNull);
    await a.close();
  });

  testWidgets('own layouts: saved for a creator, used, deleted', (
    tester,
  ) async {
    final a = await _open(tester);
    await a.template(templateNight);
    await a.picture('logo.png', 100, 100, alpha: true);
    await a.tap('thumb-add-image');
    await a.until(() => a.v.layers.length == 5 && !a.s.busy);
    await a.tap('thumb-save-template');
    await tester.enterText(a.key('thumb-template-name'), 'tâm sự đêm khuya');
    await tester.pump();
    expect(find.text('Tên này đã có'), findsOneWidget);
    await tester.enterText(a.key('thumb-template-name'), 'Của Huấn');
    await tester.pump();
    await a.tap('thumb-template-ok');
    await a.until(() => a.s.templates.any((t) => !t.builtIn));
    final t = a.s.templates.last;
    expect((t.name, t.creator), ('Của Huấn', 'PewPew'));
    // Its logo came along and is used again.
    await tester.runAsync(() => a.ctrl.apply(t));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(a.v.template, t.id);
    expect(a.v.files, hasLength(1));
    expect(a.slot('label').text, 'Tâm sự đêm khuya');
    await tester.runAsync(() => a.ctrl.deleteTemplate(t));
    expect(a.s.templates.every((t) => t.builtIn), isTrue);
    expect(a.v.files, hasLength(1), reason: 'what was made stays');
    await a.close();
  });

  testWidgets('for a child clip: its words, its place, made once', (
    tester,
  ) async {
    final a = await _open(tester);
    a.c.read(appRouterProvider).go(AppRoutes.editor(a.folder));
    await tester.pump(const Duration(seconds: 1));
    final e = a.c.read(editorControllerProvider(a.folder).notifier);
    e.createSubclip((Flicks.fromSeconds(2), Flicks.fromSeconds(4))).ignore();
    EditorState ed() =>
        a.c.read(editorControllerProvider(a.folder)).requireValue;
    await a.until(() => ed().subclips.isNotEmpty);
    final id = ed().subclips.single.id;
    e.renameSubclip(id, 'Có nên nghỉ việc').ignore();
    await a.until(() => ed().subclips.single.titleText.isNotEmpty);
    for (var i = 0; i < 2; i++) {
      a.c
          .read(appRouterProvider)
          .go(AppRoutes.thumbnail(a.folder, subclip: id));
      await tester.pump();
      await a.until(() => !a.s.loading && a.s.doc.variants.isNotEmpty);
      // The page has slid in.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(a.s.doc.variants, hasLength(1));
      expect((a.v.subclipId, a.v.template), (id, templateNight));
      expect(a.slot('title').text, 'Có nên\nnghỉ việc');
      await a.tap('thumb-take');
      await a.until(() => !a.s.busy && a.slot('cutout').file != null);
      if (i == 0) {
        expect(a.slot('cutout').source!.timeFl, Flicks.fromSeconds(2));
      }
      await a.tap('thumb-back');
      await a.until(() => a.key('editor-thumbnail').evaluate().isNotEmpty);
    }
    await a.close();
  });

  testWidgets('the button in the editor, and a phone', (tester) async {
    final a = await _open(tester);
    a.c.read(appRouterProvider).go(AppRoutes.editor(a.folder));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await a.tap('editor-thumbnail');
    await a.until(() => a.key('thumb-start-blank').evaluate().isNotEmpty);
    await a.template(templateOutdoor);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    for (final i in [0, 1, 2]) {
      await a.tap('thumb-tab-$i');
      expect(tester.takeException(), isNull, reason: 'tab $i');
    }
    tester.view.physicalSize = const Size(1100, 640);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    await a.close();
  });

  test('a set from elsewhere cannot point out of its folder', () async {
    final root = makeTempRoot();
    final store = ThumbStore(root.path);
    await store.save(
      ThumbDoc([
        ThumbVariant(const {
          'id': 'v',
          'background': {'kind': 'image', 'file': '../../x.png'},
          'layers': [
            {'id': 'a', 'type': 'image', 'file': r'C:\secret.png'},
            {'id': 'b', 'type': 'image', 'file': 'img_ok.png'},
          ],
        }),
      ]),
    );
    final d = await store.load();
    expect(d.files, {'img_ok.png'});

    // Unused pictures go, everything else stays.
    final dir = Directory(store.dir);
    for (final n in ['img_ok.png', 'img_old.png', 'mine.png']) {
      File(p.join(dir.path, n)).writeAsStringSync('x');
    }
    await store.sweep(d.files);
    expect(dir.listSync().map((f) => p.basename(f.path)).toSet(), {
      'thumbnails.json',
      'img_ok.png',
      'mine.png',
    });
  });

  test('damaged and newer files are never written over', () async {
    final root = makeTempRoot();
    final store = ThumbStore(root.path);
    final f = File(p.join(store.dir, 'thumbnails.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync('{"formatVersion": 9}');
    await expectLater(store.load(), throwsA(isA<ThumbsTooNew>()));
    f.writeAsStringSync('{"variants": [');
    expect((await store.load()).variants, isEmpty);
    expect(File('${f.path}.bad').readAsStringSync(), '{"variants": [');
  });
}
