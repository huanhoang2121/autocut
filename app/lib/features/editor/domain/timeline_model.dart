// Immutable read model of the timeline built from the engine project JSON
// (overview §5.2). The engine stays the source of truth; this is only what
// the timeline needs to draw and hit-test.

import 'dart:ui' show Size;

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/media_ranges.dart';
import '../../music_volume/domain/volume_points.dart';
import '../../profanity/domain/mute_region.dart';
import '../../region_layout/domain/region_layout.dart';
import 'canvas_background.dart';
import 'clip_look.dart';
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

/// What an audio clip is for (F-018 2).
enum AudioRole {
  music('♪'),
  voice('●'),
  other('∿');

  const AudioRole(this.glyph);

  /// Drawn before the clip name.
  final String glyph;

  static AudioRole parse(Object? s) => values.asNameMap()[s] ?? other;
}

/// Content of a text clip (F-015, F-074).
class ClipText {
  const ClipText({
    required this.preset,
    required this.content,
    this.font,
    this.layout,
  });

  /// Reads the `text` object of a clip; karaoke words are joined.
  factory ClipText.fromJson(Map<Object?, Object?> j, {TextLayoutInfo? layout}) {
    final words = j['words'];
    final font = j['font'];
    return ClipText(
      preset: j['preset'] as String? ?? TextPresets.highlightTitle,
      content: words is List && words.isNotEmpty
          ? words.map((w) => w is Map ? w['text'] : w).join(' ')
          : j['content'] as String? ?? '',
      font: font is Map ? FontRef.fromJson(font) : null,
      layout: layout,
    );
  }

  final String preset;
  final String content;

  /// Font stored in the clip; null = the font of the preset.
  final FontRef? font;

  /// Engine layout; null when the engine could not lay the text out.
  final TextLayoutInfo? layout;

  bool get isTitle => preset == TextPresets.highlightTitle;

  /// The wanted font is missing on this machine and another one is drawn.
  bool get fontReplaced => layout?.fontFallback ?? false;

  bool get tooLong => layout?.titleTooLong ?? false;

  /// Karaoke caption wider than one line.
  bool get captionTooWide =>
      layout?.flags.contains(TextFlags.captionTooWide) ?? false;

  /// Font asked for: the stored one, else what the preset draws.
  FontRef get wantedFont =>
      font ?? layout?.font ?? const FontRef(family: 'Texturina', weight: 700);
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
    this.text,
    this.captionEdited = false,
    this.mutes = const [],
    this.shownText,
    this.regions = const [],
    this.speedNum = 1,
    this.speedDen = 1,
    this.keepPitch = true,
    this.fadeInFl = 0,
    this.fadeOutFl = 0,
    this.background,
    this.role = AudioRole.other,
    this.motionIn,
    this.motionOut,
    this.opacity = 1,
    this.frame = ClipFrame.none,
    this.loop = false,
    this.available,
    this.volumeKf,
    this.sceneKinds = const [],
    this._durationFl,
  });

  /// Volume points (F-071); null = none.
  final VolumeKeyframes? volumeKf;

  /// Where a volume point is on the timeline.
  int lineOfPoint(VolumePoint p) =>
      p.offsetFl == null ? lineAt(p.srcFl) : startFl + p.offsetFl!;

  /// Kinds set by hand; main track only.
  final List<ManualScene> sceneKinds;

  /// Part of the source around this clip that is on this machine (F-073 7b);
  /// null = all of it.
  final SourceRange? available;

  /// The media came with a "used parts only" package.
  bool get isPartial => available != null;

  /// Speed as a fraction (F-009), 1/1 for pictures and text.
  final int speedNum;
  final int speedDen;
  final bool keepPitch;

  /// Fades of the sound as set (F-021), in timeline time.
  final int fadeInFl;
  final int fadeOutFl;

  /// Canvas background of this clip only (F-004); null = the project's.
  final CanvasBackground? background;

  /// Only means something on audio clips.
  final AudioRole role;

  bool get isMusic => kind == 'audio' && role == AudioRole.music;

  /// How text comes in and goes out (F-016); null = at once.
  final TextMotion? motionIn;
  final TextMotion? motionOut;

  /// 0..1 (F-031); the canvas background is not part of it.
  final double opacity;

  /// Rounded corners and border of an overlay.
  final ClipFrame frame;

  /// The song starts over at its end (F-018 10): the source time runs on
  /// past [srcDurationFl]. Music only.
  final bool loop;

  /// Length told by the engine, if it did.
  final int? _durationFl;

  /// Parts of the picture shown as layers, bottom first (F-064); empty = the
  /// whole picture.
  final List<RegionLayer> regions;

  /// Muted parts of the sound (F-051), in source time.
  final List<MuteRegion> mutes;

  /// Caption as drawn when words under it are muted ("piu"); else null.
  final String? shownText;

  /// Caption written or changed by hand, or imported (F-036): a new
  /// recognition may keep it.
  final bool captionEdited;

  /// Set for text clips only.
  final ClipText? text;

  /// Media locator (absolute path or platform ref) for thumbnails/waveform.
  final String locator;

  final String id;
  final String trackId;

  /// `video` | `audio` | `image` | `text`.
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

  double get speed => speedNum / speedDen;

  /// Trimmed length in the source.
  int get srcLengthFl => srcOutFl - srcInFl;

  /// Source time covered by [fl] of the timeline, and the other way round.
  int toSource(int fl) => Flicks.scale(fl, speedNum, speedDen);
  int toLine(int fl) => Flicks.scale(fl, speedDen, speedNum);

  /// Source time shown at [timelineFl], and where a source time is shown.
  /// Neither is held inside the clip.
  int sourceAt(int timelineFl) => srcInFl + toSource(timelineFl - startFl);
  int lineAt(int srcFl) => startFl + toLine(srcFl - srcInFl);

  /// Length on the timeline.
  int get durationFl => _durationFl ?? toLine(srcLengthFl);

  /// Speed can be changed (F-009 8).
  bool get hasSpeed => kind == 'video' || kind == 'audio';

  /// The fades as heard: both shrink alike when the clip is too short.
  (int, int) get fades => fadesWithin(durationFl);
  (int, int) fadesWithin(int length) {
    final sum = fadeInFl + fadeOutFl;
    if (sum <= length || sum == 0) return (fadeInFl, fadeOutFl);
    final a = Flicks.scale(length, fadeInFl, sum);
    return (a, length - a);
  }

  /// Both motions as they run: they shrink alike in a short clip.
  (int, int) get motions => motionsWithin(durationFl);
  (int, int) motionsWithin(int length) {
    final a = motionIn?.durationFl ?? 0, b = motionOut?.durationFl ?? 0;
    if (a + b <= length || a + b == 0) return (a, b);
    final x = Flicks.scale(length, a, a + b);
    return (x, length - x);
  }

  int get endFl => startFl + durationFl;
  bool get isText => kind == 'text';

  /// Has a picture from a media file (text layers are drawn by the engine).
  bool get hasVideo => kind == 'video' || kind == 'image';

  /// The Audio tab applies (videos keep it after detaching their sound).
  bool get hasAudioTab => kind == 'audio' || kind == 'video';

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
  /// (design-system.md 7.1). Overlays go the other way round than in the
  /// project, where the last one is on top; other kinds keep their order.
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

  /// Length of one frame.
  int get frameFl => (Flicks.perSecond * fps.den / fps.num).round();

  /// End of the main track: nothing after it is exported.
  int get mainEndFl => trackById('t_main')?.clips.lastOrNull?.endFl ?? 0;

  /// Tracks of a kind in the order they are numbered: overlays from the
  /// bottom layer up, the rest from top to bottom.
  List<TimelineTrack> numbered(TrackKind kind) {
    final same = [
      for (final t in tracks)
        if (t.kind == kind) t,
    ];
    return kind == TrackKind.overlay ? same.reversed.toList() : same;
  }

  bool isOverlay(TimelineClip c) =>
      trackById(c.trackId)?.kind == TrackKind.overlay;

  /// Overlay clips on screen together with [clip], itself included; bottom
  /// first ("Lớp 2 / 3").
  List<TimelineClip> layersWith(TimelineClip clip) => [
    for (final t in numbered(TrackKind.overlay))
      for (final c in t.clips)
        if (c.startFl < clip.endFl && c.endFl > clip.startFl) c,
  ];

  /// A picture laid over the whole video that no longer ends with it: how
  /// much earlier (positive) or later (negative) it stops, else null.
  int? coverGap(TimelineClip c) {
    if (c.kind != 'image' || c.startFl != 0 || !isOverlay(c)) return null;
    final gap = mainEndFl - c.endFl;
    if (mainEndFl == 0 || gap.abs() <= frameFl) return null;
    return gap;
  }

  Iterable<TimelineClip> get musicClips => [
    for (final t in tracks)
      for (final c in t.clips)
        if (c.isMusic) c,
  ];

  /// The music clip that ends last.
  TimelineClip? get lastMusic {
    TimelineClip? last;
    for (final t in tracks) {
      for (final c in t.clips) {
        if (c.isMusic && c.endFl > (last?.endFl ?? -1)) last = c;
      }
    }
    return last;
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

  /// [layoutOf] returns the engine layout of a clip's `text` object.
  factory TimelineModel.fromProjectJson(
    JsonMap doc, {
    TextLayoutInfo? Function(Map<Object?, Object?> text)? layoutOf,
  }) {
    final media = <String, JsonMap>{
      for (final m in (doc['media'] as List? ?? const []).cast<Map>())
        m['id'] as String: m.cast<String, Object?>(),
    };
    final partial = {
      for (final m in media.values) m['id']: ?partialRangesOf(m),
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
        final id = c['id'] as String;
        final kind = c['type'] as String? ?? 'video';
        final rawText = c['text'];
        final text = kind == 'text' && rawText is Map
            ? ClipText.fromJson(rawText, layout: layoutOf?.call(rawText))
            : null;
        final speed = kind == 'video' || kind == 'audio' ? c['speed'] : null;
        final spNum = speed is Map ? speed['num'] : null;
        final spDen = speed is Map ? speed['den'] : null;
        final valid = spNum is int && spDen is int && spNum > 0 && spDen > 0;
        final clip = TimelineClip(
          id: id,
          trackId: trackId,
          kind: kind,
          mediaId: c['mediaId'] as String? ?? '',
          startFl: c['startFl'] as int,
          srcInFl: c['srcInFl'] as int,
          srcOutFl: c['srcOutFl'] as int,
          srcDurationFl: (probe['durationFl'] as int?) ?? 0,
          name: text != null
              ? text.content.replaceAll('\n', ' ')
              : c['name'] as String? ??
                    m['name'] as String? ??
                    (locator.isEmpty ? id : mediaFileName(locator)),
          fingerprint:
              m['fingerprint'] as String? ?? c['mediaId'] as String? ?? id,
          volume: (audio['volume'] as num?)?.toDouble() ?? 1,
          muted: audio['muted'] as bool? ?? false,
          sourceHasAudio: probe.isEmpty || probe['audio'] != null,
          audioDetached: audio['detached'] as bool? ?? false,
          detachedFrom: c['detachedFrom'] as String?,
          transform: ClipTransform.fromJson(c['transform']),
          sourceSize: Size(srcW, srcH),
          locator: source,
          text: text,
          captionEdited: switch (c['caption']) {
            final Map<Object?, Object?> i =>
              i['edited'] == true || i['source'] != 'auto',
            _ => false,
          },
          mutes: MuteRegion.listFrom(c['muteRegions']),
          shownText: c['shownText'] as String?,
          regions: RegionLayer.listFrom(c['layout']),
          speedNum: valid ? spNum : 1,
          speedDen: valid ? spDen : 1,
          keepPitch: speed is! Map || speed['keepPitch'] != false,
          fadeInFl: audio['fadeInFl'] as int? ?? 0,
          fadeOutFl: audio['fadeOutFl'] as int? ?? 0,
          background: CanvasBackground.fromJson(c['background']),
          role: AudioRole.parse(c['role']),
          motionIn: TextMotion.fromJson(c['motion'], 'in'),
          motionOut: TextMotion.fromJson(c['motion'], 'out'),
          opacity: (c['opacity'] as num?)?.toDouble() ?? 1,
          frame: ClipFrame.fromJson(c['frame']),
          loop: c['loop'] == true,
          available: switch (partial[c['mediaId']]) {
            // Outside every range it cannot grow at all.
            final there? =>
              rangeHolding(there, c['srcInFl'] as int, c['srcOutFl'] as int) ??
                  (c['srcInFl'] as int, c['srcOutFl'] as int),
            _ => null,
          },
          volumeKf: VolumeKeyframes.fromJson(
            audio['volumeKeyframes'],
            c['startFl'] as int,
          ),
          sceneKinds: ManualScene.listFrom(c['sceneKinds']),
          durationFl: c['durationFl'] as int?,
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
        if (r != 0) return r;
        final order = a.$1.compareTo(b.$1);
        return a.$2.kind == TrackKind.overlay ? -order : order;
      });
    return TimelineModel(
      tracks: [for (final (_, t) in indexed) t],
      fps: fps,
      durationFl: duration,
    );
  }
}
