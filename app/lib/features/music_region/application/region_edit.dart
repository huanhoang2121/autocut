// Edits of music regions (F-055). The engine checks and joins them; this
// finds the clips, keeps the selection on the result and tells what else
// happened.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/playback_controller.dart';
import '../../editor/domain/timeline_model.dart';
import '../../music/application/audition_controller.dart';
import '../../profanity/application/profanity_controller.dart';
import 'region_ui.dart';

/// What an edit did besides what was asked.
class RegionResult {
  const RegionResult({
    this.count = 0,
    this.widened = 0,
    this.merged = 0,
    this.muted = 0,
    this.noSound = false,
  });

  factory RegionResult.of(JsonMap r) => RegionResult(
    count: r['count'] as int? ?? 0,
    widened: r['widened'] as int? ?? 0,
    merged: r['merged'] as int? ?? 0,
    muted: r['muted'] as int? ?? 0,
  );

  final int count;

  /// Made longer, to half a second.
  final int widened;

  /// Older regions that became part of the new one.
  final int merged;

  /// Replacement sounds that became silence.
  final int muted;

  /// Nothing to make a region of.
  final bool noSound;
}

class RegionEditor {
  RegionEditor(this.ref, this.projectId);

  final Ref ref;
  final String projectId;

  EditorController get _c =>
      ref.read(editorControllerProvider(projectId).notifier);
  RegionUiController get _ui => ref.read(regionUiProvider(projectId).notifier);
  TimelineModel get _timeline =>
      ref.read(editorControllerProvider(projectId)).requireValue.timeline;

  /// Makes a region from [startFl] to [endFl] in every clip with sound there:
  /// those of [trackId], else the selected ones, else the main track, else
  /// the others. Null = failed, and reported.
  Future<RegionResult?> create(
    int startFl,
    int endFl, {
    String? trackId,
    Set<String> selection = const {},
  }) async {
    final here = [
      for (final t in _timeline.tracks)
        if (trackId == null || t.id == trackId)
          for (final c in t.clips)
            if (c.hasAudio && c.startFl < endFl && c.endFl > startFl) (t, c),
    ];
    var clips = here.where((x) => selection.contains(x.$2.id));
    if (clips.isEmpty) {
      clips = here.where((x) => x.$1.kind == TrackKind.main);
    }
    if (clips.isEmpty) clips = here;
    if (clips.isEmpty) return const RegionResult(noSound: true);
    final r = await _c.execute({
      'cmd': 'regions.add',
      'purpose': 'music',
      'mode': 'mute',
      'regions': [
        for (final (_, c) in clips)
          {
            'clipId': c.id,
            'startFl': math.max(startFl, c.startFl),
            'endFl': math.min(endFl, c.endFl),
          },
      ],
    });
    if (r == null) return null;
    _ui.select({
      for (final x in (r['regions'] as List? ?? const []).cast<Map>())
        (clipId: x['clipId']! as String, regionId: x['regionId']! as String),
    });
    return RegionResult.of(r);
  }

  Future<RegionResult?> update(List<TimelineMute> regions, JsonMap fields) =>
      _change({
        'cmd': 'regions.update',
        'regions': [
          for (final m in regions)
            {'clipId': m.clip.id, 'regionId': m.region.id},
        ],
        ...fields,
      });

  /// New times of one region, on the timeline.
  Future<RegionResult?> setTimes(TimelineMute m, int startFl, int endFl) =>
      _change({
        'cmd': 'regions.update',
        'clipId': m.clip.id,
        'regionId': m.region.id,
        'startFl': startFl,
        'endFl': endFl,
      });

  /// The same in source time, while an edge is dragged.
  Future<RegionResult?> setSource(
    String clipId,
    String regionId,
    int startFl,
    int endFl,
  ) => _change({
    'cmd': 'regions.update',
    'clipId': clipId,
    'regionId': regionId,
    'srcStartFl': startFl,
    'srcEndFl': endFl,
  });

  Future<RegionResult?> _change(JsonMap command) async {
    final r = await _c.execute(command);
    return r == null ? null : RegionResult.of(r);
  }

  Future<void> remove(List<TimelineMute> regions) async {
    if (regions.isEmpty) return;
    await _c.execute({
      'cmd': 'regions.remove',
      'regions': [
        for (final m in regions) {'clipId': m.clip.id, 'regionId': m.region.id},
      ],
    });
  }

  JsonMap _one(String cmd, TimelineMute m) => {
    'cmd': cmd,
    'clipId': m.clip.id,
    'regionId': m.region.id,
  };

  Future<void> clearMusic(TimelineMute m) =>
      _c.execute(_one('regions.clear_music', m));

  Future<void> realign(TimelineMute m) =>
      _c.execute(_one('regions.realign_music', m));

  Future<void> setLoop(String musicClipId, {required bool loop}) => _c.execute({
    'cmd': 'music.set_loop',
    'clipId': musicClipId,
    'loop': loop,
  });

  /// Plays the region with two seconds around it; of a long one only both
  /// edges. False = the engine cannot; the first edge is played by the
  /// normal playback instead.
  bool listen(int startFl, int endFl) {
    final (first, second) = previewPieces(startFl, endFl);
    ref.read(auditionProvider.notifier).stop();
    final done = ref
        .read(playbackControllerProvider(projectId).notifier)
        .playRange(first.$1, first.$2, mute: false, then: second);
    if (!done) {
      unawaited(ref.read(muteEditorProvider(projectId)).listen(startFl, endFl));
    }
    return done;
  }

  Timer? _original;

  /// Keeps the player only while it plays the original: a song of a panel has
  /// to stop when the panel closes.
  ProviderSubscription<String?>? _player;

  /// While `Q` is held: the sound of the file itself, from the start of the
  /// region or from the playhead in it, without anything of the project.
  Future<void> playOriginal(TimelineMute m) async {
    final at = ref.read(editorControllerProvider(projectId)).value?.playheadFl;
    final from = at != null && at > m.startFl && at < m.endFl ? at : m.startFl;
    ref.read(playbackControllerProvider(projectId).notifier).pause();
    _player ??= ref.listen(auditionProvider, (_, _) {});
    final audition = ref.read(auditionProvider.notifier);
    _original?.cancel();
    _original = Timer(
      Duration(
        microseconds: (Flicks.toSeconds(m.clip.toSource(m.endFl - from)) * 1e6)
            .round(),
      ),
      stopOriginal,
    );
    try {
      await audition.play(
        'region:${m.region.id}',
        m.clip.locator,
        startFl: m.clip.sourceAt(from),
        onError: _c.reportError,
      );
    } on EngineException catch (e) {
      stopOriginal();
      _c.reportError(e);
    }
  }

  void stopOriginal() {
    if (_original == null) return;
    _original?.cancel();
    _original = null;
    ref.read(auditionProvider.notifier).stop();
    _player?.close();
    _player = null;
  }

  void dispose() => _original?.cancel();
}

/// The pieces heard by `P`.
((int, int), (int, int)?) previewPieces(int startFl, int endFl) {
  const s = Flicks.perSecond;
  final from = math.max(0, startFl - 2 * s), to = endFl + 2 * s;
  return endFl - startFl <= 10 * s
      ? ((from, to), null)
      : ((from, startFl + 3 * s), (endFl - 3 * s, to));
}

final regionEditorProvider = Provider.autoDispose.family<RegionEditor, String>((
  ref,
  projectId,
) {
  final e = RegionEditor(ref, projectId);
  ref.onDispose(e.dispose);
  return e;
});
