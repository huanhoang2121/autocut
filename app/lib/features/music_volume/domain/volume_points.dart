// Volume points of a music clip, scenes and level tables (F-071,
// m3-music-auto-volume.md). The engine computes the curve; nothing here does.

import 'dart:math' as math;

/// How the points are made.
enum VolumeMode {
  /// "Giảm nhạc khi có giọng": lower while someone speaks.
  voice,

  /// "Theo cảnh": a level for every kind of scene.
  scenes;

  static VolumeMode? parse(Object? s) => values.asNameMap()[s];
}

enum SceneKind {
  speech,
  broll,
  timelapse,
  teaser,
  montage,
  magic,
  film;

  static SceneKind? parse(Object? s) => values.asNameMap()[s];
}

/// Under this the music is as good as gone; the engine does not go lower by
/// itself while someone speaks.
const minSpeechLevel = 0.1;
const maxVolumeGain = 2.0;

class VolumePoint {
  const VolumePoint({
    required this.id,
    required this.srcFl,
    required this.gain,
    this.offsetFl,
    this.linear = false,
    this.user = false,
    this.inside = true,
  });

  final String id;
  final int srcFl;
  final double gain;

  /// Timeline time from the start of the clip.
  final int? offsetFl;
  final bool linear;

  /// Made or changed by hand.
  final bool user;

  /// Within the clip; the others still shape the curve.
  final bool inside;
}

class VolumeKeyframes {
  const VolumeKeyframes({
    required this.points,
    this.enabled = true,
    this.mode,
    this.levels,
  });

  static VolumeKeyframes? fromJson(Object? json, int clipStartFl) {
    if (json is! Map) return null;
    final auto = json['auto'];
    return VolumeKeyframes(
      enabled: json['enabled'] != false,
      points: [
        for (final p in (json['points'] as List? ?? const []).cast<Map>())
          VolumePoint(
            id: p['id'] as String,
            srcFl: p['srcFl'] as int,
            gain: (p['gain'] as num).toDouble(),
            offsetFl: switch (p['timelineFl']) {
              final int at => at - clipStartFl,
              _ => null,
            },
            linear: p['curve'] == 'linear',
            user: p['origin'] == 'user',
            inside: p['inside'] != false && p['timelineFl'] is int,
          ),
      ],
      mode: auto is Map ? VolumeMode.parse(auto['mode']) : null,
      levels: auto is Map ? VolumeLevels.fromJson(auto['levels']) : null,
    );
  }

  /// All of them, by time.
  final List<VolumePoint> points;
  final bool enabled;

  /// How they were made; null = all by hand.
  final VolumeMode? mode;

  /// Levels they were made with.
  final VolumeLevels? levels;

  Iterable<VolumePoint> get inside => points.where((p) => p.inside);
  int get userPoints => points.where((p) => p.user).length;

  VolumePoint? byId(String? id) => points.where((p) => p.id == id).firstOrNull;
}

/// Kind set by hand for a part of a clip of the main track, in source time.
class ManualScene {
  const ManualScene(this.srcInFl, this.srcOutFl, this.kind);

  static List<ManualScene> listFrom(Object? json) => json is! List
      ? const []
      : [
          for (final k in json.cast<Map>())
            if (SceneKind.parse(k['kind']) case final kind?)
              ManualScene(k['srcInFl'] as int, k['srcOutFl'] as int, kind),
        ];

  final int srcInFl;
  final int srcOutFl;
  final SceneKind kind;
}

/// One scene found by the engine, on the timeline.
class Scene {
  const Scene(this.startFl, this.endFl, this.kind, {this.manual = false});

  static List<Scene> listFrom(Object? json) => [
    for (final s in (json as List? ?? const []).cast<Map>())
      Scene(
        s['startFl'] as int,
        s['endFl'] as int,
        SceneKind.parse(s['kind']) ?? SceneKind.broll,
        manual: s['source'] == 'user',
      ),
  ];

  final int startFl;
  final int endFl;
  final SceneKind kind;

  /// Set by hand (◤).
  final bool manual;

  bool holds(int fl) => fl >= startFl && fl < endFl;
}

/// Music level of every kind of scene.
class VolumeLevels {
  const VolumeLevels(this._of);

  static const voiceDefaults = VolumeLevels({
    SceneKind.speech: 0.2,
    SceneKind.broll: 1,
    SceneKind.timelapse: 1,
    SceneKind.teaser: 1,
    SceneKind.montage: 1,
    SceneKind.magic: 1,
    SceneKind.film: 1,
  });
  static const sceneDefaults = VolumeLevels({
    SceneKind.speech: 0.2,
    SceneKind.broll: 0.7,
    SceneKind.timelapse: 1,
    SceneKind.teaser: 1,
    SceneKind.montage: 1,
    SceneKind.magic: 1,
    SceneKind.film: 0.15,
  });

  static VolumeLevels defaultsOf(VolumeMode m) =>
      m == VolumeMode.voice ? voiceDefaults : sceneDefaults;

  static VolumeLevels? fromJson(Object? json, {VolumeLevels? or}) {
    if (json is! Map) return or;
    return VolumeLevels({
      for (final k in SceneKind.values)
        k: switch (json[k.name]) {
          final num v when v >= 0 && v <= maxVolumeGain => v.toDouble(),
          _ => or?[k] ?? 1,
        },
    });
  }

  final Map<SceneKind, double> _of;

  double operator [](SceneKind k) => _of[k] ?? 1;

  VolumeLevels withLevel(SceneKind k, double v) => VolumeLevels({..._of, k: v});

  Map<String, Object?> toJson() => {
    for (final k in SceneKind.values) k.name: this[k],
  };

  @override
  bool operator ==(Object other) =>
      other is VolumeLevels &&
      SceneKind.values.every((k) => other[k] == this[k]);

  @override
  int get hashCode =>
      Object.hashAll([for (final k in SceneKind.values) this[k]]);
}

/// Answer of the `music_volume` query for one clip.
class VolumeStatus {
  const VolumeStatus({
    this.points = 0,
    this.userPoints = 0,
    this.stale = false,
  });

  static Map<String, VolumeStatus> mapFrom(Map<Object?, Object?> json) => {
    for (final c in (json['clips'] as List? ?? const []).cast<Map>())
      c['clipId'] as String: VolumeStatus(
        points: c['points'] as int? ?? 0,
        userPoints: c['userPoints'] as int? ?? 0,
        stale: c['stale'] == true,
      ),
  };

  final int points;
  final int userPoints;

  /// The video or the clip changed since the points were made.
  final bool stale;
}

/// Gain in dB; null = silence.
double? gainToDb(double gain) =>
    gain <= 0 ? null : 20 * math.log(gain) / math.ln10;
