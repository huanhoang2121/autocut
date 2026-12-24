// Keeps "Nhạc của tôi" on this machine: `<AppData>/music/library.json` and
// one folder per song with a copy of its file (F-058, minimum of
// m2-music-voice.md 6).

import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/platform/app_paths.dart';
import '../../editor/application/editor_controller.dart';
import '../domain/song.dart';

/// File work that takes a while; tests run it at once.
class MusicFiles {
  const MusicFiles();

  Future<void> copy(String from, String to) async {
    await Directory(p.dirname(to)).create(recursive: true);
    await File(from).copy(to);
  }

  Future<void> deleteFolder(String dir) async {
    final d = Directory(dir);
    if (await d.exists()) await d.delete(recursive: true);
  }

  /// A saved project mentions [songId] (its folder is part of the path).
  Future<bool> usedByProjects(String projectsDir, String songId) async {
    final root = Directory(projectsDir);
    if (!await root.exists()) return false;
    await for (final d in root.list()) {
      final f = File(p.join(d.path, 'project.acproj'));
      if (d is! Directory || !await f.exists()) continue;
      if ((await f.readAsString()).contains(songId)) return true;
    }
    return false;
  }
}

final musicFilesProvider = Provider((_) => const MusicFiles());

/// Why a file did not become a song.
enum SongProblem { noSound, video, drm, unreadable }

class MusicImport {
  int added = 0;
  int existing = 0;
  final List<String> banned = [];
  final List<(String, SongProblem, AcError)> failed = [];
}

class MusicLibraryController extends AsyncNotifier<MusicLibrary> {
  static const _audio = {
    '.mp3', '.wav', '.m4a', '.aac', '.flac', '.ogg', '.opus', //
    '.aif', '.aiff', '.wma',
  };

  late AppPaths _paths;
  int _seq = 0;

  /// Folders of deleted songs a project still uses.
  final Set<String> _kept = {};

  String get _dir => p.join(_paths.appDataDir, 'music');
  File get _file => File(p.join(_dir, 'library.json'));

  @override
  Future<MusicLibrary> build() async {
    _paths = await ref.watch(appPathsProvider.future);
    _kept.clear();
    if (!_file.existsSync()) return const MusicLibrary();
    try {
      final j = jsonDecode(_file.readAsStringSync()) as Map;
      _kept.addAll((j['kept'] as List? ?? const []).cast());
      return MusicLibrary(
        songs: [
          for (final s in (j['songs'] as List? ?? const []))
            Song.fromJson(s as Map),
        ],
        bans: {
          for (final e in (j['bans'] as Map? ?? const {}).entries)
            e.key as String: BanRecord.fromJson(e.value as Map),
        },
        noticeSeen: j['noticeSeen'] == true,
      );
    } on Object {
      // Damaged: keep it aside instead of writing over it.
      try {
        _file.renameSync('${_file.path}.damaged');
      } on FileSystemException {
        // Nothing to keep.
      }
      return const MusicLibrary();
    }
  }

  void _set(MusicLibrary next) {
    state = AsyncData(next);
    try {
      _file.parent.createSync(recursive: true);
      final tmp = File('${_file.path}.tmp')
        ..writeAsStringSync(
          jsonEncode({
            'songs': [for (final s in next.songs) s.toJson()],
            'bans': {
              for (final e in next.bans.entries) e.key: e.value.toJson(),
            },
            'noticeSeen': next.noticeSeen,
            if (_kept.isNotEmpty) 'kept': _kept.toList(),
          }),
          flush: true,
        );
      tmp.renameSync(_file.path);
    } on FileSystemException {
      // Kept in memory; the next change writes again.
    }
  }

  Future<MusicLibrary> loaded() => future;

  /// Where the file of [s] is on this machine.
  String pathOf(Song s) => p.join(_dir, s.id, s.file);

  Future<MusicImport> import(List<String> files) async {
    final out = MusicImport();
    var lib = await future;
    if (lib.importing != null || files.isEmpty) return out;
    final engine = await ref.read(engineProvider.future);
    void progress(int done) => state = AsyncData(
      state.requireValue.copyWith(importing: () => (done, files.length)),
    );
    progress(0);
    for (final (i, from) in files.indexed) {
      final name = _nameOf(from);
      try {
        final probe = await engine.probe(from).result;
        lib = state.requireValue;
        if (!probe.hasAudio) {
          out.failed.add((name, SongProblem.noSound, AcError.ok));
        } else if (probe.hasVideo &&
            !_audio.contains(p.extension(name).toLowerCase())) {
          out.failed.add((name, SongProblem.video, AcError.ok));
        } else if (lib.isBanned(probe.fingerprint)) {
          out.banned.add(lib.bans[probe.fingerprint]!.name);
        } else if (lib.songs.any((s) => s.fingerprint == probe.fingerprint)) {
          out.existing++;
        } else {
          final now = DateTime.now().millisecondsSinceEpoch;
          final song = Song(
            id: 's${now.toRadixString(36)}_${_seq++}',
            file: name,
            title: p.basenameWithoutExtension(name),
            fingerprint: probe.fingerprint,
            durationFl: probe.durationFl,
            addedAt: now,
          );
          await ref.read(musicFilesProvider).copy(from, pathOf(song));
          _set(
            state.requireValue.copyWith(
              songs: [song, ...state.requireValue.songs],
            ),
          );
          out.added++;
        }
      } on EngineException catch (e) {
        out.failed.add((
          name,
          e.error == AcError.drmProtected
              ? SongProblem.drm
              : SongProblem.unreadable,
          e.error,
        ));
      } on FileSystemException {
        out.failed.add((name, SongProblem.unreadable, AcError.io));
      }
      progress(i + 1);
    }
    state = AsyncData(state.requireValue.copyWith(importing: () => null));
    return out;
  }

  static String _nameOf(String locator) {
    final name = p.basename(
      (locator.contains('://') ? Uri.decodeFull(locator) : locator).replaceAll(
        r'\',
        '/',
      ),
    );
    return name.isEmpty ? 'song' : name;
  }

  void _edit(String id, Song Function(Song s) f) => _set(
    state.requireValue.copyWith(
      songs: [for (final s in state.requireValue.songs) s.id == id ? f(s) : s],
    ),
  );

  void rename(String id, String title) {
    if (title.trim().isEmpty) return;
    _edit(id, (s) => s.copyWith(title: title.trim()));
  }

  void toggleFavorite(String id) =>
      _edit(id, (s) => s.copyWith(favorite: !s.favorite));

  void markUsed(Iterable<String> ids) {
    var now = DateTime.now().millisecondsSinceEpoch;
    for (final id in ids) {
      _edit(id, (s) => s.copyWith(usedAt: now--));
    }
  }

  void setBanned(Song s, {required bool banned}) => _set(
    state.requireValue.copyWith(
      bans: {
        ...state.requireValue.bans,
        s.fingerprint: BanRecord(
          name: s.title,
          banned: banned,
          changedAt: DateTime.now().millisecondsSinceEpoch,
        ),
      },
    ),
  );

  void dismissNotice() => _set(state.requireValue.copyWith(noticeSeen: true));

  /// Takes the song off the list. Its file stays while a project uses it.
  Future<void> delete(String id) async {
    _kept.add(id);
    _set(
      state.requireValue.copyWith(
        songs: [
          for (final s in state.requireValue.songs)
            if (s.id != id) s,
        ],
      ),
    );
    final files = ref.read(musicFilesProvider);
    for (final old in _kept.toList()) {
      final open = ref.read(openEditorsProvider).current;
      final now = open == null
          ? null
          : ref.read(editorControllerProvider(open.projectFolder)).value;
      // An undo of the open project may still bring it back.
      if (now != null &&
          (now.canUndo ||
              now.canRedo ||
              now.media.any((m) => m.locator.contains(old)))) {
        continue;
      }
      try {
        if (await files.usedByProjects(_paths.projectsDir, old)) continue;
        await files.deleteFolder(p.join(_dir, old));
        _kept.remove(old);
      } on FileSystemException {
        continue; // tried again with the next delete
      }
    }
    if (ref.mounted) _set(state.requireValue);
  }
}

/// Fingerprints of the songs that may not be used.
final bannedSongsProvider = Provider<Set<String>>(
  (ref) => {
    for (final e
        in ref.watch(musicLibraryProvider).value?.bans.entries ??
            const <MapEntry<String, BanRecord>>[])
      if (e.value.banned) e.key,
  },
);

final musicLibraryProvider =
    AsyncNotifierProvider<MusicLibraryController, MusicLibrary>(
      MusicLibraryController.new,
    );
