// Read model of one project media entry (`media[]` in the project JSON,
// F-002 6): what the media panel lists and the timeline inserts.

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/media_ranges.dart';

enum MediaKind {
  video,
  image,
  audio;

  static MediaKind parse(String? s) => switch (s) {
    'image' => image,
    'audio' => audio,
    _ => video,
  };
}

class MediaItem {
  const MediaItem({
    required this.id,
    required this.kind,
    required this.locator,
    required this.fingerprint,
    this.durationFl = 0,
    this.width,
    this.height,
    this.fps,
    this.hasAudio = false,
    this.offline = false,
    this.useCount = 0,
    this.partial = false,
  });

  final String id;
  final MediaKind kind;

  /// Absolute path or platform URI the media was imported from.
  final String locator;
  final String fingerprint;

  /// 0 for images.
  final int durationFl;
  final int? width;
  final int? height;
  final double? fps;
  final bool hasAudio;

  /// Engine reports the file as missing (`status: offline`, F-001 6).
  final bool offline;

  /// Only the parts a package needed are here (F-073 7b).
  final bool partial;

  /// The original file is wanted: gone, or only partly here (F-001 6).
  bool get needsFile => offline || partial;

  /// Clips and canvas backgrounds that use this media ("Đang dùng").
  final int useCount;

  String get name {
    // Platform URIs (content://, ph://, file://) are percent-encoded;
    // plain paths are used as they are.
    var decoded = locator;
    if (locator.contains('://')) {
      try {
        decoded = Uri.decodeFull(locator);
      } on ArgumentError {
        decoded = locator;
      }
    }
    final base = mediaFileName(decoded.replaceAll(r'\', '/'));
    return base.isEmpty ? id : base;
  }

  bool get inUse => useCount > 0;

  /// Parses `doc['media']`, counting uses from `doc['tracks']`.
  static List<MediaItem> listFromProjectJson(JsonMap doc) {
    final uses = <String, int>{};
    void background(Object? b) {
      final id = b is Map && b['type'] == 'image' ? b['mediaId'] : null;
      if (id is String) uses[id] = (uses[id] ?? 0) + 1;
    }

    background((doc['settings'] as Map?)?['background']);
    for (final t in (doc['tracks'] as List? ?? const []).cast<Map>()) {
      for (final c in (t['items'] as List? ?? const []).cast<Map>()) {
        background(c['background']);
        final id = c['mediaId'] as String?;
        if (id != null) uses[id] = (uses[id] ?? 0) + 1;
      }
    }
    return [
      for (final m in (doc['media'] as List? ?? const []).cast<Map>())
        _fromJson(m.cast<String, Object?>(), uses[m['id']] ?? 0),
    ];
  }

  static MediaItem _fromJson(JsonMap m, int useCount) {
    final probe = (m['probe'] as Map?) ?? const {};
    final visual = (probe['video'] as Map?) ?? (probe['image'] as Map?);
    final fps = (probe['video'] as Map?)?['fps'];
    final locator = (m['locator'] as Map?) ?? const {};
    var w = (visual?['width'] as num?)?.toInt();
    var h = (visual?['height'] as num?)?.toInt();
    final rot = (visual?['rotation'] as num?)?.toInt() ?? 0;
    if (rot % 180 != 0) (w, h) = (h, w);
    return MediaItem(
      id: m['id'] as String,
      kind: MediaKind.parse(m['kind'] as String?),
      locator:
          (locator['absolute'] as String?) ??
          (locator['platformRef'] as String?) ??
          (locator['relative'] as String?) ??
          '',
      fingerprint: m['fingerprint'] as String? ?? m['id'] as String,
      durationFl: (probe['durationFl'] as int?) ?? 0,
      width: w,
      height: h,
      fps: fps is Map ? FrameRate.fromJson(fps).value : null,
      hasAudio: probe['audio'] != null,
      offline: m['status'] == 'offline',
      useCount: useCount,
      partial: partialRangesOf(m) != null,
    );
  }
}

/// Payload of a media tile dragged onto the timeline.
class MediaDragData {
  const MediaDragData(this.mediaId, this.kind);

  final String mediaId;
  final MediaKind kind;
}
