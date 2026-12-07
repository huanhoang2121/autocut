// Tiny JSON preference file in app data (`ui_prefs.json`). Synchronous IO:
// the file is a few hundred bytes.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/app_paths.dart';

class PrefsStore {
  PrefsStore(this.path) {
    try {
      final f = File(path);
      if (f.existsSync()) {
        _values.addAll((jsonDecode(f.readAsStringSync()) as Map).cast());
      }
    } on FormatException {
      // Corrupt prefs are not worth failing for; start fresh.
    } on FileSystemException {
      // Same.
    }
  }

  final String path;
  final Map<String, Object?> _values = {};

  T? get<T>(String key) {
    final v = _values[key];
    return v is T ? v : null;
  }

  void set(String key, Object? value) {
    if (value == null) {
      _values.remove(key);
    } else {
      _values[key] = value;
    }
    try {
      File(path)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(jsonEncode(_values), flush: true);
    } on FileSystemException {
      // Keep the in-memory value; next write retries.
    }
  }
}

final prefsStoreProvider = FutureProvider<PrefsStore>((ref) async {
  final paths = await ref.watch(appPathsProvider.future);
  return PrefsStore(paths.prefsFile);
});
