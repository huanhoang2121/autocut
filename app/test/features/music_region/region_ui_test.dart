// Music regions in the editor (F-055) and the repeat switch (F-018 10), with
// the fake engine.

import 'dart:async';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/features/editor/domain/timeline_geometry.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/editor/presentation/timeline/timeline_view.dart';
import 'package:autocut/features/music_region/application/region_ui.dart';
import 'package:autocut/features/music_region/domain/music_region.dart';
import 'package:autocut/features/profanity/application/profanity_controller.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio_harness.dart';

extension on Rig {
  TimelineModel get t => state.timeline;
  List<TimelineMute> get music => t.musicRegions;
  RegionUi get regionUi => c.read(regionUiProvider(folder));
  RegionUiController get regions => c.read(regionUiProvider(folder).notifier);
  List<TimelineClip> get main => t.trackById('t_main')!.clips;

  /// The first main clip with sound that is longer than 5 s.
  TimelineClip get sound =>
      main.firstWhere((c) => c.hasAudio && c.durationFl > sec(5));

  Future<void> edit(JsonMap command) async {
    unawaited(ctrl.execute(command));
    await tester.pumpAndSettle();
  }

  Future<void> add(TimelineClip c, num from, num to, {bool word = false}) =>
      edit({
        'cmd': 'regions.add',
        if (!word) 'purpose': 'music',
        'clipId': c.id,
        'startFl': c.startFl + sec(from),
        'endFl': c.startFl + sec(to),
      });

  Offset at(int fl, {double y = 55}) =>
      tester.getTopLeft(key('timeline-canvas')) +
      Offset(
        tester
            .state<TimelineViewState>(find.byType(TimelineView))
            .viewport!
            .xOf(fl),
        y,
      );

  /// With the mouse over the waveform of the main track.
  Future<void> drag(int from, int to) async {
    final g = await tester.startGesture(
      at(from),
      kind: PointerDeviceKind.mouse,
    );
    for (var i = 1; i <= 8; i++) {
      await g.moveTo(Offset.lerp(at(from), at(to), i / 8)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
  }

  Future<void> press1(LogicalKeyboardKey k) async {
    await tester.sendKeyEvent(k);
    await tester.pumpAndSettle();
  }

  Future<void> understood() async {
    expect(key('region-notice'), findsOneWidget);
    await tap('region-notice-ok');
  }
}

void main() {
  testWidgets('G and drag: a region, the note once, the panel', (tester) async {
    final r = await Rig.open(tester);
    final c = r.sound;
    await r.press1(LogicalKeyboardKey.keyG);
    expect(r.regionUi.tool, isTrue);
    final depth = await r.depth();
    await r.drag(c.startFl + sec(1), c.startFl + sec(3));
    await r.understood();
    expect(await r.depth(), depth + 1);
    final m = r.music.single;
    expect(Flicks.toSeconds(m.startFl - c.startFl), closeTo(1, 0.05));
    expect(Flicks.toSeconds(m.endFl - c.startFl), closeTo(3, 0.05));
    expect(r.regionUi.selected, {m.ref});
    expect(r.regionUi.draft, isNull);
    expect(r.state.selection, isEmpty);
    expect(r.key('region-panel'), findsOneWidget);
    expect(find.text('Vùng nhạc ♫'), findsOneWidget);

    // Too short: half a second, and told. No second note.
    await r.drag(c.startFl + sec(4), c.startFl + sec(4.2));
    expect(r.key('region-notice'), findsNothing);
    expect(find.text('Vùng nhạc tối thiểu 0,5 giây'), findsOneWidget);
    expect(r.music, hasLength(2));
    expect(r.music.last.durationFl, closeTo(sec(0.5), 10));

    // Over both: one, with a way back.
    await r.drag(c.startFl + sec(2), c.startFl + sec(4.6));
    expect(r.music, hasLength(1));
    expect(find.textContaining('Đã gộp 3 vùng nhạc'), findsOneWidget);
    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(r.music, hasLength(2));

    // Esc: the tool, then the selection.
    r.regions.select({r.music.first.ref});
    await tester.pumpAndSettle();
    await r.press1(LogicalKeyboardKey.escape);
    expect(r.regionUi.tool, isFalse);
    expect(r.regionUi.selected, isNotEmpty);
    await r.press1(LogicalKeyboardKey.escape);
    expect(r.key('region-panel'), findsNothing);
    // The note is still there to read.
    await tester.tapAt(r.at(r.music.first.startFl + sec(1)));
    await tester.pumpAndSettle();
    await r.tap('region-info');
    await r.understood();
    await r.close();
  });

  testWidgets('over two clips; I, O and Shift+G; a clip without sound', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    final i = [
      for (var i = 0; i + 1 < r.main.length; i++)
        if (r.main[i].hasAudio && r.main[i + 1].hasAudio) i,
    ].first;
    final cut = r.main[i].endFl;
    final depth = await r.depth();
    r.ctrl.setRange((cut - sec(1), cut + sec(1)));
    await tester.pumpAndSettle();
    expect(r.key('inspector-music-region'), findsOneWidget);
    await r.shift(LogicalKeyboardKey.keyG);
    await tester.pumpAndSettle();
    await r.understood();
    expect(await r.depth(), depth + 1);
    expect(
      [for (final m in r.music) m.clip.id],
      [r.main[i].id, r.main[i + 1].id],
    );
    expect(r.regionUi.selected, hasLength(2));
    expect(find.text('2 vùng nhạc'), findsOneWidget);
    expect(r.key('region-start'), findsNothing);
    expect(
      tester.widget<OutlinedButton>(r.key('region-replace')).enabled,
      isFalse,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    expect(r.music, isEmpty);
    expect(r.main, isNotEmpty);

    // Without a range the key only tells how.
    await r.shift(LogicalKeyboardKey.keyG);
    await tester.pumpAndSettle();
    expect(find.textContaining('điểm đầu bằng I'), findsOneWidget);

    await r.edit({'cmd': 'clip.detach_audio', 'clipId': r.sound.id});
    final silent = r.main.firstWhere((c) => !c.hasAudio);
    await r.press1(LogicalKeyboardKey.keyG);
    await r.drag(silent.startFl + sec(1), silent.startFl + sec(2));
    expect(r.music, isEmpty);
    expect(find.text('Clip này không có âm thanh'), findsOneWidget);
    await r.close();
  });

  testWidgets('panel: style, percent, fade, times, purpose, edges, keys', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    final c = r.sound;
    await r.add(c, 1, 3);
    await r.add(c, 3.4, 3.7, word: true);
    await tester.tapAt(r.at(c.startFl + sec(2)));
    await tester.pumpAndSettle();
    TimelineMute m() => r.music.single;
    expect(r.regionUi.selected, {m().ref});

    await r.press1(LogicalKeyboardKey.digit3);
    expect(m().region.style.mode, 'reduce');
    expect(m().region.style.percent, 10);
    expect(r.key('region-reduce-risk'), findsOneWidget);
    await r.press1(LogicalKeyboardKey.digit1);
    expect(find.text('Vùng nhạc không dùng âm thay thế'), findsOneWidget);
    expect(m().region.style.mode, 'reduce');
    await r.press1(LogicalKeyboardKey.digit2);
    expect(m().region.style.mode, 'mute');

    final fade = find.descendant(
      of: r.key('region-fade'),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(fade);
    await tester.enterText(fade, '720');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(m().region.fadeFl, sec(0.7));

    final end = find.descendant(
      of: r.key('region-end'),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(end);
    await tester.enterText(end, '${Flicks.toSeconds(c.startFl) % 60 + 2.5}');
    // Over a minute the field reads m:ss.
    final minutes = Flicks.toSeconds(c.startFl) ~/ 60;
    if (minutes > 0) {
      await tester.enterText(
        end,
        '$minutes:${(Flicks.toSeconds(c.startFl) % 60 + 2.5).toStringAsFixed(3)}',
      );
    }
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(m().endFl, closeTo(c.startFl + sec(2.5), sec(0.002)));

    // The edge goes over a word, which stays a region of its own.
    await r.drag(m().endFl, c.startFl + sec(4));
    expect(Flicks.toSeconds(m().endFl - c.startFl), closeTo(4, 0.1));
    expect(r.t.mutes, hasLength(1));
    expect(find.text('Có 1 vùng từ cấm nằm trong vùng này'), findsOneWidget);
    // Never shorter than half a second.
    await r.drag(m().endFl, c.startFl + sec(0.2));
    expect(m().durationFl, closeTo(sec(0.5), 10));

    await r.tap('region-purpose-word');
    expect(r.music, isEmpty);
    expect(r.t.mutes, hasLength(2));
    expect(r.key('region-mode'), findsNothing);
    await r.tap('region-purpose-music');
    expect(r.music, hasLength(1));

    // Together with a word: only the purpose, or away with them.
    r.regions.toggle(r.t.mutes.single.ref);
    await tester.pumpAndSettle();
    expect(find.text('2 vùng'), findsOneWidget);
    expect(r.key('region-replace'), findsNothing);
    expect(r.key('region-delete'), findsOneWidget);

    // A clip takes the place of the regions.
    r.ctrl.select({c.id});
    await tester.pumpAndSettle();
    expect(r.regionUi.selected, isEmpty);
    expect(r.key('clip-inspector'), findsOneWidget);
    await r.close();
  });

  testWidgets('the list, and what is only for words', (tester) async {
    final r = await Rig.open(tester);
    final c = r.sound;
    await r.add(c, 0.5, 1.5);
    await r.add(c, 1, 1.2, word: true);
    await r.add(c, 3, 3.3, word: true);
    await r.tap('rail-profanity');
    // Below the style of the words, in a list built as it scrolls.
    await tester.scrollUntilVisible(
      r.key('region-filter-music'),
      120,
      scrollable: find
          .descendant(
            of: r.key('profanity-list'),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Đang che (3)'), findsOneWidget);
    await r.tap('region-filter-words');
    expect(find.text('Đang che (2)'), findsOneWidget);
    await r.tap('region-filter-music');
    final m = r.music.single;
    await r.tap('music-region-${m.region.id}');
    expect(r.regionUi.selected, {m.ref});
    expect(r.state.playheadFl, closeTo(m.startFl, r.t.frameFl));

    // The style of the words, for all words.
    await tester.tap(r.key('profanity-menu'));
    await tester.pumpAndSettle();
    await tester.tap(r.key('profanity-restyle'));
    await tester.pumpAndSettle();
    expect(r.music.single.region.style.mode, 'mute');
    await tester.tap(r.key('profanity-menu'));
    await tester.pumpAndSettle();
    await tester.tap(r.key('profanity-remove-all'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bỏ che 2 chỗ'), findsOneWidget);
    await r.tap('confirm-ok');
    expect(r.t.mutes, isEmpty);
    expect(r.music, hasLength(1));

    await r.edit({
      'cmd': 'regions.remove',
      'clipId': c.id,
      'regionId': m.region.id,
    });
    expect(find.textContaining('Chưa có vùng nhạc. Bấm G'), findsOneWidget);
    await r.close();
  });

  testWidgets('right click: make one, menu of a region', (tester) async {
    final r = await Rig.open(tester);
    final c = r.sound;
    Future<void> menu(int fl, String item) async {
      await tester.tapAt(r.at(fl), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      await tester.tap(r.key('clip-menu-$item'));
      await tester.pumpAndSettle();
    }

    await menu(c.startFl + sec(1), 'music-region');
    await r.understood();
    expect(r.music.single.clip.id, c.id);
    expect(r.music.single.durationFl, closeTo(sec(5), 10));
    await menu(c.startFl + sec(1), 'region-to-word');
    expect(r.music, isEmpty);
    await menu(c.startFl + sec(1), 'to-music');
    expect(r.music, hasLength(1));
    await menu(c.startFl + sec(1), 'region-delete');
    expect(r.t.allRegions, isEmpty);
    await r.close();
  });

  testWidgets('replace: picker, loop, drift, realign, change, take away', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    await r.addSongs({'Dài': 60, 'Ngắn': 2, 'Tí': 0.5, 'Cấm': 30});
    r.library.setBanned(
      r.songs.firstWhere((s) => s.title == 'Cấm'),
      banned: true,
    );
    final c = r.sound;
    await r.add(c, 1, 5);
    r.regions.select({r.music.single.ref});
    await tester.pumpAndSettle();
    await r.press1(LogicalKeyboardKey.keyR);
    await r.understood();
    expect(r.key('region-song-picker'), findsOneWidget);
    expect(r.key('region-song-Cấm'), findsNothing);
    expect(find.text('Ngắn hơn vùng 2,0 s'), findsOneWidget);
    expect(find.text('Dài hơn vùng'), findsOneWidget);
    await r.tap('region-song-Dài');
    expect(r.key('region-song-loop'), findsNothing);
    await r.tap('region-song-Tí');
    expect(
      tester.widget<CheckboxListTile>(r.key('region-song-loop')).onChanged,
      isNull,
    );

    // Only to listen: nothing stays of it.
    final depth = await r.depth();
    await r.tap('region-song-Ngắn');
    await r.press('region-song-try');
    await r.run(0.5);
    expect(r.t.musicOf(r.music.single), isNotNull);
    await r.press('region-song-Dài');
    await r.run(0.5);
    expect(r.t.musicOf(r.music.single), isNull);
    expect(await r.depth(), depth);

    await r.tap('region-song-Ngắn');
    await r.tap('region-song-use');
    expect(find.text('Đã thay nhạc vùng 4,0 s'), findsOneWidget);
    expect(await r.depth(), depth + 1);
    RegionMusic info() => r.t.musicOf(r.music.single)!;
    expect((info().short, info().drift), (true, false));
    expect(info().clip.durationFl, sec(2));

    await r.tap('region-music-loop');
    expect((info().clip.loop, info().short), (true, false));
    expect(info().clip.endFl, closeTo(r.music.single.endFl, r.t.frameFl));

    // Moved: told, and put back.
    final id = info().clip.id;
    await r.edit({
      'cmd': 'clip.move',
      'clipId': id,
      'toTrackId': info().clip.trackId,
      'atFl': info().clip.startFl + sec(1),
    });
    expect(info().drift, isTrue);
    expect(find.text('Nhạc thay thế lệch vùng'), findsOneWidget);
    await r.tap('region-realign');
    expect(info().drift, isFalse);
    expect(r.key('region-realign'), findsNothing);

    // Another song keeps the clip; opened where it was left.
    await r.tap('region-music-change');
    expect(r.key('region-notice'), findsNothing);
    await r.tap('region-source-recent');
    expect(r.key('region-song-Dài'), findsNothing);
    await r.tap('region-song-close');
    await r.tap('region-music-change');
    expect(r.key('region-song-Dài'), findsNothing);
    await r.tap('region-source-mine');
    await tester.tap(r.key('region-song-Dài'));
    await tester.pumpAndSettle();
    await r.press1(LogicalKeyboardKey.enter);
    expect((info().clip.id, info().clip.name), (id, 'Dài.mp3'));

    await r.tap('region-music-clear');
    expect(r.t.clipById(id), isNull);
    expect(r.music, hasLength(1));
    expect(r.key('region-music'), findsNothing);
    await r.close();
  });

  testWidgets('import in the picker: into the library, and picked', (
    tester,
  ) async {
    final r = await Rig.open(tester);
    await r.addSongs({'Cũ': 60});
    r.engine.registerMedia('/in/mới.mp3', {
      'fingerprint': 'moi',
      'video': null,
      'durationFl': sec(9),
    });
    await r.add(r.sound, 1, 3);
    r.regions.select({r.music.single.ref});
    await tester.pumpAndSettle();
    await r.press1(LogicalKeyboardKey.keyR);
    await r.understood();
    r.picker.next = ['/in/mới.mp3'];
    await tester.tap(r.key('region-source-import'));
    await r.run(2);
    await tester.pumpAndSettle();
    expect(r.songs.map((s) => s.title), contains('mới'));
    expect(
      tester.widget<FilledButton>(r.key('region-song-use')).enabled,
      isTrue,
    );
    // Taken out of a clip: not here yet, so nothing happens.
    await r.tap('region-source-extract');
    expect(r.key('region-song-picker'), findsOneWidget);
    await r.close();
  });

  testWidgets('Q is held for the original', (tester) async {
    final r = await Rig.open(tester);
    await r.add(r.sound, 1, 4);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyQ);
    await tester.pump(const Duration(milliseconds: 50));
    expect(r.engine.audition, isNull, reason: 'no region is selected');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyQ);
    r.regions.select({r.music.single.ref});
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyQ);
    await tester.pump(const Duration(milliseconds: 50));
    expect(r.engine.audition, r.sound.locator);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyQ);
    await tester.pump(const Duration(milliseconds: 50));
    expect(r.engine.audition, isNull);
    await r.close();
  });

  testWidgets('a song repeats to the end of the video', (tester) async {
    final r = await Rig.open(tester);
    await r.addSongs({'Ngắn': 3, 'Tí': 0.6});
    await r.tap('rail-music');
    r.ctrl.setPlayhead(0);
    await r.tap('song-Ngắn');
    await r.tap('music-add');
    final id = r.audio.single.id;
    expect(find.text('Lặp tới cuối video'), findsOneWidget);
    expect(r.clip(id).loop, isFalse);
    await r.tap('music-loop');
    expect(r.clip(id).loop, isTrue);
    expect(r.clip(id).endFl, r.end);
    expect(r.key('music-shorter'), findsNothing);

    // The right edge is not held at the end of the song.
    unawaited(r.ctrl.trimClip(id, 'end', sec(2) - r.clip(id).durationFl));
    await tester.pumpAndSettle();
    final state = tester.state<TimelineViewState>(find.byType(TimelineView));
    state.zoomToFit();
    await tester.pumpAndSettle();
    final lane = tester.getRect(r.key('timeline-canvas'));
    // A window this low has the rows of the phone.
    final row = TrackLayout(
      r.t,
      TrackMetrics.mobile,
    ).laneOf(r.clip(id).trackId)!;
    final y = row.top + row.height * 0.7 - state.viewport!.scrollY;
    final x = lane.left + state.viewport!.xOf(r.clip(id).endFl) - 2;
    final g = await tester.startGesture(
      Offset(x, lane.top + y),
      kind: PointerDeviceKind.mouse,
    );
    for (var i = 0; i < 8; i++) {
      await g.moveBy(const Offset(20, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(r.clip(id).durationFl, greaterThan(sec(3)));

    r.ctrl.select({id});
    await tester.pumpAndSettle();
    await r.tap('music-loop');
    expect(r.clip(id).loop, isFalse);
    expect(r.clip(id).durationFl, lessThanOrEqualTo(sec(3)));

    // Too short a song: the switch is off and says why.
    await r.tap('music-replace');
    await r.tap('song-Tí');
    await r.tap('music-add');
    expect(find.text('Bài dưới 1 giây không lặp được'), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(r.key('music-loop')).onChanged,
      isNull,
    );

    // Not for several clips.
    r.ctrl.select({id, r.main.first.id});
    await tester.pumpAndSettle();
    expect(r.key('music-loop'), findsNothing);
    await r.close();
  });

  testWidgets('phone: handles, create, tray, picker', (tester) async {
    final r = await Rig.open(tester, phone: true);
    await r.addSongs({'Một': 60, 'Hai': 1.5});
    final c = r.sound;
    r.ctrl.setPlayhead(c.startFl + c.durationFl ~/ 2);
    await tester.pumpAndSettle();
    await r.tap('mobile-music-region');
    final d = r.regionUi.draft!;
    expect((d.clipId, d.durationFl), (c.id, sec(5)));
    expect(d.startFl, greaterThanOrEqualTo(c.startFl));
    expect(d.endFl, lessThanOrEqualTo(c.endFl));
    expect(r.key('region-handles'), findsOneWidget);
    expect(
      tester.getSize(r.key('region-handles-create')).height,
      greaterThanOrEqualTo(44),
    );

    // The left handle, with a finger.
    final from = r.at(d.startFl, y: 50) - const Offset(6, 0);
    final g = await tester.startGesture(from);
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    final moved = r.regionUi.draft!;
    expect(moved.startFl, greaterThan(d.startFl));
    expect(moved.endFl, d.endFl);

    await r.tap('region-handles-create');
    await r.understood();
    expect(r.regionUi.draft, isNull);
    expect(r.music.single.startFl, closeTo(moved.startFl, 10));
    // In sight without scrolling.
    for (final k in ['region-mode', 'region-replace', 'region-listen']) {
      expect(tester.getRect(r.key(k)).bottom, lessThanOrEqualTo(844));
      expect(r.key(k).hitTestable(), findsOneWidget, reason: k);
    }
    expect(tester.getSize(r.key('region-replace')).height, 44);
    await r.tap('region-mode-reduce');
    expect(r.music.single.region.style.mode, 'reduce');
    expect(r.key('region-percent').hitTestable(), findsOneWidget);

    await r.tap('region-replace');
    await tester.tap(r.key('region-song-Hai'));
    await tester.pumpAndSettle();
    await r.tap('region-song-loop');
    expect(tester.takeException(), isNull);
    await r.tap('region-song-use');
    expect(r.t.musicOf(r.music.single)!.clip.loop, isTrue);
    await r.tap('region-close');
    expect(r.key('mobile-music-region'), findsOneWidget);

    // Not when nothing is heard.
    await r.edit({
      'cmd': 'clip.delete',
      'clipIds': [
        for (final t in r.t.tracks)
          for (final c in t.clips) c.id,
      ],
    });
    expect(tester.takeException(), isNull);
    await r.close();
  });
}
