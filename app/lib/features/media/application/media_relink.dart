// "Liên kết lại…" (F-001 6, F-073 7b): another file for a media item whose
// own file is gone or only partly here. Cuts stay where they are.

import 'dart:io';
import 'dart:math' as math;

import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/media_ranges.dart';
import '../../editor/application/editor_controller.dart';
import '../domain/media_item.dart';

/// How a chosen file compares with the one the project was made with.
enum RelinkMatch {
  /// The very file.
  same,

  /// More than 0.1 s longer or shorter: cuts may be off (F-001 m6).
  otherLength,

  /// As long, but another file.
  otherFile,

  /// Sound for a video, a picture for a song...
  otherKind,
}

MediaKind kindOfProbe(ProbeResult r) => r.hasVideo
    ? MediaKind.video
    : r.isImage
    ? MediaKind.image
    : MediaKind.audio;

RelinkMatch relinkMatch(MediaItem item, ProbeResult file) {
  if (kindOfProbe(file) != item.kind) return RelinkMatch.otherKind;
  if (file.fingerprint == item.fingerprint) return RelinkMatch.same;
  final off = (file.durationFl - item.durationFl).abs();
  return item.kind != MediaKind.image && off > Flicks.perSecond ~/ 10
      ? RelinkMatch.otherLength
      : RelinkMatch.otherFile;
}

/// A file to use for a media item. [force] = its length differs and the user
/// said yes.
typedef RelinkFile = ({
  String mediaId,
  String locator,
  ProbeResult probe,
  bool force,
});

class MediaRelinker {
  const MediaRelinker(this.editor);

  final EditorController editor;

  Future<ProbeResult> probe(String locator) =>
      editor.engine.probe(locator).result;

  /// Files for other [media]: the ones named like them in the folder of
  /// [picked] (not below it) and [extras] picked with it. Only the very same
  /// file is taken.
  Future<List<RelinkFile>> others(
    List<MediaItem> media,
    String picked, {
    List<String> extras = const [],
  }) async {
    final paths = <String>{...extras};
    if (!picked.contains('://')) {
      final folder = p.dirname(picked);
      for (final m in media) {
        final path = p.join(folder, mediaFileName(m.name));
        if (!p.equals(path, picked) && await File(path).exists()) {
          paths.add(path);
        }
      }
    }
    final found = <String, RelinkFile>{};
    final list = paths.toList();
    for (var i = 0; i < list.length; i += 4) {
      await Future.wait([
        for (final path in list.sublist(i, math.min(i + 4, list.length)))
          () async {
            final ProbeResult r;
            try {
              r = await probe(path);
            } on EngineException {
              return; // not readable: not the file
            }
            for (final m in media) {
              if (relinkMatch(m, r) != RelinkMatch.same) continue;
              found[m.id] ??= (
                mediaId: m.id,
                locator: path,
                probe: r,
                force: false,
              );
            }
          }(),
      ]);
    }
    return found.values.toList();
  }

  /// Uses [files] in one undo step; returns how many clips were cut because
  /// their file is shorter now.
  Future<int> apply(List<RelinkFile> files) async {
    await editor.settleText();
    final engine = editor.engine;
    final h = editor.handle;
    await engine.beginTransaction(h, 'Relink media');
    try {
      var cut = 0;
      for (final f in files) {
        final r = await engine.execute(h, {
          'cmd': 'media.relink',
          'mediaId': f.mediaId,
          'locator': f.locator,
          'probe': f.probe.json,
          if (f.force) 'force': true,
        });
        cut += (r['truncatedClips'] as List?)?.length ?? 0;
      }
      await engine.commitTransaction(h);
      return cut;
    } on EngineException {
      try {
        await engine.rollbackTransaction(h);
      } on EngineException {
        // No open transaction.
      }
      rethrow;
    } finally {
      await editor.refresh();
    }
  }
}
