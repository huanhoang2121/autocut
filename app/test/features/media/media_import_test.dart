// FE-5 import flows (F-002) on the fake engine: picker -> probe -> media
// pool (+ timeline), failures with reasons, reuse, limit, cancel, undo, and
// insert-after-playhead (m2).

import 'package:autocut/app.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/platform/media_picker.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:autocut/features/media/application/media_import_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';

Future<(ProviderContainer, String, FakeMediaPicker)> _openEmpty(
  WidgetTester tester, {
  Size size = const Size(1440, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final picker = FakeMediaPicker();
  final c = ProviderContainer(
    overrides: [
      ...tempAppOverrides(makeTempRoot()),
      mediaPickerProvider.overrideWithValue(picker),
    ],
  );
  addTearDown(c.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: c, child: const AutocutApp()),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('aspect-16:9')));
  await tester.pumpAndSettle();
  final folder = tester
      .widget<EditorScreen>(find.byType(EditorScreen))
      .projectId;
  return (c, folder, picker);
}

/// Lets the fake probes (300 ms each, 4 at a time) finish.
Future<void> _settleImport(WidgetTester tester, {int seconds = 3}) async {
  for (var i = 0; i < seconds * 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
}

Future<void> _teardown(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

EditorState _state(ProviderContainer c, String folder) =>
    c.read(editorControllerProvider(folder)).requireValue;

void main() {
  testWidgets('import from the empty timeline: order, audio track, failures', (
    tester,
  ) async {
    final (c, folder, picker) = await _openEmpty(tester);
    expect(find.byKey(const ValueKey('timeline-import')), findsOneWidget);
    picker.next = [
      'D:/Videos/VOD 03-12 phần 2.mkv',
      'D:/Videos/clip.xyz', // unknown format
      'D:/Music/lofi-chill-02.mp3',
      'D:/Images/logo-cao-do.png',
      'D:/Videos/intro-kenh.mp4',
    ];
    await tester.tap(find.byKey(const ValueKey('timeline-import')));
    await tester.pump();
    expect(find.byKey(const ValueKey('import-progress')), findsOneWidget);
    await _settleImport(tester);

    final s = _state(c, folder);
    expect(s.media, hasLength(4));
    final main = s.timeline.trackById('t_main')!.clips;
    // Selection order kept on the main track (F-002 2).
    expect(main.map((x) => x.name), [
      'VOD 03-12 phần 2.mkv',
      'logo-cao-do.png',
      'intro-kenh.mp4',
    ]);
    // Image default 3.0 s.
    expect(main[1].durationFl, 3 * 705600000);
    final audio = s.timeline.tracks.firstWhere(
      (t) => t.kind == TrackKind.audio,
    );
    expect(audio.clips.single.name, 'lofi-chill-02.mp3');

    // Failed file listed with its reason (F-002 5).
    expect(
      find.byKey(const ValueKey('import-failure-clip.xyz')),
      findsOneWidget,
    );
    expect(find.text('Định dạng không hỗ trợ'), findsOneWidget);
    expect(find.textContaining('Đã nhập 4 tệp'), findsOneWidget);
    expect(find.textContaining('1 tệp không nhập được'), findsWidgets);
    expect(find.text('Đang dùng'), findsWidgets);
    expect(_state(c, folder).media.every((m) => m.inUse), isTrue);

    // Accent-insensitive search.
    await tester.enterText(
      find.byKey(const ValueKey('media-search')),
      'phan 2',
    );
    await tester.pumpAndSettle();
    expect(find.text('VOD 03-12 phần 2.mkv'), findsOneWidget);
    expect(find.text('intro-kenh.mp4'), findsNothing);

    // The whole import is one undo step.
    await tester.tap(find.byKey(const ValueKey('editor-undo')));
    await tester.pumpAndSettle();
    expect(_state(c, folder).timeline.clipCount, 0);
    expect(_state(c, folder).media, isEmpty);
    await _teardown(tester);
  });

  testWidgets('re-import reuses media; panel import does not touch timeline', (
    tester,
  ) async {
    final (c, folder, picker) = await _openEmpty(tester);
    picker.next = ['D:/a.mp4'];
    await tester.tap(find.byKey(const ValueKey('media-import')));
    await _settleImport(tester, seconds: 1);
    expect(_state(c, folder).media, hasLength(1));
    expect(_state(c, folder).timeline.clipCount, 0);

    await tester.tap(find.byKey(const ValueKey('media-import')));
    await _settleImport(tester, seconds: 1);
    expect(_state(c, folder).media, hasLength(1));
    expect(
      find.textContaining('Media đã có trong dự án: a.mp4'),
      findsOneWidget,
    );
    await _teardown(tester);
  });

  testWidgets('add at playhead inserts after the clip under it (m2)', (
    tester,
  ) async {
    final (c, folder, picker) = await _openEmpty(tester);
    final engine = c.read(engineProvider).requireValue as FakeEngine;
    engine.registerMedia('D:/a.mp4', {'durationFl': 4 * 705600000});
    engine.registerMedia('D:/b.mp4', {'durationFl': 4 * 705600000});
    engine.registerMedia('D:/c.mp4', {'durationFl': 2 * 705600000});
    picker.next = ['D:/a.mp4', 'D:/b.mp4', 'D:/c.mp4'];
    await tester.tap(find.byKey(const ValueKey('media-import')));
    await _settleImport(tester, seconds: 1);
    final ctrl = c.read(editorControllerProvider(folder).notifier);
    final s = _state(c, folder);
    final a = s.media.firstWhere((m) => m.name == 'a.mp4').id;
    final b = s.media.firstWhere((m) => m.name == 'b.mp4').id;
    final cc = s.media.firstWhere((m) => m.name == 'c.mp4').id;
    await tester.tap(find.byKey(ValueKey('media-add-$a')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('media-add-$b')));
    await tester.pumpAndSettle();
    // Playhead in the middle of the first clip: no split, insert after it.
    ctrl.setPlayhead(705600000);
    await tester.tap(find.byKey(ValueKey('media-add-$cc')));
    await tester.pumpAndSettle();
    final names = _state(
      c,
      folder,
    ).timeline.trackById('t_main')!.clips.map((x) => x.name);
    expect(names, ['a.mp4', 'c.mp4', 'b.mp4']);
    await _teardown(tester);
  });

  testWidgets('more than 200 files: first 200 kept and the rest reported', (
    tester,
  ) async {
    final (c, folder, picker) = await _openEmpty(tester);
    picker.next = [for (var i = 0; i < 203; i++) 'D:/v/clip_$i.mp4'];
    await tester.tap(find.byKey(const ValueKey('media-import')));
    await _settleImport(tester, seconds: 18);
    expect(_state(c, folder).media, hasLength(200));
    expect(
      find.textContaining(
        'Chỉ import được 200 file một lần — đã bỏ qua 3 file',
      ),
      findsOneWidget,
    );
    await _teardown(tester);
  });

  testWidgets('cancel keeps the files already probed', (tester) async {
    final (c, folder, picker) = await _openEmpty(tester);
    picker.next = [for (var i = 0; i < 20; i++) 'D:/v/clip_$i.mp4'];
    await tester.tap(find.byKey(const ValueKey('media-import')));
    await tester.pump(const Duration(milliseconds: 350)); // first 4 done
    expect(find.textContaining('Đang nhập 4/20'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('import-cancel')));
    await _settleImport(tester, seconds: 1);
    final n = _state(c, folder).media.length;
    expect(n, greaterThanOrEqualTo(4));
    expect(n, lessThan(20));
    expect(find.textContaining('Đã huỷ nhập — giữ $n tệp'), findsOneWidget);
    expect(c.read(mediaImportProvider(folder)).running, isFalse);
    await _teardown(tester);
  });
}
