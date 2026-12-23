// Fonts of the project that are not on this machine (F-015 2a): notice shown
// once per project open and the list behind "Xem".

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/design_system/widgets.dart';
import '../../../../core/engine/engine_api.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../application/editor_controller.dart';

class MissingFontsNotice extends ConsumerWidget {
  const MissingFontsNotice({
    super.key,
    required this.projectId,
    required this.state,
  });

  final String projectId;
  final EditorState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final missing = state.missingFonts;
    if (missing.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final ctrl = ref.read(editorControllerProvider(projectId).notifier);
    final names = {for (final m in missing) m.font.family};
    final layers = {for (final m in missing) ...m.clipIds};
    return AcPanel(
      key: const ValueKey('missing-fonts-notice'),
      color: t.colors.surface3,
      border: const AcBorderSides(bottom: true),
      padding: const EdgeInsets.symmetric(horizontal: AcSpace.s4),
      child: Row(
        children: [
          Text('⇄', style: t.text.body.copyWith(color: t.colors.warning)),
          const SizedBox(width: AcSpace.s3),
          Expanded(
            child: Text(
              l.missingFontsNotice(
                names.length,
                names.take(3).join(', ') + (names.length > 3 ? '…' : ''),
                layers.length,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: t.text.bodyS,
            ),
          ),
          TextButton(
            key: const ValueKey('missing-fonts-view'),
            onPressed: () => _show(context, ctrl, missing),
            child: Text(l.missingFontsView),
          ),
          AcIconButton(
            key: const ValueKey('missing-fonts-close'),
            icon: Icons.close,
            tooltip: l.closeLabel,
            onPressed: ctrl.dismissMissingFonts,
          ),
        ],
      ),
    );
  }

  Future<void> _show(
    BuildContext context,
    EditorController ctrl,
    List<MissingFont> missing,
  ) => showDialog<void>(
    context: context,
    builder: (context) {
      final l = AppLocalizations.of(context);
      final t = context.ac;
      return AlertDialog(
        title: Text(l.missingFontsTitle),
        content: SizedBox(
          width: 420,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final m in missing)
                ListTile(
                  title: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: m.font.family,
                          style: TextStyle(
                            color: t.colors.text3,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                        TextSpan(text: '  → ${m.fallback.family}'),
                      ],
                    ),
                  ),
                  subtitle: Text(l.missingFontsLayers(m.clipIds.length)),
                  // Shows the first layer that uses the font.
                  onTap: () {
                    Navigator.pop(context);
                    ctrl.revealClips(m.clipIds);
                  },
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.closeLabel),
          ),
        ],
      );
    },
  );
}
