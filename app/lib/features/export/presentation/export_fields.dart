// Pieces shared by the export of the whole project and of child clips.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/platform/system_shell.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/presentation/engine_error_text.dart';
import '../application/export_controller.dart';

/// Label on the left (above on phones), [child] next to it.
class ExportRow extends StatelessWidget {
  const ExportRow(this.label, this.child, {super.key});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final text = Text(
      label,
      style: t.text.label.copyWith(color: t.colors.text2),
    );
    final compact = AcWindowClass.of(MediaQuery.sizeOf(context).width)
        .isCompact;
    return Padding(
      padding: const EdgeInsets.only(bottom: AcSpace.s5),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                text,
                const SizedBox(height: AcSpace.s2),
                child,
              ],
            )
          : Row(
              children: [
                SizedBox(width: 120, child: text),
                Expanded(child: child),
              ],
            ),
    );
  }
}

Widget _segmented<T>(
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

class ExportFolderRow extends ConsumerWidget {
  const ExportFolderRow({super.key, required this.projectId, required this.ui});

  final String projectId;
  final ExportUi ui;

  static Future<void> pick(
    BuildContext context,
    WidgetRef ref,
    String projectId,
    ExportUi ui,
  ) async {
    final l = AppLocalizations.of(context);
    final ctrl = ref.read(exportControllerProvider(projectId).notifier);
    final dir = await ref
        .read(systemShellProvider)
        .pickFolder(initial: ui.folder, title: l.exportFolderPick);
    if (dir != null && context.mounted) ctrl.setFolder(dir);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return ExportRow(
      l.exportFolder,
      Row(
        children: [
          Expanded(
            child: Text(
              ui.folder,
              key: const ValueKey('export-folder'),
              overflow: TextOverflow.ellipsis,
              style: context.ac.text.body,
            ),
          ),
          const SizedBox(width: AcSpace.s3),
          OutlinedButton(
            onPressed: () => pick(context, ref, projectId, ui),
            child: Text(l.exportFolderChange),
          ),
        ],
      ),
    );
  }
}

/// Resolution, frame rate and quality.
class ExportFormatRows extends StatelessWidget {
  const ExportFormatRows({
    super.key,
    required this.maxShortSide,
    required this.shortSide,
    required this.fps,
    required this.quality,
    required this.onShortSide,
    required this.onFps,
    required this.onQuality,
  });

  final int? maxShortSide;
  final int shortSide;
  final int fps;
  final String quality;
  final ValueChanged<int> onShortSide;
  final ValueChanged<int> onFps;
  final ValueChanged<String> onQuality;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final max = maxShortSide;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExportRow(
          l.exportResolution,
          _segmented<int>(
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
                  max == null || v <= max,
                ),
            ],
            shortSide,
            onShortSide,
          ),
        ),
        ExportRow(
          l.exportFps,
          _segmented<int>(
            const ValueKey('export-fps'),
            [for (final v in exportFpsOptions) (v, '$v', true)],
            fps,
            onFps,
          ),
        ),
        ExportRow(
          l.exportQuality,
          _segmented<String>(
            const ValueKey('export-quality'),
            [
              ('low', l.qualityLow, true),
              ('recommended', l.qualityRecommended, true),
              ('high', l.qualityHigh, true),
            ],
            quality,
            onQuality,
          ),
        ),
      ],
    );
  }
}

class ExportEncoderOptions extends ConsumerWidget {
  const ExportEncoderOptions({
    super.key,
    required this.projectId,
    required this.ui,
  });

  final String projectId;
  final ExportUi ui;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    final ctrl = ref.read(exportControllerProvider(projectId).notifier);
    final caps = ui.caps;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
          selected: ui.encoder == ExportEncoder.fast,
          enabled: caps?.fast ?? false,
          onTap: () => ctrl.setEncoder(ExportEncoder.fast),
        ),
        // x264 only exists in GPL engine builds (engine-api 4.4).
        if (caps?.quality ?? false) ...[
          const SizedBox(height: AcSpace.s3),
          _EncoderOption(
            key: const ValueKey('encoder-quality'),
            title: l.encoderQuality,
            description: ui.encoderForced
                ? l.encoderAutoSelected
                : l.encoderQualityDescription,
            selected: ui.encoder == ExportEncoder.quality,
            enabled: true,
            onTap: () => ctrl.setEncoder(ExportEncoder.quality),
          ),
        ],
      ],
    );
  }
}

/// Free space on the export drive, as a warning when below 1.5 × [need].
class ExportDiskText extends StatelessWidget {
  const ExportDiskText({super.key, required this.ui, required this.need});

  final ExportUi ui;
  final int? need;

  @override
  Widget build(BuildContext context) {
    final free = ui.freeBytes, need = this.need;
    if (free == null) return const SizedBox.shrink();
    final t = context.ac;
    final l = AppLocalizations.of(context);
    final low = need != null && free < need * 1.5;
    final drive = driveOf(ui.folder);
    return Padding(
      padding: const EdgeInsets.only(bottom: AcSpace.s3),
      child: Text(
        low
            ? l.exportDiskLow(
                drive,
                bytesText(context, free),
                bytesText(context, need * 3 ~/ 2),
              )
            : l.exportDiskFree(drive, bytesText(context, free)),
        key: const ValueKey('export-disk'),
        style: t.text.caption.copyWith(
          color: low ? t.colors.warning : t.colors.text3,
        ),
      ),
    );
  }
}

/// Readable export error (F-023 8); the engine reason after "<code>:" is
/// kept in the log, not shown.
String exportErrorText(AppLocalizations l, EngineException e) =>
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

String driveOf(String folder) {
  final m = RegExp(r'^([A-Za-z]):').firstMatch(folder);
  return m != null ? m.group(1)!.toUpperCase() : p.rootPrefix(folder);
}

/// 46 MB, 1,2 GB (decimal comma in Vietnamese).
String bytesText(BuildContext context, int b) {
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

String clockText(Duration d) {
  final s = d.inSeconds;
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(sec)}' : '$m:${two(sec)}';
}

String elapsedText(AppLocalizations l, Duration d) {
  final s = d.inSeconds;
  return s < 60
      ? l.durationSeconds('${s.clamp(1, 59)}')
      : l.durationMinutes('${s ~/ 60}', '${s % 60}');
}

class ExportNotice extends StatelessWidget {
  const ExportNotice({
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
