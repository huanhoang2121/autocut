// "Nhạc bị cấm & nhật ký nguồn" (F-058 6-7): list, detail, ban and lift,
// files of the team, and what is kept on disk.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/platform/app_paths.dart';
import 'package:autocut/features/music/application/music_library.dart';
import 'package:autocut/features/music/application/music_log_io.dart';
import 'package:autocut/features/music/domain/music_log.dart';
import 'package:autocut/features/music/domain/song.dart';
import 'package:autocut_control/autocut_control.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../audio_harness.dart';
import '../../helpers.dart';

({String name, Uint8List bytes}) _file(List<SongRecord> records) => (
  name: 'autocut-nhac-20261205.txt',
  bytes: MusicLog(records)
      .encode(now: DateTime.now(), by: 'Lan', device: 'MAY-LAN'),
);

SongRecord _ban(String title, String print, {bool ban = true}) =>
    SongRecord(title: title, fingerprints: [print]).changed(
      ban ? SongStatus.banned : SongStatus.unbanned,
      now: DateTime.now().add(const Duration(minutes: 1)),
      by: 'Lan',
      device: 'MAY-LAN',
      platform: ban ? 'YouTube' : null,
      claimedAt: ban ? '2026-12-05' : null,
    );

void main() {
  group('on disk', () {
    late Directory root;
    late AppPaths paths;
    File at(String name) => File(p.join(paths.appDataDir, 'music', name));

    ProviderContainer open() {
      final c = ProviderContainer(
        overrides: [
          ...tempAppOverrides(root),
          engineProvider.overrideWith((ref) async => FakeEngine()),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    setUp(() {
      root = makeTempRoot();
      paths = AppPaths(
        appDataDir: '${root.path}/Autocut',
        cacheDir: '${root.path}/Autocut/Cache',
      );
    });

    Map<String, Object?> old({Object? bans}) => {
      'songs': [
        for (final (id, title) in [('a', 'Gió'), ('b', 'Nắng')])
          {
            'id': id,
            'file': '$title.mp3',
            'title': title,
            'fingerprint': 'f$id',
            'durationFl': 5,
            'addedAt': 1764900000000,
          },
      ],
      'bans': ?bans,
      'noticeSeen': true,
      'kept': ['old1'],
    };

    test('bans of the older app become records; nothing is lost', () async {
      at('library.json')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          jsonEncode(
            old(
              bans: {
                'fa': {
                  'name': 'Gió',
                  'banned': true,
                  'changedAt': 1764990000000,
                },
                'gone': {'name': 'Đã xoá', 'banned': true, 'changedAt': 5000},
                'fb': {'name': 'Nắng', 'banned': false, 'changedAt': 9000},
              },
            ),
          ),
        );
      final c = open();
      final lib = await c.read(musicLibraryProvider.future);
      expect(lib.songs, hasLength(2));
      expect((lib.isBanned('fa'), lib.isBanned('gone')), (true, true));
      expect(lib.log.byFingerprint('fb')!.status, SongStatus.unbanned);
      expect(lib.log.byFingerprint('gone')!.title, 'Đã xoá');
      final gio = lib.log.byFingerprint('fa')!;
      expect(gio.changedAt, DateTime.utc(2025, 12, 6, 3));
      expect(gio.history, hasLength(1));
      // The two shipped ones came along.
      expect(lib.log.records.where((r) => r.banned), hasLength(4));
      expect(lib.count, 1);

      // Written down, and the same after the next start.
      final text = at('log.txt').readAsStringSync();
      c.read(musicLibraryProvider.notifier).toggleFavorite('b');
      final j = jsonDecode(at('library.json').readAsStringSync()) as Map;
      expect(j.containsKey('bans'), isFalse);
      expect(j['kept'], ['old1']);
      final again = await open().read(musicLibraryProvider.future);
      expect(again.log.records, hasLength(lib.log.records.length));
      expect(at('log.txt').readAsStringSync(), text);
      expect(again.byId('b')!.favorite, isTrue);
    });

    test('while the list cannot be written, the old bans stay', () async {
      at('library.json')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          jsonEncode(
            old(
              bans: {
                'fa': {'name': 'Gió', 'banned': true, 'changedAt': 9000},
              },
            ),
          ),
        );
      // A folder in its place.
      Directory(at('log.txt').path).createSync();
      final c = open();
      expect(
        (await c.read(musicLibraryProvider.future)).isBanned('fa'),
        isTrue,
      );
      c.read(musicLibraryProvider.notifier).toggleFavorite('b');
      final j = jsonDecode(at('library.json').readAsStringSync()) as Map;
      expect((j['bans'] as Map).keys, ['fa']);
    });

    test(
      'a damaged list is kept aside; a bad line does not cost the rest',
      () async {
        at('log.txt')
          ..createSync(recursive: true)
          ..writeAsBytesSync([0xFF, 0xFE, 0]);
        final lib = await open().read(musicLibraryProvider.future);
        expect(lib.log.records, hasLength(2));
        expect(at('log.txt.damaged').existsSync(), isTrue);

        at('log.txt').writeAsStringSync('hỏng\n', mode: FileMode.append);
        final c = open();
        expect(
          (await c.read(musicLibraryProvider.future)).log.records,
          hasLength(2),
        );
      },
    );

    test('a refused file changes nothing; a good one is saved', () async {
      final c = open();
      final lib = await c.read(musicLibraryProvider.future);
      final library = c.read(musicLibraryProvider.notifier);
      final before = at('log.txt').readAsStringSync();
      await expectLater(
        library.importLog(Uint8List.fromList([0xFF, 0x00])),
        throwsA(isA<LogFileException>()),
      );
      expect(at('log.txt').readAsStringSync(), before);
      expect(c.read(musicLibraryProvider).requireValue.log, same(lib.log));

      final sum = await library.importLog(_file([_ban('Mới', 'new')]).bytes);
      expect((sum.added, sum.newlyBanned.length), (1, 1));
      expect(
        (await open().read(musicLibraryProvider.future)).isBanned('new'),
        isTrue,
      );
      final who = await c.read(musicIdentityProvider.future);
      expect((who.importedFrom, who.confirmed), ('Lan', false));
    });
  });

  test('the AI channel neither extracts nor touches the list', () {
    final names = [for (final t in controlTools) t.name];
    expect(names, isNotEmpty);
    expect(
      names.where(
        (n) => RegExp(r'extract|ban|music.*(import|export)|log').hasMatch(n),
      ),
      isEmpty,
    );
  });

  testWidgets('import from the screen: summary, filters, search, again', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    await r.addSongs({'Nhạc A': 5, 'Nhạc B': 5});
    await r.tap('rail-music');
    expect(tester.widget<Text>(r.key('music-total')).data, startsWith('2 bài'));
    await r.tap('song-Nhạc A');
    await r.tap('music-add');
    await r.tap('music-tab-log');
    expect(r.key('log-Upbeat Music'), findsOneWidget);
    await r.tap('log-open-full');
    expect(find.text('Chưa nhập tệp nào của team.'), findsOneWidget);
    expect(find.textContaining('thu.nghiem (chưa xác nhận)'), findsOneWidget);

    r.io.next = _file([_ban('Nhạc A', 'song:Nhạc A'), _ban('Lạ', 'x')]);
    await r.tap('log-import');
    String sum(String k) => tester.widget<Text>(r.key('sum-$k')).data!;
    expect((sum('added'), sum('updated'), sum('banned')), ('1', '1', '2'));
    await r.tap('log-summary-done');
    expect(find.textContaining('(từ tệp của Lan)'), findsOneWidget);

    await r.tap('log-import');
    expect(find.text('Không có thay đổi mới'), findsOneWidget);
    expect((sum('added'), sum('updated'), sum('banned')), ('0', '0', '0'));
    await r.tap('log-summary-done');

    await r.tap('log-filter-banned');
    expect(r.key('log-Nhạc A'), findsOneWidget);
    expect(r.key('log-Nhạc B'), findsNothing);
    await tester.enterText(r.key('log-search'), 'nhac a');
    await tester.pumpAndSettle();
    expect(r.key('log-Upbeat Music'), findsNothing);
    expect(r.key('log-Nhạc A'), findsOneWidget);
    await tester.enterText(r.key('log-search'), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Không có bài khớp'), findsOneWidget);

    r.io.next = (name: 'x.txt', bytes: Uint8List.fromList([0xFF, 0xFE]));
    await r.tap('log-import');
    expect(r.key('log-error'), findsOneWidget);
    await r.tap('log-summary-done');

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    // Banned by the file: hidden, warned about; its file stays.
    expect(r.key('banned-notice'), findsOneWidget);
    await r.tap('music-tab-mine');
    expect(r.key('song-Nhạc A'), findsNothing);
    expect(r.songs, hasLength(2));
    // Replace from the notice.
    await r.tap('banned-replace');
    expect(r.key('music-replacing'), findsOneWidget);
    await r.tap('song-Nhạc B');
    await r.tap('music-add');
    expect(r.key('banned-notice'), findsNothing);
    await r.close();
  });

  testWidgets('lift a shipped ban: name asked once, cancel keeps nothing', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    await r.addSongs({});
    r.io.projects = [(folder: r.folder, name: 'Vlog thử')];
    await r.tap('rail-music');
    await r.tap('music-tab-log');
    await r.tap('log-Upbeat Music');
    expect(find.text('Facebook · 03/12/2026'), findsWidgets);
    expect(find.text('03/12/2026 07:00:00'), findsOneWidget);
    expect(find.textContaining('Mặc định của app'), findsWidgets);

    await r.tap('record-unban');
    final field = r.key('status-name');
    expect(tester.widget<TextField>(field).controller!.text, 'thu.nghiem');
    await tester.enterText(field, 'Minh');
    await tester.tap(find.text('Huỷ'));
    await tester.pumpAndSettle();
    expect((await r.c.read(musicIdentityProvider.future)).confirmed, isFalse);

    await r.tap('record-unban');
    await tester.enterText(field, '  ');
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(r.key('status-confirm')).enabled,
      isFalse,
    );
    await tester.enterText(field, 'Minh');
    await tester.enterText(r.key('status-reason'), 'Kháng nghị thành công');
    await tester.pumpAndSettle();
    await r.tap('status-confirm');
    expect(find.text('Đã gỡ cấm “Upbeat Music”'), findsOneWidget);
    final rec = r.log.records.firstWhere((x) => x.title == 'Upbeat Music');
    expect((rec.status, rec.changedBy), (SongStatus.unbanned, 'Minh'));
    expect(rec.history.last.reason, 'Kháng nghị thành công');
    expect(rec.history, hasLength(2));

    // The message offers the file for the team.
    await tester.tap(find.byType(SnackBarAction));
    await tester.pumpAndSettle();
    final saved = r.io.saved!;
    expect(saved.name, matches(r'^autocut-nhac-\d{8}\.txt$'));
    expect(utf8.decode(saved.bytes), contains('"by":"Minh"'));

    // Banned again: the name is not asked any more.
    await r.tap('record-ban');
    expect(field, findsNothing);
    expect(find.textContaining('Minh · MAY-THU'), findsWidgets);
    await r.tap('status-confirm');
    expect(r.key('history-entry'), findsNWidgets(3));

    await r.tap('record-edit');
    await tester.enterText(r.key('text-0'), 'web nhạc');
    await tester.enterText(r.key('text-1'), 'https://example.test/bai');
    await tester.enterText(r.key('text-2'), 'đang chờ');
    await r.tap('texts-save');
    final edited = r.log.records.firstWhere((x) => x.title == 'Upbeat Music');
    expect((edited.sourceName, edited.note), ('web nhạc', 'đang chờ'));
    expect(edited.banned, isTrue);
    expect(edited.history, hasLength(3));

    await r.tap('log-identity');
    await tester.enterText(r.key('text-1'), 'MAY-MOI');
    await r.tap('texts-save');
    expect(find.text('Bạn: Minh · MAY-MOI'), findsOneWidget);
    await r.close();
  });

  testWidgets('same name as a banned song: not added unless asked for', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    await r.addSongs({});
    await r.tap('rail-music');
    const file = '/in/alex-morgan-vlog-sunny-travel-diary.mp3';
    r.engine.registerMedia(file, {'fingerprint': 'other', 'video': null});
    r.picker.next = [file];
    Future<void> import() async {
      await tester.tap(r.key('music-import'));
      await r.run(1);
      await tester.pumpAndSettle();
    }

    await import();
    await r.tap('banned-skip');
    expect(r.songs, isEmpty);
    await import();
    await tester.tap(r.key('banned-add'));
    await r.run(1);
    await tester.pumpAndSettle();
    expect(r.songs.single.keptApart, isTrue);
    expect(r.log.isBanned('other'), isFalse);
    await r.close();
  });

  testWidgets('my music: licence, source, order, filters', (tester) async {
    final r = await Rig.open(tester);
    await r.addSongs({'B': 9, 'A': 20, 'C': 3});
    await r.tap('rail-music');
    Future<void> menu(String song, String item) async {
      await r.tap('song-more-$song');
      await tester.tap(r.key('song-menu-$item'));
      await tester.pumpAndSettle();
    }

    await menu('A', 'license');
    await tester.enterText(r.key('text-0'), 'đã mua');
    await r.tap('texts-save');
    expect(find.byTooltip('đã mua'), findsOneWidget);
    await menu('A', 'source');
    await tester.enterText(r.key('text-0'), 'kho mở');
    await r.tap('texts-save');
    expect(r.log.byFingerprint('song:A')!.sourceName, 'kho mở');

    List<String> order() {
      final y = {
        for (final s in ['A', 'B', 'C'])
          s: tester.getTopLeft(r.key('song-$s')).dy,
      };
      return y.keys.toList()..sort((a, b) => y[a]!.compareTo(y[b]!));
    }

    expect(order(), ['C', 'A', 'B']);
    await r.tap('music-sort');
    await r.tap('music-sort-title');
    expect(order(), ['A', 'B', 'C']);
    await r.tap('music-sort');
    await r.tap('music-sort-duration');
    expect(order(), ['C', 'B', 'A']);
    await r.tap('music-filter-clips');
    expect(r.key('song-A'), findsNothing);
    await r.tap('music-filter-files');
    expect(r.key('song-A'), findsOneWidget);
    expect(Song.fromJson(r.songs[1].toJson()).license, 'đã mua');
    await r.close();
  });

  testWidgets('600-1023 wide: no source column, detail opens and closes', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    await r.addSongs({});
    await r.tap('rail-music');
    await r.tap('music-tab-log');
    await r.tap('log-open-full');
    expect(tester.getSize(r.key('log-detail')).width, 420);
    expect(find.text('Trên máy'), findsOneWidget);
    tester.view.physicalSize = const Size(900, 700);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(r.key('log-detail'), findsNothing);
    await r.tap('log-Upbeat Music');
    expect(tester.getSize(r.key('log-detail')).width, 360);
    expect(tester.takeException(), isNull);
    await r.tap('record-close');
    expect(r.key('log-detail'), findsNothing);
    await r.close();
  });

  testWidgets('phone 390x844: list, page, lift with an unknown account', (
    tester,
  ) async {
    final r = await Rig.open(tester, phone: true);
    r.io.account = '';
    await r.addSongs({'Một': 5});
    await r.tap('mobile-music');
    await r.tap('music-tab-log');
    await r.tap('log-open-full');
    expect(tester.takeException(), isNull);
    expect(tester.getSize(r.key('log-Upbeat Music')).height, 60);
    expect(
      tester.getSize(r.key('log-import')).height,
      greaterThanOrEqualTo(44),
    );
    await r.tap('log-Upbeat Music');
    expect(r.key('log-page'), findsOneWidget);
    expect(tester.getSize(r.key('record-unban')).height, 48);
    await r.tap('record-unban');
    expect(find.text('Cần nhập tên một lần, 1–50 ký tự'), findsOneWidget);
    await tester.enterText(r.key('status-name'), 'Lan');
    await tester.pumpAndSettle();
    await r.tap('status-confirm');
    expect(r.key('record-ban'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await r.tap('log-more');
    expect(r.key('log-identity'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await r.close();
  });
}
