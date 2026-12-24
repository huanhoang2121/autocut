// "Nhạc của tôi" (F-058): songs kept in the app data of this machine, and
// the songs marked as banned here.

import '../../../core/text/vn_fold.dart';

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

  Song copyWith({String? title, bool? favorite, int? usedAt}) => Song(
    id: id,
    file: file,
    title: title ?? this.title,
    fingerprint: fingerprint,
    durationFl: durationFl,
    favorite: favorite ?? this.favorite,
    addedAt: addedAt,
    usedAt: usedAt ?? this.usedAt,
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
  };
}

enum SongFilter { recent, favorites, all, banned }

/// Whether a song may be used; the newest change counts.
class BanRecord {
  const BanRecord({
    required this.name,
    required this.banned,
    required this.changedAt,
  });

  factory BanRecord.fromJson(Map<Object?, Object?> j) => BanRecord(
    name: j['name'] as String? ?? '',
    banned: j['banned'] == true,
    changedAt: (j['changedAt'] as num?)?.toInt() ?? 0,
  );

  final String name;
  final bool banned;
  final int changedAt;

  Map<String, Object?> toJson() => {
    'name': name,
    'banned': banned,
    'changedAt': changedAt,
  };
}

class MusicLibrary {
  const MusicLibrary({
    this.songs = const [],
    this.bans = const {},
    this.noticeSeen = false,
    this.importing,
  });

  static const recentCount = 20;

  /// Newest first.
  final List<Song> songs;

  /// By file fingerprint.
  final Map<String, BanRecord> bans;

  /// The note about rights was dismissed.
  final bool noticeSeen;

  /// (done, total) while files are being imported.
  final (int, int)? importing;

  bool isBanned(String? fingerprint) => bans[fingerprint]?.banned ?? false;

  Song? byId(String? id) => songs.where((s) => s.id == id).firstOrNull;

  /// Banned songs are listed only under [SongFilter.banned].
  List<Song> list(SongFilter filter, String query) {
    bool ok(Song s) => switch (filter) {
      SongFilter.banned => isBanned(s.fingerprint),
      SongFilter.favorites => s.favorite && !isBanned(s.fingerprint),
      SongFilter.recent => s.usedAt > 0 && !isBanned(s.fingerprint),
      SongFilter.all => !isBanned(s.fingerprint),
    };
    final q = query.trim();
    final out = [
      for (final s in songs)
        if (ok(s) && (q.isEmpty || vnContains(s.title, q))) s,
    ];
    if (filter != SongFilter.recent) return out;
    out.sort((a, b) => b.usedAt.compareTo(a.usedAt));
    return out.take(recentCount).toList();
  }

  MusicLibrary copyWith({
    List<Song>? songs,
    Map<String, BanRecord>? bans,
    bool? noticeSeen,
    (int, int)? Function()? importing,
  }) => MusicLibrary(
    songs: songs ?? this.songs,
    bans: bans ?? this.bans,
    noticeSeen: noticeSeen ?? this.noticeSeen,
    importing: importing == null ? this.importing : importing(),
  );
}
