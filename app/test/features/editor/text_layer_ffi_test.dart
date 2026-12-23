// The editor controller on the real engine (F-015, F-074): title, typing,
// font trial / choice and undo, and Flutter loading the app font files for
// the previews. Skipped without an engine DLL that has its fonts next to it.

import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/application/font_library.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

Future<OpenProjectResult> _openWhenFree(EngineApi engine, String dir) async {
  for (var i = 0; ; i++) {
    try {
      return await engine.openProject(dir);
    } on EngineException catch (e) {
      if (e.error != AcError.projectLocked || i >= 50) rethrow;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final dll = findEngineDll();
  final hasFonts =
      dll != null &&
      Directory(p.join(p.dirname(dll), 'resources', 'fonts')).existsSync();

  test(
    'title, typing, font trial and choice through EditorController',
    () async {
      final root = makeTempRoot();
      final engine = FfiEngine(libraryPath: dll);
      await engine.initialize(
        EngineConfig(
          appDataDir: p.join(root.path, 'Autocut'),
          cacheDir: p.join(root.path, 'Cache'),
        ),
      );
      final c = ProviderContainer(
        overrides: [
          ...tempAppOverrides(root),
          engineProvider.overrideWith((ref) async => engine),
        ],
      );
      final dir = p.join(root.path, 'Autocut', 'projects', 'P');
      await engine.closeProject(await engine.createProject(dir, name: 'P'));

      final provider = editorControllerProvider('P');
      final sub = c.listen(provider, (_, _) {});
      await c.read(provider.future);
      final ctrl = c.read(provider.notifier);
      EditorState state() => c.read(provider).requireValue;
      Future<int> depth() async =>
          (await engine.getHistory(state().handle))['depth']! as int;

      final id = (await ctrl.addTitle('Nhập tiêu đề'))!;
      ClipText text() => state().timeline.clipById(id)!.text!;
      expect(state().selection, {id});
      expect(text().layout!.font.family, 'Texturina');

      final start = await depth();
      for (final s in ['A', 'Anh', 'Anh chúc mừng']) {
        await ctrl.typeText(id, s);
        expect(text().content, s);
      }
      await ctrl.settleText();
      expect(await depth(), start + 1);

      final fonts = await c.read(bundledFontsProvider.future);
      final lora = fonts.firstWhere((f) => f.family == 'Lora').refFor(700);
      final anton = fonts.firstWhere((f) => f.family == 'Anton').refFor(700);
      await ctrl.tryFont(id, lora);
      expect(text().layout!.font.family, 'Lora');
      await ctrl.tryFont(id, anton);
      expect(text().layout!.font.family, 'Anton');
      await ctrl.cancelFontTrial();
      expect(text().font, isNull);
      expect(await depth(), start + 1);

      await ctrl.tryFont(id, lora);
      expect(await ctrl.chooseFont(id, anton), isTrue);
      expect(text().font!.family, 'Anton');
      expect(await depth(), start + 2);
      await ctrl.undo();
      expect(text().font, isNull);
      await ctrl.undo();
      expect(text().content, 'Nhập tiêu đề');

      // A trial still open when leaving the project is not saved.
      await ctrl.tryFont(id, lora);
      sub.close();
      c.dispose();
      // Closing runs in the background after the dispose.
      final opened = await _openWhenFree(engine, dir);
      final saved = TimelineModel.fromProjectJson(
        await engine.getJson(opened.handle, 'project'),
      );
      expect(saved.clipById(id)!.text!.font, isNull);
      await engine.closeProject(opened.handle);

      final loader = FontPreviewLoader();
      for (final f in fonts) {
        final font = await loader.request(f, f.nearestWeight(700));
        expect(font, isNotNull, reason: f.family);
      }
      await engine.dispose();
    },
    skip: hasFonts ? null : 'no engine DLL with resources/fonts',
  );
}
