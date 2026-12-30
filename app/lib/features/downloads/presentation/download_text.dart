// Words for the states and failures of downloads (F-062 1, 7).

import 'package:material_ui/material_ui.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../export/presentation/export_fields.dart' show bytesText;
import '../application/downloads_controller.dart';
import '../domain/download_item.dart';
import '../domain/failure.dart';
import '../domain/links.dart';
import '../domain/video_info.dart';

String downloadErrorText(AppLocalizations l, DownloadError e) => switch (e) {
  DownloadError.network => l.dlErrNetwork,
  DownloadError.private => l.dlErrPrivate,
  DownloadError.membersOnly => l.dlErrMembers,
  DownloadError.ageRestricted => l.dlErrAge,
  DownloadError.loginRequired => l.dlErrLogin,
  DownloadError.unavailable => l.dlErrUnavailable,
  DownloadError.region => l.dlErrRegion,
  DownloadError.live => l.dlErrLive,
  DownloadError.upcoming => l.dlErrUpcoming,
  DownloadError.blocked => l.dlErrBlocked,
  DownloadError.noFormat => l.dlErrFormat,
  DownloadError.noAudio => l.dlErrAudio,
  DownloadError.incomplete => l.dlErrShort,
  DownloadError.diskFull => l.dlErrDisk,
  DownloadError.folder => l.dlErrFolder,
  DownloadError.toolMissing => l.dlNeedUpdate,
  DownloadError.outdated => l.dlErrOutdated,
  DownloadError.source => l.dlErrSource,
  DownloadError.merge => l.dlErrMerge,
};

String linkProblemText(AppLocalizations l, LinkProblem p) => switch (p) {
  LinkProblem.invalid => l.dlErrInvalid,
  LinkProblem.playlist => l.dlErrPlaylist,
};

String qualityText(AppLocalizations l, Quality q) =>
    q.soundOnly ? l.dlSoundOnly : q.label;

String _left(AppLocalizations l, Duration d) => l.dlLeft(
  d.inMinutes < 1
      ? l.dlLeftSeconds(d.inSeconds)
      : d.inHours < 1
      ? l.dlLeftMinutes(d.inMinutes)
      : l.dlLeftHours(d.inHours, d.inMinutes % 60),
);

/// Second line of an entry of the queue.
String downloadStatusText(
  BuildContext context,
  DownloadItem i,
  LiveNumbers? n,
) {
  final l = AppLocalizations.of(context);
  final all = i.quality.bytes;
  String amount() => [
    if (i.progress case final p?) '${(p * 100).floor()}%',
    all == null
        ? bytesText(context, i.received)
        : l.dlOf(bytesText(context, i.received), bytesText(context, all)),
  ].join(' · ');
  switch (i.status) {
    case DownloadStatus.queued:
      return i.received > 0 ? '${l.dlQueued} · ${amount()}' : l.dlQueued;
    case DownloadStatus.downloading:
      final speed = n?.speed;
      if (speed == null) {
        return i.received > 0 ? '${l.dlStarting} ${amount()}' : l.dlStarting;
      }
      return [
        amount(),
        l.dlSpeed(bytesText(context, speed.round())),
        if (all != null && speed > 1000)
          _left(l, Duration(seconds: ((all - i.received) / speed).ceil())),
      ].join(' · ');
    case DownloadStatus.merging:
      return l.dlMerging(((n?.merge ?? 0) * 100).floor());
    case DownloadStatus.waitingNetwork:
      return n?.retryAt == null
          ? l.dlWaitNetwork
          : l.dlRetrySoon(n!.attempt, 3);
    case DownloadStatus.waitingUpdate:
      return l.dlWaitUpdate;
    case DownloadStatus.paused:
      return i.error == null
          ? '${l.dlPaused} · ${amount()}'
          : downloadErrorText(l, i.error!);
    case DownloadStatus.failed:
      return downloadErrorText(l, i.error ?? DownloadError.source);
    case DownloadStatus.done:
      return [
        l.dlDone,
        bytesText(context, i.bytes ?? 0),
        qualityText(l, i.quality),
        if (i.subtitles && i.subtitlePath == null) l.dlNoSubtitles,
      ].join(' · ');
  }
}
