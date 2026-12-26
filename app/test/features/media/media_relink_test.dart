// "Liên kết lại…" (F-001 6, F-073 7b): every way in, every question, and the
// other files found next to the chosen one.

import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/features/ai_control/application/ai_control.dart';
import 'package:autocut/features/ai_control/application/ai_state.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:autocut/features/editor/presentation/timeline/timeline_painter.dart';
import 'package:autocut/features/media/application/media_relink.dart';
import 'package:autocut/features/media/domain/media_item.dart';
import 'package:autocut/features/project_package/application/package_job.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../project_package/package_harness.dart';
import '../project_package/partial_harness.dart';

final _desktop = TargetPlatformVariant.only(TargetPlatform.windows);
final _phone = TargetPlatformVariant.only(TargetPlatform.iOS);

extension on PackageRig {
  String get folder => projects.single.folder;
  EditorController get editor =>
      c.read(editorControllerProvider(folder).notifier);
  EditorState get state =>
      c.read(editorControllerProvider(folder)).requireValue;
  MediaItem media(String name) => state.media.firstWhere((m) => m.name == name);

  /// A file on this disk that the fake engine reads as [seconds] long.
  String file(
    String name, {
    String dir = 'goc',
    String? fingerprint,
    num seconds = 60,
    bool audio = false,
  }) {
    final path = p.join(root.path, dir, name);
    File(path)
      ..createSync(recursive: true)
      ..writeAsStringSync('x');
    engine.registerMedia(path, {
      ...probeOf(path, seconds, audio: audio),
      'fingerprint': fingerprint ?? 'fp:D:/Videos/$name',
    });
    return path;
  }

  bool get _reading => find
      .byWidgetPredicate((w) => '${w.runtimeType}' == '_Reading')
      .evaluate()
      .isNotEmpty;

  /// Lets real files be looked at, and the answers arrive.
  Future<void> io() async {
    for (var i = 0; i < 6 || i < 200 && _reading; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      await tester.pump(const Duration(milliseconds: 40));
    }
    await settle();
  }

  /// Opens the project from the list. [partial] = it came with a "used parts
  /// only" package; [gone] = names of files that are missing.
  Future<void> open({
    bool partial = false,
    List<String> gone = const [],
    Size size = const Size(1440, 900),
  }) async {
    await tester.runAsync(() async {
      if (!partial) return liveProject();
      packages.step = Duration.zero;
      final path = await usedPackage();
      await engine.importPackage(path, projectsDir: paths.projectsDir).result;
    });
    await show(size: size);
    final card = key('project-card-$folder');
    await tester.ensureVisible(card);
    await settle();
    await tester.tap(card);
    if (defaultTargetPlatform == TargetPlatform.windows) {
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(card);
    }
    await run(1);
    expect(find.byType(EditorScreen), findsOneWidget);
    for (final name in gone) {
      engine.setOffline(editor.handle, media(name).id);
    }
    await settle();
  }

  /// Right click on a media row, then "Liên kết lại…".
  Future<void> relinkRow(String name) async {
    await tester.tap(
      key('media-row-${media(name).id}'),
      buttons: kSecondaryButton,
    );
    await settle();
    await tap('media-menu-relink');
    await io();
  }
}

void main() {
  Future<PackageRig> rigOf(WidgetTester tester) async =>
      await PackageRig.create()
        ..tester = tester;

  group('relinkMatch', () {
    MediaItem item(MediaKind kind) => MediaItem(
      id: 'm',
      kind: kind,
      locator: 'a.mp4',
      fingerprint: 'fp',
      durationFl: kind == MediaKind.image ? 0 : fl(60),
    );
    ProbeResult probe(num s, {String fp = 'other', bool audio = false}) =>
        ProbeResult({...probeOf('b', s, audio: audio), 'fingerprint': fp});

    test('the same file, another one, another length, another kind', () {
      final v = item(MediaKind.video);
      expect(relinkMatch(v, probe(60, fp: 'fp')), RelinkMatch.same);
      expect(relinkMatch(v, probe(60)), RelinkMatch.otherFile);
      expect(relinkMatch(v, probe(60.1)), RelinkMatch.otherFile);
      expect(relinkMatch(v, probe(60.11)), RelinkMatch.otherLength);
      expect(relinkMatch(v, probe(59.89)), RelinkMatch.otherLength);
      expect(relinkMatch(v, probe(60, audio: true)), RelinkMatch.otherKind);
      expect(
        relinkMatch(item(MediaKind.audio), probe(60)),
        RelinkMatch.otherKind,
      );
    });

    test('a picture has no length', () {
      final r = ProbeResult({
        ...probeOf('b', 0),
        'video': null,
        'audio': null,
        'image': {'width': 10, 'height': 10},
      });
      expect(relinkMatch(item(MediaKind.image), r), RelinkMatch.otherFile);
    });
  });

  test('fake engine: layers stay between neighbours and after 0', () async {
    final rig = await PackageRig.create();
    final dir = rig.paths.projectDir(await rig.liveProject());
    final h = (await rig.engine.openProject(dir)).handle;
    final doc = await rig.engine.getJson(h, 'project');
    final media = (doc['media']! as List).first as Map;
    final track = (doc['tracks']! as List).cast<Map>().firstWhere(
      (t) => t['type'] == 'overlay',
    );
    final first = ((track['items'] as List).single as Map)['id'] as String;
    // The layer is at 3-5 s; the next one starts at 6 s.
    final next = await rig.engine.execute(h, {
      'cmd': 'clip.insert',
      'mediaId': media['id'],
      'trackId': track['id'],
      'atFl': fl(6),
      'srcInFl': fl(30),
      'srcOutFl': fl(32),
    });
    Future<JsonMap> trim(String id, String edge, num s) => rig.engine.execute(
      h,
      {'cmd': 'clip.trim', 'clipId': id, 'edge': edge, 'deltaFl': fl(s)},
    );
    Future<JsonMap> clip(String id) => rig.engine.getJson(h, 'object:$id');

    expect((await trim(first, 'start', -10))['clamped'], 'timeline_start');
    expect((await clip(first))['startFl'], 0);
    expect((await clip(first))['srcInFl'], fl(27));
    expect((await trim(first, 'end', 10))['clamped'], 'neighbor');
    expect((await clip(first))['srcOutFl'], fl(33));
    final id = (next['created']! as List).single as String;
    expect((await trim(id, 'start', -1))['clamped'], 'neighbor');
    expect((await clip(id))['startFl'], fl(6));
    expect((await trim(id, 'end', 1)).containsKey('clamped'), isFalse);
    await rig.engine.closeProject(h);
  });

  group('partial media', () {
    testWidgets('the original: marks and limits go, one undo step', (
      tester,
    ) async {
      final rig = await rigOf(tester);
      await rig.open(partial: true);
      final before = rig.state;
      rig.picker.next = [rig.file('live.mp4')];
      await rig.relinkRow('live.mp4');
      expect(find.byKey(const ValueKey('relink-question')), findsNothing);
      expect(find.text('Đã liên kết 1 tệp'), findsOneWidget);
      expect(rig.media('live.mp4').partial, isFalse);
      // The song still is.
      expect(rig.key('partial-media'), findsOneWidget);
      final clip = rig.state.timeline.trackById('t_main')!.clips.first;
      expect(clip.available, isNull);
      expect(clip.srcInFl, fl(20));
      expect(clip.srcOutFl, fl(25));
      rig.editor.undo().ignore();
      await rig.settle();
      expect(rig.media('live.mp4').partial, isTrue);
      expect(rig.state.canUndo, before.canUndo);
      await rig.close();
    }, variant: _desktop);

    testWidgets('the others next to it follow, only the very same files', (
      tester,
    ) async {
      final rig = await rigOf(tester);
      await rig.open(partial: true);
      final live = rig.file('live.mp4');
      rig.file('nhac.mp3', audio: true, fingerprint: 'another take');
      rig.file('nhac.mp3', dir: 'goc/con', audio: true);
      rig.picker.next = [live];
      await rig.relinkRow('live.mp4');
      expect(find.text('Đã liên kết 1 tệp'), findsOneWidget);
      expect(rig.media('nhac.mp3').partial, isTrue);
      rig.editor.undo().ignore();
      await rig.settle();

      rig.file('nhac.mp3', audio: true);
      await rig.relinkRow('live.mp4');
      expect(find.text('Đã liên kết 2 tệp'), findsOneWidget);
      expect(rig.key('partial-media'), findsNothing);
      // Both in one step.
      rig.editor.undo().ignore();
      await rig.settle();
      expect(rig.state.media.every((m) => m.partial), isTrue);
      await rig.close();
    }, variant: _desktop);

    testWidgets('project info: a list, file by file', (tester) async {
      final rig = await rigOf(tester);
      await rig.open(partial: true);
      final live = rig.media('live.mp4').id, song = rig.media('nhac.mp3').id;
      await rig.tap('partial-media');
      await rig.tap('editor-relink');
      expect(rig.key('relink-list'), findsOneWidget);
      rig.picker.next = [rig.file('live.mp4')];
      await rig.tap('relink-pick-$live');
      await rig.io();
      expect(rig.key('relink-pick-$live'), findsNothing);
      expect(rig.textOf('relink-list-done'), 'Đã liên kết 1 tệp');
      // Esc or an empty choice leaves it as it is.
      rig.picker.next = [];
      await rig.tap('relink-pick-$song');
      await rig.io();
      expect(rig.key('relink-list'), findsOneWidget);
      rig.picker.next = [rig.file('nhac.mp3', dir: 'khac', audio: true)];
      await rig.tap('relink-pick-$song');
      await rig.io();
      expect(rig.key('relink-list'), findsNothing);
      expect(find.text('Đã liên kết 2 tệp'), findsOneWidget);
      expect(rig.key('partial-media'), findsNothing);
      await rig.close();
    }, variant: _desktop);

    testWidgets('right click on a clip', (tester) async {
      final rig = await rigOf(tester);
      await rig.open(partial: true);
      final painter = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<TimelineTracksPainter>()
          .single;
      final clip = rig.state.timeline.tracks
          .firstWhere((t) => t.kind == TrackKind.main)
          .clips
          .first;
      final lane = painter.layout.laneOf(clip.trackId)!;
      Future<void> menu() async {
        await tester.tapAt(
          tester.getTopLeft(find.byKey(const ValueKey('timeline-canvas'))) +
              Offset(
                painter.viewport.xOf(clip.startFl) + 30,
                lane.top - painter.viewport.scrollY + 20,
              ),
          buttons: kSecondaryButton,
        );
        await rig.settle();
      }

      rig.picker.next = [rig.file('live.mp4')];
      await menu();
      await rig.tap('clip-menu-relink');
      await rig.io();
      expect(rig.media('live.mp4').partial, isFalse);
      await menu();
      expect(rig.key('clip-menu-split'), findsOneWidget);
      expect(rig.key('clip-menu-relink'), findsNothing);
      await rig.press(LogicalKeyboardKey.escape);
      await rig.close();
    }, variant: _desktop);
  });

  group('missing files', () {
    testWidgets('banner counts clips and goes away', (tester) async {
      final rig = await rigOf(tester);
      await rig.open(gone: ['live.mp4']);
      expect(find.text('3 clip thiếu tệp'), findsOneWidget);
      rig.picker.next = [rig.file('live.mp4')];
      await rig.tap('missing-media-relink');
      await rig.io();
      expect(rig.key('missing-media-banner'), findsNothing);
      expect(rig.media('live.mp4').offline, isFalse);
      // A media that is there has no such entry.
      await tester.tap(
        rig.key('media-row-${rig.media('live.mp4').id}'),
        buttons: kSecondaryButton,
      );
      await rig.settle();
      expect(rig.key('media-menu-add'), findsOneWidget);
      expect(rig.key('media-menu-relink'), findsNothing);
      await rig.press(LogicalKeyboardKey.escape);
      await rig.close();
    }, variant: _desktop);

    testWidgets('another length: asked, cut clips are told', (tester) async {
      final rig = await rigOf(tester);
      await rig.open(gone: ['live.mp4']);
      // Clips use 20-25, 30-32 and 40-45 s.
      final short = rig.file('khac.mp4', seconds: 42);
      rig.picker.next = [short];
      await rig.relinkRow('live.mp4');
      expect(
        find.text(
          'File mới dài 0:42 — khác file cũ 1:00 (lệch 18,0 giây). '
          'Điểm cắt có thể không còn đúng nội dung.',
        ),
        findsOneWidget,
      );
      expect(rig.media('live.mp4').offline, isTrue);
      // "Chọn file khác" asks for a file again.
      await rig.tap('relink-other');
      await rig.io();
      expect(rig.picker.calls, 2);
      await rig.tap('relink-use');
      await rig.io();
      expect(
        find.textContaining('Đã liên kết 1 tệp · 1 clip bị cắt ngắn'),
        findsOneWidget,
      );
      final clips = rig.state.timeline.trackById('t_main')!.clips;
      expect(clips.last.srcOutFl, fl(42));
      rig.editor.undo().ignore();
      await rig.settle();
      expect(
        rig.state.timeline.trackById('t_main')!.clips.last.srcOutFl,
        fl(45),
      );
      await rig.close();
    }, variant: _desktop);

    testWidgets('as long but another file: said so, cancel changes nothing', (
      tester,
    ) async {
      final rig = await rigOf(tester);
      await rig.open(gone: ['live.mp4']);
      rig.picker.next = [rig.file('live-2.mp4')];
      await rig.relinkRow('live.mp4');
      expect(find.text('Đây là tệp khác'), findsOneWidget);
      expect(find.textContaining('không phải tệp gốc của live.mp4'), findsOne);
      await rig.tap('relink-cancel');
      expect(rig.media('live.mp4').offline, isTrue);
      expect(rig.state.canUndo, isFalse);
      await rig.relinkRow('live.mp4');
      await rig.tap('relink-use');
      await rig.io();
      expect(rig.media('live-2.mp4').offline, isFalse);
      await rig.close();
    }, variant: _desktop);

    testWidgets('unreadable or of another kind: a reason, no way to use it', (
      tester,
    ) async {
      final rig = await rigOf(tester);
      await rig.open(gone: ['live.mp4']);
      final bad = p.join(rig.root.path, 'hong.mp4');
      rig.engine.registerMediaError(bad, AcError.corruptFile);
      rig.picker.next = [bad];
      await rig.relinkRow('live.mp4');
      expect(find.text('hong.mp4: Tệp hỏng.'), findsOneWidget);
      expect(rig.key('relink-use'), findsNothing);
      rig.picker.next = [rig.file('bai.mp3', audio: true)];
      await rig.tap('relink-other');
      await rig.io();
      expect(
        find.textContaining('live.mp4 là Video, còn bai.mp3 là'),
        findsOneWidget,
      );
      expect(rig.key('relink-use'), findsNothing);
      await rig.tap('relink-cancel');
      expect(rig.media('live.mp4').offline, isTrue);
      await rig.close();
    }, variant: _desktop);

    testWidgets('not while a video or the package is exported', (tester) async {
      final rig = await rigOf(tester);
      await rig.open(gone: ['live.mp4']);
      rig.packages
        ..step = const Duration(milliseconds: 500)
        ..missing = {'live.mp4'};
      expect(
        rig.jobs.export(
          ExportOrder(
            folder: rig.folder,
            projectName: 'Live',
            request: PackageExportRequest(
              outputPath: '${rig.out}/a.acpkg',
              acceptMissing: true,
            ),
          ),
        ),
        isTrue,
      );
      await tester.pump();
      await rig.tap('missing-media-relink');
      expect(find.textContaining('Đang xuất gói dự án này'), findsWidgets);
      expect(rig.picker.calls, 0);
      await rig.tap('relink-stopped-ok');
      await rig.run(8);
      expect(rig.job!.phase, PackagePhase.done);

      final ai = rig.c.read(aiControlProvider.notifier);
      ai.state = ai.state.copyWith(
        exports: const [
          AiExport(id: 1, path: 'D:/x.mp4', client: 'AI', progress: 0),
        ],
      );
      await rig.tap('missing-media-relink');
      expect(find.textContaining('Đang xuất video'), findsOneWidget);
      expect(rig.picker.calls, 0);
      await rig.tap('relink-stopped-ok');
      await rig.close();
    }, variant: _desktop);

    testWidgets('phone: from the banner, two at once', (tester) async {
      final rig = await rigOf(tester);
      await rig.open(
        gone: ['live.mp4', 'nhac.mp3'],
        size: const Size(390, 844),
      );
      expect(find.text('4 clip thiếu tệp'), findsOneWidget);
      // A phone hands over copies: no folder to look in, but both were picked.
      rig.picker.next = [
        rig.file('nhac.mp3', dir: 'b', audio: true),
        rig.file('live.mp4', dir: 'a'),
      ];
      await rig.tap('missing-media-relink');
      await rig.tap('relink-pick-${rig.media('live.mp4').id}');
      await rig.io();
      expect(rig.key('relink-list'), findsNothing);
      expect(find.text('Đã liên kết 2 tệp'), findsOneWidget);
      expect(rig.key('missing-media-banner'), findsNothing);
      await rig.close();
    }, variant: _phone);
  });

  group('package export', () {
    testWidgets('relink at the missing files, then measured again', (
      tester,
    ) async {
      final rig = await rigOf(tester);
      rig.packages.missing = {'live.mp4', 'thua.mp4'};
      await tester.runAsync(rig.liveProject);
      await rig.show();
      await rig.cardMenu('menu-export-package');
      await rig.run(0.5);
      expect(rig.key('pkg-check-missingMedia'), findsOneWidget);
      rig.file('thua.mp4');
      rig.picker.next = [rig.file('live.mp4')];
      await rig.tap('pkg-relink');
      await rig.io();
      await tester.tap(
        find
            .byWidgetPredicate(
              (w) =>
                  w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith('relink-pick-'),
            )
            .first,
      );
      await rig.io();
      await rig.run(0.5);
      expect(rig.key('relink-list'), findsNothing);
      expect(rig.key('pkg-check-missingMedia'), findsNothing);
      expect(rig.textOf('pkg-relinked'), contains('Đã liên kết 2 tệp'));
      // Saved and closed again: this project is not on screen.
      expect(rig.c.read(openEditorsProvider).current, isNull);
      final saved = rig.engine.savedDoc(rig.paths.projectDir(rig.folder));
      expect('$saved', contains('goc'));
      await rig.tap('pkg-start');
      await rig.run(2);
      expect(rig.packages.exports.single.$2.acceptMissing, isFalse);
      await rig.close();
    }, variant: _desktop);
  });
}
