// Lives on disk: `<AppData>/talkshow/<id>/session.json`, written to a
// temporary file and renamed, with the version before it kept. A folder that
// cannot be read is shown as damaged and left alone; the others are not
// affected. The hidden review project of a live sits next to its file.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import '../domain/session.dart';

class SessionStore {
  SessionStore(this.root);

  final String root;
  final _random = Random();

  static const _file = 'session.json';

  String dirOf(String id) => p.join(root, id);

  /// Of the hidden project the preview plays; not under `projects/`, so the
  /// project list never sees it.
  String reviewDir(String id) => p.join(root, id, 'review');

  String newId() {
    final t = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return 't_$t${_random.nextInt(1 << 30).toRadixString(36)}';
  }

  /// Oldest first; and the ids that cannot be read.
  (List<TalkshowSession>, List<String>) load() {
    final dir = Directory(root);
    if (!dir.existsSync()) return (const [], const []);
    final good = <TalkshowSession>[];
    final bad = <String>[];
    for (final e in dir.listSync(followLinks: false)) {
      if (e is! Directory) continue;
      final id = p.basename(e.path);
      final main = File(p.join(e.path, _file));
      final prev = File('${main.path}.prev');
      if (!main.existsSync() && !prev.existsSync()) continue;
      final s = _read(main, id) ?? _read(prev, id);
      s == null ? bad.add(id) : good.add(s);
    }
    good.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return (good, bad);
  }

  static TalkshowSession? _read(File f, String id) {
    try {
      if (!f.existsSync()) return null;
      final s = TalkshowSession.fromJson(
        (jsonDecode(f.readAsStringSync()) as Map).cast<String, Object?>(),
      );
      return s.id == id ? s : null;
    } on Object {
      // Whatever is wrong with it: this file is not usable.
      return null;
    }
  }

  /// Throws [EngineException] (IO) when it cannot be written; the version on
  /// disk is then still the one before.
  void save(TalkshowSession s) {
    final path = p.join(dirOf(s.id), _file);
    final tmp = File('$path.tmp');
    try {
      Directory(dirOf(s.id)).createSync(recursive: true);
      tmp.writeAsStringSync(jsonEncode(s.toJson()), flush: true);
      final main = File(path);
      // A damaged file must not take the place of the good one before it.
      if (_read(main, s.id) != null) main.renameSync('$path.prev');
      tmp.renameSync(path);
    } on FileSystemException catch (e) {
      throw EngineException(AcError.io, 'session_not_saved', e.message);
    }
  }

  /// Removes the folder of one live with its hidden project. Projects that
  /// were made from it are elsewhere.
  void delete(String id) {
    final dir = Directory(dirOf(id));
    if (p.isWithin(root, dir.path) && dir.existsSync()) {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException catch (e) {
        throw EngineException(AcError.io, 'session_not_deleted', e.message);
      }
    }
  }
}
