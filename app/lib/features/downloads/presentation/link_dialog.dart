// Links in, videos out (home.html B1): what each link is, in which quality,
// what comes after, and that the team may use it.

import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/platform/system_shell.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../export/presentation/export_fields.dart'
    show bytesText, clockText, driveOf;
import '../../talkshow/application/talkshow_settings.dart';
import '../application/download_settings.dart';
import '../application/downloads_controller.dart';
import '../domain/download_item.dart';
import '../domain/failure.dart';
import '../domain/links.dart';
import '../domain/video_info.dart';
import 'download_dialogs.dart' show dayText;
import 'download_text.dart';
import 'downloads_panel.dart' show VideoPicture;

/// [text] = links that were pasted already; without any the dialog asks.
/// [project] = the open project. True when something was put in the queue.
Future<bool> showLinkDialog(
  BuildContext context, {
  String text = '',
  String? project,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _LinkDialog(text: text, project: project),
    ) ??
    false;

class _Row {
  _Row(this.link);

  final PastedLink link;
  VideoInfo? video;
  DownloadFailure? failure;
  Quality? quality;

  /// Take the file that is there already.
  bool reuse = true;
  bool wanted = true;
}

class _LinkDialog extends ConsumerStatefulWidget {
  const _LinkDialog({required this.text, this.project});

  final String text;
  final String? project;

  @override
  ConsumerState<_LinkDialog> createState() => _LinkDialogState();
}

class _LinkDialogState extends ConsumerState<_LinkDialog> {
  late final _text = TextEditingController(text: widget.text);
  List<_Row>? _rows;
  int _skipped = 0;
  bool _soundOnly = false;
  bool _subtitles = true;
  bool _confirmed = false;
  final Set<String> _mark = {};
  late AfterDownload _after = widget.project != null
      ? AfterDownload.thisProject
      : switch (ref.read(downloadSettingsProvider).after) {
          AfterDownload.thisProject => AfterDownload.newProject,
          final a => a,
        };

  /// Programs that read at the same time.
  static const _readers = 3;

  @override
  void initState() {
    super.initState();
    if (widget.text.trim().isNotEmpty) _read();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _read() {
    final (links, skipped) = parseLinks(_text.text);
    if (links.isEmpty) return;
    final rows = [for (final l in links) _Row(l)];
    setState(() {
      _rows = rows;
      _skipped = skipped;
    });
    final todo = rows.where((r) => r.link.videoId != null).iterator;
    Future<void> reader() async {
      while (mounted && todo.moveNext()) {
        await _analyze(todo.current);
      }
    }

    for (var i = 0; i < _readers; i++) {
      unawaited(reader());
    }
  }

  Future<void> _analyze(_Row r) async {
    try {
      final v = await ref
          .read(downloadsProvider.notifier)
          .analyze(r.link.videoId!);
      r
        ..video = v
        ..quality = v.pick(ref.read(downloadSettingsProvider).maxHeight);
    } on DownloadFailure catch (e) {
      r.failure = e;
    }
    if (mounted) setState(() {});
  }

  void _again(_Row r) {
    setState(() => r.failure = null);
    unawaited(_analyze(r));
  }

  /// What a row comes down to with the choices as they are.
  Quality? _qualityOf(_Row r) => _soundOnly ? r.video?.sound : r.quality;

  DownloadItem? _fileOf(_Row r) {
    final q = _qualityOf(r);
    return q == null
        ? null
        : ref.read(downloadsProvider).finished(r.video!.id, q);
  }

  bool _pending(_Row r) {
    final q = _qualityOf(r);
    return q != null && ref.read(downloadsProvider).pending(r.video!.id, q);
  }

  List<_Row> get _chosen => [
    for (final r in _rows ?? const <_Row>[])
      if (r.video != null && r.wanted && _qualityOf(r) != null && !_pending(r))
        r,
  ];

  /// Channels that are not marked, of what would really be downloaded.
  Map<String, String> get _unknown {
    final team = ref.read(downloadSettingsProvider).team;
    return {
      for (final r in _chosen)
        if (!team.containsKey(r.video!.channelId) &&
            !(r.reuse && _fileOf(r) != null))
          r.video!.channelId: r.video!.channel,
    };
  }

  void _start() {
    final settings = ref.read(downloadSettingsProvider.notifier);
    final unknown = _unknown;
    final now = DateTime.now().toIso8601String();
    final orders = [
      for (final r in _chosen)
        if (r.reuse && _fileOf(r) != null)
          DownloadOrder(
            video: r.video!,
            quality: _qualityOf(r)!,
            rights: _fileOf(r)!.rights,
            after: _after,
            project: widget.project,
            reuse: _fileOf(r),
          )
        else
          DownloadOrder(
            video: r.video!,
            quality: _qualityOf(r)!,
            rights: unknown.containsKey(r.video!.channelId) ? now : 'team',
            after: _after,
            project: widget.project,
            subtitles: _subtitles && r.video!.subtitles != null,
          ),
    ];
    settings.addTeam({
      for (final c in unknown.entries)
        if (_mark.contains(c.key) && c.key.isNotEmpty) c.key: c.value,
    });
    // The project that happens to be open is no choice to keep.
    if (_after != AfterDownload.thisProject) {
      settings.save(ref.read(downloadSettingsProvider).copyWith(after: _after));
    }
    ref.read(downloadsProvider.notifier).add(orders);
    Navigator.pop(context, true);
  }

  Widget _card(_Row r) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final small = t.text.caption.copyWith(color: t.colors.text2);
    final v = r.video;
    final id = r.link.videoId;
    if (v == null) {
      final problem = r.link.problem != null
          ? linkProblemText(l, r.link.problem!)
          : r.failure == null
          ? null
          : downloadErrorText(l, r.failure!.error);
      return Row(
        key: ValueKey('link-${id ?? r.link.text}'),
        children: [
          SizedBox(
            width: 24,
            child: problem == null
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(Icons.error_outline, size: 18, color: t.colors.danger),
          ),
          const SizedBox(width: AcSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.link.text,
                  style: t.text.bodyS,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  problem ?? l.dlReading,
                  style: problem == null
                      ? small
                      : small.copyWith(color: t.colors.danger),
                ),
              ],
            ),
          ),
          if (r.failure != null)
            TextButton(
              key: ValueKey('link-again-$id'),
              onPressed: () => _again(r),
              child: Text(l.retry),
            ),
        ],
      );
    }
    final q = _qualityOf(r);
    final file = _fileOf(r);
    final pending = _pending(r);
    final day = v.wasLive ? v.start ?? v.published : v.published;
    String size(int? b) =>
        b == null ? '' : ' · ${l.dlAbout(bytesText(context, b))}';
    return Row(
      key: ValueKey('link-$id'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_rows!.length > 1)
          Checkbox(
            key: ValueKey('link-want-$id'),
            value: r.wanted && q != null && !pending,
            onChanged: q == null || pending
                ? null
                : (x) => setState(() => r.wanted = x ?? false),
          ),
        VideoPicture(v.thumbnail, width: 128),
        const SizedBox(width: AcSpace.s4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                v.title,
                style: t.text.titleS,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                [
                  v.channel,
                  clockText(v.duration),
                  if (day != null) dayText(day),
                  if (v.wasLive) l.dlLive,
                ].join(' · '),
                style: small,
              ),
              if (ref
                  .watch(downloadSettingsProvider)
                  .team
                  .containsKey(v.channelId))
                Text(
                  l.dlTeamChannel,
                  style: small.copyWith(color: t.colors.success),
                ),
              if (_soundOnly)
                Text(
                  q == null ? l.dlErrAudio : '${l.dlSoundOnly}${size(q.bytes)}',
                  style: small,
                )
              else if (q == null)
                Text(
                  l.dlErrFormat,
                  style: small.copyWith(color: t.colors.danger),
                )
              else
                DropdownButton<Quality>(
                  key: ValueKey('link-quality-$id'),
                  value: q,
                  isDense: true,
                  items: [
                    for (final x in v.qualities)
                      DropdownMenuItem(
                        value: x,
                        child: Text(
                          '${x.label}${size(x.bytes)}',
                          style: t.text.bodyS,
                        ),
                      ),
                  ],
                  onChanged: (x) => setState(() => r.quality = x),
                ),
              if (!_soundOnly && v.higher != null)
                Text(l.dlHigher(v.higher!), style: small),
              if (pending)
                Text(
                  l.dlPending,
                  style: small.copyWith(color: t.colors.warning),
                )
              else if (file != null) ...[
                Text(
                  l.dlExists(
                    qualityText(l, file.quality),
                    dayText(file.finishedAt ?? file.createdAt),
                  ),
                  style: small,
                ),
                const SizedBox(height: AcSpace.s2),
                SegmentedButton<bool>(
                  key: ValueKey('link-reuse-$id'),
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: true, label: Text(l.dlUse)),
                    ButtonSegment(value: false, label: Text(l.dlAgain)),
                  ],
                  selected: {r.reuse},
                  onSelectionChanged: (x) => setState(() => r.reuse = x.first),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _options(List<_Row> chosen, Map<String, String> unknown) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final talkshow =
        ref.watch(talkshowDesktopProvider) &&
        ref.watch(talkshowSupportProvider) != false;
    Widget check(String key, String text, bool value, ValueChanged<bool> set) =>
        CheckboxListTile(
          key: ValueKey(key),
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: value,
          onChanged: (v) => setState(() => set(v ?? false)),
          title: Text(text, style: t.text.bodyS),
        );
    final sizes = [
      for (final r in chosen)
        if (!(r.reuse && _fileOf(r) != null)) _qualityOf(r)!.bytes ?? 0,
    ];
    final store = ref.read(downloadSettingsProvider.notifier);
    // Picture and sound are there twice while they are put together.
    final need = sizes.isEmpty
        ? 0
        : sizes.fold(0, (a, b) => a + b) + sizes.reduce(max);
    final drive = driveOf(store.folder);
    final free = ref
        .read(systemShellProvider)
        .freeBytes(drive.length == 1 ? '$drive:\\' : drive);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        check(
          'link-sound-only',
          l.dlSoundOnly,
          _soundOnly,
          (v) => _soundOnly = v,
        ),
        if (chosen.any((r) => r.video!.subtitles != null))
          check(
            'link-subtitles',
            l.dlSubtitles,
            _subtitles,
            (v) => _subtitles = v,
          ),
        const SizedBox(height: AcSpace.s3),
        Text(l.dlAfter, style: t.text.label),
        const SizedBox(height: AcSpace.s2),
        Wrap(
          spacing: AcSpace.s2,
          runSpacing: AcSpace.s2,
          children: [
            for (final (a, text) in [
              if (widget.project != null)
                (AfterDownload.thisProject, l.dlAfterThis),
              (AfterDownload.newProject, l.dlAfterNew),
              if (talkshow) (AfterDownload.talkshow, l.dlAfterTalkshow),
              (AfterDownload.thumbnail, l.dlAfterThumbnail),
              (AfterDownload.save, l.dlAfterSave),
            ])
              ChoiceChip(
                key: ValueKey('link-after-${a.name}'),
                label: Text(text),
                selected: _after == a,
                onSelected: (_) => setState(() => _after = a),
              ),
          ],
        ),
        const SizedBox(height: AcSpace.s4),
        if (unknown.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
            decoration: BoxDecoration(
              color: t.colors.warning.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(AcRadius.md),
              border: Border.all(
                color: t.colors.warning.withValues(alpha: 0.35),
              ),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  check(
                    'link-rights',
                    l.dlRights,
                    _confirmed,
                    (v) => _confirmed = v,
                  ),
                  for (final c in unknown.entries)
                    check(
                      'link-team-${c.key}',
                      l.dlMarkTeam(c.value),
                      _mark.contains(c.key),
                      (v) => v ? _mark.add(c.key) : _mark.remove(c.key),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: AcSpace.s3),
        if (free != null && free < need * 1.05)
          Text(
            l.dlLowSpace(bytesText(context, need), bytesText(context, free)),
            key: const ValueKey('link-low-space'),
            style: t.text.caption.copyWith(color: t.colors.warning),
          )
        else
          Text(
            free == null
                ? store.folder
                : l.dlFolderFree(store.folder, bytesText(context, free)),
            style: t.text.caption.copyWith(color: t.colors.text3),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    ref.watch(downloadsProvider.select((s) => s.items.length));
    final rows = _rows;
    final chosen = _chosen;
    final unknown = _unknown;
    final Widget body;
    if (!ref.watch(downloadsDesktopProvider)) {
      body = Text(l.dlPhone);
    } else if (rows == null) {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AcSpace.s3,
        children: [
          TextField(
            key: const ValueKey('link-text'),
            controller: _text,
            autofocus: true,
            minLines: 4,
            maxLines: 8,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: l.pasteLinkHint),
          ),
          Text(
            l.linkRightsNotice,
            style: t.text.caption.copyWith(color: t.colors.text3),
          ),
        ],
      );
    } else {
      body = SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_skipped > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: AcSpace.s4),
                child: AcNoteBox(
                  l.dlSkipped(_skipped),
                  key: const ValueKey('link-skipped'),
                  color: t.colors.warning,
                ),
              ),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: AcSpace.s4),
                child: _card(r),
              ),
            if (chosen.isNotEmpty) ...[
              Divider(color: t.colors.border),
              _options(chosen, unknown),
            ],
          ],
        ),
      );
    }
    return AlertDialog(
      key: const ValueKey('link-dialog'),
      title: Text(l.dlDialogTitle),
      content: SizedBox(width: 600, child: body),
      actions: [
        TextButton(
          key: const ValueKey('link-cancel'),
          onPressed: () => Navigator.pop(context, false),
          child: Text(l.cancel),
        ),
        if (ref.watch(downloadsDesktopProvider))
          if (rows == null)
            FilledButton(
              key: const ValueKey('link-analyze'),
              onPressed: _text.text.trim().isEmpty ? null : _read,
              child: Text(l.analyze),
            )
          else
            FilledButton(
              key: const ValueKey('link-start'),
              onPressed: chosen.isEmpty || (unknown.isNotEmpty && !_confirmed)
                  ? null
                  : _start,
              child: Text(l.dlStart(chosen.length)),
            ),
      ],
    );
  }
}
