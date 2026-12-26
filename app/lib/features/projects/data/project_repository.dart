// Project folder management on top of EngineApi (F-001). The engine owns the
// project format; this layer only enumerates folders under
// `<AppData>/Autocut/projects/` and calls the engine.

import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import '../domain/project_summary.dart';

class ProjectRepository {
  ProjectRepository(this.engine, this.projectsDir);

  final EngineApi engine;
  final String projectsDir;
  final Random _random = Random();

  String dirOf(String folder) => p.join(projectsDir, folder);

  String _newFolder() {
    final t = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final r = _random.nextInt(1 << 30).toRadixString(36);
    return 'p_$t$r';
  }

  /// All projects, most recently modified first (F-001 item 3).
  Future<List<ProjectSummary>> list() async {
    final root = Directory(projectsDir);
    if (!root.existsSync()) return const [];
    final out = <ProjectSummary>[];
    for (final entity in root.listSync(followLinks: false)) {
      if (entity is! Directory) continue;
      final folder = p.basename(entity.path);
      try {
        final json = await engine.readProjectSummary(entity.path);
        out.add(ProjectSummary.fromJson(folder, entity.path, json));
      } on EngineException catch (e) {
        if (e.error == AcError.notFound) continue; // Not a project folder.
        out.add(
          ProjectSummary(
            folder: folder,
            dir: entity.path,
            name: folder,
            aspect: ProjectAspect.portrait,
            durationFl: 0,
            modifiedAt: entity.statSync().modified,
            error: e.error,
          ),
        );
      }
    }
    out.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return out;
  }

  /// The document of a project that is not open; null when it cannot be read.
  /// One that is just being closed is waited for.
  Future<JsonMap?> readDocument(String folder) async {
    for (var tries = 0; ; tries++) {
      try {
        final opened = await engine.openProject(dirOf(folder));
        try {
          return await engine.getJson(opened.handle, 'project');
        } finally {
          await engine.closeProject(opened.handle);
        }
      } on EngineException catch (e) {
        if (e.error != AcError.projectLocked || tries >= 4) return null;
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }
  }

  /// Creates and immediately closes a project; returns its folder name.
  /// The editor opens it again (the open is the "≤ 1 s" path of F-001).
  Future<String> create({
    required String name,
    required ProjectAspect aspect,
    String? creatorId,
  }) async {
    final folder = _newFolder();
    final handle = await engine.createProject(
      dirOf(folder),
      name: name,
      aspect: aspect,
      creatorId: creatorId,
    );
    await engine.closeProject(handle);
    return folder;
  }

  /// New highlight project holding [startFl]..[endFl] of [document] (F-074
  /// 3e); the original project is not touched. Returns its folder.
  Future<String> createFromRange({
    required String name,
    required JsonMap document,
    required int startFl,
    required int endFl,
    String? title,
  }) async {
    final folder = _newFolder();
    final h = await engine.createProject(
      dirOf(folder),
      name: name,
      aspect: ProjectAspect.portrait,
      creatorId: document['creatorId'] as String?,
    );
    var ok = false;
    try {
      final r = await engine.execute(h, {
        'cmd': 'project.import_range',
        'document': document,
        'startFl': startFl,
        'endFl': endFl,
      });
      await engine.execute(h, {
        'cmd': 'subclip.autocut',
        'startFl': 0,
        'endFl': (r['durationFl'] as int?) ?? endFl - startFl,
        if (title != null && title.trim().isNotEmpty) 'content': title,
      });
      ok = true;
    } finally {
      await engine.closeProject(h);
      // Only the folder made above, still without anything of the user.
      if (!ok) await engine.deleteProject(dirOf(folder));
    }
    return folder;
  }

  /// New project filled by a `talkshow.build` [command] (F-063 13), then by
  /// [options]. Returns its folder and what the command returned; nothing is
  /// left behind when it fails.
  Future<(String, JsonMap)> createTalkshow({
    required String name,
    required JsonMap command,
    String? creatorId,
    JsonMap? options,
  }) async {
    final folder = _newFolder();
    final h = await engine.createProject(
      dirOf(folder),
      name: name,
      aspect: command['mode'] == 'highlight'
          ? ProjectAspect.portrait
          : ProjectAspect.landscape,
      creatorId: creatorId,
    );
    var ok = false;
    final JsonMap result;
    try {
      result = await engine.buildTalkshow(h, command);
      if (options != null) await engine.execute(h, options);
      ok = true;
    } finally {
      await engine.closeProject(h);
      // Only the folder made above, still without anything of the user.
      if (!ok) await engine.deleteProject(dirOf(folder));
    }
    return (folder, result);
  }

  Future<void> rename(String folder, String newName) async {
    final opened = await engine.openProject(dirOf(folder));
    try {
      await engine.execute(opened.handle, {
        'cmd': 'project.set_name',
        'name': newName,
      });
    } finally {
      await engine.closeProject(opened.handle);
    }
  }

  /// Returns the new folder name.
  Future<String> duplicate(String folder, String newName) async {
    final newFolder = _newFolder();
    await engine.duplicateProject(dirOf(folder), dirOf(newFolder), newName);
    return newFolder;
  }

  Future<void> delete(String folder, {bool ownedMedia = false}) =>
      engine.deleteProject(dirOf(folder), deleteOwnedMedia: ownedMedia);

  /// Imported media only this project uses; null when there is nothing that
  /// may be deleted or it is not known.
  Future<OwnedMedia?> ownedMedia(String folder) async {
    if (!engine.canPackage) return null;
    try {
      final r = await engine.queryOwnedMedia(dirOf(folder));
      return r.deletable ? r : null;
    } on EngineException {
      return null;
    }
  }
}
