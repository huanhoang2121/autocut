// Small shared pieces of the child-clip UI (F-074): status, code, flags.

import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/engine/engine_api.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../domain/subclip.dart';
import '../../domain/timeline_geometry.dart';

String subclipStatusText(AppLocalizations l, SubclipStatus s) => switch (s) {
  SubclipStatus.never => l.statusNever,
  SubclipStatus.exported => l.statusExported,
  SubclipStatus.modified => l.statusModified,
  SubclipStatus.failed => l.statusFailed,
};

String subclipFlagText(AppLocalizations l, SubclipFlag f) => switch (f) {
  SubclipFlag.noTitle => l.flagNoTitle,
  SubclipFlag.longTitle => l.titleTooLong,
  SubclipFlag.fontReplaced => l.flagFontReplaced,
  SubclipFlag.tooShort => l.flagTooShort,
};

/// `01:52–02:58`.
String rangeText(int startFl, int endFl, FrameRate fps) {
  String at(int fl) =>
      formatTimecode(Flicks.toSeconds(fl), fps, withFrames: false);
  return '${at(startFl)}–${at(endFl)}';
}

String stampText(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.day)}/${two(t.month)} ${two(t.hour)}:${two(t.minute)}';
}

/// Word, sign and outline: the state never rests on colour alone.
class SubclipStatusTag extends StatelessWidget {
  const SubclipStatusTag(this.clip, {super.key});

  final Subclip clip;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    final (color, sign) = switch (clip.status) {
      SubclipStatus.never => (t.colors.text3, ''),
      SubclipStatus.exported => (t.colors.success, '✓ '),
      SubclipStatus.modified => (t.colors.warning, '↻ '),
      SubclipStatus.failed => (t.colors.danger, '! '),
    };
    return Tooltip(
      message: [
        ?clip.lastFile,
        if (clip.exportedAt != null) stampText(clip.exportedAt!),
      ].join(' · '),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AcSpace.s2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AcRadius.sm),
          border: Border.all(color: color.withValues(alpha: 0.6)),
        ),
        child: Text(
          '$sign${subclipStatusText(l, clip.status)}',
          overflow: TextOverflow.ellipsis,
          style: t.text.caption.copyWith(color: color),
        ),
      ),
    );
  }
}

/// `HL03`: solid when fixed, dashed underline while it may still change.
class SubclipCode extends StatelessWidget {
  const SubclipCode(this.clip, {super.key, this.color});

  final Subclip clip;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    return Tooltip(
      message: clip.codeLocked ? l.subclipLocked : l.subclipUnlocked,
      child: Text(
        clip.code,
        style: t.text.label.copyWith(
          color: color ?? t.colors.text1,
          fontWeight: clip.codeLocked ? FontWeight.w700 : FontWeight.w500,
          decoration: clip.codeLocked ? null : TextDecoration.underline,
          decorationStyle: TextDecorationStyle.dashed,
        ),
      ),
    );
  }
}

class SubclipFlags extends StatelessWidget {
  const SubclipFlags(this.flags, {super.key});

  final Set<SubclipFlag> flags;

  @override
  Widget build(BuildContext context) {
    if (flags.isEmpty) return const SizedBox.shrink();
    final t = context.ac;
    final l = AppLocalizations.of(context);
    return Text(
      [for (final f in flags) subclipFlagText(l, f)].join(' · '),
      style: t.text.caption.copyWith(color: t.colors.warning),
    );
  }
}
