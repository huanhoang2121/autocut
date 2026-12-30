// Small shared pieces of the child-clip UI (F-074): status, code, flags.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/engine/engine_api.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../domain/subclip.dart';
import '../../domain/timeline_geometry.dart';
import '../../domain/timeline_model.dart';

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

/// Title of a child clip, or "Phần 2".
String subclipName(AppLocalizations l, Subclip s) => s.titleText.isNotEmpty
    ? s.titleText
    : s.part
    ? l.partN('${s.number}')
    : '—';

/// Where [s] comes from in its source file; null when it is not one file.
(int, int)? sourceRange(TimelineModel timeline, Subclip s) {
  TimelineClip? first, last;
  for (final track in timeline.tracks) {
    if (track.kind != TrackKind.main) continue;
    for (final c in track.clips) {
      if (c.startFl >= s.endFl || c.endFl <= s.startFl) continue;
      first ??= c;
      last = c;
    }
  }
  if (first?.mediaId == null || first!.mediaId != last!.mediaId) return null;
  return (
    first.sourceAt(math.max(s.startFl, first.startFl)),
    last.sourceAt(math.min(s.endFl, last.endFl)),
  );
}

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
      message: clip.part
          ? l.partCodeHint
          : clip.codeLocked
          ? l.subclipLocked
          : l.subclipUnlocked,
      child: Text(
        clip.shownCode,
        style: t.text.label.copyWith(
          color: color ?? t.colors.text1,
          fontWeight: clip.codeLocked ? FontWeight.w700 : FontWeight.w500,
          decoration: clip.codeLocked || clip.part
              ? null
              : TextDecoration.underline,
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
