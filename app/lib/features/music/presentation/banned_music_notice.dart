// "Dự án dùng nhạc đã bị khiếu nại" under the title bar (music.html DC7).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/inspector_ui.dart';
import '../application/banned_in_project.dart';
import 'music_log_dialogs.dart';
import 'music_panel.dart';

class BannedMusicNotice extends ConsumerWidget {
  const BannedMusicNotice({super.key, required this.projectId});

  final String projectId;

  void _replace(BuildContext context, WidgetRef ref, String clipId) {
    ref.read(editorControllerProvider(projectId).notifier).select({clipId});
    ref
        .read(inspectorUiProvider(projectId).notifier)
        .openMusic(replaceClipId: clipId);
    if (!AcWindowClass.of(MediaQuery.sizeOf(context).width).isDesktopLayout) {
      showMusicSheet(context, projectId);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uses = ref.watch(bannedInProjectProvider(projectId));
    if (uses.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return Container(
      key: const ValueKey('banned-notice'),
      color: t.colors.danger.withValues(alpha: 0.14),
      padding: const EdgeInsets.symmetric(horizontal: AcSpace.s4),
      child: Row(
        children: [
          Icon(Icons.block, size: 16, color: t.colors.danger),
          const SizedBox(width: AcSpace.s3),
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AcSpace.s3,
              children: [
                Text(
                  l.bannedInProject(bannedNames(uses)),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.text.bodyS,
                ),
                TextButton(
                  key: const ValueKey('banned-replace'),
                  onPressed: () => _replace(context, ref, uses.first.clip.id),
                  child: Text(l.bannedReplace),
                ),
                TextButton(
                  key: const ValueKey('banned-show'),
                  onPressed: () => openMusicLog(context, uses.first.record),
                  child: Text(l.mlogShowHistory),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
