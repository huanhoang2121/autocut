// The review of one live (F-063 2): which proposal is open, undo, and clips
// made by hand. Every change is written to the live's file.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../domain/heard.dart';
import '../domain/review.dart';
import 'talkshow_controller.dart';
import 'talkshow_settings.dart';

enum ClipEdge { start, end }

@immutable
class ReviewState {
  const ReviewState({
    required this.review,
    this.currentId,
    this.edge = ClipEdge.start,
    this.playheadFl = 0,
    this.markIn,
    this.markOut,
    this.snap = true,
    this.canUndo = false,
    this.canRedo = false,
  });

  final Review review;
  final String? currentId;

  /// The edge the keys move.
  final ClipEdge edge;

  /// In source time.
  final int playheadFl;

  /// Set with I and O while no proposal is open; both make a clip.
  final int? markIn;
  final int? markOut;

  /// Edges do not go inside a word.
  final bool snap;
  final bool canUndo;
  final bool canRedo;

  ReviewClip? get current => review[currentId];

  ReviewState copyWith({
    Review? review,
    String? Function()? currentId,
    ClipEdge? edge,
    int? playheadFl,
    int? Function()? markIn,
    int? Function()? markOut,
    bool? snap,
    bool? canUndo,
    bool? canRedo,
  }) => ReviewState(
    review: review ?? this.review,
    currentId: currentId == null ? this.currentId : currentId(),
    edge: edge ?? this.edge,
    playheadFl: playheadFl ?? this.playheadFl,
    markIn: markIn == null ? this.markIn : markIn(),
    markOut: markOut == null ? this.markOut : markOut(),
    snap: snap ?? this.snap,
    canUndo: canUndo ?? this.canUndo,
    canRedo: canRedo ?? this.canRedo,
  );
}

class ReviewController extends Notifier<ReviewState> {
  ReviewController(this.id);

  final String id;

  static const _maxUndo = 200;
  final List<Review> _undo = [];
  final List<Review> _redo = [];

  /// The state before the gesture that is going on.
  Review? _gesture;

  TalkshowController get _sessions =>
      ref.read(talkshowControllerProvider.notifier);

  @override
  ReviewState build() {
    final sessions = _sessions;
    ref.onDispose(() => sessions.flush(id));
    final review =
        ref.read(talkshowControllerProvider)[id]?.review ??
        const Review(durationFl: 0, clips: []);
    final first =
        review.selected.firstOrNull ??
        review.clips.where((c) => c.list != ProposalList.dropped).firstOrNull;
    return ReviewState(
      review: review,
      currentId: first?.id,
      playheadFl: first?.startFl ?? review.talk?.startFl ?? 0,
    );
  }

  void _show(Review r) {
    state = state.copyWith(
      review: r,
      canUndo: _undo.isNotEmpty,
      canRedo: _redo.isNotEmpty,
      currentId: r[state.currentId] == null ? () => null : null,
    );
    _sessions.putReview(id, r);
  }

  /// One undo step, unless it belongs to a gesture. False = nothing changed.
  bool apply(Review Function(Review r) f) {
    final next = f(state.review);
    if (identical(next, state.review)) return false;
    if (_gesture == null) _push(state.review);
    _show(next);
    return true;
  }

  void _push(Review r) {
    _undo.add(r);
    if (_undo.length > _maxUndo) _undo.removeAt(0);
    _redo.clear();
  }

  void beginGesture() => _gesture ??= state.review;

  void endGesture() {
    final before = _gesture;
    _gesture = null;
    if (before != null && !identical(before, state.review)) {
      _push(before);
      _show(state.review);
    }
  }

  /// What was looked at stays looked at.
  Review _seenAsNow(Review r) {
    final seen = {
      for (final c in state.review.clips)
        if (c.seen) c.id,
    };
    return r.copyWith(
      clips: [
        for (final c in r.clips)
          seen.contains(c.id) && !c.seen ? c.copyWith(seen: true) : c,
      ],
    );
  }

  void undo() {
    endGesture();
    if (_undo.isEmpty) return;
    _redo.add(state.review);
    _show(_seenAsNow(_undo.removeLast()));
  }

  void redo() {
    endGesture();
    if (_redo.isEmpty) return;
    _undo.add(state.review);
    _show(_seenAsNow(_redo.removeLast()));
  }

  // ------------------------------------------------------------ position

  /// Opens a proposal: the playhead goes to its start.
  void open(String? clipId) {
    // Typing in the title of the one before ends here.
    endGesture();
    final c = state.review[clipId];
    state = state.copyWith(
      currentId: () => c?.id,
      playheadFl: c?.startFl,
      edge: ClipEdge.start,
      markIn: () => null,
      markOut: () => null,
    );
    if (c != null && !c.seen) {
      // Not something to undo.
      _show(state.review.markSeen(c.id));
    }
  }

  void setPlayhead(int fl) {
    final v = fl.clamp(0, state.review.durationFl);
    if (v != state.playheadFl) state = state.copyWith(playheadFl: v);
  }

  void switchEdge([ClipEdge? to]) => state = state.copyWith(
    edge: to ?? (state.edge == ClipEdge.start ? ClipEdge.end : ClipEdge.start),
  );

  void setSnap(bool on) => state = state.copyWith(snap: on);

  // --------------------------------------------------------------- edges

  int _edgeOf(ReviewClip c, ClipEdge e) =>
      e == ClipEdge.start ? c.startFl : c.endFl;

  bool moveEdge(String clipId, ClipEdge edge, int fl) => apply(
    (r) => edge == ClipEdge.start
        ? r.setEdges(clipId, startFl: fl)
        : r.setEdges(clipId, endFl: fl),
  );

  /// The active edge of the open proposal, by milliseconds.
  bool nudge(int ms, [ClipEdge? edge]) {
    final c = state.current;
    if (c == null) return false;
    final e = edge ?? state.edge;
    state = state.copyWith(edge: e);
    return moveEdge(c.id, e, _edgeOf(c, e) + ms * (Flicks.perSecond ~/ 1000));
  }

  /// I or O: an edge of the open proposal, or of a new clip. Returns the id
  /// of the clip that was made.
  String? mark(ClipEdge edge) {
    final c = state.current;
    final at = state.playheadFl;
    if (c != null) {
      state = state.copyWith(edge: edge);
      moveEdge(c.id, edge, at);
      return null;
    }
    state = edge == ClipEdge.start
        ? state.copyWith(markIn: () => at)
        : state.copyWith(markOut: () => at);
    final (a, b) = (state.markIn, state.markOut);
    if (a == null || b == null || b - a < minReviewClipFl) return null;
    return addManual(SourceSpan(a, b));
  }

  // --------------------------------------------------------- manual clips

  String addManual(SourceSpan span) {
    final n = state.review.clips.where((c) => c.manual).fold(0, (n, c) {
      final v = int.tryParse(c.id.replaceFirst('m_', '')) ?? 0;
      return math.max(n, v);
    });
    final made = 'm_${n + 1}';
    apply(
      (r) => r.addManual(
        ReviewClip(
          id: made,
          list: ProposalList.main,
          selected: true,
          startFl: span.startFl.clamp(0, r.durationFl),
          endFl: span.endFl.clamp(0, r.durationFl),
          seen: true,
        ).withLength(r.maxClipFl),
      ),
    );
    state = state.copyWith(
      currentId: () => made,
      markIn: () => null,
      markOut: () => null,
    );
    return made;
  }

  /// A new clip around the playhead, for the button.
  String addAtPlayhead() {
    final a = state.markIn ?? state.playheadFl;
    final end = math.min(
      state.markOut ?? a + 40 * Flicks.perSecond,
      state.review.durationFl,
    );
    return addManual(
      SourceSpan(math.min(a, math.max(0, end - minReviewClipFl)), end),
    );
  }

  /// What was asked in the clip: a question the engine found there, else the
  /// first sentence that sounds like one.
  Future<String?> findTitle(ReviewClip c) async {
    TalkshowProposal? best;
    for (final o in state.review.clips) {
      final p = o.origin;
      final q = p?.question;
      if (p == null || q == null || p.title.isEmpty) continue;
      if (q.span.overlap(c.span) * 2 < q.span.lengthFl) continue;
      if (best == null || p.startFl < best.startFl) best = p;
    }
    if (best != null) return best.title;
    final s = ref.read(talkshowControllerProvider)[id];
    if (s == null) return null;
    final engine = await ref.read(engineProvider.future);
    final base = await ref.read(defaultRulesProvider.future);
    final settings = ref.read(talkshowSettingsProvider);
    final w = await engine.talkshowWindow(
      s.fingerprint,
      SourceSpan(c.startFl, math.min(c.endFl, c.startFl + talkshowWindowMaxFl)),
    );
    return questionIn(
      w.words,
      base.merged(settings.ruleChanges),
      settings.names,
    );
  }

  /// Puts the question of the clip in its title. False = none was heard.
  Future<bool> autoTitle(String clipId) async {
    final c = state.review[clipId];
    if (c == null) return false;
    String? title;
    try {
      title = await findTitle(c);
    } on EngineException {
      title = null;
    }
    if (title == null || !ref.mounted) return false;
    await setTitle(clipId, title);
    return true;
  }

  /// Titles for every selected clip made by hand that has none (B1).
  Future<void> fillTitles() async {
    for (final c in state.review.selected) {
      if (c.manual && c.noTitle) await autoTitle(c.id);
      if (!ref.mounted) return;
    }
  }

  // --------------------------------------------------------------- title

  /// Measured with the engine's own layout: two lines at most.
  Future<void> setTitle(String clipId, String title) async {
    final text = title.trimRight();
    if (state.review[clipId]?.title == text) return;
    apply(
      (r) => r.setTitle(clipId, text, tooLong: text.isEmpty ? false : null),
    );
    if (text.trim().isEmpty) return;
    final bool long;
    try {
      final engine = await ref.read(engineProvider.future);
      final layout = await engine.measureText({
        'preset': TextPresets.highlightTitle,
        'content': text,
      });
      long = layout.titleTooLong;
    } on EngineException {
      return;
    }
    if (!ref.mounted) return;
    final c = state.review[clipId];
    if (c == null || c.title != text) return;
    // Belongs to the change above.
    final next = c.withLongTitle(long);
    if (!identical(next, c)) _show(state.review.replace(next));
  }

  // --------------------------------------------------------------- rules

  Future<void> rerun({required bool keepEdits}) async {
    final next = await _sessions.rerun(id, state.review, keepEdits: keepEdits);
    if (ref.mounted) apply((_) => next);
  }
}

final reviewControllerProvider = NotifierProvider.autoDispose
    .family<ReviewController, ReviewState, String>(ReviewController.new);

/// Range of the source that is read around [span]: whole half minutes, so
/// that small moves of the view read nothing again.
SourceSpan windowAround(SourceSpan span, int durationFl) {
  const grid = 30 * Flicks.perSecond;
  final s = math.max(0, span.startFl ~/ grid * grid);
  final e = math.min(durationFl, (span.endFl + grid - 1) ~/ grid * grid);
  return SourceSpan(s, math.min(e, s + talkshowWindowMaxFl));
}

/// Words, loudness and dips of a part of the source.
final heardWindowProvider = FutureProvider.autoDispose
    .family<TalkshowWindow, (String fingerprint, SourceSpan span)>((
      ref,
      key,
    ) async {
      final engine = await ref.watch(engineProvider.future);
      return engine.talkshowWindow(key.$1, key.$2);
    }, retry: (_, _) => null);

final liveOverviewProvider = FutureProvider.autoDispose
    .family<TalkshowOverview, String>((ref, fingerprint) async {
      final engine = await ref.watch(engineProvider.future);
      return engine.talkshowOverview(fingerprint, 1200);
    }, retry: (_, _) => null);

enum ReviewFilter { all, flagged, unseen }

/// What the review shows, not what it holds: nothing here is saved.
@immutable
class ReviewUi {
  const ReviewUi({
    this.tab = ProposalList.main,
    this.filter = ReviewFilter.all,
    this.view = const SourceSpan(0, 60 * Flicks.perSecond),
    this.range,
  });

  final ProposalList tab;
  final ReviewFilter filter;

  /// Part of the source in the detail tier.
  final SourceSpan view;

  /// Dragged over the waveform, or a cut that was clicked.
  final SourceSpan? range;

  bool shows(ReviewClip c) =>
      c.list == tab &&
      switch (filter) {
        ReviewFilter.all => true,
        ReviewFilter.flagged => c.needsLook,
        ReviewFilter.unseen => !c.seen,
      };

  ReviewUi copyWith({
    ProposalList? tab,
    ReviewFilter? filter,
    SourceSpan? view,
    SourceSpan? Function()? range,
  }) => ReviewUi(
    tab: tab ?? this.tab,
    filter: filter ?? this.filter,
    view: view ?? this.view,
    range: range == null ? this.range : range(),
  );
}

/// Shortest and longest part of the source the detail tier shows.
const minViewFl = 4 * Flicks.perSecond;
const maxViewFl = talkshowWindowMaxFl - 60 * Flicks.perSecond;

class ReviewUiController extends Notifier<ReviewUi> {
  ReviewUiController(this.id);

  final String id;

  int get _total => ref.read(reviewControllerProvider(id)).review.durationFl;

  @override
  ReviewUi build() {
    final r = ref.read(reviewControllerProvider(id));
    final c = r.current;
    return ReviewUi(
      tab: c?.list ?? _firstList(r.review),
      view: c == null
          ? _held(SourceSpan(r.playheadFl, r.playheadFl + minViewFl * 15))
          : _around(c),
    );
  }

  static ProposalList _firstList(Review r) => ProposalList.values.firstWhere(
    (l) => r.count(l) > 0,
    orElse: () => ProposalList.main,
  );

  SourceSpan _held(SourceSpan v) {
    final total = math.max(_total, minViewFl);
    final int len = v.lengthFl.clamp(minViewFl, math.min(maxViewFl, total));
    final int s = v.startFl.clamp(0, total - len);
    return SourceSpan(s, s + len);
  }

  SourceSpan _around(ReviewClip c) {
    final pad = c.span.lengthFl * 15 ~/ 100;
    return _held(SourceSpan(c.startFl - pad, c.endFl + pad));
  }

  void setTab(ProposalList t) => state = state.copyWith(tab: t);
  void setFilter(ReviewFilter f) => state = state.copyWith(filter: f);
  void setRange(SourceSpan? r) => state = state.copyWith(range: () => r);

  void fit(ReviewClip c) =>
      state = state.copyWith(view: _around(c), range: () => null);

  void centerOn(int fl) {
    final half = state.view.lengthFl ~/ 2;
    state = state.copyWith(view: _held(SourceSpan(fl - half, fl + half)));
  }

  void scroll(int fl) => state = state.copyWith(
    view: _held(SourceSpan(state.view.startFl + fl, state.view.endFl + fl)),
  );

  /// [atFl] stays where it is on the screen.
  void zoom(double factor, int atFl) {
    final v = state.view;
    final int len = (v.lengthFl * factor).round().clamp(
      minViewFl,
      math.min(maxViewFl, math.max(_total, minViewFl)),
    );
    final share = v.lengthFl == 0 ? 0.5 : (atFl - v.startFl) / v.lengthFl;
    final s = atFl - (len * share).round();
    state = state.copyWith(view: _held(SourceSpan(s, s + len)));
  }

  /// Keeps the playhead in sight while it plays.
  void follow(int fl) {
    if (!state.view.holds(fl)) {
      final len = state.view.lengthFl;
      state = state.copyWith(
        view: _held(SourceSpan(fl - len ~/ 10, fl - len ~/ 10 + len)),
      );
    }
  }
}

final reviewUiProvider = NotifierProvider.autoDispose
    .family<ReviewUiController, ReviewUi, String>(ReviewUiController.new);
