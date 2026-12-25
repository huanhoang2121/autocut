// Layers over the video (F-031, flows/F-031): quick places, order, size,
// covering the whole video, opacity, rounded corners and border.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/arrow_grid.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/design_system/widgets.dart';
import '../../../../core/engine/engine_api.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../region_layout/presentation/layout_actions.dart';
import '../../../region_layout/presentation/region_colors.dart';
import '../../application/editor_controller.dart';
import '../../domain/clip_look.dart';
import '../../domain/clip_transform.dart';
import '../../domain/timeline_model.dart';
import 'inspector_fields.dart';

String anchorName(AppLocalizations l, Anchor a) => switch (a) {
  Anchor.tl => l.anchorTopLeft,
  Anchor.t => l.anchorTop,
  Anchor.tr => l.anchorTopRight,
  Anchor.l => l.anchorLeft,
  Anchor.c => l.anchorCenter,
  Anchor.r => l.anchorRight,
  Anchor.bl => l.anchorBottomLeft,
  Anchor.b => l.anchorBottom,
  Anchor.br => l.anchorBottomRight,
};

/// The same number on every clip, else null ("—").
double? _shared(Iterable<double> values) =>
    values.every((v) => (v - values.first).abs() < 1e-6) ? values.first : null;

/// 3×3 places on the canvas; the one the layer is at is lit.
class PositionPad extends StatelessWidget {
  const PositionPad({
    super.key,
    required this.selected,
    required this.onChosen,
    this.compact = false,
  });

  final Anchor? selected;
  final ValueChanged<Anchor> onChosen;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final side = compact ? AcLayout.mobileTouchTarget : 28.0;
    return ArrowGrid(
      count: Anchor.values.length,
      columns: 3,
      cellSize: Size(side, side),
      spacing: 2,
      selected: selected?.index,
      labelOf: (i) => anchorName(l, Anchor.values[i]),
      keyOf: (i) => ValueKey('anchor-${Anchor.values[i].name}'),
      onChosen: (i) => onChosen(Anchor.values[i]),
      cell: (_, i) {
        final a = Anchor.values[i];
        return Padding(
          padding: const EdgeInsets.all(5),
          child: Align(
            alignment: Alignment(a.column - 1, a.row - 1),
            child: Container(
              width: 8,
              height: 6,
              color: a == selected ? t.colors.accent : t.colors.text3,
            ),
          ),
        );
      },
    );
  }
}

/// Opacity of all picture clips among [clips], on any track.
class OpacityRow extends ConsumerWidget {
  const OpacityRow({
    super.key,
    required this.projectId,
    required this.clips,
    this.stacked = false,
  });

  final String projectId;
  final List<TimelineClip> clips;
  final bool stacked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final ctrl = ref.read(editorControllerProvider(projectId).notifier);
    final shown = [
      for (final c in clips)
        if (c.hasVideo) c,
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    final ids = [for (final c in shown) c.id];
    final value = _shared(shown.map((c) => c.opacity));
    void set(double percent) =>
        ctrl.setOpacity(ids, percent.roundToDouble().clamp(0, 100) / 100);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SliderRow(
          name: 'opacity',
          stacked: stacked,
          label: l.opacityLabel,
          value: value == null ? null : (value * 100).roundToDouble(),
          rest: 100,
          max: 100,
          suffix: '%',
          onStart: () => ctrl.beginGesture('Opacity'),
          onChanged: set,
          onEnd: ctrl.endGesture,
        ),
        if (value == 0 && shown.any((c) => c.hasAudio && !c.muted))
          Text(
            l.opacityHidden,
            key: const ValueKey('opacity-hidden'),
            style: t.text.caption.copyWith(color: t.colors.text3),
          ),
      ],
    );
  }
}

/// Label, slider and number; the whole drag is one undo step.
class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.name,
    required this.label,
    required this.value,
    required this.max,
    required this.suffix,
    required this.onStart,
    required this.onChanged,
    required this.onEnd,
    this.min = 0,
    this.rest = 0,
    this.stacked = false,
  });

  /// Narrow column: the slider goes below its label.
  final bool stacked;

  final String name;
  final String label;

  /// Null = the clips differ.
  final double? value;
  final double min;
  final double max;

  /// Where the thumb rests while the clips differ.
  final double rest;
  final String suffix;
  final VoidCallback onStart;
  final ValueChanged<double> onChanged;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final slider = GestureSlider(
      key: ValueKey('$name-slider'),
      value: value ?? rest,
      min: min,
      max: max,
      onStart: onStart,
      onChanged: onChanged,
      onEnd: onEnd,
    );
    final field = NumberField(
      key: ValueKey('$name-field'),
      value: value,
      suffix: suffix,
      min: min,
      max: max,
      onCommit: onChanged,
    );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: context.ac.text.label)),
              field,
            ],
          ),
          SizedBox(height: 32, child: slider),
        ],
      );
    }
    return InspectorRow(
      label: label,
      child: Row(
        children: [
          Expanded(child: slider),
          field,
        ],
      ),
    );
  }
}

/// Settings only layers have, for one or several of them.
class OverlayGroup extends ConsumerWidget {
  const OverlayGroup({
    super.key,
    required this.projectId,
    required this.state,
    required this.clips,
    this.compact = false,
  });

  final String projectId;
  final EditorState state;

  /// Clips on overlay tracks, at least one.
  final List<TimelineClip> clips;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final ctrl = ref.read(editorControllerProvider(projectId).notifier);
    final timeline = state.timeline;
    final note = t.text.caption.copyWith(color: t.colors.text3);
    final warn = t.text.caption.copyWith(color: t.colors.warning);
    final single = clips.length == 1 ? clips.first : null;
    // Regions have their own place, size and frame (F-064).
    final whole = [
      for (final c in clips)
        if (c.regions.isEmpty) c,
    ];
    final ids = [for (final c in whole) c.id];

    Widget? order;
    if (single != null) {
      final layers = timeline.layersWith(single);
      final at = layers.indexWhere((c) => c.id == single.id);
      Widget button(String to, IconData icon, String tip, {String? keys}) =>
          AcIconButton(
            key: ValueKey('layer-$to'),
            icon: icon,
            tooltip: tip,
            shortcut: keys,
            onPressed: (to == 'up' || to == 'top')
                ? (at < layers.length - 1
                      ? () => ctrl.reorderOverlay(single.id, to)
                      : null)
                : (at > 0 ? () => ctrl.reorderOverlay(single.id, to) : null),
          );
      order = Row(
        children: [
          Expanded(
            child: Text(
              l.layerOf('${at + 1}', '${layers.length}'),
              key: const ValueKey('layer-of'),
              style: t.text.label,
            ),
          ),
          button('up', Icons.arrow_upward, l.layerUp, keys: 'Mod+]'),
          button('down', Icons.arrow_downward, l.layerDown, keys: 'Mod+['),
          button('top', Icons.vertical_align_top, l.layerTop),
          button('bottom', Icons.vertical_align_bottom, l.layerBottom),
        ],
      );
    }

    final end = timeline.mainEndFl;
    final cover = single != null && single.kind == 'image'
        ? OutlinedButton(
            key: const ValueKey('layer-cover'),
            onPressed: end > 0 ? () => ctrl.coverVideo(single.id) : null,
            child: Text(l.layerCover),
          )
        : null;

    final notes = <Widget>[];
    if (single != null) {
      final gap = timeline.coverGap(single);
      final over = end > 0 ? single.endFl - end : 0;
      String s(int fl) => formatDecimal(context, Flicks.toSeconds(fl.abs()), 1);
      if (gap != null) {
        notes.add(
          Text(
            gap > 0 ? l.layerEndsBefore(s(gap)) : l.layerEndsAfter(s(gap)),
            key: const ValueKey('layer-gap'),
            style: warn,
          ),
        );
      } else if (over > timeline.frameFl) {
        notes.add(
          Text(
            l.layerPastEnd,
            key: const ValueKey('layer-past-end'),
            style: warn,
          ),
        );
      }
      if (end == 0) {
        notes.add(
          Text(
            l.layerNeedsMain,
            key: const ValueKey('layer-needs-main'),
            style: warn,
          ),
        );
      }
      final twin = _sameAsBelow(timeline, single);
      if (twin != null) {
        notes.add(
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l.layerUseLayout,
                key: const ValueKey('layer-use-layout'),
                style: note,
              ),
              TextButton(
                key: const ValueKey('layer-open-layout'),
                onPressed: () => openLayout(context, ref, projectId, twin),
                child: Text(l.layoutLabel),
              ),
            ],
          ),
        );
      }
      if (state.playheadFl < single.startFl ||
          state.playheadFl >= single.endFl) {
        notes.add(
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('layer-goto'),
              onPressed: () => ctrl.setPlayhead(single.startFl),
              icon: const Icon(Icons.my_location, size: 16),
              label: Text(l.layerGoto),
            ),
          ),
        );
      }
    }

    Widget? pad, size;
    if (whole.isNotEmpty) {
      final at = {
        for (final c in whole)
          c.transform.anchorOn(state.canvasSize, c.sourceSize),
      };
      pad = PositionPad(
        compact: compact,
        selected: at.length == 1 ? at.first : null,
        onChosen: (a) => ctrl.placeOverlay(ids, a),
      );
      final scale = _shared(whole.map((c) => c.transform.scale));
      size = _SliderRow(
        name: 'scale',
        stacked: compact,
        label: l.layerSize,
        value: scale == null ? null : (scale * 100).roundToDouble(),
        min: ClipTransform.minScale * 100,
        max: ClipTransform.maxScale * 100,
        rest: 35,
        suffix: '%',
        onStart: () => ctrl.beginGesture('Scale'),
        onChanged: (v) => ctrl.setScale(ids, v.roundToDouble() / 100),
        onEnd: ctrl.endGesture,
      );
    }
    final opacity = OpacityRow(
      projectId: projectId,
      clips: clips,
      stacked: compact && whole.isNotEmpty,
    );

    List<Widget> frame() {
      final radius = _shared(whole.map((c) => c.frame.radius));
      final border = _shared(whole.map((c) => c.frame.border));
      final colors = {for (final c in whole) c.frame.borderColor.toUpperCase()};
      return [
        _SliderRow(
          name: 'frame-radius',
          label: l.layoutRadius,
          value: radius,
          max: ClipFrame.maxRadius,
          suffix: 'px',
          onStart: () => ctrl.beginGesture('Frame'),
          onChanged: (v) => ctrl.setFrame(ids, radius: v.roundToDouble()),
          onEnd: ctrl.endGesture,
        ),
        _SliderRow(
          name: 'frame-border',
          label: l.layoutBorder,
          value: border,
          max: ClipFrame.maxBorder,
          suffix: 'px',
          onStart: () => ctrl.beginGesture('Frame'),
          onChanged: (v) => ctrl.setFrame(ids, border: v.roundToDouble()),
          onEnd: ctrl.endGesture,
        ),
        if (whole.any((c) => c.frame.border > 0))
          InspectorRow(
            label: '',
            child: Wrap(
              spacing: AcSpace.s3,
              children: [
                for (final c in frameColors)
                  Semantics(
                    button: true,
                    label: '${l.layoutBorder} $c',
                    child: InkWell(
                      key: ValueKey('frame-color-$c'),
                      onTap: () => ctrl.setFrame(ids, borderColor: c),
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: parseHexColor(c),
                          shape: BoxShape.circle,
                          border: Border.all(
                            width: 2,
                            color: colors.length == 1 && colors.first == c
                                ? t.colors.accent
                                : t.colors.border,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ];
    }

    const gap = SizedBox(height: AcSpace.s3);
    return Column(
      key: const ValueKey('overlay-group'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!compact) ...[Text(l.layerTitle, style: t.text.label), gap],
        // On a phone the most used ones are in sight without scrolling.
        if (compact) ...[
          if (pad != null)
            Row(
              children: [
                pad,
                const SizedBox(width: AcSpace.s4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [?size, opacity, ?cover],
                  ),
                ),
              ],
            )
          else
            opacity,
          ...notes,
          gap,
          ?order,
        ] else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (pad != null) ...[pad, const SizedBox(width: AcSpace.s4)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ?cover,
                    if (single == null) Text(l.layerPickOne, style: note),
                  ],
                ),
              ),
            ],
          ),
          gap,
          ?order,
          ...notes,
          ?size,
          opacity,
        ],
        if (compact && single == null) Text(l.layerPickOne, style: note),
        if (whole.isNotEmpty) ...frame(),
        gap,
      ],
    );
  }

  /// The clip of the main track that shows the same moment of the same file.
  static TimelineClip? _sameAsBelow(TimelineModel timeline, TimelineClip c) {
    if (c.kind != 'video') return null;
    for (final m
        in timeline.trackById('t_main')?.clips ?? const <TimelineClip>[]) {
      if (m.mediaId != c.mediaId) continue;
      final at = m.startFl > c.startFl ? m.startFl : c.startFl;
      if (at >= m.endFl || at >= c.endFl) continue;
      if ((m.sourceAt(at) - c.sourceAt(at)).abs() <= timeline.frameFl) return m;
    }
    return null;
  }
}
