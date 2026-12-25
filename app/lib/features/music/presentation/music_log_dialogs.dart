// Dialogs and messages around the list of banned songs (F-058 6-7,
// music.html DC1-DC5, DM3): ban, lift, names, read and write the file.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../application/audition_controller.dart';
import '../application/music_library.dart';
import '../application/music_log_io.dart';
import '../domain/music_log.dart';

/// Vietnam time, whatever the machine is set to.
String logDateTime(DateTime? at, {bool seconds = false}) {
  if (at == null) return '—';
  final t = at.toUtc().add(const Duration(hours: 7));
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.day)}/${two(t.month)}/${t.year} '
      '${two(t.hour)}:${two(t.minute)}${seconds ? ':${two(t.second)}' : ''}';
}

/// `YYYY-MM-DD` as day/month/year.
String logDay(String? day) => day?.split('-').reversed.join('/') ?? '';

String whoText(String by, String device) =>
    [by, device].where((s) => s.isNotEmpty).join(' · ');

String claimText(String? platform, String? claimedAt) {
  final s = [?platform, if (claimedAt != null) logDay(claimedAt)].join(' · ');
  return s.isEmpty ? '—' : s;
}

(IconData?, String, Color) statusLook(BuildContext context, SongStatus status) {
  final l = AppLocalizations.of(context);
  final c = context.ac.colors;
  return switch (status) {
    SongStatus.banned => (Icons.block, l.mlogBanned, c.danger),
    SongStatus.unbanned => (Icons.restart_alt, l.mlogUnbanned, c.success),
    SongStatus.normal => (null, l.mlogNormal, c.text3),
  };
}

/// Opens the full list, on [record] if given.
void openMusicLog(BuildContext context, [SongRecord? record]) =>
    context.push(AppRoutes.musicLog, extra: record);

/// A banned song is about to come back. True = add it anyway, which is only
/// offered when just the name is the same.
Future<bool> askBannedSong(
  BuildContext context,
  WidgetRef ref,
  SongRecord record,
  String file, {
  required bool sameSound,
}) async {
  if (!context.mounted) return false;
  final answer = await showDialog<String>(
    context: context,
    builder: (context) {
      final l = AppLocalizations.of(context);
      void pop(String? v) => Navigator.of(context).pop(v);
      return AlertDialog(
        key: const ValueKey('banned-song'),
        title: Text(l.mlogBlockedTitle),
        content: Text(
          '${l.mlogBlockedBody(file, record.fullName, claimText(record.platform, record.claimedAt))}\n\n'
          '${sameSound ? l.mlogBlockedSame : l.mlogBlockedName}',
        ),
        actions: [
          TextButton(
            key: const ValueKey('banned-history'),
            onPressed: () => pop('history'),
            child: Text(l.mlogShowHistory),
          ),
          if (!sameSound)
            TextButton(
              key: const ValueKey('banned-add'),
              onPressed: () => pop('add'),
              child: Text(l.mlogAddAnyway),
            ),
          FilledButton(
            key: const ValueKey('banned-skip'),
            autofocus: true,
            onPressed: () => pop(null),
            child: Text(l.mlogDoNotAdd),
          ),
        ],
      );
    },
  );
  if (answer == 'history' && context.mounted) openMusicLog(context, record);
  return answer == 'add';
}

/// Bans [record] or lifts its ban after asking. True when it was done.
Future<bool> changeSongStatus(
  BuildContext context,
  WidgetRef ref,
  SongRecord record, {
  required bool ban,
}) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final done = await showDialog<bool>(
    context: context,
    builder: (_) => _StatusDialog(record: record, ban: ban),
  );
  if (done != true) return false;
  if (messenger.mounted) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('log-changed'),
          content: Text(
            ban ? l.mlogBanDone(record.title) : l.mlogUnbanDone(record.title),
          ),
          action: SnackBarAction(
            label: l.mlogExport,
            onPressed: () => exportMusicLog(container, messenger, l),
          ),
        ),
      );
  }
  return true;
}

class _StatusDialog extends ConsumerStatefulWidget {
  const _StatusDialog({required this.record, required this.ban});

  final SongRecord record;
  final bool ban;

  @override
  ConsumerState<_StatusDialog> createState() => _StatusDialogState();
}

class _StatusDialogState extends ConsumerState<_StatusDialog> {
  static const _platforms = ['YouTube', 'TikTok', 'Facebook'];

  TextEditingController? _name;
  final _reason = TextEditingController();
  String? _platform;
  DateTime _day = DateTime.now();
  bool _busy = false;

  @override
  void dispose() {
    _name?.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _go(MusicIdentity who) async {
    if (_busy) return;
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final library = ref.read(musicLibraryProvider.notifier);
    final identity = ref.read(musicIdentityProvider.notifier);
    final by = who.confirmed ? who.name : _name!.text.trim();
    if (widget.ban) {
      // Its file is about to go.
      final playing = ref
          .read(musicLibraryProvider)
          .value
          ?.songOf(widget.record);
      if (playing != null && ref.read(auditionProvider) == playing.id) {
        ref.read(auditionProvider.notifier).stop();
      }
    }
    if (!who.confirmed) await identity.rename(name: by, device: who.device);
    await library.setStatus(
      widget.record,
      banned: widget.ban,
      by: by,
      device: who.device,
      platform: widget.ban ? _platform : null,
      claimedAt: widget.ban ? logDayText(_day) : null,
      reason: _reason.text.trim().cut(kNoteMax),
    );
    if (mounted) navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final r = widget.record;
    final who = ref.watch(musicIdentityProvider).value;
    if (who != null) _name ??= TextEditingController(text: who.suggested);
    final named =
        who != null &&
        (who.confirmed || MusicIdentityController.validName(_name!.text));
    final projects = widget.ban && r.fingerprints.isNotEmpty
        ? ref
                  .watch(projectsUsingProvider(r.fingerprints.join('\n')))
                  .value
                  ?.length ??
              0
        : 0;
    final last = r.history.lastWhereOrNull(
      (h) => h.status == SongStatus.banned,
    );
    final note = t.text.caption.copyWith(color: t.colors.text3);
    const gap = SizedBox(height: AcSpace.s4);

    return AlertDialog(
      key: const ValueKey('status-dialog'),
      scrollable: true,
      title: Text(
        widget.ban ? l.mlogBanTitle(r.title) : l.mlogUnbanTitle(r.title),
      ),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.ban) ...[
              Text(l.mlogPlatform, style: note),
              Wrap(
                spacing: AcSpace.s2,
                children: [
                  for (final p in _platforms)
                    ChoiceChip(
                      key: ValueKey('platform-$p'),
                      label: Text(p),
                      selected: _platform == p,
                      onSelected: (on) =>
                          setState(() => _platform = on ? p : null),
                    ),
                ],
              ),
              Row(
                children: [
                  Expanded(child: Text(l.mlogBanDate, style: note)),
                  TextButton(
                    key: const ValueKey('claim-day'),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _day,
                        firstDate: DateTime(2005),
                        lastDate: DateTime.now(),
                      );
                      if (d != null && mounted) setState(() => _day = d);
                    },
                    child: Text(logDay(logDayText(_day))),
                  ),
                ],
              ),
            ] else ...[
              Text(
                '${l.mlogClaim}: ${claimText(r.platform, r.claimedAt)}',
                style: t.text.bodyS,
              ),
              if (last != null)
                Text(
                  l.mlogLastBan(whoText(last.by, last.device)),
                  style: t.text.bodyS,
                ),
            ],
            gap,
            AcNoteBox(
              widget.ban
                  ? [
                      l.mlogBanWarning,
                      if (projects > 0) l.mlogBanProjects('$projects'),
                    ].join(' ')
                  : l.mlogUnbanWarning,
              key: const ValueKey('status-warning'),
              color: t.colors.warning,
            ),
            gap,
            if (who != null && !who.confirmed)
              TextField(
                key: const ValueKey('status-name'),
                controller: _name,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(kUserNameMax),
                ],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: l.mlogYourName,
                  helperText: named ? l.mlogYourNameFrom : null,
                  helperMaxLines: 3,
                  errorText: named ? null : l.mlogYourNameNeeded,
                ),
              )
            else if (who != null)
              Text(l.mlogSignedBy(whoText(who.name, who.device)), style: note),
            gap,
            TextField(
              key: const ValueKey('status-reason'),
              controller: _reason,
              minLines: 2,
              maxLines: 5,
              maxLength: kNoteMax,
              decoration: InputDecoration(
                labelText: widget.ban ? l.mlogNote : l.mlogReason,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const ValueKey('status-confirm'),
          onPressed: named && !_busy ? () => _go(who) : null,
          child: Text(widget.ban ? l.mlogBanAction : l.mlogUnbanAction),
        ),
      ],
    );
  }
}

/// Texts of a song, one field each; null = cancelled.
Future<List<String>?> editTexts(
  BuildContext context, {
  required String title,
  required List<({String label, String value, int max, int lines})> fields,
  bool Function(List<String>)? valid,
  String? note,
}) => showDialog<List<String>>(
  context: context,
  builder: (_) =>
      _TextsDialog(title: title, fields: fields, valid: valid, note: note),
);

class _TextsDialog extends StatefulWidget {
  const _TextsDialog({
    required this.title,
    required this.fields,
    required this.valid,
    required this.note,
  });

  final String title;
  final List<({String label, String value, int max, int lines})> fields;
  final bool Function(List<String>)? valid;
  final String? note;

  @override
  State<_TextsDialog> createState() => _TextsDialogState();
}

class _TextsDialogState extends State<_TextsDialog> {
  late final _texts = [
    for (final f in widget.fields) TextEditingController(text: f.value),
  ];

  @override
  void dispose() {
    for (final c in _texts) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final values = [for (final c in _texts) c.text];
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AcSpace.s3,
          children: [
            for (final (i, f) in widget.fields.indexed)
              TextField(
                key: ValueKey('text-$i'),
                controller: _texts[i],
                autofocus: i == 0,
                maxLength: f.max,
                minLines: f.lines,
                maxLines: f.lines,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: f.label),
              ),
            if (widget.note != null)
              Text(
                widget.note!,
                style: t.text.caption.copyWith(color: t.colors.text3),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const ValueKey('texts-save'),
          onPressed: widget.valid?.call(values) ?? true
              ? () => Navigator.of(context).pop(values)
              : null,
          child: Text(l.save),
        ),
      ],
    );
  }
}

/// Name of the user and of the machine for the changes to come.
Future<void> editMusicIdentity(BuildContext context, WidgetRef ref) async {
  final l = AppLocalizations.of(context);
  final identity = ref.read(musicIdentityProvider.notifier);
  final who = await ref.read(musicIdentityProvider.future);
  if (!context.mounted) return;
  final v = await editTexts(
    context,
    title: l.mlogIdentityTitle,
    note: l.mlogIdentityNote,
    fields: [
      (
        label: l.mlogYourName,
        value: who.confirmed ? who.name : who.suggested,
        max: kUserNameMax,
        lines: 1,
      ),
      (label: l.mlogDevice, value: who.device, max: kUserNameMax, lines: 1),
    ],
    valid: (v) => v.every(MusicIdentityController.validName),
  );
  if (v != null) await identity.rename(name: v[0], device: v[1]);
}

Future<void> editSongSource(
  BuildContext context,
  WidgetRef ref,
  SongRecord record, {
  bool withNote = false,
}) async {
  final l = AppLocalizations.of(context);
  final library = ref.read(musicLibraryProvider.notifier);
  final v = await editTexts(
    context,
    title: l.musicSourceTitle,
    fields: [
      (
        label: l.musicSourceName,
        value: record.sourceName,
        max: kNoteMax,
        lines: 1,
      ),
      (
        label: l.musicSourceUrl,
        value: record.sourceUrl,
        max: kNoteMax,
        lines: 1,
      ),
      if (withNote)
        (label: l.mlogNote, value: record.note ?? '', max: kNoteMax, lines: 3),
    ],
  );
  if (v == null) return;
  library.setSource(
    record,
    name: v[0],
    url: v[1],
    note: withNote ? v[2] : null,
  );
}

/// Writes the list where the user says.
Future<void> exportMusicLog(
  ProviderContainer container,
  ScaffoldMessengerState messenger,
  AppLocalizations l,
) async {
  final library = container.read(musicLibraryProvider.notifier);
  final io = container.read(musicLogIoProvider);
  String? text;
  try {
    final (name, bytes) = await library.exportLog();
    final to = await io.save(name, bytes);
    if (to != null) text = l.mlogExported(to.split(RegExp(r'[/\\]')).last);
  } on Exception {
    text = l.mlogErrSave;
  }
  if (text == null || !messenger.mounted) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(key: const ValueKey('log-exported'), content: Text(text)),
    );
}

/// Reads a file of the team and tells what it changed; [onRead] when the work
/// is done and only the telling is left.
Future<void> importMusicLog(
  BuildContext context,
  WidgetRef ref, {
  VoidCallback? onRead,
}) async {
  final l = AppLocalizations.of(context);
  final library = ref.read(musicLibraryProvider.notifier);
  final io = ref.read(musicLogIoProvider);
  String? error;
  LogSummary? sum;
  String name = '';
  try {
    final file = await io.open();
    if (file == null) return onRead?.call();
    name = file.name;
    sum = await library.importLog(file.bytes);
  } on LogFileException catch (e) {
    error = switch (e.problem) {
      LogFileProblem.notText => l.mlogErrText,
      LogFileProblem.noHeader => l.mlogErrHeader,
      LogFileProblem.tooNew => l.mlogErrNewer,
    };
  } on Exception {
    error = l.mlogErrRead;
  }
  onRead?.call();
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      key: ValueKey(error == null ? 'log-summary' : 'log-error'),
      scrollable: true,
      title: Text(error == null ? l.mlogSumTitle : l.mlogImport),
      content: SizedBox(
        width: 420,
        child: error != null ? Text(error) : _Summary(sum: sum!, file: name),
      ),
      actions: [
        FilledButton(
          key: const ValueKey('log-summary-done'),
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.mlogSumDone),
        ),
      ],
    ),
  );
}

class _Summary extends StatelessWidget {
  const _Summary({required this.sum, required this.file});

  final LogSummary sum;
  final String file;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final note = t.text.caption.copyWith(color: t.colors.text3);
    final bad = sum.badLines;
    Widget row(String key, String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AcSpace.s1),
      child: Row(
        children: [
          Expanded(child: Text(label, style: t.text.bodyS)),
          Flexible(
            child: Text(value, key: ValueKey('sum-$key'), style: t.text.bodyS),
          ),
        ],
      ),
    );
    Widget songs(List<SongRecord> list) => list.isEmpty
        ? const SizedBox.shrink()
        : Text(
            [
              for (final r in list.take(5)) r.fullName,
              if (list.length > 5) '…',
            ].join(', '),
            style: note,
          );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(file, style: note, overflow: TextOverflow.ellipsis),
        if (sum.nothingNew)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AcSpace.s3),
            child: Text(l.mlogSumNothing, style: t.text.titleS),
          ),
        row('added', l.mlogSumAdded, '${sum.added}'),
        row('updated', l.mlogSumUpdated, '${sum.updated}'),
        row('banned', l.mlogSumBanned, '${sum.newlyBanned.length}'),
        songs(sum.newlyBanned),
        row('unbanned', l.mlogSumUnbanned, '${sum.newlyUnbanned.length}'),
        songs(sum.newlyUnbanned),
        row('conflicts', l.mlogSumConflicts, '${sum.conflicts}'),
        row(
          'bad',
          l.mlogSumBad,
          bad.isEmpty
              ? '0'
              : l.mlogSumLines(
                  '${bad.length}',
                  '${bad.take(20).join(', ')}${bad.length > 20 ? '…' : ''}',
                ),
        ),
        if (sum.oddTimes.isNotEmpty) ...[
          const SizedBox(height: AcSpace.s3),
          AcNoteBox(
            '${l.mlogSumOdd('${sum.oddTimes.length}')}\n${[for (final r in sum.oddTimes.take(5)) '${r.title} · ${logDateTime(r.changedAt)} · ${whoText(r.changedBy, r.device)}'].join('\n')}',
            key: const ValueKey('sum-odd'),
            color: t.colors.warning,
          ),
        ],
      ],
    );
  }
}

extension _LastWhere<T> on List<T> {
  T? lastWhereOrNull(bool Function(T) test) => reversed.where(test).firstOrNull;
}
