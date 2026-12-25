// Banned songs an open project uses (F-058 6): warned about while editing and
// before the export, until they are replaced or the ban is lifted.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../editor/application/editor_controller.dart';
import '../../editor/domain/timeline_model.dart';
import '../domain/music_log.dart';
import 'music_library.dart';

typedef BannedUse = ({TimelineClip clip, SongRecord record});

final bannedInProjectProvider = Provider.autoDispose
    .family<List<BannedUse>, String>((ref, projectId) {
      final log = ref.watch(musicLibraryProvider.select((v) => v.value?.log));
      final timeline = ref.watch(
        editorControllerProvider(projectId).select((s) => s.value?.timeline),
      );
      if (log == null || timeline == null) return const [];
      return [
        for (final track in timeline.tracks)
          for (final c in track.clips)
            if (c.isMusic)
              if (log.byFingerprint(c.fingerprint) case final r? when r.banned)
                (clip: c, record: r),
      ];
    });

/// Each song once.
String bannedNames(List<BannedUse> uses) =>
    {for (final u in uses) u.record.title}.join(', ');
