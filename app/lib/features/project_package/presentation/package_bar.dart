// The task that goes on in the background, below every screen
// (project-package.html C16): progress, then how it ended.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../application/package_job.dart';
import 'package_dialog.dart';

/// [child] with the bar below it, so that it never covers menus, tools or
/// the timeline.
class PackageBarArea extends ConsumerWidget {
  const PackageBarArea({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final job = ref.watch(packageJobProvider);
    final media = MediaQuery.of(context);
    return ValueListenableBuilder(
      valueListenable: ref.watch(packageDialogsProvider),
      child: child,
      builder: (_, open, child) {
        final show = job != null && open == 0;
        return Column(
          children: [
            Expanded(
              // The bar takes the space of the home indicator.
              child: MediaQuery(
                data: show ? media.removePadding(removeBottom: true) : media,
                child: child!,
              ),
            ),
            if (show) _Bar(job),
          ],
        );
      },
    );
  }
}

class _Bar extends ConsumerWidget {
  const _Bar(this.job);

  final PackageJob job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final name = job.order.projectName;
    final pct = (job.progress * 100).floor().clamp(0, 100);
    final (icon, color, text) = switch (job.phase) {
      PackagePhase.asking => (
        Icons.warning_amber_rounded,
        t.colors.warning,
        l.pkgBarAsk(name),
      ),
      PackagePhase.failed => (
        Icons.error_outline,
        t.colors.danger,
        l.pkgBarFailed(name),
      ),
      PackagePhase.done => (
        Icons.check,
        t.colors.success,
        job.isExport ? l.pkgBarExported(name) : l.pkgImported(name),
      ),
      _ => (
        Icons.inventory_2_outlined,
        t.colors.info,
        job.cancelling
            ? l.pkgCancelling
            : job.isExport
            ? l.pkgBarExport(name, pct)
            : l.pkgBarImport(name, pct),
      ),
    };
    // Above the navigator: its own context has no overlay for dialogs.
    void view() {
      final c = ref
          .read(appRouterProvider)
          .routerDelegate
          .navigatorKey
          .currentContext;
      if (c != null) showPackageJob(c);
    }

    return Material(
      key: const ValueKey('pkg-bar'),
      color: t.colors.surface3,
      shape: Border(top: BorderSide(color: t.colors.borderStrong)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AcSpace.s4,
            vertical: AcSpace.s2,
          ),
          child: Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: AcSpace.s3),
              Flexible(
                child: Text(
                  text,
                  style: t.text.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton(
                key: const ValueKey('pkg-bar-view'),
                onPressed: view,
                child: Text(l.pkgView),
              ),
              if (!job.busy)
                IconButton(
                  key: const ValueKey('pkg-bar-close'),
                  iconSize: 16,
                  onPressed: ref.read(packageJobProvider.notifier).dismiss,
                  icon: Icon(Icons.close, semanticLabel: l.closeLabel),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
