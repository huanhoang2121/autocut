// Background music edits (F-018): songs of the library join the media pool
// and the timeline in one undo step; banned songs never do.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/inspector_ui.dart';
import '../domain/song.dart';
import 'music_library.dart';

/// Songs dragged from the panel onto the timeline.
class MusicDragData {
  const MusicDragData(this.songs);

  final List<Song> songs;
}

class MusicEditResult {
  const MusicEditResult({
    this.clipIds = const [],
    this.skipped = 0,
    this.banned = const [],
    this.failed = const [],
  });

  final List<String> clipIds;

  /// Songs left out because the video had ended.
  final int skipped;
  final List<String> banned;
  final List<(String, AcError)> failed;
}

class MusicEdit {
  /// Takes everything it needs at once: the widget may be gone (a sheet that
  /// closes) before the edit is done.
  MusicEdit(WidgetRef ref, String projectId)
    : _editor = ref.read(editorControllerProvider(projectId).notifier),
      _ui = ref.read(inspectorUiProvider(projectId).notifier),
      _library = ref.read(musicLibraryProvider.notifier);

  final EditorController _editor;
  final InspectorUiController _ui;
  final MusicLibraryController _library;

  Future<(List<(Song, ProbeResult)>, MusicEditResult)> _check(
    List<Song> songs,
  ) async {
    final lib = await _library.loaded();
    final ok = <(Song, ProbeResult)>[];
    final banned = <String>[];
    final failed = <(String, AcError)>[];
    for (final s in songs) {
      if (lib.isBanned(s.fingerprint)) {
        banned.add(s.title);
        continue;
      }
      try {
        // Read again: the file may be gone or changed.
        final probe = await _editor.engine.probe(_library.pathOf(s)).result;
        lib.isBanned(probe.fingerprint)
            ? banned.add(s.title)
            : ok.add((s, probe));
      } on EngineException catch (e) {
        failed.add((s.title, e.error));
      }
    }
    return (ok, MusicEditResult(banned: banned, failed: failed));
  }

  JsonMap _mediaAdd(Song s, ProbeResult probe) => {
    'cmd': 'media.add',
    'locator': _library.pathOf(s),
    'probe': probe.json,
  };

  /// Adds [songs] one after another from [atFl]; selects them and shows
  /// their volume. The error of a failed edit is reported by the editor.
  Future<MusicEditResult> add(List<Song> songs, int atFl) async {
    final (ok, checked) = await _check(songs);
    if (ok.isEmpty) return checked;
    final r = await _editor.transaction('Add music', (run) async {
      final ids = <Object?>[
        for (final (s, probe) in ok)
          (await run(_mediaAdd(s, probe)))['mediaId'],
      ];
      return run({'cmd': 'music.add', 'mediaIds': ids, 'atFl': atFl});
    });
    if (r == null) return checked;
    final clipIds = (r['clipIds'] as List? ?? const []).cast<String>();
    final skipped = (r['skipped'] as num?)?.toInt() ?? 0;
    _library.markUsed([
      for (final (s, _) in ok.take(ok.length - skipped)) s.id,
    ]);
    _editor.select(clipIds.toSet());
    _ui.musicAdded(clipIds.toSet());
    return MusicEditResult(
      clipIds: clipIds,
      skipped: skipped,
      banned: checked.banned,
      failed: checked.failed,
    );
  }

  Future<MusicEditResult> replace(String clipId, Song song) async {
    final (ok, checked) = await _check([song]);
    if (ok.isEmpty) return checked;
    final (s, probe) = ok.single;
    final r = await _editor.transaction('Replace music', (run) async {
      final media = await run(_mediaAdd(s, probe));
      return run({
        'cmd': 'music.replace',
        'clipId': clipId,
        'mediaId': media['mediaId'],
      });
    });
    if (r == null) return checked;
    _library.markUsed([s.id]);
    _ui.endMusicReplace();
    return MusicEditResult(clipIds: [clipId]);
  }

  /// Puts [song] in place of the music of a region (F-055 5): the media and
  /// its clip in one undo step.
  Future<MusicEditResult> replaceRegion(
    String clipId,
    String regionId,
    Song song, {
    required bool loop,
  }) async {
    final (ok, checked) = await _check([song]);
    if (ok.isEmpty) return checked;
    final (s, probe) = ok.single;
    final r = await _editor.transaction(
      'Replace region music',
      (run) => _setRegion(run, clipId, regionId, s, probe, loop),
    );
    if (r == null) return checked;
    _library.markUsed([s.id]);
    return MusicEditResult(clipIds: [r['musicClipId']! as String]);
  }

  Future<JsonMap> _setRegion(
    Future<JsonMap> Function(JsonMap command) run,
    String clipId,
    String regionId,
    Song s,
    ProbeResult probe,
    bool loop,
  ) async {
    final media = await run(_mediaAdd(s, probe));
    return run({
      'cmd': 'regions.set_music',
      'clipId': clipId,
      'regionId': regionId,
      'mediaId': media['mediaId'],
      'loop': loop,
    });
  }

  /// The same only to listen: [EditorController.cancelGesture] takes it back.
  /// False = the song cannot be used; nothing was changed.
  Future<bool> tryRegion(
    String clipId,
    String regionId,
    Song song, {
    required bool loop,
  }) async {
    final (ok, _) = await _check([song]);
    if (ok.isEmpty) return false;
    final (s, probe) = ok.single;
    await _editor.beginGesture('Try region music');
    final done = await _setRegion(
      (c) async => await _editor.execute(c) ?? const {},
      clipId,
      regionId,
      s,
      probe,
      loop,
    );
    if (done['musicClipId'] != null) return true;
    await _editor.cancelGesture();
    return false;
  }

  /// Returns the time still missing at the end of the video, null = failed.
  Future<int?> fitEnd(String clipId) async {
    final r = await _editor.execute({'cmd': 'music.fit_end', 'clipId': clipId});
    return (r?['missingFl'] as num?)?.toInt();
  }
}
