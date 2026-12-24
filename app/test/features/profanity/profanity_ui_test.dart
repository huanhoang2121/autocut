// Swear words in the editor (F-051..F-054), on the fake engine.

import 'package:autocut/app.dart';
import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:autocut/features/profanity/application/profanity_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';

class _App {
  _App(this.tester, this.c, this.folder);
  final WidgetTester tester;
  final ProviderContainer c;
  final String folder;

  EditorState get s => c.read(editorControllerProvider(folder)).requireValue;
  EditorController get ctrl =>
      c.read(editorControllerProvider(folder).notifier);
  List<TimelineMute> get mutes => s.timeline.mutes;

  Future<void> tap(String key) async {
    final f = find.byKey(ValueKey(key));
    if (f.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        f,
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('profanity-list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
    }
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> scan() async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (i > 2 && !c.read(scanProvider(folder)).job.running) break;
    }
    await tester.pumpAndSettle();
  }
}

Future<_App> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1440, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final root = makeTempRoot();
  final engine = FakeEngine(
    options: const FakeEngineOptions(
      persistToDisk: true,
      asrDuration: Duration(milliseconds: 400),
    ),
  );
  final c = ProviderContainer(
    overrides: [
      ...tempAppOverrides(root),
      engineProvider.overrideWith((ref) async {
        ref.onDispose(engine.dispose);
        await engine.initialize(await ref.watch(engineConfigProvider.future));
        return engine;
      }),
    ],
  );
  addTearDown(c.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: c, child: const AutocutApp()),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('aspect-9:16')));
  await tester.pumpAndSettle();
  final folder = tester
      .widget<EditorScreen>(find.byType(EditorScreen))
      .projectId;
  await tester.tap(find.byKey(const ValueKey('add-sample-10')));
  await tester.pumpAndSettle();
  return _App(tester, c, folder);
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 6));
}

void main() {
  testWidgets('scan, review, mute in one step, undo', (tester) async {
    final a = await _open(tester);
    await a.scan();
    final found = a.c.read(scanProvider(a.folder)).found!;
    expect(found.length, greaterThan(3));
    expect(a.mutes, isEmpty, reason: 'a scan changes nothing');
    expect(find.textContaining('cần xem: dễ bắt nhầm'), findsOneWidget);
    expect(find.textContaining('lượt nghe kỹ'), findsOneWidget);
    // The doubtful one is not selected.
    expect(
      tester
          .widget<Checkbox>(find.byKey(const ValueKey('found-check-0')))
          .value,
      isTrue,
    );
    expect(
      tester
          .widget<Checkbox>(find.byKey(const ValueKey('found-check-1')))
          .value,
      isFalse,
    );
    await a.tap('found-check-0');
    await a.tap('mute-mode-mute');
    await a.tap('profanity-apply');
    expect(a.mutes.length, found.length - 2);
    expect(a.mutes.first.region.style.mode, 'mute');
    expect(a.mutes.first.region.auto, isTrue);
    // Muted ones leave the list; undo brings them back.
    expect(find.byKey(const ValueKey('found-check-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('found-check-2')), findsNothing);
    a.ctrl.undo().ignore();
    await tester.pumpAndSettle();
    expect(a.mutes, isEmpty);
    expect(a.s.timeline.pending(found).length, found.length);
    await _close(tester);
  });

  testWidgets('M mutes at the playhead; extend, restyle, remove', (
    tester,
  ) async {
    final a = await _open(tester);
    await a.tap('rail-profanity');
    // The fake voice is silent in every fourth second of the source.
    final clip = a.s.timeline.tracks
        .expand((t) => t.clips)
        .firstWhere((c) => c.hasVideo && c.durationFl > 8 * Flicks.perSecond);
    int at(int second) {
      var s = clip.srcInFl ~/ Flicks.perSecond + 1;
      while (s % 4 != second) {
        s++;
      }
      return clip.startFl +
          s * Flicks.perSecond +
          Flicks.perSecond ~/ 10 -
          clip.srcInFl;
    }

    a.ctrl.setPlayhead(at(1));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pumpAndSettle();
    final m = a.mutes.single;
    expect(m.endFl - m.startFl, Flicks.perSecond ~/ 4);
    expect(m.region.style.sound, 'piu');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pumpAndSettle();
    expect(a.mutes.length, 1);
    expect(find.text('Chỗ này đã che rồi.'), findsOneWidget);

    Future<void> menu(String key) async {
      final row = find.byKey(ValueKey('mute-${a.mutes.single.region.id}'));
      await tester.ensureVisible(row);
      await tester.tap(
        find.descendant(of: row, matching: find.byType(PopupMenuButton<void>)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    await menu('mute-right');
    expect(a.mutes.single.region.count, 2);
    await a.tap('mute-sound-beep');
    await a.tap('profanity-menu');
    await tester.tap(find.byKey(const ValueKey('profanity-restyle')));
    await tester.pumpAndSettle();
    expect(a.mutes.single.region.style.sound, 'beep');
    expect(a.mutes.single.region.count, 2);
    await menu('mute-remove');
    expect(a.mutes, isEmpty);
    a.ctrl.setPlayhead(at(3));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pumpAndSettle();
    expect(a.mutes, isEmpty);
    expect(find.text('Không nghe thấy tiếng nói ở đây.'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('word list: add, refuse twice, switch off, reset', (
    tester,
  ) async {
    final a = await _open(tester);
    await a.tap('rail-profanity');
    await a.tap('profanity-menu');
    await tester.tap(find.byKey(const ValueKey('profanity-words')));
    await tester.pumpAndSettle();
    List<JsonMap> words() =>
        WordListController.entriesOf(a.c.read(wordListProvider).requireValue);
    Future<void> add(String w) async {
      await tester.enterText(find.byKey(const ValueKey('word-add-text')), w);
      await tester.tap(find.byKey(const ValueKey('word-add')));
      await tester.pumpAndSettle();
    }

    final before = words().length;
    await add('cục súc');
    expect(words().length, before + 1);
    await add('cục súc');
    expect(words().length, before + 1);
    expect(find.text('Từ này đã có trong danh sách.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('word-on-chó')));
    await tester.pumpAndSettle();
    expect(words().last['enabled'], isFalse);
    await tester.tap(find.byKey(const ValueKey('word-delete-cục súc')));
    await tester.pumpAndSettle();
    expect(words().length, before);
    await tester.tap(find.byKey(const ValueKey('word-reset')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-ok')));
    await tester.pumpAndSettle();
    expect(words().last['enabled'], isTrue);
    await _close(tester);
  });
}
