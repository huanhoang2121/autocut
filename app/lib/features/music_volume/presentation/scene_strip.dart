// SceneStrip (editor.html D2): the scenes above the main track. Not a track:
// nothing can be dropped on it.

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/domain/timeline_geometry.dart';
import '../application/auto_volume.dart';
import '../domain/volume_points.dart';
import 'auto_volume_actions.dart';

double sceneStripHeight({required bool mobile}) => mobile ? 30 : 28;

class SceneStrip extends ConsumerWidget {
  const SceneStrip({
    super.key,
    required this.projectId,
    required this.mode,
    required this.viewport,
    required this.width,
    required this.levels,
  });

  final String projectId;
  final VolumeMode mode;
  final TimelineViewport viewport;
  final double width;

  /// Levels to show: of the clip, else of the settings.
  final VolumeLevels levels;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final (:analysis, :searching, :progress, :picked) = ref.watch(
      autoVolumeProvider(projectId).select(
        (s) => (
          analysis: s.analysis,
          searching: s.searching,
          progress: (s.progress * 100).round(),
          picked: s.sceneFl,
        ),
      ),
    );
    final found = analysis?.mode == mode ? analysis : null;
    final style = t.text.caption.copyWith(color: t.colors.text1);
    final segments = <Widget>[
      if (found != null)
        for (final s in found.scenes)
          if (viewport.xOf(s.endFl) > 0 && viewport.xOf(s.startFl) < width)
            _segment(context, ref, l, t, s, style, picked: s.startFl == picked),
    ];
    return Container(
      key: const ValueKey('scene-strip'),
      decoration: BoxDecoration(
        color: t.colors.surface1,
        border: Border(bottom: BorderSide(color: t.colors.border)),
      ),
      clipBehavior: Clip.hardEdge,
      child: Stack(
        children: [
          ...segments,
          if (searching && found == null)
            Positioned(
              left: AcSpace.s3,
              top: 0,
              bottom: 0,
              child: Center(
                child: Text(l.avolSearching('$progress'), style: style),
              ),
            ),
        ],
      ),
    );
  }

  Widget _segment(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l,
    AcTokens t,
    Scene s,
    TextStyle style, {
    required bool picked,
  }) {
    // Long scenes keep their name in sight.
    final left = math.max(viewport.xOf(s.startFl), -2.0);
    final right = math.min(viewport.xOf(s.endFl), width + 2);
    final name = sceneName(l, s.kind, mode);
    final level = levelText(context, levels[s.kind]);
    final color = switch (s.kind) {
      SceneKind.speech => t.colors.info,
      SceneKind.broll => t.colors.text3,
      _ => t.colors.trackOverlay,
    };
    return Positioned(
      left: left,
      top: 0,
      bottom: 0,
      width: math.max(1, right - left),
      child: Semantics(
        button: true,
        selected: picked,
        label:
            '${l.avolSceneItem(name, level)}, '
            '${s.manual ? l.avolSceneManual : l.avolSceneAuto}',
        child: GestureDetector(
          key: ValueKey('scene-${s.startFl}'),
          behavior: HitTestBehavior.opaque,
          onTap: () =>
              ref.read(autoVolumeProvider(projectId).notifier).pickScene(s),
          child: Container(
            decoration: BoxDecoration(
              color: picked ? t.colors.accentSoft : t.colors.surface2,
              border: Border(
                top: BorderSide(color: color, width: 2),
                right: BorderSide(color: t.colors.bg),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: AcSpace.s2),
            alignment: Alignment.centerLeft,
            child: right - left < 16
                ? null
                : ExcludeSemantics(
                    child: Text(
                      '${s.manual ? '◤ ' : ''}$name · $level',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.clip,
                      style: style,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
