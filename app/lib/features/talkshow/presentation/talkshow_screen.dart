// "Tự dựng talkshow": the lives, and what can be done with the open one
// (talkshow-auto.html A1, A2, C1–C5; flows/F-063).

import 'dart:async';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/platform/media_picker.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../profanity/presentation/profanity_actions.dart' show confirmDialog;
import '../application/talkshow_controller.dart';
import '../application/talkshow_settings.dart';
import '../domain/session.dart';
import 'live_view.dart';
import 'talkshow_text.dart';

/// What the talkshow screens do with a live: messages and questions.
class LiveActions {
  LiveActions(this.context, this.ref);

  final BuildContext context;
  final WidgetRef ref;

  AppLocalizations get _l => AppLocalizations.of(context);
  TalkshowController get _c => ref.read(talkshowControllerProvider.notifier);

  void say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), persist: false));

  Future<List<String>> _pick() async {
    try {
      return await ref.read(mediaPickerProvider).pick(MediaSource.files);
    } on Exception {
      if (context.mounted) say(_l.pkgReadError);
      return const [];
    }
  }

  Future<void> pick() async {
    await add(await _pick());
  }

  /// False when none of [files] is a live now.
  Future<bool> add(List<String> files) async {
    if (files.isEmpty || !context.mounted) return false;
    say(_l.tsAdding);
    final r = await _c.addFiles(files);
    if (!context.mounted) return false;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (r.first case final id?) {
      ref.read(talkshowSelectedProvider.notifier).select(id);
    }
    if (r.failed.isNotEmpty) {
      say(
        [
          for (final (name, e) in r.failed)
            _l.tsAddFailed(name, talkshowError(_l, e)),
        ].join('\n'),
      );
    } else if (r.added.isEmpty && r.known.isNotEmpty) {
      say(_l.tsKnown);
    }
    return r.first != null;
  }

  Future<void> cancel(TalkshowSession s) async {
    if (s.status == SessionStatus.queued) return _c.cancel(s.id);
    final name = ref.read(talkshowControllerProvider).labelOf(s.id);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_l.tsCancelTitle(name)),
        content: SizedBox(width: 400, child: Text(_l.tsCancelBody)),
        actions: [
          TextButton(
            key: const ValueKey('ts-cancel-yes'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              _l.tsCancel,
              style: TextStyle(color: context.ac.colors.danger),
            ),
          ),
          // Enter must not cancel hours of work.
          FilledButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: Text(_l.tsKeepGoing),
          ),
        ],
      ),
    );
    if (yes ?? false) await _c.cancel(s.id);
  }

  Future<void> relink(TalkshowSession s) async {
    final files = await _pick();
    if (files.isEmpty) return;
    try {
      await _c.relink(s.id, files.first);
    } on EngineException catch (e) {
      if (context.mounted) say(talkshowError(_l, e));
    }
  }

  Future<void> delete(String id, {bool damaged = false}) async {
    final yes = await confirmDialog(
      context,
      _l.tsDeleteTitle(
        damaged ? id : ref.read(talkshowControllerProvider).labelOf(id),
      ),
      damaged ? _l.tsDamagedBody : _l.tsDeleteBody,
      damaged ? _l.tsDamagedDelete : _l.tsDelete,
    );
    if (!yes) return;
    try {
      await _c.delete(id);
    } on EngineException catch (e) {
      if (context.mounted) say(talkshowError(_l, e));
    }
  }
}

class TalkshowScreen extends ConsumerStatefulWidget {
  const TalkshowScreen({super.key});

  @override
  ConsumerState<TalkshowScreen> createState() => _TalkshowScreenState();
}

class _TalkshowScreenState extends ConsumerState<TalkshowScreen> {
  bool _over = false;
  late final ValueNotifier<int> _screens = ref.read(talkshowScreensProvider);

  @override
  void initState() {
    super.initState();
    // The bar below is built already in this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => _screens.value++);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _screens.value--);
    super.dispose();
  }

  LiveActions get _do => LiveActions(context, ref);

  bool get _onTop => ModalRoute.of(context)?.isCurrent ?? true;

  Widget _notice(String text) => Scaffold(
    backgroundColor: context.ac.colors.bg,
    body: SafeArea(
      child: Column(
        children: [
          TalkshowBar(leading: [const BackToProjects()]),
          Expanded(
            child: AcEmptyState(
              icon: Icons.view_sidebar_outlined,
              title: AppLocalizations.of(context).navTalkshowAuto,
              description: text,
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    if (!ref.watch(talkshowDesktopProvider)) return _notice(l.tsPhone);
    if (ref.watch(talkshowSupportProvider) == false) {
      return _notice(l.tsNeedUpdate);
    }
    final state = ref.watch(talkshowControllerProvider);
    final chosen = ref.watch(talkshowSelectedProvider);
    final id =
        state[chosen]?.id ??
        (state.damaged.contains(chosen) ? chosen : null) ??
        state.run?.id ??
        state.sessions.firstOrNull?.id ??
        state.damaged.firstOrNull;
    final waiting = state.sessions
        .where(
          (s) =>
              (s.status == SessionStatus.waiting ||
                  s.status == SessionStatus.interrupted) &&
              !s.tooLong,
        )
        .length;
    final session = state[id];
    final Widget main = id == null
        ? AcEmptyState(
            icon: Icons.view_sidebar_outlined,
            title: l.tsEmptyTitle,
            description: l.tsEmptyBody,
            action: FilledButton.icon(
              key: const ValueKey('ts-pick'),
              onPressed: _do.pick,
              icon: const Icon(Icons.folder_open, size: 16),
              label: Text(l.tsPickFiles),
            ),
          )
        : session == null
        ? _DamagedView(id)
        : LiveView(key: ValueKey('live-$id'), session: session);

    return Scaffold(
      backgroundColor: t.colors.bg,
      body: DropTarget(
        onDragEntered: (_) => setState(() => _over = _onTop),
        onDragExited: (_) => setState(() => _over = false),
        onDragDone: (d) {
          setState(() => _over = false);
          if (_onTop) unawaited(_do.add([for (final f in d.files) f.path]));
        },
        child: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Column(
                children: [
                  TalkshowBar(
                    leading: [
                      const BackToProjects(),
                      Flexible(
                        child: Text(
                          session == null
                              ? l.navTalkshowAuto
                              : '${l.navTalkshowAuto} › '
                                    '${state.labelOf(session.id)}',
                          style: t.text.titleS,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    actions: [
                      if (waiting > 1)
                        OutlinedButton(
                          key: const ValueKey('ts-start-all'),
                          onPressed: ref
                              .read(talkshowControllerProvider.notifier)
                              .startAll,
                          child: Text(l.tsStartAll(waiting)),
                        ),
                    ],
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final center = SingleChildScrollView(
                          key: ValueKey('scroll-$id'),
                          padding: const EdgeInsets.all(AcSpace.s6),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 760),
                              child: main,
                            ),
                          ),
                        );
                        if (box.maxWidth < 1024) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (id != null) _LiveSelect(current: id),
                              Expanded(child: center),
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(width: 280, child: _LiveList(current: id)),
                            Expanded(child: center),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
              if (_over)
                IgnorePointer(
                  child: Container(
                    margin: const EdgeInsets.all(AcSpace.s5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t.colors.surface2.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(AcRadius.xl),
                      border: Border.all(color: t.colors.accent, width: 2),
                    ),
                    child: Text(l.tsDrop, style: t.text.titleM),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class BackToProjects extends StatelessWidget {
  const BackToProjects({super.key, this.toLives = false});

  final bool toLives;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    key: const ValueKey('ts-back'),
    onPressed: () => context.go(toLives ? AppRoutes.talkshow : AppRoutes.home),
    icon: const Icon(Icons.chevron_left, size: 16),
    label: Text(
      toLives
          ? AppLocalizations.of(context).tsSessions
          : AppLocalizations.of(context).backToProjects,
    ),
  );
}

/// Second line of a live in the list.
String _noteOf(AppLocalizations l, TalkshowState state, TalkshowSession s) {
  if (s.tooLong) return l.tsStTooLong;
  if (state.run?.id == s.id) {
    return '${l.tsStAnalyzing} · ${state.run!.percent}%';
  }
  final r = s.review;
  return switch (s.status) {
    SessionStatus.ready when r != null => l.tsReadyNote(
      r.clips.where((c) => c.list != ProposalList.dropped).length,
      r.unseenFlagged.length,
    ),
    _ => statusText(l, s.status),
  };
}

class _LiveList extends ConsumerWidget {
  const _LiveList({required this.current});

  final String? current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final state = ref.watch(talkshowControllerProvider);
    final act = LiveActions(context, ref);
    return AcPanel(
      border: const AcBorderSides(right: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AcSpace.s4,
              AcSpace.s3,
              AcSpace.s3,
              AcSpace.s2,
            ),
            child: Row(
              children: [
                Expanded(child: Text(l.tsSessions, style: t.text.titleS)),
                TextButton.icon(
                  key: const ValueKey('ts-new'),
                  onPressed: act.pick,
                  icon: const Icon(Icons.add, size: 16),
                  label: Text(l.tsNew),
                ),
              ],
            ),
          ),
          Expanded(
            child: Material(
              type: MaterialType.transparency,
              child: ListView(
                children: [
                  for (final s in state.sessions)
                    _LiveTile(
                      session: s,
                      state: state,
                      selected: s.id == current,
                    ),
                  for (final d in state.damaged)
                    ListTile(
                      key: ValueKey('ts-damaged-$d'),
                      dense: true,
                      selected: d == current,
                      leading: Icon(
                        Icons.broken_image_outlined,
                        size: 16,
                        color: t.colors.danger,
                      ),
                      title: Text(l.tsStDamaged, style: t.text.label),
                      onTap: () =>
                          ref.read(talkshowSelectedProvider.notifier).select(d),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AcSpace.s4),
            child: Text(
              l.tsDropNote,
              style: t.text.caption.copyWith(color: t.colors.text3),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveTile extends ConsumerWidget {
  const _LiveTile({
    required this.session,
    required this.state,
    required this.selected,
  });

  final TalkshowSession session;
  final TalkshowState state;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = session;
    final (icon, color) = s.tooLong
        ? (Icons.block, t.colors.danger)
        : statusSign(t.colors, s.status);
    final act = LiveActions(context, ref);
    final place = state.queue.indexOf(s.id);
    return ListTile(
      key: ValueKey('ts-live-${s.id}'),
      dense: true,
      selected: selected,
      selectedTileColor: t.colors.accentSoft,
      leading: Icon(icon, size: 16, color: color),
      title: Text(state.labelOf(s.id), style: t.text.label),
      subtitle: Text(
        '${_noteOf(l, state, s)}\n${s.fileName}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: t.text.caption.copyWith(color: t.colors.text3),
      ),
      trailing: PopupMenuButton<void>(
        key: ValueKey('ts-menu-${s.id}'),
        icon: Icon(Icons.more_vert, size: 16, color: t.colors.text3),
        itemBuilder: (_) => [
          if (place > 0)
            PopupMenuItem(
              onTap: () =>
                  ref.read(talkshowControllerProvider.notifier).runNext(s.id),
              child: Text(l.tsRunNext),
            ),
          PopupMenuItem(
            enabled: !s.status.running,
            onTap: () => act.relink(s),
            child: Text(l.tsRelink),
          ),
          PopupMenuItem(onTap: () => act.delete(s.id), child: Text(l.tsDelete)),
        ],
      ),
      onTap: () => ref.read(talkshowSelectedProvider.notifier).select(s.id),
    );
  }
}

/// The list as a box on top, for narrow windows (flow §7).
class _LiveSelect extends ConsumerWidget {
  const _LiveSelect({required this.current});

  final String current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final state = ref.watch(talkshowControllerProvider);
    final act = LiveActions(context, ref);
    final s = state[current];
    return AcPanel(
      border: const AcBorderSides(bottom: true),
      padding: const EdgeInsets.all(AcSpace.s3),
      child: Row(
        children: [
          Expanded(
            child: DropdownButton<String>(
              key: const ValueKey('ts-select'),
              isExpanded: true,
              value: current,
              underline: const SizedBox.shrink(),
              items: [
                for (final x in state.sessions)
                  DropdownMenuItem(
                    value: x.id,
                    child: Text(
                      '${state.labelOf(x.id)} · ${_noteOf(l, state, x)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                for (final d in state.damaged)
                  DropdownMenuItem(value: d, child: Text(l.tsStDamaged)),
              ],
              onChanged: (v) =>
                  ref.read(talkshowSelectedProvider.notifier).select(v),
            ),
          ),
          AcIconButton(
            key: const ValueKey('ts-new'),
            icon: Icons.add,
            tooltip: l.tsNew,
            onPressed: act.pick,
          ),
          if (s != null)
            AcIconButton(
              icon: Icons.delete_outline,
              tooltip: l.tsDelete,
              onPressed: () => act.delete(s.id),
            ),
        ],
      ),
    );
  }
}

class _DamagedView extends ConsumerWidget {
  const _DamagedView(this.id);

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return AcEmptyState(
      icon: Icons.broken_image_outlined,
      title: l.tsStDamaged,
      description: l.tsDamagedBody,
      action: OutlinedButton(
        key: const ValueKey('ts-damaged-delete'),
        onPressed: () => LiveActions(context, ref).delete(id, damaged: true),
        child: Text(l.tsDamagedDelete),
      ),
    );
  }
}

/// Enter starts what the main button does.
class EnterToStart extends StatelessWidget {
  const EnterToStart({super.key, required this.onEnter, required this.child});

  final VoidCallback? onEnter;
  final Widget child;

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {const SingleActivator(LogicalKeyboardKey.enter): ?onEnter},
    child: Focus(autofocus: true, child: child),
  );
}
