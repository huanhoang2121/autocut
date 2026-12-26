// Words and small pieces shared by the talkshow screens: states, flags,
// reasons, error texts.

import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/engine/engine_api.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/presentation/engine_error_text.dart';
import '../domain/review.dart';
import '../domain/session.dart';
import '../domain/times.dart';

String statusText(AppLocalizations l, SessionStatus s) => switch (s) {
  SessionStatus.waiting => l.tsStWaiting,
  SessionStatus.queued => l.tsStQueued,
  SessionStatus.analyzing => l.tsStAnalyzing,
  SessionStatus.interrupted => l.tsStInterrupted,
  SessionStatus.ready => l.tsStReady,
  SessionStatus.created => l.tsStCreated,
  SessionStatus.noQuestions => l.tsStNoQuestions,
  SessionStatus.noSpeech => l.tsStNoSpeech,
  SessionStatus.failed => l.tsStFailed,
};

(IconData, Color) statusSign(AcColors c, SessionStatus s) => switch (s) {
  SessionStatus.waiting => (Icons.radio_button_unchecked, c.text3),
  SessionStatus.queued => (Icons.hourglass_empty, c.text2),
  SessionStatus.analyzing => (Icons.autorenew, c.info),
  SessionStatus.interrupted => (Icons.pause_circle_outline, c.warning),
  SessionStatus.ready => (Icons.play_circle_outline, c.accent),
  SessionStatus.created => (Icons.check_circle_outline, c.success),
  SessionStatus.noQuestions ||
  SessionStatus.noSpeech => (Icons.help_outline, c.warning),
  SessionStatus.failed => (Icons.error_outline, c.danger),
};

/// Why an analysis failed; [code] is what the session keeps.
String failureText(AppLocalizations l, String code) =>
    switch (code.split(':').first.trim()) {
      'media_not_found' || 'MEDIA_OFFLINE' => l.tsErrMissing,
      'disk_full' || 'DISK_FULL' => l.tsErrDisk,
      'model_missing' || 'MODEL_MISSING' => l.tsErrModel,
      'no_audio' => l.tsNoAudio,
      'not_implemented' => l.tsNeedUpdate,
      _ => l.tsErrOther(code),
    };

String talkshowError(AppLocalizations l, EngineException e) =>
    switch (e.message) {
      'no_video' => l.tsNoVideo,
      'no_audio' => l.tsNoAudio,
      'other_source' => l.tsOtherSource,
      'not_analyzed' => l.tsGone,
      'not_implemented' => l.tsNeedUpdate,
      _ when e.error == AcError.diskFull => l.tsErrDisk,
      _ when e.error == AcError.notFound => l.tsErrMissing,
      _
          when e.error == AcError.unsupportedFormat ||
              e.error == AcError.corruptFile =>
        l.tsUnreadable,
      _ => engineErrorText(l, e),
    };

String reasonText(AppLocalizations l, String? reason) => switch (reason) {
  'game' => l.tsWhyGame,
  'before_first' => l.tsWhyBefore,
  'after_end' => l.tsWhyAfter,
  'short_chat' => l.tsWhyShort,
  'recruiting' => l.tsWhyRecruit,
  'song_no_question' => l.tsWhySong,
  'no_question' => l.tsWhyNoQ,
  _ => l.tsWhyOther,
};

String cutText(AppLocalizations l, String? reason) => switch (reason) {
  'donate' => l.tsCutDonate,
  'side_question' => l.tsCutSide,
  'replay' => l.tsCutReplay,
  'song' => l.tsCutSong,
  _ => l.tsCutHand,
};

/// `warning` = somebody has to look, `info` = said by the rules, `quiet` =
/// good to know.
enum FlagTone { warning, info, quiet }

class ClipFlag {
  const ClipFlag(this.id, this.icon, this.text, this.tone);

  final String id;
  final IconData icon;
  final String text;
  final FlagTone tone;
}

List<ClipFlag> clipFlags(
  AppLocalizations l,
  ReviewClip c, {
  required int maxClipFl,
  int? limit,
}) => [
  if (c.stale) ClipFlag('stale', Icons.link_off, l.tsFlStale, FlagTone.warning),
  if (c.flags.contains(TalkshowFlags.overLong))
    ClipFlag(
      TalkshowFlags.overLong,
      Icons.timer_outlined,
      l.tsFlOver(lengthText(maxClipFl)),
      FlagTone.warning,
    ),
  if (c.flags.contains(TalkshowFlags.touchesNext))
    ClipFlag(
      TalkshowFlags.touchesNext,
      Icons.keyboard_tab,
      l.tsFlNext,
      FlagTone.warning,
    ),
  if (c.flags.contains(TalkshowFlags.estimatedEdge))
    ClipFlag(
      TalkshowFlags.estimatedEdge,
      Icons.hearing,
      l.tsFlEdge,
      FlagTone.warning,
    ),
  if (c.flags.contains(TalkshowFlags.titleLong))
    ClipFlag(
      TalkshowFlags.titleLong,
      Icons.short_text,
      l.tsFlTitle,
      FlagTone.warning,
    ),
  if (c.manual && c.noTitle)
    ClipFlag('no_title', Icons.title, l.tsFlNoTitle, FlagTone.warning),
  if (c.flags.contains(TalkshowFlags.unclear))
    ClipFlag(
      TalkshowFlags.unclear,
      Icons.question_mark,
      l.tsFlUnclear,
      FlagTone.info,
    ),
  if (c.flags.contains(TalkshowFlags.anti))
    ClipFlag(TalkshowFlags.anti, Icons.block, l.tsFlAnti, FlagTone.info),
  if (c.flags.contains(TalkshowFlags.oneLiner))
    ClipFlag(TalkshowFlags.oneLiner, Icons.block, l.tsFlOne, FlagTone.info),
  if (c.flags.contains(TalkshowFlags.phoneCall))
    ClipFlag(TalkshowFlags.phoneCall, Icons.block, l.tsFlPhone, FlagTone.info),
  if (c.notSelected == 'limit' && !c.selected && limit != null)
    ClipFlag(
      'limit',
      Icons.format_list_numbered,
      l.tsFlLimit(limit),
      FlagTone.info,
    ),
  if (c.flags.contains(TalkshowFlags.song))
    ClipFlag(
      TalkshowFlags.song,
      Icons.music_note_outlined,
      l.tsFlSong,
      FlagTone.quiet,
    ),
  if (c.cuts.isNotEmpty)
    ClipFlag(
      'cuts',
      Icons.content_cut,
      l.tsFlCuts(c.cuts.length),
      FlagTone.quiet,
    ),
  if (c.manual)
    ClipFlag('manual', Icons.edit_outlined, l.tsFlManual, FlagTone.quiet)
  else if (c.contentEdited)
    ClipFlag('edited', Icons.edit_outlined, l.tsFlEdited, FlagTone.quiet),
];

/// Outline, sign and words: the meaning never rests on colour alone.
class FlagChip extends StatelessWidget {
  const FlagChip(this.flag, {super.key});

  final ClipFlag flag;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final color = switch (flag.tone) {
      FlagTone.warning => t.colors.warning,
      FlagTone.info => t.colors.info,
      FlagTone.quiet => t.colors.text3,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AcSpace.s2),
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(AcRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(flag.icon, size: 11, color: color),
          const SizedBox(width: AcSpace.s1),
          Flexible(
            child: Text(
              flag.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.text.caption.copyWith(
                color: flag.tone == FlagTone.quiet ? t.colors.text2 : color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `44 px` bar on top of the talkshow screens.
class TalkshowBar extends StatelessWidget {
  const TalkshowBar({
    super.key,
    required this.leading,
    this.actions = const [],
  });

  final List<Widget> leading;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Container(
      height: AcLayout.titleBar,
      padding: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
      decoration: BoxDecoration(
        color: t.colors.surface1,
        border: Border(bottom: BorderSide(color: t.colors.border)),
      ),
      child: Row(
        children: [
          Expanded(child: Row(children: leading)),
          for (final a in actions) ...[const SizedBox(width: AcSpace.s2), a],
        ],
      ),
    );
  }
}
