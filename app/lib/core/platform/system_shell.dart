// OS services around export (F-023 3, 5, 8): folder picker, open/reveal a
// file, free disk space, keep the computer awake, default export folder.
// Behind [SystemShell] so tests can swap in a fake.

import 'dart:ffi';
import 'dart:io';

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

  /// Keeps the computer from sleeping while [on] (desktop).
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

  @override
  void keepAwake(bool on) {
    if (!Platform.isWindows) return;
    // ES_CONTINUOUS | ES_SYSTEM_REQUIRED while exporting.
    const esContinuous = 0x80000000, esSystemRequired = 0x00000001;
    try {
      _setThreadExecutionState(
        on ? esContinuous | esSystemRequired : esContinuous,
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
