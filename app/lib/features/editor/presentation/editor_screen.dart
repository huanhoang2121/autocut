// Editor skeleton (docs/02-design/screens/editor.html, design-system.md 6.1,
// 7.1). Layout only: preview texture (FE-8), timeline painter (FE-6) and
// panels arrive in later tasks.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/gen/app_localizations.dart';

class EditorScreen extends StatelessWidget {
  const EditorScreen({
    super.key,
    required this.projectId,
    this.aspect = ProjectAspect.portrait,
  });

  final String projectId;
  final ProjectAspect aspect;

  static bool get _apple =>
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.iOS;

  void _openExport(BuildContext context) =>
      context.go(AppRoutes.export(projectId));

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return CallbackShortcuts(
      bindings: {
        SingleActivator(
          LogicalKeyboardKey.keyE,
          control: !_apple,
          meta: _apple,
        ): () =>
            _openExport(context),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: t.colors.page,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wc = AcWindowClass.of(constraints.maxWidth);
                final titleBar = _TitleBar(
                  projectName: projectId,
                  aspect: aspect,
                  compact: wc.isCompact,
                  onExport: () => _openExport(context),
                );
                if (wc.isCompact) {
                  return _CompactLayout(titleBar: titleBar, aspect: aspect);
                }
                return _WideLayout(
                  titleBar: titleBar,
                  aspect: aspect,
                  windowClass: wc,
                  height: constraints.maxHeight,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ layouts

class _WideLayout extends StatelessWidget {
  const _WideLayout({
    required this.titleBar,
    required this.aspect,
    required this.windowClass,
    required this.height,
  });

  final Widget titleBar;
  final ProjectAspect aspect;
  final AcWindowClass windowClass;
  final double height;

  @override
  Widget build(BuildContext context) {
    final showLeft = windowClass.isDesktopLayout;
    final large = windowClass == AcWindowClass.large;
    final leftWidth = large ? AcLayout.editorLeftPanel : 264.0;
    final rightWidth = large ? AcLayout.editorRightPanel : 300.0;
    // Timeline: 380 on large, 320 otherwise; never above 60% of height.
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
                const SizedBox(width: AcLayout.editorRail, child: _Rail()),
                SizedBox(width: leftWidth, child: const _MediaPanel()),
              ],
              Expanded(child: _PreviewArea(aspect: aspect)),
              SizedBox(width: rightWidth, child: const _InspectorPanel()),
            ],
          ),
        ),
        SizedBox(height: timelineHeight, child: const _TimelineArea()),
      ],
    );
  }
}

class _CompactLayout extends StatelessWidget {
  const _CompactLayout({required this.titleBar, required this.aspect});

  final Widget titleBar;
  final ProjectAspect aspect;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          titleBar,
          // Preview ~36% of the height (design-system.md 6.1).
          SizedBox(
            height: constraints.maxHeight * 0.36,
            child: _PreviewStage(aspect: aspect),
          ),
          const SizedBox(
            height: AcLayout.mobileTransport,
            child: _TransportBar(compact: true),
          ),
          const Expanded(child: _TimelineArea(compact: true)),
          const SizedBox(
            height: AcLayout.mobileToolbar,
            child: _MobileToolbar(),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ title bar

class _TitleBar extends StatelessWidget {
  const _TitleBar({
    required this.projectName,
    required this.aspect,
    required this.compact,
    required this.onExport,
  });

  final String projectName;
  final ProjectAspect aspect;
  final bool compact;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return SizedBox(
      height: AcLayout.titleBar,
      child: AcPanel(
        border: const AcBorderSides(bottom: true),
        padding: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
        child: Row(
          children: [
            TextButton.icon(
              key: const ValueKey('editor-back'),
              onPressed: () => context.go(AppRoutes.home),
              icon: const Icon(Icons.chevron_left, size: 18),
              label: Text(compact ? '' : l.backToProjects),
            ),
            const SizedBox(width: AcSpace.s3),
            Flexible(
              child: Text(
                projectName,
                style: t.text.titleS,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (!compact) ...[
              const SizedBox(width: AcSpace.s4),
              Text(
                l.savedJustNow,
                style: t.text.caption.copyWith(color: t.colors.text3),
              ),
              const Spacer(),
              AcChip(
                '${aspect.wire} · ${aspect.canvasWidth}×${aspect.canvasHeight}'
                ' · 30 fps',
              ),
              const SizedBox(width: AcSpace.s4),
            ] else
              const Spacer(),
            AcIconButton(
              icon: Icons.undo,
              tooltip: l.undo,
              shortcut: 'Mod+Z',
              onPressed: null, // TODO(FE-7)
            ),
            AcIconButton(
              icon: Icons.redo,
              tooltip: l.redo,
              shortcut: 'Mod+Shift+Z',
              onPressed: null, // TODO(FE-7)
            ),
            const SizedBox(width: AcSpace.s3),
            Tooltip(
              message:
                  '${l.export}  ${AcKbd.format('Mod+E', defaultTargetPlatform)}',
              child: FilledButton(
                key: const ValueKey('editor-export'),
                onPressed: onExport,
                child: Text(l.export),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ panels

class _Rail extends StatelessWidget {
  const _Rail();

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
            selected: true,
            onPressed: () {},
          ),
          AcIconButton(icon: Icons.music_note_outlined, tooltip: l.railMusic),
          AcIconButton(icon: Icons.title, tooltip: l.railText),
          AcIconButton(
            icon: Icons.subtitles_outlined,
            tooltip: l.railSubtitles,
          ),
          AcIconButton(icon: Icons.graphic_eq, tooltip: l.railRegions),
          AcIconButton(icon: Icons.flag_outlined, tooltip: l.railBannedWords),
        ],
      ),
    );
  }
}

class _MediaPanel extends StatelessWidget {
  const _MediaPanel();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return AcPanel(
      border: const AcBorderSides(right: true),
      padding: EdgeInsets.all(t.panelPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(l.mediaPanelTitle, style: t.text.titleM)),
              // TODO(FE-5): import picker.
              OutlinedButton.icon(
                onPressed: null,
                icon: const Icon(Icons.add, size: 16),
                label: Text(l.importMedia),
              ),
            ],
          ),
          Expanded(
            child: AcEmptyState(
              icon: Icons.perm_media_outlined,
              title: l.mediaPanelEmpty,
            ),
          ),
        ],
      ),
    );
  }
}

class _InspectorPanel extends StatelessWidget {
  const _InspectorPanel();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AcPanel(
      border: const AcBorderSides(left: true),
      child: AcEmptyState(icon: Icons.tune, title: l.inspectorEmpty),
    );
  }
}

// ------------------------------------------------------------------ preview

class _PreviewArea extends StatelessWidget {
  const _PreviewArea({required this.aspect});

  final ProjectAspect aspect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _PreviewStage(aspect: aspect)),
        const SizedBox(height: 48, child: _TransportBar()),
      ],
    );
  }
}

/// Canvas at the project aspect on the stage background (PreviewStage).
/// TODO(FE-8): replace the black box with the engine Texture widget.
class _PreviewStage extends StatelessWidget {
  const _PreviewStage({required this.aspect});

  final ProjectAspect aspect;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return ColoredBox(
      color: t.colors.page,
      child: Padding(
        padding: const EdgeInsets.all(AcSpace.s4),
        child: Center(
          child: AspectRatio(
            key: const ValueKey('preview-canvas'),
            aspectRatio: aspect.ratio,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black,
                border: Border.all(color: t.colors.border),
              ),
              child: Center(
                child: Text(
                  AppLocalizations.of(context).previewLabel,
                  style: t.text.caption.copyWith(color: t.colors.text3),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TransportBar extends StatelessWidget {
  const _TransportBar({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return AcPanel(
      border: const AcBorderSides(top: true),
      padding: const EdgeInsets.symmetric(horizontal: AcSpace.s4),
      child: Row(
        children: [
          Text(
            '00:00:00 / 00:00:00',
            style: (compact ? t.text.monoS : t.text.monoL).copyWith(
              color: t.colors.text1,
            ),
          ),
          const Spacer(),
          if (!compact)
            AcIconButton(icon: Icons.skip_previous, tooltip: l.toStart),
          AcIconButton(
            icon: Icons.chevron_left,
            tooltip: l.prevFrame,
            shortcut: '←',
          ),
          AcIconButton(
            icon: Icons.play_arrow,
            tooltip: l.play,
            shortcut: 'Space',
          ),
          AcIconButton(
            icon: Icons.chevron_right,
            tooltip: l.nextFrame,
            shortcut: '→',
          ),
          if (!compact) AcIconButton(icon: Icons.skip_next, tooltip: l.toEnd),
          const Spacer(),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ timeline

class _TimelineArea extends StatelessWidget {
  const _TimelineArea({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final c = t.colors;
    // Top to bottom: subtitles, text, overlay, main, audio (7.1).
    final tracks = <(String, Color, double, bool)>[
      (l.trackSubtitle, c.trackSubtitle, 28, false),
      (l.trackText, c.trackText, 28, false),
      (l.trackOverlay, c.trackOverlay, compact ? 36 : 48, false),
      (l.trackMain, c.trackMain, compact ? 72 : 112, true),
      (l.trackAudio, c.trackAudio, compact ? 44 : 56, false),
    ];
    return ColoredBox(
      key: const ValueKey('timeline'),
      color: c.bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!compact)
            const SizedBox(
              height: AcLayout.timelineToolbar,
              child: _TimelineToolbar(),
            ),
          // Ruler (TimeRuler) placeholder.
          SizedBox(
            height: AcLayout.timelineRuler,
            child: AcPanel(
              color: c.surface1,
              border: const AcBorderSides(bottom: true),
              child: const SizedBox.expand(),
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (final (name, color, h, isMain) in tracks)
                  SizedBox(
                    height: h,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: compact ? 28 : AcLayout.trackHeader,
                          child: _TrackHeader(
                            name: name,
                            color: color,
                            compact: compact,
                          ),
                        ),
                        Expanded(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              // Main track one step darker/lighter (7.1).
                              color: isMain ? c.surface1 : c.bg,
                              border: Border(
                                bottom: BorderSide(color: c.border),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(AcSpace.s4),
                  child: Text(
                    l.timelineEmpty,
                    style: t.text.caption.copyWith(color: c.text3),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
          if (!compact)
            SizedBox(
              height: AcLayout.timelineOverview,
              child: Semantics(
                label: l.overviewBar,
                child: AcPanel(
                  color: c.surface1,
                  border: const AcBorderSides(top: true),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TrackHeader extends StatelessWidget {
  const _TrackHeader({
    required this.name,
    required this.color,
    required this.compact,
  });

  final String name;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final dot = Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
    return AcPanel(
      color: t.colors.surface2,
      border: const AcBorderSides(right: true, bottom: true),
      padding: EdgeInsets.symmetric(horizontal: compact ? 0 : AcSpace.s3),
      child: compact
          ? Center(
              child: Tooltip(message: name, child: dot),
            )
          : Row(
              children: [
                dot,
                const SizedBox(width: AcSpace.s3),
                Expanded(
                  child: Text(
                    name,
                    style: t.text.caption.copyWith(color: t.colors.text2),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
    );
  }
}

class _TimelineToolbar extends StatelessWidget {
  const _TimelineToolbar();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    Widget divider() => Container(
      width: 1,
      height: 20,
      margin: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
      color: t.colors.border,
    );
    return AcPanel(
      border: const AcBorderSides(top: true, bottom: true),
      padding: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
      child: Row(
        children: [
          AcIconButton(
            icon: Icons.near_me_outlined,
            tooltip: l.toolSelect,
            shortcut: 'V',
            selected: true,
            onPressed: () {},
          ),
          AcIconButton(
            icon: Icons.volume_off_outlined,
            tooltip: l.toolMuteWord,
            shortcut: 'B',
          ),
          AcIconButton(
            icon: Icons.music_note_outlined,
            tooltip: l.toolMusicRegion,
            shortcut: 'G',
          ),
          divider(),
          AcIconButton(
            icon: Icons.content_cut,
            tooltip: l.actionSplit,
            shortcut: 'S',
          ),
          AcIconButton(
            icon: Icons.delete_outline,
            tooltip: l.actionDelete,
            shortcut: 'Del',
          ),
          AcIconButton(
            icon: Icons.copy_outlined,
            tooltip: l.actionDuplicate,
            shortcut: 'Mod+D',
          ),
          const Spacer(),
          AcIconButton(icon: Icons.align_horizontal_center, tooltip: l.snap),
          AcIconButton(
            icon: Icons.remove,
            tooltip: l.zoomOut,
            shortcut: 'Mod+-',
          ),
          AcIconButton(icon: Icons.add, tooltip: l.zoomIn, shortcut: 'Mod+='),
        ],
      ),
    );
  }
}

class _MobileToolbar extends StatelessWidget {
  const _MobileToolbar();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    Widget tool(IconData icon, String label) => SizedBox(
      width: 72,
      child: InkWell(
        onTap: () {},
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: t.colors.text2),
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
    return AcPanel(
      border: const AcBorderSides(top: true),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          tool(Icons.content_cut, l.actionSplit),
          tool(Icons.delete_outline, l.actionDelete),
          tool(Icons.copy_outlined, l.actionDuplicate),
          tool(Icons.volume_off_outlined, l.toolMuteWord),
          tool(Icons.music_note_outlined, l.toolMusicRegion),
          tool(Icons.video_library_outlined, l.railMedia),
        ],
      ),
    );
  }
}
