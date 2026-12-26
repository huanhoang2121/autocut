// Types of the automatic talkshow part of the engine
// (docs/03-architecture/m3-talkshow-auto.md, F-063). All times are SOURCE
// times in flicks.

import 'dart:math' as math;

import 'engine_types.dart';

Map<String, Object?> _map(Object? v) =>
    (v as Map?)?.cast<String, Object?>() ?? const {};
List<Map<String, Object?>> _maps(Object? v) => [
  for (final m in (v as List?) ?? const [])
    if (m is Map) m.cast<String, Object?>(),
];
int _int(Object? v) => (v as num?)?.round() ?? 0;

/// Longest source the engine takes; exactly this long still runs.
const talkshowMaxFl = 4 * 3600 * Flicks.perSecond;

/// Longest range of one [EngineApi.talkshowWindow] call.
const talkshowWindowMaxFl = 600 * Flicks.perSecond;

/// A piece of the source.
class SourceSpan {
  const SourceSpan(this.startFl, this.endFl);

  final int startFl;
  final int endFl;

  int get lengthFl => math.max(0, endFl - startFl);
  bool holds(int fl) => fl >= startFl && fl < endFl;

  /// How much of it lies in the other one.
  int overlap(SourceSpan o) =>
      math.max(0, math.min(endFl, o.endFl) - math.max(startFl, o.startFl));

  Map<String, Object?> toJson() => {'startFl': startFl, 'endFl': endFl};

  static SourceSpan fromJson(Object? v) {
    final m = _map(v);
    return SourceSpan(_int(m['startFl']), _int(m['endFl']));
  }

  @override
  bool operator ==(Object other) =>
      other is SourceSpan && other.startFl == startFl && other.endFl == endFl;

  @override
  int get hashCode => Object.hash(startFl, endFl);

  @override
  String toString() =>
      '${Flicks.toSeconds(startFl)}..${Flicks.toSeconds(endFl)}';
}

/// One name of the dictionary: what is heard and how it is written.
class TalkshowName {
  const TalkshowName(this.right, this.heard);

  final String right;
  final List<String> heard;

  Map<String, Object?> toJson() => {'right': right, 'heard': heard};

  static TalkshowName? fromJson(Object? v) {
    final m = _map(v);
    final right = '${m['right'] ?? ''}'.trim();
    final heard = m['heard'];
    final list = [
      if (heard is List)
        for (final h in heard) '$h'.trim()
      else if (heard is String)
        heard.trim(),
    ].where((h) => h.isNotEmpty).toList();
    return right.isEmpty || list.isEmpty ? null : TalkshowName(right, list);
  }

  @override
  bool operator ==(Object other) =>
      other is TalkshowName &&
      other.right == right &&
      other.heard.join('\n') == heard.join('\n');

  @override
  int get hashCode => Object.hash(right, heard.join('\n'));
}

/// The rule set. Kept as JSON so that rules a later engine adds go through
/// unchanged; only the ones the app shows have a name here.
class TalkshowRules {
  const TalkshowRules(this.json);

  final Map<String, Object?> json;

  /// Word lists, in the order the dialog shows them.
  static const lists = [
    'questionStrong',
    'questionWeak',
    'leadIn',
    'trailing',
    'answerEnd',
    'songAnswer',
    'dropAuto',
    'suggestDrop',
    'phoneCall',
    'talkEnd',
    'longDrop',
  ];

  double number(String key, double or) => (json[key] as num?)?.toDouble() ?? or;

  bool get useBrightness => json['useBrightness'] as bool? ?? true;
  double get darkBelow => number('darkBelow', 25);
  double get minSec => number('minSec', 20);
  double get shortSec => number('shortSec', 30);
  double get maxSec => number('maxSec', 180);
  double get headPadSec => number('headPadSec', 0.4);
  double get tailPadSec => number('tailPadSec', 1);
  int? get maxSelected => (json['maxSelected'] as num?)?.round();

  /// One entry per line; words that must come together are joined by ` + `
  /// (the `dropAuto` pairs).
  List<String> words(String key) => [
    for (final w in (json[key] as List?) ?? const [])
      w is List ? w.join(' + ') : '$w',
  ];

  TalkshowRules put(String key, Object? value) =>
      TalkshowRules({...json, key: value});

  TalkshowRules putWords(String key, Iterable<String> lines) {
    final clean = [
      for (final l in lines)
        if (l.trim().isNotEmpty) l.trim(),
    ];
    return put(key, [
      for (final l in clean)
        if (key == 'dropAuto')
          [
            for (final w in l.split('+'))
              if (w.trim().isNotEmpty) w.trim(),
          ]
        else
          l,
    ]);
  }

  /// [changes] over these.
  TalkshowRules merged(Map<String, Object?>? changes) =>
      changes == null ? this : TalkshowRules({...json, ...changes});

  /// Only what differs from [base].
  Map<String, Object?> changesFrom(TalkshowRules base) => {
    for (final MapEntry(:key, :value) in json.entries)
      if ('$value' != '${base.json[key]}') key: value,
  };

  @override
  bool operator ==(Object other) =>
      other is TalkshowRules && '${other.json}' == '$json';

  @override
  int get hashCode => '$json'.hashCode;
}

class TalkshowCut {
  const TalkshowCut(this.startFl, this.endFl, [this.reason]);

  final int startFl;
  final int endFl;

  /// `donate` | `side_question` | `replay`; null = made by hand.
  final String? reason;

  SourceSpan get span => SourceSpan(startFl, endFl);
  int get lengthFl => span.lengthFl;

  Map<String, Object?> toJson() => {
    'startFl': startFl,
    'endFl': endFl,
    'reason': ?reason,
  };

  static TalkshowCut fromJson(Object? v) {
    final m = _map(v);
    return TalkshowCut(
      _int(m['startFl']),
      _int(m['endFl']),
      m['reason'] as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TalkshowCut &&
      other.startFl == startFl &&
      other.endFl == endFl &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(startFl, endFl, reason);
}

/// Flags of a proposal, as the engine writes them.
abstract final class TalkshowFlags {
  static const overLong = 'over_3_min';
  static const touchesNext = 'end_touches_next';
  static const song = 'song';
  static const unclear = 'unclear_question';
  static const anti = 'anti';
  static const oneLiner = 'one_liner';
  static const phoneCall = 'phone_call';
  static const estimatedEdge = 'estimated_edge';
  static const titleLong = 'title_long';
}

enum ProposalList {
  main,
  short,
  dropped;

  static ProposalList parse(Object? v) =>
      values.firstWhere((l) => l.name == v, orElse: () => main);
}

class TalkshowQuestion {
  const TalkshowQuestion(this.span, this.text);

  final SourceSpan span;
  final String text;

  Map<String, Object?> toJson() => {...span.toJson(), 'text': text};

  static TalkshowQuestion? fromJson(Object? v) => v is Map
      ? TalkshowQuestion(SourceSpan.fromJson(v), '${v['text'] ?? ''}')
      : null;
}

class TalkshowProposal {
  const TalkshowProposal({
    required this.id,
    required this.list,
    required this.selected,
    required this.startFl,
    required this.endFl,
    required this.cuts,
    required this.title,
    required this.question,
    required this.flags,
    required this.reason,
    required this.notSelected,
  });

  final String id;
  final ProposalList list;
  final bool selected;
  final int startFl;
  final int endFl;
  final List<TalkshowCut> cuts;
  final String title;
  final TalkshowQuestion? question;
  final Set<String> flags;

  /// Why it was dropped.
  final String? reason;

  /// `flag` | `limit` | `short`.
  final String? notSelected;

  SourceSpan get span => SourceSpan(startFl, endFl);

  static TalkshowProposal fromJson(Map<String, Object?> m) => TalkshowProposal(
    id: '${m['id']}',
    list: ProposalList.parse(m['list']),
    selected: m['selected'] == true,
    startFl: _int(m['startFl']),
    endFl: _int(m['endFl']),
    cuts: [for (final c in _maps(m['cuts'])) TalkshowCut.fromJson(c)],
    title: '${m['title'] ?? ''}',
    question: TalkshowQuestion.fromJson(m['question']),
    flags: {for (final f in (m['flags'] as List?) ?? const []) '$f'},
    reason: m['reason'] as String?,
    notSelected: m['notSelected'] as String?,
  );
}

/// What a part of the live is.
class TalkshowSection {
  const TalkshowSection(this.span, this.kind);

  final SourceSpan span;

  /// `talk` | `game`.
  final String kind;

  bool get isTalk => kind == 'talk';

  Map<String, Object?> toJson() => {...span.toJson(), 'kind': kind};

  static List<TalkshowSection> listFrom(Object? v) => [
    for (final m in _maps(v))
      TalkshowSection(SourceSpan.fromJson(m), '${m['kind']}'),
  ];
}

class TalkshowResult {
  const TalkshowResult({
    required this.durationFl,
    required this.hasSpeech,
    required this.warnings,
    required this.sections,
    required this.talk,
    required this.proposals,
    required this.longRanges,
  });

  final int durationFl;
  final bool hasSpeech;
  final List<String> warnings;
  final List<TalkshowSection> sections;
  final SourceSpan? talk;
  final List<TalkshowProposal> proposals;
  final List<SourceSpan> longRanges;

  static TalkshowResult fromJson(Map<String, Object?> m) => TalkshowResult(
    durationFl: _int(m['durationFl']),
    hasSpeech: m['hasSpeech'] != false,
    warnings: [for (final w in (m['warnings'] as List?) ?? const []) '$w'],
    sections: TalkshowSection.listFrom(m['sections']),
    talk: m['talk'] is Map ? SourceSpan.fromJson(m['talk']) : null,
    proposals: [
      for (final p in _maps(m['proposals'])) TalkshowProposal.fromJson(p),
    ],
    longRanges: [
      for (final r in _maps(m['longRanges'])) SourceSpan.fromJson(r),
    ],
  );
}

/// Result of the analysis task.
class TalkshowAnalysis {
  const TalkshowAnalysis({
    required this.fingerprint,
    required this.hasSpeech,
    required this.reusedTranscript,
    required this.reusedMeasures,
    required this.wordCount,
  });

  final String fingerprint;
  final bool hasSpeech;
  final bool reusedTranscript;
  final bool reusedMeasures;
  final int wordCount;

  static TalkshowAnalysis fromJson(Map<String, Object?> m) {
    final r = _map(m['reused']);
    return TalkshowAnalysis(
      fingerprint: '${m['fingerprint'] ?? ''}',
      hasSpeech: m['hasSpeech'] != false,
      reusedTranscript: r['transcript'] == true,
      reusedMeasures: r['measures'] == true,
      wordCount: _int(m['wordCount']),
    );
  }
}

class HeardWord {
  const HeardWord(this.startFl, this.endFl, this.text);

  final int startFl;
  final int endFl;
  final String text;
}

/// Words, loudness and quiet points of a short range.
class TalkshowWindow {
  const TalkshowWindow({
    required this.span,
    this.words = const [],
    this.loudStartFl = 0,
    this.loudStepFl = 0,
    this.db = const [],
    this.dips = const [],
  });

  /// The range asked for.
  final SourceSpan span;
  final List<HeardWord> words;
  final int loudStartFl;
  final int loudStepFl;
  final List<double> db;
  final List<int> dips;

  static TalkshowWindow fromJson(Map<String, Object?> m, SourceSpan span) {
    final loud = _map(m['loudness']);
    return TalkshowWindow(
      span: span,
      words: [
        for (final w in _maps(m['words']))
          HeardWord(_int(w['startFl']), _int(w['endFl']), '${w['text']}'),
      ],
      loudStartFl: _int(loud['startFl']),
      loudStepFl: _int(loud['stepFl']),
      db: [
        for (final v in (loud['db'] as List?) ?? const [])
          (v as num?)?.toDouble() ?? -120,
      ],
      dips: [for (final d in (m['dips'] as List?) ?? const []) _int(d)],
    );
  }
}

/// Reduced loudness (dB) and brightness (0–255) of the whole live.
class TalkshowOverview {
  const TalkshowOverview({this.db = const [], this.luma = const []});

  final List<double> db;
  final List<double> luma;

  static List<double> _numbers(Object? v) => [
    if (v is List)
      for (final n in v) (n as num?)?.toDouble() ?? 0,
  ];

  static TalkshowOverview fromJson(Map<String, Object?> m) => TalkshowOverview(
    db: _numbers(m['loudnessDb']),
    luma: _numbers(m['brightness']),
  );
}
