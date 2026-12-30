// Thumbnail editor (F-066): a full page over the editor of the project.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../media/application/media_import_controller.dart';
import '../application/thumb_controller.dart';
import '../domain/thumb_model.dart';
import '../domain/thumb_templates.dart';
import 'thumb_canvas.dart';
import 'thumb_dialogs.dart';
import 'thumb_frame_bar.dart';
import 'thumb_layers_panel.dart';
import 'thumb_variants_panel.dart';

class ThumbnailScreen extends ConsumerStatefulWidget {
  const ThumbnailScreen({
    super.key,
    required this.projectId,
    this.subclipId,
    this.importLocator,
  });

  final String projectId;

  /// Part or child clip the thumbnail is for.
  final String? subclipId;

  /// A video to bring in first: the project was made for it.
  final String? importLocator;

  @override
  ConsumerState<ThumbnailScreen> createState() => _ThumbnailScreenState();
}

class _ThumbnailScreenState extends ConsumerState<ThumbnailScreen> {
  final _focus = FocusNode();
  final _textFocus = FocusNode();
  var _options = const ThumbCanvasOptions();
  int _tab = 0;
  bool _started = false;
  int? _startFl;

  ThumbController get _c => ref.read(thumbProvider(widget.projectId).notifier);
  ThumbState get _s => ref.read(thumbProvider(widget.projectId));

  @override
  void dispose() {
    _focus.dispose();
    _textFocus.dispose();
    super.dispose();
  }

  /// Once the project and its set are open: the video to bring in, and the
  /// variant of the part this page was opened for.
  Future<void> _start(EditorState s) async {
    if (_started) return;
    _started = true;
    final l = AppLocalizations.of(context);
    final part = s.subclipById(widget.subclipId);
    _startFl = part?.startFl;
    if (widget.importLocator case final path? when s.media.isEmpty) {
      await ref
          .read(mediaImportProvider(widget.projectId).notifier)
          .importLocators([path], toTimeline: true);
    }
    await _c.ready;
    if (!mounted || part == null || _s.tooNew) return;
    for (final v in _s.doc.variants) {
      if (v.subclipId == part.id) {
        _c.show(v.id);
        return;
      }
    }
    await _c.addFrom(
      builtInTemplates.firstWhere((t) => t.id == templateNight),
      name: part.part
          ? l.thPartName('${part.number}'.padLeft(2, '0'))
          : part.code,
      title: part.titleText.isNotEmpty ? part.titleText : part.title ?? '',
      subclipId: part.id,
    );
  }

  void _back() {
    unawaited(_c.flush());
    context.go(AppRoutes.editor(widget.projectId));
  }

  void _say(ThumbFailure f) {
    final l = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          // Above the frame bar: its buttons are the next thing to press.
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(
            AcSpace.s5,
            0,
            AcSpace.s5,
            210, //
          ),
          content: Text(switch (f) {
            ThumbFailure.frame => l.thFailFrame,
            ThumbFailure.noSource => l.thFrameLost,
            ThumbFailure.picture => l.thFailPicture,
            ThumbFailure.save => l.thFailSave,
            ThumbFailure.tooManyLayers => l.thLayersFull,
            ThumbFailure.tooManyVariants => l.thVariantsFull,
          }),
        ),
      );
  }

  Future<void> _export() async {
    if (_s.doc.variants.isEmpty) return;
    _c.endEdit();
    await showThumbExport(context, widget.projectId);
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final kb = HardwareKeyboard.instance;
    final mac =
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.iOS;
    final mod = mac ? kb.isMetaPressed : kb.isControlPressed;
    final shift = kb.isShiftPressed;
    final k = e.logicalKey;
    final typing =
        FocusManager.instance.primaryFocus?.context?.widget is EditableText;
    if (mod && k == LogicalKeyboardKey.keyE) {
      unawaited(_export());
      return KeyEventResult.handled;
    }
    if (typing) {
      if (k != LogicalKeyboardKey.escape) return KeyEventResult.ignored;
      _focus.requestFocus();
      return KeyEventResult.handled;
    }
    final v = _s.current, sel = _s.selected;
    if (mod) {
      switch (k) {
        case LogicalKeyboardKey.keyZ:
          shift ? _c.redo() : _c.undo();
        case LogicalKeyboardKey.keyY:
          _c.redo();
        case LogicalKeyboardKey.keyD:
          if (sel != null) {
            _c.duplicateLayer(sel.id);
          } else if (v != null) {
            _c.duplicateVariant(
              v.id,
              AppLocalizations.of(context).thCopyName(v.name),
            );
          }
        case LogicalKeyboardKey.bracketRight when sel != null:
          _c.moveLayer(sel.id, v!.layers.indexOf(sel) + 1);
        case LogicalKeyboardKey.bracketLeft when sel != null:
          _c.moveLayer(sel.id, v!.layers.indexOf(sel) - 1);
        default:
          return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    final d = shift ? 10.0 : 1.0;
    switch (k) {
      case LogicalKeyboardKey.arrowLeft when sel != null:
        _c.nudge(-d, 0);
      case LogicalKeyboardKey.arrowRight when sel != null:
        _c.nudge(d, 0);
      case LogicalKeyboardKey.arrowUp when sel != null:
        _c.nudge(0, -d);
      case LogicalKeyboardKey.arrowDown when sel != null:
        _c.nudge(0, d);
      case LogicalKeyboardKey.delete || LogicalKeyboardKey.backspace
          when sel != null:
        _c.endEdit();
        _c.deleteLayer(sel.id);
      case LogicalKeyboardKey.keyH when sel != null:
        _c.endEdit();
        _c.editLayer(sel.id, {'hidden': sel.hidden ? null : true});
      case LogicalKeyboardKey.tab when v != null && v.layers.isNotEmpty:
        final i = sel == null ? -1 : v.layers.indexOf(sel);
        final n = v.layers.length;
        _c.select(v.layers[sel == null ? 0 : (i + (shift ? -1 : 1)) % n].id);
      case LogicalKeyboardKey.f2 when v != null:
        unawaited(() async {
          final name = await askThumbName(
            context,
            title: AppLocalizations.of(context).thRename,
            name: v.name,
          );
          if (name != null) _c.renameVariant(v.id, name);
        }());
      case LogicalKeyboardKey.escape when sel != null:
        _c.select(null);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final editor = ref.watch(editorControllerProvider(widget.projectId)).value;
    final s = ref.watch(thumbProvider(widget.projectId));
    ref.listen(thumbProvider(widget.projectId), (a, b) {
      if (b.failure != null && !identical(a?.failure, b.failure)) {
        _say(b.failure!.what);
      }
    });
    if (editor != null && !_started) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_start(editor));
      });
    }

    final Widget body;
    if (editor == null || s.loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (s.tooNew) {
      body = AcEmptyState(icon: Icons.system_update_alt, title: l.thTooNew);
    } else {
      body = LayoutBuilder(
        builder: (context, box) =>
            box.maxWidth >= 1024 ? _wide(s, box) : _narrow(s, box),
      );
    }
    return Scaffold(
      backgroundColor: t.colors.bg,
      body: SafeArea(
        child: Focus(
          focusNode: _focus,
          autofocus: true,
          onKeyEvent: _key,
          child: Column(
            children: [
              _header(s),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(ThumbState s) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final v = s.current;
    return SizedBox(
      height: AcLayout.titleBar,
      child: AcPanel(
        border: const AcBorderSides(bottom: true),
        padding: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
        child: LayoutBuilder(
          builder: (context, box) {
            final small = box.maxWidth < 720;
            return Row(
              children: [
                if (small)
                  IconButton(
                    key: const ValueKey('thumb-back'),
                    onPressed: _back,
                    icon: const Icon(Icons.chevron_left),
                  )
                else
                  TextButton.icon(
                    key: const ValueKey('thumb-back'),
                    onPressed: _back,
                    icon: const Icon(Icons.chevron_left, size: 18),
                    label: Text(l.thBack),
                  ),
                if (!small) ...[
                  const SizedBox(width: AcSpace.s3),
                  Text(l.thTitle, style: t.text.titleS),
                ],
                const SizedBox(width: AcSpace.s3),
                if (v != null)
                  PopupMenuButton<(int, int)>(
                    key: const ValueKey('thumb-size-menu'),
                    tooltip: '',
                    onSelected: (x) {
                      _c.endEdit();
                      _c.setSize(x.$1, x.$2);
                    },
                    itemBuilder: (_) => [
                      for (final x in thumbSizes)
                        PopupMenuItem(
                          value: x,
                          child: Text('${_ratio(x)} · ${x.$1}×${x.$2}'),
                        ),
                    ],
                    child: AcChip(
                      small
                          ? '${_ratio((v.size.width.round(), v.size.height.round()))} ▾'
                          : '${v.size.width.round()}×${v.size.height.round()} ▾',
                    ),
                  ),
                const Spacer(),
                AcIconButton(
                  key: const ValueKey('thumb-undo'),
                  icon: Icons.undo,
                  tooltip: l.undo,
                  shortcut: 'Mod+Z',
                  onPressed: s.canUndo ? _c.undo : null,
                ),
                AcIconButton(
                  key: const ValueKey('thumb-redo'),
                  icon: Icons.redo,
                  tooltip: l.redo,
                  shortcut: 'Mod+Shift+Z',
                  onPressed: s.canRedo ? _c.redo : null,
                ),
                const SizedBox(width: AcSpace.s3),
                if (small)
                  AcIconButton(
                    key: const ValueKey('thumb-compare'),
                    icon: Icons.compare_outlined,
                    tooltip: l.thCompare,
                    onPressed: s.doc.variants.length < 2
                        ? null
                        : () => showThumbCompare(context, widget.projectId),
                  )
                else
                  OutlinedButton(
                    key: const ValueKey('thumb-compare'),
                    onPressed: s.doc.variants.length < 2
                        ? null
                        : () => showThumbCompare(context, widget.projectId),
                    child: Text(l.thCompare),
                  ),
                const SizedBox(width: AcSpace.s3),
                Tooltip(
                  message:
                      '${l.thExport}  '
                      '${AcKbd.format('Mod+E', defaultTargetPlatform)}',
                  child: small
                      ? IconButton.filled(
                          key: const ValueKey('thumb-export'),
                          onPressed: s.doc.variants.isEmpty ? null : _export,
                          icon: const Icon(Icons.file_download_outlined),
                        )
                      : FilledButton(
                          key: const ValueKey('thumb-export'),
                          onPressed: s.doc.variants.isEmpty ? null : _export,
                          child: Text(l.thExport),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static String _ratio((int, int) x) => switch (x) {
    (1280, 720) => '16:9',
    (1080, 1920) => '9:16',
    _ => '1:1',
  };

  Widget _tools(ThumbState s) {
    final l = AppLocalizations.of(context);
    final full = (s.current?.layers.length ?? 0) >= maxLayers;
    final blocked = s.current == null || full;
    return AcPanel(
      border: const AcBorderSides(bottom: true),
      padding: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          spacing: AcSpace.s2,
          children: [
            TextButton.icon(
              key: const ValueKey('thumb-add-text'),
              onPressed: blocked
                  ? null
                  : () {
                      _c.endEdit();
                      _c.addText(l.thNewText);
                    },
              icon: const Icon(Icons.title, size: 16),
              label: Text(l.thAddText),
            ),
            TextButton.icon(
              key: const ValueKey('thumb-add-image'),
              onPressed: blocked || s.busy
                  ? null
                  : () async {
                      final path = await pickThumbPicture(ref);
                      if (path != null) await _c.addPictureFile(path);
                    },
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 16),
              label: Text(l.thAddImage),
            ),
            PopupMenuButton<String>(
              key: const ValueKey('thumb-add-shape'),
              tooltip: '',
              enabled: !blocked,
              onSelected: (x) {
                _c.endEdit();
                _c.addShape(x);
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'rect', child: Text(l.thShapeRect)),
                PopupMenuItem(value: 'round', child: Text(l.thShapeRound)),
                PopupMenuItem(value: 'ellipse', child: Text(l.thShapeEllipse)),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
                child: Row(
                  spacing: AcSpace.s2,
                  children: [
                    const Icon(Icons.category_outlined, size: 16),
                    Text(l.thAddShape),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AcSpace.s4),
            AcIconButton(
              key: const ValueKey('thumb-snap'),
              icon: Icons.straighten,
              tooltip: l.thSnap,
              selected: _options.snap,
              onPressed: () => setState(
                () => _options = _options.copyWith(snap: !_options.snap),
              ),
            ),
            AcIconButton(
              key: const ValueKey('thumb-grid'),
              icon: Icons.grid_on,
              tooltip: l.thGrid,
              selected: _options.grid,
              onPressed: () => setState(
                () => _options = _options.copyWith(grid: !_options.grid),
              ),
            ),
            AcIconButton(
              key: const ValueKey('thumb-covered'),
              icon: Icons.picture_in_picture_alt_outlined,
              tooltip: l.thCovered,
              selected: _options.covered,
              onPressed: () => setState(
                () => _options = _options.copyWith(covered: !_options.covered),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _canvas(ThumbState s) {
    if (s.current != null) {
      // Clicks on the page take the keys away from a text field.
      return Listener(
        onPointerDown: (_) => _focus.requestFocus(),
        child: ThumbCanvas(
          projectId: widget.projectId,
          options: _options,
          onEditText: () {
            setState(() => _tab = 1);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _textFocus.requestFocus();
            });
          },
        ),
      );
    }
    final l = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AcSpace.s5),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            children: [
              AcEmptyState(
                icon: Icons.photo_size_select_actual_outlined,
                title: l.thEmptyTitle,
                description: l.thEmptyText,
                action: FilledButton(
                  key: const ValueKey('thumb-start-blank'),
                  onPressed: () => _c.addFrom(
                    builtInTemplates.firstWhere((t) => t.id == 'blank_16_9'),
                    name: freeVariantName(l, s.doc),
                  ),
                  child: Text(l.thStartBlank),
                ),
              ),
              ThumbTemplates(projectId: widget.projectId, width: 180),
            ],
          ),
        ),
      ),
    );
  }

  ThumbFrameBar get _bar => ThumbFrameBar(
    key: ValueKey('frame-bar-$_startFl'),
    projectId: widget.projectId,
    startFl: _startFl,
  );

  Widget _wide(ThumbState s, BoxConstraints box) => Column(
    children: [
      Expanded(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // With nothing made yet the layouts are in the middle.
            if (s.doc.variants.isNotEmpty)
              SizedBox(
                width: 280,
                child: AcPanel(
                  border: const AcBorderSides(right: true),
                  child: ThumbVariantsPanel(projectId: widget.projectId),
                ),
              ),
            Expanded(
              child: Column(
                children: [
                  if (s.current != null) SizedBox(height: 36, child: _tools(s)),
                  Expanded(child: _canvas(s)),
                ],
              ),
            ),
            if (s.current != null)
              SizedBox(
                width: 300,
                child: AcPanel(
                  border: const AcBorderSides(left: true),
                  child: ThumbLayersPanel(
                    projectId: widget.projectId,
                    textFocus: _textFocus,
                  ),
                ),
              ),
          ],
        ),
      ),
      if (s.current != null)
        SizedBox(
          height: math.min(196, box.maxHeight * .32),
          child: AcPanel(border: const AcBorderSides(top: true), child: _bar),
        ),
    ],
  );

  /// Page on top, one panel at a time below it.
  Widget _narrow(ThumbState s, BoxConstraints box) {
    final l = AppLocalizations.of(context);
    if (s.current == null) return _canvas(s);
    return Column(
      children: [
        SizedBox(height: math.max(140, box.maxHeight * .4), child: _canvas(s)),
        SizedBox(height: 36, child: _tools(s)),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(AcSpace.s2),
          child: Row(
            spacing: AcSpace.s2,
            children: [
              for (final (i, name) in [
                l.thFrames,
                l.thLayers,
                l.thVariants,
              ].indexed)
                ChoiceChip(
                  key: ValueKey('thumb-tab-$i'),
                  label: Text(name),
                  selected: _tab == i,
                  onSelected: (_) => setState(() => _tab = i),
                ),
            ],
          ),
        ),
        Expanded(
          child: switch (_tab) {
            1 => ThumbLayersPanel(
              projectId: widget.projectId,
              textFocus: _textFocus,
            ),
            2 => ThumbVariantsPanel(projectId: widget.projectId),
            _ => _bar,
          },
        ),
      ],
    );
  }
}
