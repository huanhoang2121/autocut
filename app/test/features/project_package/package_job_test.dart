// The one package task of the app, against the fake engine.

import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/fake_packages.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/project_package/application/package_job.dart';
import 'package:autocut/features/projects/application/projects_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PackageRig rig;

  setUp(() async {
    rig = await PackageRig.create();
    rig.packages.step = const Duration(milliseconds: 5);
  });

  /// Waits for a moment of the task.
  Future<void> until(bool Function(PackageJob? j) ok) async {
    final end = DateTime.now().add(const Duration(seconds: 20));
    while (!ok(rig.job)) {
      if (DateTime.now().isAfter(end)) fail('stuck at ${rig.job?.phase}');
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }

  ExportOrder order(
    String folder, {
    bool thorough = false,
    bool acceptMissing = false,
    String name = 'goi',
  }) => ExportOrder(
    folder: folder,
    projectName: 'Cáo',
    request: PackageExportRequest(
      outputPath: '${rig.out}/$name.acpkg',
      thorough: thorough,
      acceptMissing: acceptMissing,
    ),
  );

  Future<ImportOrder> importOf(String locator, {String? newName}) async {
    final r = await rig.engine
        .inspectPackage(locator, projectsDir: rig.paths.projectsDir)
        .result;
    return ImportOrder(
      locator: locator,
      inspection: r,
      projectName: newName ?? r.projectName,
      newName: newName,
    );
  }

  List<String> files() =>
      [for (final f in Directory(rig.out).listSync()) f.uri.pathSegments.last]
        ..sort();

  group('export', () {
    test('progress, then the file; the computer stays awake', () async {
      final folder = await rig.project('Cáo');
      final seen = <double>[];
      rig.c.listen(packageJobProvider, (_, j) => seen.add(j?.progress ?? -1));
      expect(rig.jobs.export(order(folder)), isTrue);
      expect(rig.job!.phase, PackagePhase.saving);
      expect(rig.jobs.packing(folder), isTrue);
      expect(rig.jobs.packing('other'), isFalse);
      await until((j) => j!.phase == PackagePhase.done);
      expect(rig.job!.exported!.verified, PackageVerified.structure);
      expect(files(), ['goi.acpkg']);
      expect(seen.where((p) => p > 0 && p < 1), isNotEmpty);
      expect(rig.shell.awake, [true, false]);
      expect(rig.jobs.packing(folder), isFalse);
      rig.jobs.dismiss();
      expect(rig.job, isNull);
    });

    test('a taken name gets a number', () async {
      final folder = await rig.project('Cáo');
      File('${rig.out}/goi.acpkg').writeAsStringSync('keep');
      rig.jobs.export(order(folder));
      await until((j) => !j!.busy);
      expect(rig.job!.exported!.path, endsWith('goi (2).acpkg'));
      expect(File('${rig.out}/goi.acpkg').readAsStringSync(), 'keep');
    });

    test('only one task at a time', () async {
      final folder = await rig.project('Cáo');
      final locator = await rig.package('Khác');
      final import = await importOf(locator);
      expect(rig.jobs.export(order(folder)), isTrue);
      expect(rig.jobs.export(order(folder, name: 'hai')), isFalse);
      expect(rig.jobs.import(import), isFalse);
      expect(rig.jobs.retry(), isFalse);
      rig.jobs.dismiss(); // Not over yet.
      expect(rig.job, isNotNull);
      await until((j) => !j!.busy);
      expect(rig.packages.exports, hasLength(1));
      expect(rig.packages.imports, isEmpty);
      expect(rig.jobs.import(import), isTrue);
      await until((j) => !j!.busy);
    });

    test('cancel leaves nothing, also while it starts', () async {
      final folder = await rig.project('Cáo');
      rig.jobs.export(order(folder));
      await rig.jobs.cancel(); // Still saving.
      await until((j) => j == null);
      expect(files(), isEmpty);

      rig.jobs.export(order(folder));
      await until((j) => j!.progress > 0.2);
      await rig.jobs.cancel();
      await until((j) => j == null);
      expect(files(), isEmpty);
      expect(rig.shell.awake.last, isFalse);
    });

    test('cancelling the thorough check keeps the package', () async {
      final folder = await rig.project('Cáo');
      rig.jobs.export(order(folder, thorough: true));
      await until((j) => j!.step == PackageStep.verify);
      await rig.jobs.cancel();
      await until((j) => !j!.busy);
      expect(rig.job!.phase, PackagePhase.done);
      expect(rig.job!.exported!.verified, PackageVerified.skipped);
      expect(files(), ['goi.acpkg']);
    });

    test('damaged when read again: renamed, then exported again', () async {
      final folder = await rig.project('Cáo');
      rig.packages.verifyMismatch = true;
      rig.jobs.export(order(folder, thorough: true));
      await until((j) => !j!.busy);
      expect(rig.job!.phase, PackagePhase.failed);
      expect(rig.job!.error!.data!['path'], endsWith('goi_HONG.acpkg'));
      expect(files(), ['goi_HONG.acpkg']);
      expect(rig.jobs.retry(), isTrue);
      await until((j) => !j!.busy);
      expect(rig.job!.exported!.verified, PackageVerified.full);
      expect(files(), ['goi.acpkg', 'goi_HONG.acpkg']);
    });

    test('failures of the engine free the lock', () async {
      final folder = await rig.project('Cáo');
      for (final e in const [
        EngineException(AcError.diskFull, 'disk_full'),
        EngineException(AcError.io, 'source_changed'),
        EngineException(AcError.fileTooLarge, 'file_too_large'),
      ]) {
        rig.packages.failNext = e;
        expect(rig.jobs.export(order(folder)), isTrue);
        await until((j) => !j!.busy);
        expect(rig.job!.error!.error, e.error);
        expect(files(), isEmpty);
      }
      rig.packages.missing = {'a.mp4'};
      rig.jobs.export(order(folder));
      await until((j) => !j!.busy);
      expect(rig.job!.error!.error, AcError.mediaOffline);
      rig.jobs.export(order(folder, acceptMissing: true));
      await until((j) => !j!.busy);
      expect(rig.job!.phase, PackagePhase.done);
    });

    test('an open project is saved first; no save, no package', () async {
      final folder = await rig.project('Cáo');
      rig.c.listen(editorControllerProvider(folder), (_, _) {});
      final st = await rig.c.read(editorControllerProvider(folder).future);
      await Future<void>.delayed(Duration.zero); // Known as open from now.
      await addMedia(rig.engine, st.handle, ['b.mp4']);

      rig.engine.saveError = AcError.io;
      rig.jobs.export(order(folder));
      await until((j) => !j!.busy);
      expect(rig.job!.error!.message, packageSaveFailed);
      expect(rig.packages.exports, isEmpty);
      expect(files(), isEmpty);

      rig.engine.saveError = null;
      rig.jobs.retry();
      await until((j) => !j!.busy);
      expect(rig.job!.phase, PackagePhase.done);
      final doc = FakePackages.unpack('${rig.out}/goi.acpkg')['project']!;
      expect((doc as Map)['media'], hasLength(2));
    });

    test('an engine without packages switches the entries off', () async {
      final folder = await rig.project('Cáo');
      expect(rig.c.read(packageSupportProvider), isTrue);
      rig.packages.supported = false; // Found out only when it answers.
      rig.jobs.export(order(folder));
      await until((j) => !j!.busy);
      expect(rig.job!.error!.error, AcError.notImplemented);
      expect(rig.c.read(packageSupportProvider), isFalse);
    });

    test('the app going away midway is no error', () async {
      final folder = await rig.project('Cáo');
      rig.jobs.export(order(folder));
      await until((j) => j!.progress > 0);
      rig.c.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
  });

  group('import', () {
    test('makes a project that opens', () async {
      final order = await importOf(await rig.package('Cáo'));
      rig.jobs.import(order);
      await until((j) => !j!.busy);
      final r = rig.job!.imported!;
      expect(r.name, 'Cáo');
      final list = await rig.c.read(projectsControllerProvider.future);
      expect(list.single.folder, importedFolder(r));
      expect(list.single.importedFrom, isNotNull);
    });

    test('cancel leaves no project', () async {
      final order = await importOf(await rig.package('Cáo'));
      rig.jobs.import(order);
      await until((j) => j!.progress > 0.2);
      await rig.jobs.cancel();
      await until((j) => j == null);
      expect(await rig.c.read(projectsControllerProvider.future), isEmpty);
    });

    test('damaged media: the rest, or nothing', () async {
      final order = await importOf(
        await rig.package('Cáo', media: ['a.mp4', 'b.mp4']),
      );
      rig.packages.damaged = {'b.mp4'};
      for (final accept in [false, true]) {
        rig.jobs.import(order);
        await until((j) => j!.phase == PackagePhase.asking);
        expect(rig.job!.imported!.damaged.single.name, 'b.mp4');
        // Still the one task.
        expect(rig.jobs.import(order), isFalse);
        await rig.jobs.decide(accept: accept);
        await rig.c.read(projectsControllerProvider.notifier).refresh();
        final list = await rig.c.read(projectsControllerProvider.future);
        expect(list, hasLength(accept ? 1 : 0));
      }
      expect(rig.job!.imported!.missingMedia.single.name, 'b.mp4');
      expect(rig.packages.finished, [false, true]);
      expect(rig.packages.staging, isEmpty);
    });

    test('cancel at the question drops the import', () async {
      final order = await importOf(await rig.package('Cáo'));
      rig.packages.damaged = {'a.mp4'};
      rig.jobs.import(order);
      await until((j) => j!.phase == PackagePhase.asking);
      await rig.jobs.cancel();
      expect(rig.job, isNull);
      expect(rig.packages.finished, [false]);
    });

    test('a failure can be tried again', () async {
      final order = await importOf(await rig.package('Cáo'));
      rig.packages.failNext = const EngineException(AcError.diskFull, 'x');
      rig.jobs.import(order);
      await until((j) => !j!.busy);
      expect(rig.job!.phase, PackagePhase.failed);
      expect(rig.jobs.retry(), isTrue);
      await until((j) => !j!.busy);
      expect(rig.job!.phase, PackagePhase.done);
    });
  });
}
