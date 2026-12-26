// The day a live took place (F-063 1, Vietnam time): from the file name, else
// from the date of the file. Pure code.

/// Where the date came from, told next to the date field.
enum LiveDateSource { name, file, user }

/// A day and the time the live began, in Vietnam time.
class LiveDate {
  const LiveDate(
    this.year,
    this.month,
    this.day, {
    this.time,
    this.source = LiveDateSource.user,
  });

  final int year;
  final int month;
  final int day;

  /// `HHMMSS`; null = not known.
  final String? time;
  final LiveDateSource source;

  static String _two(int v) => v.toString().padLeft(2, '0');

  /// `MMDDYYYY`, as in project and file names.
  String get code => '${_two(month)}${_two(day)}$year';

  /// `YYYY-MM-DD`, as the engine takes it.
  String get iso => '$year-${_two(month)}-${_two(day)}';

  /// As it is typed: `MM/DD/YYYY`.
  String get typed => '${_two(month)}/${_two(day)}/$year';

  bool sameDay(LiveDate o) =>
      o.year == year && o.month == month && o.day == day;

  static bool valid(int y, int m, int d) {
    if (y < 2000 || y > 2099 || m < 1 || m > 12 || d < 1) return false;
    return DateTime.utc(y, m, d).month == m;
  }

  /// What the user typed: `MM/DD/YYYY` or `MMDDYYYY`; null when it is no day.
  static LiveDate? parseTyped(String text, {String? time}) {
    final m =
        RegExp(r'^\s*(\d{1,2})[/\-. ](\d{1,2})[/\-. ](\d{4})\s*$')
            .firstMatch(text) ??
        RegExp(r'^\s*(\d{2})(\d{2})(\d{4})\s*$').firstMatch(text);
    if (m == null) return null;
    final (mm, dd, yy) = (int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
    return valid(yy, mm, dd) ? LiveDate(yy, mm, dd, time: time) : null;
  }

  static LiveDate _of(DateTime t, LiveDateSource source) {
    final vn = t.toUtc().add(const Duration(hours: 7));
    return LiveDate(
      vn.year,
      vn.month,
      vn.day,
      time: '${_two(vn.hour)}${_two(vn.minute)}${_two(vn.second)}',
      source: source,
    );
  }

  /// [name] is the file name; [modified] the date of the file.
  static LiveDate guess(String name, DateTime modified) =>
      fromName(name) ?? _of(modified, LiveDateSource.file);

  static LiveDate? fromName(String name) {
    // Screen recordings of iOS: seconds since 1970.
    final rp = RegExp(r'RPReplay_Final(\d{10})').firstMatch(name);
    if (rp != null) {
      return _of(
        DateTime.fromMillisecondsSinceEpoch(
          int.parse(rp[1]!) * 1000,
          isUtc: true,
        ),
        LiveDateSource.name,
      );
    }
    LiveDate? made(int y, int m, int d, int end) => valid(y, m, d)
        ? LiveDate(
            y,
            m,
            d,
            time: _timeAfter(name.substring(end)),
            source: LiveDateSource.name,
          )
        : null;

    for (final m in RegExp(r'(?<!\d)(\d{8})(?!\d)').allMatches(name)) {
      final s = m[1]!;
      int n(int a, int b) => int.parse(s.substring(a, b));
      final found =
          made(n(0, 4), n(4, 6), n(6, 8), m.end) ??
          // The way the team names its projects comes before day-first.
          made(n(4, 8), n(0, 2), n(2, 4), m.end) ??
          made(n(4, 8), n(2, 4), n(0, 2), m.end);
      if (found != null) return found;
    }
    const sep = r'[-_./ ]';
    for (final m in RegExp(
      '(?<!\\d)(\\d{4})$sep(\\d{1,2})$sep(\\d{1,2})(?!\\d)',
    ).allMatches(name)) {
      final found = made(
        int.parse(m[1]!),
        int.parse(m[2]!),
        int.parse(m[3]!),
        m.end,
      );
      if (found != null) return found;
    }
    for (final m in RegExp(
      '(?<!\\d)(\\d{1,2})$sep(\\d{1,2})$sep(\\d{4})(?!\\d)',
    ).allMatches(name)) {
      final (a, b, y) = (int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
      // Day first, the way it is written in Vietnamese.
      final found = made(y, b, a, m.end) ?? made(y, a, b, m.end);
      if (found != null) return found;
    }
    return null;
  }

  /// `HHMMSS` right after the date: `_203015`, ` 20-30-15`, `T20.30`.
  static String? _timeAfter(String rest) {
    final m =
        RegExp(r'^[-_ T]{1,3}(\d{2})(\d{2})(\d{2})(?!\d)').firstMatch(rest) ??
        RegExp(
          r'^[-_ T]{1,3}(?:at )?(\d{2})[-.:h](\d{2})(?:[-.:m](\d{2}))?(?!\d)',
        ).firstMatch(rest);
    if (m == null) return null;
    final (h, mi, s) = (
      int.parse(m[1]!),
      int.parse(m[2]!),
      int.parse(m[3] ?? '0'),
    );
    if (h > 23 || mi > 59 || s > 59) return null;
    return '${_two(h)}${_two(mi)}${_two(s)}';
  }

  Map<String, Object?> toJson() => {
    'date': iso,
    'time': ?time,
    'source': source.name,
  };

  static LiveDate? fromJson(Object? v) {
    if (v is! Map) return null;
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch('${v['date']}');
    if (m == null) return null;
    return LiveDate(
      int.parse(m[1]!),
      int.parse(m[2]!),
      int.parse(m[3]!),
      time: v['time'] as String?,
      source: LiveDateSource.values.firstWhere(
        (s) => s.name == v['source'],
        orElse: () => LiveDateSource.user,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LiveDate &&
      sameDay(other) &&
      other.time == time &&
      other.source == source;

  @override
  int get hashCode => Object.hash(year, month, day, time, source);
}

/// `MMDDYYYY` of every live, with `_HHMMSS` on those that share a day. Lives
/// whose time is the same or not known are numbered.
List<String> liveLabels(List<LiveDate> dates) {
  final out = <String>[];
  final taken = <String>{};
  for (final d in dates) {
    final shared = dates.where((o) => o.sameDay(d)).length > 1;
    final base = shared && d.time != null ? '${d.code}_${d.time}' : d.code;
    var name = base;
    for (var i = 2; !taken.add(name); i++) {
      name = '${base}_$i';
    }
    out.add(name);
  }
  return out;
}

/// [base], or `base (2)`… when it is [taken].
String freeName(String base, Set<String> taken) {
  var name = base;
  for (var i = 2; taken.contains(name); i++) {
    name = '$base ($i)';
  }
  return name;
}
