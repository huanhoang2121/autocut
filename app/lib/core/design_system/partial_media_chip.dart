import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import 'ac_theme.dart';
import 'tokens.dart';

/// Mark of media that are only partly on this machine (F-073 7b).
const partialGlyph = '◐';

/// "◐ Media một phần" (`PartialMediaChip`): only a frame and text, so it is
/// not taken for a button that does something.
class PartialMediaChip extends StatelessWidget {
  const PartialMediaChip({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return Tooltip(
      message: l.partialMediaTip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AcRadius.sm),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AcSpace.s2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AcRadius.sm),
            border: Border.all(color: t.colors.warning),
          ),
          child: Text(
            '$partialGlyph ${l.partialMedia}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.text.caption.copyWith(
              color: t.colors.warning,
              height: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}
