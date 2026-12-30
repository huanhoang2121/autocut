// What the platform tells about a video, and which of its streams the app
// can use: H.264 with AAC (F-062 3). Pure code.

import 'dart:math';

import 'failure.dart';

typedef Json = Map<String, Object?>;

int? _int(Object? v) => v is num && v.isFinite ? v.toInt() : null;
String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;

/// One stream to fetch.
class StreamPick {
  const StreamPick(this.formatId, this.bytes);

  final String formatId;

  /// Null = not told.
  final int? bytes;

  Json toJson() => {'id': formatId, 'bytes': ?bytes};
  static StreamPick? fromJson(Object? v) => v is Map && v['id'] is String
      ? StreamPick(v['id'] as String, _int(v['bytes']))
      : null;
}

/// One entry of the quality list: a picture and the sound, or sound alone.
class Quality {
  const Quality({this.height, this.fps, this.video, this.audio});

  /// Of the shorter side, as the platform counts; null = sound only.
  final int? height;
  final int? fps;
  final StreamPick? video;

  /// Null when the picture stream has the sound in it, or there is none.
  final StreamPick? audio;

  bool get soundOnly => video == null;

  /// `1080p60`; empty for sound.
  String get label =>
      height == null ? '' : '${height}p${(fps ?? 0) > 30 ? fps : ''}';

  int? get bytes {
    final parts = [?video, ?audio];
    if (parts.any((s) => s.bytes == null)) return null;
    return parts.fold<int>(0, (a, s) => a + s.bytes!);
  }

  Json toJson() => {
    'height': ?height,
    'fps': ?fps,
    'video': ?video?.toJson(),
    'audio': ?audio?.toJson(),
  };

  static Quality fromJson(Object? v) => v is Map
      ? Quality(
          height: _int(v['height']),
          fps: _int(v['fps']),
          video: StreamPick.fromJson(v['video']),
          audio: StreamPick.fromJson(v['audio']),
        )
      : const Quality();
}

class VideoInfo {
  const VideoInfo({
    required this.id,
    required this.title,
    required this.channel,
    required this.channelId,
    required this.duration,
    this.start,
    this.published,
    this.wasLive = false,
    this.qualities = const [],
    this.sound,
    this.higher,
    this.subtitles,
  });

  final String id;
  final String title;
  final String channel;
  final String channelId;
  final Duration duration;

  /// When the live began, and when the video came out (UTC).
  final DateTime? start;
  final DateTime? published;
  final bool wasLive;

  /// Best first.
  final List<Quality> qualities;

  /// Sound alone; null = there is none the app can open.
  final Quality? sound;

  /// Height of the best picture that is only there in a form the app cannot
  /// open; null = nothing is missing.
  final int? higher;

  /// `srt` | `vtt`: Vietnamese subtitles somebody wrote (not automatic ones).
  final String? subtitles;

  String get thumbnail => 'https://i.ytimg.com/vi/$id/mqdefault.jpg';

  /// The best one that is not above [maxHeight], else the smallest there is.
  Quality? pick(int maxHeight) =>
      qualities.where((q) => q.height! <= maxHeight).firstOrNull ??
      qualities.lastOrNull;

  Json toJson() => {
    'id': id,
    'title': title,
    'channel': channel,
    'channelId': channelId,
    'seconds': duration.inSeconds,
    'start': ?start?.toIso8601String(),
    'published': ?published?.toIso8601String(),
    'wasLive': wasLive,
    'subtitles': ?subtitles,
  };

  static VideoInfo? fromJson(Object? v) {
    if (v is! Map || v['id'] is! String) return null;
    return VideoInfo(
      id: v['id'] as String,
      title: '${v['title'] ?? ''}',
      channel: '${v['channel'] ?? ''}',
      channelId: '${v['channelId'] ?? ''}',
      duration: Duration(seconds: _int(v['seconds']) ?? 0),
      start: DateTime.tryParse('${v['start']}'),
      published: DateTime.tryParse('${v['published']}'),
      wasLive: v['wasLive'] == true,
      subtitles: _str(v['subtitles']),
    );
  }

  /// From the answer of the downloader (`yt-dlp -J`). Throws
  /// [DownloadFailure] when the video is not one to download.
  static VideoInfo parse(Json j) {
    final id = _str(j['id']);
    if (id == null) {
      throw const DownloadFailure(
        DownloadError.source,
        detail: 'no video in the answer',
        extractor: true,
      );
    }
    switch (j['live_status']) {
      case 'is_live':
        throw const DownloadFailure(DownloadError.live);
      case 'is_upcoming':
        throw const DownloadFailure(DownloadError.upcoming);
      case 'post_live':
        // It has ended, but the platform is not done with the recording.
        throw const DownloadFailure(DownloadError.live, detail: 'post_live');
    }
    switch (j['availability']) {
      case 'private':
        throw const DownloadFailure(DownloadError.private);
      case 'subscriber_only' || 'premium_only':
        throw const DownloadFailure(DownloadError.membersOnly);
      case 'needs_auth':
        throw const DownloadFailure(DownloadError.loginRequired);
    }

    final formats = [
      if (j['formats'] is List)
        for (final f in j['formats'] as List)
          if (f is Map && _str(f['format_id']) != null && f['has_drm'] != true)
            f.cast<String, Object?>(),
    ];
    String codec(Json f, String key) => _str(f[key]) ?? 'none';
    bool plain(Json f) =>
        '${f['protocol']}'.startsWith('http') &&
        !'${f['protocol']}'.contains('dash');
    int side(Json f) {
      final h = _int(f['height']) ?? 0, w = _int(f['width']) ?? h;
      return min(w, h);
    }

    StreamPick pickOf(Json f) => StreamPick(
      f['format_id']! as String,
      _int(f['filesize']) ?? _int(f['filesize_approx']),
    );
    num rank(Json f, String key) => f[key] is num ? f[key]! as num : 0;

    if (formats.any((f) => codec(f, 'vcodec') != 'none') &&
        formats.every((f) => codec(f, 'acodec') == 'none')) {
      throw const DownloadFailure(DownloadError.noAudio);
    }

    // Sound: AAC, the language of the video first, then the best.
    final sounds =
        [
          for (final f in formats)
            if (codec(f, 'vcodec') == 'none' &&
                codec(f, 'acodec').startsWith('mp4a') &&
                plain(f))
              f,
        ]..sort((a, b) {
          int drc(Json f) => '${f['format_id']}'.contains('drc') ? 1 : 0;
          for (final c in [
            rank(
              b,
              'language_preference',
            ).compareTo(rank(a, 'language_preference')),
            drc(a).compareTo(drc(b)),
            rank(b, 'abr').compareTo(rank(a, 'abr')),
          ]) {
            if (c != 0) return c;
          }
          return 0;
        });
    final sound = sounds.isEmpty ? null : pickOf(sounds.first);

    final pictures = [
      for (final f in formats)
        if (side(f) > 0 && codec(f, 'vcodec') != 'none') f,
    ];
    bool usable(Json f) =>
        codec(f, 'vcodec').startsWith('avc1') &&
        plain(f) &&
        // The sound comes from its own stream; one in the picture is second
        // best and only for videos without it.
        (sound != null
            ? codec(f, 'acodec') == 'none'
            : codec(f, 'acodec').startsWith('mp4a'));
    final best = <String, Json>{};
    for (final f in pictures.where(usable)) {
      final key = '${side(f)}@${(rank(f, 'fps') > 30)}';
      if (best[key] case final o? when rank(o, 'tbr') >= rank(f, 'tbr')) {
        continue;
      }
      best[key] = f;
    }
    final qualities =
        [
          for (final f in best.values)
            Quality(
              height: side(f),
              fps: rank(f, 'fps').round(),
              video: pickOf(f),
              audio: codec(f, 'acodec') == 'none' ? sound : null,
            ),
        ]..sort((a, b) {
          final h = b.height!.compareTo(a.height!);
          return h != 0 ? h : (b.fps ?? 0).compareTo(a.fps ?? 0);
        });
    if (qualities.isEmpty && sound == null) {
      // Nothing at all means that the streams could not be read.
      throw DownloadFailure(
        DownloadError.noFormat,
        detail: 'formats: ${formats.length}',
        extractor: pictures.isEmpty,
      );
    }
    final top = pictures.fold<int>(0, (m, f) => max(m, side(f)));
    final have = qualities.isEmpty ? 0 : qualities.first.height!;

    DateTime? time(Object? v) => switch (_int(v)) {
      final s? => DateTime.fromMillisecondsSinceEpoch(s * 1000, isUtc: true),
      null => null,
    };
    final day = RegExp(r'^(\d{4})(\d{2})(\d{2})$')
        .firstMatch('${j['upload_date']}');
    String? subtitles;
    if (j['subtitles'] case final Map<Object?, Object?> subs) {
      final key = subs.keys
          .map((k) => '$k')
          .where((k) => k == 'vi' || k.startsWith('vi-'))
          .firstOrNull;
      if (subs[key] case final List<Object?> list) {
        final kinds = {
          for (final s in list)
            if (s is Map) s['ext'],
        };
        subtitles = kinds.contains('srt')
            ? 'srt'
            : kinds.contains('vtt')
            ? 'vtt'
            : null;
      }
    }
    return VideoInfo(
      id: id,
      title: _str(j['title']) ?? id,
      channel: _str(j['channel']) ?? _str(j['uploader']) ?? '',
      channelId: _str(j['channel_id']) ?? _str(j['uploader_id']) ?? '',
      duration: Duration(seconds: _int(j['duration']) ?? 0),
      wasLive: j['live_status'] == 'was_live',
      start: time(j['release_timestamp']),
      published:
          time(j['timestamp']) ??
          (day == null
              ? null
              : DateTime.utc(
                  int.parse(day[1]!),
                  int.parse(day[2]!),
                  int.parse(day[3]!),
                )),
      qualities: qualities,
      sound: sound == null ? null : Quality(audio: sound),
      higher: top > have ? top : null,
      subtitles: subtitles,
    );
  }
}
