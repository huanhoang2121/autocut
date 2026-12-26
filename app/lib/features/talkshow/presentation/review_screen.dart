// The review of one live (talkshow-auto.html A3): list, picture, detail and
// the timeline tiers, with the keys of flows/F-063 §6 and the layouts of §7.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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
import '../application/review_controller.dart';
import '../application/review_player.dart';
import '../application/talkshow_controller.dart';
import '../application/talkshow_settings.dart';
import '../domain/review.dart';
import '../domain/session.dart';
import '../domain/times.dart';
import 'review_detail.dart';
import 'review_dialogs.dart';
import 'review_list.dart';
import 'review_timeline.dart';
import 'talkshow_screen.dart';
import 'talkshow_text.dart';

/// Opens the screen only for a live that has something to review.
class ReviewScreen extends ConsumerWidget {
  const ReviewScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (loaded, ready) = ref.watch(
      talkshowControllerProvider.select(
        (s) => (
          s.loaded,
          s[id]?.review != null && !(s[id]?.status.running ?? true),
        ),
      ),
    );
    // Not there, being analysed, or a phone: the list says why.
    if (!ref.watch(talkshowDesktopProvider) ||
        ref.watch(talkshowSupportProvider) == false ||
        (loaded && !ready)) {
      return const TalkshowScreen();
    }
    if (!loaded) return const Scaffold(body: SizedBox.shrink());
    return _Review(id: id, key: ValueKey('review-$id'));
  }
}

class _Review extends ConsumerStatefulWidget {
  const _Review({super.key, required this.id});

  final String id;

  @override
  ConsumerState<_Review> createState() => _ReviewState();
}

class _ReviewState extends ConsumerState<_Review> {
  final _focus = FocusNode(debugLabel: 'talkshow-review');
  final _titleFocus = FocusNode(debugLabel: 'talkshow-title');
  late final ValueNotifier<int> _screens = ref.read(talkshowScreensProvider);
  late final ValueNotifier<EngineException?> _saveError = ref
      .read(talkshowControllerProvider.notifier)
      .saveError;

  /// Narrow windows: the detail in place of the list.
  bool _showDetail = false;
  bool _rerunning = false;

  String get id => widget.id;
  ReviewController get _c => ref.read(reviewControllerProvider(id).notifier);
  ReviewState get _s => ref.read(reviewControllerProvider(id));
  ReviewUiController get _ui => ref.read(reviewUiProvider(id).notifier);
  ReviewPlayer get _p => ref.read(reviewPlayerProvider(id).notifier);
  AppLocalizations get _l => AppLocalizations.of(context);

  static bool get _apple => defaultTargetPlatform == TargetPlatform.macOS;

  @override
  void initState() {
    super.initState();
    _saveError.addListener(_notSaved);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _screens.value++;
      if (!mounted) return;
      ref.read(talkshowSelectedProvider.notifier).select(id);
      ref.read(talkshowControllerProvider.notifier).newsSeen(id);
      final first = _s.currentId;
      if (first != null) _open(first);
      _show();
    });
  }

  @override
  void dispose() {
    _saveError.removeListener(_notSaved);
    WidgetsBinding.instance.addPostFrameCallback((_) => _screens.value--);
    _focus.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  void _notSaved() {
    if (_saveError.value != null && mounted) _say(_l.tsSaveError);
  }

  void _say(String text, {VoidCallback? undo}) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        persist: false,
        action: undo == null
            ? null
            : SnackBarAction(label: _l.undo, onPressed: undo),
      ),
    );

  // ------------------------------------------------------------- actions

  void _show([PlayerMode? mode]) {
    final c = _s.current;
    final wanted = mode ?? ref.read(reviewPlayerProvider(id)).mode;
    _p.show(c == null ? PlayerMode.source : wanted, c);
  }

  void _open(String? clip) {
    _p.pause();
    _c.open(clip);
    final c = _s.current;
    if (c != null) {
      if (ref.read(reviewUiProvider(id)).tab != c.list) _ui.setTab(c.list);
      _ui.fit(c);
    }
  }

  void _seek(int fl) {
    _p.pause();
    _c.setPlayhead(fl);
    _p.seek(_s.playheadFl);
    _ui.follow(_s.playheadFl);
  }

  List<ReviewClip> get _rows {
    final ui = ref.read(reviewUiProvider(id));
    return _s.review.clips.where(ui.shows).toList();
  }

  void _step(int by) {
    final rows = _rows;
    if (rows.isEmpty) return;
    final i = rows.indexWhere((c) => c.id == _s.currentId);
    if (i < 0) return _open((by > 0 ? rows.first : rows.last).id);
    final n = i + by;
    if (n >= 0 && n < rows.length) _open(rows[n].id);
  }

  void _manual() {
    final made = _c.addAtPlayhead();
    _added(made);
  }

  void _added(String made) {
    final c = _s.review[made]!;
    _ui
      ..setTab(ProposalList.main)
      ..setFilter(ReviewFilter.all)
      ..fit(c);
    _say(_l.tsManualAdded(lengthText(c.durationFl)), undo: _c.undo);
    unawaited(_c.autoTitle(made));
  }

  void _mark(ClipEdge edge) {
    final before = _s;
    final made = _c.mark(edge);
    if (made != null) return _added(made);
    if (before.current != null) return;
    final at = hmsText(_s.playheadFl);
    _say(edge == ClipEdge.start ? _l.tsMarkIn(at) : _l.tsMarkOut(at));
  }

  /// Del: a cut that is chosen goes away, any other choice becomes one.
  void _cut() {
    final c = _s.current;
    final range = ref.read(reviewUiProvider(id)).range;
    if (c == null || range == null) return;
    final same = c.cuts.where((x) => x.span == range).firstOrNull;
    final changed = _c.apply(
      (r) => r.setCuts(
        c.id,
        same != null
            ? c.cuts.where((x) => x != same)
            : [...c.cuts, TalkshowCut(range.startFl, range.endFl)],
      ),
    );
    _ui.setRange(null);
    if (!changed || same != null) return;
    final now = _s.current!;
    _say(
      _l.tsCutAdded(
        formatDecimal(
          context,
          Flicks.toSeconds(c.durationFl - now.durationFl),
          1,
        ),
        lengthText(now.durationFl),
      ),
      undo: _c.undo,
    );
  }

  Future<void> _hear(ClipEdge edge) async {
    final c = _s.current;
    if (c == null) return;
    _c.switchEdge(edge);
    try {
      await _p.hear(edge == ClipEdge.start ? c.startFl : c.endFl);
    } on EngineException catch (e) {
      if (mounted) _say(talkshowError(_l, e));
    }
  }

  Future<void> _autoTitle() async {
    final c = _s.current;
    if (c == null) return;
    final found = await _c.autoTitle(c.id);
    if (!found && mounted) _say(_l.tsTitleNone);
  }

  Future<void> _rerun() async {
    final keep = await askRerun(context, id);
    if (keep == null || !mounted) return;
    setState(() => _rerunning = true);
    try {
      await _c.rerun(keepEdits: keep);
      if (!mounted) return;
      _say(
        _l.tsRerunDone(
          _s.review.clips.where((c) => c.list != ProposalList.dropped).length,
        ),
        undo: _c.undo,
      );
    } on EngineException catch (e) {
      if (mounted) _say(talkshowError(_l, e));
    } finally {
      if (mounted) setState(() => _rerunning = false);
    }
  }

  void _again() {
    ref.read(talkshowControllerProvider.notifier).start(id);
    context.go(AppRoutes.talkshow);
  }

  Future<void> _create() async {
    _titleFocus.unfocus();
    _p.pause();
    final see = await showCreateProjects(context, id);
    if (!see || !mounted) return;
    final first = _s.review.unseenFlagged.firstOrNull;
    if (first == null) return;
    _ui.setFilter(ReviewFilter.flagged);
    _open(first.id);
  }

  // ---------------------------------------------------------------- keys

  bool get _typing =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<EditableText>() !=
      null;

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    final mod = _apple ? keys.isMetaPressed : keys.isControlPressed;
    final shift = keys.isShiftPressed, alt = keys.isAltPressed;
    final k = e.logicalKey;
    final first = e is KeyDownEvent;

    if (k == LogicalKeyboardKey.enter && mod) {
      if (first) unawaited(_create());
      return KeyEventResult.handled;
    }
    if (_typing) {
      if (k != LogicalKeyboardKey.escape) return KeyEventResult.ignored;
      _focus.requestFocus();
      return KeyEventResult.handled;
    }
    final VoidCallback? run;
    if (mod) {
      run = switch (k) {
        LogicalKeyboardKey.keyZ => shift ? _c.redo : _c.undo,
        LogicalKeyboardKey.keyY => _c.redo,
        LogicalKeyboardKey.keyH when shift => () => unawaited(_autoTitle()),
        _ => null,
      };
    } else if (alt) {
      final ms = shift ? 50 : 10;
      run = switch (k) {
        LogicalKeyboardKey.arrowLeft => () => _c.nudge(-ms),
        LogicalKeyboardKey.arrowRight => () => _c.nudge(ms),
        _ => null,
      };
    } else {
      final step = shift ? Flicks.perSecond : Flicks.perSecond ~/ 30;
      run = switch (k) {
        LogicalKeyboardKey.arrowUp => () => _step(-1),
        LogicalKeyboardKey.arrowDown => () => _step(1),
        LogicalKeyboardKey.arrowLeft => () => _seek(_s.playheadFl - step),
        LogicalKeyboardKey.arrowRight => () => _seek(_s.playheadFl + step),
        // The rest happens once per press.
        _ when !first => null,
        LogicalKeyboardKey.space => _p.toggle,
        LogicalKeyboardKey.keyX => () {
          final c = _s.current;
          if (c != null) _c.apply((r) => r.toggle(c.id));
        },
        LogicalKeyboardKey.keyI => () => _mark(ClipEdge.start),
        LogicalKeyboardKey.keyO => () => _mark(ClipEdge.end),
        LogicalKeyboardKey.keyE => _c.switchEdge,
        LogicalKeyboardKey.keyP => () => unawaited(_hear(_s.edge)),
        LogicalKeyboardKey.delete || LogicalKeyboardKey.backspace => _cut,
        LogicalKeyboardKey.f2 => _editTitle,
        LogicalKeyboardKey.escape => () {
          // Out of a choice, then out of the open proposal: I and O then make
          // a clip by hand.
          if (ref.read(reviewUiProvider(id)).range != null) {
            _ui.setRange(null);
          } else {
            _open(null);
          }
        },
        _ => null,
      };
    }
    if (run == null) return KeyEventResult.ignored;
    run();
    return KeyEventResult.handled;
  }

  void _editTitle() {
    if (_s.current == null) return;
    setState(() => _showDetail = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _titleFocus.requestFocus();
    });
  }

  // -------------------------------------------------------------- layout

  @override
  Widget build(BuildContext context) {
    final l = _l;
    final t = context.ac;
    // The picture follows every change of the open proposal.
    ref.listen(
      reviewControllerProvider(id).select((s) => s.current),
      (_, _) => _show(),
    );
    ref.watch(reviewPlayerProvider(id).select((_) => 0));
    final (canUndo, canRedo, n) = ref.watch(
      reviewControllerProvider(id)
          .select((s) => (s.canUndo, s.canRedo, s.review.selected.length)),
    );
    final state = ref.watch(talkshowControllerProvider);
    final session = state[id];
    final noQuestions = session?.status == SessionStatus.noQuestions;

    final list = ReviewList(id: id, onOpen: _open, onManual: _manual);
    final detail = ReviewDetail(
      id: id,
      titleFocus: _titleFocus,
      onStep: _step,
      onSeek: _seek,
      onAutoTitle: _autoTitle,
      onHear: _hear,
    );
    final preview = ReviewPreview(
      id: id,
      onSeek: _seek,
      onMode: _show,
      onToggle: _p.toggle,
    );
    Widget timeline({bool single = false}) => ReviewTimeline(
      id: id,
      onOpen: _open,
      onSeek: _seek,
      onHear: _hear,
      onAgain: _again,
      onCut: _cut,
      singleLoupe: single,
    );

    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _key,
      child: Scaffold(
        backgroundColor: t.colors.bg,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final wide = box.maxWidth >= 1024;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TalkshowBar(
                    leading: [
                      const BackToProjects(toLives: true),
                      Flexible(
                        child: Text(
                          '${state.labelOf(id)}'
                          '${wide ? ' · ${session?.fileName ?? ''}' : ''}',
                          style: t.text.titleS,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    actions: box.maxWidth < 600
                        ? const []
                        : [
                            AcIconButton(
                              key: const ValueKey('rv-undo'),
                              icon: Icons.undo,
                              tooltip: l.undo,
                              shortcut: 'Mod+Z',
                              onPressed: canUndo ? _c.undo : null,
                            ),
                            AcIconButton(
                              key: const ValueKey('rv-redo'),
                              icon: Icons.redo,
                              tooltip: l.redo,
                              shortcut: 'Mod+Shift+Z',
                              onPressed: canRedo ? _c.redo : null,
                            ),
                            if (wide)
                              TextButton.icon(
                                key: const ValueKey('rv-rerun'),
                                onPressed: _rerunning ? null : _rerun,
                                icon: const Icon(Icons.refresh, size: 16),
                                label: Text(l.tsRerun),
                              )
                            else
                              AcIconButton(
                                key: const ValueKey('rv-rerun'),
                                icon: Icons.refresh,
                                tooltip: l.tsRerun,
                                onPressed: _rerunning ? null : _rerun,
                              ),
                            Tooltip(
                              message: AcKbd.format(
                                l.tsKeysBody.replaceAll(' · ', '\n'),
                                defaultTargetPlatform,
                              ),
                              triggerMode: TooltipTriggerMode.tap,
                              child: Icon(
                                Icons.keyboard_outlined,
                                size: t.iconSize,
                                color: t.colors.text2,
                                semanticLabel: l.tsKeys,
                              ),
                            ),
                            FilledButton(
                              key: const ValueKey('rv-create'),
                              onPressed: _create,
                              child: Text(l.tsCreate(n)),
                            ),
                          ],
                  ),
                  if (noQuestions && n == 0)
                    Padding(
                      padding: const EdgeInsets.all(AcSpace.s3),
                      child: AcNoteBox(l.tsNoQBody, color: t.colors.warning),
                    ),
                  Expanded(
                    child: box.maxWidth < 600
                        ? AcEmptyState(
                            icon: Icons.open_in_full,
                            title: l.tsNarrow,
                          )
                        : wide
                        ? _wide(box, list, preview, detail, timeline())
                        : _narrow(
                            box,
                            list,
                            preview,
                            detail,
                            timeline(single: true),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// The tiers get what is left on low windows.
  double _tiers(BoxConstraints box, double wanted) =>
      wanted.clamp(0, (box.maxHeight - AcLayout.titleBar) * 0.5);

  Widget _wide(
    BoxConstraints box,
    Widget list,
    Widget preview,
    Widget detail,
    Widget timeline,
  ) {
    final large = box.maxWidth >= 1440;
    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ReviewColumn(width: large ? 400 : 340, child: list),
              Expanded(child: preview),
              ReviewColumn(width: large ? 340 : 300, left: true, child: detail),
            ],
          ),
        ),
        SizedBox(height: _tiers(box, 380), child: timeline),
      ],
    );
  }

  Widget _narrow(
    BoxConstraints box,
    Widget list,
    Widget preview,
    Widget detail,
    Widget timeline,
  ) => Column(
    children: [
      Expanded(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ReviewColumn(
              width: box.maxWidth < 760 ? 280 : 320,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(AcSpace.s2),
                    child: SegmentedButton<bool>(
                      key: const ValueKey('rv-pane'),
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: false, label: Text(_l.tsPaneList)),
                        ButtonSegment(
                          value: true,
                          label: Text(_l.tsPaneDetail),
                        ),
                      ],
                      selected: {_showDetail},
                      onSelectionChanged: (s) =>
                          setState(() => _showDetail = s.first),
                    ),
                  ),
                  Expanded(child: _showDetail ? detail : list),
                ],
              ),
            ),
            Expanded(child: preview),
          ],
        ),
      ),
      SizedBox(height: _tiers(box, 360), child: timeline),
    ],
  );
}
