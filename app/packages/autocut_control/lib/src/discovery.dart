// How a client finds the running app: every app process with the channel on
// writes `<app data>/ai-control/instances/<pid>.json`, readable only by the
// user, with its endpoint and the access token.

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'pipe_windows.dart';
import 'protocol.dart';

class InstanceInfo {
  const InstanceInfo({
    required this.pid,
    required this.endpoint,
    required this.token,
    this.appVersion = '',
    this.projects = const [],
    this.focusedAt = 0,
  });

  factory InstanceInfo.fromJson(Map<Object?, Object?> j) => InstanceInfo(
    pid: j['pid']! as int,
    endpoint: j['endpoint']! as String,
    token: j['token']! as String,
    appVersion: j['appVersion'] as String? ?? '',
    projects: [
      for (final e in j['projects'] as List? ?? const [])
        (id: (e as Map)['id'] as String, name: e['name'] as String),
    ],
    focusedAt: j['focusedAt'] as int? ?? 0,
  );

  final int pid;
  final String endpoint;
  final String token;
  final String appVersion;

  /// Open projects.
  final List<({String id, String name})> projects;

  /// When the window last got the focus (ms since epoch).
  final int focusedAt;

  Json toJson() => {
    'pid': pid,
    'endpoint': endpoint,
    'token': token,
    'appVersion': appVersion,
    'protocol': controlProtocolVersion,
    'projects': [
      for (final e in projects) {'id': e.id, 'name': e.name},
    ],
    'focusedAt': focusedAt,
  };

  bool hasProject(String idOrName) => projects.any(
    (e) => e.id == idOrName || e.name.toLowerCase() == idOrName.toLowerCase(),
  );
}

class ControlDirs {
  ControlDirs(String appDataDir) : root = p.join(appDataDir, 'ai-control');

  /// Same folder as the app's `AppPaths`. AUTOCUT_DATA_DIR overrides it
  /// (tests, a portable copy).
  factory ControlDirs.forCurrentUser([Map<String, String>? environment]) {
    final env = environment ?? Platform.environment;
    final override = env['AUTOCUT_DATA_DIR'];
    if (override != null && override.isNotEmpty) return ControlDirs(override);
    if (Platform.isWindows) {
      return ControlDirs(p.join(env['LOCALAPPDATA'] ?? '', 'Autocut'));
    }
    return ControlDirs(
      p.join(
        env['HOME'] ?? '',
        'Library/Application Support',
        macBundleId,
        'Autocut',
      ),
    );
  }

  static const macBundleId = 'com.autocut.internal.autocut';

  final String root;

  String get instances => p.join(root, 'instances');
  String get tokenFile => p.join(root, 'token');
  String get snapshots => p.join(root, 'snapshots');
  String instanceFile(int pid) => p.join(instances, '$pid.json');

  /// A fresh name for the process [pid].
  String endpointFor(int pid, String random) => Platform.isWindows
      ? '\\\\.\\pipe\\autocut-ctl-$pid-$random'
      : p.join(_sockets, 'ctl-$pid.sock');

  /// Not below [root]: macOS allows 103 bytes for the path of a socket.
  static String get _sockets =>
      p.join(Directory.systemTemp.path, 'autocut-ctl');

  /// Creates the folder and leaves access to the current user only.
  Future<void> createPrivate() async {
    if (!Platform.isWindows) {
      // Fails when the folder is somebody else's.
      Directory(_sockets).createSync(recursive: true);
      final r = await Process.run('chmod', ['700', _sockets]);
      if (r.exitCode != 0) {
        throw FileSystemException(
          'cannot restrict access: ${r.stderr}',
          _sockets,
        );
      }
    }
    if (Directory(root).existsSync()) {
      Directory(instances).createSync();
      return;
    }
    Directory(instances).createSync(recursive: true);
    if (Platform.isWindows) {
      final r = await Process.run('icacls', [
        root,
        '/inheritance:r',
        '/grant:r',
        '*${currentUserSid()}:(OI)(CI)F',
      ]);
      if (r.exitCode != 0) {
        Directory(root).deleteSync(recursive: true);
        throw FileSystemException('cannot restrict access: ${r.stderr}', root);
      }
    } else {
      await Process.run('chmod', ['700', root, instances]);
    }
  }

  List<InstanceInfo> readInstances() {
    final dir = Directory(instances);
    if (!dir.existsSync()) return const [];
    final out = <InstanceInfo>[];
    for (final f in dir.listSync().whereType<File>()) {
      if (!f.path.endsWith('.json')) continue;
      try {
        out.add(InstanceInfo.fromJson(jsonDecode(f.readAsStringSync()) as Map));
      } on Object {
        // Being written, or left by a crash.
      }
    }
    return out;
  }
}

/// Best instance first: the one with [project] open, else one with any
/// project open, then the window used last.
List<InstanceInfo> rankInstances(
  List<InstanceInfo> all, {
  String? project,
  int? pid,
}) {
  final list = [
    for (final i in all)
      if ((pid == null || i.pid == pid) &&
          (project == null || i.hasProject(project)))
        i,
  ];
  return list..sort((a, b) {
    final open = (b.projects.isEmpty ? 0 : 1) - (a.projects.isEmpty ? 0 : 1);
    return open != 0 ? open : b.focusedAt.compareTo(a.focusedAt);
  });
}
