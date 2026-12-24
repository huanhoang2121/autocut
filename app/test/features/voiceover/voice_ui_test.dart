// Voiceover (F-020) on the fake engine: its microphone is made up, nothing
// here can open a real one.

import 'dart:async';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/router/app_router.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/voiceover/application/voice_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../audio_harness.dart';

void main() {
  Future<Rig> openPage(
    WidgetTester tester, {
    bool phone = false,
    bool clips = true,
    void Function(Rig r)? before,
  }) async {
    final r = await Rig.open(tester, phone: phone, clips: clips);
    before?.call(r);
    await r.tap(phone ? 'mobile-voice' : 'timeline-record');
    return r;
  }

  testWidgets('countdown, record, stop: a voice clip in one step', (
    tester,
  ) async {
    final r = await openPage(tester);
    expect(r.engine.mic.isOpen, isTrue);
    expect(find.text('Mức vừa'), findsOneWidget);
    r.ctrl.setPlayhead(sec(1));
    await tester.pump();
    final depth = await r.depth();

    await r.press('voice-record');
    expect(tester.widget<Text>(r.key('voice-countdown')).data, '3');
    expect(r.ctrl.userBusy, isTrue);
    await r.run(1.1);
    expect(tester.widget<Text>(r.key('voice-countdown')).data, '2');
    await r.run(2);
    expect(r.voice.phase, VoicePhase.recording);
    await r.run(2);
    expect(r.key('voice-recording-frame'), findsOneWidget);
    expect(tester.getSize(r.key('voice-growing-clip')).width, greaterThan(5));

    // Locked: a click on the timeline only tells why.
    await tester.tapAt(
      tester.getTopLeft(r.key('timeline-canvas')) + const Offset(30, 60),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Đang thu. Bấm Dừng trước.'), findsOneWidget);
    expect(r.state.selection, isEmpty);
    // So do editing keys.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.pump();
    expect(await r.depth(), depth);

    await r.press('voice-stop');
    await tester.pumpAndSettle();
    final c = r.audio.single;
    expect(c.role, AudioRole.voice);
    expect(c.startFl, sec(1));
    expect(Flicks.toSeconds(c.durationFl), closeTo(2.5, 0.6));
    expect(c.name, startsWith('Thu âm 1'));
    expect(await r.depth(), depth + 1);
    expect(r.ctrl.userBusy, isFalse);
    expect(r.key('voice-take'), findsOneWidget);
    // On again for the next one.
    expect(r.engine.mic.isOpen, isTrue);
    expect(find.text('Thu lần nữa'), findsOneWidget);

    await r.tap('voice-finish');
    expect(r.state.selection, {c.id});
    expect(r.key('voice-page'), findsNothing);
    expect(r.engine.mic.isOpen, isFalse);
    await r.close();
  });

  Future<void> record(Rig r, num seconds) async {
    if (r.voice.countIn) await r.tap('voice-count-in');
    await r.press('voice-record');
    await r.run(seconds);
  }

  testWidgets('discard and redo leaves nothing, playhead back', (tester) async {
    final r = await openPage(tester);
    r.ctrl.setPlayhead(sec(1));
    await tester.pump();
    final depth = await r.depth();
    await record(r, 2);
    await r.press('voice-stop');
    await tester.pumpAndSettle();
    expect(r.audio, hasLength(1));
    await r.tap('voice-redo');
    expect(r.audio, isEmpty);
    expect(await r.depth(), depth);
    expect(r.state.playheadFl, sec(1));
    expect(await r.engine.listRecordings(r.state.handle), isEmpty);
    // A second one gets the first free name again.
    await record(r, 1);
    await r.press('voice-stop');
    await tester.pumpAndSettle();
    expect(r.audio.single.name, startsWith('Thu âm 1'));
    await r.close();
  });

  testWidgets('keys: Shift+V, Space, Esc, Enter', (tester) async {
    final r = await Rig.open(tester);
    await r.shift(LogicalKeyboardKey.keyV);
    await tester.pumpAndSettle();
    expect(r.key('voice-page'), findsOneWidget);
    await r.shift(LogicalKeyboardKey.keyV);
    expect(r.voice.phase, VoicePhase.counting);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(r.voice.phase, VoicePhase.ready);
    expect(r.ctrl.userBusy, isFalse);

    await r.shift(LogicalKeyboardKey.keyV);
    await r.run(4.5);
    expect(r.voice.phase, VoicePhase.recording);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(r.audio, hasLength(1));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(r.state.selection, {r.audio.single.id});
    expect(r.voice.phase, VoicePhase.closed);

    await r.shift(LogicalKeyboardKey.keyV);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(r.key('voice-page'), findsNothing);
    expect(r.engine.mic.isOpen, isFalse);
    await r.close();
  });

  testWidgets('closing the page, leaving, hiding: the microphone goes off', (
    tester,
  ) async {
    final r = await openPage(tester);
    await r.tap('voice-back');
    expect(r.engine.mic.isOpen, isFalse);

    // Opened and closed again before the microphone answered.
    r.ctrl;
    await tester.tap(r.key('timeline-record'));
    await tester.pumpAndSettle();
    expect(r.engine.mic.isOpen, isTrue);
    void app(AppLifecycleState s) =>
        tester.binding.handleAppLifecycleStateChanged(s);
    await record(r, 2);
    final opened = r.engine.mic.openCount;
    app(AppLifecycleState.inactive);
    app(AppLifecycleState.hidden);
    await r.run(0.5);
    expect(r.engine.mic.isOpen, isFalse);
    expect(r.engine.mic.openCount, opened, reason: 'not opened again');
    app(AppLifecycleState.inactive);
    app(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(r.engine.mic.isOpen, isTrue);
    expect(r.audio, hasLength(1), reason: 'the recording is kept');
    expect(find.textContaining('app bị ngắt'), findsOneWidget);

    await r.tap('editor-back');
    expect(r.engine.mic.isOpen, isFalse);
    await r.close();
  });

  testWidgets('leaving while recording keeps it', (tester) async {
    final r = await openPage(tester);
    await record(r, 2);
    // Another page takes over without the button of the editor.
    r.c.read(appRouterProvider).go(AppRoutes.home);
    await tester.pump();
    await r.run(1);
    expect(r.engine.mic.isOpen, isFalse);
    await r.close();
  });

  testWidgets('microphone problems', (tester) async {
    final r = await openPage(
      tester,
      before: (r) => r.engine.mic.access = MicAccess.denied,
    );
    expect(r.key('voice-problem-denied'), findsOneWidget);
    expect(r.key('voice-record'), findsNothing);
    expect(r.engine.mic.openCount, 0);
    await r.tap('voice-open-settings');
    expect(r.settingsOpened, 1);

    r.engine.mic
      ..access = MicAccess.granted
      ..openError = 'mic_busy';
    await r.tap('voice-retry');
    expect(r.key('voice-problem-busy'), findsOneWidget);
    r.engine.mic.openError = null;
    await r.tap('voice-retry');
    expect(r.key('voice-record'), findsOneWidget);
    await r.tap('voice-back');

    // No microphone: works once one is plugged in.
    final inputs = r.engine.mic.inputs;
    r.engine.mic.inputs = const [];
    await r.tap('timeline-record');
    expect(r.key('voice-problem-noMic'), findsOneWidget);
    r.engine.mic.inputs = inputs;
    await r.run(2.5);
    expect(r.key('voice-record'), findsOneWidget);
    await r.close();
  });

  testWidgets('recordings that end by themselves, silent and too short', (
    tester,
  ) async {
    final r = await openPage(tester);
    Future<void> ended(RecordStop why, String text, {num after = 1}) async {
      await record(r, after);
      r.engine.mic.stopBecause(why);
      await r.run(0.3);
      await tester.pumpAndSettle();
      expect(find.textContaining(text), findsOneWidget, reason: '$why');
    }

    await ended(RecordStop.micLost, 'Micro bị ngắt lúc 00:0');
    await ended(RecordStop.diskFull, 'máy hết dung lượng');
    await ended(RecordStop.writeError, 'không ghi được tệp');
    await ended(RecordStop.maxLength, 'Đã dừng ở 60 phút');
    expect(r.audio, hasLength(4));

    await record(r, 0.2);
    await r.press('voice-stop');
    await tester.pumpAndSettle();
    expect(find.text('Đoạn thu quá ngắn nên đã bỏ.'), findsOneWidget);
    expect(r.audio, hasLength(4));

    r.engine.mic.peakDb = -80;
    await record(r, 1.5);
    await r.press('voice-stop');
    await tester.pumpAndSettle();
    expect(find.textContaining('gần như không có tiếng'), findsOneWidget);
    await r.close();
  });

  testWidgets('unplugged while only listening, and closed while opening', (
    tester,
  ) async {
    final r = await openPage(tester);
    final inputs = r.engine.mic.inputs;
    r.engine.mic
      ..inputs = const []
      ..lose();
    await r.run(0.3);
    expect(r.key('voice-problem-noMic'), findsOneWidget);
    r.engine.mic.inputs = inputs;
    await r.run(2.5);
    expect(r.voice.phase, VoicePhase.ready);

    // One microphone at a time, and none left on.
    final voice = r.c.read(voiceProvider(r.folder).notifier);
    unawaited(voice.selectDevice('mic-2'));
    unawaited(voice.selectDevice('mic-1'));
    await tester.pumpAndSettle();
    expect(r.voice.phase, VoicePhase.ready);
    expect(r.engine.mic.device, 'mic-1');
    unawaited(voice.selectDevice('mic-2'));
    unawaited(voice.close());
    await tester.pumpAndSettle();
    expect(r.engine.mic.isOpen, isFalse);
    await r.close();
  });

  testWidgets('settings: device, project sound, level, disk, no video', (
    tester,
  ) async {
    final r = await openPage(
      tester,
      clips: false,
      before: (r) => r.shell.free = 180 * 1024 * 1024,
    );
    expect(find.textContaining('Máy còn 180 MB'), findsOneWidget);
    expect(r.key('voice-no-clips'), findsOneWidget);
    expect(r.voice.hearProject, isFalse);

    await r.tap('voice-mic');
    await tester.tap(find.text('Fake headset').last);
    await tester.pumpAndSettle();
    expect(r.engine.mic.device, 'mic-2');
    expect(r.key('voice-bluetooth'), findsOneWidget);

    r.engine.mic.peakDb = -0.5;
    await r.run(0.3);
    expect(find.text('Quá to'), findsOneWidget);

    await r.tap('voice-hear');
    await record(r, 1);
    expect(r.engine.mic.recorder!.playProject, isTrue);
    await r.press('voice-stop');
    await tester.pumpAndSettle();
    expect(r.audio, hasLength(1));
    // Remembered.
    await r.tap('voice-back');
    await r.tap('timeline-record');
    expect(r.voice.hearProject, isTrue);
    expect(r.voice.countIn, isFalse);
    await r.close();
  });

  testWidgets('a recording left behind is offered', (tester) async {
    final r = await Rig.open(tester);
    for (final id in ['a', 'b']) {
      r.engine.addLostRecording(
        r.state.handle.dir,
        Recording(
          id: id,
          atFl: sec(1),
          durationFl: sec(295),
          reason: RecordStop.user,
        ),
      );
    }
    r.c.read(voiceProvider(r.folder).notifier).findLost();
    await tester.pumpAndSettle();
    expect(find.text('Đã khôi phục bản thu chưa lưu (04:55).'), findsOneWidget);
    await r.tap('voice-lost-add');
    expect(r.audio.single.startFl, sec(1));
    await r.tap('voice-lost-drop');
    expect(r.key('voice-lost'), findsNothing);
    expect(r.engine.mic.openCount, 0);
    await r.close();
  });

  testWidgets('phone: round button, countdown, stop, done', (tester) async {
    final r = await openPage(tester, phone: true);
    expect(tester.getSize(r.key('voice-record')).width, 64);
    await r.press('voice-record');
    expect(r.key('voice-countdown'), findsOneWidget);
    await r.run(5);
    await tester.ensureVisible(r.key('voice-stop'));
    await r.press('voice-stop');
    await tester.pumpAndSettle();
    expect(r.audio.single.role, AudioRole.voice);
    await r.tap('voice-finish');
    expect(r.engine.mic.isOpen, isFalse);
    expect(r.ui.sheetOpen, isTrue);
    expect(tester.takeException(), isNull);
    await r.close();
  });
}
