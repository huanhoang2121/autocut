// Queue and history on disk: `<AppData>/downloads/downloads.json`, written
// to a temporary file and renamed, with the version before it kept. And the
// log for whoever looks after the downloader (F-062 7).

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../domain/download_item.dart';

class DownloadStore {
  DownloadStore(this.appData);

  final String appData;

  String get dir => p.join(appData, 'downloads');
  String get file => p.join(dir, 'downloads.json');
  String get logFile => p.join(appData, 'logs', 'downloader.jsonl');

  static const maxLog = 500;

  /// In the order of the queue.
  List<DownloadItem> load() {
    for (final path in [file, '$file.prev']) {
      try {
        final f = File(path);
        if (!f.existsSync()) continue;
        final j = jsonDecode(f.readAsStringSync()) as Map;
        return [for (final i in j['items'] as List) ?DownloadItem.fromJson(i)];
      } on Object {
        // The one before it, then.
      }
    }
    return [];
  }

  /// False when it could not be written; the file before is still there.
  bool save(List<DownloadItem> items) {
    final tmp = File('$file.tmp');
    try {
      Directory(dir).createSync(recursive: true);
      tmp.writeAsStringSync(
        jsonEncode({
          'schema': 1,
          'items': [for (final i in items) i.toJson()],
        }),
        flush: true,
      );
      final main = File(file);
      if (main.existsSync()) main.renameSync('$file.prev');
      tmp.renameSync(file);
      return true;
    } on FileSystemException {
      return false;
    }
  }

  /// One line; the oldest go beyond [maxLog].
  void log(Map<String, Object?> record) {
    try {
      final f = File(logFile)..parent.createSync(recursive: true);
      final lines = f.existsSync() ? f.readAsLinesSync() : <String>[];
      lines.add(jsonEncode(record));
      final keep = lines.length > maxLog
          ? lines.sublist(lines.length - maxLog)
          : lines;
      f.writeAsStringSync('${keep.join('\n')}\n', flush: true);
    } on FileSystemException {
      // A log that cannot be written must not stop anything.
    }
  }
}
