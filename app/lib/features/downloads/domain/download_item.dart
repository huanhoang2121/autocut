// One video in the queue or in the history (F-062 4–6). Pure code.

import 'package:flutter/foundation.dart';

import 'failure.dart';
import 'video_info.dart';

enum DownloadStatus {
  queued,
  downloading,

  /// Picture and sound are put into one file.
  merging,
  paused,

  /// Tries again by itself.
  waitingNetwork,

  /// The downloader is out of date (F-062 7).
  waitingUpdate,
  failed,
  done;

  bool get active => this == downloading || this == merging;
  bool get ended => this == failed || this == done;
}

/// What to do with the file; the choice of the last time is kept.
enum AfterDownload { newProject, thisProject, talkshow, thumbnail, save }

@immutable
class DownloadItem {
  const DownloadItem({
    required this.id,
    required this.video,
    required this.quality,
    required this.folder,
    required this.createdAt,
    required this.rights,
    this.after = AfterDownload.save,
    this.project,
    this.subtitles = false,
    this.status = DownloadStatus.queued,
    this.received = 0,
    this.path,
    this.subtitlePath,
    this.bytes,
    this.finishedAt,
    this.error,
    this.detail = '',
    this.handled = false,
    this.hidden = false,
  });

  final String id;
  final VideoInfo video;
  final Quality quality;

  /// Download folder at the time it was asked for.
  final String folder;
  final DateTime createdAt;

  /// `team` = the channel is one of the team; else when the user confirmed
  /// the right to use the video (F-062 2).
  final String rights;
  final AfterDownload after;

  /// Folder of the project for [AfterDownload.thisProject].
  final String? project;
  final bool subtitles;
  final DownloadStatus status;

  /// Bytes on disk so far.
  final int received;
  final String? path;
  final String? subtitlePath;
  final int? bytes;
  final DateTime? finishedAt;
  final DownloadError? error;
  final String detail;

  /// [after] was done.
  final bool handled;

  /// Taken off the queue by the user; the history still has it.
  final bool hidden;

  double? get progress {
    final all = quality.bytes;
    return all == null || all <= 0 ? null : (received / all).clamp(0.0, 1.0);
  }

  DownloadItem copyWith({
    Quality? quality,
    DownloadStatus? status,
    int? received,
    String? Function()? path,
    String? subtitlePath,
    int? bytes,
    DateTime? finishedAt,
    DownloadError? Function()? error,
    String? detail,
    bool? handled,
    bool? hidden,
  }) => DownloadItem(
    id: id,
    video: video,
    quality: quality ?? this.quality,
    folder: folder,
    createdAt: createdAt,
    rights: rights,
    after: after,
    project: project,
    subtitles: subtitles,
    status: status ?? this.status,
    received: received ?? this.received,
    path: path == null ? this.path : path(),
    subtitlePath: subtitlePath ?? this.subtitlePath,
    bytes: bytes ?? this.bytes,
    finishedAt: finishedAt ?? this.finishedAt,
    error: error == null ? this.error : error(),
    detail: detail ?? this.detail,
    handled: handled ?? this.handled,
    hidden: hidden ?? this.hidden,
  );

  Json toJson() => {
    'id': id,
    'video': video.toJson(),
    'quality': quality.toJson(),
    'folder': folder,
    'createdAt': createdAt.toIso8601String(),
    'rights': rights,
    'after': after.name,
    'project': ?project,
    'subtitles': subtitles,
    'status': status.name,
    'received': received,
    'path': ?path,
    'subtitlePath': ?subtitlePath,
    'bytes': ?bytes,
    'finishedAt': ?finishedAt?.toIso8601String(),
    'error': ?error?.name,
    if (detail.isNotEmpty) 'detail': detail,
    'handled': handled,
    'hidden': hidden,
  };

  /// Null when it cannot be read. What was going on when the app ended is
  /// paused now.
  static DownloadItem? fromJson(Object? v) {
    if (v is! Map) return null;
    final video = VideoInfo.fromJson(v['video']);
    final created = DateTime.tryParse('${v['createdAt']}');
    if (video == null ||
        created == null ||
        v['id'] is! String ||
        v['folder'] is! String) {
      return null;
    }
    final status =
        DownloadStatus.values.asNameMap()[v['status']] ?? DownloadStatus.paused;
    return DownloadItem(
      id: v['id'] as String,
      video: video,
      quality: Quality.fromJson(v['quality']),
      folder: v['folder'] as String,
      createdAt: created,
      rights: '${v['rights'] ?? ''}',
      after: AfterDownload.values.asNameMap()[v['after']] ?? AfterDownload.save,
      project: v['project'] as String?,
      subtitles: v['subtitles'] == true,
      status: status.ended || status == DownloadStatus.waitingUpdate
          ? status
          : DownloadStatus.paused,
      received: v['received'] is int ? v['received'] as int : 0,
      path: v['path'] as String?,
      subtitlePath: v['subtitlePath'] as String?,
      bytes: v['bytes'] as int?,
      finishedAt: DateTime.tryParse('${v['finishedAt']}'),
      error: DownloadError.values.asNameMap()[v['error']],
      detail: '${v['detail'] ?? ''}',
      handled: v['handled'] == true,
      hidden: v['hidden'] == true,
    );
  }
}
