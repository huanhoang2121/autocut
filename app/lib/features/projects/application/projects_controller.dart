import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/platform/app_paths.dart';
import '../../../core/settings/prefs_store.dart';
import '../data/project_repository.dart';
import '../domain/project_summary.dart';

final projectRepositoryProvider = FutureProvider<ProjectRepository>((
  ref,
) async {
  final engine = await ref.watch(engineProvider.future);
  final paths = await ref.watch(appPathsProvider.future);
  return ProjectRepository(engine, paths.projectsDir);
});

/// Project list + list actions (F-001, F-003).
class ProjectsController extends AsyncNotifier<List<ProjectSummary>> {
  Future<ProjectRepository> get _repo =>
      ref.read(projectRepositoryProvider.future);

  @override
  Future<List<ProjectSummary>> build() async {
    final repo = await ref.watch(projectRepositoryProvider.future);
    return repo.list();
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(() async => (await _repo).list());
  }

  /// Returns the folder of the new project.
  Future<String> create({
    required String name,
    required ProjectAspect aspect,
    String? creatorId,
  }) async {
    final folder = await (await _repo).create(
      name: name,
      aspect: aspect,
      creatorId: creatorId,
    );
    await refresh();
    return folder;
  }

  /// `<name> Highlight`, or `… (2)` when taken (F-074 3e).
  Future<String> createHighlight({
    required JsonMap document,
    required int startFl,
    required int endFl,
    String? title,
  }) async {
    final repo = await _repo;
    final taken = {for (final p in await repo.list()) p.name};
    final base = '${document['name']} Highlight';
    var name = base;
    for (var i = 2; taken.contains(name); i++) {
      name = '$base ($i)';
    }
    final folder = await repo.createFromRange(
      name: name,
      document: document,
      startFl: startFl,
      endFl: endFl,
      title: title,
    );
    await refresh();
    return folder;
  }

  Future<void> rename(String folder, String name) async {
    await (await _repo).rename(folder, name);
    await refresh();
  }

  Future<String> duplicate(String folder, String newName) async {
    final f = await (await _repo).duplicate(folder, newName);
    await refresh();
    return f;
  }

  Future<void> delete(String folder, {bool ownedMedia = false}) async {
    await (await _repo).delete(folder, ownedMedia: ownedMedia);
    await refresh();
  }

  Future<OwnedMedia?> ownedMedia(String folder) async =>
      (await _repo).ownedMedia(folder);
}

final projectsControllerProvider =
    AsyncNotifierProvider<ProjectsController, List<ProjectSummary>>(
      ProjectsController.new,
    );

/// Creators available in the "Creator" box (F-051 4c).
/// TODO(F-051 4c / F-063): load from the shared creator profiles once they
/// exist; seeded with the creators the team edits today.
const kSeedCreators = ['PewPew', 'Mixigaming'];

final creatorsProvider = Provider<List<String>>((ref) => kSeedCreators);

/// Creator chosen for new projects; remembers the last choice (design
/// decision 2026-12-05). `null` = "Không gắn".
class SelectedCreatorController extends AsyncNotifier<String?> {
  static const prefsKey = 'home.lastCreatorId';

  @override
  Future<String?> build() async {
    final prefs = await ref.watch(prefsStoreProvider.future);
    final v = prefs.get<String>(prefsKey);
    return ref.read(creatorsProvider).contains(v) ? v : null;
  }

  Future<void> select(String? creatorId) async {
    final prefs = await ref.read(prefsStoreProvider.future);
    prefs.set(prefsKey, creatorId);
    state = AsyncData(creatorId);
  }
}

final selectedCreatorProvider =
    AsyncNotifierProvider<SelectedCreatorController, String?>(
      SelectedCreatorController.new,
    );
