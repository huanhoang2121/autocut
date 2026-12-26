// Middle of the talkshow screen: settings of a live that was not analysed,
// the analysis while it runs, and what came of it (talkshow-auto.html A1,
// A2, C2, C3, C5).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/presentation/inspector/inspector_fields.dart'
    show formatDecimal;
import '../../export/presentation/export_fields.dart' show bytesText;
import '../../projects/application/projects_controller.dart';
import '../../projects/presentation/project_list.dart' show CreatorSelect;
import '../application/talkshow_controller.dart';
import '../application/talkshow_settings.dart';
import '../domain/live_date.dart';
import '../domain/session.dart';
import '../domain/times.dart';
import 'rules_dialog.dart';
import 'talkshow_screen.dart';
import 'talkshow_text.dart';

class LiveView extends ConsumerWidget {
  const LiveView({super.key, required this.session});

  final TalkshowSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (session.status) {
    SessionStatus.queued || SessionStatus.analyzing => _Running(session),
    SessionStatus.waiting ||
    SessionStatus.interrupted ||
    SessionStatus.failed => _Setup(session),
    _ => _Outcome(session),
  };
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child, this.action});

  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Container(
      margin: const EdgeInsets.only(bottom: AcSpace.s4),
      padding: const EdgeInsets.all(AcSpace.s5),
      decoration: BoxDecoration(
        color: t.colors.surface1,
        borderRadius: BorderRadius.circular(AcRadius.lg),
        border: Border.all(color: t.colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: t.text.titleS)),
              ?action,
            ],
          ),
          const SizedBox(height: AcSpace.s3),
          child,
        ],
      ),
    );
  }
}

String _sourceNote(TalkshowSession s) {
  final v = s.media.video;
  return [
    if (v != null) '${v['width']}×${v['height']}',
    hmsText(s.durationFl),
  ].join(' · ');
}

class _Setup extends ConsumerWidget {
  const _Setup(this.session);

  final TalkshowSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = session;
    final act = LiveActions(context, ref);
    final state = ref.watch(talkshowControllerProvider);
    final settings = ref.watch(talkshowSettingsProvider);
    final checks = ref.watch(preflightProvider(s.id)).value;
    final blocked = checks
        ?.where((c) => c.level == CheckLevel.block)
        .firstOrNull;
    final label = state.labelOf(s.id);
    final grey = t.text.bodyS.copyWith(color: t.colors.text2);
    final start = checks == null || blocked != null || s.tooLong
        ? null
        : () => ref.read(talkshowControllerProvider.notifier).start(s.id);

    return EnterToStart(
      onEnter: start,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (s.status == SessionStatus.interrupted) ...[
            AcNoteBox(l.tsInterruptedNote, color: t.colors.info),
            const SizedBox(height: AcSpace.s4),
          ],
          if (s.status == SessionStatus.failed) ...[
            AcNoteBox(
              l.tsFailed(failureText(l, s.error ?? '')),
              color: t.colors.danger,
              action: TextButton(
                key: const ValueKey('ts-relink'),
                onPressed: () => act.relink(s),
                child: Text(l.tsRelink),
              ),
            ),
            const SizedBox(height: AcSpace.s4),
          ],
          _Card(
            title: l.tsSource,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.fileName, style: t.text.label),
                Text(_sourceNote(s), style: grey),
                Tooltip(
                  message: s.locator,
                  child: Text(
                    s.locator,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.text.caption.copyWith(color: t.colors.text3),
                  ),
                ),
                const SizedBox(height: AcSpace.s5),
                _DateField(s, key: ValueKey('date-${s.id}')),
                const SizedBox(height: AcSpace.s2),
                Text(
                  l.tsNames('${label}Talkshow', '${s.date.code}_HL01'),
                  style: t.text.caption.copyWith(color: t.colors.text3),
                ),
                const SizedBox(height: AcSpace.s5),
                Row(
                  children: [
                    Text(l.creatorLabel, style: grey),
                    const SizedBox(width: AcSpace.s3),
                    CreatorSelect(
                      value: s.creatorId,
                      onChanged: (v) => ref
                          .read(talkshowControllerProvider.notifier)
                          .setCreator(s.id, v),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _Card(
            title: l.tsFrame,
            action: TextButton(
              key: const ValueKey('ts-rules'),
              onPressed: () => showTalkshowRules(context),
              child: Text(l.tsRules),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_frameText(context, l, settings), style: t.text.bodyS),
                const SizedBox(height: AcSpace.s2),
                Text(
                  settings.ruleChanges.isEmpty
                      ? l.tsRulesDefault
                      : l.tsRulesChanged,
                  style: t.text.caption.copyWith(color: t.colors.text3),
                ),
              ],
            ),
          ),
          _Card(
            title: l.tsPreflight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final c in checks ?? const <PreflightItem>[]) _Check(c, s),
                const SizedBox(height: AcSpace.s3),
                Text(
                  l.tsLocalNote,
                  style: t.text.caption.copyWith(color: t.colors.text3),
                ),
              ],
            ),
          ),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: AcSpace.s3,
            children: [
              // Analysed before: its proposals can be reviewed all the same.
              if (s.review != null)
                OutlinedButton(
                  onPressed: () => context.go(AppRoutes.talkshowReview(s.id)),
                  child: Text(l.tsReview),
                ),
              Tooltip(
                message: blocked == null ? '' : _checkText(context, blocked, s),
                child: FilledButton.icon(
                  key: const ValueKey('ts-start'),
                  onPressed: start,
                  icon: const Icon(Icons.play_arrow, size: 16),
                  label: Text(switch (s.status) {
                    SessionStatus.interrupted => l.tsResume,
                    SessionStatus.failed => l.tsRetry,
                    _ => l.tsStart,
                  }),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _frameText(
    BuildContext context,
    AppLocalizations l,
    TalkshowSettings settings,
  ) {
    final v = session.media.video;
    final size = '${v?['width']}×${v?['height']}';
    final crop = FrameCrop.ofProbe(session.media, settings.crop);
    if (crop == null) return l.tsFrameWhole(size);
    final x = (crop['x']! as num) * 100;
    return l.tsFrameCrop(
      size,
      formatDecimal(context, x.toDouble(), 2),
      formatDecimal(context, x + (crop['w']! as num) * 100, 2),
    );
  }
}

String _checkText(BuildContext context, PreflightItem c, TalkshowSession s) {
  final l = AppLocalizations.of(context);
  final ok = c.level != CheckLevel.block;
  return switch (c.kind) {
    CheckKind.engine => l.tsNeedUpdate,
    CheckKind.tooLong => l.tsTooLong(hmsText(s.durationFl)),
    CheckKind.model => ok ? l.tsModelOk : l.tsModelMissing,
    CheckKind.disk =>
      ok
          ? l.tsDiskOk(bytesText(context, c.bytes ?? 0))
          : l.tsDiskLow(
              bytesText(context, c.bytes ?? 0),
              bytesText(context, analysisBytes),
            ),
  };
}

class _Check extends StatelessWidget {
  const _Check(this.item, this.session);

  final PreflightItem item;
  final TalkshowSession session;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final ok = item.level != CheckLevel.block;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AcSpace.s1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            ok ? Icons.check : Icons.block,
            size: 16,
            color: ok ? t.colors.success : t.colors.danger,
          ),
          const SizedBox(width: AcSpace.s3),
          Expanded(
            child: Text(
              _checkText(context, item, session),
              style: t.text.bodyS,
            ),
          ),
        ],
      ),
    );
  }
}

class _DateField extends ConsumerStatefulWidget {
  const _DateField(this.session, {super.key});

  final TalkshowSession session;

  @override
  ConsumerState<_DateField> createState() => _DateFieldState();
}

class _DateFieldState extends ConsumerState<_DateField> {
  late final _text = TextEditingController(text: widget.session.date.typed);
  bool _bad = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _changed(String v) {
    final now = widget.session.date;
    final d = LiveDate.parseTyped(v, time: now.time);
    setState(() => _bad = d == null);
    if (d != null && !d.sameDay(now)) {
      ref
          .read(talkshowControllerProvider.notifier)
          .setDate(widget.session.id, d);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: AcSpace.s2),
          child: Text(
            l.tsLiveDate,
            style: t.text.bodyS.copyWith(color: t.colors.text2),
          ),
        ),
        const SizedBox(width: AcSpace.s3),
        SizedBox(
          width: 130,
          child: TextField(
            key: const ValueKey('ts-date'),
            controller: _text,
            style: t.text.monoS,
            onChanged: _changed,
          ),
        ),
        const SizedBox(width: AcSpace.s3),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: AcSpace.s2),
            child: Text(
              _bad
                  ? l.tsDateBad
                  : switch (widget.session.date.source) {
                      LiveDateSource.name => l.tsDateFromName,
                      LiveDateSource.file => l.tsDateFromFile,
                      LiveDateSource.user => l.tsDateTyped,
                    },
              style: t.text.caption.copyWith(
                color: _bad ? t.colors.danger : t.colors.text3,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Running extends ConsumerWidget {
  const _Running(this.session);

  final TalkshowSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final state = ref.watch(talkshowControllerProvider);
    final act = LiveActions(context, ref);
    final name = state.labelOf(session.id);
    final run = state.run?.id == session.id ? state.run : null;
    final place = state.queue.indexOf(session.id);
    const stages = ['transcribing', 'measuring', 'saving'];
    final at = stages.indexOf(run?.stage ?? '');
    final eta = run?.eta;

    Widget step(String text, int i) {
      final done = at > i;
      final now = at == i;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AcSpace.s1),
        child: Row(
          children: [
            Icon(
              done
                  ? Icons.check
                  : now
                  ? Icons.autorenew
                  : Icons.radio_button_unchecked,
              size: 16,
              color: done
                  ? t.colors.success
                  : now
                  ? t.colors.info
                  : t.colors.text3,
            ),
            const SizedBox(width: AcSpace.s3),
            Expanded(
              child: Text(
                text,
                style: t.text.bodyS.copyWith(
                  color: done || now ? t.colors.text1 : t.colors.text3,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return _Card(
      title: run == null ? l.tsQueuedTitle(name) : l.tsAnalyzingTitle(name),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${session.fileName} · ${_sourceNote(session)}',
            style: t.text.bodyS.copyWith(color: t.colors.text2),
          ),
          const SizedBox(height: AcSpace.s5),
          if (run == null)
            Text(
              // First in line and nothing of ours before it: something else
              // of the app is listening.
              place == 0 && state.run == null
                  ? l.tsBusyNote
                  : l.tsQueuedNote(place + (state.run == null ? 0 : 1)),
              key: const ValueKey('ts-queued'),
              style: t.text.bodyS,
            )
          else ...[
            LinearProgressIndicator(value: run.progress),
            const SizedBox(height: AcSpace.s2),
            Row(
              children: [
                Text('${run.percent}%', style: t.text.monoS),
                const SizedBox(width: AcSpace.s4),
                if (run.cancelling)
                  Text(l.tsCancelling, style: t.text.bodyS)
                else if (eta != null)
                  Text(
                    eta.inSeconds < 60
                        ? l.tsEtaSoon
                        : l.tsEtaMin((eta.inSeconds / 60).ceil()),
                    style: t.text.bodyS,
                  ),
              ],
            ),
            const SizedBox(height: AcSpace.s4),
            step(l.tsStepSpeech, 0),
            step(l.tsStepMeasure, 1),
            step(l.tsStepSave, 2),
            step(l.tsStepFind, 3),
          ],
          const SizedBox(height: AcSpace.s5),
          Text(
            l.tsCancelNote,
            style: t.text.caption.copyWith(color: t.colors.text3),
          ),
          const SizedBox(height: AcSpace.s3),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: AcSpace.s3,
            runSpacing: AcSpace.s3,
            children: [
              OutlinedButton(
                key: const ValueKey('ts-cancel'),
                onPressed: run?.cancelling ?? false
                    ? null
                    : () => act.cancel(session),
                child: Text(l.tsCancel),
              ),
              FilledButton(
                key: const ValueKey('ts-background'),
                onPressed: () => context.go(AppRoutes.home),
                child: Text(l.tsBackground),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Outcome extends ConsumerStatefulWidget {
  const _Outcome(this.session);

  final TalkshowSession session;

  @override
  ConsumerState<_Outcome> createState() => _OutcomeState();
}

class _OutcomeState extends ConsumerState<_Outcome> {
  bool _busy = false;

  TalkshowSession get _s => widget.session;

  @override
  void initState() {
    super.initState();
    _seen();
  }

  @override
  void didUpdateWidget(_Outcome old) {
    super.didUpdateWidget(old);
    _seen();
  }

  /// It is on screen: the status bar need not tell it again.
  void _seen() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) {
      ref.read(talkshowControllerProvider.notifier).newsSeen(_s.id);
    }
  });

  Future<void> _whole() async {
    setState(() => _busy = true);
    final r = await ref
        .read(talkshowControllerProvider.notifier)
        .makeProjects(_s.id, source: true);
    if (!mounted) return;
    setState(() => _busy = false);
    final l = AppLocalizations.of(context);
    if (r.error case final e?) {
      LiveActions(context, ref).say(l.tsCreateError(talkshowError(l, e)));
    } else if (r.source case final p?) {
      context.go(AppRoutes.editor(p.folder));
    }
  }

  void _open(MadeProject p) {
    final known = ref.read(projectsControllerProvider).value;
    if (known != null && !known.any((x) => x.folder == p.folder)) {
      LiveActions(context, ref).say(AppLocalizations.of(context).tsProjectGone);
      return;
    }
    context.go(AppRoutes.editor(p.folder));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    // Loaded for [_open].
    ref.watch(projectsControllerProvider);
    final name = ref.watch(talkshowControllerProvider).labelOf(_s.id);
    final review = _s.review;
    final none =
        _s.status == SessionStatus.noQuestions ||
        _s.status == SessionStatus.noSpeech;
    final proposals =
        (review?.count(ProposalList.main) ?? 0) +
        (review?.count(ProposalList.short) ?? 0);
    final made = [?_s.highlight, ?_s.long, ?_s.source];
    void review_() => context.go(AppRoutes.talkshowReview(_s.id));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Card(
          title: switch (_s.status) {
            SessionStatus.noSpeech => l.tsNoSpeechTitle(name),
            SessionStatus.noQuestions => l.tsNoQTitle(name),
            _ => l.tsReadyTitle(name),
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${_s.fileName} · ${_sourceNote(_s)}',
                style: t.text.bodyS.copyWith(color: t.colors.text2),
              ),
              const SizedBox(height: AcSpace.s3),
              Text(switch (_s.status) {
                SessionStatus.noSpeech => l.tsNoSpeechBody,
                SessionStatus.noQuestions => l.tsNoQBody,
                _ => l.tsReadyNote(
                  proposals,
                  review?.unseenFlagged.length ?? 0,
                ),
              }, style: t.text.bodyS),
              if (made.isNotEmpty) ...[
                const SizedBox(height: AcSpace.s3),
                Text(
                  l.tsMadeNames(made.map((p) => p.name).join(', ')),
                  style: t.text.bodyS,
                ),
              ],
              const SizedBox(height: AcSpace.s5),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: AcSpace.s3,
                runSpacing: AcSpace.s3,
                children: [
                  if (none) ...[
                    if ((review?.count(ProposalList.dropped) ?? 0) > 0)
                      OutlinedButton(
                        key: const ValueKey('ts-see-dropped'),
                        onPressed: review_,
                        child: Text(
                          l.tsSeeDropped(review!.count(ProposalList.dropped)),
                        ),
                      )
                    else if (review != null &&
                        _s.status == SessionStatus.noQuestions)
                      OutlinedButton(
                        key: const ValueKey('ts-manual'),
                        onPressed: review_,
                        child: Text(l.tsManualClip),
                      ),
                    if (_s.source == null)
                      FilledButton(
                        key: const ValueKey('ts-whole'),
                        onPressed: _busy ? null : _whole,
                        child: Text(_busy ? l.tsCreating : l.tsWholeProject),
                      ),
                  ],
                  if (_s.source case final p?)
                    OutlinedButton(
                      onPressed: () => _open(p),
                      child: Text(l.tsOpenSource),
                    ),
                  if (_s.long case final p?)
                    OutlinedButton(
                      key: const ValueKey('ts-open-long'),
                      onPressed: () => _open(p),
                      child: Text(l.tsOpenLong),
                    ),
                  if (_s.highlight case final p?)
                    OutlinedButton(
                      key: const ValueKey('ts-open-highlight'),
                      onPressed: () => _open(p),
                      child: Text(l.tsOpenHighlight),
                    ),
                  if (!none)
                    FilledButton(
                      key: const ValueKey('ts-review'),
                      onPressed: review_,
                      child: Text(l.tsReview),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
