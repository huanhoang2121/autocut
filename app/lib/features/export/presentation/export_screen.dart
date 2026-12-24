// Export dialog (docs/02-design/screens/export.html A/B, F-023): options +
// pre-export check, then progress / cancel / encoder-fallback notice, then
// the result or a readable error, all in the same dialog.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/platform/system_shell.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/domain/timeline_model.dart';
import '../../editor/presentation/engine_error_text.dart';
import '../../music/application/music_library.dart';
import '../application/export_controller.dart';
import '../application/subclip_batch_controller.dart';
import 'export_fields.dart';
import 'subclip_export_view.dart';

class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key, required this.projectId, this.subclips});

  final String projectId;

  /// Not null: opens on the child clips (F-074 9), an id = only that one.
  final String? subclips;

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  TextEditingController? _name;
  late bool _clips = widget.subclips != null;

  ExportController get _ctrl =>
      ref.read(exportControllerProvider(widget.projectId).notifier);

  @override
  void dispose() {
    _name?.dispose();
    super.dispose();
  }

  void _close() => context.go(AppRoutes.editor(widget.projectId));

  /// Esc / ✕ / barrier: while exporting it asks to cancel instead.
  void _dismiss(ExportUi s) {
    if (ref.read(subclipBatchProvider(widget.projectId)).phase ==
        BatchPhase.running) {
      ref.read(subclipBatchProvider(widget.projectId).notifier).askCancel(true);
      return;
    }
    if (s.phase == ExportPhase.running) {
      _ctrl.askCancel(true);
    } else {
      _close();
    }
  }

  Future<void> _pickFolder(ExportUi s) =>
      ExportFolderRow.pick(context, ref, widget.projectId, s);

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    final compact = AcWindowClass.of(MediaQuery.sizeOf(context).width)
        .isCompact;
    final async = ref.watch(exportControllerProvider(widget.projectId));
    final s = async.value;

    final batch = ref.watch(subclipBatchProvider(widget.projectId));
    final count =
        ref
            .watch(editorControllerProvider(widget.projectId))
            .value
            ?.subclips
            .length ??
        0;
    final clips = _clips && count > 0;

    Widget content;
    if (s == null) {
      content = async.hasError
          ? Text(
              async.error is EngineException
                  ? engineErrorText(l, async.error! as EngineException)
                  : '${async.error}',
            )
          : const Center(
              child: Padding(
                padding: EdgeInsets.all(AcSpace.s8),
                child: CircularProgressIndicator(),
              ),
            );
    } else {
      _name ??= TextEditingController(text: s.fileStem);
      content = switch (s.phase) {
        ExportPhase.options => _options(context, s),
        ExportPhase.running => _running(context, s),
        ExportPhase.done => _done(context, s),
        ExportPhase.failed => _failed(context, s),
      };
      if (clips) {
        content = SubclipExportView(
          projectId: widget.projectId,
          ui: s,
          only: widget.subclips,
          onClose: _close,
        );
      }
      if (count > 0 &&
          s.phase == ExportPhase.options &&
          batch.phase == BatchPhase.options) {
        content = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AcSpace.s4),
            SegmentedButton<bool>(
              key: const ValueKey('export-mode'),
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: false, label: Text(l.exportWhole)),
                ButtonSegment(
                  value: true,
                  label: Text(l.exportSubclips('$count')),
                ),
              ],
              selected: {clips},
              onSelectionChanged: (v) => setState(() => _clips = v.first),
            ),
            const SizedBox(height: AcSpace.s4),
            Flexible(child: content),
          ],
        );
      }
    }

    final running =
        s?.phase == ExportPhase.running || batch.phase == BatchPhase.running;
    final body = CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (s != null) _dismiss(s);
        },
        const SingleActivator(LogicalKeyboardKey.enter): () {
          if (s == null) return;
          if (clips) {
            SubclipExportView.start(ref, widget.projectId, s);
          } else if (s.canStart) {
            _ctrl.start();
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(switch (batch) {
                    SubclipBatch(phase: BatchPhase.running, :final running)
                        when running >= 0 =>
                      l.batchTitle('${running + 1}', '${batch.items.length}'),
                    _ => running ? l.exportRunningTitle : l.exportTitle,
                  }, style: t.text.titleL),
                ),
                AcIconButton(
                  icon: Icons.close,
                  tooltip: l.cancel,
                  shortcut: 'Esc',
                  onPressed: s == null ? _close : () => _dismiss(s),
                ),
              ],
            ),
            Flexible(child: content),
          ],
        ),
      ),
    );

    final dialog = compact
        ? Dialog.fullscreen(
            backgroundColor: t.colors.surface1,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AcSpace.s5),
                child: body,
              ),
            ),
          )
        : Dialog(
            backgroundColor: t.colors.surface1,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: clips ? 760 : 640,
                maxHeight: 868,
              ),
              child: Padding(
                padding: const EdgeInsets.all(AcSpace.s7),
                child: body,
              ),
            ),
          );
    return PopScope(
      canPop: !running,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && s != null) _dismiss(s);
      },
      child: dialog,
    );
  }

  // ------------------------------------------------------------ options

  Widget _options(BuildContext context, ExportUi s) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    final planned = _ctrl.plannedPath();
    final renamed = p.basenameWithoutExtension(planned) != s.fileStem;
    final nameValid = exportFileNameValid(s.fileStem);
    final size = s.frameSize;
    final bytes = s.estimatedBytes;
    final banned = ref.watch(bannedSongsProvider);
    final timeline = ref
        .watch(editorControllerProvider(widget.projectId))
        .value
        ?.timeline;
    final bannedNames = {
      for (final track in timeline?.tracks ?? const <TimelineTrack>[])
        for (final c in track.clips)
          if (c.isMusic && banned.contains(c.fingerprint)) c.name,
    };

    final info = s.estimateError != null
        ? exportErrorText(l, s.estimateError!)
        : size == null || bytes == null
        ? l.exportEstimating
        : l.exportFileInfo(
            '${size.$1} × ${size.$2}',
            bytesText(context, bytes),
          );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          s.projectName,
          style: t.text.bodyS.copyWith(color: t.colors.text2),
        ),
        const SizedBox(height: AcSpace.s6),
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExportRow(
                  l.exportFileName,
                  TextField(
                    key: const ValueKey('export-name'),
                    controller: _name,
                    onChanged: _ctrl.setFileStem,
                    decoration: InputDecoration(
                      suffixText: '.mp4',
                      errorText: nameValid ? null : l.exportNameInvalid,
                      helperText: nameValid && renamed
                          ? l.exportNameTaken(p.basename(planned))
                          : null,
                    ),
                  ),
                ),
                ExportFolderRow(projectId: widget.projectId, ui: s),
                ExportFormatRows(
                  maxShortSide: s.caps?.maxShortSide,
                  shortSide: s.shortSide,
                  fps: s.fps,
                  quality: s.quality,
                  onShortSide: _ctrl.setShortSide,
                  onFps: _ctrl.setFps,
                  onQuality: _ctrl.setQuality,
                ),
                ExportEncoderOptions(projectId: widget.projectId, ui: s),
                const SizedBox(height: AcSpace.s4),
                Text(
                  info,
                  key: const ValueKey('export-info'),
                  style: t.text.bodyS.copyWith(
                    color: s.estimateError != null
                        ? t.colors.danger
                        : t.colors.text2,
                  ),
                ),
                const SizedBox(height: AcSpace.s6),
                Text(l.preflightTitle, style: t.text.titleS),
                const SizedBox(height: AcSpace.s2),
                if (s.offlineNames.isEmpty)
                  Text(
                    '✓ ${l.preflightOk}',
                    style: t.text.bodyS.copyWith(color: t.colors.success),
                  )
                else
                  ExportNotice(
                    key: const ValueKey('preflight-offline'),
                    color: t.colors.warning,
                    title: l.preflightOffline(
                      '${s.offlineNames.length}',
                      s.offlineNames.join(', '),
                    ),
                    body: l.preflightOfflineDetail,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Checkbox(
                          key: const ValueKey('preflight-offline-accept'),
                          value: s.offlineAccepted,
                          onChanged: (v) => _ctrl.acceptOffline(v ?? false),
                        ),
                        Text(l.preflightOfflineAccept, style: t.text.bodyS),
                      ],
                    ),
                  ),
                if (bannedNames.isNotEmpty)
                  ExportNotice(
                    key: const ValueKey('preflight-banned-music'),
                    color: t.colors.danger,
                    title: l.musicChipBanned,
                    body: l.musicExportBanned(bannedNames.join(', ')),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AcSpace.s6),
        ExportDiskText(ui: s, need: s.estimatedBytes),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            OutlinedButton(onPressed: _close, child: Text(l.cancel)),
            const SizedBox(width: AcSpace.s3),
            Tooltip(
              message: s.timelineEmpty ? l.exportEmptyTooltip : 'Enter',
              child: FilledButton(
                key: const ValueKey('export-start'),
                onPressed: s.canStart ? _ctrl.start : null,
                child: Text(l.export),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ------------------------------------------------------------ running

  String _encoderLabel(AppLocalizations l, ExportUi s) => s.fallback != null
      ? l.encoderSoftwareLabel
      : s.encoder == ExportEncoder.fast
      ? l.encoderFast
      : l.encoderQuality;

  Widget _running(BuildContext context, ExportUi s) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    if (s.cancelConfirm) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AcSpace.s4),
          Text(l.exportCancelTitle, style: t.text.titleM),
          const SizedBox(height: AcSpace.s3),
          Text(l.exportCancelBody, style: t.text.body),
          const SizedBox(height: AcSpace.s6),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                key: const ValueKey('export-continue'),
                onPressed: () => _ctrl.askCancel(false),
                child: Text(l.exportContinue),
              ),
              const SizedBox(width: AcSpace.s3),
              FilledButton(
                key: const ValueKey('export-cancel-confirm'),
                style: FilledButton.styleFrom(backgroundColor: t.colors.danger),
                onPressed: _ctrl.cancel,
                child: Text(l.exportCancelRun),
              ),
            ],
          ),
        ],
      );
    }
    final pct = (s.progress * 100).floor().clamp(0, 100);
    final fb = s.fallback;
    final status = [
      fb != null ? l.exportEncodingSoftware : l.exportEncoding,
      if (s.eta != null) l.exportEta(clockText(s.eta!)),
    ].join(' · ');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${s.projectName} · ${s.shortSide}p${s.fps} · ${_encoderLabel(l, s)}',
          style: t.text.bodyS.copyWith(color: t.colors.text2),
        ),
        const SizedBox(height: AcSpace.s5),
        if (fb != null) ...[
          ExportNotice(
            key: const ValueKey('export-fallback'),
            color: t.colors.warning,
            title: fb['stage'] == 'runtime'
                ? l.exportFallbackRuntime('${s.fallbackAtPct ?? 0}')
                : l.exportFallbackInit,
          ),
          const SizedBox(height: AcSpace.s4),
        ],
        LinearProgressIndicator(
          key: const ValueKey('export-progress'),
          value: s.progress,
          minHeight: 6,
        ),
        const SizedBox(height: AcSpace.s3),
        Row(
          children: [
            Text('$pct%', style: t.text.monoL),
            const SizedBox(width: AcSpace.s4),
            Expanded(
              child: Text(
                status,
                key: const ValueKey('export-status'),
                style: t.text.bodyS.copyWith(color: t.colors.text2),
              ),
            ),
          ],
        ),
        const SizedBox(height: AcSpace.s4),
        Text(
          l.exportLockedNote,
          style: t.text.caption.copyWith(color: t.colors.text3),
        ),
        const SizedBox(height: AcSpace.s6),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton(
            key: const ValueKey('export-cancel'),
            onPressed: () => _ctrl.askCancel(true),
            child: Text(l.exportCancelRun),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ result

  Widget _done(BuildContext context, ExportUi s) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    final r = s.result ?? const {};
    final path = (r['path'] as String?) ?? s.outputPath ?? '';
    final bytes = (r['bytes'] as num?)?.toInt() ?? 0;
    final elapsed = Duration(
      milliseconds: (r['elapsedMs'] as num?)?.toInt() ?? 0,
    );
    final shell = ref.read(systemShellProvider);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AcSpace.s4),
        Row(
          children: [
            Icon(Icons.check_circle, color: t.colors.success),
            const SizedBox(width: AcSpace.s3),
            Text(l.exportDoneTitle, style: t.text.titleM),
          ],
        ),
        const SizedBox(height: AcSpace.s3),
        Text(
          l.exportDoneInfo(
            p.basename(path),
            bytesText(context, bytes),
            elapsedText(l, elapsed),
          ),
          key: const ValueKey('export-done-info'),
          style: t.text.body,
        ),
        if (s.usedFallback) ...[
          const SizedBox(height: AcSpace.s4),
          ExportNotice(
            key: const ValueKey('export-done-fallback'),
            color: t.colors.warning,
            title: l.exportDoneFallback,
          ),
        ],
        const SizedBox(height: AcSpace.s6),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: AcSpace.s3,
          runSpacing: AcSpace.s3,
          children: [
            FilledButton.icon(
              key: const ValueKey('export-open-file'),
              onPressed: () => shell.openFile(path),
              icon: const Icon(Icons.play_arrow),
              label: Text(l.exportOpenFile),
            ),
            OutlinedButton(
              key: const ValueKey('export-open-folder'),
              onPressed: () => shell.revealInFolder(path),
              child: Text(l.exportOpenFolder),
            ),
            OutlinedButton(
              key: const ValueKey('export-back'),
              onPressed: _close,
              child: Text(l.exportBackToEdit),
            ),
          ],
        ),
      ],
    );
  }

  Widget _failed(BuildContext context, ExportUi s) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AcSpace.s4),
        Row(
          children: [
            Icon(Icons.error, color: t.colors.danger),
            const SizedBox(width: AcSpace.s3),
            Text(l.exportFailedTitle, style: t.text.titleM),
          ],
        ),
        const SizedBox(height: AcSpace.s3),
        Text(
          '${exportErrorText(l, s.error!)} ${l.exportFailedNote}',
          key: const ValueKey('export-error'),
          style: t.text.body,
        ),
        const SizedBox(height: AcSpace.s6),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: AcSpace.s3,
          children: [
            OutlinedButton(onPressed: _close, child: Text(l.closeLabel)),
            OutlinedButton(
              onPressed: () async {
                _ctrl.backToOptions();
                await _pickFolder(s);
              },
              child: Text(l.exportChangeFolder),
            ),
            FilledButton(
              key: const ValueKey('export-retry'),
              onPressed: _ctrl.backToOptions,
              child: Text(l.exportRetry),
            ),
          ],
        ),
      ],
    );
  }
}
