// "Trích nhạc từ clip" (F-058 1) on the fake engine.

import 'dart:async';
import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/features/music/application/music_library.dart';
import 'package:autocut/features/music/domain/song.dart';
import 'package:autocut/features/music/presentation/extract_waveform.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../audio_harness.dart';

extension on Rig {
  String text(String k) => tester.widget<TextField>(key(k)).controller!.text;

  bool enabled(String k) => tester.widget<ButtonStyleButton>(key(k)).enabled;

  Future<void> enter(String k, String v) async {
    await tester.enterText(key(k), v);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  /// The dialog from the panel, on a video file of [seconds].
  Future<void> openOn(String locator, {num seconds = 90}) async {
    engine.registerMedia(locator, {
      'durationFl': sec(seconds),
      'fingerprint': 'v:$locator',
    });
    picker.next = [locator];
    await tap('music-extract');
    await tap('extract-from-file');
    await run(0.5);
    await tester.pumpAndSettle();
  }
}

void main() {
  test('times of day are read back', () {
    expect(clockMs(65010), '01:05.010');
    expect(clockMs(3725000), '1:02:05.000');
    expect(parseClock('01:05.010'), 65010);
    expect(parseClock('1:02:05'), 3725000);
    expect(parseClock('7,5'), 7500);
    for (final bad in ['', 'abc', '1:75', '-3', '1:2:3:4', 'NaN']) {
      expect(parseClock(bad), isNull, reason: bad);
    }
  });

  testWidgets('from a file: part, fades, name, into the project', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    await r.addSongs({});
    await r.tap('rail-music');
    r.ctrl.setPlayhead(0);
    await r.openOn('/in/concert.mp4');
    expect(r.text('extract-name'), 'concert.mp4 00:00–01:30');
    await r.enter('extract-in', '00:15');
    await r.enter('extract-out', '01:05.004');
    expect(r.text('extract-out'), '01:05.000');
    expect(r.text('extract-name'), 'concert.mp4 00:15–01:05');
    // 10 ms with the arrows.
    await tester.tap(r.key('extract-in'));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(r.text('extract-in'), '00:15.010');
    await r.enter('extract-in', '15');
    await r.enter('extract-in', 'x');
    expect(find.textContaining('Nhập dạng phút:giây'), findsOneWidget);
    await r.enter('extract-in', '15');

    tester.widget<Slider>(r.key('extract-fade-out')).onChanged!(1200);
    await tester.pumpAndSettle();
    await r.press('extract-use');
    await r.run(0.8);
    expect(r.key('extract-progress'), findsOneWidget);
    await r.run(4);
    await tester.pumpAndSettle();
    expect(r.key('extract-name'), findsNothing);

    final x = r.engine.lastExtract!;
    expect((x.startFl, x.endFl), (sec(15), sec(65)));
    expect((x.fadeInFl, x.fadeOutFl), (0, sec(1.2)));
    expect(p.extension(x.outPath), '');
    final s = r.songs.single;
    expect((s.title, s.origin), ('concert.mp4 00:15–01:05', SongOrigin.clip));
    expect(s.durationFl, sec(50));
    expect(File(r.library.pathOf(s)).existsSync(), isTrue);
    expect(
      r.log.byFingerprint(s.fingerprint)!.sourceName,
      'Trích từ clip: concert.mp4',
    );
    expect(r.audio.single.isMusic, isTrue);
    expect(r.audio.single.locator, r.library.pathOf(s));
    await r.close();
  });

  testWidgets('from the clip menu: the used part; same name gets a number', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    await r.addSongs({});
    final clip = r.state.timeline
        .trackById('t_main')!
        .clips
        .firstWhere((c) => c.hasAudio);
    unawaited(
      r.ctrl.execute({
        'cmd': 'clip.trim',
        'clipId': clip.id,
        'edge': 'start',
        'deltaFl': sec(0.5),
      }),
    );
    await tester.pumpAndSettle();
    final now = r.clip(clip.id);
    Future<void> open() async {
      final box = tester.getRect(r.key('timeline-canvas'));
      // Look for the clip under the pointer from the left.
      for (var y = box.top + 30; y < box.bottom; y += 14) {
        await tester.tapAt(
          Offset(box.left + 130, y),
          buttons: kSecondaryButton,
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        final item = r.key('clip-menu-extract');
        if (item.evaluate().isNotEmpty) {
          await tester.tap(item);
          await tester.pumpAndSettle();
          if (r.key('extract-save').evaluate().isNotEmpty) return;
        }
      }
      fail('no clip menu');
    }

    await open();
    final from = parseClock(r.text('extract-in'))!;
    final to = parseClock(r.text('extract-out'))!;
    final used = r.state.selection.length == 1
        ? r.clip(r.state.selection.single)
        : now;
    expect(from, closeTo(Flicks.toSeconds(used.srcInFl) * 1000, 10));
    expect(to, closeTo(Flicks.toSeconds(used.srcOutFl) * 1000, 10));
    // Library only: one main button.
    expect(r.key('extract-use'), findsNothing);
    final name = r.text('extract-name');
    await r.tap('extract-save');
    await r.run(4);
    await tester.pumpAndSettle();
    expect(find.text('Đã lưu “$name”'), findsOneWidget);

    // Another part under the same name is another song.
    await open();
    await r.enter('extract-in', clockMs(from + 200));
    await r.enter('extract-name', name);
    await r.run(4);
    await tester.pumpAndSettle();
    expect(r.songs.map((s) => s.title), ['$name (2)', name]);
    expect(r.audio, isEmpty);
    await r.close();
  });

  testWidgets('limits, no sound, full disk, cancel: nothing is left', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    await r.addSongs({});
    await r.tap('rail-music');
    await r.openOn('/in/long.mp4', seconds: 5000);
    expect(find.textContaining('tối đa 60 phút'), findsOneWidget);
    expect(r.enabled('extract-use'), isFalse);
    await r.enter('extract-out', '00:00.990');
    expect(find.textContaining('tối thiểu 1 giây'), findsOneWidget);
    expect(r.enabled('extract-save'), isFalse);
    await r.enter('extract-out', '00:10');
    expect(r.enabled('extract-use'), isTrue);

    r.engine.extractError = AcError.diskFull;
    await r.press('extract-save');
    await r.run(3);
    await tester.pumpAndSettle();
    expect(find.textContaining('Hết dung lượng'), findsOneWidget);

    await r.press('extract-save');
    await r.run(1);
    await r.press('extract-stop');
    await r.run(1);
    await tester.pumpAndSettle();
    expect(r.key('extract-error'), findsNothing);
    expect(r.enabled('extract-save'), isTrue);
    expect(r.songs, isEmpty);
    // The folders of both tries are taken away.
    final files = r.c.read(musicFilesProvider) as SyncMusicFiles;
    expect(files.deleted, hasLength(2));

    r.engine.registerMedia('/in/mute.mp4', {'audio': null});
    r.picker.next = ['/in/mute.mp4'];
    await r.tap('extract-from-file');
    await r.run(0.5);
    await tester.pumpAndSettle();
    expect(
      find.text('Video này không có âm thanh. Hãy chọn nguồn khác.'),
      findsOneWidget,
    );
    await r.close();
  });

  testWidgets('keys: I, O, Space; listening ends at the out point', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    await r.addSongs({});
    await r.tap('rail-music');
    await r.openOn('/in/a.mp4', seconds: 100);
    final wave = tester.getRect(r.key('extract-wave'));
    Future<void> at(double part, LogicalKeyboardKey k) async {
      await tester.tapAt(Offset(wave.left + wave.width * part, wave.center.dy));
      await tester.pump();
      await tester.sendKeyEvent(k);
      await tester.pump();
    }

    await at(0.25, LogicalKeyboardKey.keyI);
    await at(0.75, LogicalKeyboardKey.keyO);
    expect(parseClock(r.text('extract-in')), closeTo(25000, 200));
    expect(parseClock(r.text('extract-out')), closeTo(75000, 200));

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(const Duration(milliseconds: 60));
    expect(r.engine.audition, '/in/a.mp4');
    expect(r.engine.auditionFl, closeTo(sec(25), sec(0.2)));
    r.engine.auditionFl = sec(80);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump();
    expect(r.engine.audition, isNull);

    // Dragging between the flags' ends chooses a new part.
    final g = await tester.startGesture(
      Offset(wave.left + wave.width * 0.4, wave.center.dy),
      kind: PointerDeviceKind.mouse,
    );
    await g.moveBy(Offset(wave.width * 0.05, 0));
    await g.moveBy(Offset(wave.width * 0.05, 0));
    await g.up();
    await tester.pumpAndSettle();
    expect(parseClock(r.text('extract-in')), closeTo(40000, 300));
    expect(parseClock(r.text('extract-out')), closeTo(50000, 300));

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(r.key('extract-wave'), findsNothing);
    expect(r.songs, isEmpty);
    await r.close();
  });

  testWidgets('an engine without it: the button says to update', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    r.engine.canExtractAudio = false;
    await r.addSongs({});
    await r.tap('rail-music');
    expect(r.enabled('music-extract'), isFalse);
    expect(find.byTooltip('Cần cập nhật app để trích nhạc'), findsOneWidget);
    await r.close();
  });

  testWidgets('a banned song is not taken out of a video again', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    await r.addSongs({});
    await r.tap('rail-music');
    await r.openOn('/in/The_Mountain - Upbeat Music.mp4');
    await r.tap('extract-save');
    expect(r.key('banned-song'), findsOneWidget);
    await r.tap('banned-skip');
    expect(r.engine.lastExtract, isNull);
    // Another song of that name.
    await r.tap('extract-save');
    await r.tap('banned-add');
    await r.run(4);
    await tester.pumpAndSettle();
    expect(r.songs.single.keptApart, isTrue);
    expect(r.log.isBanned(r.songs.single.fingerprint), isFalse);
    await r.close();
  });

  testWidgets('phone 390x844: full screen, all of it can be reached', (
    tester,
  ) async {
    final r = await Rig.open(tester, phone: true);
    await r.addSongs({});
    r.ctrl.setPlayhead(0);
    await r.tap('mobile-music');
    await r.openOn('/in/a.mp4');
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(r.key('extract-use')).height,
      greaterThanOrEqualTo(44),
    );
    // Beside the flags a finger scrolls: the part stays.
    await tester.drag(r.key('extract-wave'), const Offset(-60, 0));
    await tester.pumpAndSettle();
    expect(r.text('extract-in'), '00:00.000');
    await r.tap('extract-fade-in');
    await r.tap('extract-use');
    await r.run(4);
    await tester.pumpAndSettle();
    expect(r.audio, hasLength(1));
    expect(r.key('music-panel'), findsNothing);
    expect(tester.takeException(), isNull);
    await r.close();
  });
}
