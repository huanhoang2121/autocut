// Home / project list (docs/02-design/screens/home.html, F-001, F-003), with
// the videos from links (F-062). The file drop is not wired yet.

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
import '../../ai_control/application/ai_control.dart';
import '../../ai_control/presentation/ai_settings.dart';
import '../../downloads/application/download_settings.dart';
import '../../downloads/application/downloads_controller.dart';
import '../../downloads/presentation/downloads_panel.dart';
import '../../downloads/presentation/link_dialog.dart';
import '../../music/presentation/music_log_dialogs.dart';
import '../../music_volume/presentation/volume_levels_dialog.dart';
import '../../project_package/application/package_job.dart';
import '../../project_package/presentation/package_dialog.dart';
import '../../project_package/presentation/package_drop.dart';
import '../../projects/presentation/project_list.dart';
import '../../talkshow/application/talkshow_controller.dart';
import '../../talkshow/application/talkshow_settings.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static bool get _apple =>
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.iOS;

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
            createAndOpenProject(context, ref, ProjectAspect.portrait),
        SingleActivator(
          LogicalKeyboardKey.keyL,
          control: !_apple,
          meta: _apple,
        ): () =>
            showLinkDialog(context),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: t.colors.bg,
          body: PackageDropArea(
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wc = AcWindowClass.of(constraints.maxWidth);
                  final main = _HomeMain(
                    windowClass: wc,
                    onNewProject: (a) => createAndOpenProject(context, ref, a),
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
    final downloads = ref.watch(downloadsProvider.select((s) => s.activeCount));
    Widget item(
      IconData icon,
      String label, {
      bool selected = false,
      Key? key,
      VoidCallback? onTap,
      Widget? trailing,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AcSpace.s1),
      child: Material(
        color: selected ? t.colors.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(AcRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AcRadius.md),
          key: key,
          onTap: selected ? null : onTap ?? () {},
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
                ?trailing,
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
          item(
            Icons.download_outlined,
            l.navDownloads,
            key: const ValueKey('home-downloads'),
            onTap: () => showDownloads(context),
            trailing: downloads > 0 ? AcChip('$downloads', accent: true) : null,
          ),
          item(
            Icons.music_note_outlined,
            l.navMyMusic,
            key: const ValueKey('home-music'),
            onTap: () => openMusicLog(context),
          ),
          item(Icons.flag_outlined, l.navBannedWords),
          _TalkshowEntry(item: item),
          const Spacer(),
          // So far those of the AI channel (F-075) and the music (F-071).
          item(
            Icons.settings_outlined,
            l.navSettings,
            key: const ValueKey('home-settings'),
            onTap: ref.watch(aiControlSupportedProvider)
                ? () => showAiSettings(
                    context,
                    more: TextButton(
                      key: const ValueKey('settings-music-levels'),
                      onPressed: () => showVolumeLevels(context),
                      child: Text('${l.avolLevelsTitle}…'),
                    ),
                  )
                : () => showVolumeLevels(context),
          ),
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

/// The way to the automatic talkshow (F-063), with the number of lives that
/// wait for a review, or how far the analysis is. Phones and tablets only see
/// that it exists.
class _TalkshowEntry extends ConsumerWidget {
  const _TalkshowEntry({required this.item});

  final Widget Function(
    IconData icon,
    String label, {
    Key? key,
    VoidCallback? onTap,
    Widget? trailing,
  })
  item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    const key = ValueKey('home-talkshow');
    const icon = Icons.view_sidebar_outlined;
    if (!ref.watch(talkshowDesktopProvider)) {
      return Tooltip(
        message: l.tsPhone,
        triggerMode: TooltipTriggerMode.tap,
        child: Opacity(
          opacity: 0.45,
          child: AbsorbPointer(child: item(icon, l.navTalkshowAuto, key: key)),
        ),
      );
    }
    final (ready, percent) = ref.watch(
      talkshowControllerProvider.select((s) => (s.readyCount, s.run?.percent)),
    );
    return item(
      icon,
      l.navTalkshowAuto,
      key: key,
      onTap: () => context.go(AppRoutes.talkshow),
      trailing: percent != null
          ? AcChip('$percent%', accent: true)
          : ready > 0
          ? AcChip('$ready', accent: true)
          : null,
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
    final packages = ref.watch(packageSupportProvider);
    final desktop = ref.watch(talkshowDesktopProvider);
    final updateNeeded = packages == false ? l.pkgNeedUpdate : '';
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
                  const SizedBox(width: AcSpace.s2),
                  Flexible(
                    child: Tooltip(
                      message: updateNeeded,
                      child: OutlinedButton.icon(
                        key: const ValueKey('import-package'),
                        onPressed: packages ?? false
                            ? () => showPackageImport(context)
                            : null,
                        icon: const Icon(Icons.unarchive_outlined, size: 16),
                        label: Text(
                          l.importPackage,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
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
                if (windowClass.isCompact)
                  PopupMenuButton<void>(
                    key: const ValueKey('home-menu'),
                    icon: Icon(
                      Icons.more_horiz,
                      size: t.iconSize,
                      color: t.colors.text2,
                    ),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        key: const ValueKey('import-package'),
                        enabled: packages ?? false,
                        onTap: () => showPackageImport(context),
                        child: Text(
                          packages == false
                              ? '${l.pkgImport}\n$updateNeeded'
                              : l.pkgImport,
                        ),
                      ),
                      if (desktop)
                        PopupMenuItem(
                          key: const ValueKey('home-downloads'),
                          onTap: () => showDownloads(context),
                          child: Text(l.navDownloads),
                        ),
                      PopupMenuItem(
                        key: const ValueKey('home-talkshow'),
                        enabled: desktop,
                        onTap: () => context.go(AppRoutes.talkshow),
                        child: Text(
                          desktop
                              ? l.navTalkshowAuto
                              : '${l.navTalkshowAuto}\n${l.tsPhone}',
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(pad, AcSpace.s6, pad, 0),
          sliver: SliverToBoxAdapter(
            // Three next to each other need the room.
            child: LayoutBuilder(
              builder: (_, box) => box.maxWidth < 720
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
                const ProjectCountText(),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(pad, 0, pad, pad),
          sliver: ProjectsSliver(windowClass: windowClass),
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
              const CreatorSelect(),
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

class _LinkImportCard extends ConsumerStatefulWidget {
  const _LinkImportCard();

  @override
  ConsumerState<_LinkImportCard> createState() => _LinkImportCardState();
}

class _LinkImportCardState extends ConsumerState<_LinkImportCard> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _analyze() async {
    final added = await showLinkDialog(context, text: _text.text);
    if (!added || !mounted) return;
    setState(_text.clear);
    // Narrow windows have no column for the queue.
    if (ref.read(downloadViewsProvider).value == 0) {
      await showDownloads(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final desktop = ref.watch(downloadsDesktopProvider);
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
              if (desktop) const AcKbd('Mod+L'),
              Text(
                desktop ? l.importFromLinkHint : l.dlPhone,
                style: t.text.caption.copyWith(color: t.colors.text3),
              ),
            ],
          ),
          if (desktop) ...[
            const SizedBox(height: AcSpace.s4),
            TextField(
              key: const ValueKey('home-links'),
              controller: _text,
              minLines: 2,
              maxLines: 3,
              onChanged: (_) => setState(() {}),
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
                OutlinedButton(
                  key: const ValueKey('home-analyze'),
                  onPressed: _text.text.trim().isNotEmpty ? _analyze : null,
                  child: Text(l.analyze),
                ),
              ],
            ),
          ],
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
  Widget build(BuildContext context) => const AcPanel(
    border: AcBorderSides(left: true),
    padding: EdgeInsets.all(AcSpace.s5),
    child: DownloadsPanel(),
  );
}
