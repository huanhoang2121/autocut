// Records of the team's music list and how two lists are put together
// (F-058 7b-7c, m2-music-regions.md 4). Nothing here touches a file.

import 'dart:convert';

import 'package:autocut/features/music/domain/music_log.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.utc(2026, 12, 25, 12);
DateTime _at(int hour) => DateTime.utc(2026, 12, 5, hour);

const _x = SongRecord(title: 'Bài X', artist: 'Nghệ sĩ', fingerprints: ['fx']);

SongRecord _set(SongRecord r, bool ban, int hour, String who) => r.changed(
  ban ? SongStatus.banned : SongStatus.unbanned,
  now: _at(hour),
  by: who,
  device: 'MAY-$who',
  platform: ban ? 'TikTok' : null,
  claimedAt: ban ? '2026-12-05' : null,
);

List<int> _file(MusicLog log) =>
    log.encode(now: _now, by: 'Lan', device: 'MAY-B');

List<int> _lines(List<Object> lines, {String end = '\n', String head = ''}) =>
    utf8.encode(
      head +
          [
            '{"autocut":"music-log","version":1}',
            for (final l in lines) l is String ? l : jsonEncode(l),
          ].join(end),
    );

String _text(MusicLog log) =>
    utf8.decode(log.encode(now: _now, by: '', device: ''));

(MusicLog, LogSummary) _read(MusicLog mine, List<int> bytes) =>
    mergeLogFile(mine, bytes, now: _now);

void main() {
  group('the newest change wins', () {
    test('banned at 10, lifted elsewhere at 11: lifted here', () {
      final a = _set(_x, true, 10, 'A');
      final (log, sum) = _read(
        MusicLog([a]),
        _file(MusicLog([_set(a, false, 11, 'B')])),
      );
      expect(log.records.single.status, SongStatus.unbanned);
      expect(log.isBanned('fx'), isFalse);
      expect(log.records.single.history.map((h) => h.by), ['A', 'B']);
      expect((sum.added, sum.updated, sum.conflicts), (0, 1, 0));
      expect((sum.newlyBanned.length, sum.newlyUnbanned.length), (0, 1));
    });

    test('lifted at 11, banned again elsewhere at 12: banned here', () {
      final first = _set(_x, true, 9, 'A');
      final b = _set(first, false, 11, 'B');
      final a = _set(first, true, 12, 'A');
      final (log, sum) = _read(MusicLog([b]), _file(MusicLog([a])));
      expect(log.isBanned('fx'), isTrue);
      expect(log.records.single.history, hasLength(3));
      expect((sum.newlyBanned.length, sum.newlyUnbanned.length), (1, 0));
      // The older state does not come back the other way round.
      final (back, sum2) = _read(MusicLog([a]), _file(MusicLog([b])));
      expect(back.isBanned('fx'), isTrue);
      expect(sum2.newlyBanned, isEmpty);
      expect(back.records.single.history, hasLength(3));
    });

    test('the same file twice changes nothing', () {
      final file = _file(
        MusicLog([
          _set(_set(_x, true, 9, 'A'), false, 11, 'B'),
          const SongRecord(title: 'Không nghệ sĩ', fingerprints: ['fy']),
          const SongRecord(title: 'Chỉ có tên'),
        ]),
      );
      final (once, _) = _read(MusicLog.shipped, file);
      final (twice, sum) = _read(once, file);
      expect(_text(twice), _text(once));
      expect(sum.nothingNew, isTrue);
      expect(sum.conflicts, 0);
      expect([...sum.badLines, ...sum.oddTimes], isEmpty);
      expect(sum.newlyBanned, isEmpty);
    });

    test('same second, other status: banned, counted once', () {
      final base = _set(_x, true, 9, 'A');
      final ban = _set(base, true, 11, 'A');
      final lift = _set(base, false, 11, 'B');
      for (final (mine, other) in [(ban, lift), (lift, ban)]) {
        final (log, sum) = _read(MusicLog([mine]), _file(MusicLog([other])));
        expect(log.isBanned('fx'), isTrue);
        expect(sum.conflicts, 1);
        expect(log.records.single.history, hasLength(3));
        expect(_read(log, _file(MusicLog([other]))).$2.conflicts, 0);
      }
    });

    test('the other fields follow the newest; none is lost', () {
      final old = _set(
        _x.copyWith(sourceName: 'cũ', sourceUrl: 'https://example.test/x'),
        true,
        9,
        'A',
      );
      final newer = _set(
        _x.copyWith(sourceName: 'mới', fingerprints: ['fx', 'fz']),
        true,
        10,
        'B',
      );
      final (log, _) = _read(MusicLog([old]), _file(MusicLog([newer])));
      final r = log.records.single;
      expect((r.sourceName, r.sourceUrl), ('mới', 'https://example.test/x'));
      expect(r.fingerprints, ['fx', 'fz']);
    });

    test('an edited source spreads without lifting or renewing a ban', () {
      final lifted = _set(_set(_x, true, 9, 'A'), false, 10, 'A');
      final edited = _set(
        _x,
        true,
        9,
        'A',
      ).copyWith(sourceName: 'web nhạc', editedAt: () => _at(12));
      final (log, _) = _read(MusicLog([lifted]), _file(MusicLog([edited])));
      expect(log.records.single.status, SongStatus.unbanned);
      expect(log.records.single.sourceName, 'web nhạc');
    });

    test('a song that was only added later does not lift a ban', () {
      final (log, sum) = _read(
        MusicLog([_set(_x, true, 9, 'A')]),
        _file(MusicLog([_x.copyWith(changedAt: () => _at(15))])),
      );
      expect(log.isBanned('fx'), isTrue);
      expect(sum.newlyUnbanned, isEmpty);
    });

    test('a change by hand beats a record from the future', () {
      final ahead = _x.changed(
        SongStatus.banned,
        now: DateTime.utc(2030),
        by: 'A',
        device: '',
      );
      final mine = ahead.changed(
        SongStatus.unbanned,
        now: _now,
        by: 'B',
        device: '',
      );
      final (log, _) = _read(MusicLog([mine]), _file(MusicLog([ahead])));
      expect(log.records.single.status, SongStatus.unbanned);
    });
  });

  group('which records are one song', () {
    test('name and artist without accents, case and extra spaces', () {
      final (log, sum) = _read(
        MusicLog([_x]),
        _lines([
          {'title': 'BAI  x ', 'artist': 'nghe si', 'status': 'banned'},
        ]),
      );
      expect(log.records, hasLength(1));
      expect((sum.added, log.isBanned('fx')), (0, true));
    });

    test('the sound, whatever the name', () {
      final (log, _) = _read(
        MusicLog([_x]),
        _lines([
          {
            'title': 'Tên khác',
            'fingerprints': ['fx'],
            'status': 'banned',
          },
        ]),
      );
      expect(log.records, hasLength(1));
      expect(log.isBanned('fx'), isTrue);
    });

    test('a bare title is not enough when the sounds differ', () {
      final (log, _) = _read(
        MusicLog(const [
          SongRecord(title: 'intro', fingerprints: ['f1']),
        ]),
        _lines([
          {
            'title': 'intro',
            'fingerprints': ['f2'],
            'status': 'banned',
          },
        ]),
      );
      expect(log.records, hasLength(2));
      expect((log.isBanned('f1'), log.isBanned('f2')), (false, true));
    });

    test('names of files that hold title and artist', () {
      final log = MusicLog.shipped;
      for (final n in [
        'the_mountain-upbeat-music-1234',
        'Upbeat Music - The_Mountain',
        'alex-morgan-vlog-sunny-travel-diary',
      ]) {
        expect(log.byName(fileName: n)?.banned, isTrue, reason: n);
      }
      expect(log.byName(fileName: 'Upbeat Music'), isNull);
      expect(
        log.byName(
          title: 'upbeat music',
          artist: 'The Mountain',
          fileName: 'x',
        ),
        isNotNull,
      );
      expect(
        log.byName(
          title: 'Upbeat Music',
          artist: 'Người khác',
          fileName: 'upbeat music the mountain',
        ),
        isNull,
      );
    });
  });

  group('the file', () {
    test('is text: a header, then one record a line', () {
      final lines = const LineSplitter().convert(
        utf8.decode(_file(MusicLog.shipped)),
      );
      expect(jsonDecode(lines.first), {
        'autocut': 'music-log',
        'version': 1,
        'exportedAt': '2026-12-25T12:00:00Z',
        'by': 'Lan',
        'device': 'MAY-B',
      });
      expect(lines, hasLength(3));
      final r = jsonDecode(lines[1]) as Map;
      expect(
        (r['changedAt'], r['changedBy'], r['claimedAt']),
        ('2026-12-03T00:00:00Z', 'Mặc định của app', '2026-12-03'),
      );
      expect(
        MusicLog.fileName(DateTime(2026, 12, 25)),
        'autocut-nhac-20261225.txt',
      );
    });

    test('BOM, CRLF, blank lines; bad lines are skipped and numbered', () {
      final bytes = _lines(
        [
          {'title': 'Một', 'status': 'banned'},
          '',
          'không phải JSON',
          '["Hai"]',
          {'artist': 'thiếu tên'},
          {'title': 'Ba', 'status': 'lạ'},
          {'title': 'Bốn', 'changedAt': 'hôm qua'},
          {'title': 'Năm', 'claimedAt': '2026-13-40'},
          {'title': 'Sáu'},
        ],
        end: '\r\n',
        head: '\uFEFF',
      );
      final (log, sum) = _read(MusicLog(), bytes);
      expect(log.records.map((r) => r.title), ['Một', 'Sáu']);
      expect(sum.badLines, [4, 5, 6, 7, 8, 9]);
      expect(sum.added, 2);
    });

    test('not UTF-8, no header, a newer version: refused', () {
      LogFileProblem? problem(List<int> b) {
        try {
          _read(MusicLog.shipped, b);
          return null;
        } on LogFileException catch (e) {
          return e.problem;
        }
      }

      expect(problem([0xFF, 0xFE, 0x41, 0x00]), LogFileProblem.notText);
      expect(problem([]), LogFileProblem.noHeader);
      expect(problem(utf8.encode('Bài hát\n')), LogFileProblem.noHeader);
      expect(problem(utf8.encode('{"title":"a"}')), LogFileProblem.noHeader);
      expect(
        problem(utf8.encode('{"autocut":"music-log","version":2}')),
        LogFileProblem.tooNew,
      );
    });

    test('no time of change: older than everything', () {
      final file = _lines([
        {'title': 'Bài X', 'artist': 'Nghệ sĩ', 'status': 'banned'},
      ]);
      final lifted = _set(_x, false, 1, 'A');
      expect(_read(MusicLog([lifted]), file).$1.isBanned('fx'), isFalse);
      // Not known here yet: taken as it is.
      expect(_read(MusicLog(), file).$1.records.single.banned, isTrue);
    });

    test('a clock more than 24 hours ahead is told, and still merged', () {
      MusicLog later(int hours) => MusicLog([
        _x.changed(
          SongStatus.banned,
          now: _now.add(Duration(hours: hours)),
          by: 'Tuấn',
          device: 'PC',
        ),
      ]);
      final (log, sum) = _read(MusicLog([_x]), _file(later(25)));
      expect(log.isBanned('fx'), isTrue);
      expect(sum.oddTimes.single.title, 'Bài X');
      expect(_read(MusicLog([_x]), _file(later(23))).$2.oddTimes, isEmpty);
    });

    test('fields of a newer app stay as they are', () {
      final (log, _) = _read(
        MusicLog([_set(_x, true, 9, 'A')]),
        _lines([
          {
            'title': 'Bài X',
            'artist': 'Nghệ sĩ',
            'bpm': 120,
            'source': {'name': 's', 'kind': 'web'},
            'history': [
              {
                'at': '2026-12-01T00:00:00Z',
                'status': 'banned',
                'by': 'C',
                'device': '',
                'case': 7,
              },
            ],
          },
        ]),
      );
      final j = jsonDecode(_text(log).split('\n')[1]) as Map;
      expect(j['bpm'], 120);
      expect((j['source'] as Map)['kind'], 'web');
      expect(((j['history'] as List).first as Map)['case'], 7);
      expect(j['status'], 'banned');
    });

    test('1,000 songs with 50 changes each in two seconds', () {
      List<SongRecord> songs(String who) => [
        for (var i = 0; i < 1000; i++)
          SongRecord(
            title: 'Bài số $i',
            artist: 'Nghệ sĩ $i',
            fingerprints: ['f$i'],
            status: SongStatus.banned,
            changedAt: DateTime.utc(2026, 12, 1),
            changedBy: who,
            history: [
              for (var k = 0; k < 50; k++)
                LogChange(
                  at: DateTime.utc(2026, 1, 1, k),
                  by: who,
                  device: 'MAY',
                  status: k.isEven ? SongStatus.banned : SongStatus.unbanned,
                ),
            ],
          ),
      ];
      final mine = MusicLog(songs('A'));
      var wrote = 1 << 30, read = 1 << 30;
      // The best of a few: other work of the machine is not the question.
      for (var n = 0; n < 12 && (wrote >= 2000 || read >= 2000); n++) {
        final watch = Stopwatch()..start();
        final file = _file(MusicLog(songs('B')));
        final w = watch.elapsedMilliseconds;
        final (log, sum) = _read(mine, file);
        final r = watch.elapsedMilliseconds - w;
        expect(sum.updated, 1000);
        expect(log.records.first.history.length, greaterThanOrEqualTo(100));
        if (w < wrote) wrote = w;
        if (r < read) read = r;
      }
      expect(wrote, lessThan(2000));
      expect(read, lessThan(2000));
    });
  });
}
