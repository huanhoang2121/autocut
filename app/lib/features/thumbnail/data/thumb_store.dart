// Files of a thumbnail set: `<project>/thumbnails/` (m3-thumbnail.md §2), and
// the layouts people saved, in the app data.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart' show JsonMap;
import '../domain/thumb_model.dart';
import '../domain/thumb_templates.dart';

/// The set was written by a newer app: shown, never written over.
class ThumbsTooNew implements Exception {
  const ThumbsTooNew();
}

final _pictureName = RegExp(r'^img_[A-Za-z0-9_-]{1,70}\.png$');

bool isPictureName(Object? n) => n is String && _pictureName.hasMatch(n);

Future<void> writeWhole(File file, List<int> bytes) async {
  await file.parent.create(recursive: true);
  final tmp = File('${file.path}.tmp');
  await tmp.writeAsBytes(bytes, flush: true);
  await tmp.rename(file.path);
}

class ThumbStore {
  ThumbStore(String projectDir) : dir = p.join(projectDir, 'thumbnails');

  final String dir;
  Future<void> _last = Future.value();

  File get _doc => File(p.join(dir, 'thumbnails.json'));
  String pathOf(String picture) => p.join(dir, picture);

  /// Throws [ThumbsTooNew]. A damaged file is put aside and the set is empty.
  Future<ThumbDoc> load() async {
    if (!_doc.existsSync()) return ThumbDoc(const []);
    try {
      final j = (jsonDecode(await _doc.readAsString()) as Map)
          .cast<String, Object?>();
      if ((j['formatVersion'] as num? ?? 1) > thumbFormatVersion) {
        throw const ThumbsTooNew();
      }
      return _safe(ThumbDoc.fromJson(j));
    } on FormatException {
      await _putAside();
    } on TypeError {
      await _putAside();
    }
    return ThumbDoc(const []);
  }

  Future<void> _putAside() async {
    try {
      await _doc.rename('${_doc.path}.bad');
    } on FileSystemException {
      // Written over then; there is nothing left to read in it.
    }
  }

  /// A project may come from elsewhere: picture names must not lead out of
  /// the folder.
  static ThumbDoc _safe(ThumbDoc d) => d.copyWith(
    variants: [
      for (final v in d.variants)
        () {
          var out = v;
          if (v.background['file'] != null &&
              !isPictureName(v.background['file'])) {
            out = out.set({
              'background': {...v.background, 'file': null},
            });
          }
          if (v.layers.any((l) => l.file != null && !isPictureName(l.file))) {
            out = out.withLayers([
              for (final l in v.layers)
                isPictureName(l.file) ? l : l.set({'file': null}),
            ]);
          }
          return out;
        }(),
    ],
  );

  /// One write after the other, the newest last.
  Future<void> save(ThumbDoc doc) {
    final bytes = utf8.encode(jsonEncode(doc.toJson()));
    return _last = _last
        .then((_) {}, onError: (Object _) {})
        .then((_) => writeWhole(_doc, bytes));
  }

  Future<String> addPicture(Uint8List png) async {
    final name = '${newThumbId('img_')}.png';
    await writeWhole(File(pathOf(name)), png);
    return name;
  }

  /// Copies pictures of a saved layout in.
  Future<void> adopt(String fromDir, Iterable<String> names) async {
    for (final n in names) {
      final to = File(pathOf(n)), from = File(p.join(fromDir, n));
      if (!isPictureName(n) || to.existsSync() || !from.existsSync()) continue;
      await writeWhole(to, await from.readAsBytes());
    }
  }

  /// Deletes our pictures nobody uses. Only right after opening: later, undo
  /// may still want them.
  Future<void> sweep(Set<String> used) async {
    final d = Directory(dir);
    if (!d.existsSync()) return;
    await for (final f in d.list(followLinks: false)) {
      final name = p.basename(f.path);
      if (f is! File || !isPictureName(name) || used.contains(name)) continue;
      try {
        await f.delete();
      } on FileSystemException {
        // Next time.
      }
    }
  }
}

class TemplateStore {
  TemplateStore(String appDataDir)
    : root = p.join(appDataDir, 'thumbnail_templates');

  final String root;

  String dirOf(String id) => p.join(root, id);

  List<ThumbTemplate> list() {
    final out = <ThumbTemplate>[];
    final d = Directory(root);
    if (!d.existsSync()) return out;
    for (final e in d.listSync(followLinks: false)) {
      if (e is! Directory) continue;
      try {
        final j = (jsonDecode(
          File(p.join(e.path, 'template.json')).readAsStringSync(),
        ) as Map).cast<String, Object?>();
        final t = ThumbTemplate.fromJson({...j, 'id': p.basename(e.path)});
        final v = ThumbVariant(t.variant);
        if (v.files.every(isPictureName)) out.add(t);
      } on Object {
        // Damaged or not ours: left alone, not listed.
      }
    }
    return out
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  Future<ThumbTemplate> save({
    required String name,
    required String creator,
    required JsonMap variant,
    required String picturesDir,
  }) async {
    final t = ThumbTemplate(
      id: newThumbId('tpl_'),
      name: name,
      creator: creator,
      variant: variant,
    );
    final dir = dirOf(t.id);
    for (final f in ThumbVariant(variant).files) {
      final from = File(p.join(picturesDir, f));
      if (from.existsSync()) {
        await writeWhole(File(p.join(dir, f)), await from.readAsBytes());
      }
    }
    await _write(t);
    return t;
  }

  Future<void> _write(ThumbTemplate t) => writeWhole(
    File(p.join(dirOf(t.id), 'template.json')),
    utf8.encode(jsonEncode(t.toJson())),
  );

  Future<void> rename(ThumbTemplate t, String name) => _write(
    ThumbTemplate(id: t.id, name: name, creator: t.creator, variant: t.variant),
  );

  Future<void> delete(ThumbTemplate t) async {
    if (t.builtIn) return;
    final d = Directory(dirOf(t.id));
    if (d.existsSync()) await d.delete(recursive: true);
  }
}
