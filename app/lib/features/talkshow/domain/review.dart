// What the user decides about the proposals of one live (F-063). The engine's
// proposals are kept beside every change, so that they can be put back and
// the rules can be run again without losing manual work. Immutable; undo is
// a stack of these.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/engine/engine_api.dart';

/// What the user changed on a proposal.
enum Edited { edges, cuts, title, selected, list }

/// Shortest cut worth a jump in the picture.
const minCutFl = Flicks.perSecond ~/ 10;

/// Shortest clip the project can hold.
const minReviewClipFl = Flicks.perSecond;

JsonMap _proposalJson(TalkshowProposal p) => {
  'id': p.id,
  'list': p.list.name,
  'selected': p.selected,
  'startFl': p.startFl,
  'endFl': p.endFl,
  'cuts': [for (final c in p.cuts) c.toJson()],
  'title': p.title,
  'question': ?p.question?.toJson(),
  'flags': p.flags.toList(),
  'reason': ?p.reason,
  'notSelected': ?p.notSelected,
};

/// Cuts in order, joined where they touch and held inside [span].
List<TalkshowCut> tidyCuts(Iterable<TalkshowCut> cuts, SourceSpan span) {
  final inside =
      [
          for (final c in cuts)
            TalkshowCut(
              math.max(c.startFl, span.startFl),
              math.min(c.endFl, span.endFl),
              c.reason,
            ),
        ].where((c) => c.lengthFl > 0).toList()
        ..sort((a, b) => a.startFl.compareTo(b.startFl));
  final out = <TalkshowCut>[];
  for (final c in inside) {
    final last = out.lastOrNull;
    if (last != null && c.startFl <= last.endFl) {
      out.last = TalkshowCut(
        last.startFl,
        math.max(last.endFl, c.endFl),
        last.reason ?? c.reason,
      );
    } else {
      out.add(c);
    }
  }
  return out;
}

@immutable
class ReviewClip {
  const ReviewClip({
    required this.id,
    required this.list,
    required this.selected,
    required this.startFl,
    required this.endFl,
    this.cuts = const [],
    this.title = '',
    this.question,
    this.flags = const {},
    this.reason,
    this.notSelected,
    this.edited = const {},
    this.seen = false,
    this.stale = false,
    this.origin,
  });

  factory ReviewClip.of(TalkshowProposal p, {bool seen = false}) => ReviewClip(
    id: p.id,
    list: p.list,
    selected: p.selected,
    startFl: p.startFl,
    endFl: p.endFl,
    cuts: p.cuts,
    title: p.title,
    question: p.question,
    flags: p.flags,
    reason: p.reason,
    notSelected: p.notSelected,
    seen: seen,
    origin: p,
  );

  final String id;
  final ProposalList list;
  final bool selected;
  final int startFl;
  final int endFl;
  final List<TalkshowCut> cuts;

  /// Up to two lines, separated by a line break.
  final String title;
  final TalkshowQuestion? question;

  /// See [TalkshowFlags].
  final Set<String> flags;
  final String? reason;
  final String? notSelected;
  final Set<Edited> edited;
  final bool seen;

  /// Kept because it was edited, but the rules no longer propose it.
  final bool stale;

  /// As the engine proposed it; null = made by hand.
  final TalkshowProposal? origin;

  bool get manual => origin == null;
  SourceSpan get span => SourceSpan(startFl, endFl);
  bool get noTitle => title.trim().isEmpty;

  /// Something worth keeping when the rules run again.
  bool get contentEdited =>
      edited.contains(Edited.edges) ||
      edited.contains(Edited.cuts) ||
      edited.contains(Edited.title);

  int get cutFl => cuts.fold(0, (n, c) => n + c.lengthFl);
  int get durationFl => span.lengthFl - cutFl;

  /// The parts that are kept, in order.
  List<SourceSpan> get pieces {
    final out = <SourceSpan>[];
    var at = startFl;
    for (final c in cuts) {
      if (c.startFl > at) out.add(SourceSpan(at, c.startFl));
      at = math.max(at, c.endFl);
    }
    if (endFl > at) out.add(SourceSpan(at, endFl));
    return out;
  }

  /// There is something for the user to look at.
  bool get needsLook =>
      stale || (manual && noTitle) || flags.any((f) => f != TalkshowFlags.song);

  ReviewClip copyWith({
    ProposalList? list,
    bool? selected,
    int? startFl,
    int? endFl,
    List<TalkshowCut>? cuts,
    String? title,
    TalkshowQuestion? question,
    Set<String>? flags,
    String? Function()? reason,
    String? Function()? notSelected,
    Set<Edited>? edited,
    bool? seen,
    bool? stale,
  }) => ReviewClip(
    id: id,
    list: list ?? this.list,
    selected: selected ?? this.selected,
    startFl: startFl ?? this.startFl,
    endFl: endFl ?? this.endFl,
    cuts: cuts ?? this.cuts,
    title: title ?? this.title,
    question: question ?? this.question,
    flags: flags ?? this.flags,
    reason: reason == null ? this.reason : reason(),
    notSelected: notSelected == null ? this.notSelected : notSelected(),
    edited: edited ?? this.edited,
    seen: seen ?? this.seen,
    stale: stale ?? this.stale,
    origin: origin,
  );

  ReviewClip _flag(String flag, bool on) => flags.contains(flag) == on
      ? this
      : copyWith(flags: on ? {...flags, flag} : ({...flags}..remove(flag)));

  ReviewClip withLength(int maxFl) =>
      _flag(TalkshowFlags.overLong, durationFl > maxFl);

  /// The title does not fit in two lines.
  ReviewClip withLongTitle(bool on) => _flag(TalkshowFlags.titleLong, on);

  JsonMap toJson() => {
    'id': id,
    'list': list.name,
    'selected': selected,
    'startFl': startFl,
    'endFl': endFl,
    'cuts': [for (final c in cuts) c.toJson()],
    'title': title,
    'question': ?question?.toJson(),
    'flags': flags.toList(),
    'reason': ?reason,
    'notSelected': ?notSelected,
    'edited': [for (final e in edited) e.name],
    'seen': seen,
    'stale': stale,
    'origin': ?(origin == null ? null : _proposalJson(origin!)),
  };

  static ReviewClip fromJson(JsonMap m) {
    final p = TalkshowProposal.fromJson(m);
    final origin = m['origin'];
    return ReviewClip(
      id: p.id,
      list: p.list,
      selected: p.selected,
      startFl: p.startFl,
      endFl: p.endFl,
      cuts: p.cuts,
      title: p.title,
      question: p.question,
      flags: p.flags,
      reason: p.reason,
      notSelected: p.notSelected,
      edited: {
        for (final e in Edited.values)
          if ((m['edited'] as List?)?.contains(e.name) ?? false) e,
      },
      seen: m['seen'] == true,
      stale: m['stale'] == true,
      origin: origin is Map ? TalkshowProposal.fromJson(origin.cast()) : null,
    );
  }
}

@immutable
class Review {
  const Review({
    required this.durationFl,
    required this.clips,
    this.sections = const [],
    this.engineTalk,
    this.talk,
    this.engineLong = const [],
    this.warnings = const [],
    this.maxClipFl = 180 * Flicks.perSecond,
  });

  factory Review.of(TalkshowResult r, {double maxSec = 180}) => Review(
    durationFl: r.durationFl,
    clips: [for (final p in r.proposals) ReviewClip.of(p)],
    sections: r.sections,
    engineTalk: r.talk,
    talk: r.talk,
    engineLong: r.longRanges,
    warnings: r.warnings,
    maxClipFl: Flicks.fromSeconds(maxSec),
  );

  final int durationFl;

  /// By start time.
  final List<ReviewClip> clips;
  final List<TalkshowSection> sections;
  final SourceSpan? engineTalk;

  /// The main talk part, as the user set it: the long video is made of it.
  final SourceSpan? talk;
  final List<SourceSpan> engineLong;
  final List<String> warnings;

  /// Longer clips get a flag.
  final int maxClipFl;

  ReviewClip? operator [](String? id) =>
      clips.where((c) => c.id == id).firstOrNull;

  List<ReviewClip> get selected => [
    for (final c in clips)
      if (c.selected && c.list != ProposalList.dropped) c,
  ];

  int get selectedFl => selected.fold(0, (n, c) => n + c.durationFl);
  int count(ProposalList l) => clips.where((c) => c.list == l).length;
  int get editedCount =>
      clips.where((c) => !c.manual && c.contentEdited).length;

  /// Selected ones with a flag that were never opened.
  List<ReviewClip> get unseenFlagged => [
    for (final c in selected)
      if (!c.seen && c.needsLook) c,
  ];

  /// The parts of the long 16:9 video. What the user added to the talk part
  /// goes in as it is.
  List<SourceSpan> get longRanges {
    final t = talk;
    if (t == null || t.lengthFl <= 0) return const [];
    final e = engineTalk;
    final out = <SourceSpan>[
      if (e != null && t.startFl < e.startFl)
        SourceSpan(t.startFl, math.min(e.startFl, t.endFl)),
      for (final r in engineLong)
        if (r.overlap(t) > 0)
          SourceSpan(
            math.max(r.startFl, t.startFl),
            math.min(r.endFl, t.endFl),
          ),
      if (e != null && t.endFl > e.endFl)
        SourceSpan(math.max(e.endFl, t.startFl), t.endFl),
    ]..sort((a, b) => a.startFl.compareTo(b.startFl));
    final joined = <SourceSpan>[];
    for (final r in out) {
      final last = joined.lastOrNull;
      if (last != null && r.startFl <= last.endFl) {
        joined.last = SourceSpan(last.startFl, math.max(last.endFl, r.endFl));
      } else {
        joined.add(r);
      }
    }
    return [
      for (final r in joined)
        if (r.lengthFl >= minReviewClipFl) r,
    ];
  }

  int get longFl => longRanges.fold(0, (n, r) => n + r.lengthFl);

  Review copyWith({List<ReviewClip>? clips, SourceSpan? talk}) => Review(
    durationFl: durationFl,
    clips: clips == null
        ? this.clips
        : ([...clips]..sort((a, b) {
            final s = a.startFl.compareTo(b.startFl);
            return s != 0 ? s : a.endFl.compareTo(b.endFl);
          })),
    sections: sections,
    engineTalk: engineTalk,
    talk: talk ?? this.talk,
    engineLong: engineLong,
    warnings: warnings,
    maxClipFl: maxClipFl,
  );

  Review replace(ReviewClip c) =>
      copyWith(clips: [for (final x in clips) x.id == c.id ? c : x]);

  // ------------------------------------------------------------- one clip

  Review toggle(String id) {
    final c = this[id];
    if (c == null || c.list == ProposalList.dropped) return this;
    return replace(
      c.copyWith(selected: !c.selected, edited: {...c.edited, Edited.selected}),
    );
  }

  Review selectMany(Iterable<String> ids, bool on) {
    final set = ids.toSet();
    return copyWith(
      clips: [
        for (final c in clips)
          set.contains(c.id) &&
                  c.selected != on &&
                  c.list != ProposalList.dropped
              ? c.copyWith(selected: on, edited: {...c.edited, Edited.selected})
              : c,
      ],
    );
  }

  /// From "dropped" back to the proposals, selected.
  Review restore(String id) {
    final c = this[id];
    if (c == null || c.list != ProposalList.dropped) return this;
    return replace(
      c.copyWith(
        list: ProposalList.main,
        selected: true,
        reason: () => null,
        edited: {...c.edited, Edited.list, Edited.selected},
      ),
    );
  }

  /// Both edges as asked for, held inside the source and at least a second
  /// apart. The edge that did not move stays.
  Review setEdges(String id, {int? startFl, int? endFl}) {
    final c = this[id];
    if (c == null) return this;
    var s = startFl ?? c.startFl;
    var e = endFl ?? c.endFl;
    if (startFl != null) s = s.clamp(0, math.max(0, e - minReviewClipFl));
    if (endFl != null) {
      e = e.clamp(math.min(durationFl, s + minReviewClipFl), durationFl);
    }
    if (s == c.startFl && e == c.endFl) return this;
    final span = SourceSpan(s, e);
    final next = c.copyWith(
      startFl: s,
      endFl: e,
      cuts: tidyCuts(c.cuts, span),
      // Those were said of the edges as the engine put them.
      flags: {...c.flags}
        ..remove(TalkshowFlags.touchesNext)
        ..remove(TalkshowFlags.estimatedEdge),
      edited: {...c.edited, Edited.edges},
    );
    return next.durationFl < minReviewClipFl
        ? this
        : replace(next.withLength(maxClipFl));
  }

  Review setCuts(String id, Iterable<TalkshowCut> cuts) {
    final c = this[id];
    if (c == null) return this;
    final tidy = tidyCuts(cuts, c.span);
    if (listEquals(tidy, c.cuts)) return this;
    final next = c.copyWith(cuts: tidy, edited: {...c.edited, Edited.cuts});
    // Something must be left of it.
    return next.durationFl < minReviewClipFl
        ? this
        : replace(next.withLength(maxClipFl));
  }

  Review setTitle(String id, String title, {bool? tooLong}) {
    final c = this[id];
    if (c == null || (title == c.title && tooLong == null)) return this;
    return replace(
      c
          .copyWith(title: title, edited: {...c.edited, Edited.title})
          .withLongTitle(tooLong ?? c.flags.contains(TalkshowFlags.titleLong)),
    );
  }

  /// Title and edges as proposed.
  Review resetTitle(String id) {
    final c = this[id];
    final o = c?.origin;
    if (c == null || o == null) return this;
    return replace(
      c
          .copyWith(title: o.title, edited: {...c.edited}..remove(Edited.title))
          .withLongTitle(o.flags.contains(TalkshowFlags.titleLong)),
    );
  }

  Review resetEdges(String id) {
    final c = this[id];
    final o = c?.origin;
    if (c == null || o == null) return this;
    const edge = {TalkshowFlags.touchesNext, TalkshowFlags.estimatedEdge};
    return replace(
      c
          .copyWith(
            startFl: o.startFl,
            endFl: o.endFl,
            cuts: o.cuts,
            flags: {...c.flags, ...o.flags.where(edge.contains)},
            edited: {...c.edited}
              ..remove(Edited.edges)
              ..remove(Edited.cuts),
          )
          .withLength(maxClipFl),
    );
  }

  Review addManual(ReviewClip c) => copyWith(clips: [...clips, c]);

  /// Only a clip made by hand can go away; the others are unselected.
  Review removeManual(String id) => copyWith(
    clips: [
      for (final c in clips)
        if (c.id != id || !c.manual) c,
    ],
  );

  Review setTalk(SourceSpan span) {
    final s = span.startFl.clamp(0, durationFl);
    final e = span.endFl.clamp(0, durationFl);
    if (e - s < minReviewClipFl || SourceSpan(s, e) == talk) return this;
    return copyWith(talk: SourceSpan(s, e));
  }

  Review markSeen(String id) {
    final c = this[id];
    return c == null || c.seen ? this : replace(c.copyWith(seen: true));
  }

  // ---------------------------------------------------------- rules again

  /// The proposals of [r] in place of the old ones (F-063 2, DQ-29). With
  /// [keepEdits] what was changed by hand stays; clips made by hand always
  /// do.
  Review rerun(TalkshowResult r, {required bool keepEdits, double? maxSec}) {
    final maxFl = maxSec == null ? maxClipFl : Flicks.fromSeconds(maxSec);
    final fresh = Review.of(r, maxSec: Flicks.toSeconds(maxFl));
    final seen = {
      for (final c in clips)
        if (c.seen) c.id,
    };
    final out = <ReviewClip>[
      for (final c in clips)
        if (c.manual) c.withLength(maxFl),
    ];
    // Edited clip per new proposal.
    final pairs = <String, ReviewClip>{};
    final blocked = <ReviewClip>[];
    if (keepEdits) {
      final edited = [
        for (final c in clips)
          if (!c.manual && c.edited.isNotEmpty) c,
      ];
      final ids = {for (final p in fresh.clips) p.id};
      for (final c in edited) {
        if (ids.contains(c.id)) pairs[c.id] = c;
      }
      for (final c in edited) {
        if (ids.contains(c.id)) continue;
        final was = c.origin!.span;
        ReviewClip? best;
        for (final p in fresh.clips) {
          if (pairs.containsKey(p.id) || !_mostlySame(p.span, was)) continue;
          if (best == null || p.span.overlap(was) > best.span.overlap(was)) {
            best = p;
          }
        }
        if (best != null) {
          pairs[best.id] = c;
        } else if (c.contentEdited || c.selected) {
          out.add(c.copyWith(stale: true).withLength(maxFl));
          blocked.add(c);
        }
      }
      blocked.addAll(pairs.values.where((c) => c.contentEdited));
    }
    for (final p in fresh.clips) {
      final was = pairs[p.id];
      if (was != null) {
        out.add(_carried(p, was).withLength(maxFl));
        continue;
      }
      // The user already has this part, in the shape he gave it.
      if (p.list != ProposalList.dropped &&
          blocked.any((c) => _mostlySame(p.span, c.span))) {
        continue;
      }
      out.add(p.copyWith(seen: seen.contains(p.id)));
    }
    final t = talk;
    return Review(
      durationFl: fresh.durationFl,
      clips: const [],
      sections: fresh.sections,
      engineTalk: fresh.engineTalk,
      talk: keepEdits && t != engineTalk ? t : fresh.talk,
      engineLong: fresh.engineLong,
      warnings: fresh.warnings,
      maxClipFl: maxFl,
    ).copyWith(clips: out);
  }

  static bool _mostlySame(SourceSpan a, SourceSpan b) {
    final short = math.min(a.lengthFl, b.lengthFl);
    return short > 0 && a.overlap(b) * 2 >= short;
  }

  static ReviewClip _carried(ReviewClip p, ReviewClip was) {
    final e = was.edited;
    final edges = e.contains(Edited.edges);
    var c = p.copyWith(
      list: e.contains(Edited.list) ? was.list : null,
      selected: was.selected,
      reason: e.contains(Edited.list) ? () => null : null,
      startFl: edges ? was.startFl : null,
      endFl: edges ? was.endFl : null,
      title: e.contains(Edited.title) ? was.title : null,
      edited: e,
      seen: was.seen,
    );
    if (e.contains(Edited.cuts)) {
      c = c.copyWith(cuts: was.cuts);
    }
    if (edges) {
      c = c.copyWith(
        flags: {...c.flags}
          ..remove(TalkshowFlags.touchesNext)
          ..remove(TalkshowFlags.estimatedEdge),
      );
    }
    c = c.copyWith(cuts: tidyCuts(c.cuts, c.span));
    if (c.durationFl < minReviewClipFl) c = c.copyWith(cuts: const []);
    return e.contains(Edited.title)
        ? c.withLongTitle(was.flags.contains(TalkshowFlags.titleLong))
        : c;
  }

  JsonMap toJson() => {
    'durationFl': durationFl,
    'clips': [for (final c in clips) c.toJson()],
    'sections': [for (final s in sections) s.toJson()],
    'engineTalk': ?engineTalk?.toJson(),
    'talk': ?talk?.toJson(),
    'longRanges': [for (final r in engineLong) r.toJson()],
    'warnings': warnings,
    'maxClipFl': maxClipFl,
  };

  static Review? fromJson(Object? v) {
    if (v is! Map || v['clips'] is! List) return null;
    SourceSpan? span(Object? s) => s is Map ? SourceSpan.fromJson(s) : null;
    return Review(
      durationFl: v['durationFl'] as int,
      clips: [
        for (final c in v['clips'] as List)
          ReviewClip.fromJson((c as Map).cast()),
      ],
      sections: TalkshowSection.listFrom(v['sections']),
      engineTalk: span(v['engineTalk']),
      talk: span(v['talk']),
      engineLong: [
        for (final r in (v['longRanges'] as List?) ?? const [])
          SourceSpan.fromJson(r),
      ],
      warnings: [for (final w in (v['warnings'] as List?) ?? const []) '$w'],
      maxClipFl: v['maxClipFl'] as int? ?? 180 * Flicks.perSecond,
    );
  }
}
