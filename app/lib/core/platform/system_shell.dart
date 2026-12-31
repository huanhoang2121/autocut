// OS services around export (F-023 3, 5, 8): folder picker, open/reveal a
// file, free disk space, keep the computer awake, default export folder.
// Behind [SystemShell] so tests can swap in a fake.

import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:math';

import 'package:ffi/ffi.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

abstract interface class SystemShell {
  /// Folder dialog; null when cancelled.
  Future<String?> pickFolder({String? initial, String? title});

  /// Opens [path] with the default app.
  Future<void> openFile(String path);

  /// Opens the folder of [path] with the file selected (desktop).
  Future<void> revealInFolder(String path);

  /// Free bytes on the volume of [dir]; null when unknown.
  int? freeBytes(String dir);

  /// Keeps the computer from sleeping while [on] (desktop). Every `true` is
  /// paired with one `false`: it may sleep when the last holder has let go.
  void keepAwake(bool on);

  /// Default export folder (user's Videos, else home).
  String defaultExportFolder();
}

class PlatformSystemShell implements SystemShell {
  const PlatformSystemShell();

  @override
  Future<String?> pickFolder({String? initial, String? title}) async {
    final uri = await FilePicker.pickDirectory(
      dialogTitle: title,
      initialDirectory: initial,
    );
    if (uri == null) return null;
    return uri.isScheme('file') ? uri.toFilePath() : uri.toString();
  }

  @override
  Future<void> openFile(String path) async {
    if (Platform.isWindows) {
      await Process.start('explorer.exe', [path]);
    } else if (Platform.isMacOS) {
      await Process.start('open', [path]);
    } else if (Platform.isLinux) {
      await Process.start('xdg-open', [path]);
    }
  }

  @override
  Future<void> revealInFolder(String path) async {
    if (Platform.isWindows) {
      await Process.start('explorer.exe', ['/select,', path]);
    } else if (Platform.isMacOS) {
      await Process.start('open', ['-R', path]);
    } else if (Platform.isLinux) {
      await Process.start('xdg-open', [p.dirname(path)]);
    }
  }

  @override
  int? freeBytes(String dir) {
    if (Platform.isMacOS) {
      try {
        // The last line: device, size, used, free (KB), ...
        final r = Process.runSync('df', ['-kP', dir]);
        final row = '${r.stdout}'.trim().split('\n').last.split(RegExp(r'\s+'));
        final free = r.exitCode == 0 ? int.tryParse(row[3]) : null;
        return free == null ? null : free * 1024;
      } on Object {
        return null;
      }
    }
    if (!Platform.isWindows) return null;
    try {
      return using((a) {
        final free = a<Uint64>();
        final ok = _getDiskFreeSpaceEx(
          dir.toNativeUtf16(allocator: a),
          free,
          nullptr,
          nullptr,
        );
        return ok != 0 ? free.value : null;
      });
    } on Object {
      return null;
    }
  }

  static int _awakeHolders = 0;
  static Future<Process?>? _caffeinate;

  @override
  void keepAwake(bool on) {
    _awakeHolders = on ? _awakeHolders + 1 : max(0, _awakeHolders - 1);
    if (Platform.isMacOS) {
      if (_awakeHolders > 0) {
        // Ends with this app even when nobody stops it.
        _caffeinate ??= Process.start('caffeinate', [
          '-i',
          '-w',
          '$pid',
        ]).then<Process?>((run) => run).catchError((Object _) => null);
      } else {
        unawaited(_caffeinate?.then((run) => run?.kill()));
        _caffeinate = null;
      }
      return;
    }
    if (!Platform.isWindows) return;
    // ES_CONTINUOUS | ES_SYSTEM_REQUIRED while exporting.
    const esContinuous = 0x80000000, esSystemRequired = 0x00000001;
    try {
      _setThreadExecutionState(
        _awakeHolders > 0 ? esContinuous | esSystemRequired : esContinuous,
      );
    } on Object {
      // Not fatal: the export still runs.
    }
  }

  @override
  String defaultExportFolder() {
    final home =
        Platform.environment['USERPROFILE'] ??
        Platform.environment['HOME'] ??
        Directory.systemTemp.path;
    for (final name in const ['Videos', 'Movies']) {
      final d = Directory(p.join(home, name));
      if (d.existsSync()) return d.path;
    }
    return home;
  }

  static final _kernel32 = Platform.isWindows
      ? DynamicLibrary.open('kernel32.dll')
      : null;

  static final _getDiskFreeSpaceEx = _kernel32!
      .lookupFunction<
        Int32 Function(
          Pointer<Utf16>,
          Pointer<Uint64>,
          Pointer<Uint64>,
          Pointer<Uint64>,
        ),
        int Function(
          Pointer<Utf16>,
          Pointer<Uint64>,
          Pointer<Uint64>,
          Pointer<Uint64>,
        )
      >('GetDiskFreeSpaceExW');

  static final _setThreadExecutionState = _kernel32!
      .lookupFunction<Uint32 Function(Uint32), int Function(int)>(
        'SetThreadExecutionState',
      );
}

final systemShellProvider = Provider<SystemShell>(
  (ref) => const PlatformSystemShell(),
);
