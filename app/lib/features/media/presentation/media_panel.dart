// Project media pool (editor.html left panel "Media", F-002 6): import
// button, progress "x/N" with cancel, accent-insensitive search, failed
// files with their reason, and media rows that can be dragged onto the
// timeline (desktop) or tapped to add at the playhead (phone).

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/partial_media_chip.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/router/app_router.dart';
import '../../../core/text/vn_fold.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../downloads/application/download_settings.dart';
import '../../downloads/presentation/link_dialog.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/inspector_ui.dart';
import '../../editor/presentation/engine_error_text.dart';
import '../../editor/application/media_visuals.dart';
import '../../projects/application/projects_controller.dart';
import '../../talkshow/application/talkshow_settings.dart';
import '../../talkshow/presentation/talkshow_screen.dart' show LiveActions;
import '../../voiceover/application/voice_controller.dart';
import '../application/media_import_controller.dart';
import '../domain/media_item.dart';
import 'media_actions.dart';
import 'relink_actions.dart';

class MediaPanel extends ConsumerStatefulWidget {
  const MediaPanel({
    super.key,
    required this.projectId,
    this.compact = false,
    this.footer,
    this.layers = false,
    this.onAdded,
  });

  /// Items are added as layers, not on the main track (F-031).
  final bool layers;

  /// Something was added (closes the sheet on a phone).
  final VoidCallback? onAdded;

  final String projectId;

  /// Phone: tap adds to the timeline; no drag.
  final bool compact;
  final Widget? footer;

  @override
  ConsumerState<MediaPanel> createState() => _MediaPanelState();
}

class _MediaPanelState extends ConsumerState<MediaPanel> {
  String _query = '';

  Future<void> _import() async {
    if (!widget.layers) {
      await pickAndImportMedia(context, ref, widget.projectId);
      return;
    }
    final at = ref
        .read(editorControllerProvider(widget.projectId))
        .value
        ?.playheadFl;
    final r = await pickAndImportMedia(
      context,
      ref,
      widget.projectId,
      layersAt: at,
    );
    if (mounted && (r?.layerIds.isNotEmpty ?? false)) widget.onAdded?.call();
  }

  void _addLayer(MediaItem item) {
    addLayer(context, ref, widget.projectId, item);
    widget.onAdded?.call();
  }

  void _relink(MediaItem item) =>
      relinkInEditor(context, widget.projectId, only: {item.id});

  /// The file as a live (F-063 1); its screen has the rest of the choices.
  Future<void> _talkshow(MediaItem item) async {
    if (!await LiveActions(context, ref).add([item.locator]) || !mounted) {
      return;
    }
    // A recording in progress is kept.
    await ref.read(voiceProvider(widget.projectId).notifier).close();
    if (mounted) context.go(AppRoutes.talkshow);
  }

  /// The video is in this project: here, or on its own (F-066 1).
  Future<void> _thumbnail(MediaItem item) async {
    final l = AppLocalizations.of(context);
    final here = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.thFromMedia),
        content: Text(l.thFromMediaAsk),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.cancel),
          ),
          TextButton(
            key: const ValueKey('thumb-new-project'),
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.thNewProject),
          ),
          FilledButton(
            key: const ValueKey('thumb-here'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.thHere),
          ),
        ],
      ),
    );
    if (here == null || !mounted) return;
    await ref.read(voiceProvider(widget.projectId).notifier).close();
    if (!mounted) return;
    if (here) {
      context.go(AppRoutes.thumbnail(widget.projectId));
      return;
    }
    final w = item.width ?? 16, h = item.height ?? 9;
    final folder = await ref
        .read(projectsControllerProvider.notifier)
        .create(
          name: p.basenameWithoutExtension(item.name),
          aspect: w > h
              ? ProjectAspect.landscape
              : w == h
              ? ProjectAspect.square
              : ProjectAspect.portrait,
        );
    if (mounted) {
      context.go(AppRoutes.thumbnail(folder, import: item.locator));
    }
  }

  /// Right click on an item.
  Future<void> _menu(Offset at, MediaItem item) async {
    final l = AppLocalizations.of(context);
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final pos = overlay.globalToLocal(at);
    PopupMenuItem<String> entry(String v, String text) => PopupMenuItem(
      value: v,
      height: 32,
      child: Text(text, key: ValueKey('media-menu-$v')),
    );
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx, pos.dy),
      items: [
        entry('add', l.mediaAddToTimeline),
        if (item.kind != MediaKind.audio) entry('layer', l.mediaAddAsLayer),
        if (item.needsFile) entry('relink', l.relinkMenu),
        if (item.kind == MediaKind.video &&
            item.hasAudio &&
            !item.needsFile &&
            ref.read(talkshowDesktopProvider) &&
            (ref.read(talkshowSupportProvider) ?? false))
          entry('talkshow', l.tsFromMedia),
        if (item.kind == MediaKind.video && !item.needsFile)
          entry('thumbnail', l.thFromMedia),
      ],
    );
    if (!mounted) return;
    if (action == 'layer') _addLayer(item);
    if (action == 'relink') _relink(item);
    if (action == 'talkshow') await _talkshow(item);
    if (action == 'thumbnail') await _thumbnail(item);
    if (action == 'add') {
      await ref
          .read(editorControllerProvider(widget.projectId).notifier)
          .insertMedia(item.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final state = ref.watch(editorControllerProvider(widget.projectId)).value;
    final import = ref.watch(mediaImportProvider(widget.projectId));
    final media = state?.media ?? const <MediaItem>[];
    final shown = _query.trim().isEmpty
        ? media
        : media.where((m) => vnContains(m.name, _query)).toList();
    final picked = ref.watch(
      inspectorUiProvider(widget.projectId).select((u) => u.mediaId),
    );
    final fps = state?.timeline.fps ?? const FrameRate.fps(30);

    return AcPanel(
      border: widget.compact
          ? const AcBorderSides.none()
          : const AcBorderSides(right: true),
      padding: EdgeInsets.all(t.panelPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.layers ? l.layerAdd : l.mediaPanelTitle,
                  style: t.text.titleM,
                ),
              ),
              if (!widget.layers && ref.watch(downloadsDesktopProvider))
                AcIconButton(
                  key: const ValueKey('media-from-link'),
                  icon: Icons.link,
                  tooltip: l.dlDialogTitle,
                  onPressed: () =>
                      showLinkDialog(context, project: widget.projectId),
                ),
              Tooltip(
                message:
                    '${l.importMedia}  '
                    '${AcKbd.format('Mod+I', defaultTargetPlatform)}',
                child: OutlinedButton.icon(
                  key: const ValueKey('media-import'),
                  onPressed: import.running ? null : _import,
                  icon: const Icon(Icons.add, size: 16),
                  label: Text(l.importMedia),
                ),
              ),
            ],
          ),
          if (import.running) ...[
            const SizedBox(height: AcSpace.s3),
            _ImportProgress(projectId: widget.projectId, state: import),
          ],
          const SizedBox(height: AcSpace.s3),
          SizedBox(
            height: t.controlHeight + 4,
            child: TextField(
              key: const ValueKey('media-search'),
              onChanged: (v) => setState(() => _query = v),
              style: t.text.bodyS,
              decoration: InputDecoration(
                isDense: true,
                hintText: l.mediaSearchHint,
                prefixIcon: const Icon(Icons.search, size: 16),
                prefixIconConstraints: const BoxConstraints(minWidth: 28),
                contentPadding: const EdgeInsets.symmetric(
                  vertical: AcSpace.s2,
                ),
              ),
            ),
          ),
          const SizedBox(height: AcSpace.s3),
          Expanded(
            child: CustomScrollView(
              slivers: [
                if (import.failures.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _FailureList(
                      failures: import.failures,
                      onHide: ref
                          .read(mediaImportProvider(widget.projectId).notifier)
                          .dismissFailures,
                    ),
                  ),
                if (media.isEmpty && import.failures.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: AcEmptyState(
                      icon: Icons.perm_media_outlined,
                      title: widget.layers
                          ? l.layerPoolEmpty
                          : l.mediaPanelEmpty,
                      action: widget.layers
                          ? FilledButton(
                              key: const ValueKey('layer-import'),
                              onPressed: import.running ? null : _import,
                              child: Text(l.importMedia),
                            )
                          : null,
                    ),
                  )
                else if (shown.isEmpty && media.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(AcSpace.s4),
                      child: Text(
                        l.mediaNoMatch,
                        style: t.text.caption.copyWith(color: t.colors.text3),
                      ),
                    ),
                  )
                else
                  SliverList.builder(
                    itemCount: shown.length,
                    itemBuilder: (context, i) => _MediaRow(
                      item: shown[i],
                      projectId: widget.projectId,
                      fps: fps,
                      compact: widget.compact,
                      selected: !widget.compact && shown[i].id == picked,
                      onPick: () => ref
                          .read(inspectorUiProvider(widget.projectId).notifier)
                          .pickMedia(shown[i].id),
                      onMenu: (at) => _menu(at, shown[i]),
                      onRelink: () => _relink(shown[i]),
                      onAdd: widget.layers
                          ? () => _addLayer(shown[i])
                          : () => ref
                                .read(
                                  editorControllerProvider(widget.projectId)
                                      .notifier,
                                )
                                .insertMedia(shown[i].id),
                    ),
                  ),
              ],
            ),
          ),
          ?widget.footer,
        ],
      ),
    );
  }
}

class _ImportProgress extends ConsumerWidget {
  const _ImportProgress({required this.projectId, required this.state});

  final String projectId;
  final ImportState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return Row(
      key: const ValueKey('import-progress'),
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l.importing(state.done, state.total),
                style: t.text.caption.copyWith(color: t.colors.text2),
              ),
              const SizedBox(height: AcSpace.s2),
              LinearProgressIndicator(
                value: state.total == 0 ? null : state.done / state.total,
              ),
            ],
          ),
        ),
        const SizedBox(width: AcSpace.s3),
        TextButton(
          key: const ValueKey('import-cancel'),
          onPressed: ref.read(mediaImportProvider(projectId).notifier).cancel,
          child: Text(l.cancel),
        ),
      ],
    );
  }
}

class _FailureList extends StatelessWidget {
  const _FailureList({required this.failures, required this.onHide});

  final List<ImportFailure> failures;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return Padding(
      padding: const EdgeInsets.only(bottom: AcSpace.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l.importResultFailed(failures.length),
                  style: t.text.label.copyWith(color: t.colors.danger),
                ),
              ),
              TextButton(
                key: const ValueKey('import-failures-hide'),
                onPressed: onHide,
                child: Text(l.importFailuresHide),
              ),
            ],
          ),
          // Full-width rows (editor.html 2026-12-07 fix).
          for (final f in failures)
            Container(
              key: ValueKey('import-failure-${f.name}'),
              margin: const EdgeInsets.only(bottom: AcSpace.s2),
              padding: const EdgeInsets.symmetric(
                horizontal: AcSpace.s3,
                vertical: AcSpace.s2,
              ),
              decoration: BoxDecoration(
                color: t.colors.surface2,
                borderRadius: BorderRadius.circular(AcRadius.sm),
                border: Border.all(color: t.colors.danger),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, size: 16, color: t.colors.danger),
                  const SizedBox(width: AcSpace.s3),
                  // Name and reason on two lines so the reason never gets
                  // cut in the narrow panel.
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          f.name,
                          style: t.text.bodyS,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          importErrorText(l, f.error),
                          style: t.text.caption.copyWith(
                            color: t.colors.danger,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MediaRow extends StatelessWidget {
  const _MediaRow({
    required this.item,
    required this.projectId,
    required this.fps,
    required this.compact,
    required this.onAdd,
    required this.onPick,
    required this.onMenu,
    required this.onRelink,
    this.selected = false,
  });

  final bool selected;
  final VoidCallback onPick;
  final ValueChanged<Offset> onMenu;
  final VoidCallback onRelink;

  final MediaItem item;
  final String projectId;
  final FrameRate fps;
  final bool compact;
  final VoidCallback onAdd;

  String _meta(AppLocalizations l) {
    switch (item.kind) {
      case MediaKind.video:
        final w = item.width, h = item.height;
        final res = w == null || h == null ? null : '${math.min(w, h)}p';
        final f = item.fps?.round();
        return [
          l.mediaKindVideo,
          ?(res == null ? null : '$res${f ?? ''}'),
        ].join(' · ');
      case MediaKind.image:
        return [
          l.mediaKindImage,
          if (item.width != null) '${item.width}×${item.height}',
        ].join(' · ');
      case MediaKind.audio:
        return l.mediaKindAudio;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: AcSpace.s2),
      child: Row(
        children: [
          _Thumb(item: item, projectId: projectId),
          const SizedBox(width: AcSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item.partial ? '$partialGlyph ' : ''}${item.name}',
                  style: t.text.bodyS,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  item.offline ? l.mediaOffline : _meta(l),
                  style: t.text.caption.copyWith(
                    color: item.offline ? t.colors.warning : t.colors.text3,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (item.inUse) ...[
            const SizedBox(width: AcSpace.s2),
            AcChip(l.mediaInUse, accent: true),
          ],
          // No right click on a phone.
          if (compact && item.needsFile)
            AcIconButton(
              key: ValueKey('media-relink-${item.id}'),
              icon: Icons.link,
              tooltip: l.relinkMenu,
              onPressed: onRelink,
            ),
          if (!compact)
            AcIconButton(
              key: ValueKey('media-add-${item.id}'),
              icon: Icons.playlist_add,
              tooltip: l.mediaAddToTimeline,
              onPressed: onAdd,
            ),
        ],
      ),
    );
    final tappable = Material(
      type: selected ? MaterialType.canvas : MaterialType.transparency,
      color: selected ? t.colors.accentSoft : null,
      borderRadius: BorderRadius.circular(AcRadius.sm),
      child: InkWell(
        key: ValueKey('media-row-${item.id}'),
        borderRadius: BorderRadius.circular(AcRadius.sm),
        // Phone: tap adds at the playhead; desktop: double-click does.
        onTap: compact ? onAdd : null,
        onSecondaryTapUp: compact ? null : (d) => onMenu(d.globalPosition),
        onDoubleTap: compact ? null : onAdd,
        child: row,
      ),
    );
    if (compact) return tappable;
    final draggable = Draggable<MediaDragData>(
      data: MediaDragData(item.id, item.kind),
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Material(
        color: Colors.transparent,
        child: Opacity(
          opacity: 0.85,
          child: Container(
            width: 200,
            padding: const EdgeInsets.all(AcSpace.s2),
            decoration: BoxDecoration(
              color: t.colors.surface3,
              borderRadius: BorderRadius.circular(AcRadius.md),
              border: Border.all(color: t.colors.accent),
            ),
            child: Row(
              children: [
                _Thumb(item: item, projectId: projectId),
                const SizedBox(width: AcSpace.s3),
                Expanded(
                  child: Text(
                    item.name,
                    style: t.text.bodyS,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      child: tappable,
    );
    // At once: a tap waits for a possible second one.
    return Listener(onPointerDown: (_) => onPick(), child: draggable);
  }
}

/// `3:58:12` / `2:41` (media pool durations, editor.html).
String formatDuration(double seconds) {
  final total = seconds.floor();
  final h = total ~/ 3600;
  final m = (total ~/ 60) % 60;
  final s = total % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}';
}

/// 44 px thumbnail: engine picture (frame at 1 s, or the still image), fake
/// colour on the fake engine.
class _Thumb extends ConsumerWidget {
  const _Thumb({required this.item, required this.projectId});

  final MediaItem item;
  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.ac;
    final visuals = ref.watch(mediaVisualsProvider(projectId));
    final dur = item.durationFl > 0
        ? formatDuration(Flicks.toSeconds(item.durationFl))
        : null;
    final media = VisualMedia(
      locator: item.locator,
      fingerprint: item.fingerprint,
      isImage: item.kind == MediaKind.image,
    );
    final at = math.min(1.0, Flicks.toSeconds(item.durationFl) / 2);
    return SizedBox(
      width: 44,
      height: 44,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AcRadius.sm),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (item.kind == MediaKind.audio)
              ColoredBox(color: t.colors.surface3)
            else
              ListenableBuilder(
                listenable: visuals,
                builder: (context, _) {
                  final image = visuals.thumbnail(
                    media,
                    at,
                    tileSeconds: 0.25,
                    timeline: false,
                  );
                  if (image == null) {
                    return ColoredBox(
                      color:
                          visuals.placeholder(media, 0, t.brightness) ??
                          t.colors.surface2,
                    );
                  }
                  return RawImage(image: image, fit: BoxFit.cover);
                },
              ),
            if (item.kind == MediaKind.audio)
              Icon(Icons.graphic_eq, size: 18, color: t.colors.trackAudio),
            if (dur != null)
              Positioned(
                right: 2,
                bottom: 1,
                child: Text(
                  dur,
                  style: t.text.monoS.copyWith(
                    fontSize: 9,
                    color: Colors.white,
                    shadows: const [Shadow(blurRadius: 2)],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
