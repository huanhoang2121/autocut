// "Nền canvas" page (F-004, flows/F-004): colour, blur of the clip, or a
// picture, for the project or for the selected clips of the main track. It
// takes the place of the inspector, like the font picker.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../media/application/media_import_controller.dart';
import '../../../media/domain/media_item.dart';
import '../../../media/presentation/media_actions.dart';
import '../../../region_layout/application/region_layout_controller.dart';
import '../../application/editor_controller.dart';
import '../../application/inspector_ui.dart';
import '../../application/media_visuals.dart';
import '../../domain/canvas_background.dart';
import '../../domain/timeline_model.dart';
import '../inspector/inspector_fields.dart';

/// Swatches of the page, two rows of ten.
const backgroundColors = [
  '#000000', '#FFFFFF', '#1A1A1A', '#4D4D4D', '#808080', //
  '#BFBFBF', '#F5F0E6', '#8B5E3C', '#5C1A1B', '#D32F2F',
  '#FF7043', '#F9D308', '#C0CA33', '#43A047', '#00695C',
  '#26C6DA', '#1E90FF', '#1A237E', '#7E57C2', '#EC407A',
];

/// Main-track clips the page works on: the one being laid out, else those
/// selected.
List<TimelineClip> backgroundClips(EditorState s, {String? layoutClipId}) {
  final ids = layoutClipId == null ? s.selection : {layoutClipId};
  return [
    for (final c in s.timeline.trackById('t_main')?.clips ?? <TimelineClip>[])
      if (ids.contains(c.id) && c.hasVideo) c,
  ];
}

String _describe(
  AppLocalizations l,
  CanvasBackground b,
  List<MediaItem> media,
) => switch (b.kind) {
  BackgroundKind.color => b.color,
  BackgroundKind.blur => l.bgBlurOf('${b.blur.round()}'),
  BackgroundKind.image =>
    media.where((m) => m.id == b.mediaId).firstOrNull?.name ?? l.bgMissing,
};

/// "Nền" in the Picture tab and the layout mode; nothing for clips that are
/// not on the main track.
class BackgroundRow extends ConsumerWidget {
  const BackgroundRow({
    super.key,
    required this.projectId,
    required this.state,
    this.layoutClipId,
  });

  final String projectId;
  final EditorState state;
  final String? layoutClipId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final clips = backgroundClips(state, layoutClipId: layoutClipId);
    if (clips.isEmpty) return const SizedBox.shrink();
    final own = clips.first.background;
    final same = clips.every((c) => c.background == own);
    final shown = own ?? state.background;
    final what = _describe(l, shown, state.media);
    return InspectorRow(
      label: l.bgShort,
      child: Row(
        children: [
          if (same && shown.kind == BackgroundKind.color) ...[
            _Swatch(color: shown.rgb, size: 16),
            const SizedBox(width: AcSpace.s2),
          ],
          Expanded(
            child: Text(
              !same
                  ? '—'
                  : own == null
                  ? l.bgOfProject(what)
                  : l.bgOwn(what),
              key: const ValueKey('background-status'),
              style: t.text.caption.copyWith(color: t.colors.text2),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          OutlinedButton(
            key: const ValueKey('background-open'),
            onPressed: () => ref
                .read(inspectorUiProvider(projectId).notifier)
                .openBackground(project: false),
            child: Text(l.bgChange),
          ),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, this.size = 22, this.selected = false});

  final Color color;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AcRadius.sm),
        border: Border.all(
          width: selected ? 2 : 1,
          color: selected ? t.colors.accent : t.colors.border,
        ),
      ),
    );
  }
}

class BackgroundPanel extends ConsumerStatefulWidget {
  const BackgroundPanel({
    super.key,
    required this.projectId,
    required this.state,
    this.compact = false,
  });

  final String projectId;
  final EditorState state;
  final bool compact;

  @override
  ConsumerState<BackgroundPanel> createState() => _BackgroundPanelState();
}

class _BackgroundPanelState extends ConsumerState<BackgroundPanel> {
  /// Picture was chosen as the kind, but there is none yet: the background
  /// stays as it is.
  bool _picking = false;
  final _hex = TextEditingController();
  final _hexFocus = FocusNode();
  bool _hexBad = false;

  /// Newest blur of a drag not sent yet, and the one on its way.
  double? _unsent;
  Future<void>? _sending;

  EditorController get _ctrl =>
      ref.read(editorControllerProvider(widget.projectId).notifier);
  InspectorUiController get _ui =>
      ref.read(inspectorUiProvider(widget.projectId).notifier);

  @override
  void dispose() {
    _hex.dispose();
    _hexFocus.dispose();
    super.dispose();
  }

  List<TimelineClip> _targets() {
    final scope = ref.read(inspectorUiProvider(widget.projectId)).background;
    return scope == BackgroundScope.project ? const [] : _clips;
  }

  List<TimelineClip> get _clips => backgroundClips(
    widget.state,
    layoutClipId: ref.read(layoutEditProvider(widget.projectId)).clipId,
  );

  Future<bool> _set(CanvasBackground? b) {
    final clips = _targets();
    if (_picking) setState(() => _picking = false);
    return _ctrl.setBackground(
      b,
      clipIds: clips.isEmpty ? null : [for (final c in clips) c.id],
    );
  }

  Future<void> _drain() async {
    while (_unsent != null && mounted) {
      final v = _unsent!;
      _unsent = null;
      await _set(CanvasBackground.blur(v));
    }
    _sending = null;
  }

  Future<void> _everywhere(CanvasBackground b) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ctrl = _ctrl;
    if (!await ctrl.setBackgroundEverywhere(b)) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l.bgEverywhereDone),
          action: SnackBarAction(label: l.undoAction, onPressed: ctrl.undo),
        ),
      );
  }

  void _commitHex() {
    final c = CanvasBackground.parseHex(_hex.text);
    setState(() => _hexBad = c == null);
    if (c != null) _set(CanvasBackground.color(c));
  }

  /// Files picked here join the media pool; the first new picture is used.
  Future<void> _import() async {
    if (ref.read(mediaImportProvider(widget.projectId)).running) return;
    Set<String> pictures() => {
      for (final m
          in ref
                  .read(editorControllerProvider(widget.projectId))
                  .value
                  ?.media ??
              const <MediaItem>[])
        if (m.kind == MediaKind.image) m.id,
    };
    final before = pictures();
    await pickAndImportMedia(context, ref, widget.projectId);
    if (!mounted) return;
    final added = pictures().difference(before);
    if (added.isNotEmpty) await _set(CanvasBackground.image(added.first));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = widget.state;
    final scope = ref.watch(
      inspectorUiProvider(widget.projectId).select((u) => u.background),
    );
    final clips = _clips;
    final onProject = scope == BackgroundScope.project || clips.isEmpty;
    final own = onProject ? null : clips.first.background;
    final shown = onProject ? s.background : own ?? s.background;
    final same =
        onProject ||
        clips.every((c) => (c.background ?? s.background) == shown);
    final sameKind =
        same ||
        clips.every((c) => (c.background ?? s.background).kind == shown.kind);
    final anyOwn = !onProject && clips.any((c) => c.background != null);
    final kind = _picking
        ? BackgroundKind.image
        : sameKind
        ? shown.kind
        : null;
    if (!_hexFocus.hasFocus && !_hexBad) {
      _hex.text = same && shown.kind == BackgroundKind.color ? shown.color : '';
    }
    final note = t.text.caption.copyWith(color: t.colors.text3);
    final hasMain = s.timeline.trackById('t_main')?.clips.isNotEmpty ?? false;
    final ownCount = _ctrl.ownBackgrounds.length;

    final Widget controls = switch (kind) {
      null => Text(l.valuesDiffer, style: note),
      BackgroundKind.color => _colors(l, t, same ? shown : null),
      BackgroundKind.blur => _blur(l, note, same ? shown.blur : null, hasMain),
      BackgroundKind.image => _images(
        l,
        t,
        same && shown.kind == BackgroundKind.image ? shown.mediaId : null,
      ),
    };

    final height = widget.compact ? AcLayout.mobileTouchTarget : 32.0;
    return Column(
      key: const ValueKey('background-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('background-back'),
            onPressed: _ui.closeBackground,
            icon: const Icon(Icons.chevron_left, size: 18),
            label: Text(l.bgTitle, style: t.text.titleS),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(t.panelPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (clips.isNotEmpty) ...[
                  Text(l.bgApplyTo, style: t.text.label),
                  const SizedBox(height: AcSpace.s2),
                  SizedBox(
                    height: height,
                    child: SegmentedButton<bool>(
                      key: const ValueKey('background-scope'),
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: false,
                          label: Text(
                            clips.length == 1
                                ? l.bgScopeClip
                                : l.bgScopeClips('${clips.length}'),
                          ),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text(l.bgScopeProject),
                        ),
                      ],
                      selected: {onProject},
                      onSelectionChanged: (v) {
                        setState(() {
                          _picking = false;
                          _hexBad = false;
                        });
                        _ui.openBackground(project: v.first);
                      },
                    ),
                  ),
                  if (!onProject && !anyOwn)
                    Padding(
                      padding: const EdgeInsets.only(top: AcSpace.s2),
                      child: Text(l.bgUsesProject, style: note),
                    ),
                  const SizedBox(height: AcSpace.s4),
                ] else
                  Padding(
                    padding: const EdgeInsets.only(bottom: AcSpace.s3),
                    child: Text(
                      '${l.bgApplyTo}: ${l.bgScopeProject}',
                      style: t.text.label,
                    ),
                  ),
                SizedBox(
                  height: height,
                  child: SegmentedButton<BackgroundKind>(
                    key: const ValueKey('background-kind'),
                    showSelectedIcon: false,
                    emptySelectionAllowed: true,
                    segments: [
                      ButtonSegment(
                        value: BackgroundKind.color,
                        label: Text(
                          l.bgColor,
                          key: const ValueKey('background-kind-color'),
                        ),
                      ),
                      ButtonSegment(
                        value: BackgroundKind.blur,
                        label: Text(
                          l.bgBlur,
                          key: const ValueKey('background-kind-blur'),
                        ),
                      ),
                      ButtonSegment(
                        value: BackgroundKind.image,
                        label: Text(
                          l.bgImage,
                          key: const ValueKey('background-kind-image'),
                        ),
                      ),
                    ],
                    selected: {?kind},
                    onSelectionChanged: (v) {
                      if (v.isEmpty) return;
                      setState(() => _hexBad = false);
                      switch (v.first) {
                        case BackgroundKind.color:
                          _set(CanvasBackground.black);
                        case BackgroundKind.blur:
                          _set(
                            const CanvasBackground.blur(
                              CanvasBackground.defaultBlur,
                            ),
                          );
                        case BackgroundKind.image:
                          setState(() => _picking = true);
                      }
                    },
                  ),
                ),
                const SizedBox(height: AcSpace.s4),
                controls,
                if (!onProject &&
                    clips.every((c) => coversCanvas(c, s.canvasSize)))
                  Padding(
                    padding: const EdgeInsets.only(top: AcSpace.s3),
                    child: Text(
                      l.bgCovered,
                      key: const ValueKey('background-covered'),
                      style: t.text.caption.copyWith(color: t.colors.info),
                    ),
                  ),
                const SizedBox(height: AcSpace.s5),
                if (onProject && ownCount > 0)
                  Text(l.bgOwnCount('$ownCount'), style: note),
                Wrap(
                  spacing: AcSpace.s3,
                  runSpacing: AcSpace.s2,
                  children: [
                    if (!onProject)
                      OutlinedButton(
                        key: const ValueKey('background-use-project'),
                        onPressed: anyOwn ? () => _set(null) : null,
                        child: Text(l.bgUseProject),
                      ),
                    if (hasMain)
                      OutlinedButton(
                        key: const ValueKey('background-everywhere'),
                        onPressed: same && !_picking
                            ? () => _everywhere(shown)
                            : null,
                        child: Text(l.bgEverywhere),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _colors(AppLocalizations l, AcTokens t, CanvasBackground? now) {
    final target = widget.compact ? AcLayout.mobileTouchTarget : 26.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          children: [
            for (final c in backgroundColors)
              Semantics(
                button: true,
                label: c,
                child: InkWell(
                  key: ValueKey('background-color-$c'),
                  onTap: () {
                    _hexBad = false;
                    _set(CanvasBackground.color(c));
                  },
                  child: SizedBox.square(
                    dimension: target,
                    child: Center(
                      child: _Swatch(
                        color: CanvasBackground.color(c).rgb,
                        size: widget.compact ? 30 : 22,
                        selected: now?.color == c,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AcSpace.s3),
        InspectorRow(
          label: l.bgHex,
          child: Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 110,
              height: t.controlHeight,
              child: TextField(
                key: const ValueKey('background-hex'),
                controller: _hex,
                focusNode: _hexFocus,
                style: t.text.monoS.copyWith(color: t.colors.text1),
                onSubmitted: (_) => _commitHex(),
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: '#RRGGBB',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: AcSpace.s3,
                    vertical: AcSpace.s2,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_hexBad)
          Text(
            l.bgHexBad,
            style: t.text.caption.copyWith(color: t.colors.warning),
          ),
      ],
    );
  }

  Widget _blur(
    AppLocalizations l,
    TextStyle note,
    double? blur,
    bool hasMain,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      InspectorRow(
        label: l.bgBlurAmount,
        child: Row(
          children: [
            Expanded(
              child: GestureSlider(
                key: const ValueKey('background-blur'),
                value: blur ?? CanvasBackground.defaultBlur,
                min: CanvasBackground.minBlur,
                max: CanvasBackground.maxBlur,
                onStart: () => _ctrl.beginGesture('Background'),
                onChanged: (v) {
                  _unsent = v.roundToDouble();
                  _sending ??= _drain();
                },
                onEnd: () async {
                  final ctrl = _ctrl;
                  await _sending;
                  await ctrl.endGesture();
                },
              ),
            ),
            NumberField(
              key: const ValueKey('background-blur-field'),
              value: blur,
              suffix: 'px',
              min: CanvasBackground.minBlur,
              max: CanvasBackground.maxBlur,
              onCommit: (v) => _set(CanvasBackground.blur(v.roundToDouble())),
            ),
          ],
        ),
      ),
      Text(hasMain ? l.bgBlurHint : l.bgBlurNoClip, style: note),
    ],
  );

  Widget _images(AppLocalizations l, AcTokens t, String? now) {
    final pictures = [
      for (final m in widget.state.media)
        if (m.kind == MediaKind.image) m,
    ];
    final used = pictures.where((m) => m.id == now).firstOrNull;
    final missing = now != null && (used == null || used.offline);
    final text = used?.name ?? (now == null ? l.bgPick : l.bgMissing);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DragTarget<MediaDragData>(
          onWillAcceptWithDetails: (d) => d.data.kind == MediaKind.image,
          onAcceptWithDetails: (d) =>
              _set(CanvasBackground.image(d.data.mediaId)),
          builder: (context, over, _) => Container(
            key: const ValueKey('background-image'),
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AcRadius.md),
              color: over.isEmpty ? t.colors.surface2 : t.colors.accentSoft,
              border: Border.all(
                color: missing ? t.colors.warning : t.colors.border,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  missing
                      ? Icons.broken_image_outlined
                      : Icons.wallpaper_outlined,
                  size: 24,
                  color: missing ? t.colors.warning : t.colors.text2,
                ),
                const SizedBox(width: AcSpace.s3),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(text, overflow: TextOverflow.ellipsis),
                      if (missing && used != null)
                        Text(
                          l.bgMissing,
                          style: t.text.caption.copyWith(
                            color: t.colors.warning,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AcSpace.s3),
        if (pictures.isNotEmpty) ...[
          Text(
            l.bgFromPool,
            style: t.text.caption.copyWith(color: t.colors.text3),
          ),
          const SizedBox(height: AcSpace.s2),
          Wrap(
            spacing: AcSpace.s2,
            runSpacing: AcSpace.s2,
            children: [
              for (final m in pictures)
                _PictureTile(
                  projectId: widget.projectId,
                  item: m,
                  selected: m.id == now,
                  onTap: () => _set(CanvasBackground.image(m.id)),
                ),
            ],
          ),
          const SizedBox(height: AcSpace.s3),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const ValueKey('background-import'),
            onPressed: _import,
            icon: const Icon(Icons.add, size: 16),
            label: Text(l.bgImport),
          ),
        ),
      ],
    );
  }
}

class _PictureTile extends ConsumerWidget {
  const _PictureTile({
    required this.projectId,
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final String projectId;
  final MediaItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.ac;
    final visuals = ref.watch(mediaVisualsProvider(projectId));
    final media = VisualMedia(
      locator: item.locator,
      fingerprint: item.fingerprint,
      isImage: true,
    );
    return Tooltip(
      message: item.name,
      child: InkWell(
        key: ValueKey('background-pick-${item.id}'),
        onTap: item.offline ? null : onTap,
        child: Container(
          width: 56,
          height: 56,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AcRadius.sm),
            border: Border.all(
              width: 2,
              color: selected ? t.colors.accent : t.colors.border,
            ),
          ),
          child: ListenableBuilder(
            listenable: visuals,
            builder: (context, _) {
              final image = visuals.thumbnail(media, 0, timeline: false);
              return image == null
                  ? ColoredBox(
                      color:
                          visuals.placeholder(media, 0, t.brightness) ??
                          t.colors.surface3,
                    )
                  : RawImage(image: image, fit: BoxFit.cover);
            },
          ),
        ),
      ),
    );
  }
}
