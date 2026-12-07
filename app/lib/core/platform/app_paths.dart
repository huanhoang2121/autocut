// App data / cache folders (overview §5.1, §7).

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class AppPaths {
  const AppPaths({required this.appDataDir, required this.cacheDir});

  /// `<AppData>/Autocut`.
  final String appDataDir;

  /// `<CacheRoot>/Autocut`.
  final String cacheDir;

  String get projectsDir => p.join(appDataDir, 'projects');
  String get prefsFile => p.join(appDataDir, 'ui_prefs.json');
  String projectDir(String projectFolder) => p.join(projectsDir, projectFolder);

  /// Resolves the platform folders. Windows follows overview §5.1 exactly
  /// (`%LOCALAPPDATA%\Autocut`); other platforms use path_provider's
  /// application support / cache folders (already app-private there; on
  /// macOS this is `~/Library/Application Support/<bundle id>`).
  static Future<AppPaths> resolve() async {
    String appData;
    String cache;
    final localAppData = Platform.environment['LOCALAPPDATA'];
    if (Platform.isWindows && localAppData != null) {
      appData = p.join(localAppData, 'Autocut');
      cache = p.join(appData, 'Cache');
    } else {
      appData = p.join(
        (await getApplicationSupportDirectory()).path,
        'Autocut',
      );
      cache = p.join((await getApplicationCacheDirectory()).path, 'Autocut');
    }
    final paths = AppPaths(appDataDir: appData, cacheDir: cache);
    Directory(paths.projectsDir).createSync(recursive: true);
    Directory(cache).createSync(recursive: true);
    return paths;
  }
}

/// Overridden in tests with a temp folder.
final appPathsProvider = FutureProvider<AppPaths>((ref) => AppPaths.resolve());
