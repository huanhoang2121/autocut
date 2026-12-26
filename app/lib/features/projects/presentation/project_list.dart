// Project list UI (home.html, F-001, F-003): grid of ProjectCard with
// open / rename / duplicate / delete, creator select, new-project flow.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/partial_media_chip.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/domain/timeline_geometry.dart';
import '../../export/presentation/export_fields.dart' show bytesText;
import '../../project_package/application/package_job.dart';
import '../../project_package/presentation/package_dialog.dart';
import '../application/projects_controller.dart';
import '../domain/project_summary.dart';

bool get _apple =>
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.iOS;

/// Creates a project (default name `Dự án dd-MM-yyyy HH:mm`, F-001 1) with
/// the remembered creator and opens it in the editor.
Future<void> createAndOpenProject(
  BuildContext context,
  WidgetRef ref,
  ProjectAspect aspect,
) async {
  final l = AppLocalizations.of(context);
  final router = GoRouter.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final name = l.defaultProjectName(
    DateFormat('dd-MM-yyyy HH:mm').format(DateTime.now()),
  );
  try {
    final creator = await ref.read(selectedCreatorProvider.future);
    final folder = await ref
        .read(projectsControllerProvider.notifier)
        .create(name: name, aspect: aspect, creatorId: creator);
    router.go(AppRoutes.editor(folder));
  } on EngineException catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(l.actionFailed(e.message ?? e.error.wireName))),
    );
  }
}

/// "Creator" box on the new-project card; remembers the last choice. With
/// [onChanged] it shows [value] of something else and tells that too.
class CreatorSelect extends ConsumerWidget {
  const CreatorSelect({super.key, this.value, this.onChanged});

  final String? value;
  final ValueChanged<String?>? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final creators = ref.watch(creatorsProvider);
    final selected = onChanged == null
        ? ref.watch(selectedCreatorProvider).value
        : value;
    return PopupMenuButton<String>(
      key: const ValueKey('creator-select'),
      tooltip: l.creatorLabel,
      initialValue: selected ?? '',
      onSelected: (v) {
        final id = v.isEmpty ? null : v;
        ref.read(selectedCreatorProvider.notifier).select(id);
        onChanged?.call(id);
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: '', child: Text(l.creatorNone)),
        for (final c in creators) PopupMenuItem(value: c, child: Text(c)),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AcSpace.s3,
          vertical: AcSpace.s1,
        ),
        decoration: BoxDecoration(
          color: t.colors.surface3,
          borderRadius: BorderRadius.circular(AcRadius.sm),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              selected ?? l.creatorNone,
              style: t.text.caption.copyWith(color: t.colors.text1),
            ),
            Icon(Icons.arrow_drop_down, size: 16, color: t.colors.text2),
          ],
        ),
      ),
    );
  }
}

/// Header count text "N dự án".
class ProjectCountText extends ConsumerWidget {
  const ProjectCountText({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.ac;
    final n = ref.watch(projectsControllerProvider).value?.length ?? 0;
    return Text(
      AppLocalizations.of(context).projectCount(n),
      style: t.text.bodyS.copyWith(color: t.colors.text3),
    );
  }
}

/// Project grid sliver: 5/4/3/2 columns by width (screens/README.md 1).
class ProjectsSliver extends ConsumerWidget {
  const ProjectsSliver({super.key, required this.windowClass});

  final AcWindowClass windowClass;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final async = ref.watch(projectsControllerProvider);
    switch (async) {
      case AsyncData(:final value) when value.isNotEmpty:
        final columns = switch (windowClass) {
          AcWindowClass.large => 5,
          AcWindowClass.expanded => 4,
          AcWindowClass.medium => 3,
          AcWindowClass.compact => 2,
        };
        // Lazily built grid: 200 projects stay smooth (F-001 3).
        return SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: AcSpace.s4,
            crossAxisSpacing: AcSpace.s4,
            mainAxisExtent: 220,
          ),
          itemCount: value.length,
          itemBuilder: (context, i) =>
              ProjectCard(key: ValueKey(value[i].folder), project: value[i]),
        );
      case AsyncError(:final error):
        return SliverToBoxAdapter(
          child: AcEmptyState(
            icon: Icons.error_outline,
            title: l.projectsLoadError('$error'),
          ),
        );
      case AsyncData():
        return SliverFillRemaining(
          hasScrollBody: false,
          child: AcEmptyState(
            icon: Icons.movie_creation_outlined,
            title: l.noProjectsTitle,
            description: l.noProjectsDescription,
          ),
        );
      default:
        return const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(AcSpace.s8),
            child: Center(child: CircularProgressIndicator()),
          ),
        );
    }
  }
}

enum _Action { open, rename, duplicate, package, delete }

class ProjectCard extends ConsumerStatefulWidget {
  const ProjectCard({super.key, required this.project});

  final ProjectSummary project;

  @override
  ConsumerState<ProjectCard> createState() => _ProjectCardState();
}

class _ProjectCardState extends ConsumerState<ProjectCard> {
  final _focus = FocusNode();
  bool _focused = false;
  bool _hover = false;

  /// Open while a second click counts as a double click.
  Timer? _doubleTapWindow;

  ProjectSummary get p => widget.project;
  bool get _locked => p.error != null;

  @override
  void dispose() {
    _doubleTapWindow?.cancel();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _run(_Action a) async {
    final l = AppLocalizations.of(context);
    final ctrl = ref.read(projectsControllerProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    try {
      switch (a) {
        case _Action.open:
          if (!_locked) context.go(AppRoutes.editor(p.folder));
        case _Action.rename:
          final name = await showRenameProjectDialog(context, p.name);
          if (name != null && name != p.name) {
            await ctrl.rename(p.folder, name);
          }
        case _Action.duplicate:
          await ctrl.duplicate(p.folder, _duplicateName(l, p.name));
        case _Action.package:
          await showPackageExport(
            context,
            folder: p.folder,
            projectName: p.name,
          );
        case _Action.delete:
          final jobs = ref.read(packageJobProvider.notifier);
          bool packing() {
            if (!jobs.packing(p.folder)) return false;
            messenger.showSnackBar(SnackBar(content: Text(l.pkgDeletePacking)));
            return true;
          }

          if (packing()) return;
          final choice = await confirmDeleteProject(
            context,
            p.name,
            ownedMedia: ctrl.ownedMedia(p.folder),
          );
          if (choice != null && !packing()) {
            await ctrl.delete(p.folder, ownedMedia: choice.ownedMedia);
          }
      }
    } on EngineException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(l.actionFailed(e.message ?? e.error.wireName))),
      );
    }
  }

  void _onDesktopTap() {
    if (_doubleTapWindow?.isActive ?? false) {
      _doubleTapWindow!.cancel();
      _doubleTapWindow = null;
      _run(_Action.open);
    } else {
      _doubleTapWindow = Timer(kDoubleTapTimeout, () {});
      _focus.requestFocus();
    }
  }

  /// `<name> (bản sao)`, cut to the 100-character limit (F-001 5).
  static String _duplicateName(AppLocalizations l, String name) {
    final full = l.duplicateName(name);
    if (full.characters.length <= 100) return full;
    final suffix = full.characters.skip(name.characters.length).toString();
    final keep = 100 - suffix.characters.length;
    return name.characters.take(keep).toString() + suffix;
  }

  List<PopupMenuEntry<_Action>> _menuItems(AppLocalizations l) => [
    PopupMenuItem(
      value: _Action.open,
      enabled: !_locked,
      child: _MenuRow(l.menuOpen, 'Enter'),
    ),
    PopupMenuItem(
      value: _Action.rename,
      enabled: !_locked,
      child: _MenuRow(l.menuRename, 'F2'),
    ),
    PopupMenuItem(
      value: _Action.duplicate,
      enabled: !_locked,
      child: _MenuRow(l.menuDuplicate, 'Mod+D'),
    ),
    PopupMenuItem(
      key: const ValueKey('menu-export-package'),
      value: _Action.package,
      enabled: !_locked && (ref.read(packageSupportProvider) ?? false),
      child: _MenuRow(
        ref.read(packageSupportProvider) == false
            ? '${l.pkgExport}\n${l.pkgNeedUpdate}'
            : l.pkgExport,
        null,
      ),
    ),
    const PopupMenuDivider(),
    PopupMenuItem(
      value: _Action.delete,
      child: _MenuRow(l.menuDelete, 'Del', danger: true),
    ),
  ];

  Future<void> _showMenuAt(Offset global) async {
    final l = AppLocalizations.of(context);
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final a = await showMenu<_Action>(
      context: context,
      position: RelativeRect.fromRect(
        global & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: _menuItems(l),
    );
    if (a != null) await _run(a);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final compact = AcWindowClass.of(MediaQuery.sizeOf(context).width)
        .isCompact;
    final fps = const FrameRate.fps(30);
    final duration = formatTimecode(
      Flicks.toSeconds(p.durationFl),
      fps,
      withFrames: false,
    );
    final mod = SingleActivator(
      LogicalKeyboardKey.keyD,
      control: !_apple,
      meta: _apple,
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): () =>
            _run(_Action.open),
        const SingleActivator(LogicalKeyboardKey.f2): () =>
            _run(_Action.rename),
        mod: () => _run(_Action.duplicate),
        const SingleActivator(LogicalKeyboardKey.delete): () =>
            _run(_Action.delete),
      },
      child: Focus(
        focusNode: _focus,
        onFocusChange: (f) => setState(() => _focused = f),
        child: MouseRegion(
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            onSecondaryTapUp: (d) => _showMenuAt(d.globalPosition),
            onLongPressStart: compact
                ? (d) => _showMenuAt(d.globalPosition)
                : null,
            child: Material(
              color: _hover ? t.colors.surface2 : t.colors.surface1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AcRadius.lg),
                side: BorderSide(
                  color: _focused ? t.colors.accent : t.colors.border,
                  width: _focused ? 2 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey('project-card-${p.folder}'),
                // Desktop: click focuses, double-click/Enter opens; phone: tap
                // opens (screens/README.md 1).
                // Double-click is detected by hand: an `onDoubleTap` here would
                // hold the gesture arena and delay the inner menu button.
                onTap: compact ? () => _run(_Action.open) : _onDesktopTap,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ColoredBox(
                        color: t.colors.page,
                        child: Stack(
                          children: [
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.all(AcSpace.s3),
                                child: AspectRatio(
                                  aspectRatio: p.aspect.ratio,
                                  // TODO(FE-8): thumbnail.jpg (first frame).
                                  child: ColoredBox(
                                    color: t.colors.surface3,
                                    child: Center(
                                      child: Icon(
                                        _locked
                                            ? Icons.lock_outline
                                            : Icons.movie_outlined,
                                        color: t.colors.text3,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: AcSpace.s3,
                              bottom: AcSpace.s3,
                              child: AcChip(duration),
                            ),
                            Positioned(
                              right: AcSpace.s3,
                              bottom: AcSpace.s3,
                              child: AcChip(p.aspect.wire),
                            ),
                            if (_locked)
                              Positioned(
                                left: AcSpace.s3,
                                top: AcSpace.s3,
                                child: AcChip(
                                  p.error == AcError.versionTooNew
                                      ? l.projectNeedsUpdate
                                      : l.projectUnreadable,
                                ),
                              )
                            else if (p.importedFrom != null || p.partialMedia)
                              Positioned(
                                left: AcSpace.s3,
                                top: AcSpace.s3,
                                child: Tooltip(
                                  message: [
                                    if (p.importedFrom?.at case final at?)
                                      l.pkgImportedAt(
                                        DateFormat('dd/MM/yyyy HH:mm')
                                            .format(at),
                                      ),
                                    if (p.partialMedia) l.partialMediaTip,
                                  ].join('\n'),
                                  child: AcChip(
                                    '${p.partialMedia ? '$partialGlyph ' : ''}'
                                    '${l.pkgFromPackage}',
                                    key: ValueKey('from-package-${p.folder}'),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AcSpace.s4,
                        AcSpace.s3,
                        AcSpace.s1,
                        AcSpace.s3,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.name,
                                  style: t.text.titleS,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  [
                                    ?p.creatorId,
                                    formatModified(l, p.modifiedAt),
                                  ].join(' · '),
                                  style: t.text.caption.copyWith(
                                    color: t.colors.text3,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          PopupMenuButton<_Action>(
                            key: ValueKey('project-menu-${p.folder}'),
                            tooltip: l.projectMenu,
                            icon: Icon(
                              Icons.more_horiz,
                              size: t.iconSize,
                              color: t.colors.text2,
                            ),
                            onSelected: _run,
                            itemBuilder: (_) => _menuItems(l),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow(this.label, this.keys, {this.danger = false});

  final String label;
  final String? keys;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: t.text.body.copyWith(
              color: danger ? t.colors.danger : t.colors.text1,
            ),
          ),
        ),
        if (keys case final k?) ...[
          const SizedBox(width: AcSpace.s5),
          AcKbd(k),
        ],
      ],
    );
  }
}

/// "vừa xong", "N phút trước", "Hôm qua 21:40", `dd/MM/yyyy` after 7 days
/// (design-system.md 3.3).
String formatModified(AppLocalizations l, DateTime when, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final diff = n.difference(when);
  if (diff.inMinutes < 1) return l.timeJustNow;
  if (diff.inMinutes < 60) return l.timeMinutesAgo(diff.inMinutes);
  final today = DateTime(n.year, n.month, n.day);
  if (!when.isBefore(today)) return l.timeHoursAgo(diff.inHours);
  final yesterday = today.subtract(const Duration(days: 1));
  if (!when.isBefore(yesterday)) {
    return l.timeYesterday(DateFormat('HH:mm').format(when));
  }
  if (diff.inDays < 7) return DateFormat('dd/MM HH:mm').format(when);
  return DateFormat('dd/MM/yyyy').format(when);
}

/// Rename dialog: 1-100 characters (graphemes), trimmed, empty rejected
/// (F-001 7 m5). Returns the new name or null.
Future<String?> showRenameProjectDialog(BuildContext context, String current) {
  return showDialog<String>(
    context: context,
    builder: (context) => _RenameDialog(current: current),
  );
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.current});

  final String current;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _controller = TextEditingController(text: widget.current)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.current.length,
    );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _controller.text.trim();
    if (v.isEmpty) {
      setState(() => _error = AppLocalizations.of(context).nameEmptyError);
      return;
    }
    // TODO(NFR-04): NFC-normalize (no built-in NFC in Dart; engine also
    // normalizes on project.set_name).
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.renameTitle),
      content: SizedBox(
        width: 400,
        child: TextField(
          key: const ValueKey('rename-field'),
          controller: _controller,
          autofocus: true,
          // maxLength counts grapheme clusters; pasted text is truncated.
          maxLength: 100,
          maxLengthEnforcement: MaxLengthEnforcement.enforced,
          decoration: InputDecoration(errorText: _error),
          onSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const ValueKey('rename-save'),
          onPressed: _submit,
          child: Text(l.save),
        ),
      ],
    );
  }
}

/// What to delete with a project.
typedef DeleteChoice = ({bool ownedMedia});

/// Delete confirmation; the danger button is never the Enter default
/// (design-system.md 8.1 AcDialog). Null = cancelled. [ownedMedia] = imported
/// media that could go too (F-073 12), null when there is none.
Future<DeleteChoice?> confirmDeleteProject(
  BuildContext context,
  String name, {
  required Future<OwnedMedia?> ownedMedia,
}) => showDialog<DeleteChoice>(
  context: context,
  builder: (_) => _DeleteDialog(name: name, ownedMedia: ownedMedia),
);

class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog({required this.name, required this.ownedMedia});

  final String name;
  final Future<OwnedMedia?> ownedMedia;

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  bool _checking = true;
  OwnedMedia? _media;
  bool _withMedia = true;

  @override
  void initState() {
    super.initState();
    unawaited(_check());
  }

  Future<void> _check() async {
    OwnedMedia? media;
    try {
      media = await widget.ownedMedia;
    } on Object {
      // Not known: the media stay.
    }
    if (!mounted) return;
    setState(() {
      _media = media;
      _checking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final caption = t.text.caption.copyWith(color: t.colors.text2);
    return AlertDialog(
      title: Text(l.deleteTitle),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.deleteMessage(widget.name)),
            if (_checking)
              Padding(
                padding: const EdgeInsets.only(top: AcSpace.s4),
                child: Text(l.pkgDeleteChecking, style: caption),
              )
            else if (_media case final media?)
              CheckboxListTile(
                key: const ValueKey('delete-media'),
                value: _withMedia,
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: Text(l.pkgDeleteMedia, style: t.text.body),
                subtitle: Text(
                  l.pkgDeleteMediaNote(bytesText(context, media.bytes)),
                  style: caption,
                ),
                onChanged: (v) => setState(() => _withMedia = v ?? false),
              ),
          ],
        ),
      ),
      actions: [
        OutlinedButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const ValueKey('delete-confirm'),
          style: FilledButton.styleFrom(
            backgroundColor: t.colors.danger,
            foregroundColor: Colors.white,
          ),
          onPressed: _checking
              ? null
              : () =>
                    Navigator.of(context)
                        .pop((ownedMedia: _media != null && _withMedia)),
          child: Text(l.delete),
        ),
      ],
    );
  }
}
