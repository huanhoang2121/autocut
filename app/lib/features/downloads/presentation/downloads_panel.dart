// The queue (home.html, right column; also as a dialog on narrow windows and
// from other screens).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../talkshow/application/talkshow_settings.dart';
import '../application/downloads_controller.dart';
import '../domain/download_item.dart';
import '../domain/failure.dart';
import 'download_actions.dart';
import 'download_dialogs.dart';
import 'download_text.dart';

/// Tells the bar at the bottom that a queue is on screen.
class DownloadsPanel extends ConsumerStatefulWidget {
  const DownloadsPanel({super.key, this.onLeave});

  /// Closes the dialog it is in before another screen opens.
  final VoidCallback? onLeave;

  @override
  ConsumerState<DownloadsPanel> createState() => _DownloadsPanelState();
}

class _DownloadsPanelState extends ConsumerState<DownloadsPanel> {
  late final ValueNotifier<int> _views = ref.read(downloadViewsProvider);

  bool _counted = false;

  /// Below another page it is built, but nobody sees it.
  void _count(bool on) {
    if (on == _counted) return;
    _counted = on;
    // The bar cannot change while this is being built.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _views.value += on ? 1 : -1,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _count(TickerMode.valuesOf(context).enabled);
  }

  @override
  void dispose() {
    _count(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final state = ref.watch(downloadsProvider);
    final queue = state.queue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(l.downloadsTitle, style: t.text.titleM)),
            AcIconButton(
              key: const ValueKey('dl-settings'),
              icon: Icons.tune,
              tooltip: l.dlSettings,
              onPressed: () => showDownloadSettings(context),
            ),
          ],
        ),
        if (state.outdated) ...[
          const SizedBox(height: AcSpace.s3),
          AcNoteBox(
            '${l.dlErrOutdated}. ${l.dlOutdatedHint}',
            key: const ValueKey('dl-outdated'),
            color: t.colors.danger,
          ),
          Wrap(
            children: [
              TextButton(
                key: const ValueKey('dl-outdated-copy'),
                onPressed: () => DownloadActions(context, ref).copyReport(
                  state.items
                      .where((i) => i.error == DownloadError.outdated)
                      .lastOrNull,
                ),
                child: Text(l.dlCopyReport),
              ),
              TextButton(
                key: const ValueKey('dl-outdated-retry'),
                onPressed: ref.read(downloadsProvider.notifier).retryOutdated,
                child: Text(l.retry),
              ),
            ],
          ),
        ],
        const SizedBox(height: AcSpace.s3),
        Expanded(
          child: queue.isEmpty
              ? AcEmptyState(
                  icon: Icons.download_outlined,
                  title: l.noDownloads,
                )
              : ListView.separated(
                  itemCount: queue.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: AcSpace.s5, color: t.colors.border),
                  itemBuilder: (_, i) => DownloadTile(
                    queue[i],
                    key: ValueKey('dl-${queue[i].id}'),
                    live: state.live[queue[i].id],
                    onLeave: widget.onLeave,
                  ),
                ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const ValueKey('dl-history'),
            onPressed: () => showDownloadHistory(context),
            child: Text('${l.dlHistory} (${state.history.length})'),
          ),
        ),
      ],
    );
  }
}

class VideoPicture extends StatelessWidget {
  const VideoPicture(this.url, {super.key, this.width = 72});

  final String url;
  final double width;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final empty = ColoredBox(
      color: t.colors.surface3,
      child: Icon(Icons.movie_outlined, size: 16, color: t.colors.text3),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(AcRadius.sm),
      child: SizedBox(
        width: width,
        height: width * 9 / 16,
        child: Image.network(
          url,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => empty,
          frameBuilder: (_, child, frame, _) => frame == null ? empty : child,
        ),
      ),
    );
  }
}

class DownloadTile extends ConsumerWidget {
  const DownloadTile(this.item, {super.key, this.live, this.onLeave});

  final DownloadItem item;
  final LiveNumbers? live;
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final i = item;
    final c = ref.read(downloadsProvider.notifier);
    final act = DownloadActions(context, ref);
    final bad = i.status == DownloadStatus.failed || i.error != null;
    final talkshow =
        ref.watch(talkshowDesktopProvider) &&
        ref.watch(talkshowSupportProvider) != false;

    Widget button(String key, String text, VoidCallback onPressed) =>
        OutlinedButton(
          key: ValueKey('dl-$key-${i.id}'),
          onPressed: onPressed,
          child: Text(text),
        );
    void run(AfterDownload what) => act.run(i, what, before: onLeave);

    final (after, afterText) = switch (i.after) {
      AfterDownload.thisProject when !i.handled => (i.after, l.dlActThis),
      AfterDownload.talkshow when !i.handled && talkshow => (
        i.after,
        l.dlAfterTalkshow,
      ),
      AfterDownload.thumbnail when !i.handled => (i.after, l.dlAfterThumbnail),
      AfterDownload.newProject when !i.handled => (i.after, l.dlActNew),
      _ => (AfterDownload.save, ''),
    };
    final more = <(String, String, VoidCallback)>[
      if (i.status == DownloadStatus.done) ...[
        if (after != AfterDownload.newProject)
          ('new', l.dlActNew, () => run(AfterDownload.newProject)),
        if (!i.quality.soundOnly) ...[
          if (after != AfterDownload.talkshow && talkshow)
            ('talkshow', l.dlAfterTalkshow, () => run(AfterDownload.talkshow)),
          if (after != AfterDownload.thumbnail)
            (
              'thumbnail',
              l.dlAfterThumbnail,
              () => run(AfterDownload.thumbnail),
            ),
        ],
        ('hide', l.dlHide, () => c.hide(i.id)),
        ('delete', l.dlDeleteFile, () => act.deleteFile(i)),
      ],
      if (i.status == DownloadStatus.queued)
        ('first', l.dlFirst, () => c.moveFirst(i.id)),
      if (bad) ('report', l.dlCopyReport, () => act.copyReport(i)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            VideoPicture(i.video.thumbnail),
            const SizedBox(width: AcSpace.s3),
            Expanded(
              child: Tooltip(
                message: i.video.title,
                child: Text(
                  i.video.title,
                  style: t.text.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        if (i.status.active || i.status == DownloadStatus.waitingNetwork) ...[
          const SizedBox(height: AcSpace.s3),
          LinearProgressIndicator(
            value: i.status == DownloadStatus.merging
                ? live?.merge
                : i.progress,
            minHeight: 4,
          ),
        ],
        const SizedBox(height: AcSpace.s2),
        Text(
          downloadStatusText(context, i, live),
          key: ValueKey('dl-text-${i.id}'),
          style: t.text.caption.copyWith(
            color: bad
                ? t.colors.danger
                : i.status == DownloadStatus.done
                ? t.colors.success
                : t.colors.text2,
          ),
        ),
        if (i.status == DownloadStatus.done && i.handled)
          Text(switch (i.after) {
            AfterDownload.thisProject => l.dlDoneAdded,
            AfterDownload.talkshow => l.dlDoneTalkshow,
            _ => '',
          }, style: t.text.caption.copyWith(color: t.colors.text3)),
        const SizedBox(height: AcSpace.s2),
        Wrap(
          spacing: AcSpace.s2,
          runSpacing: AcSpace.s2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (i.status == DownloadStatus.downloading ||
                i.status == DownloadStatus.queued ||
                i.status == DownloadStatus.waitingNetwork)
              button('pause', l.dlPause, () => c.pause(i.id)),
            if (i.status == DownloadStatus.paused ||
                i.status == DownloadStatus.waitingUpdate)
              button('resume', l.dlResume, () => c.resume(i.id)),
            if (i.status == DownloadStatus.failed)
              button('retry', l.retry, () => c.resume(i.id)),
            if (i.status != DownloadStatus.done)
              TextButton(
                key: ValueKey('dl-cancel-${i.id}'),
                onPressed: () => i.status == DownloadStatus.failed
                    ? c.remove(i.id)
                    : act.cancel(i),
                child: Text(
                  i.status == DownloadStatus.failed ? l.dlHide : l.cancel,
                ),
              ),
            if (i.status == DownloadStatus.done) ...[
              if (after != AfterDownload.save)
                FilledButton(
                  key: ValueKey('dl-after-${i.id}'),
                  onPressed: () => run(after),
                  child: Text(afterText),
                ),
              TextButton(
                key: ValueKey('dl-reveal-${i.id}'),
                onPressed: () => act.reveal(i),
                child: Text(l.dlOpenFolder),
              ),
            ],
            if (more.isNotEmpty)
              PopupMenuButton<int>(
                key: ValueKey('dl-more-${i.id}'),
                tooltip: l.dlMore,
                icon: Icon(
                  Icons.more_horiz,
                  size: t.iconSize,
                  color: t.colors.text2,
                ),
                onSelected: (n) => more[n].$3(),
                itemBuilder: (_) => [
                  for (final (n, m) in more.indexed)
                    PopupMenuItem(
                      key: ValueKey('dl-do-${m.$1}'),
                      value: n,
                      height: 36,
                      child: Text(m.$2),
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

/// The queue over any screen.
Future<void> showDownloads(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => Dialog(
    key: const ValueKey('downloads-dialog'),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420, maxHeight: 620),
      child: Padding(
        padding: const EdgeInsets.all(AcSpace.s5),
        child: DownloadsPanel(onLeave: () => Navigator.of(context).pop()),
      ),
    ),
  ),
);
