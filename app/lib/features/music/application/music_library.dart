// Keeps "Nhạc của tôi" on this machine (F-058): `<AppData>/music/library.json`,
// one folder per song with a copy of its file, and `log.txt` with the list of
// banned songs and sources, in the format it is exchanged in.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/platform/app_paths.dart';
import '../../editor/application/editor_controller.dart';
import '../domain/music_log.dart';
import '../domain/song.dart';
import 'music_log_io.dart';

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

/// Asks about a song that is on the list of banned ones; true = add it
/// anyway. That is not possible when it is the [sameSound].
typedef AskBanned = Future<bool> Function(
  String file,
  SongRecord record, {
  required bool sameSound,
});

/// The sound taken out of a file turned out to be a banned song.
class BannedSongException implements Exception {
  const BannedSongException(this.record);

  final SongRecord record;
}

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

  /// Folders of deleted songs a project still uses, with their size.
  final Map<String, int> _kept = {};

  /// Bans as older versions kept them, until they are in `log.txt`.
  Object? _oldBans;

  String get _dir => p.join(_paths.appDataDir, 'music');
  File get _file => File(p.join(_dir, 'library.json'));
  File get _logFile => File(p.join(_dir, 'log.txt'));

  @override
  Future<MusicLibrary> build() async {
    _paths = await ref.watch(appPathsProvider.future);
    _kept.clear();
    _oldBans = null;
    var lib = MusicLibrary();
    if (_file.existsSync()) {
      try {
        final j = jsonDecode(_file.readAsStringSync()) as Map;
        final sizes = j['keptBytes'] as Map? ?? const {};
        for (final id in (j['kept'] as List? ?? const []).cast<String>()) {
          _kept[id] = (sizes[id] as num?)?.toInt() ?? 0;
        }
        lib = MusicLibrary(
          songs: [
            for (final s in (j['songs'] as List? ?? const []))
              _sized(Song.fromJson(s as Map)),
          ],
          noticeSeen: j['noticeSeen'] == true,
          keptBytes: _keptBytes,
        );
        _oldBans = j['bans'];
      } on Object {
        // Damaged: keep it aside instead of writing over it.
        _setAside(_file, move: true);
      }
    }
    final stored = _readLog();
    var (log, sum) = stored.merge(_bansOf(_oldBans), now: DateTime.now());
    var changed = !sum.nothingNew;
    (log, sum) = log.merge(MusicLog.shipped, now: DateTime.now());
    changed = changed || !sum.nothingNew;
    final linked = _link(log, lib.songs);
    if (changed || !identical(linked, log)) _saveLog(linked);
    return lib.copyWith(log: linked);
  }

  int get _keptBytes => _kept.values.fold(0, (a, b) => a + b);

  Song _sized(Song s) {
    if (s.bytes > 0) return s;
    try {
      return s.copyWith(bytes: File(pathOf(s)).lengthSync());
    } on FileSystemException {
      return s;
    }
  }

  static void _setAside(File f, {required bool move}) {
    try {
      final to = '${f.path}.damaged';
      move ? f.renameSync(to) : f.copySync(to);
    } on FileSystemException {
      // Nothing to keep.
    }
  }

  MusicLog _readLog() {
    if (!_logFile.existsSync()) return MusicLog();
    try {
      final file = LogFile.parse(_logFile.readAsBytesSync(), anyVersion: true);
      if (file.badLines.isNotEmpty) _setAside(_logFile, move: false);
      return file.log;
    } on Exception {
      _setAside(_logFile, move: true);
      return MusicLog();
    }
  }

  /// `bans` of library.json before the list was shared: by fingerprint.
  static MusicLog _bansOf(Object? bans) => MusicLog([
    if (bans is Map)
      for (final MapEntry(key: print, value: b) in bans.entries)
        if (b is Map)
          SongRecord.fromJson({
            'title': switch (b['name']) {
              final String n when n.trim().isNotEmpty => n,
              _ => '?',
            },
            'fingerprints': ['$print'],
            'status': b['banned'] == true
                ? SongStatus.banned.name
                : SongStatus.unbanned.name,
            'changedAt': ?switch (b['changedAt']) {
              final num ms when ms > 0 => logTimeText(
                DateTime.fromMillisecondsSinceEpoch(ms.toInt()),
              ),
              _ => null,
            },
          }),
  ]);

  /// Every song has a record, and a song whose file name says it is one of
  /// the list belongs to that record.
  static MusicLog _link(MusicLog log, List<Song> songs) {
    final add = <SongRecord>[];
    for (final s in songs) {
      final own = log.byFingerprint(s.fingerprint);
      if (own != null && (s.keptApart || own.status != SongStatus.normal)) {
        continue;
      }
      final named = s.keptApart || (own?.artist.isNotEmpty ?? false)
          ? null
          : log.byName(fileName: s.title) ??
                log.byName(fileName: p.basenameWithoutExtension(s.file));
      if (named != null && !identical(named, own)) {
        add.add(
          named.copyWith(
            fingerprints: {...named.fingerprints, s.fingerprint}.toList(),
          ),
        );
      } else if (own == null) {
        add.add(_recordOf(s));
      }
    }
    return add.isEmpty ? log : log.merge(MusicLog(add), now: DateTime.now()).$1;
  }

  static SongRecord _recordOf(
    Song s, {
    String? title,
    String? artist,
    String sourceName = '',
    String sourceUrl = '',
    String by = '',
    String device = '',
  }) {
    final at = DateTime.fromMillisecondsSinceEpoch(s.addedAt);
    return SongRecord(
      title: title ?? s.title,
      // With the artist it would be the banned song of that name again.
      artist: s.keptApart ? '' : artist ?? '',
      fingerprints: [if (s.fingerprint.isNotEmpty) s.fingerprint],
      sourceName: sourceName,
      sourceUrl: sourceUrl,
      downloadedAt: s.addedAt > 0 ? logDayText(at) : null,
      changedAt: s.addedAt > 0 ? toLogTime(at) : null,
      changedBy: by,
      device: device,
    );
  }

  static void _write(File file, List<int> bytes) {
    file.parent.createSync(recursive: true);
    File('${file.path}.tmp')
      ..writeAsBytesSync(bytes, flush: true)
      ..renameSync(file.path);
  }

  /// Whether it is on disk now.
  bool _saveLog(MusicLog log) {
    try {
      _writeLog(log);
      return true;
    } on FileSystemException {
      return false; // kept in memory; the next change writes again
    }
  }

  void _writeLog(MusicLog log) {
    _write(_logFile, log.encode(now: DateTime.now(), by: '', device: ''));
    _oldBans = null;
  }

  void _set(MusicLibrary next) {
    state = AsyncData(next);
    try {
      _write(
        _file,
        utf8.encode(
          jsonEncode({
            'songs': [for (final s in next.songs) s.toJson()],
            'bans': ?_oldBans,
            'noticeSeen': next.noticeSeen,
            if (_kept.isNotEmpty) ...{
              'kept': _kept.keys.toList(),
              'keptBytes': _kept,
            },
          }),
        ),
      );
    } on FileSystemException {
      // Kept in memory; the next change writes again.
    }
  }

  void _setLog(MusicLog log) {
    state = AsyncData(state.requireValue.copyWith(log: log));
    _saveLog(log);
  }

  Future<MusicLibrary> loaded() => future;

  /// Where the file of [s] is on this machine.
  String pathOf(Song s) => p.join(_dir, s.id, s.file);

  /// Name and machine for what is added now.
  Future<(String, String)> _who() async {
    final who = await ref.read(musicIdentityProvider.future);
    return (who.name, who.device);
  }

  String _newId() =>
      's${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}_${_seq++}';

  /// [named] is the record the song belongs to by name.
  void _add(
    Song song, {
    SongRecord? named,
    String? title,
    String? artist,
    String sourceName = '',
    String sourceUrl = '',
    required (String, String) who,
  }) {
    final lib = state.requireValue;
    final record = _recordOf(
      song,
      title: title,
      artist: artist,
      sourceName: sourceName,
      sourceUrl: sourceUrl,
      by: who.$1,
      device: who.$2,
    );
    final (log, sum) = lib.log.merge(
      MusicLog([
        named == null
            ? record
            : mergeRecords(
                named,
                record.copyWith(title: named.title, artist: named.artist),
              ).record,
      ]),
      now: DateTime.now(),
    );
    if (!sum.nothingNew) _setLog(log);
    _set(
      state.requireValue.copyWith(songs: [song, ...state.requireValue.songs]),
    );
  }

  /// Removes what was begun; the folder may not be there at all.
  Future<void> _drop(String id) async {
    try {
      await ref.read(musicFilesProvider).deleteFolder(p.join(_dir, id));
    } on FileSystemException {
      // Nothing more to do.
    }
  }

  static bool _full(FileSystemException e) =>
      const {28, 39, 112}.contains(e.osError?.errorCode);

  Future<MusicImport> import(List<String> files, {AskBanned? ask}) async {
    final out = MusicImport();
    var lib = await future;
    if (lib.importing != null || files.isEmpty) return out;
    final engine = await ref.read(engineProvider.future);
    final who = await _who();
    void progress(int done) => state = AsyncData(
      state.requireValue.copyWith(importing: () => (done, files.length)),
    );
    progress(0);
    for (final (i, from) in files.indexed) {
      final name = nameOf(from);
      try {
        final probe = await engine.probe(from).result;
        lib = state.requireValue;
        if (!probe.hasAudio) {
          out.failed.add((name, SongProblem.noSound, AcError.ok));
        } else if (probe.hasVideo &&
            !_audio.contains(p.extension(name).toLowerCase())) {
          out.failed.add((name, SongProblem.video, AcError.ok));
        } else if (lib.log.byFingerprint(probe.fingerprint) case final r?
            when r.banned) {
          out.banned.add(r.fullName);
          await ask?.call(name, r, sameSound: true);
        } else if (lib.songs.any((s) => s.fingerprint == probe.fingerprint)) {
          out.existing++;
        } else {
          final stem = p.basenameWithoutExtension(name);
          final tags = probe.json['tags'];
          String? tag(String k) =>
              tags is Map && tags[k] is String ? tags[k] as String : null;
          var named = lib.log.byName(
            title: tag('title'),
            artist: tag('artist'),
            fileName: stem,
          );
          final apart = named?.banned ?? false;
          if (apart) {
            if (!(await ask?.call(name, named!, sameSound: false) ?? false)) {
              out.banned.add(named!.fullName);
              progress(i + 1);
              continue;
            }
            named = null;
          }
          final id = _newId();
          var song = Song(
            id: id,
            file: name,
            title: state.requireValue.freeTitle(stem),
            fingerprint: probe.fingerprint,
            durationFl: probe.durationFl,
            addedAt: DateTime.now().millisecondsSinceEpoch,
            keptApart: apart,
          );
          try {
            await ref.read(musicFilesProvider).copy(from, pathOf(song));
          } on FileSystemException {
            await _drop(id);
            rethrow;
          }
          song = _sized(song);
          _add(
            song,
            named: named,
            title: tag('title'),
            artist: tag('artist'),
            who: who,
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
      } on FileSystemException catch (e) {
        out.failed.add((
          name,
          SongProblem.unreadable,
          _full(e) ? AcError.diskFull : AcError.io,
        ));
      }
      progress(i + 1);
    }
    state = AsyncData(state.requireValue.copyWith(importing: () => null));
    return out;
  }

  /// Takes the sound out of [locator] and keeps it as a song of its own.
  /// [onTask] gets the running task; [cancelled] is asked once more after it
  /// ended. The same part taken twice stays one song.
  ///
  /// Throws [EngineException] and [BannedSongException]; no file is left
  /// behind then.
  Future<Song> extract({
    required String locator,
    required int startFl,
    required int endFl,
    int fadeInFl = 0,
    int fadeOutFl = 0,
    required String title,
    required String sourceName,
    String sourceUrl = '',
    String license = '',
    SongOrigin origin = SongOrigin.clip,
    bool keptApart = false,
    void Function(EngineTask<ExtractedAudio> task)? onTask,
    bool Function()? cancelled,
  }) async {
    await future;
    final engine = await ref.read(engineProvider.future);
    final who = await _who();
    final id = _newId();
    final dir = p.join(_dir, id);
    var kept = false;
    try {
      Directory(dir).createSync(recursive: true);
      final task = engine.extractAudio(
        AudioExtractRequest(
          locator: locator,
          startFl: startFl,
          endFl: endFl,
          fadeInFl: fadeInFl,
          fadeOutFl: fadeOutFl,
          outPath: p.join(dir, 'audio'),
        ),
      );
      onTask?.call(task);
      final r = await task.result;
      if (cancelled?.call() ?? false) throw TaskCancelledException(task.id);
      final lib = state.requireValue;
      if (lib.log.byFingerprint(r.fingerprint) case final b? when b.banned) {
        throw BannedSongException(b);
      }
      final same = lib.songs
          .where((s) => s.fingerprint == r.fingerprint)
          .firstOrNull;
      if (same != null) return same;
      final named = lib.log.byName(fileName: title);
      final song = Song(
        id: id,
        file: p.basename(r.path.replaceAll(r'\', '/')),
        title: lib.freeTitle(title),
        fingerprint: r.fingerprint,
        durationFl: r.durationFl,
        addedAt: DateTime.now().millisecondsSinceEpoch,
        origin: origin,
        license: license.cut(kNoteMax),
        bytes: r.bytes,
        keptApart: keptApart,
      );
      kept = true;
      _add(
        song,
        named: (named?.banned ?? true) ? null : named,
        sourceName: sourceName,
        sourceUrl: sourceUrl,
        who: who,
      );
      return song;
    } on FileSystemException catch (e) {
      throw EngineException(_full(e) ? AcError.diskFull : AcError.io);
    } finally {
      if (!kept) await _drop(id);
    }
  }

  /// File name of a path or platform address.
  static String nameOf(String locator) {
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

  /// The record of [s]; every song has one.
  SongRecord recordOf(Song s) =>
      state.requireValue.log.byFingerprint(s.fingerprint) ?? _recordOf(s);

  /// Bans a song or lifts the ban. A banned song leaves the library; its
  /// file stays while a project uses it. Lifting does not bring it back.
  Future<SongRecord> setStatus(
    SongRecord record, {
    required bool banned,
    required String by,
    required String device,
    String? platform,
    String? claimedAt,
    String? reason,
  }) async {
    final lib = state.requireValue;
    final known = lib.log.current(record);
    final old = known ?? record;
    final next = old.changed(
      banned ? SongStatus.banned : SongStatus.unbanned,
      now: DateTime.now(),
      by: by,
      device: device,
      platform: platform,
      claimedAt: claimedAt,
      reason: reason,
    );
    _setLog(
      known == null
          ? MusicLog([...lib.log.records, next])
          : lib.log.replace(old, next),
    );
    if (banned) {
      for (final s in lib.songs) {
        if (next.fingerprints.contains(s.fingerprint)) await delete(s.id);
      }
    }
    return next;
  }

  /// [setStatus] without its questions.
  void setBanned(Song s, {required bool banned}) {
    final who = ref.read(musicIdentityProvider).value;
    setStatus(
      recordOf(s),
      banned: banned,
      by: who?.name ?? '',
      device: who?.device ?? '',
    ).ignore();
  }

  /// [note] is left as it is when null.
  void setSource(
    SongRecord record, {
    required String name,
    required String url,
    String? note,
  }) {
    final log = state.requireValue.log;
    final old = log.current(record);
    if (old == null) return;
    final n = name.trim().cut(kNoteMax), u = url.trim().cut(kNoteMax);
    final text = note?.trim().cut(kNoteMax) ?? old.note ?? '';
    if (old.sourceName == n && old.sourceUrl == u && (old.note ?? '') == text) {
      return;
    }
    _setLog(
      log.replace(
        old,
        old.copyWith(
          sourceName: n,
          sourceUrl: u,
          note: () => text.isEmpty ? null : text,
          editedAt: () => old.nextChange(DateTime.now()),
        ),
      ),
    );
  }

  void setLicense(String id, String note) =>
      _edit(id, (s) => s.copyWith(license: note.trim().cut(kNoteMax)));

  // Made outside of a method: a closure sent to another isolate must not
  // hold on to this controller.
  static (MusicLog, LogSummary) Function() _mergeJob(
    MusicLog mine,
    Uint8List bytes,
    DateTime now,
  ) =>
      () => mergeLogFile(mine, bytes, now: now);

  static Uint8List Function() _encodeJob(
    MusicLog log,
    DateTime now,
    String by,
    String device,
  ) =>
      () => log.encode(now: now, by: by, device: device);

  /// Reads a file of the team into the list, all of it or nothing. Throws
  /// [LogFileException], or [FileSystemException] when it cannot be saved.
  Future<LogSummary> importLog(Uint8List bytes) async {
    await future;
    final io = ref.read(musicLogIoProvider);
    while (true) {
      final mine = state.requireValue.log;
      final now = DateTime.now();
      final (merged, sum) = await io.heavy(_mergeJob(mine, bytes, now));
      final lib = state.requireValue;
      // Changed by hand meanwhile: once more with that.
      if (!identical(lib.log, mine)) continue;
      final log = _link(merged, lib.songs);
      if (!sum.nothingNew || !identical(log, merged)) {
        _writeLog(log);
        state = AsyncData(lib.copyWith(log: log));
      }
      await ref
          .read(musicIdentityProvider.notifier)
          .imported(now, sum.by.isEmpty ? sum.device : sum.by);
      return sum;
    }
  }

  /// The whole list as a file for the team.
  Future<(String name, Uint8List bytes)> exportLog() async {
    final lib = await future;
    final (by, device) = await _who();
    final now = DateTime.now();
    return (
      MusicLog.fileName(now),
      await ref
          .read(musicLogIoProvider)
          .heavy(_encodeJob(lib.log, now, by, device)),
    );
  }

  void dismissNotice() => _set(state.requireValue.copyWith(noticeSeen: true));

  /// Takes the song off the list. Its file stays while a project uses it.
  Future<void> delete(String id) async {
    _kept[id] = state.requireValue.byId(id)?.bytes ?? 0;
    _set(
      state.requireValue.copyWith(
        keptBytes: _keptBytes,
        songs: [
          for (final s in state.requireValue.songs)
            if (s.id != id) s,
        ],
      ),
    );
    final files = ref.read(musicFilesProvider);
    for (final old in _kept.keys.toList()) {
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
    if (ref.mounted) {
      _set(state.requireValue.copyWith(keptBytes: _keptBytes));
    }
  }
}

/// Fingerprints of the songs that may not be used.
final bannedSongsProvider = Provider<Set<String>>(
  (ref) =>
      ref
          .watch(musicLibraryProvider.select((v) => v.value?.log))
          ?.bannedFingerprints ??
      const {},
);

/// The engine can take the sound out of a video; null while it starts.
final canExtractProvider = Provider<bool?>(
  (ref) => ref.watch(engineProvider).value?.canExtractAudio,
);

final musicLibraryProvider =
    AsyncNotifierProvider<MusicLibraryController, MusicLibrary>(
      MusicLibraryController.new,
    );
