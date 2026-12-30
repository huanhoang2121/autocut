// Font of a text layer: app fonts first, then those of this machine.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/text/vn_fold.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/font_library.dart';
import '../../editor/presentation/text/font_text.dart';

/// Pops the JSON of the font.
class ThumbFontDialog extends ConsumerStatefulWidget {
  const ThumbFontDialog({super.key, required this.current});

  final FontRef current;

  @override
  ConsumerState<ThumbFontDialog> createState() => _ThumbFontDialogState();
}

class _ThumbFontDialogState extends ConsumerState<ThumbFontDialog> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final app = ref.watch(bundledFontsProvider).value ?? const [];
    final machine = ref.watch(systemFontsProvider);
    final q = foldVietnamese(_query.trim());
    final list = [
      for (final f in [...app, ...?machine.value])
        if (q.isEmpty || foldVietnamese(f.family).contains(q)) f,
    ];
    return AlertDialog(
      title: Text(l.thFont),
      content: SizedBox(
        width: 380,
        height: 460,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: InputDecoration(
                hintText: l.thFontSearch,
                prefixIcon: const Icon(Icons.search, size: 18),
                isDense: true,
              ),
              onChanged: (s) => setState(() => _query = s),
            ),
            if (machine.isLoading) const LinearProgressIndicator(),
            const SizedBox(height: AcSpace.s2),
            Expanded(
              child: ListView.builder(
                itemCount: list.length,
                itemExtent: 40,
                itemBuilder: (context, i) {
                  final f = list[i];
                  final w = f.nearestWeight(widget.current.weight);
                  return InkWell(
                    key: ValueKey('thumb-font-${f.source.name}-${f.family}'),
                    onTap: () => Navigator.pop(context, f.refFor(w).toJson()),
                    child: Row(
                      children: [
                        Expanded(
                          child: FontText(
                            f.family,
                            info: f,
                            weight: w,
                            style: t.text.body.copyWith(
                              fontSize: 17,
                              color: f.matches(widget.current)
                                  ? t.colors.accent
                                  : t.colors.text1,
                            ),
                          ),
                        ),
                        if (!f.supportsVietnamese) AcChip(l.fontNoVietnamese),
                        const SizedBox(width: AcSpace.s2),
                        Text(
                          f.source == FontSource.system
                              ? l.fontSourceSystem
                              : l.fontSourceApp,
                          style: t.text.caption.copyWith(color: t.colors.text3),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
      ],
    );
  }
}
