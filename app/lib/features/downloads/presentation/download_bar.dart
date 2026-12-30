// Downloads that go on in the background, below every screen that does not
// show the queue.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../application/download_settings.dart';
import '../application/downloads_controller.dart';
import '../domain/download_item.dart';
import 'downloads_panel.dart';

class DownloadBarArea extends ConsumerWidget {
  const DownloadBarArea({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(downloadsDesktopProvider)) return child;
    final (count, percent) = ref.watch(
      downloadsProvider.select((s) {
        final on = [
          for (final i in s.items)
            if (i.status.active || i.status == DownloadStatus.waitingNetwork) i,
        ];
        var all = 0, got = 0;
        var known = true;
        for (final i in on) {
          all += i.quality.bytes ?? 0;
          got += i.received;
          known = known && i.quality.bytes != null;
        }
        return (
          on.length,
          known && all > 0 ? (got * 100 ~/ all).clamp(0, 100) : null,
        );
      }),
    );
    return ValueListenableBuilder(
      valueListenable: ref.watch(downloadViewsProvider),
      child: child,
      builder: (_, views, child) => Column(
        children: [
          Expanded(child: child!),
          if (count > 0 && views == 0) _Bar(count, percent),
        ],
      ),
    );
  }
}

class _Bar extends ConsumerWidget {
  const _Bar(this.count, this.percent);

  final int count;
  final int? percent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return Material(
      key: const ValueKey('dl-bar'),
      color: t.colors.surface3,
      shape: Border(top: BorderSide(color: t.colors.borderStrong)),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AcSpace.s4,
          vertical: AcSpace.s2,
        ),
        child: Row(
          children: [
            Icon(Icons.download_outlined, size: 16, color: t.colors.info),
            const SizedBox(width: AcSpace.s3),
            Flexible(
              child: Text(
                percent == null
                    ? l.dlBarActive(count)
                    : l.dlBarActivePct(count, percent!),
                style: t.text.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              key: const ValueKey('dl-bar-show'),
              onPressed: () {
                // The bar is outside of the pages: a dialog needs one.
                final page = ref
                    .read(appRouterProvider)
                    .routerDelegate
                    .navigatorKey
                    .currentContext;
                if (page != null) showDownloads(page);
              },
              child: Text(l.dlBarShow),
            ),
          ],
        ),
      ),
    );
  }
}
