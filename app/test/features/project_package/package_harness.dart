// The app with the fake engine and made-up packages (F-073).

import 'dart:io';

import 'package:autocut/app.dart';
import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/engine/fake_packages.dart';
import 'package:autocut/core/platform/app_paths.dart';
import 'package:autocut/core/platform/media_picker.dart';
import 'package:autocut/core/platform/system_shell.dart';
import 'package:autocut/features/project_package/application/package_job.dart';
import 'package:autocut/features/project_package/presentation/package_export_page.dart';
import 'package:autocut/features/projects/application/projects_controller.dart';
import 'package:autocut/features/projects/domain/project_summary.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio_harness.dart' show FakeShell;
import '../../helpers.dart';

/// [FakeShell] with folders.
class PackageShell extends FakeShell {
  PackageShell(this.folder);

  final String folder;
  String? nextFolder;
  final revealed = <String>[];
  final awake = <bool>[];

  @override
  String defaultExportFolder() => folder;

  @override
  void keepAwake(bool on) => awake.add(on);

  @override
  Future<String?> pickFolder({String? initial, String? title}) async =>
      nextFolder;

  @override
  Future<void> revealInFolder(String path) async => revealed.add(path);
}

/// Adds media (made-up files) with one clip each to a project.
Future<void> addMedia(
  EngineApi e,
  ProjectHandle h,
  List<String> names, {
  int clips = 1,
}) async {
  for (final name in names) {
    final locator = 'D:/Videos/$name';
    final added = await e.execute(h, {
      'cmd': 'media.add',
      'locator': locator,
      'probe': {
        'locator': locator,
        'fingerprint': 'fp:$name',
        'container': 'mov,mp4',
        'durationFl': Flicks.fromSeconds(4),
        'video': {
          'codec': 'h264',
          'width': 1920,
          'height': 1080,
          'rotation': 0,
          'fps': {'num': 30, 'den': 1},
          'vfr': false,
        },
        'audio': null,
        'image': null,
        'warnings': <String>[],
      },
    });
    for (var i = 0; i < clips; i++) {
      await e.execute(h, {'cmd': 'clip.insert', 'mediaId': added['mediaId']});
    }
  }
}

class PackageRig {
  PackageRig(this.c, this.root, this.shell, this.picker);

  final ProviderContainer c;
  final Directory root;
  final PackageShell shell;
  final FakeMediaPicker picker;
  late final FakeEngine engine;
  late final AppPaths paths;
  late WidgetTester tester;

  FakePackages get packages => engine.packages;
  PackageJob? get job => c.read(packageJobProvider);
  PackageJobController get jobs => c.read(packageJobProvider.notifier);
  String get out => shell.folder;

  static Future<PackageRig> create() async {
    final root = makeTempRoot();
    final out = Directory('${root.path}/out')..createSync();
    final shell = PackageShell(out.path);
    final picker = FakeMediaPicker();
    final c = ProviderContainer(
      overrides: [
        ...tempAppOverrides(root),
        systemShellProvider.overrideWithValue(shell),
        mediaPickerProvider.overrideWithValue(picker),
        packageFolderProvider.overrideWith((_) async => out.path),
      ],
    );
    addTearDown(c.dispose);
    final rig = PackageRig(c, root, shell, picker);
    rig.engine = await c.read(engineProvider.future) as FakeEngine;
    rig.paths = await c.read(appPathsProvider.future);
    return rig;
  }

  /// The whole app, with [projects] (name -> media files) in the list.
  static Future<PackageRig> pump(
    WidgetTester tester, {
    Size size = const Size(1440, 900),
    Map<String, List<String>> projects = const {},
    void Function(FakePackages p)? setUp,
  }) async {
    final rig = await create()
      ..tester = tester;
    setUp?.call(rig.packages);
    for (final e in projects.entries) {
      await rig.project(e.key, e.value);
    }
    await rig.show(size: size);
    return rig;
  }

  /// The app with the projects made so far.
  Future<void> show({Size size = const Size(1440, 900)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const AutocutApp()),
    );
    await tester.pumpAndSettle();
  }

  var _n = 0;

  /// Makes a closed project; returns its folder name.
  Future<String> project(
    String name, [
    List<String> media = const ['a.mp4'],
  ]) async {
    final folder = 'p_test_${_n++}';
    final h = await engine.createProject(paths.projectDir(folder), name: name);
    await addMedia(engine, h, media);
    await engine.saveProjectNow(h);
    await engine.closeProject(h);
    return folder;
  }

  /// A package file of a project that is not on this machine.
  Future<String> package(
    String name, {
    List<String> media = const ['a.mp4'],
    bool keepProject = false,
  }) async {
    final folder = await project(name, media);
    final dir = paths.projectDir(folder);
    final path = '$out/$name.acpkg';
    File(path).writeAsStringSync(
      FakePackages.pack(
        engine.savedDoc(dir),
        packages.bytesPerMedia * media.length,
      ),
    );
    if (!keepProject) await deleteProject(dir);
    return path;
  }

  /// Windows may hold a file just written for a moment (virus scanner), and
  /// then the folder cannot be deleted yet.
  Future<void> deleteProject(String dir) async {
    for (var left = 20; ; left--) {
      try {
        return await engine.deleteProject(dir);
      } on FileSystemException {
        if (left == 0) rethrow;
        sleep(const Duration(milliseconds: 50));
      }
    }
  }

  List<ProjectSummary> get projects =>
      c.read(projectsControllerProvider).requireValue;

  Finder key(String k) => find.byKey(ValueKey(k));

  String textOf(String k) => tester
      .widgetList<Text>(
        find.descendant(
          of: key(k),
          matching: find.byType(Text),
          matchRoot: true,
        ),
      )
      .map((t) => t.data)
      .join('\n');

  Future<void> tap(String k) async {
    await tester.ensureVisible(key(k));
    await tester.tap(key(k));
    await settle();
  }

  /// Frames for dialogs and futures, without letting a task get far.
  Future<void> settle() async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> run(num seconds) async {
    for (var i = 0; i < seconds * 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> press(LogicalKeyboardKey k) async {
    await tester.sendKeyEvent(k);
    await settle();
  }

  /// Opens the card menu of the first project and picks an entry.
  Future<void> cardMenu(String item) async {
    final menu = find
        .byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('project-menu-'),
        )
        .first;
    await tester.ensureVisible(menu);
    // One frame only: a running task must not get further.
    await tester.pump();
    await tester.tap(menu);
    await settle();
    await tester.tap(
      key(item).evaluate().isEmpty ? find.text(item).last : key(item),
    );
    await settle();
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }
}
