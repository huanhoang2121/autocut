// What the list of banned songs needs from the system: the file dialogs,
// names of the person and the machine, and the projects that use a song.
// Behind a provider so that tests never see the real ones.

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/platform/app_paths.dart';
import '../../../core/settings/prefs_store.dart';
import '../domain/music_log.dart';

/// A saved project.
typedef ProjectRef = ({String folder, String name});

class MusicLogIo {
  const MusicLogIo();

  /// More than any list can be; a wrong file is not read into memory.
  static const maxBytes = 200 * 1000 * 1000;

  /// The file picked by the user, null when cancelled.
  Future<({String name, Uint8List bytes})?> open() async {
    final f = (await FilePicker.pickFiles()).firstOrNull;
    if (f == null) return null;
    if ((await f.length() ?? 0) > maxBytes) {
      throw const LogFileException(LogFileProblem.noHeader);
    }
    return (name: f.name, bytes: await f.readAsBytes());
  }

  /// Save dialog; on phones the system's place for files. Where it went,
  /// null when cancelled.
  Future<String?> save(String name, Uint8List bytes) async {
    final uri = await FilePicker.saveFile(
      fileName: name,
      bytes: bytes,
      mimeType: 'text/plain',
    );
    if (uri == null) return null;
    return uri.isScheme('file') ? uri.toFilePath() : name;
  }

  /// Runs [f] off the UI isolate.
  Future<T> heavy<T>(T Function() f) => Isolate.run(f);

  /// Account name of the system, '' when it does not tell.
  String accountName() =>
      Platform.environment[Platform.isWindows ? 'USERNAME' : 'USER'] ?? '';

  String deviceName() {
    var name = '';
    try {
      name = Platform.localHostname;
    } on Object {
      // Not told: named after the system below.
    }
    if (name.endsWith('.local')) name = name.substring(0, name.length - 6);
    if (name.isNotEmpty && name.toLowerCase() != 'localhost') return name;
    return switch (Platform.operatingSystem) {
      'ios' => 'iPhone',
      'android' => 'Android',
      'macos' => 'Mac',
      final s => s,
    };
  }

  /// Saved projects whose files include one of [fingerprints].
  Future<List<ProjectRef>> projectsUsing(
    String projectsDir,
    Iterable<String> fingerprints,
  ) async {
    final quoted = [for (final f in fingerprints) jsonEncode(f)];
    final root = Directory(projectsDir);
    if (quoted.isEmpty || !await root.exists()) return const [];
    final out = <ProjectRef>[];
    await for (final d in root.list()) {
      final f = File(p.join(d.path, 'project.acproj'));
      try {
        if (d is! Directory || !await f.exists()) continue;
        final text = await f.readAsString();
        if (!quoted.any(text.contains)) continue;
        final folder = p.basename(d.path);
        final j = jsonDecode(text);
        final name = j is Map ? j['name'] : null;
        out.add((folder: folder, name: name is String ? name : folder));
      } on Exception {
        continue; // unreadable: the project list tells about it
      }
    }
    return out;
  }
}

final musicLogIoProvider = Provider((_) => const MusicLogIo());

/// Who changes the list on this machine, and when a file was last read.
class MusicIdentity {
  const MusicIdentity({
    this.name = '',
    this.suggested = '',
    this.device = '',
    this.importedAt,
    this.importedFrom = '',
  });

  /// '' until the user confirmed it once.
  final String name;

  /// Account name of the system, not used before it is confirmed.
  final String suggested;
  final String device;
  final DateTime? importedAt;
  final String importedFrom;

  bool get confirmed => name.isNotEmpty;
}

class MusicIdentityController extends AsyncNotifier<MusicIdentity> {
  static const _name = 'musicUserName', _device = 'musicDeviceName';
  static const _at = 'musicListImportedAt', _from = 'musicListImportedFrom';

  static bool validName(String s) =>
      s.trim().isNotEmpty && s.trim().characterCount <= kUserNameMax;

  @override
  Future<MusicIdentity> build() async {
    final prefs = await ref.watch(prefsStoreProvider.future);
    final io = ref.watch(musicLogIoProvider);
    return MusicIdentity(
      name: prefs.get<String>(_name) ?? '',
      suggested: io.accountName().trim().cut(kUserNameMax),
      device: prefs.get<String>(_device) ?? io.deviceName().cut(kUserNameMax),
      importedAt: DateTime.tryParse(prefs.get<String>(_at) ?? ''),
      importedFrom: prefs.get<String>(_from) ?? '',
    );
  }

  Future<void> _put(Map<String, String> values) async {
    final prefs = await ref.read(prefsStoreProvider.future);
    values.forEach(prefs.set);
    if (!ref.mounted) return;
    ref.invalidateSelf();
    await future;
  }

  /// Blank texts are left as they were.
  Future<void> rename({required String name, required String device}) => _put({
    if (validName(name)) _name: name.trim(),
    if (validName(device)) _device: device.trim(),
  });

  Future<void> imported(DateTime at, String from) =>
      _put({_at: logTimeText(at), _from: from});
}

final musicIdentityProvider =
    AsyncNotifierProvider<MusicIdentityController, MusicIdentity>(
      MusicIdentityController.new,
    );

extension TextLimit on String {
  int get characterCount => runes.length;

  /// At most [max] characters.
  String cut(int max) =>
      characterCount <= max ? this : String.fromCharCodes(runes.take(max));
}

/// Projects using the song of a record; read again each time it is shown.
final projectsUsingProvider = FutureProvider.autoDispose
    .family<List<ProjectRef>, String>((ref, prints) async {
      final paths = await ref.watch(appPathsProvider.future);
      return ref
          .watch(musicLogIoProvider)
          .projectsUsing(paths.projectsDir, prints.split('\n'));
    });
