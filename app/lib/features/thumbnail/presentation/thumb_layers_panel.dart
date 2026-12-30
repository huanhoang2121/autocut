// Right side: the layers and the values of the selected one, or the
// background while none is selected.

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart' show JsonMap;
import '../../../core/platform/media_picker.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/presentation/inspector/inspector_fields.dart';
import '../../editor/presentation/text/text_tab.dart' show watchFontInfo;
import '../application/thumb_controller.dart';
import '../domain/thumb_model.dart';
import 'thumb_controls.dart';
import 'thumb_font_dialog.dart';

/// One picture from this machine; null when cancelled.
Future<String?> pickThumbPicture(WidgetRef ref) async {
  final picker = ref.read(mediaPickerProvider);
  try {
    return (await picker.pick(picker.sources.first)).firstOrNull;
  } on MediaPermissionDenied {
    return null;
  }
}

String layerName(AppLocalizations l, ThumbLayer layer) =>
    layer.name ??
    switch (layer.type) {
      ThumbLayerType.text =>
        layer.text.trim().isEmpty
            ? l.thLayerText
            : layer.text.replaceAll('\n', ' '),
      ThumbLayerType.shape =>
        layer.json['tpl'] == true ? l.thLayerFade : l.thLayerShape,
      ThumbLayerType.image =>
        layer.slot == 'cutout'
            ? l.thLayerPerson
            : layer.slot == 'photo' || layer.source?.isFrame == true
            ? l.thLayerPhoto
            : l.thLayerImage,
    };

class ThumbLayersPanel extends ConsumerWidget {
  const ThumbLayersPanel({
    super.key,
    required this.projectId,
    required this.textFocus,
  });

  final String projectId;
  final FocusNode textFocus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(thumbProvider(projectId));
    final v = s.current;
    if (v == null) return const SizedBox.shrink();
    final sel = s.selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 230),
          child: _LayerList(projectId: projectId),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            key: const ValueKey('thumb-properties'),
            padding: const EdgeInsets.all(AcSpace.s4),
            children: sel == null
                ? [_Background(projectId: projectId, variant: v)]
                : [
                    if (sel.isText)
                      _TextPart(
                        key: ValueKey('text-${sel.id}'),
                        projectId: projectId,
                        layer: sel,
                        focus: textFocus,
                        bad: s.badWords[sel.id] ?? const [],
                      ),
                    if (sel.isShape) _ShapePart(projectId, sel),
                    if (sel.isImage) _ImagePart(projectId, v, sel),
                    _Transform(projectId, v, sel),
                  ],
          ),
        ),
      ],
    );
  }
}

class _LayerList extends ConsumerWidget {
  const _LayerList({required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = ref.watch(thumbProvider(projectId));
    final c = ref.read(thumbProvider(projectId).notifier);
    final layers = s.current?.layers ?? const <ThumbLayer>[];
    final shown = layers.reversed.toList();
    return ReorderableListView.builder(
      shrinkWrap: true,
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.all(AcSpace.s3),
      header: Padding(
        padding: const EdgeInsets.only(bottom: AcSpace.s2),
        child: Text(
          '${l.thLayers} ${layers.length}/$maxLayers',
          style: t.text.titleS,
        ),
      ),
      itemCount: shown.length,
      onReorderItem: (from, to) =>
          c.moveLayer(shown[from].id, layers.length - 1 - to),
      itemBuilder: (context, i) {
        final e = shown[i];
        final on = e.id == s.selectedId;
        return Material(
          key: ValueKey('thumb-layer-${e.id}'),
          color: on ? t.colors.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(AcRadius.sm),
          child: InkWell(
            onTap: () => c.select(on ? null : e.id),
            child: Row(
              children: [
                ReorderableDragStartListener(
                  index: i,
                  child: Padding(
                    padding: const EdgeInsets.all(AcSpace.s2),
                    child: Icon(
                      switch (e.type) {
                        ThumbLayerType.text => Icons.title,
                        ThumbLayerType.image => Icons.image_outlined,
                        ThumbLayerType.shape => Icons.rectangle_outlined,
                      },
                      size: 16,
                      color: t.colors.text2,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    layerName(l, e),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.text.bodyS.copyWith(
                      color: e.hidden ? t.colors.text3 : t.colors.text1,
                    ),
                  ),
                ),
                if (s.badWords.containsKey(e.id))
                  Tooltip(
                    message: l.thBadWord,
                    child: Icon(
                      Icons.flag_outlined,
                      size: 16,
                      color: t.colors.warning,
                    ),
                  ),
                AcIconButton(
                  key: ValueKey('thumb-hide-${e.id}'),
                  icon: e.hidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  tooltip: l.thHide,
                  shortcut: 'H',
                  onPressed: () {
                    c.endEdit();
                    c.editLayer(e.id, {'hidden': e.hidden ? null : true});
                  },
                ),
                AcIconButton(
                  icon: e.locked ? Icons.lock_outline : Icons.lock_open,
                  tooltip: e.locked ? l.thUnlock : l.thLock,
                  onPressed: () {
                    c.endEdit();
                    c.editLayer(e.id, {'locked': e.locked ? null : true});
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Background extends ConsumerWidget {
  const _Background({required this.projectId, required this.variant});

  final String projectId;
  final ThumbVariant variant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final c = ref.read(thumbProvider(projectId).notifier);
    final b = variant.background;
    final fill = ThumbFill.parse(b['fill'], const Color(0xFF101218));
    final kind = switch (b['kind']) {
      'image' => 'image',
      'blur' => 'blur',
      _ => fill.to == null ? 'color' : 'gradient',
    };
    Future<void> pick() async {
      final path = await pickThumbPicture(ref);
      if (path != null) await c.setBackgroundFile(path);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.thNothing, style: t.text.bodyS.copyWith(color: t.colors.text2)),
        SectionTitle(l.thBackground),
        Wrap(
          spacing: AcSpace.s2,
          runSpacing: AcSpace.s2,
          children: [
            for (final (k, name) in [
              ('color', l.thBgColour),
              ('gradient', l.thBgGradient),
              ('image', l.thBgImage),
              ('blur', l.thBgBlur),
            ])
              ChoiceChip(
                key: ValueKey('thumb-bg-$k'),
                label: Text(name),
                selected: kind == k,
                onSelected: (_) {
                  c.endEdit();
                  switch (k) {
                    case 'image' when b['file'] == null:
                      pick();
                    case 'image' || 'blur':
                      c.setBackground({'kind': k});
                    case 'gradient':
                      c.setBackground({
                        'kind': 'color',
                        'fill': ThumbFill(
                          fill.color,
                          fill.to ?? const Color(0xFF3A3F4C),
                          fill.angle,
                        ).toJson(),
                      });
                    default:
                      c.setBackground({
                        'kind': 'color',
                        'fill': thumbHex(fill.color),
                      });
                  }
                },
              ),
          ],
        ),
        const SizedBox(height: AcSpace.s3),
        if (kind == 'image')
          OutlinedButton(onPressed: pick, child: Text(l.thPickImage)),
        if (kind == 'blur')
          ValueRow(
            label: l.thBlur,
            value: (b['blur'] as num?)?.toDouble() ?? 24,
            min: 1,
            max: 100,
            onChanged: (v) => c.setBackground({'blur': v}, key: 'blur'),
            onDone: c.endEdit,
          ),
        if (kind == 'color' || kind == 'gradient')
          FillRows(
            label: l.thColour,
            fill: fill,
            onChanged: (f) => c.setBackground({
              'kind': 'color',
              'fill': f.toJson(),
            }, key: 'fill'),
            onDone: c.endEdit,
          ),
      ],
    );
  }
}

class _ShapePart extends ConsumerWidget {
  const _ShapePart(this.projectId, this.layer);

  final String projectId;
  final ThumbLayer layer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = ref.read(thumbProvider(projectId).notifier);
    return Column(
      children: [
        FillRows(
          label: l.thColour,
          fill: layer.fill,
          onChanged: (f) =>
              c.editLayer(layer.id, {'fill': f.toJson()}, key: 'fill'),
          onDone: c.endEdit,
        ),
        if (layer.shape != 'ellipse')
          ValueRow(
            label: l.thRadius,
            value: layer.radius,
            min: 0,
            max: 200,
            onChanged: (v) =>
                c.editLayer(layer.id, {'radius': v}, key: 'radius'),
            onDone: c.endEdit,
          ),
      ],
    );
  }
}

class _ImagePart extends ConsumerWidget {
  const _ImagePart(this.projectId, this.variant, this.layer);

  final String projectId;
  final ThumbVariant variant;
  final ThumbLayer layer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final c = ref.read(thumbProvider(projectId).notifier);
    final crop = layer.crop;

    /// Moves one side; the rest of the picture stays where it is.
    void side(int i, double percent) {
      final r = [crop.left, crop.top, crop.right, crop.bottom];
      r[i] = i < 2 ? percent / 100 : 1 - percent / 100;
      if (r[2] - r[0] < .05 || r[3] - r[1] < .05) return;
      final fullW = layer.w / crop.width, fullH = layer.h / crop.height;
      final k = variant.unit * layer.scale;
      final next = Rect.fromLTRB(r[0], r[1], r[2], r[3]);
      final d = (next.center - crop.center);
      final flip = Offset(layer.flipX ? -1 : 1, layer.flipY ? -1 : 1);
      final move = Offset(
        d.dx * fullW * k * flip.dx,
        d.dy * fullH * k * flip.dy,
      );
      final a = layer.rotation * math.pi / 180;
      c.editLayer(layer.id, {
        'crop': r,
        'w': fullW * next.width,
        'h': fullH * next.height,
        'x':
            layer.x +
            (move.dx * math.cos(a) - move.dy * math.sin(a)) /
                variant.size.width,
        'y':
            layer.y +
            (move.dx * math.sin(a) + move.dy * math.cos(a)) /
                variant.size.height,
      }, key: 'crop$i');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          key: const ValueKey('thumb-picture-swap'),
          onPressed: () async {
            final path = await pickThumbPicture(ref);
            if (path != null) await c.swapPictureFile(layer.id, path);
          },
          child: Text(layer.file == null ? l.thPicture : l.thPictureSwap),
        ),
        if (layer.slot == 'cutout' && !layer.alpha)
          Padding(
            padding: const EdgeInsets.only(top: AcSpace.s2),
            child: Text(
              l.thCutoutHint,
              style: t.text.caption.copyWith(color: t.colors.text2),
            ),
          ),
        if (variant.upscaled(layer))
          Padding(
            key: const ValueKey('thumb-upscaled'),
            padding: const EdgeInsets.only(top: AcSpace.s2),
            child: Text(
              l.thUpscaled,
              style: t.text.caption.copyWith(color: t.colors.warning),
            ),
          ),
        if (layer.file != null) ...[
          SectionTitle(l.thCrop),
          for (final (i, name, v) in [
            (0, l.thLeft, crop.left),
            (1, l.thTopSide, crop.top),
            (2, l.thRight, 1 - crop.right),
            (3, l.thBottomSide, 1 - crop.bottom),
          ])
            ValueRow(
              key: ValueKey('thumb-crop-$i'),
              label: name,
              value: v * 100,
              min: 0,
              max: 95,
              suffix: '%',
              onChanged: (p) => side(i, p),
              onDone: c.endEdit,
            ),
          SectionTitle(l.thFadeEdges),
          for (final (key, name, v) in [
            ('featherL', l.thLeft, layer.featherL),
            ('featherR', l.thRight, layer.featherR),
          ])
            ValueRow(
              label: name,
              value: v * 100,
              min: 0,
              max: 100,
              suffix: '%',
              onChanged: (p) => c.editLayer(layer.id, {
                key: p <= 0 ? null : p / 100,
              }, key: key),
              onDone: c.endEdit,
            ),
        ],
      ],
    );
  }
}

class _Transform extends ConsumerStatefulWidget {
  const _Transform(this.projectId, this.variant, this.layer);

  final String projectId;
  final ThumbVariant variant;
  final ThumbLayer layer;

  @override
  ConsumerState<_Transform> createState() => _TransformState();
}

class _TransformState extends ConsumerState<_Transform> {
  bool _ratio = true;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final v = widget.variant, layer = widget.layer;
    final c = ref.read(thumbProvider(widget.projectId).notifier);
    final on = !layer.locked;
    final k = v.unit * layer.scale;

    void set(JsonMap patch, String key) =>
        c.editLayer(layer.id, patch, key: key);

    Widget number(
      String label,
      String key,
      double value,
      JsonMap Function(double) to,
    ) => Expanded(
      child: Row(
        children: [
          SizedBox(width: 34, child: Text(label)),
          Expanded(
            child: NumberField(
              key: ValueKey('thumb-$key'),
              value: value,
              enabled: on,
              onCommit: (n) {
                c.endEdit();
                set(to(n), key);
                c.endEdit();
              },
            ),
          ),
        ],
      ),
    );

    final sizeable = !layer.isText;
    // With the shape kept, both sides change together: nothing is cut.
    JsonMap side(double px, bool width) {
      final want = math.max(1.0, px) / k;
      if (_ratio) {
        final f = want / (width ? layer.w : layer.h);
        return {'w': layer.w * f, 'h': layer.h * f};
      }
      return {width ? 'w' : 'h': want};
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(l.thPlace),
        Row(
          spacing: AcSpace.s3,
          children: [
            number(
              'X',
              'x',
              layer.x * v.size.width,
              (n) => {'x': n / v.size.width},
            ),
            number(
              'Y',
              'y',
              layer.y * v.size.height,
              (n) => {'y': n / v.size.height},
            ),
          ],
        ),
        if (sizeable) ...[
          const SizedBox(height: AcSpace.s2),
          Row(
            spacing: AcSpace.s3,
            children: [
              number(l.thWidth, 'w', layer.w * k, (n) => side(n, true)),
              number(l.thHeight, 'h', layer.h * k, (n) => side(n, false)),
            ],
          ),
          SwitchRow(
            label: l.thRatio,
            value: _ratio,
            onChanged: (b) => setState(() => _ratio = b),
          ),
        ],
        ValueRow(
          key: const ValueKey('thumb-scale'),
          label: l.thScale,
          value: layer.scale * 100,
          min: 10,
          max: 500,
          suffix: '%',
          enabled: on,
          onChanged: (n) => set({'scale': n / 100}, 'scale'),
          onDone: c.endEdit,
        ),
        ValueRow(
          key: const ValueKey('thumb-rotate'),
          label: l.thRotate,
          value: layer.rotation,
          min: -180,
          max: 180,
          suffix: '°',
          enabled: on,
          onChanged: (n) => set({'rot': n.roundToDouble()}, 'rot'),
          onDone: c.endEdit,
        ),
        ValueRow(
          key: const ValueKey('thumb-opacity'),
          label: l.thOpacity,
          value: layer.opacity * 100,
          min: 0,
          max: 100,
          suffix: '%',
          onChanged: (n) => set({'opacity': n / 100}, 'opacity'),
          onDone: c.endEdit,
        ),
        Wrap(
          spacing: AcSpace.s2,
          children: [
            for (final (icon, tip, act) in [
              (
                Icons.flip,
                l.thFlipX,
                () => set({'flipX': layer.flipX ? null : true}, 'fx'),
              ),
              (
                Icons.flip_camera_android_outlined,
                l.thFlipY,
                () => set({'flipY': layer.flipY ? null : true}, 'fy'),
              ),
              (
                Icons.vertical_align_top,
                l.thTop,
                () => c.moveLayer(layer.id, maxLayers),
              ),
              (
                Icons.arrow_upward,
                l.thUp,
                () => c.moveLayer(layer.id, v.layers.indexOf(layer) + 1),
              ),
              (
                Icons.arrow_downward,
                l.thDown,
                () => c.moveLayer(layer.id, v.layers.indexOf(layer) - 1),
              ),
              (
                Icons.vertical_align_bottom,
                l.thBottom,
                () => c.moveLayer(layer.id, 0),
              ),
              (Icons.copy, l.thDuplicate, () => c.duplicateLayer(layer.id)),
              (Icons.delete_outline, l.thDelete, () => c.deleteLayer(layer.id)),
            ])
              AcIconButton(
                icon: icon,
                tooltip: tip,
                onPressed: () {
                  c.endEdit();
                  act();
                  c.endEdit();
                },
              ),
          ],
        ),
      ],
    );
  }
}

class _TextPart extends ConsumerStatefulWidget {
  const _TextPart({
    super.key,
    required this.projectId,
    required this.layer,
    required this.focus,
    required this.bad,
  });

  final String projectId;
  final ThumbLayer layer;
  final FocusNode focus;
  final List<(int, int)> bad;

  @override
  ConsumerState<_TextPart> createState() => _TextPartState();
}

class _TextPartState extends ConsumerState<_TextPart> {
  late final _text = TextEditingController(text: widget.layer.text);
  final _words = <int>{};

  @override
  void didUpdateWidget(_TextPart old) {
    super.didUpdateWidget(old);
    // Changed from outside (undo, covering words).
    if (_text.text != widget.layer.text) _text.text = widget.layer.text;
    final n = wordsOf(widget.layer.text).length;
    _words.removeWhere((w) => w >= n);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final layer = widget.layer;
    final c = ref.read(thumbProvider(widget.projectId).notifier);
    final id = layer.id;
    void set(JsonMap patch, String key) => c.editLayer(id, patch, key: key);
    void once(JsonMap patch) {
      c.endEdit();
      c.editLayer(id, patch);
    }

    final font = layer.font;
    final info = watchFontInfo(ref, font);
    final words = wordsOf(layer.text);
    final fills = layer.wordFills;
    final outline = layer.outline;
    final plate = layer.plate;

    Widget shadowRows(String key, String label, JsonMap standard, bool blur) {
      final s = key == 'shadow' ? layer.shadow : layer.block;
      final now = (layer.json[key] as Map?)?.cast<String, Object?>();
      void part(JsonMap p, String k) => set({
        key: {...now!, ...p},
      }, '$key$k');
      return Column(
        children: [
          SwitchRow(
            key: ValueKey('thumb-$key'),
            label: label,
            value: s != null,
            onChanged: (on) => once({key: on ? standard : null}),
          ),
          if (s != null) ...[
            InspectorRow(
              label: l.thColour,
              child: Align(
                alignment: Alignment.centerLeft,
                child: ColourButton(
                  color: s.color,
                  label: label,
                  onChanged: (v) => part({'color': thumbHex(v)}, 'c'),
                  onDone: c.endEdit,
                ),
              ),
            ),
            ValueRow(
              label: 'X',
              value: s.offset.dx,
              min: -60,
              max: 60,
              onChanged: (v) => part({'dx': v}, 'x'),
              onDone: c.endEdit,
            ),
            ValueRow(
              label: 'Y',
              value: s.offset.dy,
              min: -60,
              max: 60,
              onChanged: (v) => part({'dy': v}, 'y'),
              onDone: c.endEdit,
            ),
            if (blur)
              ValueRow(
                label: l.thBlur,
                value: s.blur,
                min: 0,
                max: 60,
                onChanged: (v) => part({'blur': v}, 'b'),
                onDone: c.endEdit,
              ),
          ],
        ],
      );
    }

    final chosen = _words.isEmpty
        ? null
        : fills[_words.reduce(math.min)] ?? layer.fill;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('thumb-text'),
          controller: _text,
          focusNode: widget.focus,
          minLines: 2,
          maxLines: 4,
          maxLength: maxThumbText,
          decoration: InputDecoration(
            labelText: l.thContent,
            border: const OutlineInputBorder(),
          ),
          onChanged: (s) => c.setText(id, s),
          onEditingComplete: c.endEdit,
        ),
        if (widget.bad.isNotEmpty)
          Column(
            key: const ValueKey('thumb-bad-words'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l.thBadWord,
                style: t.text.bodyS.copyWith(color: t.colors.warning),
              ),
              Wrap(
                spacing: AcSpace.s2,
                children: [
                  TextButton(
                    key: const ValueKey('thumb-cover'),
                    onPressed: () => c.coverWords(id),
                    child: Text(l.thCover),
                  ),
                  TextButton(
                    key: const ValueKey('thumb-ignore'),
                    onPressed: () => c.ignoreWords(id),
                    child: Text(l.thIgnore),
                  ),
                ],
              ),
            ],
          ),
        SectionTitle(l.thFont),
        OutlinedButton(
          key: const ValueKey('thumb-font'),
          onPressed: () async {
            final f = await showDialog<Object>(
              context: context,
              builder: (_) => ThumbFontDialog(current: font),
            );
            if (f is JsonMap) once({'font': f});
          },
          child: Text(font.family, overflow: TextOverflow.ellipsis),
        ),
        if (c.assets.isMissing(font))
          Text(
            l.thFontMissing,
            style: t.text.caption.copyWith(color: t.colors.warning),
          ),
        if (info != null && info.weights.length > 1)
          InspectorRow(
            label: l.weightLabel,
            child: DropdownButton<int>(
              isExpanded: true,
              isDense: true,
              value: info.nearestWeight(font.weight),
              items: [
                for (final w in info.weights)
                  DropdownMenuItem(value: w, child: Text('$w')),
              ],
              onChanged: (w) {
                if (w != null) once({'font': info.refFor(w).toJson()});
              },
            ),
          ),
        ValueRow(
          key: const ValueKey('thumb-size'),
          label: l.thSize,
          value: layer.size,
          min: 12,
          max: 400,
          onChanged: (v) => set({'size': v}, 'size'),
          onDone: c.endEdit,
        ),
        Row(
          children: [
            for (final (a, icon, tip) in [
              ('left', Icons.format_align_left, l.thAlignLeft),
              ('center', Icons.format_align_center, l.thAlignCenter),
              ('right', Icons.format_align_right, l.thAlignRight),
            ])
              AcIconButton(
                key: ValueKey('thumb-align-$a'),
                icon: icon,
                tooltip: tip,
                selected: layer.align == a,
                onPressed: () {
                  if (layer.align != a) c.setAlign(id, a);
                },
              ),
            const Spacer(),
            FilterChip(
              key: const ValueKey('thumb-upper'),
              label: Text(l.thUpper),
              selected: layer.upper,
              onSelected: (b) => once({'upper': b ? true : null}),
            ),
          ],
        ),
        SectionTitle(l.thColour),
        FillRows(
          label: l.thColour,
          fill: layer.fill,
          onChanged: (f) => set({'fill': f.toJson()}, 'fill'),
          onDone: c.endEdit,
        ),
        if (words.length > 1) ...[
          SectionTitle(l.thWordColours),
          Text(
            l.thWordHint,
            style: t.text.caption.copyWith(color: t.colors.text2),
          ),
          const SizedBox(height: AcSpace.s2),
          Wrap(
            spacing: AcSpace.s2,
            runSpacing: AcSpace.s2,
            children: [
              for (final (i, w) in words.indexed)
                FilterChip(
                  key: ValueKey('thumb-word-$i'),
                  showCheckmark: false,
                  avatar: ColourBox(fills[i] ?? layer.fill, size: 14),
                  label: Text(layer.upper ? w.toUpperCase() : w),
                  selected: _words.contains(i),
                  onSelected: (on) =>
                      setState(() => on ? _words.add(i) : _words.remove(i)),
                ),
            ],
          ),
          if (chosen != null) ...[
            FillRows(
              label: l.thWordColours,
              fill: chosen,
              onChanged: (f) => c.setWordFill(id, _words, f, key: 'word'),
              onDone: c.endEdit,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('thumb-word-reset'),
                onPressed: () {
                  c.endEdit();
                  c.setWordFill(id, _words, null);
                },
                child: Text(l.thWordReset),
              ),
            ),
          ],
        ],
        SwitchRow(
          key: const ValueKey('thumb-outline'),
          label: l.thOutline,
          value: outline != null,
          onChanged: (on) => once({
            'outline': on ? {'width': 8, 'color': '#000000'} : null,
          }),
        ),
        if (outline != null) ...[
          InspectorRow(
            label: l.thColour,
            child: Align(
              alignment: Alignment.centerLeft,
              child: ColourButton(
                color: outline.color,
                label: l.thOutline,
                onChanged: (v) => set({
                  'outline': {'width': outline.width, 'color': thumbHex(v)},
                }, 'oc'),
                onDone: c.endEdit,
              ),
            ),
          ),
          ValueRow(
            label: l.thOutline,
            value: outline.width,
            min: 1,
            max: 30,
            onChanged: (v) => set({
              'outline': {'width': v, 'color': thumbHex(outline.color)},
            }, 'ow'),
            onDone: c.endEdit,
          ),
        ],
        shadowRows('shadow', l.thShadow, const {
          'dx': 4, 'dy': 6, 'blur': 10, 'color': '#000000B0', //
        }, true),
        shadowRows('block', l.thBlock, const {
          'dx': 0, 'dy': 12, 'color': '#000000', //
        }, false),
        SwitchRow(
          label: l.thPlate,
          value: plate != null,
          onChanged: (on) => once({
            'plate': on ? {'color': '#000000', 'radius': 12, 'pad': 16} : null,
          }),
        ),
        if (plate != null) ...[
          InspectorRow(
            label: l.thColour,
            child: Align(
              alignment: Alignment.centerLeft,
              child: ColourButton(
                color: plate.color,
                label: l.thPlate,
                onChanged: (v) => set({
                  'plate': {
                    ...(layer.json['plate']! as Map).cast<String, Object?>(),
                    'color': thumbHex(v),
                  },
                }, 'pc'),
                onDone: c.endEdit,
              ),
            ),
          ),
          for (final (k, name, v) in [
            ('radius', l.thRadius, plate.radius),
            ('pad', l.thPad, plate.pad),
          ])
            ValueRow(
              label: name,
              value: v,
              min: 0,
              max: 100,
              onChanged: (n) => set({
                'plate': {
                  ...(layer.json['plate']! as Map).cast<String, Object?>(),
                  k: n,
                },
              }, 'p$k'),
              onDone: c.endEdit,
            ),
        ],
        SectionTitle(l.thBox),
        ValueRow(
          label: l.thLineHeight,
          value: layer.lineHeight * 100,
          min: 70,
          max: 250,
          suffix: '%',
          onChanged: (v) => set({'lineHeight': v / 100}, 'lh'),
          onDone: c.endEdit,
        ),
        ValueRow(
          label: l.thSpacing,
          value: layer.letterSpacing,
          min: -10,
          max: 40,
          onChanged: (v) => set({'spacing': v}, 'ls'),
          onDone: c.endEdit,
        ),
        ValueRow(
          key: const ValueKey('thumb-curve'),
          label: l.thCurve,
          value: layer.curve * 100,
          min: -100,
          max: 100,
          onChanged: (v) => set({'curve': v / 100}, 'curve'),
          onDone: c.endEdit,
        ),
        SwitchRow(
          key: const ValueKey('thumb-same-width'),
          label: l.thSameWidth,
          value: layer.sameWidth,
          onChanged: (b) => once({'sameWidth': b ? true : null}),
        ),
        Wrap(
          spacing: AcSpace.s2,
          children: [
            for (final (m, name) in [
              (ThumbBoxMode.free, l.thBoxFree),
              (ThumbBoxMode.wrap, l.thBoxWrap),
              (ThumbBoxMode.shrink, l.thBoxShrink),
            ])
              ChoiceChip(
                label: Text(name),
                selected: layer.boxMode == m,
                onSelected: (_) => once({'boxMode': m.name}),
              ),
          ],
        ),
        if (layer.boxMode != ThumbBoxMode.free)
          ValueRow(
            label: l.thWidth,
            value: layer.boxW,
            min: 80,
            max: 2000,
            onChanged: (v) => set({'boxW': v}, 'box'),
            onDone: c.endEdit,
          ),
      ],
    );
  }
}
