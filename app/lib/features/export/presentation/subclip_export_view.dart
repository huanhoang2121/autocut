// "Các clip con" part of the export dialog (subclip-export.html A1, A2):
// pick clips, names and settings; progress; summary.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/platform/system_shell.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/domain/subclip.dart';
import '../../editor/domain/subclip_names.dart';
import '../../editor/presentation/subclips/subclip_widgets.dart';
import '../../media/presentation/media_panel.dart' show formatDuration;
import '../../music/application/banned_in_project.dart';
import '../application/export_controller.dart';
import '../application/subclip_batch_controller.dart';
import 'export_fields.dart';

String batchErrorText(AppLocalizations l, String code) => switch (code) {
  SubclipExportError.cancelled => l.batchCancelled,
  SubclipExportError.nameTaken => l.batchNameTaken,
  SubclipExportError.mediaOffline => l.batchMediaOffline,
  _ => exportErrorText(
    l,
    EngineException(
      AcError.values.firstWhere(
        (e) => e.wireName == code,
        orElse: () => AcError.internal,
      ),
    ),
  ),
};

class SubclipExportView extends ConsumerStatefulWidget {
  const SubclipExportView({
    super.key,
    required this.projectId,
    required this.ui,
    required this.onClose,
    this.only,
  });

  final String projectId;

  /// Folder, encoder and capabilities, shared with the whole-project export.
  final ExportUi ui;
  final String? only;
  final VoidCallback onClose;

  static bool _canStart(ExportUi ui, SubclipBatch b) =>
      b.phase == BatchPhase.options &&
      b.selected.isNotEmpty &&
      ui.caps != null &&
      (ui.encoder == ExportEncoder.fast ? ui.caps!.fast : ui.caps!.quality);

  static void start(WidgetRef ref, String projectId, ExportUi ui) {
    if (!_canStart(ui, ref.read(subclipBatchProvider(projectId)))) return;
    ref.read(subclipBatchProvider(projectId).notifier).start(ui.folder);
  }

  @override
  ConsumerState<SubclipExportView> createState() => _SubclipExportViewState();
}

class _SubclipExportViewState extends ConsumerState<SubclipExportView> {
  late final TextEditingController _template;
  late final TextEditingController _first;
  late final TextEditingController _date;
  String? _templateError;

  String get _defaultTemplate =>
      _batch.editor.hasParts ? partNameTemplate : defaultNameTemplate;
  bool _dateBad = false;

  SubclipBatchController get _batch =>
      ref.read(subclipBatchProvider(widget.projectId).notifier);
  EditorController get _editor =>
      ref.read(editorControllerProvider(widget.projectId).notifier);

  @override
  void initState() {
    super.initState();
    final h = _batch.editor.highlight;
    _template = TextEditingController(text: h.nameTemplate ?? _defaultTemplate);
    _first = TextEditingController(text: '${h.startNumber}'.padLeft(2, '0'));
    _date = TextEditingController(
      text: h.liveDate ?? liveDateOf(h.createdAt ?? DateTime.now()),
    );
    final only = widget.only;
    if (only != null && only.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _batch.select({only});
      });
    }
  }

  @override
  void dispose() {
    _template.dispose();
    _first.dispose();
    _date.dispose();
    super.dispose();
  }

  void _setTemplate(String v) {
    final l = AppLocalizations.of(context);
    final bad = checkNameTemplate(v);
    setState(
      () => _templateError = switch (bad?.$1) {
        null => null,
        NameTemplateError.unknownVariable => l.exportNameUnknown(bad!.$2),
        NameTemplateError.unclosed => l.exportNameUnclosed(bad!.$2),
        NameTemplateError.noClipName => l.exportNameNoClip,
      },
    );
    if (bad != null) return; // not saved: the last good one stays
    final t = v.trim();
    _editor.setHighlightOptions(
      nameTemplate: () => t.isEmpty || t == _defaultTemplate ? null : t,
    );
  }

  void _setDate(String v) {
    final m = RegExp(r'^(\d\d)(\d\d)(\d{4})$').firstMatch(v);
    final month = int.tryParse(m?.group(1) ?? '') ?? 0;
    final day = int.tryParse(m?.group(2) ?? '') ?? 0;
    final ok =
        v.isEmpty || (month >= 1 && month <= 12 && day >= 1 && day <= 31);
    setState(() => _dateBad = !ok);
    if (ok) _editor.setHighlightOptions(liveDate: () => v.isEmpty ? null : v);
  }

  @override
  Widget build(BuildContext context) {
    final b = ref.watch(subclipBatchProvider(widget.projectId));
    final s = ref.watch(editorControllerProvider(widget.projectId)).value;
    if (s == null) return const SizedBox.shrink();
    return switch (b.phase) {
      BatchPhase.options => _options(context, s, b),
      BatchPhase.running =>
        b.cancelConfirm ? _confirm(context) : _running(context, b),
      BatchPhase.done => _done(context, b),
    };
  }

  // ------------------------------------------------------------ options

  Widget _options(BuildContext context, EditorState s, SubclipBatch b) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    final picked = [
      for (final c in s.subclips)
        if (b.selected.contains(c.id)) c,
    ];
    final seconds = Flicks.toSeconds(
      picked.fold(0, (sum, c) => sum + c.durationFl),
    );
    final bytes = b.bytesPerSecond == null
        ? null
        : (b.bytesPerSecond! * seconds).round();
    final offline = _batch.offline(s);
    final banned = ref.watch(bannedInProjectProvider(widget.projectId));
    final example = picked
        .where((c) => c.titleText.isNotEmpty)
        .followedBy(picked)
        .firstOrNull;

    return Column(
      key: const ValueKey('subclip-export'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: AcSpace.s2,
                  runSpacing: AcSpace.s2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton(
                      key: const ValueKey('pick-needed'),
                      onPressed: _batch.pickNeeded,
                      child: Text(
                        l.exportPickNeeded(
                          '${s.subclips.where((c) => c.needsExport).length}',
                        ),
                      ),
                    ),
                    OutlinedButton(
                      key: const ValueKey('pick-all'),
                      onPressed: _batch.pickAll,
                      child: Text(l.exportPickAll('${s.subclips.length}')),
                    ),
                    OutlinedButton(
                      key: const ValueKey('pick-none'),
                      onPressed: () => _batch.select(const {}),
                      child: Text(l.exportPickNone),
                    ),
                    Text(
                      [
                        l.exportPicked(
                          '${picked.length}',
                          '${s.subclips.length}',
                          formatDuration(seconds),
                        ),
                        if (bytes != null && picked.isNotEmpty)
                          '≈ ${bytesText(context, bytes)}',
                      ].join(' · '),
                      key: const ValueKey('picked-summary'),
                      style: t.text.bodyS.copyWith(color: t.colors.text2),
                    ),
                  ],
                ),
                const SizedBox(height: AcSpace.s3),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: t.colors.border),
                      borderRadius: BorderRadius.circular(AcRadius.md),
                    ),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: s.subclips.length,
                      itemBuilder: (context, i) =>
                          _row(context, s, s.subclips[i], b),
                    ),
                  ),
                ),
                const SizedBox(height: AcSpace.s5),
                ExportRow(
                  l.exportNameTemplate,
                  TextField(
                    key: const ValueKey('export-template'),
                    controller: _template,
                    onChanged: _setTemplate,
                    decoration: InputDecoration(
                      suffixText: '.mp4',
                      errorText: _templateError,
                      helperMaxLines: 3,
                      helperText: [
                        if (example != null)
                          l.exportNameExample(
                            '${planFile(example, s, widget.ui.folder).name}'
                            '.mp4',
                          ),
                        l.exportNameTemplateHelp(
                          nameVariables.map((v) => '{$v}').join(' '),
                        ),
                      ].join('\n'),
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('export-live-date'),
                        controller: _date,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(8),
                        ],
                        onChanged: _setDate,
                        decoration: InputDecoration(
                          labelText: l.exportLiveDate,
                          errorText: _dateBad ? l.exportLiveDateBad : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: AcSpace.s5),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('export-start-number'),
                        controller: _first,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(3),
                        ],
                        onChanged: (v) {
                          final n = int.tryParse(v);
                          if (n != null && n > 0) {
                            _editor.setHighlightOptions(startNumber: n);
                          }
                        },
                        decoration: InputDecoration(
                          labelText: l.exportStartNumber,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AcSpace.s5),
                ExportFolderRow(projectId: widget.projectId, ui: widget.ui),
                ExportFormatRows(
                  maxShortSide: widget.ui.caps?.maxShortSide,
                  shortSide: b.shortSide,
                  fps: b.fps,
                  quality: b.quality,
                  onShortSide: _batch.setShortSide,
                  onFps: _batch.setFps,
                  onQuality: _batch.setQuality,
                ),
                ExportEncoderOptions(
                  projectId: widget.projectId,
                  ui: widget.ui,
                ),
                if (b.estimateError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AcSpace.s4),
                    child: Text(
                      exportErrorText(l, b.estimateError!),
                      style: t.text.bodyS.copyWith(color: t.colors.danger),
                    ),
                  ),
                if (banned.isNotEmpty) ...[
                  const SizedBox(height: AcSpace.s4),
                  ExportNotice(
                    key: const ValueKey('preflight-banned-music'),
                    color: t.colors.danger,
                    title: l.bannedInProject(bannedNames(banned)),
                  ),
                ],
                if (offline.isNotEmpty) ...[
                  const SizedBox(height: AcSpace.s4),
                  ExportNotice(
                    key: const ValueKey('subclips-offline'),
                    color: t.colors.warning,
                    title: l.exportOfflineClips(
                      offline.map((c) => c.shownCode).join(', '),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AcSpace.s5),
        ExportDiskText(ui: widget.ui, need: bytes),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            OutlinedButton(onPressed: widget.onClose, child: Text(l.cancel)),
            const SizedBox(width: AcSpace.s3),
            FilledButton(
              key: const ValueKey('subclip-export-start'),
              onPressed: SubclipExportView._canStart(widget.ui, b)
                  ? () => _batch.start(widget.ui.folder)
                  : null,
              child: Text(
                s.hasParts
                    ? l.exportNParts('${picked.length}')
                    : l.exportNClips('${picked.length}'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _row(BuildContext context, EditorState s, Subclip c, SubclipBatch b) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    final on = b.selected.contains(c.id);
    final note = t.text.caption.copyWith(color: t.colors.text3);
    final compact = AcWindowClass.of(MediaQuery.sizeOf(context).width)
        .isCompact;
    return InkWell(
      key: ValueKey('export-row-${c.id}'),
      onTap: () => _batch.toggle(c.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AcSpace.s3,
          vertical: AcSpace.s2,
        ),
        child: Row(
          children: [
            Checkbox(value: on, onChanged: (_) => _batch.toggle(c.id)),
            SizedBox(width: 48, child: SubclipCode(c)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(subclipName(l, c), style: t.text.body),
                  if (compact) SubclipStatusTag(c),
                  SubclipFlags(s.flagsOf(c)),
                  if (c.modified && on)
                    Text(
                      l.exportNewVersion(
                        '…_v${planFile(c, s, widget.ui.folder).version}.mp4',
                      ),
                      style: note,
                    ),
                  if (c.status == SubclipStatus.failed && c.error != null)
                    Text(batchErrorText(l, c.error!), style: note),
                ],
              ),
            ),
            const SizedBox(width: AcSpace.s3),
            Text(
              formatDuration(Flicks.toSeconds(c.durationFl)),
              style: t.text.monoS,
            ),
            if (!compact) ...[
              const SizedBox(width: AcSpace.s4),
              Text(
                rangeText(c.startFl, c.endFl, s.timeline.fps),
                style: t.text.monoS.copyWith(color: t.colors.text3),
              ),
              const SizedBox(width: AcSpace.s4),
              SubclipStatusTag(c),
            ],
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ running

  Widget _confirm(BuildContext context) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AcSpace.s4),
        Text(l.exportCancelTitle, style: t.text.titleM),
        const SizedBox(height: AcSpace.s3),
        Text(l.batchCancelBody, style: t.text.body),
        const SizedBox(height: AcSpace.s6),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            OutlinedButton(
              onPressed: () => _batch.askCancel(false),
              child: Text(l.exportContinue),
            ),
            const SizedBox(width: AcSpace.s3),
            FilledButton(
              key: const ValueKey('batch-cancel-confirm'),
              style: FilledButton.styleFrom(backgroundColor: t.colors.danger),
              onPressed: _batch.cancelAll,
              child: Text(l.batchCancelAll),
            ),
          ],
        ),
      ],
    );
  }

  Widget _running(BuildContext context, SubclipBatch b) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    return Column(
      key: const ValueKey('batch-running'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AcSpace.s4),
        LinearProgressIndicator(value: b.progress, minHeight: 6),
        const SizedBox(height: AcSpace.s3),
        Text(
          [
            l.batchOverall('${(b.progress * 100).floor()}'),
            if (b.eta != null) l.exportEta(clockText(b.eta!)),
          ].join(' · '),
          style: t.text.bodyS.copyWith(color: t.colors.text2),
        ),
        const SizedBox(height: AcSpace.s4),
        Flexible(child: _items(context, b, running: true)),
        const SizedBox(height: AcSpace.s4),
        Text(
          l.batchNote,
          style: t.text.caption.copyWith(color: t.colors.text3),
        ),
        const SizedBox(height: AcSpace.s5),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton(
            key: const ValueKey('batch-cancel'),
            onPressed: () => _batch.askCancel(true),
            child: Text(l.batchCancelAll),
          ),
        ),
      ],
    );
  }

  Widget _items(BuildContext context, SubclipBatch b, {bool running = false}) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    return ListView.builder(
      shrinkWrap: true,
      itemCount: b.items.length,
      itemBuilder: (context, i) {
        final x = b.items[i];
        final (sign, color, text) = switch (x.state) {
          BatchItemState.waiting => (
            '·',
            t.colors.text3,
            running ? l.batchWaiting : l.batchNotRun,
          ),
          BatchItemState.running => (
            '▸',
            t.colors.accent,
            '${(x.progress * 100).floor()}%',
          ),
          BatchItemState.done => (
            '✓',
            t.colors.success,
            '${p.basename(x.path!)} · ${bytesText(context, x.bytes)}',
          ),
          BatchItemState.skipped => ('–', t.colors.text3, l.batchSkipped),
          BatchItemState.failed => (
            '✕',
            t.colors.danger,
            batchErrorText(l, x.error!),
          ),
          BatchItemState.cancelled => ('✕', t.colors.warning, l.batchCancelled),
        };
        return Container(
          key: ValueKey('batch-item-${x.clip.id}'),
          color: x.state == BatchItemState.running ? t.colors.accentSoft : null,
          padding: const EdgeInsets.symmetric(
            horizontal: AcSpace.s3,
            vertical: AcSpace.s3,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 20,
                child: Text(sign, style: t.text.body.copyWith(color: color)),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [
                        x.clip.shownCode,
                        if (x.clip.titleText.isNotEmpty) x.clip.titleText,
                      ].join(' · '),
                      style: t.text.body,
                    ),
                    Text(text, style: t.text.caption.copyWith(color: color)),
                    if (x.fallback)
                      Text(
                        l.exportDoneFallback,
                        style: t.text.caption.copyWith(color: t.colors.warning),
                      ),
                  ],
                ),
              ),
              if (running &&
                  (x.state == BatchItemState.running ||
                      x.state == BatchItemState.waiting))
                TextButton(
                  key: ValueKey('batch-skip-${x.clip.id}'),
                  onPressed: () => _batch.cancelItem(i),
                  child: Text(
                    x.state == BatchItemState.running
                        ? l.batchSkipClip
                        : l.batchDrop,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------ summary

  Widget _done(BuildContext context, SubclipBatch b) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    final ok = b.count(BatchItemState.done);
    final bytes = b.items.fold(0, (sum, i) => sum + i.bytes);
    final file = b.items.map((i) => i.path).nonNulls.firstOrNull;
    final clean = b.retry.isEmpty;
    return Column(
      key: const ValueKey('batch-done'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AcSpace.s4),
        Text(
          l.batchDone('$ok', '${b.items.length}'),
          style: t.text.titleM.copyWith(
            color: clean ? t.colors.success : t.colors.warning,
          ),
        ),
        const SizedBox(height: AcSpace.s2),
        Text(
          [
            l.batchSummary(
              '$ok',
              '${b.count(BatchItemState.skipped)}',
              '${b.count(BatchItemState.failed)}',
              '${b.count(BatchItemState.cancelled)}',
            ),
            if (bytes > 0) bytesText(context, bytes),
            elapsedText(l, b.elapsed),
          ].join(' · '),
          key: const ValueKey('batch-summary'),
          style: t.text.bodyS.copyWith(color: t.colors.text2),
        ),
        const SizedBox(height: AcSpace.s4),
        Flexible(child: _items(context, b)),
        const SizedBox(height: AcSpace.s6),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: AcSpace.s3,
          runSpacing: AcSpace.s3,
          children: [
            OutlinedButton(
              key: const ValueKey('batch-close'),
              onPressed: widget.onClose,
              child: Text(l.closeLabel),
            ),
            if (!clean)
              OutlinedButton(
                key: const ValueKey('batch-retry'),
                onPressed: _batch.retryFailed,
                child: Text(l.batchRetry('${b.retry.length}')),
              ),
            if (file != null && (ok > 0 || b.count(BatchItemState.skipped) > 0))
              FilledButton(
                key: const ValueKey('batch-open-folder'),
                onPressed: () => ref
                    .read(systemShellProvider)
                    .revealInFolder(
                      b.items
                              .where(
                                (i) =>
                                    i.state == BatchItemState.done ||
                                    i.state == BatchItemState.skipped,
                              )
                              .first
                              .path ??
                          file,
                    ),
                child: Text(l.exportOpenFolder),
              ),
          ],
        ),
      ],
    );
  }
}
