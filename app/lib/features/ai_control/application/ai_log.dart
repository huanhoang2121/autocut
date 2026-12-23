// What AI clients asked for (F-075 AC 13-14): kept for the session, shown in
// the app, and appended to a daily file for diagnosis. Never holds the
// access token or media content.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

class AiLogEntry {
  AiLogEntry({
    required this.time,
    required this.client,
    required this.tool,
    required this.summary,
    required this.result,
    this.undoLabel,
    this.revision,
    this.ms = 0,
    this.readOnly = false,
  });

  final DateTime time;
  final String client;

  /// Tool, or the command inside `command_execute`.
  final String tool;

  /// Parameters, at most 200 characters.
  final String summary;

  /// `ok` or the error code.
  String result;
  final String? undoLabel;
  final int? revision;
  int ms;
  final bool readOnly;

  /// Repeated reads share a line.
  int count = 1;
  DateTime? lastTime;

  String get line {
    String two(int v) => '$v'.padLeft(2, '0');
    final t = '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
    final span = lastTime?.difference(time).inSeconds;
    return [
      t,
      client,
      count > 1 ? '$tool × $count (${span}s)' : tool,
      if (summary.isNotEmpty) summary,
      result,
      ?undoLabel,
    ].join('  ');
  }
}

class AiLog extends ChangeNotifier {
  AiLog({this.folder});

  static const maxEntries = 2000;
  static const keepDays = 30;
  static final _file = RegExp(r'^ai-control-\d{8}\.jsonl$');

  /// `<app data>/logs`, or null to keep nothing on disk.
  final String? folder;
  final List<AiLogEntry> _entries = [];
  Future<void> _writes = Future.value();

  /// Oldest first.
  List<AiLogEntry> get entries => List.unmodifiable(_entries);

  static String summarize(Object? args) {
    final s = args is Map && args.isEmpty ? '' : jsonEncode(args);
    return s.length <= 200 ? s : '${s.substring(0, 199)}…';
  }

  void add(AiLogEntry e) {
    final last = _entries.lastOrNull;
    if (last != null &&
        e.readOnly &&
        last.readOnly &&
        last.tool == e.tool &&
        last.client == e.client &&
        last.result == e.result) {
      last
        ..count += 1
        ..lastTime = e.time;
    } else {
      _entries.add(e);
      if (_entries.length > maxEntries) _entries.removeAt(0);
    }
    notifyListeners();
    _append(e);
  }

  void _append(AiLogEntry e) {
    final dir = folder;
    if (dir == null) return;
    final d = e.time;
    final day =
        '${d.year}${'${d.month}'.padLeft(2, '0')}${'${d.day}'.padLeft(2, '0')}';
    final line = jsonEncode({
      'time': d.toIso8601String(),
      'client': e.client,
      'tool': e.tool,
      'params': e.summary,
      'result': e.result,
      'undoLabel': ?e.undoLabel,
      'revision': ?e.revision,
      'ms': e.ms,
    });
    _writes = _writes.then((_) async {
      try {
        await Directory(dir).create(recursive: true);
        await File(p.join(dir, 'ai-control-$day.jsonl'))
            .writeAsString('$line\n', mode: FileMode.append);
      } on FileSystemException {
        // The log on disk is a convenience.
      }
    });
  }

  /// Completes when everything was written.
  Future<void> flush() => _writes;

  /// Removes own log files older than [keepDays].
  Future<void> removeOld(DateTime now) async {
    final dir = Directory(folder ?? '');
    if (folder == null || !dir.existsSync()) return;
    try {
      await for (final f in dir.list()) {
        if (f is File &&
            _file.hasMatch(p.basename(f.path)) &&
            now.difference(f.statSync().modified).inDays > keepDays) {
          await f.delete();
        }
      }
    } on FileSystemException {
      // Next start tries again.
    }
  }

  String toText() => [for (final e in _entries) e.line].join('\n');
}
