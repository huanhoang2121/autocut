// Export dialog skeleton (docs/02-design/screens/export.html, F-023).
// Options are local UI state only; estimate/progress/cancel are wired to
// EngineApi in FE-9.

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/gen/app_localizations.dart';

class ExportScreen extends StatefulWidget {
  const ExportScreen({super.key, required this.projectId});

  final String projectId;

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  int _shortSide = 1080;
  int _fps = 30;
  String _quality = 'recommended';
  String _encoder = 'system';

  void _close() => context.go(AppRoutes.editor(widget.projectId));

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final mq = MediaQuery.sizeOf(context);
    final compact = AcWindowClass.of(mq.width).isCompact;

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
      List<(T, String)> options,
      T value,
      ValueChanged<T> onChanged,
    ) => SegmentedButton<T>(
      showSelectedIcon: false,
      segments: [
        for (final (v, label) in options)
          ButtonSegment<T>(value: v, label: Text(label)),
      ],
      selected: {value},
      onSelectionChanged: (s) => setState(() => onChanged(s.first)),
    );

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(l.exportTitle, style: t.text.titleL)),
            AcIconButton(
              icon: Icons.close,
              tooltip: l.cancel,
              shortcut: 'Esc',
              onPressed: _close,
            ),
          ],
        ),
        Text(
          widget.projectId,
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
                  TextFormField(initialValue: widget.projectId),
                ),
                row(
                  l.exportFolder,
                  // TODO(FE-9): folder picker (desktop) / photo library
                  // (mobile).
                  const TextField(enabled: false),
                ),
                row(
                  l.exportResolution,
                  segmented<int>(
                    const [
                      (720, '720p'),
                      (1080, '1080p'),
                      (1440, '2K'),
                      (2160, '4K'),
                    ],
                    _shortSide,
                    (v) => _shortSide = v,
                  ),
                ),
                row(
                  l.exportFps,
                  segmented<int>(
                    const [
                      (24, '24'),
                      (25, '25'),
                      (30, '30'),
                      (50, '50'),
                      (60, '60'),
                    ],
                    _fps,
                    (v) => _fps = v,
                  ),
                ),
                row(
                  l.exportQuality,
                  segmented<String>(
                    [
                      ('low', l.qualityLow),
                      ('recommended', l.qualityRecommended),
                      ('high', l.qualityHigh),
                    ],
                    _quality,
                    (v) => _quality = v,
                  ),
                ),
                Text(
                  l.exportEncoder,
                  style: t.text.label.copyWith(color: t.colors.text2),
                ),
                const SizedBox(height: AcSpace.s3),
                _EncoderOption(
                  title: l.encoderFast,
                  description: l.encoderFastDescription,
                  selected: _encoder == 'system',
                  onTap: () => setState(() => _encoder = 'system'),
                ),
                const SizedBox(height: AcSpace.s3),
                _EncoderOption(
                  title: l.encoderQuality,
                  description: l.encoderQualityDescription,
                  selected: _encoder == 'x264',
                  onTap: () => setState(() => _encoder = 'x264'),
                ),
                const SizedBox(height: AcSpace.s6),
                Text(l.preflightTitle, style: t.text.titleS),
                const SizedBox(height: AcSpace.s2),
                Text(
                  l.preflightPlaceholder,
                  style: t.text.bodyS.copyWith(color: t.colors.text3),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AcSpace.s6),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            OutlinedButton(onPressed: _close, child: Text(l.cancel)),
            const SizedBox(width: AcSpace.s3),
            // TODO(FE-9): EngineApi.startExport + progress UI.
            FilledButton(
              key: const ValueKey('export-start'),
              onPressed: null,
              child: Text(l.export),
            ),
          ],
        ),
      ],
    );

    if (compact) {
      return Dialog.fullscreen(
        backgroundColor: t.colors.surface1,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AcSpace.s5),
            child: body,
          ),
        ),
      );
    }
    return Dialog(
      backgroundColor: t.colors.surface1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 868),
        child: Padding(padding: const EdgeInsets.all(AcSpace.s7), child: body),
      ),
    );
  }
}

class _EncoderOption extends StatelessWidget {
  const _EncoderOption({
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? t.colors.accentSoft : t.colors.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AcRadius.md),
          side: BorderSide(
            color: selected ? t.colors.accent : t.colors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AcRadius.md),
          child: Padding(
            padding: const EdgeInsets.all(AcSpace.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: t.text.titleS),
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
    );
  }
}
