// Pure rules of the automatic talkshow (F-063): the day of a live, names,
// merging proposals with what was changed by hand, words at an edge, files.

import 'dart:convert';
import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/fake_talkshow.dart';
import 'package:autocut/features/talkshow/data/session_store.dart';
import 'package:autocut/features/talkshow/domain/heard.dart';
import 'package:autocut/features/talkshow/domain/live_date.dart';
import 'package:autocut/features/talkshow/domain/review.dart';
import 'package:autocut/features/talkshow/domain/session.dart';
import 'package:autocut/features/talkshow/domain/times.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

int _s(num v) => Flicks.fromSeconds(v);

TalkshowProposal _p(
  String id,
  num from,
  num to, {
  ProposalList list = ProposalList.main,
  bool selected = true,
  String title = 'Tiêu đề?',
  List<TalkshowCut> cuts = const [],
  Set<String> flags = const {},
}) => TalkshowProposal(
  id: id,
  list: list,
  selected: selected,
  startFl: _s(from),
  endFl: _s(to),
  cuts: cuts,
  title: title,
  question: null,
  flags: flags,
  reason: list == ProposalList.dropped ? 'game' : null,
  notSelected: null,
);

TalkshowResult _r(List<TalkshowProposal> p, {SourceSpan? talk}) =>
    TalkshowResult(
      durationFl: _s(7200),
      hasSpeech: true,
      warnings: const [],
      sections: const [],
      talk: talk ?? SourceSpan(_s(600), _s(7200)),
      proposals: p,
      longRanges: [
        SourceSpan(_s(600), _s(1000)),
        SourceSpan(_s(1010), _s(7200)),
      ],
    );

void main() {
  group('day of a live', () {
    String? of(String name) {
      final d = LiveDate.fromName(name);
      return d == null ? null : '${d.iso} ${d.time ?? '-'}';
    }

    test('from the file name', () {
      expect(of('20270314_203015.mp4'), '2027-03-14 203015');
      expect(of('live 2027-03-14 20-30-15.mov'), '2027-03-14 203015');
      expect(of('live_03142027.mp4'), '2027-03-14 -');
      expect(of('14.03.2027 toi.mp4'), '2027-03-14 -');
      // 14 is no month, so the other order.
      expect(of('14032027.mp4'), '2027-03-14 -');
      // Both orders are possible: written with separators the day is first.
      expect(of('05-06-2027.mp4'), '2027-06-05 -');
      expect(of('05062027.mp4'), '2027-05-06 -');
      expect(of('tap 12.mp4'), isNull);
      expect(of('20271399.mp4'), isNull);
      expect(of('123456789012.mp4'), isNull);
    });

    test('a recording of iOS and the date of the file, in Vietnam time', () {
      final late = DateTime.utc(2027, 3, 14, 18, 5, 6);
      final rp = 'RPReplay_Final${late.millisecondsSinceEpoch ~/ 1000}.MP4';
      expect(of(rp), '2027-03-15 010506');
      final d = LiveDate.guess('talk.mp4', late);
      expect(
        (d.iso, d.time, d.source),
        ('2027-03-15', '010506', LiveDateSource.file),
      );
    });

    test('typed by hand', () {
      expect(LiveDate.parseTyped('3/14/2027')?.iso, '2027-03-14');
      expect(LiveDate.parseTyped('03142027')?.code, '03142027');
      expect(LiveDate.parseTyped('14/03/2027'), isNull);
      expect(LiveDate.parseTyped('02/30/2027'), isNull);
      expect(LiveDate.parseTyped('hôm qua'), isNull);
    });

    test('lives of one day are told apart by the time', () {
      expect(
        liveLabels(const [
          LiveDate(2027, 3, 14, time: '200000'),
          LiveDate(2027, 3, 15, time: '200000'),
          LiveDate(2027, 3, 14, time: '230000'),
          LiveDate(2027, 3, 14),
          LiveDate(2027, 3, 14, time: '230000'),
        ]),
        [
          '03142027_200000',
          '03152027',
          '03142027_230000',
          '03142027',
          '03142027_230000_2',
        ],
      );
    });

    test('a taken project name gets a number', () {
      expect(freeName('A', {}), 'A');
      expect(freeName('A', {'A', 'A (2)'}), 'A (3)');
    });
  });

  group('changes', () {
    final review = Review.of(
      _r([
        _p('a', 700, 760, cuts: [TalkshowCut(_s(710), _s(720), 'donate')]),
        _p('b', 800, 860, selected: false),
        _p('c', 900, 920, list: ProposalList.dropped, selected: false),
      ]),
    );

    test('the length is without the cuts; too long is flagged', () {
      expect(review['a']!.durationFl, _s(50));
      final long = review.setEdges('a', endFl: _s(1000));
      expect(long['a']!.durationFl, _s(290));
      expect(long['a']!.flags, contains(TalkshowFlags.overLong));
      expect(
        long.resetEdges('a')['a']!.flags,
        isNot(contains(TalkshowFlags.overLong)),
      );
    });

    test('edges never cross; a cut outside of them goes', () {
      final r = review.setEdges('a', startFl: _s(755), endFl: _s(700));
      expect(r['a']!.span.lengthFl, greaterThanOrEqualTo(minReviewClipFl));
      expect(review.setEdges('a', startFl: _s(730))['a']!.cuts, isEmpty);
      final part = review.setEdges('a', startFl: _s(715))['a']!;
      expect(part.cuts.fold(0, (n, c) => n + c.lengthFl), lessThan(_s(6)));
    });

    test('a proposal that was left out comes back selected', () {
      final r = review.restore('c');
      expect(r['c']!.list, ProposalList.main);
      expect(r['c']!.selected, isTrue);
      expect(r.selected.map((c) => c.id), ['a', 'c']);
    });

    test('kept in a file as it was', () {
      final r = review
          .toggle('b')
          .setTitle('a', 'Hai\ndòng', tooLong: true)
          .setTalk(SourceSpan(_s(650), _s(7000)));
      final back = Review.fromJson(jsonDecode(jsonEncode(r.toJson())))!;
      expect(jsonEncode(back.toJson()), jsonEncode(r.toJson()));
      expect(back['a']!.edited, {Edited.title});
      expect(back.longRanges, r.longRanges);
      expect(back.longRanges.first.startFl, _s(650));
    });
  });

  group('rules again (DQ-29)', () {
    final first = Review.of(
      _r([
        _p('a', 700, 760, title: 'Một?'),
        _p('b', 800, 860, title: 'Hai?'),
        _p('c', 900, 960, title: 'Ba?'),
      ]),
    );
    final manual = Review.of(_r([])).clips.toList();

    test('edited fields stay, the others are new', () {
      final edited = first
          .setTitle('a', 'Của tôi')
          .setEdges('b', startFl: _s(805))
          .toggle('c');
      final r = edited.rerun(
        _r([
          _p('a', 702, 765, title: 'Một mới?'),
          _p('b', 790, 870, title: 'Hai mới?'),
          _p('c', 900, 970, title: 'Ba mới?'),
          _p('d', 1100, 1160),
        ]),
        keepEdits: true,
      );
      expect(manual, isEmpty);
      expect(r['a']!.title, 'Của tôi');
      expect(r['a']!.startFl, _s(702));
      expect(r['b']!.startFl, _s(805));
      expect(r['b']!.title, 'Hai mới?');
      expect(r['c']!.selected, isFalse);
      expect(r['c']!.endFl, _s(970));
      expect(r['d']!.selected, isTrue);
    });

    test('found again under another id, or kept as stale', () {
      final edited = first
          .setTitle('a', 'Của tôi')
          .setEdges('b', startFl: _s(805));
      final r = edited.rerun(
        _r([_p('x', 701, 770, title: 'Khác?')]),
        keepEdits: true,
      );
      expect(r['x']!.title, 'Của tôi');
      expect(r['b']!.stale, isTrue);
      expect(r['b']!.startFl, _s(805));
      // Not changed by hand and not proposed any more.
      expect(r['c'], isNull);
    });

    test('replacing drops the changes', () {
      final r = first
          .setTitle('a', 'Của tôi')
          .rerun(_r([_p('a', 700, 760, title: 'Một?')]), keepEdits: false);
      expect(r.clips.single.title, 'Một?');
      expect(r.clips.single.edited, isEmpty);
    });
  });

  group('words at an edge', () {
    HeardWord w(num a, num b, String t) => HeardWord(_s(a), _s(b), t);
    final words = [w(1, 1.3, 'một'), w(1.4, 1.8, 'hai'), w(3, 3.4, 'ba')];

    test('a word that is cut, else the ones around', () {
      expect(edgeWords(words, _s(1.5), start: true).cut?.text, 'hai');
      final e = edgeWords(words, _s(2), start: false);
      expect((e.cut, e.inside?.text, e.outside?.text), (null, 'hai', 'ba'));
      final s = edgeWords(words, _s(2), start: true);
      expect((s.inside?.text, s.outside?.text), ('ba', 'hai'));
    });

    test('an edge moved before a word leaves the one before whole', () {
      final at = endBefore(words, words[2]);
      expect(at, greaterThanOrEqualTo(words[1].endFl));
      expect(at, lessThan(words[2].startFl));
    });
  });

  test('times', () {
    expect(hmsText(_s(3725)), '1:02:05');
    expect(parseHms(hmsMsText(_s(3725.25))), _s(3725.25));
    expect(parseHms('2:05'), _s(125));
    expect(parseHms('x'), isNull);
    expect(parseHms('1:75'), isNull);
  });

  group('crop', () {
    test('a phone recording loses its sides, the rest is whole', () {
      const c = FrameCrop();
      final r = c.rectFor(2796, 1290)!;
      expect((r['w']! as double) * 2796 / 1290, closeTo(16 / 9, 0.001));
      expect(r['x'], closeTo((1 - (r['w']! as double)) / 2, 0.0002));
      expect(c.rectFor(1920, 1080), isNull);
      expect(c.rectFor(1080, 1920), isNull);
      expect(const FrameCrop(left: 0.1, right: 0.9).rectFor(2796, 1290), {
        'x': 0.1,
        'y': 0,
        'w': 0.8,
        'h': 1,
      });
    });
  });

  test('the fake live has every kind of proposal and no score', () {
    final r = fakePropose(FakeTalkshow(), _s(7200), null, const []);
    expect(r.proposals.map((p) => p.list).toSet(), ProposalList.values.toSet());
    expect(jsonEncode(Review.of(r).toJson()), isNot(contains('score')));
  });

  group('files', () {
    TalkshowSession session(SessionStore s) => TalkshowSession(
      id: s.newId(),
      createdAt: DateTime.utc(2027, 3, 14),
      locator: 'D:/Lives/a.mp4',
      probe: {'fingerprint': 'fp', 'durationFl': _s(60)},
      date: const LiveDate(2027, 3, 14),
      review: Review.of(_r([_p('a', 700, 760)])),
      status: SessionStatus.ready,
    );

    test('written, read, the damaged one alone is lost', () {
      final store = SessionStore('${makeTempRoot().path}/talkshow');
      final a = session(store), b = session(store);
      store
        ..save(a)
        ..save(b);
      File('${store.dirOf(b.id)}/session.json').writeAsStringSync('{"ver');
      final (good, bad) = store.load();
      expect(good.map((s) => s.id), [a.id]);
      expect(bad, [b.id]);
      expect(good.single.review!.clips.single.id, 'a');
    });

    test('the version before is used when the last one is damaged', () {
      final store = SessionStore('${makeTempRoot().path}/talkshow');
      final a = session(store);
      store
        ..save(a)
        ..save(a.copyWith(date: const LiveDate(2027, 3, 15)));
      final file = File('${store.dirOf(a.id)}/session.json')
        ..writeAsStringSync('');
      expect(store.load().$1.single.date.day, 14);
      // Saving over a damaged file keeps the good one before it.
      store.save(a.copyWith(date: const LiveDate(2027, 3, 16)));
      file.writeAsStringSync('');
      expect(store.load().$1.single.date.day, 14);
    });

    test('what ran when the app went away can go on', () {
      final store = SessionStore('${makeTempRoot().path}/talkshow');
      for (final s in [SessionStatus.queued, SessionStatus.analyzing]) {
        store.save(session(store).copyWith(status: s));
      }
      expect(store.load().$1.map((s) => s.status).toSet(), {
        SessionStatus.interrupted,
      });
    });
  });
}
