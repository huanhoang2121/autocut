// The fake engine plays the contract (m3-package-used-ranges.md), and the
// controller passes its answers on.

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/media_ranges.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package_harness.dart';
import 'partial_harness.dart';

void main() {
  late PackageRig rig;
  setUp(() async {
    rig = await PackageRig.create();
    rig.packages.step = Duration.zero;
  });

  Future<String> imported() async =>
      (await rig.engine
              .importPackage(
                await rig.usedPackage(),
                projectsDir: rig.paths.projectsDir,
              )
              .result)
          .projectDir;

  test('estimate, export, inspect and import', () async {
    final folder = await rig.liveProject();
    final dir = rig.paths.projectDir(folder);
    rig.packages.noIndex = {'nhac.mp3'};
    final e = await rig.engine
        .estimatePackage(dir, destination: rig.out)
        .result;
    expect(e.partialMedia, isFalse);
    expect(
      e.bytes[PackageKind.usedRanges],
      lessThan(e.bytes[PackageKind.full]!),
    );
    expect(e.wholeMedia.single.name, 'nhac.mp3');
    expect(e.wholeMedia.single.reason, WholeMediaReason.noIndex);

    final made = await rig.engine
        .exportPackage(
          dir,
          PackageExportRequest(
            outputPath: '${rig.out}/a.acpkg',
            kind: PackageKind.usedRanges,
          ),
        )
        .result;
    expect(made.partialMedia, isTrue);
    expect(made.bytes, e.bytes[PackageKind.usedRanges]);
    final seen = await rig.engine
        .inspectPackage(made.path, projectsDir: rig.paths.projectsDir)
        .result;
    expect(seen.kind, PackageKind.usedRanges);
    expect(seen.partialMedia, isTrue);
    // The media nothing uses stays behind.
    expect(seen.mediaCount, 2);

    final r = await rig.engine
        .importPackage(made.path, projectsDir: rig.paths.projectsDir)
        .result;
    expect(r.partialMedia, isTrue);
    final summary = await rig.engine.readProjectSummary(r.projectDir);
    expect(summary['partialMedia'], isTrue);
    final again = await rig.engine.estimatePackage(r.projectDir).result;
    expect(again.partialMedia, isTrue);
    expect(again.bytes.keys, [PackageKind.usedRanges]);
    await expectLater(
      rig.engine
          .exportPackage(
            r.projectDir,
            PackageExportRequest(outputPath: '${rig.out}/b.acpkg'),
          )
          .result,
      throwsA(isA<EngineException>()),
    );
  });

  test('all files whole: not a partial package', () async {
    final folder = await rig.project('Ngắn');
    final dir = rig.paths.projectDir(folder);
    final made = await rig.engine
        .exportPackage(
          dir,
          PackageExportRequest(
            outputPath: '${rig.out}/a.acpkg',
            kind: PackageKind.usedRanges,
          ),
        )
        .result;
    expect(made.partialMedia, isFalse);
  });

  test('an engine before ABI 0.13 knows only full packages', () async {
    rig.packages.usedRanges = false;
    final folder = await rig.liveProject();
    final e = await rig.engine
        .estimatePackage(rig.paths.projectDir(folder))
        .result;
    expect(e.bytes.keys, [PackageKind.full]);
  });

  test('edits stay inside the ranges until the media are relinked', () async {
    final h = (await rig.engine.openProject(await imported())).handle;
    Future<JsonMap> run(JsonMap c) => rig.engine.execute(h, c);
    Future<JsonMap> main() => rig.engine.getJson(h, 'track:t_main');
    JsonMap at(JsonMap t, int i) =>
        ((t['items']! as List)[i] as Map).cast<String, Object?>();

    final first = at(await main(), 0);
    final live = first['mediaId'];
    var r = await run({
      'cmd': 'clip.trim',
      'clipId': first['id'],
      'edge': 'end',
      'deltaFl': fl(10),
    });
    expect(r['clamped'], partialMediaRange);
    expect(at(await main(), 0)['srcOutFl'], fl(27));
    // The next clip follows.
    expect(at(await main(), 1)['startFl'], fl(7));
    r = await run({
      'cmd': 'clip.trim',
      'clipId': first['id'],
      'edge': 'end',
      'deltaFl': -fl(1),
    });
    expect(r.containsKey('clamped'), isFalse);

    // Without a range: the first part that is there.
    r = await run({'cmd': 'clip.insert', 'mediaId': live});
    final added = at(await main(), 2);
    expect((added['srcInFl'], added['srcOutFl']), (fl(18), fl(27)));
    // Across a gap: held to one side of it.
    r = await run({
      'cmd': 'clip.insert',
      'mediaId': live,
      'srcInFl': fl(24),
      'srcOutFl': fl(29),
    });
    expect(r['clamped'], partialMediaRange);
    expect(at(await main(), 3)['srcOutFl'], fl(27));
    // A part that is not there.
    await expectLater(
      run({
        'cmd': 'clip.insert',
        'mediaId': live,
        'srcInFl': fl(50),
        'srcOutFl': fl(55),
      }),
      throwsA(
        isA<EngineException>()
            .having((e) => e.error, 'error', AcError.mediaOffline)
            .having((e) => e.message, 'message', partialMediaRange),
      ),
    );

    await run({
      'cmd': 'media.relink',
      'mediaId': live,
      'locator': 'E:/goc/live.mp4',
      'probe': probeOf('D:/Videos/live.mp4', 60),
    });
    r = await run({
      'cmd': 'clip.trim',
      'clipId': first['id'],
      'edge': 'end',
      'deltaFl': fl(10),
    });
    expect(r.containsKey('clamped'), isFalse);
    expect(at(await main(), 0)['srcOutFl'], fl(36));
    await rig.engine.closeProject(h);
  });

  test('the controller tells once per operation', () async {
    final dir = await imported();
    final folder = dir.replaceAll(r'\', '/').split('/').last;
    final provider = editorControllerProvider(folder);
    rig.c.listen(provider, (_, _) {});
    await rig.c.read(provider.future);
    final c = rig.c.read(provider.notifier);
    var told = 0;
    c.partialMedia.listen((_) => told++);
    final errors = <EngineException>[];
    c.errors.listen(errors.add);
    Future<int> count(Future<void> Function() body) async {
      told = 0;
      await body();
      await Future<void>.delayed(Duration.zero);
      return told;
    }

    final s = rig.c.read(provider).requireValue;
    expect(s.partialMedia, isTrue);
    expect(s.media.firstWhere((m) => m.name == 'live.mp4').partial, isTrue);
    final ids = [for (final x in s.timeline.trackById('t_main')!.clips) x.id];
    JsonMap trim(String id) => {
      'cmd': 'clip.trim',
      'clipId': id,
      'edge': 'end',
      'deltaFl': fl(9),
    };
    expect(await count(() => c.trimClip(ids[0], 'end', -fl(1))), 0);
    expect(await count(() => c.trimClip(ids[0], 'end', fl(9))), 1);
    expect(await count(() => c.trimClip(ids[0], 'end', fl(9), quiet: true)), 0);
    expect(
      await count(() => c.batchResults('x', [trim(ids[0]), trim(ids[1])])),
      1,
    );
    expect(
      await count(
        () => c.transaction('x', (run) async {
          await run(trim(ids[0]));
          await run(trim(ids[1]));
        }),
      ),
      1,
    );
    // A slider sends many commands: still one operation.
    expect(
      await count(() async {
        await c.beginGesture('x');
        await c.trimClip(ids[0], 'end', fl(9));
        await c.trimClip(ids[0], 'end', fl(9));
        await c.endGesture();
      }),
      1,
    );
    expect(await count(() => c.trimClip(ids[0], 'end', fl(9))), 1);
    expect(errors, isEmpty);
  });
}
