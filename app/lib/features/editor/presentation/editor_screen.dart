// Editor (docs/02-design/screens/editor.html, design-system.md 6.1, 7).
// Opens the project through EditorController. Timeline (FE-6), media pool +
// import (FE-5), clip inspector + fake preview with transform box (FE-7).
// The engine preview texture arrives with FE-8.

import 'dart:async';
import 'dart:math' as math;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/partial_media_chip.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../media/application/media_import_controller.dart';
import '../../media/presentation/media_actions.dart';
import '../../media/presentation/media_panel.dart';
import '../../media/presentation/relink_actions.dart';
import '../../music/presentation/banned_music_notice.dart';
import '../../music/presentation/music_panel.dart';
import '../../music_region/application/region_edit.dart';
import '../../music_region/application/region_ui.dart';
import '../../music_region/presentation/region_actions.dart';
import '../../music_region/presentation/region_panel.dart';
import '../../music_volume/application/auto_volume.dart';
import '../../music_volume/presentation/auto_volume_panel.dart';
import '../../profanity/application/profanity_controller.dart';
import '../../profanity/presentation/profanity_actions.dart';
import '../../profanity/presentation/profanity_panel.dart';
import '../../project_package/application/package_job.dart';
import '../../project_package/presentation/package_dialog.dart';
import '../../projects/application/projects_controller.dart';
import '../../region_layout/application/region_layout_controller.dart';
import '../../region_layout/presentation/layout_actions.dart';
import '../../region_layout/presentation/layout_panel.dart';
import '../../voiceover/application/voice_controller.dart';
import '../../voiceover/presentation/voice_page.dart';
import '../application/editor_controller.dart';
import '../application/playback_controller.dart';
import '../application/inspector_ui.dart';
import '../domain/timeline_geometry.dart';
import 'background/background_panel.dart';
import 'engine_error_text.dart';
import 'inspector/clip_inspector.dart';
import 'inspector/motion_tab.dart';
import 'preview/preview_canvas.dart';
import '../../captions/application/captions_controller.dart';
import '../../captions/presentation/caption_actions.dart';
import '../../captions/presentation/caption_panel.dart';
import '../../talkshow/application/shared_mutes.dart';
import '../../talkshow/application/talkshow_controller.dart';
import '../../talkshow/application/talkshow_settings.dart';
import '../../talkshow/presentation/shared_mutes_notice.dart';
import 'subclips/subclip_actions.dart';
import 'subclips/subclip_panels.dart';
import 'text/missing_fonts.dart';
import 'timeline/timeline_view.dart';

class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key, required this.projectId});

  /// Project folder name under `<AppData>/Autocut/projects/`.
  final String projectId;

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  final _timelineKey = GlobalKey<TimelineViewState>();
  final _timelineAreaKey = GlobalKey();
  StreamSubscription<EngineException>? _errorSub;
  StreamSubscription<int>? _goneSub;
  StreamSubscription<void>? _partialSub;
  bool _partialShown = false;
  bool _dragging = false;
  bool _dragOverTimeline = false;
  bool _dragOverLayers = false;

  static bool get _apple =>
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.iOS;

  static bool get _desktop =>
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.linux;

  EditorController get _ctrl =>
      ref.read(editorControllerProvider(widget.projectId).notifier);

  /// Has the focus while no field does, so that shortcuts work.
  final _keys = FocusNode(debugLabel: 'editor keys');

  /// A field that gives up the focus (Enter) leaves it with the page: take
  /// it back, else no shortcut would work until the next click.
  void _onFocusChange() {
    final scope = _keys.enclosingScope;
    if (scope != null && scope.hasPrimaryFocus) _keys.requestFocus();
  }

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocusChange);
    _lifecycle = AppLifecycleListener(
      onStateChange: (s) => _voice.onAppState(s),
    );
  }

  /// The microphone goes off when the app leaves the screen.
  late final AppLifecycleListener _lifecycle;

  @override
  void dispose() {
    _lifecycle.dispose();
    FocusManager.instance.removeListener(_onFocusChange);
    _keys.dispose();
    _errorSub?.cancel();
    _goneSub?.cancel();
    _partialSub?.cancel();
    super.dispose();
  }

  /// The first time a project of the automatic talkshow is open, swear words
  /// are looked for and shown; nothing is applied (F-063 12). It is tried
  /// again the next time when it could not be done.
  Future<void> _firstScan() async {
    final pending = ref.read(pendingScansProvider);
    if (!pending.contains(widget.projectId)) return;
    final scans = ref.read(pendingScansProvider.notifier);
    // After this frame: the panel must not open while the page is built.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    if (await _profanity.scan()) scans.done(widget.projectId);
  }

  Future<void> _openExport() async {
    await _voice.close();
    if (!mounted) return;
    // Typing in progress is kept, a font only being tried is not exported.
    await _ctrl.settleText();
    if (mounted) context.go(AppRoutes.export(widget.projectId));
  }

  Future<void> _openThumbnail() async {
    await _voice.close();
    if (!mounted) return;
    await _ctrl.settleText();
    if (mounted) context.go(AppRoutes.thumbnail(widget.projectId));
  }

  Future<void> _exportPackage() async {
    await _voice.close();
    final name = ref
        .read(editorControllerProvider(widget.projectId))
        .value
        ?.name;
    if (!mounted || name == null) return;
    await showPackageExport(
      context,
      folder: widget.projectId,
      projectName: name,
    );
  }

  /// The newest message replaces the one on screen instead of queueing.
  ScaffoldMessengerState get _messenger =>
      ScaffoldMessenger.of(context)..hideCurrentSnackBar();

  SubclipActions get _subclips =>
      SubclipActions(context, ref, widget.projectId);

  ProfanityActions get _profanity =>
      ProfanityActions(context, ref, widget.projectId);

  CaptionActions get _captions =>
      CaptionActions(context, ref, widget.projectId);

  Future<void> _addTitle() async {
    final l = AppLocalizations.of(context);
    final id = await _ctrl.addTitle(l.titleDefault);
    if (id == null || !mounted) return;
    ref.read(inspectorUiProvider(widget.projectId).notifier).editNewText(id);
  }

  VoiceController get _voice =>
      ref.read(voiceProvider(widget.projectId).notifier);

  /// Shift+M: the Music panel with its search focused (F-018 6).
  void _openMusic() {
    ref
        .read(inspectorUiProvider(widget.projectId).notifier)
        .openMusic(search: true);
    final wc = AcWindowClass.of(MediaQuery.sizeOf(context).width);
    if (!wc.isDesktopLayout) showMusicSheet(context, widget.projectId);
  }

  void _openVoice() =>
      ref.read(inspectorUiProvider(widget.projectId).notifier).openVoice();

  Future<void> _leave() async {
    // A recording in progress is kept.
    await _voice.close();
    if (!mounted) return;
    // Refresh the list (name/duration/modified changed while editing).
    ref.invalidate(projectsControllerProvider);
    context.go(AppRoutes.home);
  }

  /// Back to the live this project was made from (F-063 13).
  Future<void> _openLive(String id) async {
    await _voice.close();
    if (!mounted) return;
    ref.invalidate(projectsControllerProvider);
    ref.read(talkshowSelectedProvider.notifier).select(id);
    context.go(AppRoutes.talkshowReview(id));
  }

  void _import({bool toTimeline = false}) => pickAndImportMedia(
    context,
    ref,
    widget.projectId,
    toTimeline: toTimeline,
  );

  SingleActivator _mod(LogicalKeyboardKey k, {bool shift = false}) =>
      SingleActivator(k, control: !_apple, meta: _apple, shift: shift);

  Map<ShortcutActivator, VoidCallback> _bindings(EditorState s) => {
    _mod(LogicalKeyboardKey.keyE): _openExport,
    _mod(LogicalKeyboardKey.keyI): _import,
    _mod(LogicalKeyboardKey.keyH, shift: true): _subclips.autocut,
    _mod(LogicalKeyboardKey.keyN, shift: true): _subclips.create,
    _mod(LogicalKeyboardKey.keyT, shift: true): _captions.generate,
    _mod(LogicalKeyboardKey.keyB, shift: true): _profanity.scan,
    const SingleActivator(LogicalKeyboardKey.keyM): _profanity.muteHere,
    _mod(LogicalKeyboardKey.keyE, shift: true): _subclips.export,
    const SingleActivator(LogicalKeyboardKey.keyI): _ctrl.markIn,
    const SingleActivator(LogicalKeyboardKey.keyO): _ctrl.markOut,
    const SingleActivator(LogicalKeyboardKey.keyX, alt: true): () =>
        _ctrl.setRange(null),
    if (s.subclipId case final id?)
      const SingleActivator(LogicalKeyboardKey.f2): () => _subclips.rename(id),
    _mod(LogicalKeyboardKey.keyZ): _ctrl.undo,
    _mod(LogicalKeyboardKey.keyZ, shift: true): _ctrl.redo,
    _mod(LogicalKeyboardKey.keyY): _ctrl.redo,
    const SingleActivator(LogicalKeyboardKey.delete): _delete,
    const SingleActivator(LogicalKeyboardKey.backspace): _delete,
    const SingleActivator(LogicalKeyboardKey.escape): () {
      if (!_regionUi.back() && !_volumes.back()) _ctrl.clearSelection();
    },
    const SingleActivator(LogicalKeyboardKey.keyV): () =>
        _regionUi.setTool(false),
    const SingleActivator(LogicalKeyboardKey.keyG): _regionTool,
    const SingleActivator(LogicalKeyboardKey.keyG, shift: true):
        _regions.createFromRange,
    const SingleActivator(LogicalKeyboardKey.keyR): _regions.replace,
    for (final (i, k) in const [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
    ].indexed)
      SingleActivator(k): () => _regions.styleKey(i + 1),
    const SingleActivator(LogicalKeyboardKey.keyS): _ctrl.splitAtPlayhead,

    const SingleActivator(LogicalKeyboardKey.keyT, shift: true): () =>
        _openSpeed(s),
    const SingleActivator(LogicalKeyboardKey.keyM, shift: true): _openMusic,
    const SingleActivator(LogicalKeyboardKey.keyV, shift: true): _openVoice,
    // The region when one is selected, else the motion of a text (F-016).
    const SingleActivator(LogicalKeyboardKey.keyP): () {
      if (!_regions.listen()) tryMotion(ref, widget.projectId);
    },
    const SingleActivator(LogicalKeyboardKey.keyP, shift: true): () =>
        addPickedLayer(
          context,
          ref,
          widget.projectId,
          ref.read(inspectorUiProvider(widget.projectId)).mediaId,
        ),
    _mod(LogicalKeyboardKey.bracketRight): () => _ctrl.reorderSelection('up'),
    _mod(LogicalKeyboardKey.bracketLeft): () => _ctrl.reorderSelection('down'),
    _mod(LogicalKeyboardKey.keyB): () =>
        openLayout(context, ref, widget.projectId),
    _mod(LogicalKeyboardKey.keyD): _ctrl.duplicateSelection,
    _mod(LogicalKeyboardKey.equal): () =>
        _timelineKey.currentState?.zoomBy(1.5),
    _mod(LogicalKeyboardKey.minus): () =>
        _timelineKey.currentState?.zoomBy(1 / 1.5),
    const SingleActivator(LogicalKeyboardKey.keyZ, shift: true): () =>
        _timelineKey.currentState?.zoomToFit(),
  };

  RegionActions get _regions => RegionActions(context, ref, widget.projectId);
  RegionUiController get _regionUi =>
      ref.read(regionUiProvider(widget.projectId).notifier);

  AutoVolumeController get _volumes =>
      ref.read(autoVolumeProvider(widget.projectId).notifier);

  /// The innermost thing selected: a volume point, a region, the clips.
  void _delete() {
    if (_volumes.deletePoint() || _regions.remove()) return;
    _ctrl.deleteSelection();
  }

  /// G: draw on the waveform; on phones the two handles.
  void _regionTool() {
    if (AcWindowClass.of(MediaQuery.sizeOf(context).width).isCompact) {
      return _regions.openHandles();
    }
    _regionUi.setTool(!ref.read(regionUiProvider(widget.projectId)).tool);
  }

  /// `Q` is held to hear the original (F-055 7).
  KeyEventResult _onOriginalKey(KeyEvent e, {required bool typing}) {
    if (e.logicalKey != LogicalKeyboardKey.keyQ) return KeyEventResult.ignored;
    if (e is KeyUpEvent) {
      _regions.stopOriginal();
      return KeyEventResult.ignored;
    }
    final keys = HardwareKeyboard.instance;
    if (typing ||
        keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isAltPressed ||
        ref.read(selectedRegionsProvider(widget.projectId)).isEmpty) {
      return KeyEventResult.ignored;
    }
    if (e is KeyDownEvent) _regions.playOriginal();
    return KeyEventResult.handled;
  }

  /// Shift+T (F-009): the Speed tab with its number field focused.
  void _openSpeed(EditorState s) {
    final clips = [for (final id in s.selection) ?s.timeline.clipById(id)];
    if (!clips.any((c) => c.hasSpeed)) {
      _messenger.showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).speedNeedClip)),
      );
      return;
    }
    ref.read(inspectorUiProvider(widget.projectId).notifier)
      ..closeBackground()
      ..openSpeed(clips.length == 1 ? clips.first.kind : 'multi');
  }

  /// A text field has the focus: editing keys belong to it.
  static bool get _typing {
    final focus = FocusManager.instance.primaryFocus?.context;
    return focus != null &&
        (focus.widget is EditableText ||
            focus.findAncestorWidgetOfExactType<EditableText>() != null);
  }

  /// Runs the matching shortcut. While typing only the app-wide ones work
  /// (design-system 8.5): Backspace, S or Mod+Z must not change the clip.
  KeyEventResult _onShortcutKey(EditorState s, KeyEvent e) {
    final typing = _typing;
    final ui = ref.read(inspectorUiProvider(widget.projectId).notifier);
    if (!typing &&
        e is KeyDownEvent &&
        e.logicalKey == LogicalKeyboardKey.escape &&
        ui.backgroundOpen) {
      ui.closeBackground();
      return KeyEventResult.handled;
    }
    if (_onOriginalKey(e, typing: typing) == KeyEventResult.handled) {
      return KeyEventResult.handled;
    }
    final layout = ref.read(layoutEditProvider(widget.projectId).notifier);
    if (!typing && layout.clip != null) {
      final r = onLayoutKey(layout, e);
      if (r == KeyEventResult.handled) return r;
    }
    for (final MapEntry(key: activator, value: run) in _bindings(s).entries) {
      if (!activator.accepts(e, HardwareKeyboard.instance)) continue;
      final appWide =
          activator is SingleActivator &&
          (activator.control || activator.meta) &&
          (activator.shift
              ? e.logicalKey == LogicalKeyboardKey.keyT ||
                    e.logicalKey == LogicalKeyboardKey.keyB
              : e.logicalKey == LogicalKeyboardKey.keyE ||
                    e.logicalKey == LogicalKeyboardKey.keyI);
      if (typing && !appWide) {
        return KeyEventResult.ignored;
      }
      run();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Space play/pause, ←/→ one frame, Shift+←/→ one second, Home/End
  /// (F-007, design-system 8.5; J/K/L wait for Q-F007-2). Ignored while a
  /// text field has focus so typing and caret movement keep working.
  KeyEventResult _onTransportKey(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    // Before all others, also Space.
    if (ref.read(inspectorUiProvider(widget.projectId)).voice) {
      final r = onVoiceKey(ref, widget.projectId, e, typing: _typing);
      if (r == KeyEventResult.handled) return r;
    }
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return KeyEventResult.ignored;
    }
    if (_typing) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final playback = ref.read(
      playbackControllerProvider(widget.projectId).notifier,
    );
    final shift = HardwareKeyboard.instance.isShiftPressed;
    void step(int frames) {
      playback.stopForStep();
      _ctrl.stepFrames(frames);
    }

    final s = ref.read(editorControllerProvider(widget.projectId)).value;
    final fps = s == null ? 30 : s.timeline.fps.num / s.timeline.fps.den;
    final second = math.max(1, fps.round());
    if (k == LogicalKeyboardKey.space) {
      if (e is KeyDownEvent) playback.toggle();
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      step(shift ? -second : -1);
    } else if (k == LogicalKeyboardKey.arrowRight) {
      step(shift ? second : 1);
    } else if (k == LogicalKeyboardKey.home && e is KeyDownEvent) {
      playback.stopForStep();
      _ctrl.setPlayhead(0);
    } else if (k == LogicalKeyboardKey.end && e is KeyDownEvent) {
      step(1 << 30);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  bool _overTimeline(Offset global) {
    final box =
        _timelineAreaKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return false;
    return (box.localToGlobal(Offset.zero) & box.size).contains(global);
  }

  /// Files dropped from the OS (desktop, F-002 1): on the timeline they are
  /// added at the playhead, elsewhere only to the media pool.
  Future<void> _onDrop(DropDoneDetails d) async {
    setState(() {
      _dragging = false;
      _dragOverTimeline = false;
      _dragOverLayers = false;
    });
    final paths = [for (final f in d.files) f.path];
    if (paths.isEmpty ||
        ref.read(voiceProvider(widget.projectId)).phase.locks) {
      return;
    }
    final layer = _timelineKey.currentState?.layerDropAt(d.globalPosition);
    await importMediaLocators(
      context,
      ref,
      widget.projectId,
      paths,
      toTimeline: _overTimeline(d.globalPosition),
      layersAt: layer?.atFl,
      layerTrackId: layer?.trackId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    final async = ref.watch(editorControllerProvider(widget.projectId));
    // Keep the import controller alive for the whole editor session.
    ref.watch(mediaImportProvider(widget.projectId).select((s) => s.running));
    // Used by keys and rows: must outlive the call that started it.
    ref.watch(muteEditorProvider(widget.projectId));
    ref.watch(regionEditorProvider(widget.projectId));
    ref.watch(selectedRegionsProvider(widget.projectId));
    // A recognition goes on while its panel is closed.
    ref.watch(captionJobProvider(widget.projectId).select((s) => s.running));
    ref.watch(scanProvider(widget.projectId).select((s) => s.job.running));
    ref.watch(autoVolumeProvider(widget.projectId).select((s) => s.applying));
    ref.watch(selectedPointProvider(widget.projectId));
    // Kept while a dialog of the layout mode is open.
    ref.watch(layoutEditProvider(widget.projectId).select((s) => s.clipId));
    // Kept for the whole session; the microphone follows the page.
    ref.watch(voiceProvider(widget.projectId).select((v) => v.phase));
    ref.listen(inspectorUiProvider(widget.projectId).select((u) => u.voice), (
      _,
      open,
    ) {
      open ? _voice.open() : _voice.close();
    });
    ref.listen(layoutEditProvider(widget.projectId).select((s) => s.clipId), (
      _,
      clipId,
    ) {
      if (clipId == null) return;
      ref.read(inspectorUiProvider(widget.projectId).notifier).closeVoice();
    });
    _voice.nameOf = (taken) => nextVoiceName(l, taken);
    ref.listen(editorControllerProvider(widget.projectId), (prev, next) {
      if (prev?.hasValue != true && next.hasValue) {
        _voice.findLost();
        unawaited(_firstScan());
        _errorSub?.cancel();
        _errorSub = _ctrl.errors.listen((e) {
          if (!mounted) return;
          _messenger.showSnackBar(
            SnackBar(
              content: Text(
                engineErrorText(
                  l,
                  e,
                  subclips: ref
                      .read(editorControllerProvider(widget.projectId))
                      .value
                      ?.subclips,
                ),
              ),
            ),
          );
        });
        _partialSub?.cancel();
        _partialSub = _ctrl.partialMedia.listen((_) {
          // Already on screen, or waiting to be: no second one behind it.
          if (!mounted || _partialShown) return;
          _partialShown = true;
          _messenger
              .showSnackBar(
                SnackBar(
                  key: const ValueKey('partial-media-limit'),
                  content: Text(l.partialMediaLimit),
                ),
              )
              .closed
              .whenComplete(() => _partialShown = false);
        });
        _goneSub?.cancel();
        _goneSub = _ctrl.subclipsGone.listen((n) {
          if (!mounted) return;
          _messenger.showSnackBar(
            SnackBar(
              content: Text(l.subclipGone('$n')),
              action: SnackBarAction(label: l.undo, onPressed: _ctrl.undo),
            ),
          );
        });
      }
    });

    final Widget body;
    switch (async) {
      case AsyncData(:final value):
        final editor = Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (_, e) => _onShortcutKey(value, e),
          child: Focus(
            focusNode: _keys,
            autofocus: true,
            onKeyEvent: _onTransportKey,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wc = AcWindowClass.of(constraints.maxWidth);
                final Widget titleBar = VoiceShield(
                  projectId: widget.projectId,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TitleBar(
                        state: value,
                        compact: wc.isCompact,
                        onBack: _leave,
                        onExport: _openExport,
                        onThumbnail: _openThumbnail,
                        projectId: widget.projectId,
                        onExportPackage: _exportPackage,
                        onOpenLive: _openLive,
                        onUndo: _ctrl.undo,
                        onRedo: _ctrl.redo,
                        onBackground: () => ref
                            .read(
                              inspectorUiProvider(widget.projectId).notifier,
                            )
                            .openBackground(project: true),
                      ),
                      MissingFontsNotice(
                        projectId: widget.projectId,
                        state: value,
                      ),
                      LostRecordingsNotice(projectId: widget.projectId),
                      BannedMusicNotice(projectId: widget.projectId),
                      SharedMutesNotice(projectId: widget.projectId),
                    ],
                  ),
                );
                final timeline = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    VoiceShield(
                      projectId: widget.projectId,
                      child: MissingMediaBanner(
                        projectId: widget.projectId,
                        state: value,
                      ),
                    ),
                    Expanded(
                      child: KeyedSubtree(
                        key: _timelineAreaKey,
                        child: VoiceShield(
                          projectId: widget.projectId,
                          child: TimelineView(
                            key: _timelineKey,
                            projectFolder: widget.projectId,
                            compact: wc.isCompact,
                            onAddTitle: _addTitle,
                            onRecord: _openVoice,
                            emptyState: _EmptyTimeline(
                              onImport: () => _import(toTimeline: true),
                              desktop: _desktop,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
                if (wc.isCompact) {
                  return _CompactLayout(
                    titleBar: titleBar,
                    state: value,
                    timeline: timeline,
                    projectId: widget.projectId,
                    onAddTitle: _addTitle,
                  );
                }
                return _WideLayout(
                  titleBar: titleBar,
                  state: value,
                  windowClass: wc,
                  height: constraints.maxHeight,
                  timeline: timeline,
                  projectId: widget.projectId,
                  onAddTitle: _addTitle,
                );
              },
            ),
          ),
        );
        body = !_desktop || kIsWeb
            ? editor
            : DropTarget(
                onDragEntered: (_) => setState(() => _dragging = true),
                onDragUpdated: (d) {
                  final over = _overTimeline(d.globalPosition);
                  final layer =
                      _timelineKey.currentState?.layerDropAt(
                        d.globalPosition,
                      ) !=
                      null;
                  if (over != _dragOverTimeline || layer != _dragOverLayers) {
                    setState(() {
                      _dragOverTimeline = over;
                      _dragOverLayers = layer;
                    });
                  }
                },
                onDragExited: (_) => setState(() => _dragging = false),
                onDragDone: _onDrop,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    editor,
                    if (_dragging)
                      IgnorePointer(
                        child: ColoredBox(
                          color: t.colors.accent.withValues(alpha: 0.08),
                          child: Center(
                            child: AcChip(
                              _dragOverLayers
                                  ? '＋ ${l.layerNew}'
                                  : _dragOverTimeline
                                  ? l.dropToTimeline
                                  : l.dropToImport,
                              accent: true,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
      case AsyncError(:final error):
        body = AcEmptyState(
          icon: Icons.error_outline,
          title: l.projectOpenError(
            error is EngineException ? error.error.wireName : '$error',
          ),
          action: OutlinedButton(
            key: const ValueKey('editor-back'),
            onPressed: _leave,
            child: Text(l.backToProjects),
          ),
        );
      default:
        body = const Center(child: CircularProgressIndicator());
    }
    return Scaffold(
      backgroundColor: t.colors.page,
      body: SafeArea(child: body),
    );
  }
}

/// Empty project (editor.html C8): drop/import entry on the timeline.
class _EmptyTimeline extends StatelessWidget {
  const _EmptyTimeline({required this.onImport, required this.desktop});

  final VoidCallback onImport;
  final bool desktop;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (desktop) Text(l.emptyEditorDrop, style: t.text.titleS),
            const SizedBox(height: AcSpace.s3),
            Tooltip(
              message:
                  '${l.importMedia}  '
                  '${AcKbd.format('Mod+I', defaultTargetPlatform)}',
              child: FilledButton.icon(
                key: const ValueKey('timeline-import'),
                onPressed: onImport,
                icon: const Icon(Icons.add, size: 16),
                label: Text(l.importMedia),
              ),
            ),
            const SizedBox(height: AcSpace.s3),
            Text(
              l.emptyEditorFormats,
              textAlign: TextAlign.center,
              style: t.text.caption.copyWith(color: t.colors.text3),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ layouts

class _WideLayout extends ConsumerWidget {
  const _WideLayout({
    required this.titleBar,
    required this.state,
    required this.windowClass,
    required this.height,
    required this.timeline,
    required this.projectId,
    required this.onAddTitle,
  });

  final VoidCallback onAddTitle;

  final Widget titleBar;
  final EditorState state;
  final AcWindowClass windowClass;
  final double height;
  final Widget timeline;
  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final left = ref.watch(
      inspectorUiProvider(projectId).select((u) => u.leftPanel),
    );
    final layoutId = ref.watch(
      layoutEditProvider(projectId).select((s) => s.clipId),
    );
    final background = ref.watch(
      inspectorUiProvider(projectId).select((u) => u.background != null),
    );
    final voice = ref.watch(
      inspectorUiProvider(projectId).select((u) => u.voice),
    );
    final layoutClip = layoutId == null
        ? null
        : state.timeline.clipById(layoutId);
    final regions = ref.watch(
      selectedRegionsProvider(projectId).select((r) => r.isNotEmpty),
    );
    final volumes = ref.watch(
      autoVolumeProvider(projectId).select((s) => s.panel),
    );
    // The two pictures of the layout mode need the width.
    final showLeft = windowClass.isDesktopLayout && layoutClip == null;
    final large = windowClass == AcWindowClass.large;
    final leftWidth = large ? AcLayout.editorLeftPanel : 264.0;
    final rightWidth = large ? AcLayout.editorRightPanel : 300.0;
    // Timeline: 380 on large, 320 otherwise; within 200 px .. 60% height.
    final timelineHeight = (large ? AcLayout.editorTimeline : 320.0).clamp(
      200.0,
      height * 0.6,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        titleBar,
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showLeft) ...[
                SizedBox(
                  width: AcLayout.editorRail,
                  child: VoiceShield(
                    projectId: projectId,
                    child: _Rail(
                      onAddTitle: onAddTitle,
                      left: left,
                      onLeft: ref
                          .read(inspectorUiProvider(projectId).notifier)
                          .showLeft,
                    ),
                  ),
                ),
                SizedBox(
                  width: leftWidth,
                  child: VoiceShield(
                    projectId: projectId,
                    child: switch (left) {
                      LeftPanel.music => MusicPanel(projectId: projectId),
                      LeftPanel.subclips => SubclipPanel(projectId: projectId),
                      LeftPanel.captions => CaptionPanel(projectId: projectId),
                      LeftPanel.profanity => ProfanityPanel(
                        projectId: projectId,
                      ),
                      LeftPanel.media => MediaPanel(
                        projectId: projectId,
                        footer: _SampleClipButtons(projectId: projectId),
                      ),
                    },
                  ),
                ),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _preview(projectId, state)),
                    SizedBox(
                      height: 48,
                      child: VoiceShield(
                        projectId: projectId,
                        child: _TransportBar(
                          projectId: projectId,
                          state: state,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Right panel hides when nothing is selected (screens/README).
              if (voice)
                SizedBox(
                  width: rightWidth,
                  child: AcPanel(
                    border: const AcBorderSides(left: true),
                    child: VoicePage(projectId: projectId, state: state),
                  ),
                )
              else if (background)
                SizedBox(
                  width: rightWidth,
                  child: AcPanel(
                    border: const AcBorderSides(left: true),
                    child: BackgroundPanel(projectId: projectId, state: state),
                  ),
                )
              else if (layoutClip != null)
                SizedBox(
                  width: rightWidth,
                  child: AcPanel(
                    border: const AcBorderSides(left: true),
                    child: LayoutPanel(
                      projectId: projectId,
                      state: state,
                      clip: layoutClip,
                    ),
                  ),
                )
              else if (regions)
                SizedBox(
                  width: rightWidth,
                  child: AcPanel(
                    border: const AcBorderSides(left: true),
                    child: MusicRegionPanel(projectId: projectId),
                  ),
                )
              else if (volumes && state.selection.isNotEmpty)
                SizedBox(
                  width: rightWidth,
                  child: AcPanel(
                    border: const AcBorderSides(left: true),
                    child: AutoVolumePanel(projectId: projectId, state: state),
                  ),
                )
              else if (state.selection.isNotEmpty)
                SizedBox(
                  width: rightWidth,
                  child: AcPanel(
                    border: const AcBorderSides(left: true),
                    child: ClipInspector(projectId: projectId, state: state),
                  ),
                )
              else if (SubclipInspector.applies(state))
                SizedBox(
                  width: rightWidth,
                  child: AcPanel(
                    border: const AcBorderSides(left: true),
                    child: SubclipInspector(projectId: projectId),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: timelineHeight, child: timeline),
      ],
    );
  }
}

/// The picture, with the countdown and the recording frame over it.
Widget _preview(String projectId, EditorState state) => VoicePreviewOverlay(
  projectId: projectId,
  child: VoiceShield(
    projectId: projectId,
    child: PreviewCanvas(projectId: projectId, state: state),
  ),
);

class _CompactLayout extends ConsumerWidget {
  const _CompactLayout({
    required this.titleBar,
    required this.state,
    required this.timeline,
    required this.projectId,
    required this.onAddTitle,
  });

  final VoidCallback onAddTitle;

  final Widget titleBar;
  final EditorState state;
  final Widget timeline;
  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ui = ref.watch(inspectorUiProvider(projectId));
    final sheet = ui.sheetOpen && state.selection.isNotEmpty;
    final regions = ref.watch(
      selectedRegionsProvider(projectId).select((r) => r.isNotEmpty),
    );
    final handles = ref.watch(
      regionUiProvider(projectId).select((u) => u.draft?.handles ?? false),
    );
    final layoutId = ref.watch(
      layoutEditProvider(projectId).select((s) => s.clipId),
    );
    final layoutClip = layoutId == null
        ? null
        : state.timeline.clipById(layoutId);
    final volumes = ref.watch(
      autoVolumeProvider(projectId).select((s) => s.panel),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight;
        // Sheet top stays below the preview (clip-inspector.html B).
        final sheetHeight = ui.fontPickerClipId != null
            ? h * 0.5
            : (h * 0.42).clamp(240.0, 380.0);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            titleBar,
            // Preview ~36% of the height (design-system.md 6.1).
            SizedBox(height: h * 0.36, child: _preview(projectId, state)),
            SizedBox(
              height: AcLayout.mobileTransport,
              child: VoiceShield(
                projectId: projectId,
                child: _TransportBar(
                  projectId: projectId,
                  state: state,
                  compact: true,
                ),
              ),
            ),
            Expanded(child: timeline),
            if (ui.voice)
              SizedBox(
                height: sheetHeight,
                child: AcPanel(
                  border: const AcBorderSides(top: true),
                  child: VoicePage(
                    projectId: projectId,
                    state: state,
                    compact: true,
                  ),
                ),
              )
            else if (ui.background != null)
              SizedBox(
                height: sheetHeight,
                child: AcPanel(
                  border: const AcBorderSides(top: true),
                  child: BackgroundPanel(
                    projectId: projectId,
                    state: state,
                    compact: true,
                  ),
                ),
              )
            else if (layoutClip != null)
              SizedBox(
                height: sheetHeight,
                child: AcPanel(
                  border: const AcBorderSides(top: true),
                  child: LayoutPanel(
                    projectId: projectId,
                    state: state,
                    clip: layoutClip,
                  ),
                ),
              )
            else if (handles)
              SizedBox(
                height: AcLayout.mobileToolbar,
                child: RegionHandlesBar(projectId: projectId),
              )
            else if (regions)
              SizedBox(
                height: sheetHeight,
                child: AcPanel(
                  border: const AcBorderSides(top: true),
                  child: MusicRegionPanel(projectId: projectId, compact: true),
                ),
              )
            else if (volumes && state.selection.isNotEmpty)
              SizedBox(
                // Lower than the others: the points are dragged above it.
                height: (h * 0.3).clamp(200.0, 300.0),
                child: AcPanel(
                  border: const AcBorderSides(top: true),
                  child: AutoVolumePanel(
                    projectId: projectId,
                    state: state,
                    compact: true,
                  ),
                ),
              )
            else if (sheet)
              SizedBox(
                height: sheetHeight,
                child: ClipInspectorSheet(projectId: projectId, state: state),
              )
            else
              SizedBox(
                height: AcLayout.mobileToolbar,
                child: _MobileToolbar(
                  projectId: projectId,
                  state: state,
                  onAddTitle: onAddTitle,
                ),
              ),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------------ title bar

class _TitleBar extends StatefulWidget {
  const _TitleBar({
    required this.state,
    required this.compact,
    required this.onBack,
    required this.onExport,
    required this.onThumbnail,
    required this.onUndo,
    required this.onRedo,
    required this.onBackground,
    required this.projectId,
    required this.onExportPackage,
    required this.onOpenLive,
  });

  final String projectId;
  final VoidCallback onExportPackage;
  final ValueChanged<String> onOpenLive;
  final VoidCallback onBackground;
  final EditorState state;
  final bool compact;
  final VoidCallback onBack;
  final VoidCallback onExport;
  final VoidCallback onThumbnail;
  final VoidCallback onUndo;
  final VoidCallback onRedo;

  @override
  State<_TitleBar> createState() => _TitleBarState();
}

class _TitleBarState extends State<_TitleBar> {
  final _infoMenu = GlobalKey<PopupMenuButtonState<void>>();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final _TitleBar(:state, :compact) = widget;
    final aspect = state.aspect;
    return SizedBox(
      height: AcLayout.titleBar,
      child: AcPanel(
        border: const AcBorderSides(bottom: true),
        padding: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
        child: Row(
          children: [
            TextButton.icon(
              key: const ValueKey('editor-back'),
              onPressed: widget.onBack,
              icon: const Icon(Icons.chevron_left, size: 18),
              label: Text(compact ? '' : l.backToProjects),
            ),
            const SizedBox(width: AcSpace.s3),
            // Name and menu share all the room there is on a phone.
            Flexible(
              fit: compact ? FlexFit.tight : FlexFit.loose,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.name,
                          key: const ValueKey('editor-project-name'),
                          style: t.text.titleS,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (state.partialMedia)
                          PartialMediaChip(
                            key: const ValueKey('partial-media'),
                            onTap: () =>
                                _infoMenu.currentState?.showButtonMenu(),
                          ),
                      ],
                    ),
                  ),
                  _ProjectInfoMenu(
                    menuKey: _infoMenu,
                    projectId: widget.projectId,
                    state: state,
                    compact: compact,
                    onExportPackage: widget.onExportPackage,
                    onOpenLive: widget.onOpenLive,
                    onRelink: () => relinkInEditor(context, widget.projectId),
                  ),
                ],
              ),
            ),
            if (!compact) ...[
              const SizedBox(width: AcSpace.s4),
              Text(
                l.savedJustNow,
                style: t.text.caption.copyWith(color: t.colors.text3),
              ),
              const Spacer(),
              PopupMenuButton<void>(
                key: const ValueKey('canvas-menu'),
                tooltip: '',
                itemBuilder: (_) => [
                  PopupMenuItem(
                    onTap: widget.onBackground,
                    child: Text(
                      l.menuBackground,
                      key: const ValueKey('canvas-menu-background'),
                    ),
                  ),
                ],
                child: AcChip(
                  '${aspect.wire} · '
                  '${aspect.canvasWidth}×${aspect.canvasHeight}'
                  ' · ${state.timeline.fps.value.round()} fps ▾',
                ),
              ),
              const SizedBox(width: AcSpace.s4),
            ],
            AcIconButton(
              key: const ValueKey('editor-undo'),
              icon: Icons.undo,
              tooltip: l.undo,
              shortcut: 'Mod+Z',
              onPressed: state.canUndo ? widget.onUndo : null,
            ),
            AcIconButton(
              key: const ValueKey('editor-redo'),
              icon: Icons.redo,
              tooltip: l.redo,
              shortcut: 'Mod+Shift+Z',
              onPressed: state.canRedo ? widget.onRedo : null,
            ),
            AcIconButton(
              key: const ValueKey('editor-thumbnail'),
              icon: Icons.photo_size_select_actual_outlined,
              tooltip: l.thOpenTip,
              onPressed: widget.onThumbnail,
            ),
            const SizedBox(width: AcSpace.s3),
            Tooltip(
              message:
                  '${l.export}  ${AcKbd.format('Mod+E', defaultTargetPlatform)}',
              child: FilledButton(
                key: const ValueKey('editor-export'),
                onPressed: widget.onExport,
                child: Text(l.export),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Thông tin dự án" next to the name (project-package.html C11): where the
/// project comes from, and the package export.
class _ProjectInfoMenu extends ConsumerWidget {
  const _ProjectInfoMenu({
    required this.menuKey,
    required this.projectId,
    required this.state,
    required this.compact,
    required this.onExportPackage,
    required this.onOpenLive,
    required this.onRelink,
  });

  final String projectId;
  final GlobalKey<PopupMenuButtonState<void>> menuKey;
  final EditorState state;
  final bool compact;
  final VoidCallback onExportPackage;
  final ValueChanged<String> onOpenLive;
  final VoidCallback onRelink;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final packages = ref.watch(packageSupportProvider);
    final live = ref.watch(liveOfProjectProvider(projectId));
    final menu = PopupMenuButton<void>(
      key: menuKey,
      tooltip: l.projectInfo,
      padding: EdgeInsets.zero,
      icon: Icon(
        compact ? Icons.info_outline : Icons.arrow_drop_down,
        size: t.iconSize,
        color: t.colors.text2,
      ),
      itemBuilder: (_) {
        final from = ref
            .read(projectsControllerProvider)
            .value
            ?.where((p) => p.folder == projectId)
            .firstOrNull
            ?.importedFrom;
        return [
          PopupMenuItem(
            enabled: false,
            child: Text(
              [
                state.name,
                [
                  ?state.creatorId,
                  state.aspect.wire,
                  '${state.timeline.fps.value.round()} fps',
                ].join(' · '),
                [
                  if (from?.at case final at?)
                    l.pkgImportedAt(DateFormat('dd/MM/yyyy HH:mm').format(at)),
                  if (state.partialMedia) '$partialGlyph ${l.partialMedia}',
                ].join(' · '),
              ].where((s) => s.isNotEmpty).join('\n'),
              style: t.text.bodyS.copyWith(color: t.colors.text2),
            ),
          ),
          const PopupMenuDivider(),
          if (state.media.any((m) => m.needsFile))
            PopupMenuItem(
              key: const ValueKey('editor-relink'),
              onTap: onRelink,
              child: Text(l.relinkMenu),
            ),
          if (live != null)
            PopupMenuItem(
              key: const ValueKey('editor-open-live'),
              onTap: () => onOpenLive(live),
              child: Text(l.tsOpenLive),
            ),
          PopupMenuItem(
            key: const ValueKey('editor-export-package'),
            enabled: packages ?? false,
            onTap: onExportPackage,
            child: Text(
              packages == false
                  ? '${l.pkgExport}\n${l.pkgNeedUpdate}'
                  : l.pkgExport,
            ),
          ),
        ];
      },
    );
    return KeyedSubtree(key: const ValueKey('project-info'), child: menu);
  }
}

// ------------------------------------------------------------------ panels

class _Rail extends StatelessWidget {
  const _Rail({
    required this.onAddTitle,
    required this.left,
    required this.onLeft,
  });

  final LeftPanel left;
  final ValueChanged<LeftPanel> onLeft;

  final VoidCallback onAddTitle;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AcPanel(
      border: const AcBorderSides(right: true),
      padding: const EdgeInsets.symmetric(vertical: AcSpace.s3),
      child: Column(
        children: [
          AcIconButton(
            icon: Icons.video_library_outlined,
            tooltip: l.railMedia,
            selected: left == LeftPanel.media,
            onPressed: () => onLeft(LeftPanel.media),
          ),
          AcIconButton(
            key: const ValueKey('rail-subclips'),
            icon: Icons.view_agenda_outlined,
            tooltip: l.subclips,
            selected: left == LeftPanel.subclips,
            onPressed: () => onLeft(LeftPanel.subclips),
          ),
          AcIconButton(
            key: const ValueKey('rail-music'),
            icon: Icons.music_note_outlined,
            tooltip: l.railMusic,
            shortcut: 'Shift+M',
            selected: left == LeftPanel.music,
            onPressed: () => onLeft(LeftPanel.music),
          ),
          AcIconButton(
            key: const ValueKey('rail-text'),
            icon: Icons.title,
            tooltip: l.addTitle,
            onPressed: onAddTitle,
          ),
          AcIconButton(
            key: const ValueKey('rail-captions'),
            icon: Icons.subtitles_outlined,
            tooltip: l.railSubtitles,
            selected: left == LeftPanel.captions,
            onPressed: () => onLeft(LeftPanel.captions),
          ),
          AcIconButton(
            key: const ValueKey('rail-profanity'),
            icon: Icons.voice_over_off_outlined,
            tooltip: l.railBannedWords,
            selected: left == LeftPanel.profanity,
            onPressed: () => onLeft(LeftPanel.profanity),
          ),
        ],
      ),
    );
  }
}

/// Sample-clip buttons shown only with the fake engine (until FE-5 import).
class _SampleClipButtons extends ConsumerWidget {
  const _SampleClipButtons({required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(engineBackendProvider) != EngineBackend.fake) {
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final ctrl = ref.read(editorControllerProvider(projectId).notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AcSpace.s3),
          child: Text(
            l.sampleHint,
            style: t.text.caption.copyWith(color: t.colors.text3),
          ),
        ),
        OutlinedButton(
          key: const ValueKey('add-sample-10'),
          onPressed: () => ctrl.addSampleClips(10),
          child: Text(l.sampleClips),
        ),
        const SizedBox(height: AcSpace.s2),
        OutlinedButton(
          key: const ValueKey('add-sample-200'),
          onPressed: () => ctrl.addSampleClips(200),
          child: Text(l.sampleClipsPerf),
        ),
      ],
    );
  }
}

class _TransportBar extends ConsumerWidget {
  const _TransportBar({
    required this.projectId,
    required this.state,
    this.compact = false,
  });

  final String projectId;
  final EditorState state;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(editorControllerProvider(projectId).notifier);
    final playback = ref.read(playbackControllerProvider(projectId).notifier);
    final playing = ref.watch(
      playbackControllerProvider(projectId).select((p) => p.playing),
    );
    void step(int frames) {
      playback.stopForStep();
      ctrl.stepFrames(frames);
    }

    final l = AppLocalizations.of(context);
    final t = context.ac;
    final fps = state.timeline.fps;
    final tc =
        '${formatTimecode(Flicks.toSeconds(state.playheadFl), fps)}'
        ' / ${formatTimecode(Flicks.toSeconds(state.timeline.durationFl), fps)}';
    return AcPanel(
      border: const AcBorderSides(top: true),
      padding: const EdgeInsets.symmetric(horizontal: AcSpace.s4),
      child: Row(
        children: [
          Text(
            tc,
            key: const ValueKey('transport-timecode'),
            style: (compact ? t.text.monoS : t.text.monoL).copyWith(
              color: t.colors.text1,
            ),
          ),
          const Spacer(),
          if (!compact)
            AcIconButton(
              icon: Icons.skip_previous,
              tooltip: l.toStart,
              onPressed: () {
                playback.stopForStep();
                ctrl.setPlayhead(0);
              },
            ),
          AcIconButton(
            key: const ValueKey('transport-prev-frame'),
            icon: Icons.chevron_left,
            tooltip: l.prevFrame,
            shortcut: '←',
            onPressed: () => step(-1),
          ),
          AcIconButton(
            key: const ValueKey('transport-play'),
            icon: playing ? Icons.pause : Icons.play_arrow,
            tooltip: playing ? l.pause : l.play,
            shortcut: 'Space',
            onPressed: playback.toggle,
          ),
          AcIconButton(
            key: const ValueKey('transport-next-frame'),
            icon: Icons.chevron_right,
            tooltip: l.nextFrame,
            shortcut: '→',
            onPressed: () => step(1),
          ),
          if (!compact)
            AcIconButton(
              icon: Icons.skip_next,
              tooltip: l.toEnd,
              onPressed: () => step(1 << 30),
            ),
          const Spacer(),
        ],
      ),
    );
  }
}

/// Phone bottom toolbar (editor.html B): general tools, or the clip actions
/// when a clip is selected (Cắt, Âm lượng, Tốc độ, Tách âm, Nhân bản, Xoá).
class _MobileToolbar extends ConsumerWidget {
  const _MobileToolbar({
    required this.projectId,
    required this.state,
    required this.onAddTitle,
  });

  final VoidCallback onAddTitle;

  final String projectId;
  final EditorState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final ctrl = ref.read(editorControllerProvider(projectId).notifier);
    final ui = ref.read(inspectorUiProvider(projectId).notifier);
    final fake = ref.watch(engineBackendProvider) == EngineBackend.fake;
    Widget tool(IconData icon, String label, VoidCallback? onTap, {Key? key}) =>
        SizedBox(
          width: 76,
          child: InkWell(
            key: key,
            onTap: onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 22,
                  color: onTap == null ? t.colors.text3 : t.colors.text2,
                ),
                const SizedBox(height: AcSpace.s1),
                Text(
                  label,
                  style: t.text.caption.copyWith(color: t.colors.text2),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        );
    final clips = [
      for (final id in state.selection) ?state.timeline.clipById(id),
    ];
    final one = clips.length == 1 ? clips.first : null;
    final kind = one?.kind ?? 'multi';
    final List<Widget> tools;
    if (clips.isNotEmpty) {
      tools = [
        tool(
          Icons.content_cut,
          l.actionSplit,
          ctrl.splitAtPlayhead,
          key: const ValueKey('mobile-split'),
        ),
        if (one?.isText ?? false)
          tool(
            Icons.title,
            l.tabText,
            () => ui.open('text', InspectorTab.text),
            key: const ValueKey('mobile-text'),
          ),
        if (clips.any((c) => c.hasAudio))
          tool(
            Icons.music_note_outlined,
            l.toolMusicRegion,
            RegionActions(context, ref, projectId).openHandles,
            key: const ValueKey('mobile-music-region'),
          ),
        if (motionClips(state.timeline, clips).isNotEmpty)
          tool(
            Icons.animation,
            l.tabMotion,
            () => ui.open(kind, InspectorTab.motion),
            key: const ValueKey('mobile-motion'),
          ),
        tool(
          Icons.volume_up_outlined,
          l.toolVolume,
          clips.any((c) => c.hasAudioTab)
              ? () => ui.open(kind, InspectorTab.audio)
              : null,
          key: const ValueKey('mobile-volume'),
        ),
        if (clips.every((c) => c.isMusic))
          tool(
            Icons.auto_graph,
            l.avolModeScenes,
            ref.watch(canAutoVolumeProvider)
                ? ref.read(autoVolumeProvider(projectId).notifier).openPanel
                : null,
            key: const ValueKey('mobile-auto-volume'),
          ),
        tool(
          Icons.crop_rotate,
          l.toolPicture,
          clips.any((c) => c.hasVideo)
              ? () => ui.open(kind, InspectorTab.picture)
              : null,
          key: const ValueKey('mobile-picture'),
        ),
        tool(
          Icons.speed,
          l.toolSpeed,
          clips.any((c) => c.hasSpeed)
              ? () => ui.open(kind, InspectorTab.speed)
              : null,
          key: const ValueKey('mobile-speed'),
        ),
        if (backgroundClips(state).isNotEmpty)
          tool(
            Icons.wallpaper_outlined,
            l.bgShort,
            () => ui.openBackground(project: false),
            key: const ValueKey('mobile-background'),
          ),
        tool(
          Icons.call_split,
          l.toolDetach,
          one != null && one.canDetachAudio
              ? () async {
                  final id = await ctrl.detachAudio(one.id);
                  if (id != null) ctrl.select({id});
                }
              : null,
          key: const ValueKey('mobile-detach'),
        ),
        tool(
          Icons.copy_outlined,
          l.actionDuplicate,
          one == null ? null : ctrl.duplicateSelection,
          key: const ValueKey('mobile-duplicate'),
        ),
        tool(
          Icons.delete_outline,
          l.actionDelete,
          ctrl.deleteSelection,
          key: const ValueKey('mobile-delete'),
        ),
      ];
    } else {
      final act = SubclipActions(context, ref, projectId);
      final clip = state.subclip;
      tools = [
        if (state.range != null && !state.hasParts)
          tool(
            Icons.add_box_outlined,
            l.subclipCreate,
            act.create,
            key: const ValueKey('mobile-subclip-create'),
          ),
        if (state.range != null || (clip != null && !clip.part))
          tool(Icons.auto_awesome_outlined, l.subclipAutocutShort, act.autocut),
        if (clip != null) ...[
          if (!clip.part)
            tool(
              Icons.edit_outlined,
              l.subclipRename,
              () => act.rename(clip.id),
            ),
          tool(
            clip.part ? Icons.call_merge : Icons.close,
            !clip.part
                ? l.subclipRemove
                : clip.startFl == 0
                ? l.partMergeNext
                : l.partMerge,
            () => ctrl.removeSubclip(clip.id),
          ),
        ],
        tool(Icons.content_cut, l.actionSplit, ctrl.splitAtPlayhead),
        tool(Icons.volume_off_outlined, l.toolMuteWord, null),
        tool(
          Icons.music_note_outlined,
          l.toolMusicRegion,
          state.timeline.clipCount == 0
              ? null
              : RegionActions(context, ref, projectId).openHandles,
          key: const ValueKey('mobile-music-region'),
        ),
        tool(
          Icons.video_library_outlined,
          l.toolMedia,
          () => _showMediaSheet(context, projectId),
          key: const ValueKey('mobile-media'),
        ),
        tool(
          Icons.layers_outlined,
          l.toolLayer,
          () => _showMediaSheet(context, projectId, layers: true),
          key: const ValueKey('mobile-overlay'),
        ),
        tool(Icons.library_music_outlined, l.railMusic, () {
          ui.openMusic();
          showMusicSheet(context, projectId);
        }, key: const ValueKey('mobile-music')),
        tool(
          Icons.mic_none,
          l.voiceTitle,
          ui.openVoice,
          key: const ValueKey('mobile-voice'),
        ),
        tool(
          Icons.title,
          l.addTitle,
          onAddTitle,
          key: const ValueKey('mobile-add-title'),
        ),
        if (fake)
          tool(
            Icons.playlist_add,
            l.sampleClips,
            () => ctrl.addSampleClips(10),
            key: const ValueKey('add-sample-10-mobile'),
          ),
        tool(
          Icons.wallpaper_outlined,
          l.bgShort,
          () => ui.openBackground(project: true),
          key: const ValueKey('mobile-background'),
        ),
        tool(
          Icons.view_agenda_outlined,
          l.subclips,
          () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (context) => SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.6,
              child: SubclipPanel(projectId: projectId),
            ),
          ),
          key: const ValueKey('mobile-subclips'),
        ),
        tool(
          Icons.subtitles_outlined,
          l.railSubtitles,
          () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (context) => SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.6,
              child: CaptionPanel(projectId: projectId),
            ),
          ),
          key: const ValueKey('mobile-captions'),
        ),
        tool(
          Icons.voice_over_off_outlined,
          l.railBannedWords,
          () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (context) => SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.6,
              child: ProfanityPanel(projectId: projectId),
            ),
          ),
          key: const ValueKey('mobile-profanity'),
        ),
      ];
    }
    return AcPanel(
      border: const AcBorderSides(top: true),
      child: SingleChildScrollView(
        // Each set of tools starts from its first one.
        key: ValueKey(clips.isEmpty ? 'mobile-tools' : 'mobile-clip-tools'),
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: tools,
        ),
      ),
    );
  }
}

/// Phone media pool as a sheet; tapping a row adds it at the playhead.
/// With [layers] it becomes a layer there (F-031).
Future<void> _showMediaSheet(
  BuildContext context,
  String projectId, {
  bool layers = false,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * 0.6,
    child: MediaPanel(
      projectId: projectId,
      compact: true,
      layers: layers,
      onAdded: () => Navigator.of(context).pop(),
    ),
  ),
);
