// "Nhạc của tôi" (F-058): songs kept in the app data of this machine.

import '../../../core/text/vn_fold.dart';
import 'music_log.dart';

/// How a song got into the library.
enum SongOrigin { file, clip, made }

class Song {
  const Song({
    required this.id,
    required this.file,
    required this.title,
    required this.fingerprint,
    required this.durationFl,
    this.favorite = false,
    this.addedAt = 0,
    this.usedAt = 0,
    this.origin = SongOrigin.file,
    this.license = '',
    this.bytes = 0,
    this.keptApart = false,
  });

  factory Song.fromJson(Map<Object?, Object?> j) => Song(
    id: j['id']! as String,
    file: j['file']! as String,
    title: j['title'] as String? ?? '',
    fingerprint: j['fingerprint'] as String? ?? '',
    durationFl: (j['durationFl'] as num?)?.toInt() ?? 0,
    favorite: j['favorite'] == true,
    addedAt: (j['addedAt'] as num?)?.toInt() ?? 0,
    usedAt: (j['usedAt'] as num?)?.toInt() ?? 0,
    origin: SongOrigin.values.asNameMap()[j['origin']] ?? SongOrigin.file,
    license: j['license'] as String? ?? '',
    bytes: (j['bytes'] as num?)?.toInt() ?? 0,
    keptApart: j['keptApart'] == true,
  );

  /// Name of its own folder in the library.
  final String id;

  /// File name inside that folder.
  final String file;
  final String title;
  final String fingerprint;
  final int durationFl;
  final bool favorite;

  /// Milliseconds since the epoch; [usedAt] 0 = never added to a project.
  final int addedAt;
  final int usedAt;
  final SongOrigin origin;

  /// The user's own note about the licence, up to [kNoteMax] characters.
  final String license;

  /// Size of the file; 0 = not known.
  final int bytes;

  /// Added although its name is that of a banned song: another song, so it
  /// is never joined with that record again.
  final bool keptApart;

  Song copyWith({
    String? title,
    bool? favorite,
    int? usedAt,
    String? license,
    int? bytes,
  }) => Song(
    id: id,
    file: file,
    title: title ?? this.title,
    fingerprint: fingerprint,
    durationFl: durationFl,
    favorite: favorite ?? this.favorite,
    addedAt: addedAt,
    usedAt: usedAt ?? this.usedAt,
    origin: origin,
    license: license ?? this.license,
    bytes: bytes ?? this.bytes,
    keptApart: keptApart,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'file': file,
    'title': title,
    'fingerprint': fingerprint,
    'durationFl': durationFl,
    if (favorite) 'favorite': true,
    'addedAt': addedAt,
    if (usedAt > 0) 'usedAt': usedAt,
    if (origin != SongOrigin.file) 'origin': origin.name,
    if (license.isNotEmpty) 'license': license,
    if (bytes > 0) 'bytes': bytes,
    if (keptApart) 'keptApart': true,
  };
}

enum SongFilter { recent, favorites, all, files, clips, made }

enum SongSort { added, title, duration }

class MusicLibrary {
  MusicLibrary({
    this.songs = const [],
    MusicLog? log,
    this.noticeSeen = false,
    this.keptBytes = 0,
    this.importing,
  }) : log = log ?? MusicLog();

  static const recentCount = 20;

  /// Newest first; also the banned ones whose file is still here.
  final List<Song> songs;

  /// Every song ever added here or read from a file of the team.
  final MusicLog log;

  /// The note about rights was dismissed.
  final bool noticeSeen;

  /// Files of deleted songs that a project still uses.
  final int keptBytes;

  /// (done, total) while files are being imported.
  final (int, int)? importing;

  bool isBanned(String? fingerprint) => log.isBanned(fingerprint);

  Song? byId(String? id) => songs.where((s) => s.id == id).firstOrNull;

  /// The file of [r] on this machine, if there is one.
  Song? songOf(SongRecord r) =>
      songs.where((s) => r.fingerprints.contains(s.fingerprint)).firstOrNull;

  /// Songs that may be used.
  int get count => songs.where((s) => !isBanned(s.fingerprint)).length;

  int get bytes => songs.fold(0, (sum, s) => sum + s.bytes);

  /// [title], with a number behind it when it is taken.
  String freeTitle(String title) {
    final taken = {for (final s in songs) s.title};
    var out = title;
    for (var n = 2; taken.contains(out); n++) {
      out = '$title ($n)';
    }
    return out;
  }

  /// Banned songs are never listed. The recent ones keep their own order.
  List<Song> list(
    SongFilter filter,
    String query, {
    SongSort sort = SongSort.added,
  }) {
    bool ok(Song s) => switch (filter) {
      SongFilter.favorites => s.favorite,
      SongFilter.recent => s.usedAt > 0,
      SongFilter.all => true,
      SongFilter.files => s.origin == SongOrigin.file,
      SongFilter.clips => s.origin == SongOrigin.clip,
      SongFilter.made => s.origin == SongOrigin.made,
    };
    final q = query.trim();
    final out = [
      for (final s in songs)
        if (!isBanned(s.fingerprint) &&
            ok(s) &&
            (q.isEmpty || vnContains(s.title, q)))
          s,
    ];
    if (filter == SongFilter.recent) {
      out.sort((a, b) => b.usedAt.compareTo(a.usedAt));
      return out.take(recentCount).toList();
    }
    switch (sort) {
      case SongSort.added:
        break;
      case SongSort.title:
        final keys = {for (final s in out) s.id: foldVietnamese(s.title)};
        out.sort((a, b) => keys[a.id]!.compareTo(keys[b.id]!));
      case SongSort.duration:
        out.sort((a, b) => a.durationFl.compareTo(b.durationFl));
    }
    return out;
  }

  MusicLibrary copyWith({
    List<Song>? songs,
    MusicLog? log,
    bool? noticeSeen,
    int? keptBytes,
    (int, int)? Function()? importing,
  }) => MusicLibrary(
    songs: songs ?? this.songs,
    log: log ?? this.log,
    noticeSeen: noticeSeen ?? this.noticeSeen,
    keptBytes: keptBytes ?? this.keptBytes,
    importing: importing == null ? this.importing : importing(),
  );
}
