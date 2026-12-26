// The app with the fake engine and a made-up live (F-063).

import 'dart:async';
import 'dart:io';

import 'package:autocut/app.dart';
import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/engine/fake_talkshow.dart';
import 'package:autocut/core/platform/media_picker.dart';
import 'package:autocut/core/platform/system_shell.dart';
import 'package:autocut/core/router/app_router.dart';
import 'package:autocut/core/settings/prefs_store.dart';
import 'package:autocut/features/talkshow/application/review_controller.dart';
import 'package:autocut/features/talkshow/application/talkshow_controller.dart';
import 'package:autocut/features/talkshow/application/talkshow_settings.dart';
import 'package:autocut/features/talkshow/data/session_store.dart';
import 'package:autocut/features/talkshow/domain/review.dart';
import 'package:autocut/features/talkshow/domain/session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';
import '../project_package/package_harness.dart' show PackageShell;

class TalkRig {
  TalkRig(this.c, this.root, this.shell, this.picker);

  final ProviderContainer c;
  final Directory root;
  final PackageShell shell;
  final FakeMediaPicker picker;
  late final FakeEngine engine;
  late WidgetTester tester;

  FakeTalkshow get fake => engine.talkshow;
  TalkshowController get lives => c.read(talkshowControllerProvider.notifier);
  TalkshowState get state => c.read(talkshowControllerProvider);
  TalkshowSession get live => state.sessions.first;
  String get talkshowDir => '${root.path}/Autocut/talkshow';

  ReviewState get review => c.read(reviewControllerProvider(live.id));
  ReviewController get edit =>
      c.read(reviewControllerProvider(live.id).notifier);
  ReviewClip get current => review.current!;

  static Future<TalkRig> create({
    Directory? root,
    bool desktop = true,
    Duration retry = const Duration(seconds: 5),
  }) async {
    root ??= makeTempRoot();
    final out = Directory('${root.path}/out')..createSync();
    final shell = PackageShell(out.path);
    final picker = FakeMediaPicker();
    final c = ProviderContainer(
      overrides: [
        ...tempAppOverrides(root),
        systemShellProvider.overrideWithValue(shell),
        mediaPickerProvider.overrideWithValue(picker),
        talkshowDesktopProvider.overrideWithValue(desktop),
        talkshowRetryProvider.overrideWithValue(retry),
      ],
    );
    addTearDown(c.dispose);
    final rig = TalkRig(c, root, shell, picker);
    rig.engine = await c.read(engineProvider.future) as FakeEngine;
    await c.read(prefsStoreProvider.future);
    // Kept alive the way the app does it.
    c.listen(talkshowControllerProvider, (_, _) {});
    return rig;
  }

  static Future<TalkRig> pump(
    WidgetTester tester, {
    Size size = const Size(1440, 900),
    bool desktop = true,
    Directory? root,
  }) async {
    final rig = await create(desktop: desktop, root: root)
      ..tester = tester;
    await rig.show(size);
    return rig;
  }

  Future<void> show(Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const AutocutApp()),
    );
    await tester.pumpAndSettle();
  }

  Future<void> resize(Size size) async {
    tester.view.physicalSize = size;
    await settle();
  }

  /// A file of [length] at 2796×1290, the way a phone records.
  String file(String name, {Duration length = const Duration(hours: 2)}) {
    final locator = 'D:/Lives/$name';
    engine.registerMedia(locator, {
      'locator': locator,
      'fingerprint': 'fp:$name',
      'durationFl': Flicks.fromSeconds(length.inSeconds),
      'video': {
        'codec': 'hevc',
        'width': 2796,
        'height': 1290,
        'rotation': 0,
        'fps': {'num': 60, 'den': 1},
        'vfr': true,
      },
      'audio': {'codec': 'aac', 'sampleRate': 48000, 'channels': 2},
    });
    return locator;
  }

  /// Waits for real time to pass, outside of a widget test.
  Future<void> until(bool Function() done) async {
    for (var i = 0; i < 1000 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(done(), isTrue, reason: 'did not happen');
  }

  /// Same, with the clock of a widget test.
  Future<void> pumpUntil(bool Function() done) async {
    for (var i = 0; i < 400 && !done(); i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(done(), isTrue, reason: 'did not happen');
    await settle();
  }

  /// Adds files with the clock of a widget test.
  Future<void> add(List<String> files) async {
    var done = false;
    unawaited(lives.addFiles(files).whenComplete(() => done = true));
    await pumpUntil(() => done);
  }

  /// Shows one live: from the list, or the menu of narrow windows.
  Future<void> choose(String id) async {
    if (key('ts-live-$id').evaluate().isNotEmpty) return tap('ts-live-$id');
    await tap('ts-select');
    await tester.tap(
      find
          .descendant(
            of: find.byWidgetPredicate(
              (w) => w is DropdownMenuItem<String> && w.value == id,
            ),
            matching: find.byType(Text),
          )
          .last,
    );
    await settle();
  }

  /// One live with proposals, open for review.
  Future<void> openReview({String name = '03142027_203015.mp4'}) async {
    await add([file(name)]);
    lives.start(live.id);
    await pumpUntil(() => live.status == SessionStatus.ready);
    go(AppRoutes.talkshowReview(live.id));
    await settle();
  }

  void go(String route) => c.read(appRouterProvider).go(route);

  Finder key(String k) => find.byKey(ValueKey(k));

  String textOf(String k) => tester
      .widgetList<Text>(
        find.descendant(
          of: key(k),
          matching: find.byType(Text),
          matchRoot: true,
        ),
      )
      .map((t) => t.data)
      .join('\n');

  Future<void> tap(String k) async {
    await tester.ensureVisible(key(k));
    await tester.pump();
    await tester.tap(key(k));
    await settle();
  }

  Future<void> settle() async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> press(
    LogicalKeyboardKey k, {
    bool ctrl = false,
    bool shift = false,
    bool alt = false,
  }) async {
    final held = [
      if (ctrl) LogicalKeyboardKey.controlLeft,
      if (shift) LogicalKeyboardKey.shiftLeft,
      if (alt) LogicalKeyboardKey.altLeft,
    ];
    for (final h in held) {
      await tester.sendKeyDownEvent(h);
    }
    await tester.sendKeyEvent(k);
    for (final h in held.reversed) {
      await tester.sendKeyUpEvent(h);
    }
    await settle();
  }

  /// Lets timers of messages and saves run out.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }
}

SessionStore storeOf(Directory root) =>
    SessionStore('${root.path}/Autocut/talkshow');
