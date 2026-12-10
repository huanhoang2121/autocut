import 'dart:io';

import 'package:autocut/core/design_system/ac_theme.dart';
import 'package:autocut/core/platform/app_paths.dart';
import 'package:autocut/core/platform/media_picker.dart';
import 'package:autocut/l10n/gen/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Wraps [child] in theme + localizations (+ ProviderScope) for widget tests.
Widget wrapForTest(
  Widget child, {
  Brightness brightness = Brightness.dark,
  Locale locale = const Locale('vi'),
}) {
  return ProviderScope(
    child: MaterialApp(
      theme: buildAcTheme(
        brightness: brightness,
        platform: defaultTargetPlatform,
      ),
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: Scaffold(body: child),
    ),
  );
}

/// Provider overrides pointing app data at a fresh temp folder, so tests use
/// the (disk-persisting) fake engine without path_provider.
List<Override> tempAppOverrides(Directory root) => [
  appPathsProvider.overrideWith((ref) async {
    final paths = AppPaths(
      appDataDir: '${root.path}/Autocut',
      cacheDir: '${root.path}/Autocut/Cache',
    );
    Directory(paths.projectsDir).createSync(recursive: true);
    return paths;
  }),
];

Directory makeTempRoot() {
  final d = Directory.systemTemp.createTempSync('autocut_test_');
  addTearDown(() {
    try {
      d.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold a handle briefly; leave it to the OS.
    }
  });
  return d;
}

/// Media picker returning preset locators (no platform dialog).
class FakeMediaPicker implements MediaPicker {
  FakeMediaPicker([this.next = const []]);

  /// Returned by the next [pick].
  List<String> next;
  int calls = 0;

  @override
  List<MediaSource> get sources => const [MediaSource.files];

  @override
  Future<List<String>> pick(MediaSource source) async {
    calls++;
    return next;
  }
}

/// Engine DLL for host tests: AUTOCUT_ENGINE_LIB, else the engine's own
/// builds (FFmpeg builds first). Null when nothing is built.
String? findEngineDll({bool ffmpegOnly = false}) {
  final env = Platform.environment['AUTOCUT_ENGINE_LIB'];
  if (env != null && File(env).existsSync()) {
    final f = File(env).absolute.path;
    return !ffmpegOnly || engineDllHasFfmpeg(f) ? f : null;
  }
  if (!Platform.isWindows) return null;
  for (final preset in [
    'windows-msvc-debug-ffmpeg',
    'windows-msvc-release-ffmpeg',
    if (!ffmpegOnly) ...['windows-msvc-debug', 'windows-msvc-release'],
  ]) {
    final f = File('../engine/build/$preset/bin/autocut_engine.dll');
    if (f.existsSync()) return f.absolute.path;
  }
  return null;
}

/// True when FFmpeg DLLs sit next to [dll] (engine built with FFmpeg).
bool engineDllHasFfmpeg(String dll) => File(dll).parent
    .listSync()
    .any((f) => RegExp(r'avformat-\d+\.dll$').hasMatch(f.path.toLowerCase()));
