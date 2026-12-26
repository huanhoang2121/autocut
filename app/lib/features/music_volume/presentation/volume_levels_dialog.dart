// Level tables shared by all projects (settings.html C3).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/presentation/inspector/inspector_fields.dart';
import '../application/auto_volume.dart';
import '../domain/volume_points.dart';
import 'auto_volume_actions.dart';

/// Kinds that have a row of their own in the table of a mode.
List<SceneKind> levelRows(VolumeMode m) => m == VolumeMode.voice
    ? const [SceneKind.speech, SceneKind.broll]
    : SceneKind.values;

String levelRowName(AppLocalizations l, SceneKind k, VolumeMode m) =>
    switch (k) {
      SceneKind.speech => l.avolRowSpeech,
      SceneKind.broll =>
        m == VolumeMode.voice ? l.avolRowQuiet : l.avolRowBroll,
      SceneKind.film => l.avolRowFilm,
      _ => sceneName(l, k, m),
    };

Future<void> showVolumeLevels(
  BuildContext context, {
  VolumeMode mode = VolumeMode.scenes,
}) => showDialog<void>(
  context: context,
  routeSettings: const RouteSettings(name: 'music-levels'),
  builder: (context) => _LevelsDialog(mode: mode),
);

class _LevelsDialog extends ConsumerStatefulWidget {
  const _LevelsDialog({required this.mode});

  final VolumeMode mode;

  @override
  ConsumerState<_LevelsDialog> createState() => _LevelsDialogState();
}

class _LevelsDialogState extends ConsumerState<_LevelsDialog> {
  late VolumeMode _mode = widget.mode;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final levels = ref.watch(volumeLevelsProvider)[_mode]!;
    final store = ref.read(volumeLevelsProvider.notifier);
    final speech = levels[SceneKind.speech];
    return AlertDialog(
      key: const ValueKey('avol-levels-dialog'),
      title: Text(l.avolLevelsTitle),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VolumeModeSelect(
                mode: _mode,
                onChanged: (m) => setState(() => _mode = m),
              ),
              const SizedBox(height: AcSpace.s4),
              for (final k in levelRows(_mode))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AcSpace.s1),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          levelRowName(l, k, _mode),
                          style: t.text.bodyS,
                        ),
                      ),
                      SizedBox(
                        width: 64,
                        child: Text(
                          dbText(context, levels[k]),
                          textAlign: TextAlign.right,
                          style: t.text.caption.copyWith(color: t.colors.text3),
                        ),
                      ),
                      const SizedBox(width: AcSpace.s3),
                      NumberField(
                        key: ValueKey('avol-level-${_mode.name}-${k.name}'),
                        value: levels[k],
                        text: levelText(context, levels[k]),
                        step: 0.05,
                        min: 0,
                        max: maxVolumeGain,
                        onCommit: (v) => store.setLevel(_mode, k, v),
                      ),
                    ],
                  ),
                ),
              if (speech < minSpeechLevel - 1e-9)
                Padding(
                  padding: const EdgeInsets.only(top: AcSpace.s3),
                  child: AcNoteBox(
                    l.avolLevelsLow(levelText(context, speech)),
                    key: const ValueKey('avol-level-low'),
                    color: t.colors.warning,
                  ),
                ),
              const SizedBox(height: AcSpace.s4),
              Text(
                '${l.avolLevelsNote} ${l.avolLevelsScope}',
                style: t.text.caption.copyWith(color: t.colors.text3),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('avol-levels-default'),
          onPressed: levels == VolumeLevels.defaultsOf(_mode)
              ? null
              : () => store.reset(_mode),
          child: Text(l.avolLevelsDefault),
        ),
        FilledButton(
          key: const ValueKey('avol-levels-close'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.closeLabel),
        ),
      ],
    );
  }
}

class VolumeModeSelect extends StatelessWidget {
  const VolumeModeSelect({
    super.key,
    required this.mode,
    required this.onChanged,
  });

  final VolumeMode mode;
  final ValueChanged<VolumeMode>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SegmentedButton<VolumeMode>(
      showSelectedIcon: false,
      segments: [
        ButtonSegment(
          value: VolumeMode.voice,
          label: Text(l.avolModeVoice, key: const ValueKey('avol-mode-voice')),
        ),
        ButtonSegment(
          value: VolumeMode.scenes,
          label: Text(
            l.avolModeScenes,
            key: const ValueKey('avol-mode-scenes'),
          ),
        ),
      ],
      selected: {mode},
      onSelectionChanged: onChanged == null ? null : (v) => onChanged!(v.first),
    );
  }
}
