// F-062 on screen: from pasted links to a project with the video in it.
import 'dart:io';

import 'package:autocut/app.dart';
import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/platform/system_shell.dart';
import 'package:autocut/features/downloads/application/download_settings.dart';
import 'package:autocut/features/downloads/application/downloads_controller.dart';
import 'package:autocut/features/downloads/domain/download_item.dart';
import 'package:autocut/features/downloads/domain/failure.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';
import 'download_fakes.dart';

const a = 'aaaaaaaaaa1', b = 'bbbbbbbbbb2';
Finder key(String k) => find.byKey(ValueKey(k));

class Ui {
  Ui(this.t, this.tool, this.shell, this.c);

  final WidgetTester t;
  final FakeDownloader tool;
  final FakeShell shell;
  final ProviderContainer c;

  static Future<Ui> open(
    WidgetTester t, {
    Size size = const Size(1440, 1000),
    bool desktop = true,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final root = makeTempRoot();
    final tool = FakeDownloader();
    final shell = FakeShell(p.join(root.path, 'phim'));
    final engine = FakeEngine();
    await engine.initialize(
      EngineConfig(
        appDataDir: '${root.path}/Autocut',
        cacheDir: '${root.path}/Autocut/Cache',
      ),
    );
    final c = ProviderContainer(
      overrides: [
        ...tempAppOverrides(root),
        engineProvider.overrideWith((ref) async => engine),
        systemShellProvider.overrideWithValue(shell),
        downloaderProvider.overrideWithValue(tool),
        downloadsDesktopProvider.overrideWithValue(desktop),
        onlineCheckProvider.overrideWithValue(() async => true),
      ],
    );
    addTearDown(c.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(container: c, child: const AutocutApp()),
    );
    final ui = Ui(t, tool, shell, c);
    await ui.until(() => c.read(engineProvider).hasValue);
    await ui.settle();
    return ui;
  }

  Future<void> settle() async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> until(bool Function() ok) async {
    final end = DateTime.now().add(const Duration(seconds: 15));
    while (!ok()) {
      if (DateTime.now().isAfter(end)) {
        fail(
          'timeout ${state.items.map((i) => '${i.status} ${i.error} ${i.detail}')}',
        );
      }
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 4)),
      );
      await t.pump(const Duration(milliseconds: 40));
    }
  }

  DownloadsState get state => c.read(downloadsProvider);
  Future<void> tap(Finder f) async {
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await settle();
  }

  bool enabled(String k) => t.widget<ButtonStyleButton>(key(k)).enabled;

  Future<void> paste(String text) async {
    await t.enterText(key('home-links'), text);
    await t.pump();
    await t.tap(key('home-analyze'));
    await until(
      () => find.text('Đang đọc thông tin video…').evaluate().isEmpty,
    );
    await settle();
  }

  Future<void> close() async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }
}

void main() {
  testWidgets('links in, the right is confirmed, a project comes out', (
    t,
  ) async {
    final u = await Ui.open(t);
    u.tool.answers[b] = const DownloadFailure(DownloadError.membersOnly);
    await u.paste(
      'https://youtu.be/$a\nhttps://youtu.be/$b\nhttps://youtube.com/@kenh',
    );
    expect(find.text('Buổi live thử'), findsOneWidget);
    expect(find.textContaining('29/11/2026'), findsOneWidget);
    expect(find.textContaining('hội viên của kênh'), findsOneWidget);
    expect(find.textContaining('danh sách phát'), findsOneWidget);
    expect(find.textContaining('1440p'), findsOneWidget);
    expect(find.text('Tải 1 video'), findsOneWidget);
    expect(key('link-after-thisProject'), findsNothing);
    // Not without the confirmation.
    expect(u.enabled('link-start'), isFalse);
    await u.tap(key('link-rights'));
    await u.tap(key('link-team-UCthu'));
    expect(u.enabled('link-start'), isTrue);
    await u.tap(key('link-start'));
    expect(key('link-dialog'), findsNothing);
    expect(t.widget<TextField>(key('home-links')).controller!.text, isEmpty);
    await u.until(() => u.state.items.single.status == DownloadStatus.done);
    await u.settle();
    final i = u.state.items.single;
    expect(DateTime.tryParse(i.rights), isNotNull);
    expect(u.c.read(downloadSettingsProvider).team, {'UCthu': 'Kênh thử'});

    await u.tap(key('dl-after-${i.id}'));
    await u.until(() => find.byType(EditorScreen).evaluate().isNotEmpty);
    final project = t.widget<EditorScreen>(find.byType(EditorScreen)).projectId;
    await u.until(
      () =>
          u.c.read(editorControllerProvider(project)).value?.media.length ==
              1 &&
          u.state.items.single.handled,
    );
    expect(
      t.widget<Text>(key('editor-project-name')).data,
      p.basenameWithoutExtension(i.path!),
    );
    await u.close();
  });

  testWidgets('a team channel is not asked about; a file that is there is '
      'offered', (t) async {
    final u = await Ui.open(t);
    u.c.read(downloadSettingsProvider.notifier).addTeam({'UCthu': 'Kênh thử'});
    await u.paste('https://youtu.be/$a');
    expect(key('link-rights'), findsNothing);
    expect(find.text('Kênh của team'), findsOneWidget);
    await u.tap(key('link-after-save'));
    await u.tap(key('link-start'));
    await u.until(() => u.state.items.single.status == DownloadStatus.done);
    await u.settle();
    final i = u.state.items.single;
    expect(i.rights, 'team');
    expect(key('dl-after-${i.id}'), findsNothing);
    await u.tap(key('dl-reveal-${i.id}'));
    expect(u.shell.revealed, i.path);

    final before = u.tool.calls.where((c) => c.startsWith('fetch')).length;
    await u.paste('https://youtu.be/$a');
    expect(key('link-reuse-$a'), findsOneWidget);
    await u.tap(key('link-start'));
    expect(u.tool.calls.where((c) => c.startsWith('fetch')), hasLength(before));
    expect(u.state.items.single.status, DownloadStatus.done);

    await u.tap(key('dl-history'));
    expect(find.textContaining('live ngày 29/11/2026'), findsOneWidget);
    await u.tap(key('dl-old-delete-${u.state.items.single.id}'));
    expect(File(i.path!).existsSync(), isTrue);
    await u.tap(find.text('Xoá tệp'));
    await u.until(() => u.state.items.isEmpty);
    expect(File(i.path!).existsSync(), isFalse);
    await u.close();
  });

  testWidgets('pause, go on, cancel after a question', (t) async {
    final u = await Ui.open(t);
    u.c.read(downloadSettingsProvider.notifier).addTeam({'UCthu': 'Kênh thử'});
    u.tool.hold = true;
    await u.paste('https://youtu.be/$a');
    await u.tap(key('link-start'));
    await u.until(() => u.state.items.single.received == 50);
    final id = u.state.items.single.id;
    await u.tap(key('dl-pause-$id'));
    await u.until(() => u.state.items.single.status == DownloadStatus.paused);
    await u.settle();
    expect(
      t.widget<Text>(key('dl-text-$id')).data,
      startsWith('Tạm dừng · 1%'),
    );
    await u.tap(key('dl-resume-$id'));
    await u.until(() => u.tool.running == 1);
    await u.tap(key('dl-cancel-$id'));
    expect(find.textContaining('Phần đã tải sẽ bị xoá'), findsOneWidget);
    await u.tap(find.text('Huỷ tải'));
    await u.until(() => u.state.items.isEmpty);
    await u.close();
  });

  testWidgets('the bar shows on other screens and opens the queue', (t) async {
    final u = await Ui.open(t);
    u.c.read(downloadSettingsProvider.notifier).addTeam({'UCthu': 'Kênh thử'});
    u.tool.hold = true;
    await u.paste('https://youtu.be/$a');
    await u.tap(key('link-start'));
    await u.until(() => u.tool.running == 1);
    expect(key('dl-bar'), findsNothing);
    await u.tap(key('aspect-16:9'));
    await u.until(() => find.byType(EditorScreen).evaluate().isNotEmpty);
    await u.settle();
    expect(key('dl-bar'), findsOneWidget);
    await u.tap(key('dl-bar-show'));
    expect(key('downloads-dialog'), findsOneWidget);
    expect(key('dl-bar'), findsNothing);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await u.settle();
    expect(key('dl-bar'), findsOneWidget);
    u.tool.go();
    await u.until(() => u.state.items.single.status == DownloadStatus.done);
    await u.settle();
    expect(key('dl-bar'), findsNothing);
    await u.close();
  });

  testWidgets('from the editor it goes into the open project', (t) async {
    final u = await Ui.open(t);
    u.c.read(downloadSettingsProvider.notifier).addTeam({'UCthu': 'Kênh thử'});
    await u.tap(key('aspect-16:9'));
    await u.until(() => find.byType(EditorScreen).evaluate().isNotEmpty);
    await u.settle();
    await u.tap(key('media-from-link'));
    await t.enterText(key('link-text'), 'https://youtu.be/$a');
    await t.pump();
    await u.tap(key('link-analyze'));
    await u.until(
      () => key('link-start').evaluate().isNotEmpty && u.enabled('link-start'),
    );
    await u.tap(key('link-start'));
    await u.until(
      () =>
          u.state.items.single.status == DownloadStatus.done &&
          u.state.items.single.handled,
    );
    expect(
      find.textContaining(p.basename(u.state.items.single.path!)),
      findsWidgets,
    );
    await u.close();
  });

  testWidgets('one message when the downloader is out of date', (t) async {
    final u = await Ui.open(t);
    const odd = DownloadFailure(DownloadError.source, extractor: true);
    u.tool.answers[a] = odd;
    u.tool.answers['jNQXAC9IVRw'] = odd;
    await u.paste('https://youtu.be/$a');
    await u.tap(key('link-cancel'));
    await u.until(() => u.state.outdated);
    await u.settle();
    expect(key('dl-outdated'), findsOneWidget);
    expect(find.textContaining('liên hệ người phụ trách'), findsOneWidget);
    await u.close();
  });

  testWidgets('settings', (t) async {
    final u = await Ui.open(t);
    await u.tap(key('dl-settings'));
    await u.until(
      () => find.textContaining('2026.12.12').evaluate().isNotEmpty,
    );
    await u.tap(find.text('Theo tiêu đề'));
    await u.tap(find.text('3'));
    expect(u.c.read(downloadSettingsProvider).atOnce, 3);
    await u.close();
  });

  testWidgets('a phone says where it can be done', (t) async {
    final u = await Ui.open(t, size: const Size(400, 860), desktop: false);
    expect(find.textContaining('chỉ có trên máy tính'), findsWidgets);
    expect(t.takeException(), isNull);
    await u.close();
  });

  testWidgets('a narrow window reaches the queue; nothing overflows', (
    t,
  ) async {
    final u = await Ui.open(t, size: const Size(620, 800));
    await u.paste('https://youtu.be/$a');
    await u.tap(key('link-rights'));
    await u.tap(key('link-start'));
    expect(key('downloads-dialog'), findsOneWidget);
    await u.until(() => u.state.items.single.status == DownloadStatus.done);
    expect(t.takeException(), isNull);
    await u.close();
  });
}
