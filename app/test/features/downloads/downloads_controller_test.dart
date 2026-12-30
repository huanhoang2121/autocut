// F-062 4–7: the queue, with a played downloader and the fake engine.
import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/platform/system_shell.dart';
import 'package:autocut/core/settings/prefs_store.dart';
import 'package:autocut/features/downloads/application/download_settings.dart';
import 'package:autocut/features/downloads/application/downloads_controller.dart';
import 'package:autocut/features/downloads/domain/download_item.dart';
import 'package:autocut/features/downloads/domain/failure.dart';
import 'package:autocut/features/downloads/domain/file_names.dart';
import 'package:autocut/features/downloads/domain/video_info.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';
import 'download_fakes.dart';

class Rig {
  Rig(this.root, this.tool, this.engine, this.shell) {
    c = ProviderContainer(
      overrides: [
        ...tempAppOverrides(root),
        engineProvider.overrideWith((ref) async => engine),
        systemShellProvider.overrideWithValue(shell),
        downloaderProvider.overrideWithValue(tool),
        onlineCheckProvider.overrideWithValue(() async => online),
        downloadTimingProvider.overrideWithValue(
          const DownloadTiming(
            retries: [
              Duration(milliseconds: 5),
              Duration(milliseconds: 5),
              Duration(milliseconds: 5),
            ],
            poll: Duration(milliseconds: 10),
          ),
        ),
      ],
    );
  }

  static Future<Rig> make({Directory? root, FakeDownloader? tool}) async {
    final r = root ?? makeTempRoot();
    final engine = FakeEngine();
    await engine.initialize(
      EngineConfig(
        appDataDir: '${r.path}/Autocut',
        cacheDir: '${r.path}/Autocut/Cache',
      ),
    );
    final rig = Rig(
      r,
      tool ?? FakeDownloader(),
      engine,
      FakeShell(p.join(r.path, 'phim')),
    );
    await rig.c.read(prefsStoreProvider.future);
    rig.c.listen(downloadsProvider, (_, _) {});
    addTearDown(rig.close);
    return rig;
  }

  final Directory root;
  final FakeDownloader tool;
  final FakeEngine engine;
  final FakeShell shell;
  late final ProviderContainer c;
  bool online = false;
  bool _closed = false;

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    c.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }

  DownloadsController get ctrl => c.read(downloadsProvider.notifier);
  DownloadsState get state => c.read(downloadsProvider);
  String get folder => c.read(downloadSettingsProvider.notifier).folder;

  DownloadOrder order(
    String id, {
    AfterDownload after = AfterDownload.save,
    bool sound = false,
    Map<String, Object?> change = const {},
    DownloadItem? reuse,
  }) {
    final v = VideoInfo.parse({...rawVideo(id: id, soundSize: 100), ...change});
    return DownloadOrder(
      video: v,
      quality: sound ? v.sound! : v.pick(1080)!,
      rights: 'team',
      after: after,
      subtitles: true,
      reuse: reuse,
    );
  }

  Future<void> until(bool Function() ok) async {
    final end = DateTime.now().add(const Duration(seconds: 10));
    while (!ok()) {
      if (DateTime.now().isAfter(end)) {
        fail(
          'timeout: ${state.items.map((i) => '${i.status} ${i.error} ${i.detail}')}',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }

  DownloadItem item(String video) =>
      state.items.firstWhere((i) => i.video.id == video);
  Future<void> reach(String video, DownloadStatus s) =>
      until(() => state.items.any((i) => i.video.id == video && i.status == s));

  bool get tidy => !Directory(p.join(folder, '.autocut-tai')).existsSync();
}

const a = 'aaaaaaaaaa1', b = 'bbbbbbbbbb2', d = 'dddddddddd3';
const _net = DownloadFailure(DownloadError.network);
const _odd = DownloadFailure(
  DownloadError.source,
  detail: 'odd',
  extractor: true,
);

void main() {
  test('two at a time; named by the day; nothing is left behind', () async {
    final r = await Rig.make();
    r.tool.hold = true;
    r.ctrl.add([r.order(a), r.order(b), r.order(d)]);
    await r.until(() => r.tool.running == 2);
    expect(r.item(d).status, DownloadStatus.queued);
    expect(r.shell.awake, 1);
    await r.until(() => r.item(a).received == 50);
    r.tool.go();
    for (final v in [a, b, d]) {
      await r.reach(v, DownloadStatus.done);
    }
    expect(r.tool.most, 2);
    // Same day and same time: all three keep their file.
    expect(
      {for (final i in r.state.items) p.basename(i.path!)},
      {'11292026.mp4', '11292026_033000.mp4', '11292026_033000 (2).mp4'},
    );
    for (final i in r.state.items) {
      expect(File(i.path!).lengthSync(), 200);
      expect(p.basename(p.dirname(i.path!)), '11292026');
    }
    await r.until(() => r.shell.awake == 0);
    expect(r.tidy, isTrue);
  });

  test('pause keeps what is there, and it goes on from it', () async {
    final r = await Rig.make();
    r.tool.hold = true;
    r.ctrl.add([r.order(a)]);
    await r.until(() => r.state.items.first.received == 50);
    final id = r.state.items.first.id;
    await r.ctrl.pause(id);
    expect(r.item(a).status, DownloadStatus.paused);
    expect(r.item(a).received, 50);
    expect(r.tool.running, 0);
    r.tool.hold = false;
    r.ctrl.resume(id);
    await r.reach(a, DownloadStatus.done);
    expect(r.tool.calls, contains('fetch $a 299 from 50'));
    // The addresses were fresh: the video was read once.
    expect(r.tool.calls.where((c) => c.startsWith('analyze')), hasLength(1));
  });

  test('cancel removes the parts and the entry', () async {
    final r = await Rig.make();
    r.tool.hold = true;
    r.ctrl.add([r.order(a), r.order(b)]);
    await r.until(() => r.tool.running == 2);
    await r.ctrl.remove(r.item(a).id);
    expect(r.state.items.single.video.id, b);
    r.tool.go();
    await r.reach(b, DownloadStatus.done);
    expect(r.tidy, isTrue);
  });

  test('after the app was closed it goes on from what is there', () async {
    final one = await Rig.make();
    one.tool.hold = true;
    one.ctrl.add([one.order(a)]);
    await one.until(() => one.state.items.first.received == 50);
    await one.close();
    final two = await Rig.make(root: one.root);
    expect(two.item(a).status, DownloadStatus.paused);
    two.ctrl.resume(two.item(a).id);
    await two.reach(a, DownloadStatus.done);
    expect(two.tool.calls, contains('fetch $a 299 from 50'));
  });

  test('without a network: three tries, then it waits for it', () async {
    final r = await Rig.make();
    r.tool.fetchFailures.addAll([_net, _net, _net, _net]);
    r.ctrl.add([r.order(a)]);
    await r.until(() => r.state.live.values.any((n) => n.attempt == 3));
    await r.until(
      () =>
          r.item(a).status == DownloadStatus.waitingNetwork &&
          r.state.live[r.item(a).id]?.retryAt == null,
    );
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(r.item(a).status, DownloadStatus.waitingNetwork);
    r.online = true;
    await r.reach(a, DownloadStatus.done);
    expect(r.item(a).error, isNull);
  });

  test('an address that ended is asked for again', () async {
    final r = await Rig.make();
    r.tool.fetchFailures.add(_odd);
    r.ctrl.add([r.order(a)]);
    await r.reach(a, DownloadStatus.done);
    expect(r.tool.calls.where((c) => c == 'analyze $a'), hasLength(2));
    expect(r.tool.calls, contains('fetch $a 299 from 50'));
    expect(r.state.outdated, isFalse);
  });

  test('parts of a stream that changed are not used', () async {
    final r = await Rig.make();
    r.tool.fetchFailures.add(_odd);
    r.tool.onFetch = () {
      r.tool.answers[a] = {
        ...rawVideo(id: a),
        'formats': [
          fmt('299', h: 1080, fps: 60, v: 'avc1', size: 2999),
          fmt('140', a: 'mp4a.40.2', size: 100),
        ],
      };
    };
    r.ctrl.add([r.order(a)]);
    await r.reach(a, DownloadStatus.done);
    expect(r.tool.calls.where((c) => c == 'fetch $a 299 from 0'), hasLength(2));
  });

  test('only this video fails: the others go on', () async {
    final r = await Rig.make();
    r.tool.answers[a] = _odd;
    r.ctrl.add([r.order(a), r.order(b)]);
    await r.reach(a, DownloadStatus.failed);
    await r.reach(b, DownloadStatus.done);
    expect(r.item(a).error, DownloadError.source);
    expect(r.state.outdated, isFalse);
    final log = File(
      p.join(r.root.path, 'Autocut', 'logs', 'downloader.jsonl'),
    );
    await r.until(log.existsSync);
    expect(log.readAsStringSync(), contains(a));
  });

  test('the downloader is out of date: one message, all wait; a new one '
      'lets them go on', () async {
    final r = await Rig.make();
    for (final v in [a, b, d, 'jNQXAC9IVRw']) {
      r.tool.answers[v] = _odd;
    }
    r.ctrl.add([r.order(a), r.order(b), r.order(d)]);
    await r.until(
      () =>
          r.state.outdated &&
          r.state.items.every((i) => i.status == DownloadStatus.waitingUpdate),
    );
    // One look again at the video, and one at another.
    expect(
      r.tool.calls.where((c) => c == 'analyze $a').length,
      lessThanOrEqualTo(2),
    );
    expect(r.tool.calls.where((c) => c == 'analyze $d'), isEmpty);
    await r.until(
      () =>
          r.c
              .read(prefsStoreProvider)
              .value!
              .get<String>(DownloadsController.outdatedKey) ==
          '2026.12.12',
    );
    await r.close();

    final same = await Rig.make(root: r.root);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(same.state.outdated, isTrue);
    await same.close();

    final next = await Rig.make(
      root: r.root,
      tool: FakeDownloader()..tool = '2027.01.05',
    );
    await next.until(() => !next.state.outdated);
    expect(next.item(a).status, DownloadStatus.paused);
    next.ctrl.resume(next.item(a).id);
    await next.reach(a, DownloadStatus.done);
  });

  test('without a network the downloader is not blamed', () async {
    final r = await Rig.make();
    r.tool.answers[a] = _odd;
    r.tool.answers['jNQXAC9IVRw'] = _net;
    await expectLater(
      r.ctrl.analyze(a),
      throwsA(
        isA<DownloadFailure>().having(
          (e) => e.error,
          'error',
          DownloadError.network,
        ),
      ),
    );
    expect(r.state.outdated, isFalse);
  });

  test('a file without all of its sound is no result', () async {
    final r = await Rig.make();
    r.tool.soundBytes = 90;
    r.ctrl.add([r.order(a)]);
    await r.reach(a, DownloadStatus.failed);
    expect(r.item(a).error, DownloadError.noAudio);
    expect(
      File(p.join(r.folder, '11292026', '11292026.mp4')).existsSync(),
      isFalse,
    );
    r.tool
      ..soundBytes = 60
      ..videoBytes = 60;
    r.ctrl.resume(r.item(a).id);
    await r.until(() => r.item(a).error == DownloadError.incomplete);
    r.tool
      ..soundBytes = 100
      ..videoBytes = 100;
    r.ctrl.resume(r.item(a).id);
    await r.reach(a, DownloadStatus.done);
  });

  test('a full disk pauses it; the parts stay', () async {
    final r = await Rig.make();
    r.engine.remuxError = AcError.diskFull;
    r.ctrl.add([r.order(a)]);
    await r.until(() => r.item(a).error == DownloadError.diskFull);
    expect(r.item(a).status, DownloadStatus.paused);
    r.ctrl.resume(r.item(a).id);
    await r.reach(a, DownloadStatus.done);
    expect(r.tool.calls.where((c) => c.startsWith('fetch')), hasLength(2));
  });

  test('a video that went private on the way: told, parts removed', () async {
    final r = await Rig.make();
    r.tool.fetchFailures.add(const DownloadFailure(DownloadError.private));
    r.ctrl.add([r.order(a)]);
    await r.reach(a, DownloadStatus.failed);
    expect(r.item(a).error, DownloadError.private);
    expect(r.item(a).received, 0);
    expect(r.tidy, isTrue);
  });

  test('sound alone, names by title, subtitles next to it', () async {
    final r = await Rig.make();
    final s = r.c.read(downloadSettingsProvider.notifier);
    s.save(r.c.read(downloadSettingsProvider).copyWith(names: NameStyle.title));
    r.ctrl.add([
      r.order(
        a,
        sound: true,
        change: {
          'title': 'Chuyện: đêm?',
          'subtitles': {
            'vi': [
              {'ext': 'srt'},
            ],
          },
        },
      ),
    ]);
    await r.reach(a, DownloadStatus.done);
    expect(p.basename(r.item(a).path!), 'Chuyện đêm [$a].m4a');
    expect(p.basename(r.item(a).subtitlePath!), 'Chuyện đêm [$a].vi.srt');
  });

  test('a file that is there is used again, and can be deleted', () async {
    final r = await Rig.make();
    r.ctrl.add([r.order(a)]);
    await r.reach(a, DownloadStatus.done);
    final was = r.item(a);
    expect(r.state.finished(a, was.quality)?.id, was.id);
    r.ctrl.add([r.order(a, reuse: was)]);
    final now = r.state.items.single;
    expect(now.path, was.path);
    expect(now.status, DownloadStatus.done);
    expect(r.tool.calls.where((c) => c.startsWith('fetch')), hasLength(2));
    r.ctrl.hide(now.id);
    expect(r.state.queue, isEmpty);
    expect(r.state.history, hasLength(1));
    await r.ctrl.deleteFile(now.id);
    expect(File(was.path!).existsSync(), isFalse);
    expect(r.state.items, isEmpty);
  });
}
