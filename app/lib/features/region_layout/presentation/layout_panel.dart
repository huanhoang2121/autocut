// Settings of the layout mode (screens/layout.html, F-064): templates, the
// regions of the clip, the selected one, saved layouts, other clips.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/domain/clip_transform.dart';
import '../../editor/domain/timeline_model.dart';
import '../../editor/presentation/background/background_panel.dart';
import '../../editor/presentation/inspector/inspector_fields.dart';
import '../application/region_layout_controller.dart';
import '../domain/region_layout.dart';
import 'layout_presets_section.dart';
import 'region_colors.dart';

class LayoutPanel extends ConsumerWidget {
  const LayoutPanel({
    super.key,
    required this.projectId,
    required this.state,
    required this.clip,
  });

  final String projectId;
  final EditorState state;
  final TimelineClip clip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final edit = ref.watch(layoutEditProvider(projectId));
    final ctrl = ref.read(layoutEditProvider(projectId).notifier);
    final list = edit.live ?? clip.regions;
    RegionLayer? selected;
    for (final r in list) {
      if (r.id == edit.selectedId) selected = r;
    }
    final full = list.length >= RegionLayer.maxPerClip;

    Widget title(String s) => Padding(
      padding: const EdgeInsets.only(top: AcSpace.s5, bottom: AcSpace.s3),
      child: Text(s, style: t.text.label),
    );

    return Column(
      key: const ValueKey('layout-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            t.panelPadding,
            AcSpace.s3,
            t.panelPadding,
            AcSpace.s2,
          ),
          child: Row(
            children: [
              Expanded(child: Text(l.layoutTitle, style: t.text.titleS)),
              FilledButton(
                key: const ValueKey('layout-done'),
                onPressed: ctrl.close,
                child: Text(l.cropDone),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            key: const ValueKey('layout-scroll'),
            padding: EdgeInsets.fromLTRB(
              t.panelPadding,
              0,
              t.panelPadding,
              t.panelPadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                title(l.layoutTemplates),
                Wrap(
                  spacing: AcSpace.s3,
                  runSpacing: AcSpace.s3,
                  children: [
                    for (final m in LayoutTemplate.forCanvas(state.canvasSize))
                      _TemplateButton(
                        template: m,
                        canvas: state.canvasSize,
                        label: _templateName(l, m),
                        onTap: () => ctrl.applyTemplate(m, l.layoutRegionN),
                      ),
                  ],
                ),
                title('${l.layoutRegions} (${list.length}/5)'),
                if (list.isEmpty)
                  Text(
                    l.layoutEmpty,
                    style: t.text.caption.copyWith(color: t.colors.text3),
                  ),
                // Topmost layer first.
                for (var i = list.length - 1; i >= 0; i--)
                  _RegionRow(
                    region: list[i],
                    color: regionColor(t.colors.layout, list, i),
                    selected: list[i].id == edit.selectedId,
                    top: i == list.length - 1,
                    bottom: i == 0,
                    full: full,
                    ctrl: ctrl,
                  ),
                const SizedBox(height: AcSpace.s2),
                Wrap(
                  spacing: AcSpace.s3,
                  runSpacing: AcSpace.s2,
                  children: [
                    Tooltip(
                      message: full ? l.layoutFull : l.layoutDrawHint,
                      child: OutlinedButton.icon(
                        key: const ValueKey('layout-draw'),
                        style: edit.drawing
                            ? OutlinedButton.styleFrom(
                                backgroundColor: t.colors.accentSoft,
                              )
                            : null,
                        onPressed: full
                            ? null
                            : () => ctrl.setDrawing(!edit.drawing),
                        icon: const Icon(Icons.highlight_alt, size: 16),
                        label: Text(l.layoutDraw),
                      ),
                    ),
                    if (list.length >= 2)
                      OutlinedButton.icon(
                        key: const ValueKey('layout-swap'),
                        onPressed: ctrl.swapTop,
                        icon: const Icon(Icons.swap_vert, size: 16),
                        label: Text(l.layoutSwap),
                      ),
                  ],
                ),
                if (selected != null) ...[
                  title(selected.name),
                  _RegionSettings(
                    key: ValueKey('layout-settings-${selected.id}'),
                    region: selected,
                    ratio: edit.ratio,
                    source: clip.sourceSize,
                    canvas: state.canvasSize,
                    ctrl: ctrl,
                  ),
                ],
                const SizedBox(height: AcSpace.s4),
                BackgroundRow(
                  projectId: projectId,
                  state: state,
                  layoutClipId: clip.id,
                ),
                title(l.layoutPresets),
                LayoutPresetsSection(
                  projectId: projectId,
                  state: state,
                  clip: clip,
                ),
                if (list.isNotEmpty) ...[
                  title(l.layoutOthers),
                  _CopyButtons(state: state, clip: clip, ctrl: ctrl),
                  const SizedBox(height: AcSpace.s4),
                  TextButton.icon(
                    key: const ValueKey('layout-clear'),
                    onPressed: () async {
                      if (await ctrl.commit(const [])) ctrl.select(null);
                    },
                    icon: const Icon(Icons.layers_clear_outlined, size: 16),
                    label: Text(l.layoutClear),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  static String _templateName(AppLocalizations l, LayoutTemplate m) =>
      switch (m) {
        LayoutTemplate.split11 => l.layoutSplit11,
        LayoutTemplate.split12 => l.layoutSplit12,
        LayoutTemplate.sideBySide => l.layoutSideBySide,
        LayoutTemplate.pip => l.layoutPip,
        LayoutTemplate.full => l.layoutWhole,
      };
}

/// Small drawing of boxes on a canvas; also used by the presets.
class LayoutThumb extends StatelessWidget {
  const LayoutThumb({super.key, required this.boxes, required this.canvas});

  /// Bottom first, canvas fractions.
  final List<Rect> boxes;
  final Size canvas;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    const h = 44.0;
    return CustomPaint(
      size: Size(h * canvas.width / canvas.height, h),
      painter: _ThumbPainter(boxes, t.colors.surface4, t.colors.border),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.boxes, this.fill, this.line);
  final List<Rect> boxes;
  final Color fill;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = Colors.black);
    for (final b in boxes) {
      final r = Rect.fromLTRB(
        b.left * size.width,
        b.top * size.height,
        b.right * size.width,
        b.bottom * size.height,
      ).deflate(0.75);
      canvas
        ..drawRect(r, Paint()..color = fill)
        ..drawRect(
          r,
          Paint()
            ..color = Colors.white60
            ..style = PaintingStyle.stroke,
        );
    }
  }

  @override
  bool shouldRepaint(_ThumbPainter old) =>
      old.boxes != boxes || old.fill != fill;
}

class _TemplateButton extends StatelessWidget {
  const _TemplateButton({
    required this.template,
    required this.canvas,
    required this.label,
    required this.onTap,
  });

  final LayoutTemplate template;
  final Size canvas;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return InkWell(
      key: ValueKey('layout-template-${template.name}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(AcRadius.md),
      child: Container(
        width: 78,
        padding: const EdgeInsets.all(AcSpace.s2),
        decoration: BoxDecoration(
          border: Border.all(color: t.colors.border),
          borderRadius: BorderRadius.circular(AcRadius.md),
        ),
        child: Column(
          children: [
            LayoutThumb(
              boxes: template.boxes(canvas).reversed.toList(),
              canvas: canvas,
            ),
            const SizedBox(height: AcSpace.s2),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: t.text.caption.copyWith(color: t.colors.text2),
            ),
          ],
        ),
      ),
    );
  }
}

class _RegionRow extends StatelessWidget {
  const _RegionRow({
    required this.region,
    required this.color,
    required this.selected,
    required this.top,
    required this.bottom,
    required this.full,
    required this.ctrl,
  });

  final RegionLayer region;
  final Color color;
  final bool selected;
  final bool top;
  final bool bottom;
  final bool full;
  final LayoutEditController ctrl;

  Future<void> _rename(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final name = await askName(
      context,
      title: l.layoutRename,
      initial: region.name,
      maxLength: RegionLayer.maxName,
    );
    if (name != null) {
      await ctrl.change(region.id, (r) => r.copyWith(name: name));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final id = region.id;
    return Material(
      color: selected ? t.colors.accentSoft : Colors.transparent,
      borderRadius: BorderRadius.circular(AcRadius.md),
      child: InkWell(
        key: ValueKey('layout-region-${region.name}'),
        borderRadius: BorderRadius.circular(AcRadius.md),
        onTap: () => ctrl.select(id),
        child: Padding(
          padding: const EdgeInsets.only(left: AcSpace.s3),
          child: Row(
            children: [
              Container(width: 12, height: 12, color: color),
              const SizedBox(width: AcSpace.s3),
              Expanded(
                child: Text(
                  region.name,
                  overflow: TextOverflow.ellipsis,
                  style: t.text.body.copyWith(
                    color: region.hidden ? t.colors.text3 : t.colors.text1,
                  ),
                ),
              ),
              AcIconButton(
                key: ValueKey('layout-eye-${region.name}'),
                icon: region.hidden
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                tooltip: region.hidden ? l.layoutShow : l.layoutHide,
                shortcut: 'H',
                onPressed: () =>
                    ctrl.change(id, (r) => r.copyWith(hidden: !r.hidden)),
              ),
              PopupMenuButton<VoidCallback>(
                key: ValueKey('layout-menu-${region.name}'),
                tooltip: '',
                icon: const Icon(Icons.more_vert, size: 16),
                onSelected: (f) => f(),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: () => unawaited(_rename(context)),
                    child: Text(l.layoutRename),
                  ),
                  PopupMenuItem(
                    enabled: !top,
                    value: () => ctrl.reorder(id, 1),
                    child: Text(l.layoutUp),
                  ),
                  PopupMenuItem(
                    enabled: !bottom,
                    value: () => ctrl.reorder(id, -1),
                    child: Text(l.layoutDown),
                  ),
                  PopupMenuItem(
                    enabled: !full,
                    value: () => ctrl.duplicate(id),
                    child: Text(l.actionDuplicate),
                  ),
                  PopupMenuItem(
                    value: () => ctrl.remove(id),
                    child: Text(l.actionDelete),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks for a name; null = cancelled. Empty names are not accepted.
Future<String?> askName(
  BuildContext context, {
  required String title,
  required String initial,
  required int maxLength,
  String? Function(String)? check,
}) async {
  final text = TextEditingController(text: initial);
  final l = AppLocalizations.of(context);
  String? error;
  final r = await showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        void ok() {
          final v = text.text.trim();
          if (v.isEmpty) return;
          final e = check?.call(v);
          if (e != null) {
            setState(() => error = e);
            return;
          }
          Navigator.pop(context, v);
        }

        return AlertDialog(
          title: Text(title),
          content: TextField(
            key: const ValueKey('layout-name-field'),
            controller: text,
            autofocus: true,
            maxLength: maxLength,
            decoration: InputDecoration(errorText: error),
            onSubmitted: (_) => ok(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l.cancel),
            ),
            FilledButton(
              key: const ValueKey('layout-name-ok'),
              onPressed: ok,
              child: Text(l.cropDone),
            ),
          ],
        );
      },
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) => text.dispose());
  return r;
}

class _RegionSettings extends StatelessWidget {
  const _RegionSettings({
    super.key,
    required this.region,
    required this.ratio,
    required this.source,
    required this.canvas,
    required this.ctrl,
  });

  final RegionLayer region;
  final RegionRatio ratio;
  final Size source;
  final Size canvas;
  final LayoutEditController ctrl;

  static const _ratios = <String, double>{
    '16:9': 16 / 9,
    '9:16': 9 / 16,
    '1:1': 1,
    '4:3': 4 / 3,
    '3:4': 3 / 4,
    '4:5': 4 / 5,
  };
  static const _colors = [
    '#FFFFFF',
    '#000000',
    '#F9D308',
    '#FF3B30',
    '#34C759',
    '#0A84FF',
  ];

  void _set(RegionLayer Function(RegionLayer) f) => ctrl.change(region.id, f);

  /// Source rectangle typed in source pixels.
  void _src({double? x, double? y, double? w, double? h}) {
    final s = region.src;
    final a = ctrl.ratioOf(region);
    if (a != null && (w != null || h != null)) {
      final next = withSide(s, a, source, w: w, h: h);
      _set((r) => ctrl.withSource(r, next));
      return;
    }
    final nw = ((w ?? s.w * source.width) / source.width).clamp(
      CropRect.minSide,
      1.0,
    );
    final nh = ((h ?? s.h * source.height) / source.height).clamp(
      CropRect.minSide,
      1.0,
    );
    final next = CropRect(
      ((x ?? s.x * source.width) / source.width).clamp(0.0, 1 - nw),
      ((y ?? s.y * source.height) / source.height).clamp(0.0, 1 - nh),
      nw,
      nh,
    );
    _set((r) => ctrl.withSource(r, next));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = region.src, b = region.box;
    Widget chip(String key, String label, RegionRatio v) => ChoiceChip(
      key: ValueKey('layout-ratio-$key'),
      visualDensity: VisualDensity.compact,
      label: Text(label),
      selected: ratio == v,
      onSelected: (_) => ctrl.setRatio(v),
    );
    NumberField field(
      String key,
      String suffix,
      double value,
      ValueChanged<double> onCommit,
    ) => NumberField(
      key: ValueKey('layout-$key'),
      value: value.roundToDouble(),
      suffix: suffix,
      width: 84,
      onCommit: onCommit,
    );
    Widget slider(
      String key,
      double value,
      double max,
      RegionLayer Function(RegionLayer, double) put,
    ) => Row(
      children: [
        Expanded(
          child: GestureSlider(
            key: ValueKey('layout-$key-slider'),
            value: value,
            min: 0,
            max: max,
            onStart: ctrl.beginDrag,
            onChanged: (v) =>
                ctrl.drag(region.id, (r) => put(r, v.roundToDouble())),
            onEnd: ctrl.endDrag,
          ),
        ),
        field(key, 'px', value, (v) => _set((r) => put(r, v.clamp(0, max)))),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l.layoutRegionPart,
          style: t.text.caption.copyWith(color: t.colors.text3),
        ),
        const SizedBox(height: AcSpace.s2),
        Wrap(
          spacing: AcSpace.s2,
          runSpacing: AcSpace.s2,
          children: [
            chip('free', l.cropFree, null),
            if (region.fit != RegionFit.free)
              chip('slot', l.layoutRatioSlot, 0),
            for (final e in _ratios.entries) chip(e.key, e.key, e.value),
          ],
        ),
        const SizedBox(height: AcSpace.s3),
        Wrap(
          spacing: AcSpace.s3,
          runSpacing: AcSpace.s2,
          children: [
            field('src-x', 'X', s.x * source.width, (v) => _src(x: v)),
            field('src-y', 'Y', s.y * source.height, (v) => _src(y: v)),
            field('src-w', 'W', s.w * source.width, (v) => _src(w: v)),
            field('src-h', 'H', s.h * source.height, (v) => _src(h: v)),
          ],
        ),
        const SizedBox(height: AcSpace.s4),
        Text(
          l.layoutLayerPart,
          style: t.text.caption.copyWith(color: t.colors.text3),
        ),
        const SizedBox(height: AcSpace.s2),
        Wrap(
          spacing: AcSpace.s3,
          runSpacing: AcSpace.s2,
          children: [
            field(
              'box-x',
              'X',
              b.left * canvas.width,
              (v) => _set(
                (r) => r.copyWith(
                  box: Rect.fromLTWH(
                    v / canvas.width,
                    b.top,
                    b.width,
                    b.height,
                  ),
                ),
              ),
            ),
            field(
              'box-y',
              'Y',
              b.top * canvas.height,
              (v) => _set(
                (r) => r.copyWith(
                  box: Rect.fromLTWH(
                    b.left,
                    v / canvas.height,
                    b.width,
                    b.height,
                  ),
                ),
              ),
            ),
            field('box-w', '%', b.width * 100, (v) {
              final k = v.clamp(5, 500) / 100 / b.width;
              _set(
                (r) => r.copyWith(
                  box: Rect.fromCenter(
                    center: b.center,
                    width: b.width * k,
                    height: b.height * k,
                  ),
                ),
              );
            }),
          ],
        ),
        if (region.fit != RegionFit.free) ...[
          const SizedBox(height: AcSpace.s3),
          SegmentedButton<RegionFit>(
            key: const ValueKey('layout-fit'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: RegionFit.fill, label: Text(l.fitFill)),
              ButtonSegment(value: RegionFit.fit, label: Text(l.fitContain)),
            ],
            selected: {region.fit},
            onSelectionChanged: (v) => _set((r) => r.copyWith(fit: v.first)),
          ),
        ],
        const SizedBox(height: AcSpace.s3),
        InspectorRow(
          label: l.layoutRadius,
          child: slider(
            'radius',
            region.radius,
            RegionLayer.maxRadius,
            (r, v) => r.copyWith(radius: v),
          ),
        ),
        InspectorRow(
          label: l.layoutBorder,
          child: slider(
            'border',
            region.border,
            RegionLayer.maxBorder,
            (r, v) => r.copyWith(border: v),
          ),
        ),
        if (region.border > 0)
          InspectorRow(
            label: '',
            child: Wrap(
              spacing: AcSpace.s3,
              children: [
                for (final c in _colors)
                  InkWell(
                    key: ValueKey('layout-color-$c'),
                    onTap: () => _set((r) => r.copyWith(borderColor: c)),
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: parseHexColor(c),
                        shape: BoxShape.circle,
                        border: Border.all(
                          width: 2,
                          color: region.borderColor.toUpperCase() == c
                              ? t.colors.accent
                              : t.colors.border,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: FilterChip(
            key: const ValueKey('layout-flip'),
            selected: region.flipH,
            showCheckmark: false,
            avatar: const Icon(Icons.flip, size: 16),
            label: Text(l.layoutFlip),
            onSelected: (v) => _set((r) => r.copyWith(flipH: v)),
          ),
        ),
      ],
    );
  }
}

/// Same layout for the other selected clips, or every clip of the main track.
class _CopyButtons extends StatelessWidget {
  const _CopyButtons({
    required this.state,
    required this.clip,
    required this.ctrl,
  });

  final EditorState state;
  final TimelineClip clip;
  final LayoutEditController ctrl;

  Future<void> _copy(BuildContext context, List<String> ids) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final r = await ctrl.copyTo(ids);
    if (r == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          [
            r.skipped == 0
                ? l.appliedToClips(r.count)
                : l.layoutCopied('${r.count}', '${r.skipped}'),
            if (r.mayShift) l.layoutMayShift,
          ].join('. '),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final picked = [
      for (final id in state.selection)
        if (id != clip.id) id,
    ];
    final main = [
      for (final track in state.timeline.tracks)
        if (track.kind == TrackKind.main)
          for (final c in track.clips)
            if (c.id != clip.id) c.id,
    ];
    return Wrap(
      spacing: AcSpace.s3,
      runSpacing: AcSpace.s2,
      children: [
        if (picked.isNotEmpty)
          OutlinedButton(
            key: const ValueKey('layout-copy-selected'),
            onPressed: () => _copy(context, picked),
            child: Text(l.layoutCopySelected('${picked.length}')),
          ),
        OutlinedButton(
          key: const ValueKey('layout-copy-main'),
          onPressed: main.isEmpty ? null : () => _copy(context, main),
          child: Text(l.layoutCopyMain),
        ),
      ],
    );
  }
}
