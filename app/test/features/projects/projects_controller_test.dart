import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/features/projects/application/projects_controller.dart';
import 'package:autocut/features/projects/data/project_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

Future<FakeEngine> _engine(Directory root) async {
  final e = FakeEngine(
    options: const FakeEngineOptions(
      persistToDisk: true,
      autosaveDelay: Duration(milliseconds: 10),
    ),
  );
  await e.initialize(EngineConfig(appDataDir: root.path, cacheDir: root.path));
  return e;
}

void main() {
  group('ProjectRepository (fake engine, real folders)', () {
    test('create / list / rename / duplicate / delete', () async {
      final root = makeTempRoot();
      final projects = '${root.path}/projects';
      final engine = await _engine(root);
      addTearDown(engine.dispose);
      final repo = ProjectRepository(engine, projects);

      expect(await repo.list(), isEmpty);
      final a = await repo.create(
        name: 'Dự án A',
        aspect: ProjectAspect.landscape,
        creatorId: 'PewPew',
      );
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final b = await repo.create(
        name: 'Dự án B',
        aspect: ProjectAspect.portrait,
      );
      expect(File('$projects/$a/project.acproj').existsSync(), isTrue);
      expect(File('$projects/$a/summary.json').existsSync(), isTrue);

      var list = await repo.list();
      expect(list.map((p) => p.folder), [b, a]); // newest first
      expect(list.last.aspect, ProjectAspect.landscape);
      expect(list.last.creatorId, 'PewPew');

      await repo.rename(a, '  Cáo Đỏ 🎮  ');
      list = await repo.list();
      expect(list.first.name, 'Cáo Đỏ 🎮'); // trimmed, renamed = newest

      final copy = await repo.duplicate(a, 'Cáo Đỏ 🎮 (bản sao)');
      expect((await repo.list()).map((p) => p.folder), contains(copy));

      await repo.delete(b);
      expect(Directory('$projects/$b').existsSync(), isFalse);
      expect(
        (await repo.list()).map((p) => p.folder),
        unorderedEquals([a, copy]),
      );
    });

    test('projects survive an engine restart (read back from disk)', () async {
      final root = makeTempRoot();
      final projects = '${root.path}/projects';
      final e1 = await _engine(root);
      final folder = await ProjectRepository(
        e1,
        projects,
      ).create(name: 'Giữ lại', aspect: ProjectAspect.square);
      await e1.dispose();

      final e2 = await _engine(root);
      addTearDown(e2.dispose);
      final list = await ProjectRepository(e2, projects).list();
      expect(list.single.folder, folder);
      expect(list.single.name, 'Giữ lại');
      final opened = await e2.openProject('$projects/$folder');
      expect((await e2.getJson(opened.handle, 'project'))['name'], 'Giữ lại');
    });

    test('damaged main file falls back to .prev (F-001)', () async {
      final root = makeTempRoot();
      final projects = '${root.path}/projects';
      final e1 = await _engine(root);
      final repo = ProjectRepository(e1, projects);
      final folder = await repo.create(
        name: 'V1',
        aspect: ProjectAspect.portrait,
      );
      await repo.rename(folder, 'V2'); // writes .prev = V1
      await e1.dispose();
      File('$projects/$folder/project.acproj').writeAsStringSync('{broken');

      final e2 = await _engine(root);
      addTearDown(e2.dispose);
      final opened = await e2.openProject('$projects/$folder');
      expect((await e2.getJson(opened.handle, 'project'))['name'], 'V1');
    });

    test('deleting an open project is PROJECT_LOCKED', () async {
      final root = makeTempRoot();
      final engine = await _engine(root);
      addTearDown(engine.dispose);
      final repo = ProjectRepository(engine, '${root.path}/projects');
      final folder = await repo.create(
        name: 'A',
        aspect: ProjectAspect.portrait,
      );
      await engine.openProject(repo.dirOf(folder));
      await expectLater(
        repo.delete(folder),
        throwsA(
          isA<EngineException>().having(
            (e) => e.error,
            'e',
            AcError.projectLocked,
          ),
        ),
      );
    });
  });

  group('controllers', () {
    test('creator choice is remembered across app restarts', () async {
      final root = makeTempRoot();
      final c1 = ProviderContainer(overrides: tempAppOverrides(root));
      expect(await c1.read(selectedCreatorProvider.future), isNull);
      await c1.read(selectedCreatorProvider.notifier).select('Mixigaming');
      c1.dispose();

      final c2 = ProviderContainer(overrides: tempAppOverrides(root));
      addTearDown(c2.dispose);
      expect(await c2.read(selectedCreatorProvider.future), 'Mixigaming');
    });

    test('ProjectsController create refreshes the list', () async {
      final c = ProviderContainer(overrides: tempAppOverrides(makeTempRoot()));
      addTearDown(c.dispose);
      expect(await c.read(projectsControllerProvider.future), isEmpty);
      final folder = await c
          .read(projectsControllerProvider.notifier)
          .create(name: 'X', aspect: ProjectAspect.social, creatorId: 'PewPew');
      final list = c.read(projectsControllerProvider).value!;
      expect(list.single.folder, folder);
      expect(list.single.aspect, ProjectAspect.social);
    });
  });
}
