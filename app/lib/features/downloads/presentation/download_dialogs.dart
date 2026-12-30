// History and settings of downloads (F-062 2, 3, 6).

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/platform/system_shell.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../export/presentation/export_fields.dart' show bytesText;
import '../application/download_settings.dart';
import '../application/downloads_controller.dart';
import '../domain/download_item.dart';
import '../domain/file_names.dart';
import '../domain/links.dart';
import 'download_actions.dart';
import 'download_text.dart';

String dayText(DateTime utc) =>
    DateFormat('dd/MM/yyyy').format(utc.toUtc().add(const Duration(hours: 7)));

Future<void> showDownloadHistory(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _HistoryDialog());

Future<void> showDownloadSettings(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _SettingsDialog());

class _HistoryDialog extends ConsumerWidget {
  const _HistoryDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final items = ref.watch(downloadsProvider).history;
    final act = DownloadActions(context, ref);
    final small = t.text.caption.copyWith(color: t.colors.text2);
    final at = DateFormat('dd/MM/yyyy HH:mm');
    String trace(DownloadItem i) {
      final confirmed = DateTime.tryParse(i.rights);
      final live = i.video.wasLive ? i.video.start : null;
      return [
        i.video.channel,
        if (live != null)
          l.dlTraceLive(dayText(live))
        else if (i.video.published case final d?)
          l.dlTracePublished(dayText(d)),
        if (confirmed != null)
          l.dlTraceUser(at.format(confirmed.toLocal()))
        else
          l.dlTraceTeam,
      ].join(' · ');
    }

    return AlertDialog(
      key: const ValueKey('dl-history-dialog'),
      title: Text(l.dlHistory),
      content: SizedBox(
        width: 640,
        height: 460,
        child: items.isEmpty
            ? AcEmptyState(
                icon: Icons.download_outlined,
                title: l.dlHistoryEmpty,
              )
            : ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => Divider(color: t.colors.border),
                itemBuilder: (_, n) {
                  final i = items[n];
                  return Row(
                    key: ValueKey('dl-old-${i.id}'),
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              i.video.title,
                              style: t.text.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(trace(i), style: small),
                            Text(
                              [
                                qualityText(l, i.quality),
                                bytesText(context, i.bytes ?? 0),
                                if (i.finishedAt case final d?)
                                  l.dlHistoryAt(at.format(d)),
                              ].join(' · '),
                              style: small,
                            ),
                            SelectableText(i.path ?? '', style: small),
                          ],
                        ),
                      ),
                      AcIconButton(
                        icon: Icons.link,
                        tooltip: l.dlCopyLink,
                        onPressed: () => Clipboard.setData(
                          ClipboardData(text: watchUrl(i.video.id)),
                        ),
                      ),
                      AcIconButton(
                        icon: Icons.folder_open,
                        tooltip: l.dlOpenFolder,
                        onPressed: () => act.reveal(i),
                      ),
                      AcIconButton(
                        key: ValueKey('dl-old-delete-${i.id}'),
                        icon: Icons.delete_outline,
                        tooltip: l.dlDeleteFile,
                        onPressed: () => act.deleteFile(i),
                      ),
                    ],
                  );
                },
              ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.closeLabel),
        ),
      ],
    );
  }
}

final _toolVersionProvider = FutureProvider.autoDispose<String?>(
  (ref) async => ref.watch(downloaderProvider)?.version(),
);

class _SettingsDialog extends ConsumerWidget {
  const _SettingsDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = ref.watch(downloadSettingsProvider);
    final store = ref.read(downloadSettingsProvider.notifier);
    final tool = ref.watch(_toolVersionProvider);
    Widget row(String label, Widget child) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AcSpace.s2),
      child: Row(
        children: [
          SizedBox(width: 170, child: Text(label, style: t.text.label)),
          Expanded(
            child: Align(alignment: Alignment.centerLeft, child: child),
          ),
        ],
      ),
    );
    return AlertDialog(
      key: const ValueKey('dl-settings-dialog'),
      title: Text(l.dlSettings),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              row(
                l.dlSetQuality,
                DropdownButton<int>(
                  key: const ValueKey('dl-set-quality'),
                  value: s.maxHeight,
                  items: [
                    for (final h in const [360, 480, 720, 1080])
                      DropdownMenuItem(value: h, child: Text(l.dlSetUpTo(h))),
                  ],
                  onChanged: (h) => store.save(s.copyWith(maxHeight: h)),
                ),
              ),
              row(
                l.dlSetAtOnce,
                SegmentedButton<int>(
                  key: const ValueKey('dl-set-at-once'),
                  showSelectedIcon: false,
                  segments: [
                    for (final n in const [1, 2, 3])
                      ButtonSegment(value: n, label: Text('$n')),
                  ],
                  selected: {s.atOnce},
                  onSelectionChanged: (v) =>
                      store.save(s.copyWith(atOnce: v.first)),
                ),
              ),
              row(
                l.dlSetNames,
                SegmentedButton<NameStyle>(
                  key: const ValueKey('dl-set-names'),
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: NameStyle.date,
                      label: Text(l.dlSetByDate),
                    ),
                    ButtonSegment(
                      value: NameStyle.title,
                      label: Text(l.dlSetByTitle),
                    ),
                  ],
                  selected: {s.names},
                  onSelectionChanged: (v) =>
                      store.save(s.copyWith(names: v.first)),
                ),
              ),
              row(
                l.dlSetFolder,
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        store.folder,
                        style: t.text.bodyS,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('dl-set-folder'),
                      onPressed: () async {
                        final f = await ref
                            .read(systemShellProvider)
                            .pickFolder(
                              initial: store.folder,
                              title: l.dlSetFolder,
                            );
                        if (f != null) store.save(s.copyWith(folder: f));
                      },
                      child: Text(l.dlSetChange),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AcSpace.s3),
              Text(l.dlSetTeam, style: t.text.titleS),
              const SizedBox(height: AcSpace.s2),
              if (s.team.isEmpty)
                Text(
                  l.dlSetTeamEmpty,
                  style: t.text.bodyS.copyWith(color: t.colors.text2),
                )
              else
                Wrap(
                  spacing: AcSpace.s2,
                  runSpacing: AcSpace.s2,
                  children: [
                    for (final c in s.team.entries)
                      InputChip(
                        key: ValueKey('dl-team-${c.key}'),
                        label: Text(c.value),
                        onDeleted: () => store.removeTeam(c.key),
                      ),
                  ],
                ),
              const SizedBox(height: AcSpace.s5),
              Text(
                tool.isLoading
                    ? '…'
                    : tool.value == null
                    ? l.dlNeedUpdate
                    : l.dlSetTool(tool.value!),
                style: t.text.caption.copyWith(color: t.colors.text3),
              ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.closeLabel),
        ),
      ],
    );
  }
}
