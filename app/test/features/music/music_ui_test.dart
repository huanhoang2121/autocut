// Background music (F-018) and "Nhạc của tôi" (F-058) on the fake engine.

import 'dart:async';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/features/editor/application/inspector_ui.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/music/domain/music_log.dart';
import 'package:autocut/features/music/domain/song.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio_harness.dart';

void main() {
  test('library lists: filters, search without accents, recent first', () {
    Song s(String t, {int used = 0, bool fav = false}) => Song(
      id: t,
      file: '$t.mp3',
      title: t,
      fingerprint: 'f$t',
      durationFl: 1,
      usedAt: used,
      favorite: fav,
    );
    final lib = MusicLibrary(
      songs: [s('Mưa đêm', used: 1), s('Nắng', used: 5, fav: true), s('Gió')],
      log: MusicLog(const [
        SongRecord(
          title: 'Gió',
          fingerprints: ['fGió'],
          status: SongStatus.banned,
        ),
      ]),
    );
    List<String> names(SongFilter f, [String q = '']) => [
      for (final x in lib.list(f, q)) x.title,
    ];
    expect(names(SongFilter.all), ['Mưa đêm', 'Nắng']);
    expect(names(SongFilter.recent), ['Nắng', 'Mưa đêm']);
    expect(names(SongFilter.favorites), ['Nắng']);
    expect((lib.count, lib.freeTitle('Nắng')), (2, 'Nắng (2)'));
    expect(names(SongFilter.all, 'mua dem'), ['Mưa đêm']);
    final back = Song.fromJson(s('Nắng', used: 5, fav: true).toJson());
    expect((back.title, back.usedAt, back.favorite), ('Nắng', 5, true));
  });

  testWidgets('one song: added in one step, hint, levels, undo', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    await r.addSongs({'Nhạc nền': 600}, notice: true);
    await r.tap('rail-music');
    expect(r.key('music-copyright'), findsOneWidget);
    await r.tap('music-copyright-ok');
    expect(r.key('music-copyright'), findsNothing);

    final depth = await r.depth();
    r.ctrl.setPlayhead(0);
    await r.tap('song-Nhạc nền');
    await r.tap('music-add');
    expect(await r.depth(), depth + 1);
    final c = r.audio.single;
    expect(c.isMusic, isTrue);
    expect((c.startFl, c.endFl), (0, r.end));
    expect((c.fadeInFl, c.fadeOutFl), (sec(0.6), sec(3.5)));
    expect(c.volume, 1);
    expect(r.state.selection, {c.id});
    expect(r.key('music-voice-hint'), findsOneWidget);

    await r.tap('music-level-voice');
    expect(r.clip(c.id).volume, closeTo(0.2, 1e-9));
    expect(r.key('music-voice-hint'), findsNothing);

    for (var i = 0; i < 2; i++) {
      unawaited(r.ctrl.undo());
      await tester.pumpAndSettle();
    }
    expect(r.audio, isEmpty);
    expect(r.state.media.where((m) => m.locator.contains('music')), isEmpty);
    await r.close();
  });

  testWidgets('three songs in the order picked; what does not fit is told', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    final part = Flicks.toSeconds(r.end) * 0.6;
    await r.addSongs({'A': part, 'B': part, 'C': part});
    await r.tap('rail-music');
    await r.tap('song-pick-B');
    await r.tap('song-pick-A');
    await r.tap('song-pick-C');
    expect(find.text('Thêm 3 bài nối tiếp'), findsOneWidget);
    r.ctrl.setPlayhead(0);
    await r.tap('music-add');
    await r.run(1);
    expect([for (final c in r.audio) c.name], ['B.mp3', 'A.mp3']);
    expect(r.audio[1].startFl, r.audio[0].endFl);
    expect(r.audio[1].endFl, r.end);
    expect(
      find.text('Đã thêm 2 bài, bỏ qua 1 bài vì đã hết video'),
      findsOneWidget,
    );
    // Undo from the message.
    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(r.audio, isEmpty);
    await r.close();
  });

  testWidgets('fit to the end, longer and shorter, replace', (tester) async {
    final r = await Rig.open(tester);
    await r.addSongs({'Dài': 600, 'Ngắn': 2});
    await r.tap('rail-music');
    r.ctrl.setPlayhead(0);
    await r.tap('song-Dài');
    await r.tap('music-add');
    final id = r.audio.single.id;
    final fit = r.key('music-fit');
    bool enabled() => tester.widget<OutlinedButton>(fit).enabled;
    expect(enabled(), isFalse);

    // The video gets shorter.
    final last = r.state.timeline.trackById('t_main')!.clips.last;
    unawaited(
      r.ctrl.execute({
        'cmd': 'clip.delete',
        'clipIds': [last.id],
      }),
    );
    await tester.pumpAndSettle();
    expect(r.key('music-longer'), findsOneWidget);
    expect(enabled(), isTrue);
    await r.tap('music-fit');
    expect(r.clip(id).endFl, r.end);
    expect(r.key('music-longer'), findsNothing);

    await r.tap('music-replace');
    expect(r.key('music-replacing'), findsOneWidget);
    final depth = await r.depth();
    await r.tap('song-Ngắn');
    await r.tap('music-add');
    expect(await r.depth(), depth + 1);
    expect(r.audio.single.id, id);
    expect(r.clip(id).name, 'Ngắn.mp3');
    expect(r.clip(id).durationFl, sec(2));
    expect(r.key('music-replacing'), findsNothing);
    expect(r.key('music-shorter'), findsOneWidget);
    await r.tap('music-fit');
    expect(find.textContaining('Đã kéo hết bài, còn thiếu'), findsOneWidget);
    await r.close();
  });

  testWidgets('banned songs: refused, flagged, lifted; list edits', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    await r.addSongs({'Cấm': 5, 'Được': 5});
    await r.tap('rail-music');
    r.ctrl.setPlayhead(0);
    await r.tap('song-Cấm');
    await r.tap('music-add');
    expect(r.audio, hasLength(1));

    await r.tap('song-more-Cấm');
    await tester.tap(r.key('song-menu-ban'));
    await tester.pumpAndSettle();
    await r.tap('platform-TikTok');
    await r.tap('status-confirm');
    expect(r.key('song-Cấm'), findsNothing);
    final banned = r.log.byFingerprint('song:Cấm')!;
    expect((banned.status, banned.platform), (SongStatus.banned, 'TikTok'));
    expect((banned.changedBy, banned.device), ('thu.nghiem', 'MAY-THU'));
    // The clip already in the project is flagged, and so is the project.
    expect(r.key('music-banned'), findsOneWidget);
    expect(find.text('Dự án dùng nhạc đã bị khiếu nại: Cấm'), findsOneWidget);
    // Neither a new import nor an edit brings it back.
    r.picker.next = ['/in/Cấm.mp3'];
    await tester.tap(r.key('music-import'));
    await r.run(1);
    await tester.pumpAndSettle();
    // The same sound: no "Vẫn thêm".
    expect(r.key('banned-song'), findsOneWidget);
    expect(r.key('banned-add'), findsNothing);
    await r.tap('banned-skip');
    expect(find.text('“Cấm” đang bị cấm dùng. Chưa nhập.'), findsOneWidget);

    // Lifted where the notice leads to; the warnings go at once.
    await r.tap('banned-show');
    expect(r.key('music-log'), findsOneWidget);
    await r.tap('record-unban');
    expect(
      find.text(
        'Gỡ cấm sẽ áp dụng cho cả team khi các máy nhập file/đồng bộ. '
        'Bài này đã từng bị khiếu nại.',
      ),
      findsOneWidget,
    );
    expect(r.key('status-name'), findsNothing, reason: 'confirmed before');
    await r.tap('status-confirm');
    expect(find.byKey(const ValueKey('history-entry')), findsNWidgets(2));
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(r.key('music-banned'), findsNothing);
    expect(r.key('banned-notice'), findsNothing);
    // The file does not come back by itself; added again, it is the same
    // record.
    expect(r.key('song-Cấm'), findsNothing);
    await tester.tap(r.key('music-import'));
    await r.run(1);
    await tester.pumpAndSettle();
    expect(r.key('song-Cấm'), findsOneWidget);
    expect(r.log.byFingerprint('song:Cấm')!.history, hasLength(2));

    await r.tap('song-more-Được');
    await tester.tap(r.key('song-menu-rename'));
    await tester.pumpAndSettle();
    await tester.enterText(r.key('song-name'), 'Tên mới');
    await r.tap('song-name-save');
    expect(r.key('song-Tên mới'), findsOneWidget);
    await r.tap('song-more-Tên mới');
    await tester.tap(r.key('song-menu-delete'));
    await tester.pumpAndSettle();
    await r.tap('song-confirm');
    expect(r.key('song-Tên mới'), findsNothing);

    await tester.enterText(r.key('music-search'), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Không có bài nào tên “zzz”'), findsOneWidget);
    await r.tap('music-search-clear');
    expect(r.key('song-Cấm'), findsOneWidget);
    await r.close();
  });

  testWidgets('export warns about a banned song', (tester) async {
    final r = await Rig.open(tester);
    await r.addSongs({'Cấm': 5});
    await r.tap('rail-music');
    await r.tap('song-Cấm');
    await r.tap('music-add');
    r.library.setBanned(r.songs.single, banned: true);
    await tester.pumpAndSettle();
    expect(r.key('banned-notice'), findsOneWidget);
    await r.press('editor-export');
    await r.run(1);
    expect(r.key('preflight-banned-music'), findsOneWidget);
    await r.close();
  });

  testWidgets('import: songs, a video, a protected file, a copy', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    r.engine
      ..registerMedia('/in/ok.mp3', {'fingerprint': 'ok', 'video': null})
      ..registerMedia('/in/again.mp3', {'fingerprint': 'ok', 'video': null})
      ..registerMediaError('/in/drm.m4a', AcError.drmProtected);
    await r.tap('rail-music');
    await r.tap('music-copyright-ok');
    expect(r.key('music-empty-import'), findsOneWidget);
    r.picker.next = ['/in/ok.mp3', '/in/again.mp3', '/in/v.mp4', '/in/drm.m4a'];
    await tester.tap(r.key('music-import'));
    await r.run(2);
    await tester.pumpAndSettle();
    expect([for (final s in r.songs) s.title], ['ok']);
    final told = tester
        .widget<Text>(find.textContaining('Đã nhập 1 bài'))
        .data!;
    expect(told, contains('1 bài đã có sẵn'));
    expect(told, contains('v.mp4: Đây là video'));
    expect(told, contains('drm.m4a: Tệp được bảo vệ'));
    await r.close();
  });

  testWidgets('keys: Shift+M, arrows, Space, X, Enter; one sound at a time', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    await r.addSongs({'Một': 5, 'Hai': 5});
    r.ctrl.setPlayhead(0);
    await r.shift(LogicalKeyboardKey.keyM);
    await tester.pumpAndSettle();
    expect(r.ui.leftPanel, LeftPanel.music);
    expect(
      tester.widget<TextField>(r.key('music-search')).focusNode!.hasFocus,
      isTrue,
    );
    Future<void> press(LogicalKeyboardKey k) async {
      await tester.sendKeyEvent(k);
      await tester.pump(const Duration(milliseconds: 50));
    }

    await press(LogicalKeyboardKey.arrowDown); // into the list
    await press(LogicalKeyboardKey.space);
    expect(r.engine.audition, contains(r.songs.first.id));
    await press(LogicalKeyboardKey.arrowDown);
    await press(LogicalKeyboardKey.space);
    expect(r.engine.audition, contains(r.songs[1].id));
    await press(LogicalKeyboardKey.space);
    expect(r.engine.audition, isNull);

    await press(LogicalKeyboardKey.keyX);
    expect(find.text('Thêm tại playhead'), findsOneWidget);
    await press(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(r.audio, hasLength(1));
    await r.close();
  });

  testWidgets('closing the panel stops the song', (tester) async {
    final r = await Rig.open(tester);
    await r.addSongs({'Một': 5});
    await r.tap('rail-music');
    await r.press('song-play-Một');
    expect(r.engine.audition, isNotNull);
    await r.press('rail-captions');
    await tester.pump(const Duration(milliseconds: 100));
    expect(r.engine.audition, isNull);
    await r.close();
  });

  testWidgets('dragged onto the timeline; roles', (tester) async {
    final r = await Rig.open(tester);
    await r.addSongs({'Kéo': 3});
    await r.tap('rail-music');
    final canvas = tester.getRect(r.key('timeline-canvas'));
    final g = await tester.startGesture(
      tester.getCenter(find.text('Kéo')),
      kind: PointerDeviceKind.mouse,
    );
    await g.moveBy(const Offset(20, 20));
    await tester.pump();
    await g.moveTo(canvas.topLeft + const Offset(120, 60));
    await tester.pump();
    await g.up();
    await r.run(0.5);
    await tester.pumpAndSettle();
    final c = r.audio.single;
    expect(c.isMusic, isTrue);
    expect(c.startFl, greaterThan(0));

    await r.tap('audio-role');
    await tester.tap(r.key('audio-role-voice'));
    await tester.pumpAndSettle();
    expect(r.clip(c.id).role, AudioRole.voice);
    expect(r.key('music-levels'), findsNothing);
    await r.close();
  });

  testWidgets('phone: sheet, add, Audio tab with the hint', (tester) async {
    final r = await Rig.open(tester, phone: true);
    await r.addSongs({'Một': 600});
    r.ctrl.setPlayhead(0);
    await r.tap('mobile-music');
    expect(r.key('music-panel'), findsOneWidget);
    expect(tester.getSize(r.key('song-Một')).height, 52);
    expect(tester.getSize(r.key('song-play-Một')).height, 44);
    await r.tap('song-Một');
    await r.tap('music-add');
    expect(r.key('music-panel'), findsNothing);
    expect(r.audio.single.endFl, r.end);
    expect(r.key('music-voice-hint'), findsOneWidget);
    await r.tap('music-replace');
    expect(r.key('music-replacing'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await r.close();
  });
}
