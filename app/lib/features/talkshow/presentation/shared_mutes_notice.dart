// Above the editor of a project made from a live: words muted in the other
// project of that live that are still heard here (F-063 12).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../application/shared_mutes.dart';

Future<void> applySharedMutes(
  BuildContext context,
  WidgetRef ref,
  String projectId,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final l = AppLocalizations.of(context);
  final n = await takeSharedMutes(ref, projectId);
  if (n == 0) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(l.badApplied('$n')), persist: false));
}

class SharedMutesNotice extends ConsumerWidget {
  const SharedMutesNotice({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(
      missingMutesProvider(projectId).select((x) => x.length),
    );
    if (n == 0 || ref.watch(hiddenSharedProvider).contains(projectId)) {
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return Container(
      key: const ValueKey('shared-mutes'),
      color: t.colors.info.withValues(alpha: 0.14),
      padding: const EdgeInsets.symmetric(horizontal: AcSpace.s4),
      child: Row(
        children: [
          Icon(Icons.volume_off_outlined, size: 16, color: t.colors.info),
          const SizedBox(width: AcSpace.s3),
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AcSpace.s3,
              children: [
                Text(l.tsSharedMutes(n), style: t.text.bodyS),
                TextButton(
                  key: const ValueKey('shared-mutes-take'),
                  onPressed: () => applySharedMutes(context, ref, projectId),
                  child: Text(l.tsSharedTake),
                ),
                TextButton(
                  key: const ValueKey('shared-mutes-later'),
                  onPressed: () =>
                      ref.read(hiddenSharedProvider.notifier).hide(projectId),
                  child: Text(l.tsSharedLater),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
