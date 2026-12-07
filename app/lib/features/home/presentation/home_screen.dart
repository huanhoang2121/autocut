// Home / project list skeleton (docs/02-design/screens/home.html, F-001,
// F-003). Layout only: project list, link import, downloads and file drop
// are wired in FE-4 / FE-5 / F-062.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/settings/app_settings.dart';
import '../../../l10n/gen/app_localizations.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static bool get _apple =>
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.iOS;

  void _newProject(BuildContext context, ProjectAspect aspect) {
    // TODO(FE-4): create the project through EngineApi.createProject and
    // navigate with its real id.
    context.go(AppRoutes.editor('new', aspect: aspect));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.ac;
    return CallbackShortcuts(
      bindings: {
        SingleActivator(
          LogicalKeyboardKey.keyN,
          control: !_apple,
          meta: _apple,
        ): () =>
            _newProject(context, ProjectAspect.portrait),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: t.colors.bg,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wc = AcWindowClass.of(constraints.maxWidth);
                final main = _HomeMain(
                  windowClass: wc,
                  onNewProject: (a) => _newProject(context, a),
                );
                if (wc.isCompact) return main;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(
                      width: AcLayout.homeSidebar,
                      child: _Sidebar(),
                    ),
                    Expanded(child: main),
                    if (wc.isDesktopLayout)
                      const SizedBox(
                        width: AcLayout.homeDownloads,
                        child: _DownloadsColumn(),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final engine = ref.watch(engineProvider);
    Widget item(IconData icon, String label, {bool selected = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AcSpace.s1),
          child: Material(
            color: selected ? t.colors.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(AcRadius.md),
            child: InkWell(
              borderRadius: BorderRadius.circular(AcRadius.md),
              onTap: selected ? null : () {},
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AcSpace.s3,
                  vertical: AcSpace.s3,
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      size: t.iconSize,
                      color: selected ? t.colors.accent : t.colors.text2,
                    ),
                    const SizedBox(width: AcSpace.s3),
                    Expanded(
                      child: Text(
                        label,
                        style: t.text.label.copyWith(
                          color: selected ? t.colors.text1 : t.colors.text2,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

    return AcPanel(
      border: const AcBorderSides(right: true),
      padding: const EdgeInsets.all(AcSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AcSpace.s3,
              vertical: AcSpace.s4,
            ),
            child: Text(l.appTitle, style: t.text.titleM),
          ),
          item(Icons.grid_view_outlined, l.navProjects, selected: true),
          item(Icons.download_outlined, l.navDownloads),
          item(Icons.music_note_outlined, l.navMyMusic),
          item(Icons.flag_outlined, l.navBannedWords),
          item(Icons.view_sidebar_outlined, l.navTalkshowAuto),
          const Spacer(),
          item(Icons.settings_outlined, l.navSettings),
          const SizedBox(height: AcSpace.s3),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
            child: Wrap(
              spacing: AcSpace.s2,
              runSpacing: AcSpace.s2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  l.internalBuild('0.1'),
                  style: t.text.caption.copyWith(color: t.colors.text3),
                ),
                switch (engine) {
                  AsyncData(:final value) => AcChip(
                    ref.watch(engineBackendProvider) == EngineBackend.fake
                        ? '${l.engineFakeBadge} ${value.versionString}'
                        : value.versionString,
                  ),
                  AsyncError(:final error) => Text(
                    l.engineError('$error'),
                    style: t.text.caption.copyWith(color: t.colors.danger),
                  ),
                  _ => Text(
                    l.engineLoading,
                    style: t.text.caption.copyWith(color: t.colors.text3),
                  ),
                },
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeMain extends ConsumerWidget {
  const _HomeMain({required this.windowClass, required this.onNewProject});

  final AcWindowClass windowClass;
  final ValueChanged<ProjectAspect> onNewProject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final pad = windowClass.isCompact ? AcSpace.s5 : AcSpace.s7;
    final startCards = [
      _NewProjectCard(onNewProject: onNewProject),
      const _LinkImportCard(),
      const _DropZoneCard(),
    ];
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(pad, pad, pad, 0),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                Text(l.navProjects, style: t.text.display),
                const SizedBox(width: AcSpace.s5),
                if (!windowClass.isCompact)
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 360),
                        child: TextField(
                          decoration: InputDecoration(
                            hintText: l.searchProjects,
                            prefixIcon: const Icon(Icons.search, size: 16),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  const Spacer(),
                if (!windowClass.isCompact) ...[
                  OutlinedButton.icon(
                    onPressed: null, // TODO(F-073): package import (M3).
                    icon: const Icon(Icons.unarchive_outlined, size: 16),
                    label: Text(l.importPackage),
                  ),
                  const SizedBox(width: AcSpace.s3),
                ],
                AcIconButton(
                  icon: t.brightness == Brightness.dark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  tooltip: l.toggleTheme,
                  onPressed: () =>
                      ref.read(themeModeProvider.notifier).toggle(),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(pad, AcSpace.s6, pad, 0),
          sliver: SliverToBoxAdapter(
            child: windowClass.isCompact
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final c in startCards) ...[
                        c,
                        const SizedBox(height: AcSpace.s4),
                      ],
                    ],
                  )
                : IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 5, child: startCards[0]),
                        const SizedBox(width: AcSpace.s4),
                        Expanded(flex: 5, child: startCards[1]),
                        const SizedBox(width: AcSpace.s4),
                        Expanded(flex: 3, child: startCards[2]),
                      ],
                    ),
                  ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(pad, AcSpace.s8, pad, AcSpace.s3),
          sliver: SliverToBoxAdapter(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(l.recent, style: t.text.titleM),
                const SizedBox(width: AcSpace.s3),
                Text(
                  l.projectCount(0),
                  style: t.text.bodyS.copyWith(color: t.colors.text3),
                ),
              ],
            ),
          ),
        ),
        // TODO(FE-4): project grid (5/4/3/2 columns by width class).
        SliverFillRemaining(
          hasScrollBody: false,
          child: AcEmptyState(
            icon: Icons.movie_creation_outlined,
            title: l.noProjectsTitle,
            description: l.noProjectsDescription,
          ),
        ),
      ],
    );
  }
}

class _StartCard extends StatelessWidget {
  const _StartCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Container(
      padding: const EdgeInsets.all(AcSpace.s5),
      decoration: BoxDecoration(
        color: t.colors.surface1,
        borderRadius: BorderRadius.circular(AcRadius.lg),
        border: Border.all(color: t.colors.border),
      ),
      child: child,
    );
  }
}

class _NewProjectCard extends StatelessWidget {
  const _NewProjectCard({required this.onNewProject});

  final ValueChanged<ProjectAspect> onNewProject;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return _StartCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AcSpace.s2,
            runSpacing: AcSpace.s2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.add, size: t.iconSize, color: t.colors.accent),
              Text(l.newProject, style: t.text.titleS),
              const AcKbd('Mod+N'),
            ],
          ),
          const SizedBox(height: AcSpace.s4),
          Row(
            children: [
              for (final a in ProjectAspect.values) ...[
                Expanded(
                  child: _AspectTile(
                    aspect: a,
                    highlighted: a == ProjectAspect.portrait,
                    onTap: () => onNewProject(a),
                  ),
                ),
                if (a != ProjectAspect.values.last)
                  const SizedBox(width: AcSpace.s3),
              ],
            ],
          ),
          const SizedBox(height: AcSpace.s4),
          Wrap(
            spacing: AcSpace.s3,
            runSpacing: AcSpace.s2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l.creatorLabel,
                style: t.text.label.copyWith(color: t.colors.text2),
              ),
              // TODO(F-051 4c): creator list + remember last choice.
              AcChip(l.creatorNone),
            ],
          ),
        ],
      ),
    );
  }
}

class _AspectTile extends StatelessWidget {
  const _AspectTile({
    required this.aspect,
    required this.highlighted,
    required this.onTap,
  });

  final ProjectAspect aspect;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final fg = highlighted ? t.colors.onAccent : t.colors.text1;
    return Semantics(
      button: true,
      label: aspect.wire,
      child: Material(
        color: highlighted ? t.colors.accent : t.colors.surface3,
        borderRadius: BorderRadius.circular(AcRadius.md),
        child: InkWell(
          key: ValueKey('aspect-${aspect.wire}'),
          borderRadius: BorderRadius.circular(AcRadius.md),
          onTap: onTap,
          child: SizedBox(
            height: 72,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  height: 28,
                  child: AspectRatio(
                    aspectRatio: aspect.ratio,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: fg, width: 1.5),
                        borderRadius: BorderRadius.circular(AcRadius.xs),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AcSpace.s2),
                Text(aspect.wire, style: t.text.label.copyWith(color: fg)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LinkImportCard extends StatelessWidget {
  const _LinkImportCard();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return _StartCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AcSpace.s2,
            runSpacing: AcSpace.s2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.link, size: t.iconSize, color: t.colors.text2),
              Text(l.importFromLink, style: t.text.titleS),
              const AcKbd('Mod+L'),
              Text(
                l.importFromLinkHint,
                style: t.text.caption.copyWith(color: t.colors.text3),
              ),
            ],
          ),
          const SizedBox(height: AcSpace.s4),
          // TODO(F-062): downloader (M2).
          TextField(
            minLines: 2,
            maxLines: 3,
            decoration: InputDecoration(hintText: l.pasteLinkHint),
          ),
          const SizedBox(height: AcSpace.s3),
          Row(
            children: [
              Expanded(
                child: Text(
                  l.linkRightsNotice,
                  style: t.text.caption.copyWith(color: t.colors.text3),
                ),
              ),
              const SizedBox(width: AcSpace.s3),
              OutlinedButton(onPressed: null, child: Text(l.analyze)),
            ],
          ),
        ],
      ),
    );
  }
}

class _DropZoneCard extends StatelessWidget {
  const _DropZoneCard();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return _StartCard(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.file_upload_outlined, color: t.colors.text3, size: 24),
          const SizedBox(height: AcSpace.s3),
          Text(l.dropFilesTitle, style: t.text.titleS),
          const SizedBox(height: AcSpace.s1),
          Text(
            l.dropFilesDescription,
            style: t.text.caption.copyWith(color: t.colors.text3),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AcSpace.s4),
          // TODO(FE-5): file picker + desktop drag and drop.
          OutlinedButton(onPressed: null, child: Text(l.chooseFiles)),
        ],
      ),
    );
  }
}

class _DownloadsColumn extends StatelessWidget {
  const _DownloadsColumn();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return AcPanel(
      border: const AcBorderSides(left: true),
      padding: const EdgeInsets.all(AcSpace.s5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.downloadsTitle, style: t.text.titleM),
          Expanded(
            child: AcEmptyState(
              icon: Icons.download_outlined,
              title: l.noDownloads,
            ),
          ),
        ],
      ),
    );
  }
}
