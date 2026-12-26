// "Used parts only" on screen: the export dialog, the marks on imported
// projects and the trim that stops where the package ends (F-073 7b).

import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/fake_packages.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:autocut/features/editor/presentation/timeline/timeline_painter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package_harness.dart';
import 'partial_harness.dart';

final _desktop = TargetPlatformVariant.only(TargetPlatform.windows);
final _phone = TargetPlatformVariant.only(TargetPlatform.iOS);
const _limit =
    'Gói chỉ chứa một phần media — cần media gốc để làm thao tác này';

void main() {
  bool enabled(PackageRig rig, String key) =>
      rig.tester.widget<ButtonStyleButton>(rig.key(key)).onPressed != null;

  /// The export dialog of the project of [PartialRig.liveProject].
  Future<PackageRig> dialog(
    WidgetTester tester, {
    void Function(FakePackages p)? setUp,
    bool imported = false,
    Size size = const Size(1440, 900),
  }) async {
    final rig = await PackageRig.create()
      ..tester = tester;
    setUp?.call(rig.packages);
    await tester.runAsync(() async {
      if (!imported) return rig.liveProject();
      rig.packages.step = Duration.zero;
      await rig.engine
          .importPackage(
            await rig.usedPackage(),
            projectsDir: rig.paths.projectsDir,
          )
          .result;
      rig.packages.step = const Duration(milliseconds: 100);
    });
    await rig.show(size: size);
    await rig.cardMenu('menu-export-package');
    await rig.run(0.5);
    return rig;
  }

  group('export dialog', () {
    testWidgets('full first; the other kind by click and by arrow keys', (
      tester,
    ) async {
      final rig = await dialog(tester, setUp: (p) => p.noIndex = {'nhac.mp3'});
      expect(rig.textOf('pkg-kind-full'), contains('≈'));
      expect(rig.textOf('pkg-kind-used'), contains('≈'));
      expect(rig.key('pkg-check-wholeMedia'), findsNothing);
      await rig.tap('pkg-kind-used');
      expect(rig.textOf('pkg-check-wholeMedia'), contains('nhac.mp3'));
      await rig.press(LogicalKeyboardKey.arrowLeft);
      expect(rig.key('pkg-check-wholeMedia'), findsNothing);
      await rig.press(LogicalKeyboardKey.arrowRight);
      expect(rig.key('pkg-check-wholeMedia'), findsOneWidget);
      await rig.press(LogicalKeyboardKey.enter);
      await rig.run(2);
      expect(rig.packages.exports.single.$2.kind, PackageKind.usedRanges);
      expect(rig.textOf('pkg-exported-parts'), contains('phần đệm'));
      await rig.tap('pkg-done');

      // Not remembered.
      await rig.cardMenu('menu-export-package');
      await rig.run(0.5);
      await rig.tap('pkg-start');
      await rig.run(2);
      expect(rig.packages.exports.last.$2.kind, PackageKind.full);
      expect(rig.key('pkg-exported-parts'), findsNothing);
      await rig.close();
    }, variant: _desktop);

    testWidgets('too large for the drive: offers the smaller kind', (
      tester,
    ) async {
      final rig = await dialog(
        tester,
        setUp: (p) => p
          ..bytesPerMedia = 3000000000
          ..maxFileBytes = 4294967295,
      );
      expect(rig.key('pkg-check-fileTooLarge'), findsOneWidget);
      expect(enabled(rig, 'pkg-start'), isFalse);
      await rig.tap('pkg-switch-used');
      expect(rig.key('pkg-check-fileTooLarge'), findsNothing);
      expect(rig.key('pkg-check-diskOk'), findsOneWidget);
      expect(enabled(rig, 'pkg-start'), isTrue);
      await rig.close();
    }, variant: _desktop);

    testWidgets('no room for either kind: no such offer', (tester) async {
      final rig = await dialog(tester, setUp: (p) => p.freeBytes = 1000);
      expect(rig.key('pkg-check-diskLow'), findsOneWidget);
      expect(rig.key('pkg-switch-used'), findsNothing);
      await rig.tap('pkg-kind-used');
      expect(rig.key('pkg-check-diskLow'), findsOneWidget);
      expect(enabled(rig, 'pkg-start'), isFalse);
      await rig.close();
    }, variant: _desktop);

    testWidgets('an older engine: only the full package', (tester) async {
      final rig = await dialog(tester, setUp: (p) => p.usedRanges = false);
      expect(rig.textOf('pkg-kind-used'), contains('Chưa có ở bản này'));
      await rig.tap('pkg-kind-used');
      await rig.press(LogicalKeyboardKey.arrowRight);
      await rig.tap('pkg-start');
      expect(rig.packages.exports.single.$2.kind, PackageKind.full);
      await rig.close();
    }, variant: _desktop);

    testWidgets('partial project: the other kind is chosen, full is off', (
      tester,
    ) async {
      final rig = await dialog(tester, imported: true);
      expect(rig.textOf('pkg-kind-full'), contains('không có media gốc'));
      expect(rig.textOf('pkg-check-partialKept'), contains('một phần'));
      await rig.tap('pkg-kind-full');
      expect(enabled(rig, 'pkg-start'), isTrue);
      await rig.tap('pkg-start');
      expect(rig.packages.exports.single.$2.kind, PackageKind.usedRanges);
      await rig.close();
    }, variant: _desktop);

    testWidgets('phone: cards above each other', (tester) async {
      final rig = await dialog(tester, size: const Size(390, 844));
      final full = tester.getRect(rig.key('pkg-kind-full'));
      final used = tester.getRect(rig.key('pkg-kind-used'));
      expect(used.top, greaterThanOrEqualTo(full.bottom));
      expect(full.height, greaterThanOrEqualTo(64));
      await rig.tap('pkg-kind-used');
      await rig.tap('pkg-start');
      expect(rig.packages.exports.single.$2.kind, PackageKind.usedRanges);
      await rig.close();
    }, variant: _phone);
  });

  group('imported project', () {
    Future<PackageRig> editor(
      WidgetTester tester, {
      Size size = const Size(1440, 900),
      List<JsonMap> commands = const [],
    }) async {
      final rig = await PackageRig.create()
        ..tester = tester;
      late String dir;
      await tester.runAsync(() async {
        rig.packages.step = Duration.zero;
        dir =
            (await rig.engine
                    .importPackage(
                      await rig.usedPackage(),
                      projectsDir: rig.paths.projectsDir,
                    )
                    .result)
                .projectDir;
        if (commands.isEmpty) return;
        final h = (await rig.engine.openProject(dir)).handle;
        final doc = await rig.engine.getJson(h, 'project');
        final ids = [
          for (final t in doc['tracks']! as List)
            for (final c in (t as Map)['items'] as List)
              if (t['type'] != 'text') (c as Map)['id'],
        ];
        for (final c in commands) {
          await rig.engine.execute(h, {...c, 'clipIds': ids});
        }
        await rig.engine.saveProjectNow(h);
        await rig.engine.closeProject(h);
      });
      await rig.show(size: size);
      final folder = rig.projects.single.folder;
      expect(rig.textOf('from-package-$folder'), '◐ Từ gói');
      final card = rig.key('project-card-$folder');
      await tester.ensureVisible(card);
      await rig.settle();
      await tester.tap(card);
      if (defaultTargetPlatform == TargetPlatform.windows) {
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tap(card);
      }
      await rig.run(1);
      expect(find.byType(EditorScreen), findsOneWidget);
      return rig;
    }

    TimelineModel model(PackageRig rig) => rig.c
        .read(editorControllerProvider(rig.projects.single.folder))
        .requireValue
        .timeline;

    TimelineTracksPainter painter(WidgetTester tester) => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<TimelineTracksPainter>()
        .single;

    TimelineClip clipOf(PackageRig rig, TrackKind kind) =>
        model(rig).tracks.firstWhere((t) => t.kind == kind).clips.first;

    /// Drags an edge by [seconds] in small steps; [held] sees it before the
    /// button is let go.
    Future<void> drag(
      PackageRig rig,
      TrackKind kind,
      double seconds, {
      bool start = false,
      PointerDeviceKind device = PointerDeviceKind.mouse,
      void Function(TimelineTracksPainter p)? held,
    }) async {
      final tester = rig.tester;
      final clip = clipOf(rig, kind);
      final p = painter(tester);
      final lane = p.layout.laneOf(clip.trackId)!;
      final origin = tester.getTopLeft(
        find.byKey(const ValueKey('timeline-canvas')),
      );
      final x = p.viewport.xOf(start ? clip.startFl : clip.endFl);
      final from =
          origin +
          Offset(
            start ? x + 2 : x - 2,
            lane.top - p.viewport.scrollY + lane.height / 2,
          );
      final g = await tester.startGesture(from, kind: device);
      final dx = seconds * p.viewport.pxPerSecond;
      for (var i = 1; i <= 10; i++) {
        await g.moveTo(from + Offset(dx * i / 10, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      held?.call(painter(tester));
      await g.up();
      await rig.settle();
    }

    double s(int flicks) => Flicks.toSeconds(flicks);

    testWidgets('marks in the editor and in the media list', (tester) async {
      final rig = await editor(tester);
      expect(rig.key('partial-media'), findsOneWidget);
      expect(find.text('◐ live.mp4'), findsWidgets);
      await rig.tap('partial-media');
      expect(find.textContaining('◐ Media một phần'), findsNWidgets(2));
      await rig.press(LogicalKeyboardKey.escape);

      // Linked to the originals: back to normal.
      final folder = rig.projects.single.folder;
      final c = rig.c.read(editorControllerProvider(folder).notifier);
      for (final m
          in rig.c.read(editorControllerProvider(folder)).requireValue.media) {
        c.execute({
          'cmd': 'media.relink',
          'mediaId': m.id,
          'locator': 'E:/goc/${m.name}',
          'probe': probeOf(m.locator, 60, audio: m.kind.name == 'audio'),
        }).ignore();
        await rig.settle();
      }
      await rig.settle();
      expect(rig.key('partial-media'), findsNothing);
      await drag(rig, TrackKind.main, 4);
      expect(s(clipOf(rig, TrackKind.main).srcOutFl), closeTo(29, 0.2));
      expect(find.text(_limit), findsNothing);
      await rig.close();
    }, variant: _desktop);

    for (final (kind, left, right) in [
      (TrackKind.main, 18, 27),
      (TrackKind.overlay, 28, 34),
      (TrackKind.audio, 8, 16),
    ]) {
      testWidgets('trim stops while dragging: ${kind.name}', (tester) async {
        final rig = await editor(tester);
        final before = clipOf(rig, kind);
        var held = false;
        await drag(
          rig,
          kind,
          6,
          held: (p) {
            held = true;
            final trim = p.preview.trim!;
            final place = p.preview.placements[before.id]!;
            expect(trim.limitLabel, '+2,00 s · hết media trong gói');
            // Stopped before the engine was asked.
            expect(s(place.durationFl), s(before.durationFl) + 2);
            expect(trim.toFl, place.startFl + place.durationFl);
            expect(s(place.startFl - trim.fromFl), closeTo(2, 1e-6));
          },
        );
        expect(held, isTrue);
        expect(s(clipOf(rig, kind).srcOutFl), closeTo(right, 1e-6));
        expect(find.text(_limit), findsOneWidget);
        await rig.run(5);
        expect(find.text(_limit), findsNothing);

        await drag(rig, kind, -6, start: true);
        expect(s(clipOf(rig, kind).srcInFl), closeTo(left, 1e-6));
        expect(find.text(_limit), findsOneWidget);
        await rig.run(5);

        // Room is left: nothing is said.
        await drag(rig, kind, -1);
        expect(s(clipOf(rig, kind).srcOutFl), closeTo(right - 1, 0.25));
        expect(find.text(_limit), findsNothing);
        await rig.close();
      }, variant: _desktop);
    }

    testWidgets('phone: a short buzz at the limit', (tester) async {
      final rig = await editor(tester, size: const Size(390, 844));
      expect(rig.key('partial-media'), findsOneWidget);
      final buzz = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') buzz.add(call.arguments);
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final folder = rig.projects.single.folder;
      rig.c.read(editorControllerProvider(folder).notifier).select({
        clipOf(rig, TrackKind.main).id,
      });
      await rig.settle();
      await drag(rig, TrackKind.main, 5, device: PointerDeviceKind.touch);
      expect(s(clipOf(rig, TrackKind.main).srcOutFl), closeTo(27, 1e-6));
      expect(buzz, ['HapticFeedbackType.lightImpact']);
      expect(find.text(_limit), findsOneWidget);
      await rig.close();
    }, variant: _phone);

    testWidgets('a clip at another speed stops at the same place', (
      tester,
    ) async {
      final rig = await editor(
        tester,
        commands: [
          {'cmd': 'clip.set_speed', 'num': 7, 'den': 3},
        ],
      );
      for (final (kind, right) in [
        (TrackKind.main, 27),
        (TrackKind.overlay, 34),
        (TrackKind.audio, 16),
      ]) {
        final before = clipOf(rig, kind);
        expect(before.speedNum, 7);
        await drag(
          rig,
          kind,
          5,
          held: (p) {
            final d = p.preview.placements[before.id]!.durationFl;
            expect(before.toSource(d - before.durationFl), lessThan(fl(2) + 3));
          },
        );
        // The last whole frame that still fits.
        final out = s(clipOf(rig, kind).srcOutFl);
        expect(out, lessThanOrEqualTo(right));
        expect(out, greaterThan(right - 7 / 3 / 30));
        expect(find.text(_limit), findsOneWidget);
        await rig.run(5);
      }
      await rig.close();
    }, variant: _desktop);

    testWidgets('an answer from the engine is said once', (tester) async {
      final rig = await editor(tester);
      final folder = rig.projects.single.folder;
      final c = rig.c.read(editorControllerProvider(folder).notifier);
      final live = clipOf(rig, TrackKind.main);
      // Waiting for it would hold up the clock of the test.
      c.trimClip(live.id, 'end', fl(20)).ignore();
      await rig.settle();
      expect(find.text(_limit), findsOneWidget);
      await rig.run(5);
      expect(find.text(_limit), findsNothing);
      // Refused for the same reason.
      c.execute({
        'cmd': 'clip.insert',
        'mediaId': live.mediaId,
        'srcInFl': fl(50),
        'srcOutFl': fl(55),
      }).ignore();
      await rig.settle();
      expect(find.text(_limit), findsOneWidget);
      await rig.close();
    }, variant: _desktop);

    testWidgets('the package pages name what is missing', (tester) async {
      final rig = await PackageRig.create()
        ..tester = tester;
      late String path;
      await tester.runAsync(() async => path = await rig.usedPackage());
      await rig.show();
      rig.picker.next = [path];
      await rig.tap('import-package');
      await rig.run(0.5);
      expect(rig.textOf('pkg-inspected-kind'), '◐ Chỉ đoạn được dùng');
      await rig.tap('pkg-start');
      await rig.run(2);
      expect(rig.key('pkg-imported-partial'), findsOneWidget);
      await rig.close();
      expect(File(path).existsSync(), isTrue);
    }, variant: _desktop);
  });
}
