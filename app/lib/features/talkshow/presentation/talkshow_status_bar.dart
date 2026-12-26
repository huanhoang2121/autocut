// The analysis that goes on in the background, below every other screen, then
// how it ended (talkshow-auto.html A2, C12).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../application/talkshow_controller.dart';
import '../application/talkshow_settings.dart';
import '../domain/session.dart';
import '../../../core/engine/engine_api.dart';

class TalkshowBarArea extends ConsumerWidget {
  const TalkshowBarArea({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(talkshowDesktopProvider)) return child;
    final state = ref.watch(talkshowControllerProvider);
    final id = state.run?.id ?? state.news;
    final s = state[id];
    return ValueListenableBuilder(
      valueListenable: ref.watch(talkshowScreensProvider),
      child: child,
      builder: (_, open, child) => Column(
        children: [
          Expanded(child: child!),
          if (s != null && open == 0) _Bar(s, state),
        ],
      ),
    );
  }
}

class _Bar extends ConsumerWidget {
  const _Bar(this.session, this.state);

  final TalkshowSession session;
  final TalkshowState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final name = state.labelOf(session.id);
    final running = state.run?.id == session.id;
    final n =
        session.review?.clips
            .where((c) => c.list != ProposalList.dropped)
            .length ??
        0;
    final (icon, color, text) = running
        ? (
            Icons.view_sidebar_outlined,
            t.colors.info,
            l.tsBarRunning(name, state.run!.percent),
          )
        : switch (session.status) {
            SessionStatus.failed => (
              Icons.error_outline,
              t.colors.danger,
              l.tsBarFailed(name),
            ),
            SessionStatus.noQuestions || SessionStatus.noSpeech => (
              Icons.help_outline,
              t.colors.warning,
              l.tsBarNone(name),
            ),
            _ => (Icons.check, t.colors.success, l.tsBarReady(name, n)),
          };
    return Material(
      key: const ValueKey('ts-bar'),
      color: t.colors.surface3,
      shape: Border(top: BorderSide(color: t.colors.borderStrong)),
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
              key: const ValueKey('ts-bar-open'),
              onPressed: () {
                ref.read(talkshowSelectedProvider.notifier).select(session.id);
                ref.read(talkshowControllerProvider.notifier).newsSeen();
                ref
                    .read(appRouterProvider)
                    .go(
                      session.status == SessionStatus.ready
                          ? AppRoutes.talkshowReview(session.id)
                          : AppRoutes.talkshow,
                    );
              },
              child: Text(l.tsOpen),
            ),
            if (!running)
              IconButton(
                key: const ValueKey('ts-bar-close'),
                iconSize: 16,
                onPressed: ref
                    .read(talkshowControllerProvider.notifier)
                    .newsSeen,
                icon: Icon(Icons.close, semanticLabel: l.closeLabel),
              ),
          ],
        ),
      ),
    );
  }
}
