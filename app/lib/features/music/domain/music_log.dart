// The team's list of banned songs and where every song came from (F-058 6-8,
// m2-music-regions.md 4). Plain Dart: the records, the text file they are
// exchanged with, and how two lists become one ("the newest change wins").

import 'dart:convert';
import 'dart:typed_data';

import '../../../core/text/vn_fold.dart';

enum SongStatus { normal, banned, unbanned }

/// Longest texts a person can enter.
const kUserNameMax = 50;
const kNoteMax = 500;

/// Who the shipped records come from.
const kAppDefaultName = 'Mặc định của app';

/// A record this much later than the clock of this machine is pointed out.
const kOddTimeLimit = Duration(hours: 24);

/// `2026-12-25T03:04:05Z`.
String logTimeText(DateTime t) {
  final u = t.toUtc();
  String two(int v) => v < 10 ? '0$v' : '$v';
  return '${u.year.toString().padLeft(4, '0')}-${two(u.month)}-${two(u.day)}'
      'T${two(u.hour)}:${two(u.minute)}:${two(u.second)}Z';
}

/// Reads exactly what [logTimeText] writes, null for anything else. Lists
/// hold tens of thousands of times: the general parser is slow for them.
DateTime? _plainTime(String s) {
  if (s.length != 20) return null;
  final v = [0, 0, 0, 0, 0, 0];
  var part = 0;
  for (var i = 0; i < 19; i++) {
    final c = s.codeUnitAt(i);
    if (i == 4 || i == 7 || i == 10 || i == 13 || i == 16) {
      if (c != '--T::'.codeUnitAt(part)) return null;
      part++;
    } else {
      if (c < 0x30 || c > 0x39) return null;
      v[part] = v[part] * 10 + c - 0x30;
    }
  }
  final ok =
      s.codeUnitAt(19) == 0x5A &&
      v[1] >= 1 &&
      v[1] <= 12 &&
      v[2] >= 1 &&
      v[2] <= 28 &&
      v[3] < 24 &&
      v[4] < 60 &&
      v[5] < 60;
  return ok ? DateTime.utc(v[0], v[1], v[2], v[3], v[4], v[5]) : null;
}

DateTime toLogTime(DateTime t) => DateTime.fromMillisecondsSinceEpoch(
  t.millisecondsSinceEpoch ~/ 1000 * 1000,
  isUtc: true,
);

/// `YYYY-MM-DD` of a day as shown on this machine.
String logDayText(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

final _spaces = RegExp(r'\s+');
final _notLetters = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
final _day = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final _zone = RegExp(r'(Z|z|[+-]\d{2}:?\d{2})$');

/// Lower case, no accents, single spaces.
String songKey(String s) => foldVietnamese(s).replaceAll(_spaces, ' ').trim();

/// As [songKey], with `_`, `-` and the like read as spaces: file names are
/// written in many ways.
String looseKey(String s) =>
    foldVietnamese(s).replaceAll(_notLetters, ' ').trim();

bool _before(DateTime? a, DateTime? b) =>
    b != null && (a == null || a.isBefore(b));

/// One change of the status; only ever added.
class LogChange {
  const LogChange({
    required this.status,
    this.at,
    this.by = '',
    this.device = '',
    this.platform,
    this.claimedAt,
    this.reason,
    this.extra = const {},
  });

  /// Whole seconds, UTC.
  final DateTime? at;
  final String by;
  final String device;
  final SongStatus status;
  final String? platform;
  final String? claimedAt;
  final String? reason;

  /// Fields of a newer app, kept as they are.
  final Map<String, Object?> extra;

  bool sameChange(LogChange o) =>
      at == o.at && status == o.status && by == o.by && device == o.device;

  @override
  int get hashCode => Object.hash(at, by, device, status);

  static const _fields = {
    'at', 'by', 'device', 'status', 'platform', 'claimedAt', 'reason', //
  };

  static Map<String, Object?> unknown(Map<Object?, Object?> json) =>
      json.keys.every(_fields.contains)
      ? const {}
      : {
          for (final MapEntry(:key, :value) in json.entries)
            if (key is String && !_fields.contains(key)) key: value,
        };

  /// Two notes of the same change.
  @override
  bool operator ==(Object other) => other is LogChange && sameChange(other);

  Map<String, Object?> toJson() => {
    ...extra,
    'at': ?(at == null ? null : logTimeText(at!)),
    'by': by,
    'device': device,
    'status': status.name,
    'platform': ?platform,
    'claimedAt': ?claimedAt,
    'reason': ?reason,
  };
}

class SongRecord {
  const SongRecord({
    required this.title,
    this.artist = '',
    this.fingerprints = const [],
    this.sourceName = '',
    this.sourceUrl = '',
    this.sourceExtra = const {},
    this.downloadedAt,
    this.status = SongStatus.normal,
    this.platform,
    this.claimedAt,
    this.note,
    this.changedAt,
    this.changedBy = '',
    this.device = '',
    this.editedAt,
    this.history = const [],
    this.extra = const {},
  });

  final String title;
  final String artist;
  final List<String> fingerprints;
  final String sourceName;
  final String sourceUrl;
  final Map<String, Object?> sourceExtra;

  /// `YYYY-MM-DD`, as [claimedAt].
  final String? downloadedAt;
  final SongStatus status;
  final String? platform;
  final String? claimedAt;
  final String? note;

  /// When the status changed last (or the song was added), whole seconds UTC.
  /// Null in files from before it was kept: older than everything else.
  final DateTime? changedAt;
  final String changedBy;
  final String device;

  /// Set when the texts were edited after [changedAt]: an edited link must
  /// not look like a newer ban.
  final DateTime? editedAt;

  /// Oldest first.
  final List<LogChange> history;
  final Map<String, Object?> extra;

  bool get banned => status == SongStatus.banned;

  DateTime? get textsAt => _before(changedAt, editedAt) ? editedAt : changedAt;

  /// Empty without an artist: a bare title is no identity ("intro").
  String get nameKey => songKey(artist).isEmpty
      ? ''
      : '${songKey(title)}\u0000${songKey(artist)}';

  /// Name with the artist, for messages.
  String get fullName => artist.isEmpty ? title : '$title – $artist';

  SongRecord copyWith({
    String? title,
    String? artist,
    List<String>? fingerprints,
    String? sourceName,
    String? sourceUrl,
    Map<String, Object?>? sourceExtra,
    String? Function()? downloadedAt,
    SongStatus? status,
    String? Function()? platform,
    String? Function()? claimedAt,
    String? Function()? note,
    DateTime? Function()? changedAt,
    String? changedBy,
    String? device,
    DateTime? Function()? editedAt,
    List<LogChange>? history,
    Map<String, Object?>? extra,
  }) => SongRecord(
    title: title ?? this.title,
    artist: artist ?? this.artist,
    fingerprints: fingerprints ?? this.fingerprints,
    sourceName: sourceName ?? this.sourceName,
    sourceUrl: sourceUrl ?? this.sourceUrl,
    sourceExtra: sourceExtra ?? this.sourceExtra,
    downloadedAt: downloadedAt == null ? this.downloadedAt : downloadedAt(),
    status: status ?? this.status,
    platform: platform == null ? this.platform : platform(),
    claimedAt: claimedAt == null ? this.claimedAt : claimedAt(),
    note: note == null ? this.note : note(),
    changedAt: changedAt == null ? this.changedAt : changedAt(),
    changedBy: changedBy ?? this.changedBy,
    device: device ?? this.device,
    editedAt: editedAt == null ? this.editedAt : editedAt(),
    history: history ?? this.history,
    extra: extra ?? this.extra,
  );

  /// The time of the next change: now, but always after the last one, also
  /// when that came from a machine whose clock runs ahead.
  DateTime nextChange(DateTime now) {
    final t = toLogTime(now), last = textsAt;
    return last == null || last.isBefore(t)
        ? t
        : last.add(const Duration(seconds: 1));
  }

  /// This song after [status] was set by hand.
  SongRecord changed(
    SongStatus status, {
    required DateTime now,
    required String by,
    required String device,
    String? platform,
    String? claimedAt,
    String? reason,
  }) {
    final at = nextChange(now);
    final ban = status == SongStatus.banned;
    final why = reason == null || reason.isEmpty ? null : reason;
    return copyWith(
      status: status,
      platform: ban ? () => platform : null,
      claimedAt: ban ? () => claimedAt : null,
      note: ban ? () => why : null,
      changedAt: () => at,
      changedBy: by,
      device: device,
      editedAt: () => null,
      history: [
        ...history,
        LogChange(
          at: at,
          by: by,
          device: device,
          status: status,
          platform: ban ? platform : null,
          claimedAt: ban ? claimedAt : null,
          reason: why,
        ),
      ],
    );
  }

  Map<String, Object?> toJson() => {
    ...extra,
    'title': title,
    'artist': artist,
    'fingerprints': fingerprints,
    'source': {...sourceExtra, 'name': sourceName, 'url': sourceUrl},
    'downloadedAt': ?downloadedAt,
    'status': status.name,
    'platform': ?platform,
    'claimedAt': ?claimedAt,
    'note': ?note,
    'changedAt': ?(changedAt == null ? null : logTimeText(changedAt!)),
    'changedBy': changedBy,
    'device': device,
    'editedAt': ?(editedAt == null ? null : logTimeText(editedAt!)),
    'history': [for (final h in history) h.toJson()],
  };

  /// Throws [FormatException] when the fields make no record.
  factory SongRecord.fromJson(Map<String, Object?> j) {
    final j2 = Map.of(j);
    String text(Object? v, String field) => switch (v) {
      null => '',
      final String s => s,
      _ => throw FormatException(field),
    };
    String? opt(Object? v, String field) {
      final s = text(v, field).trim();
      return s.isEmpty ? null : s;
    }

    String? day(Object? v, String field) {
      final s = opt(v, field);
      if (s == null) return null;
      final d = _day.hasMatch(s) ? DateTime.tryParse(s) : null;
      if (d == null || logDayText(d) != s) throw FormatException(field);
      return s;
    }

    DateTime? time(Object? v, String field) {
      if (v is String) {
        if (_plainTime(v) case final t?) return t;
      }
      final s = opt(v, field)?.replaceFirst(' ', 'T');
      if (s == null) return null;
      final t = DateTime.tryParse(
        s.contains('T') && !_zone.hasMatch(s) ? '${s}Z' : s,
      );
      if (t == null) throw FormatException(field);
      return toLogTime(t.isUtc ? t : DateTime.utc(t.year, t.month, t.day));
    }

    SongStatus status(Object? v) => v == null
        ? SongStatus.normal
        : SongStatus.values.asNameMap()[v] ??
              (throw const FormatException('status'));

    List<Object?> list(Object? v, String field) => switch (v) {
      null => const [],
      final List<Object?> l => l,
      _ => throw FormatException(field),
    };

    final title = text(j2.remove('title'), 'title').trim();
    if (title.isEmpty) throw const FormatException('title');
    final source = switch (j2.remove('source')) {
      null => <String, Object?>{},
      final Map<Object?, Object?> m => Map.of(m.cast<String, Object?>()),
      _ => throw const FormatException('source'),
    };
    final history = <LogChange>[];
    for (final h in list(j2.remove('history'), 'history')) {
      if (h is! Map) throw const FormatException('history');
      history.add(
        LogChange(
          at: time(h['at'], 'at'),
          by: text(h['by'], 'by'),
          device: text(h['device'], 'device'),
          status: status(h['status']),
          platform: opt(h['platform'], 'platform'),
          claimedAt: day(h['claimedAt'], 'claimedAt'),
          reason: opt(h['reason'], 'reason'),
          extra: LogChange.unknown(h),
        ),
      );
    }
    final r = SongRecord(
      title: title,
      artist: text(j2.remove('artist'), 'artist').trim(),
      fingerprints: {
        for (final f in list(j2.remove('fingerprints'), 'fingerprints'))
          if (text(f, 'fingerprints').isNotEmpty) f! as String,
      }.toList(),
      sourceName: text(source.remove('name'), 'source'),
      sourceUrl: text(source.remove('url'), 'source'),
      sourceExtra: source,
      downloadedAt: day(j2.remove('downloadedAt'), 'downloadedAt'),
      status: status(j2.remove('status')),
      platform: opt(j2.remove('platform'), 'platform'),
      claimedAt: day(j2.remove('claimedAt'), 'claimedAt'),
      note: opt(j2.remove('note'), 'note'),
      changedAt: time(j2.remove('changedAt'), 'changedAt'),
      changedBy: text(j2.remove('changedBy'), 'changedBy'),
      device: text(j2.remove('device'), 'device'),
      editedAt: time(j2.remove('editedAt'), 'editedAt'),
      history: history,
      extra: j2,
    );
    return r._tidy();
  }

  /// History sorted, without doubles, and with the current status in it.
  SongRecord _tidy() {
    final now = LogChange(
      at: changedAt,
      by: changedBy,
      device: device,
      status: status,
      platform: platform,
      claimedAt: claimedAt,
      reason: note,
    );
    return copyWith(
      history: _joinHistory(history, [
        if (status != SongStatus.normal &&
            changedAt != null &&
            !history.any(now.sameChange))
          now,
      ]).$1,
    );
  }
}

/// Both histories in one, and whether [b] added anything to [a].
(List<LogChange>, bool) _joinHistory(List<LogChange> a, List<LogChange> b) {
  final seen = <LogChange>{};
  final out = [
    for (final h in a)
      if (seen.add(h)) h,
  ];
  final before = out.length;
  out.addAll([
    for (final h in b)
      if (seen.add(h)) h,
  ]);
  final more = out.length > before;
  var sorted = true;
  for (var i = 1; i < out.length && sorted; i++) {
    sorted = !_before(out[i].at, out[i - 1].at);
  }
  if (sorted) return (out, more);
  final order = [for (final (i, h) in out.indexed) (h, i)]
    ..sort((x, y) {
      final p = x.$1.at, q = y.$1.at;
      if (p == q) return x.$2.compareTo(y.$2);
      return _before(p, q) ? -1 : 1;
    });
  return ([for (final (h, _) in order) h], more);
}

/// [other] put together with [mine]. `tie`: same second, different status.
({SongRecord record, bool changed, bool tie}) mergeRecords(
  SongRecord mine,
  SongRecord other,
) {
  // A song that was only added never outdoes a ban or its lifting.
  var status = mine;
  var tie = false;
  if (other.status == SongStatus.normal) {
    if (mine.status == SongStatus.normal &&
        _before(mine.changedAt, other.changedAt)) {
      status = other;
    }
  } else if (mine.status == SongStatus.normal ||
      _before(mine.changedAt, other.changedAt)) {
    status = other;
  } else if (mine.changedAt == other.changedAt && mine.status != other.status) {
    tie = true;
    if (other.banned) status = other;
  }
  final newer = _before(mine.textsAt, other.textsAt) ? other : mine;
  final older = identical(newer, mine) ? other : mine;
  String text(String a, String b) => a.isEmpty ? b : a;

  final String? note;
  if (mine.status == SongStatus.normal || other.status == SongStatus.normal) {
    note = status.note ?? mine.note ?? other.note;
  } else {
    note = newer.note;
  }
  final prints = <String>{...mine.fingerprints, ...other.fingerprints};
  final (history, moreHistory) = _joinHistory(mine.history, other.history);
  final record = SongRecord(
    title: newer.title,
    artist: text(newer.artist, older.artist),
    fingerprints: prints.toList(),
    sourceName: text(newer.sourceName, older.sourceName),
    sourceUrl: text(newer.sourceUrl, older.sourceUrl),
    sourceExtra: _join(newer.sourceExtra, older.sourceExtra),
    downloadedAt: newer.downloadedAt ?? older.downloadedAt,
    status: status.status,
    platform: status.platform,
    claimedAt: status.claimedAt,
    note: note,
    changedAt: status.changedAt,
    changedBy: status.changedBy,
    device: status.device,
    editedAt: _before(status.changedAt, newer.textsAt) ? newer.textsAt : null,
    history: history,
    extra: _join(newer.extra, older.extra),
  );
  final changed =
      moreHistory ||
      prints.length != mine.fingerprints.length ||
      _head(record) != _head(mine);
  return (record: record, changed: changed, tie: tie && changed);
}

Map<String, Object?> _join(Map<String, Object?> a, Map<String, Object?> b) => {
  ...a,
  for (final e in b.entries)
    if (!a.containsKey(e.key)) e.key: e.value,
};

/// The record without its history, for comparing.
String _head(SongRecord r) =>
    jsonEncode(r.copyWith(history: const []).toJson());

/// What reading a file into the list did.
class LogSummary {
  int added = 0;
  int updated = 0;
  final List<SongRecord> newlyBanned = [];
  final List<SongRecord> newlyUnbanned = [];
  int conflicts = 0;

  /// Line numbers that make no record, from 1.
  List<int> badLines = [];

  /// Changes from later than this machine's clock allows.
  final List<SongRecord> oddTimes = [];

  /// Name and machine in the first line of the file.
  String by = '';
  String device = '';

  bool get nothingNew => added == 0 && updated == 0;
}

class MusicLog {
  MusicLog([this.records = const []]);

  static final _start = DateTime.utc(2026, 12, 3);

  /// Claimed on Facebook on 2026-12-03 (F-058 6).
  static final MusicLog shipped = MusicLog([
    for (final (title, artist) in const [
      ('Upbeat Music', 'The_Mountain'),
      ('Vlog Sunny Travel Diary', 'alex-morgan'),
    ])
      SongRecord(
        title: title,
        artist: artist,
        status: SongStatus.banned,
        platform: 'Facebook',
        claimedAt: '2026-12-03',
        changedAt: _start,
        changedBy: kAppDefaultName,
      )._tidy(),
  ]);

  final List<SongRecord> records;

  late final Map<String, SongRecord> _byPrint = {
    for (final r in records.reversed)
      for (final f in r.fingerprints) f: r,
  };

  /// File names of a song say both, in either order.
  late final List<(SongRecord, String, String)> _named = [
    for (final r in records)
      if (looseKey(r.title).isNotEmpty && looseKey(r.artist).isNotEmpty)
        (r, ' ${looseKey(r.title)} ', ' ${looseKey(r.artist)} '),
  ];

  SongRecord? byFingerprint(String? fingerprint) => _byPrint[fingerprint];

  bool isBanned(String? fingerprint) => _byPrint[fingerprint]?.banned ?? false;

  late final Set<String> bannedFingerprints = {
    for (final e in _byPrint.entries)
      if (e.value.banned) e.key,
  };

  /// The record of a song known only by name: by its tags, else when the
  /// file name holds both the title and the artist.
  SongRecord? byName({
    String? title,
    String? artist,
    required String fileName,
  }) {
    final t = looseKey(title ?? ''), a = looseKey(artist ?? '');
    if (a.isNotEmpty) {
      final name = t.isEmpty ? looseKey(fileName) : t;
      for (final (r, rt, ra) in _named) {
        if (rt == ' $name ' && ra == ' $a ') return r;
      }
      if (t.isNotEmpty) return null;
    }
    final name = ' ${looseKey(fileName)} ';
    for (final (r, rt, ra) in _named) {
      if (name.contains(rt) && name.contains(ra)) return r;
    }
    return null;
  }

  /// The record [old] became after changes to the list.
  SongRecord? current(SongRecord old) =>
      records.where((r) => identical(r, old)).firstOrNull ??
      old.fingerprints.map(byFingerprint).nonNulls.firstOrNull ??
      records
          .where(
            (r) => old.nameKey.isEmpty
                ? r.title == old.title && r.artist.isEmpty
                : r.nameKey == old.nameKey,
          )
          .firstOrNull;

  MusicLog replace(SongRecord old, SongRecord by) =>
      MusicLog([for (final r in records) identical(r, old) ? by : r]);

  /// Adds the records of [other]; nothing is ever removed.
  (MusicLog, LogSummary) merge(MusicLog other, {required DateTime now}) {
    final sum = LogSummary();
    final latest = toLogTime(now).add(kOddTimeLimit);
    final list = List<SongRecord?>.of(records);
    final prints = <String, int>{};
    final names = <String, int>{};
    // Songs without an artist, by title.
    final titles = <String, List<int>>{};
    void index(int i, SongRecord r) {
      for (final f in r.fingerprints) {
        prints[f] = i;
      }
      r.nameKey.isEmpty
          ? (titles[songKey(r.title)] ??= []).add(i)
          : names[r.nameKey] = i;
    }

    Set<int> matches(SongRecord r) {
      final out = <int>{for (final f in r.fingerprints) ?prints[f]};
      if (r.nameKey.isNotEmpty) {
        final i = names[r.nameKey];
        // The name may have changed since it was noted down.
        if (i != null && list[i]?.nameKey == r.nameKey) out.add(i);
      } else if (out.isEmpty) {
        // Two songs may share a bare title: the sound decides if known.
        for (final i in titles[songKey(r.title)] ?? const <int>[]) {
          final o = list[i];
          if (o == null || o.nameKey.isNotEmpty) continue;
          if (songKey(o.title) != songKey(r.title)) continue;
          if (r.fingerprints.isEmpty || o.fingerprints.isEmpty) return {i};
        }
      }
      return out..removeWhere((i) => list[i] == null);
    }

    for (final (i, r) in records.indexed) {
      index(i, r);
    }
    for (final r in other.records) {
      var ids = matches(r);
      final SongRecord result;
      final SongStatus? was;
      if (ids.isEmpty) {
        was = null;
        result = r;
        index(list.length, r);
        list.add(r);
        sum.added++;
      } else {
        final at = ids.first;
        was = ids.any((i) => list[i]!.banned)
            ? SongStatus.banned
            : list[at]!.status;
        var m = mergeRecords(list[at]!, r);
        var changed = m.changed, tie = m.tie;
        // The new one may show that two records are the same song.
        while (true) {
          ids = {...ids, ...matches(m.record)}..remove(at);
          ids.removeWhere((i) => list[i] == null);
          if (ids.isEmpty) break;
          final i = ids.first;
          m = mergeRecords(m.record, list[i]!);
          list[i] = null;
          changed = true;
          tie = tie || m.tie;
        }
        if (!changed) continue;
        result = m.record;
        list[at] = result;
        index(at, result);
        sum.updated++;
        if (tie) sum.conflicts++;
      }
      if (result.banned && was != SongStatus.banned) {
        sum.newlyBanned.add(result);
      } else if (was == SongStatus.banned && !result.banned) {
        sum.newlyUnbanned.add(result);
      }
      if (r.changedAt?.isAfter(latest) ?? false) sum.oddTimes.add(result);
    }
    return (MusicLog(list.nonNulls.toList()), sum);
  }

  /// UTF-8 text, one JSON object a line.
  Uint8List encode({
    required DateTime now,
    required String by,
    required String device,
  }) {
    final b = StringBuffer()
      ..writeln(
        jsonEncode({
          'autocut': 'music-log',
          'version': kMusicLogVersion,
          'exportedAt': logTimeText(now),
          'by': by,
          'device': device,
        }),
      );
    for (final r in records) {
      b.writeln(jsonEncode(r.toJson()));
    }
    return utf8.encode(b.toString());
  }

  static String fileName(DateTime now) =>
      'autocut-nhac-${logDayText(now).replaceAll('-', '')}.txt';
}

const kMusicLogVersion = 1;

enum LogFileProblem { notText, noHeader, tooNew }

class LogFileException implements Exception {
  const LogFileException(this.problem);

  final LogFileProblem problem;

  @override
  String toString() => 'LogFileException(${problem.name})';
}

class LogFile {
  const LogFile(this.log, this.badLines, {this.by = '', this.device = ''});

  /// Reads all of [bytes] before anything is done with it. [anyVersion] for
  /// the app's own copy. Throws [LogFileException].
  factory LogFile.parse(List<int> bytes, {bool anyVersion = false}) {
    String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      throw const LogFileException(LogFileProblem.notText);
    }
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    final records = <SongRecord>[];
    final bad = <int>[];
    Map<Object?, Object?>? header;
    for (final (i, raw) in const LineSplitter().convert(text).indexed) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      Object? j;
      try {
        j = jsonDecode(line);
      } on FormatException {
        j = null;
      }
      if (header == null) {
        if (j is! Map || j['autocut'] != 'music-log' || j['version'] is! int) {
          throw const LogFileException(LogFileProblem.noHeader);
        }
        if (!anyVersion && (j['version'] as int) > kMusicLogVersion) {
          throw const LogFileException(LogFileProblem.tooNew);
        }
        header = j;
        continue;
      }
      try {
        if (j is! Map) throw const FormatException('line');
        records.add(SongRecord.fromJson(j.cast()));
      } on FormatException {
        bad.add(i + 1);
      }
    }
    if (header == null) throw const LogFileException(LogFileProblem.noHeader);
    String head(String k) => header![k] is String ? header[k]! as String : '';
    return LogFile(
      MusicLog(records),
      bad,
      by: head('by'),
      device: head('device'),
    );
  }

  final MusicLog log;
  final List<int> badLines;
  final String by;
  final String device;
}

/// [bytes] merged into [mine]; nothing happens unless the file is readable.
(MusicLog, LogSummary) mergeLogFile(
  MusicLog mine,
  List<int> bytes, {
  required DateTime now,
}) {
  final file = LogFile.parse(bytes);
  final (log, sum) = mine.merge(file.log, now: now);
  sum
    ..badLines = file.badLines
    ..by = file.by
    ..device = file.device;
  return (log, sum);
}
