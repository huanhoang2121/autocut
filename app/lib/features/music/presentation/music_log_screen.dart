// "Nhạc bị cấm & nhật ký nguồn" (F-058 6-7, music.html D1, DM1-DM2, DC6): the
// songs the team knows, who banned them, and their history.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/router/app_router.dart';
import '../../../core/text/vn_fold.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../application/music_library.dart';
import '../application/music_log_io.dart';
import '../domain/music_log.dart';
import '../domain/song.dart';
import 'music_log_dialogs.dart';

/// Banned first, then lifted, then the rest; the newest change first.
List<SongRecord> sortedRecords(
  MusicLog log, {
  SongStatus? status,
  String query = '',
}) {
  final q = query.trim();
  int rank(SongRecord r) => switch (r.status) {
    SongStatus.banned => 0,
    SongStatus.unbanned => 1,
    SongStatus.normal => 2,
  };
  int at(SongRecord r) => r.changedAt?.millisecondsSinceEpoch ?? 0;
  return [
    for (final r in log.records)
      if ((status == null || r.status == status) &&
          (q.isEmpty ||
              vnContains('${r.title} ${r.artist} ${r.sourceName}', q)))
        r,
  ]..sort((a, b) {
    final byStatus = rank(a).compareTo(rank(b));
    return byStatus != 0 ? byStatus : at(b).compareTo(at(a));
  });
}

/// Icon and word, not colour alone.
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});

  final SongStatus status;

  @override
  Widget build(BuildContext context) {
    final (icon, text, color) = statusLook(context, status);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: AcSpace.s1),
        ],
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.ac.text.caption.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

class MusicLogScreen extends ConsumerStatefulWidget {
  const MusicLogScreen({super.key, this.initial});

  /// Shown first.
  final SongRecord? initial;

  @override
  ConsumerState<MusicLogScreen> createState() => _MusicLogScreenState();
}

class _MusicLogScreenState extends ConsumerState<MusicLogScreen> {
  final _search = TextEditingController();
  SongStatus? _filter;
  late SongRecord? _picked = widget.initial;
  bool _importing = false, _exporting = false;

  @override
  void initState() {
    super.initState();
    if (widget.initial case final r?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _compact) _openPage(r);
      });
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _compact =>
      AcWindowClass.of(MediaQuery.sizeOf(context).width).isCompact;

  void _openPage(SongRecord r) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => _RecordPage(record: r)));

  Future<void> _import() async {
    setState(() => _importing = true);
    await importMusicLog(
      context,
      ref,
      onRead: () {
        if (mounted) setState(() => _importing = false);
      },
    );
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    await exportMusicLog(
      ProviderScope.containerOf(context, listen: false),
      ScaffoldMessenger.of(context),
      AppLocalizations.of(context),
    );
    if (mounted) setState(() => _exporting = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final width = MediaQuery.sizeOf(context).width;
    final compact = _compact;
    final wide = AcWindowClass.of(width).isDesktopLayout;
    final lib = ref.watch(musicLibraryProvider).value ?? MusicLibrary();
    final who = ref.watch(musicIdentityProvider).value ?? const MusicIdentity();
    final shown = sortedRecords(lib.log, status: _filter, query: _search.text);
    var picked = _picked == null ? null : lib.log.current(_picked!);
    if (wide) picked ??= shown.firstOrNull;
    final counts = {
      for (final s in SongStatus.values)
        s: lib.log.records.where((r) => r.status == s).length,
    };

    Widget action(
      String key,
      String text,
      IconData icon,
      bool busy,
      VoidCallback run,
    ) => OutlinedButton.icon(
      key: ValueKey(key),
      onPressed: _importing || _exporting ? null : run,
      style: compact
          ? OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(AcLayout.mobileTouchTarget),
            )
          : null,
      icon: busy
          ? const SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(icon, size: 16),
      label: Text(text, overflow: TextOverflow.ellipsis),
    );
    final import = action(
      'log-import',
      l.mlogImport,
      Icons.file_download_outlined,
      _importing,
      _import,
    );
    final export = action(
      'log-export',
      l.mlogExport,
      Icons.file_upload_outlined,
      _exporting,
      _export,
    );

    final list = shown.isEmpty
        ? AcEmptyState(icon: Icons.search_off, title: l.mlogNoMatch)
        : ListView.builder(
            key: const ValueKey('log-list'),
            itemCount: shown.length,
            itemBuilder: (context, i) {
              final r = shown[i];
              return compact
                  ? _PhoneRow(
                      record: r,
                      hasFile: lib.songOf(r) != null,
                      onTap: () => _openPage(r),
                    )
                  : _TableRow(
                      record: r,
                      hasFile: lib.songOf(r) != null,
                      source: wide,
                      selected: identical(r, picked),
                      onTap: () => setState(() => _picked = r),
                    );
            },
          );
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          compact
              ? '${l.mlogShared} · ${who.importedAt == null ? l.mlogNeverImported : l.mlogLastImportShort(logDateTime(who.importedAt))}'
              : who.importedAt == null
              ? l.mlogNeverImported
              : l.mlogLastImport(
                  logDateTime(who.importedAt),
                  who.importedFrom.isEmpty ? '—' : who.importedFrom,
                ),
          key: const ValueKey('log-last-import'),
          style: t.text.caption.copyWith(color: t.colors.text2),
        ),
        const SizedBox(height: AcSpace.s3),
        TextField(
          key: const ValueKey('log-search'),
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            isDense: true,
            hintText: l.mlogSearch,
            prefixIcon: const Icon(Icons.search, size: 16),
          ),
        ),
        const SizedBox(height: AcSpace.s3),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: AcSpace.s2,
            children: [
              ChoiceChip(
                key: const ValueKey('log-filter-all'),
                showCheckmark: false,
                selected: _filter == null,
                label: Text(l.mlogAll('${lib.log.records.length}')),
                onSelected: (_) => setState(() => _filter = null),
              ),
              for (final s in const [
                SongStatus.banned,
                SongStatus.unbanned,
                SongStatus.normal,
              ])
                ChoiceChip(
                  key: ValueKey('log-filter-${s.name}'),
                  showCheckmark: false,
                  avatar: switch (statusLook(context, s)) {
                    (final icon?, _, final color) => Icon(
                      icon,
                      size: 14,
                      color: color,
                    ),
                    _ => null,
                  },
                  selected: _filter == s,
                  label: Text(
                    l.mlogFilter(statusLook(context, s).$2, '${counts[s]}'),
                  ),
                  onSelected: (_) => setState(() => _filter = s),
                ),
            ],
          ),
        ),
        const SizedBox(height: AcSpace.s3),
        if (!compact) _TableHead(source: wide),
        Expanded(child: list),
        if (compact) ...[
          const SizedBox(height: AcSpace.s3),
          Row(
            spacing: AcSpace.s3,
            children: [
              Expanded(child: import),
              Expanded(child: export),
            ],
          ),
        ],
      ],
    );

    final name = who.confirmed
        ? l.mlogYou(who.name, who.device)
        : who.suggested.isEmpty
        ? '${l.mlogNoName} · ${who.device}'
        : l.mlogYouUnconfirmed(who.suggested, who.device);
    return Scaffold(
      key: const ValueKey('music-log'),
      backgroundColor: t.colors.bg,
      body: SafeArea(
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                context.pop(),
          },
          child: Focus(
            autofocus: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AcPanel(
                  border: const AcBorderSides(bottom: true),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AcSpace.s4,
                    vertical: AcSpace.s2,
                  ),
                  child: Row(
                    spacing: AcSpace.s3,
                    children: [
                      BackButton(onPressed: () => context.pop()),
                      Expanded(
                        child: Text(
                          compact ? l.mlogTitleShort : l.mlogTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.text.titleM,
                        ),
                      ),
                      if (compact)
                        PopupMenuButton<VoidCallback>(
                          key: const ValueKey('log-more'),
                          onSelected: (f) => f(),
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: _import,
                              child: Text(l.mlogImport),
                            ),
                            PopupMenuItem(
                              value: _export,
                              child: Text(l.mlogExport),
                            ),
                            PopupMenuItem(
                              key: const ValueKey('log-identity'),
                              value: () => editMusicIdentity(context, ref),
                              child: Text(l.mlogIdentityTitle),
                            ),
                          ],
                        )
                      else ...[
                        if (wide) AcChip(l.mlogShared),
                        Flexible(
                          child: TextButton(
                            key: const ValueKey('log-identity'),
                            onPressed: () => editMusicIdentity(context, ref),
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.text.bodyS.copyWith(
                                color: who.confirmed || who.suggested.isNotEmpty
                                    ? t.colors.text2
                                    : t.colors.warning,
                              ),
                            ),
                          ),
                        ),
                        import,
                        export,
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.all(
                            compact ? AcSpace.s4 : AcSpace.s5,
                          ),
                          child: main,
                        ),
                      ),
                      if (!compact && picked != null)
                        SizedBox(
                          key: const ValueKey('log-detail'),
                          width: wide ? 420 : 360,
                          child: AcPanel(
                            border: const AcBorderSides(left: true),
                            child: RecordDetail(
                              record: picked,
                              onClose: wide
                                  ? null
                                  : () => setState(() => _picked = null),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const _statusWidth = 116.0, _changeWidth = 210.0, _hereWidth = 64.0;

class _TableHead extends StatelessWidget {
  const _TableHead({required this.source});

  final bool source;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    Widget cell(String s) => Text(
      s,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: t.text.caption.copyWith(color: t.colors.text3),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AcSpace.s3,
        vertical: AcSpace.s2,
      ),
      child: Row(
        spacing: AcSpace.s3,
        children: [
          SizedBox(width: _statusWidth, child: cell(l.mlogColStatus)),
          Expanded(flex: 3, child: cell(l.mlogColSong)),
          if (source) Expanded(flex: 2, child: cell(l.mlogColSource)),
          SizedBox(width: _changeWidth, child: cell(l.mlogColChange)),
          SizedBox(width: _hereWidth, child: cell(l.mlogColHere)),
        ],
      ),
    );
  }
}

class _TableRow extends StatelessWidget {
  const _TableRow({
    required this.record,
    required this.hasFile,
    required this.source,
    required this.selected,
    required this.onTap,
  });

  final SongRecord record;
  final bool hasFile;
  final bool source;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final r = record;
    Widget text(String s, [TextStyle? style]) => Text(
      s,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style ?? t.text.bodyS,
    );
    final note = t.text.caption.copyWith(color: t.colors.text3);
    return InkWell(
      key: ValueKey('log-${r.title}'),
      onTap: onTap,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
        decoration: BoxDecoration(
          color: selected ? t.colors.accentSoft : null,
          border: Border(bottom: BorderSide(color: t.colors.border)),
        ),
        child: Row(
          spacing: AcSpace.s3,
          children: [
            SizedBox(width: _statusWidth, child: StatusBadge(r.status)),
            Expanded(
              flex: 3,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  text(r.title),
                  if (r.artist.isNotEmpty) text(r.artist, note),
                ],
              ),
            ),
            if (source)
              Expanded(
                flex: 2,
                child: text(r.sourceName.isEmpty ? '—' : r.sourceName),
              ),
            SizedBox(
              width: _changeWidth,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  text(logDateTime(r.changedAt)),
                  text(whoText(r.changedBy, r.device), note),
                ],
              ),
            ),
            SizedBox(
              width: _hereWidth,
              child: text(hasFile ? l.mlogHasFile : '—', note),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhoneRow extends StatelessWidget {
  const _PhoneRow({
    required this.record,
    required this.hasFile,
    required this.onTap,
  });

  final SongRecord record;
  final bool hasFile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final r = record;
    return InkWell(
      key: ValueKey('log-${r.title}'),
      onTap: onTap,
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: t.colors.border)),
        ),
        child: Row(
          spacing: AcSpace.s3,
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.text.body,
                  ),
                  Text(
                    [
                      if (r.artist.isNotEmpty) r.artist,
                      logDateTime(r.changedAt),
                      if (r.changedBy.isNotEmpty) r.changedBy,
                      if (hasFile) l.mlogHasFile,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.text.caption.copyWith(color: t.colors.text3),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: StatusBadge(r.status),
            ),
            Icon(Icons.chevron_right, size: 18, color: t.colors.text3),
          ],
        ),
      ),
    );
  }
}

class _RecordPage extends ConsumerWidget {
  const _RecordPage({required this.record});

  final SongRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    key: const ValueKey('log-page'),
    backgroundColor: context.ac.colors.bg,
    appBar: AppBar(title: Text(record.title, overflow: TextOverflow.ellipsis)),
    body: SafeArea(child: RecordDetail(record: record, page: true)),
  );
}

/// All that is known of one song, its history and what can be done.
class RecordDetail extends ConsumerWidget {
  const RecordDetail({
    super.key,
    required this.record,
    this.onClose,
    this.page = false,
  });

  final SongRecord record;
  final VoidCallback? onClose;
  final bool page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final lib = ref.watch(musicLibraryProvider).value ?? MusicLibrary();
    final r = lib.log.current(record) ?? record;
    final projects = r.fingerprints.isEmpty
        ? const <ProjectRef>[]
        : ref.watch(projectsUsingProvider(r.fingerprints.join('\n'))).value ??
              const <ProjectRef>[];
    final note = t.text.caption.copyWith(color: t.colors.text3);
    final latest = DateTime.now().add(kOddTimeLimit);
    Widget row(String label, Widget child) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AcSpace.s2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text(label, style: note)),
          Expanded(child: child),
        ],
      ),
    );
    Widget value(String s) => SelectableText(s, style: t.text.bodyS);
    final style = page
        ? ButtonStyle(
            minimumSize: WidgetStateProperty.all(const Size.fromHeight(48)),
          )
        : null;
    final change = r.banned
        ? FilledButton.icon(
            key: const ValueKey('record-unban'),
            style: style,
            onPressed: () => changeSongStatus(context, ref, r, ban: false),
            icon: const Icon(Icons.restart_alt, size: 16),
            label: Text(l.mlogUnban),
          )
        : OutlinedButton.icon(
            key: const ValueKey('record-ban'),
            style: style,
            onPressed: () => changeSongStatus(context, ref, r, ban: true),
            icon: const Icon(Icons.block, size: 16),
            label: Text(l.mlogBan),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AcSpace.s5),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!page) Text(r.title, style: t.text.titleM),
                        if (r.artist.isNotEmpty)
                          Text(r.artist, style: t.text.bodyS),
                        const SizedBox(height: AcSpace.s2),
                        StatusBadge(
                          r.status,
                          key: const ValueKey('record-status'),
                        ),
                      ],
                    ),
                  ),
                  if (onClose != null)
                    AcIconButton(
                      key: const ValueKey('record-close'),
                      icon: Icons.close,
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                      onPressed: onClose,
                    ),
                ],
              ),
              const SizedBox(height: AcSpace.s3),
              if (r.platform != null || r.claimedAt != null)
                row(l.mlogClaim, value(claimText(r.platform, r.claimedAt))),
              if (r.note != null) row(l.mlogNote, value(r.note!)),
              row(
                l.mlogColSource,
                value(
                  [
                    r.sourceName,
                    r.sourceUrl,
                  ].where((s) => s.isNotEmpty).join('\n').ifEmpty('—'),
                ),
              ),
              if (r.downloadedAt != null)
                row(l.mlogDownloaded, value(logDay(r.downloadedAt))),
              row(
                l.mlogHere,
                value(lib.songOf(r) == null ? l.mlogFileGone : l.mlogFileHere),
              ),
              row(
                l.mlogProjects,
                projects.isEmpty
                    ? value(l.mlogNone)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final p in projects)
                            TextButton(
                              key: ValueKey('record-project-${p.folder}'),
                              onPressed: () =>
                                  context.go(AppRoutes.editor(p.folder)),
                              child: Text(
                                p.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: AcSpace.s3),
              if (!page) ...[change, const SizedBox(height: AcSpace.s2)],
              TextButton(
                key: const ValueKey('record-edit'),
                onPressed: () =>
                    editSongSource(context, ref, r, withNote: true),
                child: Text(l.mlogEdit),
              ),
              if (r.banned) Text(l.mlogTeamNote, style: note),
              const Divider(height: AcSpace.s7),
              Text(l.mlogHistory, style: t.text.titleS),
              Text(l.mlogHistoryNote, style: note),
              const SizedBox(height: AcSpace.s3),
              if (r.history.isEmpty)
                Text(l.mlogHistoryEmpty, style: t.text.bodyS),
              for (final h in r.history.reversed)
                _HistoryEntry(h, odd: h.at?.isAfter(latest) ?? false),
            ],
          ),
        ),
        if (page)
          Padding(padding: const EdgeInsets.all(AcSpace.s4), child: change),
      ],
    );
  }
}

class _HistoryEntry extends StatelessWidget {
  const _HistoryEntry(this.change, {required this.odd});

  final LogChange change;
  final bool odd;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final h = change;
    final (_, name, color) = statusLook(context, h.status);
    final claim = claimText(h.platform, h.claimedAt);
    return Padding(
      key: const ValueKey('history-entry'),
      padding: const EdgeInsets.only(bottom: AcSpace.s4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 5, right: AcSpace.s3),
            child: Icon(Icons.circle, size: 8, color: color),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AcSpace.s3,
                  children: [
                    Text(
                      h.status == SongStatus.unbanned ? l.mlogLifted : name,
                      style: t.text.label.copyWith(color: color),
                    ),
                    Text(logDateTime(h.at, seconds: true), style: t.text.bodyS),
                    if (odd)
                      Text(
                        l.mlogCheckClock,
                        style: t.text.caption.copyWith(color: t.colors.warning),
                      ),
                  ],
                ),
                Text(
                  [
                    whoText(h.by, h.device),
                    if (claim != '—') claim,
                  ].where((s) => s.isNotEmpty).join(' · '),
                  style: t.text.caption.copyWith(color: t.colors.text2),
                ),
                if (h.reason != null)
                  Text('“${h.reason}”', style: t.text.bodyS),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Short form in the "Nhạc" panel (DC6): what is or was banned.
class MusicLogTab extends ConsumerWidget {
  const MusicLogTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final log = ref.watch(musicLibraryProvider).value?.log ?? MusicLog();
    final who = ref.watch(musicIdentityProvider).value;
    final records = [
      for (final r in sortedRecords(log))
        if (r.status != SongStatus.normal) r,
    ];
    return Column(
      key: const ValueKey('music-log-tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          who?.importedAt == null
              ? l.mlogNeverImported
              : l.mlogLastImportShort(logDateTime(who!.importedAt)),
          style: t.text.caption.copyWith(color: t.colors.text3),
        ),
        Wrap(
          children: [
            TextButton(
              key: const ValueKey('tab-import'),
              onPressed: () => importMusicLog(context, ref),
              child: Text(l.mlogImport),
            ),
            TextButton(
              key: const ValueKey('tab-export'),
              onPressed: () => exportMusicLog(
                ProviderScope.containerOf(context, listen: false),
                ScaffoldMessenger.of(context),
                l,
              ),
              child: Text(l.mlogExport),
            ),
          ],
        ),
        Expanded(
          child: ListView.builder(
            itemCount: records.length,
            itemBuilder: (context, i) => _PhoneRow(
              record: records[i],
              hasFile: false,
              onTap: () => openMusicLog(context, records[i]),
            ),
          ),
        ),
        OutlinedButton(
          key: const ValueKey('log-open-full'),
          onPressed: () => openMusicLog(context),
          child: Text(l.mlogOpenFull),
        ),
      ],
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
