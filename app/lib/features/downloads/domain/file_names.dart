// Names of downloaded files (F-062 6). Pure code.

import 'video_info.dart';

enum NameStyle { date, title }

String _two(int v) => v.toString().padLeft(2, '0');

/// The day the live began (or the video came out) in Vietnam: `MMDDYYYY`,
/// and the time `HHMMSS`.
(String, String)? vietnamDay(VideoInfo v) {
  final t = (v.wasLive ? v.start : null) ?? v.published ?? v.start;
  if (t == null) return null;
  final vn = t.toUtc().add(const Duration(hours: 7));
  return (
    '${_two(vn.month)}${_two(vn.day)}${vn.year}',
    '${_two(vn.hour)}${_two(vn.minute)}${_two(vn.second)}',
  );
}

/// Folder below the download folder ('' = itself) and the names to try in
/// order, without extension. After them ` (2)`, ` (3)`… follow.
(String, List<String>) namesFor(VideoInfo v, NameStyle style) {
  final day = vietnamDay(v);
  if (style == NameStyle.date && day != null) {
    final (d, t) = day;
    return (d, [d, '${d}_$t']);
  }
  final title = safeName(v.title);
  return ('', [title.isEmpty ? v.id : '$title [${v.id}]']);
}

/// [s] without what file names cannot have; Vietnamese stays. Not longer than
/// 100 characters, so that the whole path has room.
String safeName(String s) {
  var out = s
      .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f\x7f]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (out.runes.length > 100) {
    out = String.fromCharCodes(out.runes.take(100)).trim();
  }
  out = out.replaceAll(RegExp(r'^[. ]+|[. ]+$'), '');
  return RegExp(
        r'^(con|prn|aux|nul|com\d|lpt\d)(\..*)?$',
        caseSensitive: false,
      ).hasMatch(out)
      ? '_$out'
      : out;
}

/// The first path of [dir] that is not [taken].
String freePath(
  String dir,
  List<String> names,
  String extension,
  bool Function(String path) taken,
  String Function(String dir, String name) join,
) {
  for (final n in names) {
    final path = join(dir, '$n$extension');
    if (!taken(path)) return path;
  }
  for (var i = 2; ; i++) {
    final path = join(dir, '${names.last} ($i)$extension');
    if (!taken(path)) return path;
  }
}
