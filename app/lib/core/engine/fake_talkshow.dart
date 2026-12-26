// Automatic talkshow of the fake engine (F-063): a made-up live with a few
// questions of every kind, and the engine's rules in short, for widget tests
// and UI work without the native library. All speech here is invented.

import 'dart:math';

import 'engine_api.dart';

const _second = Flicks.perSecond;
const _frame = _second ~/ 30;
int _fl(num seconds) => Flicks.fromSeconds(seconds);

/// The rules of the contract (m3-talkshow-auto.md §2), without the real
/// channel names.
const JsonMap fakeTalkshowRules = {
  'darkBelow': 25,
  'useBrightness': true,
  'questionStrong': ['đã donate', 'đã ủng hộ', 'anh ơi', 'chú ơi'],
  'questionWeak': ['không ạ', 'làm sao', 'có nên', 'lời khuyên', '?'],
  'leadIn': ['đã donate', 'đã ủng hộ', 'anh ơi', 'chú ơi'],
  'trailing': ['đấy', 'ok', 'thôi', 'rồi', 'ờ', 'ừ'],
  'answerEnd': ['tiếp tục này', 'câu tiếp theo', 'thôi được rồi'],
  'songAnswer': ['tặng * bài', 'mở bài', 'tìm bài', 'bài hát', 'bài này'],
  'dropAuto': [
    ['công ty', 'tuyển'],
  ],
  'suggestDrop': ['nói dóc', 'anti'],
  'phoneCall': ['alo'],
  'talkEnd': ['muốn xem vlog', 'xem vlog'],
  'longDrop': ['mật khẩu', 'password', 'đi lấy nước'],
  'minSec': 20,
  'shortSec': 30,
  'maxSec': 180,
  'mergeSec': 20,
  'minAnswerSec': 10,
  'headPadSec': 0.4,
  'tailPadSec': 1.0,
  'maxSelected': null,
};

/// What tests change about the made-up live.
class FakeTalkshow {
  /// False plays an engine from before ABI 0.15.
  bool available = true;

  /// No speech model on this machine.
  bool modelMissing = false;

  /// The next analysis fails with this while it runs.
  (AcError, String)? failWith;

  Duration duration = const Duration(seconds: 2);

  /// Nothing is said at all / nothing that sounds like a question.
  bool noSpeech = false;
  bool noQuestions = false;

  /// Analyses that were started, and builds per mode.
  int analyses = 0;
  final List<JsonMap> builds = [];

  /// Fails the next builds of this mode.
  final Map<String, AcError> buildErrors = {};

  /// Sources analysed so far: fingerprint -> length.
  final Map<String, int> analysed = {};
}

/// One question of the made-up live.
class _Item {
  const _Item(
    this.at,
    this.question,
    this.answer, {
    this.flags = const [],
    this.cuts = const [],
    this.reason,
  });

  /// Seconds from the start of the talk part (negative: during the game).
  final double at;
  final String question;

  /// Seconds of the answer.
  final double answer;
  final List<String> flags;

  /// Seconds from [at].
  final List<(double, double, String)> cuts;

  /// Dropped for this.
  final String? reason;

  List<String> get words => question.split(' ');
  double get questionEnd => at + words.length * _wordStep;
  double get end => questionEnd + 0.5 + answer;
}

const _wordStep = 0.36;
const _wordLength = 0.3;

const _items = [
  _Item(-300, 'Trò này chơi đường nào dễ hơn ạ?', 40, reason: 'game'),
  _Item(20, 'Làm sao để dậy sớm mỗi ngày ạ?', 70),
  _Item(
    120,
    'Có nên học thêm một nghề tay trái không ạ?',
    95,
    cuts: [(40, 52, 'donate'), (70, 76, 'side_question')],
  ),
  _Item(
    240,
    'Nuôi mèo trong phòng trọ nhỏ thì có ổn không ạ?',
    210,
    flags: [TalkshowFlags.overLong],
  ),
  _Item(
    480,
    'Bi Bô với anh ai nấu ăn ngon hơn ạ?',
    50,
    flags: [TalkshowFlags.touchesNext],
  ),
  _Item(
    535,
    'Sao có người bảo anh hay nói dóc thế ạ?',
    40,
    flags: [TalkshowFlags.anti],
  ),
  _Item(600, 'Trời mưa thì nên ăn gì ạ?', 22),
  _Item(
    650,
    'Tặng mọi người một bài về mùa thu được không ạ?',
    120,
    flags: [TalkshowFlags.song],
  ),
  _Item(
    800,
    'Công ty em đang tuyển người viết bài ạ?',
    35,
    reason: 'recruiting',
  ),
  _Item(850, 'Chào anh ạ?', 6, reason: 'short_chat'),
  _Item(880, 'Cái hôm trước ấy thì sao ạ?', 45, flags: [TalkshowFlags.unclear]),
  _Item(
    950,
    'Có nên vay một khoản tiền thật lớn để mua cái máy tính thật xịn về '
    'học dựng phim trong khi chưa biết gì không ạ?',
    80,
    flags: [TalkshowFlags.titleLong],
  ),
];

const _filler = [
  'theo', 'anh', 'thì', 'mình', 'cứ', 'làm', 'từ', 'từ.', //
  'Việc', 'gì', 'cũng', 'cần', 'thời', 'gian', 'cả.',
];

/// Where the talk part begins. Short files are talk from the first second.
double _talkStart(int durationFl) => durationFl >= _fl(1800) ? 600 : 0;

List<({_Item item, double start})> _itemsOf(FakeTalkshow f, int durationFl) {
  if (f.noQuestions || f.noSpeech) return const [];
  final t0 = _talkStart(durationFl);
  final total = Flicks.toSeconds(durationFl);
  return [
    for (final i in _items)
      if (t0 + i.at >= 0 && t0 + i.end + 1 < total) (item: i, start: t0 + i.at),
  ];
}

/// Every word of the made-up live between two times.
List<HeardWord> _words(FakeTalkshow f, int durationFl, int from, int to) {
  final out = <HeardWord>[];
  void add(double at, String text) {
    final w = HeardWord(_fl(at), _fl(at + _wordLength), text);
    if (w.endFl > from && w.startFl < to) out.add(w);
  }

  for (final (:item, :start) in _itemsOf(f, durationFl)) {
    if (_fl(start) > to || _fl(start - item.at + item.end) < from) continue;
    // Said right before the question, outside of the clip.
    add(start - 0.9, 'anh');
    add(start - 0.5, 'ơi,');
    for (final (i, w) in item.words.indexed) {
      add(start + i * _wordStep, w);
    }
    final begin = start + item.questionEnd - item.at + 0.5;
    final end = start + item.end - item.at;
    for (var at = begin, i = 0; at + _wordLength <= end; i++) {
      final w = _filler[i % _filler.length];
      add(at, w);
      at += w.endsWith('.') ? 0.9 : _wordStep;
    }
  }
  return out;
}

String _named(String text, List<TalkshowName> names) {
  for (final n in names) {
    for (final h in n.heard) {
      text = text.replaceAll(
        RegExp('(?<!\\S)${RegExp.escape(h)}(?!\\S)', caseSensitive: false),
        n.right,
      );
    }
  }
  return text;
}

/// Question as a title: names right, no "ạ".
String _title(String question, List<TalkshowName> names) {
  final t = _named(question, names).replaceAll(' ạ?', '?');
  return t[0].toUpperCase() + t.substring(1);
}

bool _hasAny(String text, List<String> words) =>
    words.any((w) => text.toLowerCase().contains(w.toLowerCase()));

/// `ac_talkshow_propose`.
TalkshowResult fakePropose(
  FakeTalkshow f,
  int durationFl,
  TalkshowRules? rules,
  List<TalkshowName> names,
) {
  final r = const TalkshowRules(fakeTalkshowRules).merged(rules?.json);
  final t0 = _talkStart(durationFl);
  // The made-up game picture has a brightness of 90, the talk part 12.
  final split = t0 > 0 && r.useBrightness;
  final warnings = [if (split && r.darkBelow <= 12) 'no_talk_layout'];
  final game = split && warnings.isEmpty && r.darkBelow <= 90;
  final talk = SourceSpan(game ? _fl(t0) : 0, durationFl);

  final list = <TalkshowProposal>[];
  for (final (:item, :start) in _itemsOf(f, durationFl)) {
    final s = max(0, _fl(start) - _fl(r.headPadSec));
    final e = _fl(start + item.end - item.at) + _fl(r.tailPadSec);
    final cuts = [
      for (final (a, b, why) in item.cuts)
        TalkshowCut(_fl(start + a), _fl(start + b), why),
    ];
    final length = Flicks.toSeconds(
      e - s - cuts.fold(0, (n, c) => n + c.lengthFl),
    );
    final recruiting = r
        .words('dropAuto')
        .any(
          (l) => l
              .split(' + ')
              .every((w) => item.question.toLowerCase().contains(w)),
        );
    final reason = switch (item.reason) {
      'game' => game ? 'game' : null,
      'recruiting' => recruiting ? 'recruiting' : null,
      _ => length < r.minSec ? 'short_chat' : null,
    };
    final flags = {
      for (final f in item.flags)
        if (f != TalkshowFlags.overLong && f != TalkshowFlags.anti) f,
      if (length > r.maxSec) TalkshowFlags.overLong,
      if (_hasAny(item.question, r.words('suggestDrop'))) TalkshowFlags.anti,
    };
    final short = reason == null && length < r.shortSec;
    final doubtful =
        flags.contains(TalkshowFlags.anti) ||
        flags.contains(TalkshowFlags.unclear);
    list.add(
      TalkshowProposal(
        id: 'q_${item.at.round() + 1000}',
        list: reason != null
            ? ProposalList.dropped
            : short
            ? ProposalList.short
            : ProposalList.main,
        selected: reason == null && !short && !doubtful,
        startFl: s,
        endFl: e,
        cuts: cuts,
        title: _title(item.question, names),
        question: TalkshowQuestion(
          SourceSpan(_fl(start), _fl(start + item.questionEnd - item.at)),
          'anh ơi, ${item.question}',
        ),
        flags: flags,
        reason: reason,
        notSelected: reason != null
            ? null
            : short
            ? 'short'
            : doubtful
            ? 'flag'
            : null,
      ),
    );
  }
  list.sort((a, b) => a.startFl.compareTo(b.startFl));
  return TalkshowResult(
    durationFl: durationFl,
    hasSpeech: !f.noSpeech,
    warnings: warnings,
    sections: [
      if (game) TalkshowSection(SourceSpan(0, _fl(t0)), 'game'),
      TalkshowSection(talk, 'talk'),
    ],
    talk: talk,
    proposals: _limited(list, r.maxSelected),
    longRanges: [
      if (talk.lengthFl > _fl(40)) ...[
        SourceSpan(talk.startFl, talk.startFl + _fl(15)),
        SourceSpan(talk.startFl + _fl(18), talk.endFl),
      ] else
        talk,
    ],
  );
}

/// Clips without a flag come first, then the longer ones.
List<TalkshowProposal> _limited(List<TalkshowProposal> list, int? limit) {
  final picked = [
    for (final p in list)
      if (p.selected) p,
  ];
  if (limit == null || picked.length <= limit) return list;
  picked.sort((a, b) {
    final byFlag = a.flags.length.compareTo(b.flags.length);
    return byFlag != 0 ? byFlag : b.span.lengthFl.compareTo(a.span.lengthFl);
  });
  final kept = {for (final p in picked.take(limit)) p.id};
  return [
    for (final p in list)
      if (!p.selected || kept.contains(p.id))
        p
      else
        TalkshowProposal(
          id: p.id,
          list: p.list,
          selected: false,
          startFl: p.startFl,
          endFl: p.endFl,
          cuts: p.cuts,
          title: p.title,
          question: p.question,
          flags: p.flags,
          reason: p.reason,
          notSelected: 'limit',
        ),
  ];
}

/// `ac_talkshow_window`.
TalkshowWindow fakeTalkshowWindow(
  FakeTalkshow f,
  int durationFl,
  SourceSpan span,
) {
  final words = _words(f, durationFl, span.startFl, span.endFl);
  const step = _second ~/ 100;
  final db = <double>[];
  var w = 0;
  for (var at = span.startFl; at < span.endFl; at += step) {
    while (w < words.length && words[w].endFl <= at) {
      w++;
    }
    final talking = w < words.length && words[w].startFl <= at;
    final wobble = (at ~/ step * 7919) % 11;
    db.add(talking ? -26.0 + wobble : -58.0 + wobble / 2);
  }
  return TalkshowWindow(
    span: span,
    words: words,
    loudStartFl: span.startFl,
    loudStepFl: step,
    db: db,
    dips: [
      for (var i = 1; i < words.length; i++)
        if (words[i].startFl - words[i - 1].endFl > _fl(0.15))
          (words[i].startFl + words[i - 1].endFl) ~/ 2,
    ],
  );
}

/// `ac_talkshow_overview`.
TalkshowOverview fakeTalkshowOverview(
  FakeTalkshow f,
  int durationFl,
  int count,
) {
  final t0 = _fl(_talkStart(durationFl));
  final items = _itemsOf(f, durationFl);
  final db = <double>[], luma = <double>[];
  for (var i = 0; i < count; i++) {
    final at = durationFl * i ~/ count;
    final s = Flicks.toSeconds(at);
    final talking = items.any(
      (x) => s >= x.start && s < x.start + x.item.end - x.item.at,
    );
    db.add((talking ? -24.0 : -46.0) + (i * 7919) % 9);
    luma.add(at < t0 ? 90 : 12);
  }
  return TalkshowOverview(db: db, luma: luma);
}

/// `talkshow.build` on [doc]. The callbacks are the fake engine's own ways of
/// adding things.
void fakeTalkshowBuild(
  FakeTalkshow f,
  JsonMap doc,
  JsonMap a,
  JsonMap result, {
  required String Function(String prefix) newId,
  required String Function(JsonMap media) addMedia,
  required void Function(String mediaId, int srcInFl, int srcOutFl) addClip,
  required String Function(String content, int startFl, int durationFl)
  addTitle,
}) {
  Never bad(String m, [AcError e = AcError.invalidArgument]) =>
      throw EngineException(e, m);
  final mode = a['mode'] as String?;
  if (f.buildErrors[mode] case final e?) bad('fake_build', e);
  if (!const {'highlight', 'long', 'source'}.contains(mode)) bad('bad_mode');
  JsonMap main() => (doc['tracks']! as List).cast<JsonMap>().firstWhere(
    (t) => t['id'] == 't_main',
  );
  if (a['replace'] == true) {
    main()['items'] = <Object?>[];
    doc
      ..['tracks'] = <Object?>[main()]
      ..['media'] = <Object?>[]
      ..['subclips'] = <Object?>[];
  } else if ((main()['items']! as List).isNotEmpty) {
    bad('project_not_empty', AcError.invalidState);
  }
  f.builds.add(a);
  final highlight = mode == 'highlight';
  (doc['settings']! as JsonMap).addAll({
    'aspect': highlight ? '9:16' : '16:9',
    'canvas': highlight ? [1080, 1920] : [1920, 1080],
  });
  final media = (a['media'] as Map).cast<String, Object?>();
  final probe = (media['probe'] as Map).cast<String, Object?>();
  final total = probe['durationFl']! as int;
  final mediaId = addMedia(media);

  int lineEnd() => [
    for (final c in (main()['items']! as List).cast<Map>())
      (c['startFl']! as int) + (c['srcOutFl']! as int) - (c['srcInFl']! as int),
  ].fold(0, max);
  void place(int s, int e) {
    addClip(mediaId, s, e);
    if (a['crop'] case final Map crop) {
      final last = (main()['items']! as List).cast<Map>().last;
      (last['transform'] as Map?)?['crop'] = {...crop};
    }
  }

  final ids = <String>[];
  final clips = <JsonMap>[];
  var captions = 0;
  if (mode == 'source') {
    place(0, total);
    clips.add({'startFl': 0, 'endFl': total});
  }
  final subtitles = <JsonMap>[];
  for (final item in mode == 'source' ? const <Map>[] : (a['clips']! as List)) {
    final c = (item as Map).cast<String, Object?>();
    final from = lineEnd();
    var at = c['startFl']! as int;
    final end = c['endFl']! as int;
    if (end - at < _second) bad('subclip_too_short');
    final cuts = [
      for (final x in (c['cuts'] as List?) ?? const []) TalkshowCut.fromJson(x),
    ]..sort((x, y) => x.startFl.compareTo(y.startFl));
    void piece(int s, int e) {
      if (e <= s) return;
      s = s ~/ _frame * _frame;
      e = min((e + _frame - 1) ~/ _frame * _frame, total);
      final line = lineEnd();
      place(s, e);
      if (!highlight || a['captions'] != true) return;
      final row = <HeardWord>[];
      void flush() {
        if (row.isEmpty) return;
        int at(int fl) => line + (fl - s).clamp(0, e - s);
        final b = at(row.first.startFl), z = at(row.last.endFl);
        if (z > b) {
          subtitles.add({
            'id': newId('c'),
            'type': 'text',
            'startFl': b,
            'srcInFl': 0,
            'srcOutFl': z - b,
            'text': {
              'preset': TextPresets.karaoke,
              'words': [
                for (final w in row)
                  {
                    'text': w.text,
                    'startFl': at(w.startFl) - b,
                    'endFl': at(w.endFl) - b,
                  },
              ],
            },
            'caption': {'source': 'asr', 'edited': false},
          });
          captions++;
        }
        row.clear();
      }

      for (final w in _words(f, total, s, e)) {
        row.add(w);
        if (row.length == 3) flush();
      }
      flush();
    }

    for (final cut in cuts) {
      piece(at, min(cut.startFl, end));
      at = max(at, cut.endFl);
    }
    piece(at, end);
    final to = lineEnd();
    final title = '${c['title'] ?? ''}'.trim();
    String? titleId;
    if (highlight) {
      if (title.isNotEmpty) titleId = addTitle(title, from, to - from);
      final id = newId('s');
      ids.add(id);
      ((doc['subclips'] ??= <Object?>[]) as List).add({
        'id': id,
        'startFl': from,
        'endFl': to,
        'title': title.isEmpty ? null : title,
        'talkshow': {'sourceStartFl': c['startFl'], 'sourceEndFl': end},
      });
    }
    clips.add({
      'startFl': from,
      'endFl': to,
      'titleClipId': titleId,
      'flags': [if (highlight && title.isEmpty) 'no_title'],
    });
  }
  if (subtitles.isNotEmpty) {
    (doc['tracks']! as List).insert(0, <String, Object?>{
      'id': newId('t'),
      'type': 'subtitle',
      'items': <Object?>[...subtitles],
    });
  }
  result
    ..['subclipIds'] = ids
    ..['clips'] = clips
    ..['captions'] = captions;
}
