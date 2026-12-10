// Immutable read model of the timeline built from the engine project JSON
// (overview §5.2). The engine stays the source of truth; this is only what
// the timeline needs to draw and hit-test.

import 'dart:ui' show Size;

import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import 'clip_transform.dart';

enum TrackKind {
  subtitle,
  text,
  overlay,
  main,
  audio;

  static TrackKind parse(String? s) => switch (s) {
    'subtitle' => subtitle,
    'text' => text,
    'overlay' => overlay,
    'audio' => audio,
    _ => main,
  };
}

class TimelineClip {
  const TimelineClip({
    required this.id,
    required this.trackId,
    required this.kind,
    required this.mediaId,
    required this.startFl,
    required this.srcInFl,
    required this.srcOutFl,
    required this.srcDurationFl,
    required this.name,
    required this.fingerprint,
    this.volume = 1,
    this.muted = false,
    this.sourceHasAudio = true,
    this.audioDetached = false,
    this.detachedFrom,
    this.transform = ClipTransform.identity,
    this.sourceSize = const Size(1920, 1080),
    this.locator = '',
  });

  /// Media locator (absolute path or platform ref) for thumbnails/waveform.
  final String locator;

  final String id;
  final String trackId;

  /// `video` | `audio` | `image`.
  final String kind;
  final String mediaId;
  final int startFl;
  final int srcInFl;
  final int srcOutFl;

  /// Full source length; 0 for images (unbounded trim).
  final int srcDurationFl;
  final String name;
  final String fingerprint;
  final double volume;
  final bool muted;

  /// The media has an audio stream (probe `audio != null`).
  final bool sourceHasAudio;

  /// Video whose sound was moved to its own audio clip (F-014 3).
  final bool audioDetached;

  /// For an audio clip made by `clip.detach_audio`: the video clip id.
  final String? detachedFrom;
  final ClipTransform transform;

  /// Source picture size in pixels (after metadata rotation).
  final Size sourceSize;

  int get durationFl => srcOutFl - srcInFl;
  int get endFl => startFl + durationFl;
  bool get hasVideo => kind != 'audio';

  /// Plays sound on this clip (images never; detached videos no longer).
  bool get hasAudio =>
      kind == 'audio' || (kind == 'video' && sourceHasAudio && !audioDetached);

  /// `clip.detach_audio` is possible (F-014 3).
  bool get canDetachAudio =>
      kind == 'video' && sourceHasAudio && !audioDetached;
}

class TimelineTrack {
  const TimelineTrack({
    required this.id,
    required this.kind,
    required this.clips,
    this.muted = false,
    this.hidden = false,
  });

  final String id;
  final TrackKind kind;

  /// Sorted by [TimelineClip.startFl].
  final List<TimelineClip> clips;
  final bool muted;
  final bool hidden;

  /// Index of the first clip whose end is after [fl] (binary search).
  int firstEndingAfter(int fl) {
    var lo = 0;
    var hi = clips.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (clips[mid].endFl <= fl) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  /// Clip under [fl], or null.
  TimelineClip? clipAt(int fl) {
    final i = firstEndingAfter(fl);
    if (i < clips.length && clips[i].startFl <= fl) return clips[i];
    return null;
  }
}

class TimelineModel {
  const TimelineModel({
    required this.tracks,
    required this.fps,
    required this.durationFl,
  });

  static const empty = TimelineModel(
    tracks: [TimelineTrack(id: 't_main', kind: TrackKind.main, clips: [])],
    fps: FrameRate.fps(30),
    durationFl: 0,
  );

  /// Display order top to bottom: subtitle, text, overlay, main, audio
  /// (design-system.md 7.1); relative order inside a kind is kept.
  final List<TimelineTrack> tracks;
  final FrameRate fps;
  final int durationFl;

  int get clipCount => tracks.fold(0, (n, t) => n + t.clips.length);

  TimelineTrack? trackById(String id) {
    for (final t in tracks) {
      if (t.id == id) return t;
    }
    return null;
  }

  TimelineClip? clipById(String id) {
    for (final t in tracks) {
      for (final c in t.clips) {
        if (c.id == id) return c;
      }
    }
    return null;
  }

  /// All clip edges (snap targets), sorted, without duplicates.
  List<int> edgePoints({Set<String> exclude = const {}}) {
    final s = <int>{0};
    for (final t in tracks) {
      for (final c in t.clips) {
        if (exclude.contains(c.id)) continue;
        s
          ..add(c.startFl)
          ..add(c.endFl);
      }
    }
    return s.toList()..sort();
  }

  factory TimelineModel.fromProjectJson(JsonMap doc) {
    final media = <String, JsonMap>{
      for (final m in (doc['media'] as List? ?? const []).cast<Map>())
        m['id'] as String: m.cast<String, Object?>(),
    };
    final fps = FrameRate.fromJson(
      ((doc['settings'] as Map?)?['fps']) ?? const {'num': 30, 'den': 1},
    );
    final tracks = <TimelineTrack>[];
    var duration = 0;
    for (final t in (doc['tracks'] as List? ?? const []).cast<Map>()) {
      final trackId = t['id'] as String;
      final clips = <TimelineClip>[];
      for (final c in (t['items'] as List? ?? const []).cast<Map>()) {
        final m = media[c['mediaId']] ?? const <String, Object?>{};
        final probe = (m['probe'] as Map?) ?? const {};
        final loc = (m['locator'] as Map?) ?? const {};
        final locator = loc['absolute'] as String? ?? '';
        final source = locator.isNotEmpty
            ? locator
            : loc['platformRef'] as String? ?? '';
        final audio = (c['audio'] as Map?) ?? const {};
        final video = (probe['video'] as Map?) ?? (probe['image'] as Map?);
        var srcW = (video?['width'] as num?)?.toDouble() ?? 1920;
        var srcH = (video?['height'] as num?)?.toDouble() ?? 1080;
        final rotation = (video?['rotation'] as num?)?.toInt() ?? 0;
        if (rotation % 180 != 0) (srcW, srcH) = (srcH, srcW);
        final clip = TimelineClip(
          id: c['id'] as String,
          trackId: trackId,
          kind: c['type'] as String? ?? 'video',
          mediaId: c['mediaId'] as String? ?? '',
          startFl: c['startFl'] as int,
          srcInFl: c['srcInFl'] as int,
          srcOutFl: c['srcOutFl'] as int,
          srcDurationFl: (probe['durationFl'] as int?) ?? 0,
          name: locator.isEmpty ? (c['id'] as String) : p.basename(locator),
          fingerprint: m['fingerprint'] as String? ?? c['mediaId'] as String,
          volume: (audio['volume'] as num?)?.toDouble() ?? 1,
          muted: audio['muted'] as bool? ?? false,
          sourceHasAudio: probe.isEmpty || probe['audio'] != null,
          audioDetached: audio['detached'] as bool? ?? false,
          detachedFrom: c['detachedFrom'] as String?,
          transform: ClipTransform.fromJson(c['transform']),
          sourceSize: Size(srcW, srcH),
          locator: source,
        );
        clips.add(clip);
        if (clip.endFl > duration) duration = clip.endFl;
      }
      clips.sort((a, b) => a.startFl.compareTo(b.startFl));
      tracks.add(
        TimelineTrack(
          id: trackId,
          kind: TrackKind.parse(t['type'] as String?),
          clips: clips,
          muted: t['muted'] as bool? ?? false,
          hidden: t['hidden'] as bool? ?? false,
        ),
      );
    }
    // Stable sort by display rank.
    final indexed = tracks.indexed.toList()
      ..sort((a, b) {
        final r = a.$2.kind.index.compareTo(b.$2.kind.index);
        return r != 0 ? r : a.$1.compareTo(b.$1);
      });
    return TimelineModel(
      tracks: [for (final (_, t) in indexed) t],
      fps: fps,
      durationFl: duration,
    );
  }
}
