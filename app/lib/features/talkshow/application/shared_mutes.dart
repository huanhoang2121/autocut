// The projects made from one live share the swear words that were muted by
// the user (F-063 12): what was approved in the highlights is not approved
// again in the long talkshow, and the other way round.

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/domain/timeline_model.dart';
import '../../profanity/application/profanity_controller.dart';
import '../../projects/application/projects_controller.dart';
import 'talkshow_controller.dart';

/// Id of the live a project was made from; null for any other project.
final liveOfProjectProvider = Provider.autoDispose.family<String?, String>(
  (ref, folder) => ref.watch(
    talkshowControllerProvider.select(
      (s) =>
          s.sessions.where((x) => x.projects.contains(folder)).firstOrNull?.id,
    ),
  ),
);

/// A word muted in another project, in the time of its source file.
class SharedMute {
  const SharedMute(this.file, this.region);

  /// Fingerprint of the source.
  final String file;

  /// `muteRegions` item of the project document.
  final JsonMap region;

  int get startFl => region['srcStartFl']! as int;
  int get endFl => region['srcEndFl']! as int;
  int get midFl => (startFl + endFl) ~/ 2;

  /// Words muted and heard in a project [doc]; no regions of music.
  static List<SharedMute> of(JsonMap doc) {
    final files = {
      for (final m in (doc['media'] as List? ?? const []).cast<Map>())
        m['id']: '${m['fingerprint'] ?? ''}',
    };
    return [
      for (final t in (doc['tracks'] as List? ?? const []).cast<Map>())
        for (final c in (t['items'] as List? ?? const []).cast<Map>())
          if (files[c['mediaId']] case final file? when file.isNotEmpty)
            for (final r in c['muteRegions'] as List? ?? const [])
              if (r is Map &&
                  r['purpose'] != 'music' &&
                  r['srcStartFl'] is int &&
                  r['srcEndFl'] is int &&
                  (r['srcEndFl'] as int) > (c['srcInFl'] as int) &&
                  (r['srcStartFl'] as int) < (c['srcOutFl'] as int))
                SharedMute(file, r.cast()),
    ];
  }
}

/// Words muted in the other projects of the same live, as they were saved
/// when this one was opened.
final sharedMutesProvider = FutureProvider.autoDispose
    .family<List<SharedMute>, String>((ref, folder) async {
      final id = ref.watch(liveOfProjectProvider(folder));
      if (id == null) return const [];
      final others = [
        ...?ref
            .read(talkshowControllerProvider)[id]
            ?.projects
            .where((f) => f != folder),
      ];
      final repo = await ref.watch(projectRepositoryProvider.future);
      final out = <SharedMute>[];
      // The newest project first: its version of a place counts.
      for (final other in others.reversed) {
        final doc = await repo.readDocument(other);
        if (doc == null) continue; // deleted, damaged or in use
        for (final m in SharedMute.of(doc)) {
          if (!out.any(
            (x) =>
                x.file == m.file && x.startFl <= m.midFl && m.midFl < x.endFl,
          )) {
            out.add(m);
          }
        }
      }
      return out;
    });

/// `regions.add` items for the words of [shared] that this timeline has and
/// does not mute yet, leaving out what the user took off ([skipped]).
List<JsonMap> missingMutes(
  TimelineModel timeline,
  List<SharedMute> shared,
  SkippedWords skipped,
) {
  if (shared.isEmpty) return const [];
  const shortest = Flicks.perSecond ~/ 50; // of the engine
  const kept = ['mode', 'sound', 'levelDb', 'percent', 'label', 'estimated'];
  return [
    for (final t in timeline.tracks)
      for (final c in t.clips)
        if (c.hasAudio)
          for (final m in shared)
            if (m.file == c.fingerprint &&
                c.srcInFl <= m.midFl &&
                m.midFl < c.srcOutFl)
              if ((
                    math.max(m.startFl, c.srcInFl),
                    math.min(m.endFl, c.srcOutFl),
                  )
                  case (final s, final e)
                  when e - s >= shortest &&
                      !c.mutes.any(
                        (r) =>
                            !r.isMusic &&
                            r.srcStartFl <= m.midFl &&
                            m.midFl < r.srcEndFl,
                      ) &&
                      !skipped.contains(m.file, m.startFl, m.endFl))
                {
                  'clipId': c.id,
                  'srcStartFl': s,
                  'srcEndFl': e,
                  'source': m.region['source'] ?? 'manual',
                  'count': ?m.region['count'],
                  // Those of a word that is cut would lie outside of it.
                  if (s == m.startFl && e == m.endFl)
                    'syllables': ?m.region['syllables'],
                  for (final k in kept) k: ?m.region[k],
                },
  ];
}

/// What [missingMutes] gives for the open project [folder].
final missingMutesProvider = Provider.autoDispose.family<List<JsonMap>, String>(
  (ref, folder) {
    final shared = ref.watch(sharedMutesProvider(folder)).value;
    if (shared == null || shared.isEmpty) return const [];
    final timeline = ref.watch(
      editorControllerProvider(folder).select((s) => s.value?.timeline),
    );
    return timeline == null
        ? const []
        : missingMutes(timeline, shared, ref.watch(skippedWordsProvider));
  },
);

/// Mutes them here too, in one undo step. Returns how many.
Future<int> takeSharedMutes(WidgetRef ref, String folder) async {
  final list = ref.read(missingMutesProvider(folder));
  if (list.isEmpty) return 0;
  final r = await ref.read(editorControllerProvider(folder).notifier).execute({
    'cmd': 'regions.add',
    'regions': list,
  });
  return r?['count'] as int? ?? 0;
}

/// Projects whose notice was put away, until the app is closed.
class HiddenShared extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void hide(String folder) => state = {...state, folder};
}

final hiddenSharedProvider = NotifierProvider<HiddenShared, Set<String>>(
  HiddenShared.new,
);
