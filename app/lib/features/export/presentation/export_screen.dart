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
import '../../editor/presentation/engine_error_text.dart';
import '../application/export_controller.dart';

class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key, required this.projectId});

  final String projectId;

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  TextEditingController? _name;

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
    if (s.phase == ExportPhase.running) {
      _ctrl.askCancel(true);
    } else {
      _close();
    }
  }

  Future<void> _pickFolder(ExportUi s) async {
    final l = AppLocalizations.of(context);
    final dir = await ref
        .read(systemShellProvider)
        .pickFolder(initial: s.folder, title: l.exportFolderPick);
    if (dir != null && mounted) _ctrl.setFolder(dir);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    final compact = AcWindowClass.of(MediaQuery.sizeOf(context).width)
        .isCompact;
    final async = ref.watch(exportControllerProvider(widget.projectId));
    final s = async.value;

    final Widget content;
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
    }

    final running = s?.phase == ExportPhase.running;
    final body = CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (s != null) _dismiss(s);
        },
        const SingleActivator(LogicalKeyboardKey.enter): () {
          if (s != null && s.canStart) _ctrl.start();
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
                  child: Text(
                    running ? l.exportRunningTitle : l.exportTitle,
                    style: t.text.titleL,
                  ),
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
              constraints: const BoxConstraints(maxWidth: 640, maxHeight: 868),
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
    final compact = AcWindowClass.of(MediaQuery.sizeOf(context).width)
        .isCompact;
    final caps = s.caps;

    Widget row(String label, Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: AcSpace.s5),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: t.text.label.copyWith(color: t.colors.text2),
                ),
                const SizedBox(height: AcSpace.s2),
                child,
              ],
            )
          : Row(
              children: [
                SizedBox(
                  width: 120,
                  child: Text(
                    label,
                    style: t.text.label.copyWith(color: t.colors.text2),
                  ),
                ),
                Expanded(child: child),
              ],
            ),
    );

    Widget segmented<T>(
      Key key,
      List<(T, String, bool)> options,
      T value,
      ValueChanged<T> onChanged,
    ) => SegmentedButton<T>(
      key: key,
      showSelectedIcon: false,
      segments: [
        for (final (v, label, enabled) in options)
          ButtonSegment<T>(value: v, label: Text(label), enabled: enabled),
      ],
      selected: {value},
      onSelectionChanged: (sel) => onChanged(sel.first),
    );

    final maxSide = caps?.maxShortSide;
    final planned = _ctrl.plannedPath();
    final renamed = p.basenameWithoutExtension(planned) != s.fileStem;
    final nameValid = exportFileNameValid(s.fileStem);
    final size = s.frameSize;
    final bytes = s.estimatedBytes;

    final info = s.estimateError != null
        ? _exportErrorText(l, s.estimateError!)
        : size == null || bytes == null
        ? l.exportEstimating
        : l.exportFileInfo('${size.$1} × ${size.$2}', _bytes(context, bytes));

    final drive = _driveOf(s.folder);
    final footer = s.freeBytes == null
        ? null
        : s.diskLow
        ? l.exportDiskLow(
            drive,
            _bytes(context, s.freeBytes!),
            _bytes(context, s.estimatedBytes! * 3 ~/ 2),
          )
        : l.exportDiskFree(drive, _bytes(context, s.freeBytes!));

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
                row(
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
                row(
                  l.exportFolder,
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.folder,
                          key: const ValueKey('export-folder'),
                          overflow: TextOverflow.ellipsis,
                          style: t.text.body,
                        ),
                      ),
                      const SizedBox(width: AcSpace.s3),
                      OutlinedButton(
                        onPressed: () => _pickFolder(s),
                        child: Text(l.exportFolderChange),
                      ),
                    ],
                  ),
                ),
                row(
                  l.exportResolution,
                  segmented<int>(
                    const ValueKey('export-resolution'),
                    [
                      for (final v in exportShortSides)
                        (
                          v,
                          switch (v) {
                            1440 => '2K',
                            2160 => '4K',
                            _ => '${v}p',
                          },
                          maxSide == null || v <= maxSide,
                        ),
                    ],
                    s.shortSide,
                    _ctrl.setShortSide,
                  ),
                ),
                row(
                  l.exportFps,
                  segmented<int>(
                    const ValueKey('export-fps'),
                    [for (final v in exportFpsOptions) (v, '$v', true)],
                    s.fps,
                    _ctrl.setFps,
                  ),
                ),
                row(
                  l.exportQuality,
                  segmented<String>(
                    const ValueKey('export-quality'),
                    [
                      ('low', l.qualityLow, true),
                      ('recommended', l.qualityRecommended, true),
                      ('high', l.qualityHigh, true),
                    ],
                    s.quality,
                    _ctrl.setQuality,
                  ),
                ),
                Text(
                  l.exportEncoder,
                  style: t.text.label.copyWith(color: t.colors.text2),
                ),
                const SizedBox(height: AcSpace.s3),
                _EncoderOption(
                  key: const ValueKey('encoder-fast'),
                  title: l.encoderFast,
                  description: caps != null && !caps.fast
                      ? l.encoderHwUnavailable
                      : l.encoderFastDescription,
                  selected: s.encoder == ExportEncoder.fast,
                  enabled: caps?.fast ?? false,
                  onTap: () => _ctrl.setEncoder(ExportEncoder.fast),
                ),
                // x264 only exists in GPL engine builds (engine-api 4.4).
                if (caps?.quality ?? false) ...[
                  const SizedBox(height: AcSpace.s3),
                  _EncoderOption(
                    key: const ValueKey('encoder-quality'),
                    title: l.encoderQuality,
                    description: s.encoderForced
                        ? l.encoderAutoSelected
                        : l.encoderQualityDescription,
                    selected: s.encoder == ExportEncoder.quality,
                    enabled: true,
                    onTap: () => _ctrl.setEncoder(ExportEncoder.quality),
                  ),
                ],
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
                  _Notice(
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
              ],
            ),
          ),
        ),
        const SizedBox(height: AcSpace.s6),
        if (footer != null) ...[
          Text(
            footer,
            key: const ValueKey('export-disk'),
            style: t.text.caption.copyWith(
              color: s.diskLow ? t.colors.warning : t.colors.text3,
            ),
          ),
          const SizedBox(height: AcSpace.s3),
        ],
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
      if (s.eta != null) l.exportEta(_clock(s.eta!)),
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
          _Notice(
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
            _bytes(context, bytes),
            _elapsed(l, elapsed),
          ),
          key: const ValueKey('export-done-info'),
          style: t.text.body,
        ),
        if (s.usedFallback) ...[
          const SizedBox(height: AcSpace.s4),
          _Notice(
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
          '${_exportErrorText(l, s.error!)} ${l.exportFailedNote}',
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

/// Readable export error (F-023 8); the engine reason after "<code>:" is
/// kept in the log, not shown.
String _exportErrorText(AppLocalizations l, EngineException e) =>
    switch (e.error) {
      AcError.diskFull => l.exportErrDiskFull,
      AcError.io => l.exportErrIo,
      AcError.encoder => l.exportErrEncoder,
      AcError.gpu => l.exportErrGpu,
      AcError.busy => l.exportErrBusy,
      AcError.unsupportedOnDevice => l.exportErrUnsupported,
      AcError.notImplemented => l.exportErrNotImplemented,
      AcError.invalidState => l.exportEmptyTooltip,
      _ => engineErrorText(l, e),
    };

String _driveOf(String folder) {
  final m = RegExp(r'^([A-Za-z]):').firstMatch(folder);
  return m != null ? m.group(1)!.toUpperCase() : p.rootPrefix(folder);
}

/// 46 MB, 1,2 GB (decimal comma in Vietnamese).
String _bytes(BuildContext context, int b) {
  final vi = Localizations.localeOf(context).languageCode == 'vi';
  String num(double v, int digits) {
    final s = v.toStringAsFixed(digits);
    return vi ? s.replaceAll('.', ',') : s;
  }

  const mb = 1000 * 1000, gb = 1000 * mb;
  if (b >= gb) return '${num(b / gb, 1)} GB';
  if (b >= 100 * mb) return '${(b / mb).round()} MB';
  return '${num(b / mb, 1)} MB';
}

String _clock(Duration d) {
  final s = d.inSeconds;
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(sec)}' : '$m:${two(sec)}';
}

String _elapsed(AppLocalizations l, Duration d) {
  final s = d.inSeconds;
  return s < 60
      ? l.durationSeconds('${s.clamp(1, 59)}')
      : l.durationMinutes('${s ~/ 60}', '${s % 60}');
}

class _Notice extends StatelessWidget {
  const _Notice({
    super.key,
    required this.color,
    required this.title,
    this.body,
    this.trailing,
  });

  final Color color;
  final String title;
  final String? body;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AcRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AcSpace.s4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.warning_amber_rounded, color: color, size: 20),
            const SizedBox(width: AcSpace.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.text.bodyS),
                  if (body != null)
                    Text(
                      body!,
                      style: t.text.caption.copyWith(color: t.colors.text2),
                    ),
                  ?trailing,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EncoderOption extends StatelessWidget {
  const _EncoderOption({
    super.key,
    required this.title,
    required this.description,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String title;
  final String description;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Semantics(
      selected: selected,
      enabled: enabled,
      button: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Material(
          color: selected && enabled ? t.colors.accentSoft : t.colors.surface2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AcRadius.md),
            side: BorderSide(
              color: selected && enabled ? t.colors.accent : t.colors.border,
              width: selected && enabled ? 2 : 1,
            ),
          ),
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(AcRadius.md),
            child: Padding(
              padding: const EdgeInsets.all(AcSpace.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: t.text.titleS.copyWith(
                      decoration: enabled ? null : TextDecoration.lineThrough,
                    ),
                  ),
                  const SizedBox(height: AcSpace.s1),
                  Text(
                    description,
                    style: t.text.bodyS.copyWith(color: t.colors.text2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
