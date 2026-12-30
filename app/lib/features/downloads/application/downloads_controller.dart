// The queue of videos from links (F-062 4–7). It belongs to the app: leaving
// a screen stops nothing. Picture and sound come as two files into a hidden
// folder inside the download folder, the engine puts them together, and only
// then the file gets its name.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/platform/app_paths.dart';
import '../../../core/platform/system_shell.dart';
import '../../../core/settings/prefs_store.dart';
import '../../editor/application/editor_controller.dart';
import '../../media/application/media_import_controller.dart';
import '../../talkshow/application/talkshow_controller.dart';
import '../data/download_store.dart';
import '../data/downloader.dart';
import '../domain/download_item.dart';
import '../domain/failure.dart';
import '../domain/file_names.dart';
import '../domain/video_info.dart';
import 'download_settings.dart';

/// Null until the folders of the app are known.
final downloaderProvider = Provider<Downloader?>((ref) {
  final paths = ref.watch(appPathsProvider).value;
  if (paths == null) return null;
  final d = YtDlp(
    executable: YtDlp.find(),
    workDir: p.join(paths.appDataDir, 'downloads'),
  );
  d.cleanUp();
  return d;
});

/// The platform can be reached.
final onlineCheckProvider = Provider<Future<bool> Function()>(
  (ref) => () async {
    try {
      final s = await Socket.connect(
        'www.youtube.com',
        443,
        timeout: const Duration(seconds: 5),
      );
      s.destroy();
      return true;
    } on SocketException {
      return false;
    }
  },
);

class DownloadTiming {
  const DownloadTiming({
    this.retries = const [
      Duration(seconds: 5),
      Duration(seconds: 15),
      Duration(seconds: 45),
    ],
    this.poll = const Duration(seconds: 15),
  });

  final List<Duration> retries;

  /// How often to look whether the network is back.
  final Duration poll;
}

final downloadTimingProvider = Provider<DownloadTiming>(
  (ref) => const DownloadTiming(),
);

/// What changes many times a second and is not kept.
@immutable
class LiveNumbers {
  const LiveNumbers({this.speed, this.merge, this.retryAt, this.attempt = 0});

  final double? speed;

  /// 0–1 while the file is put together.
  final double? merge;

  /// Null while it only waits for the network to come back.
  final DateTime? retryAt;
  final int attempt;
}

@immutable
class DownloadsState {
  const DownloadsState({
    this.loaded = false,
    this.items = const [],
    this.live = const {},
    this.outdated = false,
  });

  final bool loaded;

  /// Queue order.
  final List<DownloadItem> items;
  final Map<String, LiveNumbers> live;

  /// The downloader no longer works (F-062 7): one message for all.
  final bool outdated;

  DownloadItem? operator [](String? id) =>
      items.where((i) => i.id == id).firstOrNull;

  /// What the queue shows: what goes on, what waits, then what ended.
  List<DownloadItem> get queue {
    int rank(DownloadItem i) => switch (i.status) {
      DownloadStatus.downloading ||
      DownloadStatus.merging ||
      DownloadStatus.waitingNetwork => 0,
      DownloadStatus.done || DownloadStatus.failed => 2,
      _ => 1,
    };
    final shown = [
      for (final i in items)
        if (!i.hidden) i,
    ];
    return [
      for (final i in shown)
        if (rank(i) == 0) i,
      for (final i in shown)
        if (rank(i) == 1) i,
      for (final i in shown.reversed)
        if (rank(i) == 2) i,
    ];
  }

  List<DownloadItem> get history => [
    for (final i in items.reversed)
      if (i.status == DownloadStatus.done) i,
  ];

  int get activeCount => items
      .where(
        (i) => i.status.active || i.status == DownloadStatus.waitingNetwork,
      )
      .length;

  /// A finished file of this video that is still there, best one first.
  DownloadItem? finished(String videoId, Quality q) => items
      .where(
        (i) =>
            i.status == DownloadStatus.done &&
            i.video.id == videoId &&
            i.quality.height == q.height &&
            i.quality.fps == q.fps &&
            i.path != null &&
            File(i.path!).existsSync(),
      )
      .lastOrNull;

  /// The same video is in the queue already.
  bool pending(String videoId, Quality q) => items.any(
    (i) =>
        !i.status.ended &&
        i.video.id == videoId &&
        i.quality.height == q.height &&
        i.quality.fps == q.fps,
  );

  DownloadsState copyWith({
    List<DownloadItem>? items,
    Map<String, LiveNumbers>? live,
    bool? outdated,
  }) => DownloadsState(
    loaded: true,
    items: items ?? this.items,
    live: live ?? this.live,
    outdated: outdated ?? this.outdated,
  );
}

/// A video the user asked for.
class DownloadOrder {
  const DownloadOrder({
    required this.video,
    required this.quality,
    required this.rights,
    required this.after,
    this.project,
    this.subtitles = false,
    this.reuse,
  });

  final VideoInfo video;
  final Quality quality;
  final String rights;
  final AfterDownload after;
  final String? project;
  final bool subtitles;

  /// Use this file instead of downloading again.
  final DownloadItem? reuse;
}

enum _Stop { pause, cancel, update, quit }

class _Job {
  _Stop? why;
  Future<void> Function()? stopNow;
  final Completer<void> ended = Completer();
  final Completer<void> _asked = Completer();

  Future<void> stop(_Stop reason) async {
    why ??= reason;
    if (!_asked.isCompleted) _asked.complete();
    await stopNow?.call();
    await ended.future;
  }

  void check() {
    if (why != null) throw const DownloadStopped();
  }

  Future<T> run<T>(Fetch<T> f) async {
    stopNow = f.stop;
    // Asked for while the one before ended.
    if (why != null) unawaited(f.stop());
    try {
      return await f.done;
    } finally {
      stopNow = null;
    }
  }

  Future<void> wait(Duration d) async {
    final timer = Completer<void>();
    final t = Timer(d, timer.complete);
    await Future.any([timer.future, _asked.future]);
    t.cancel();
    check();
  }
}

class DownloadsController extends Notifier<DownloadsState> {
  DownloadStore? _store;
  final Map<String, _Job> _jobs = {};

  /// Names of files that are being written.
  final Set<String> _reserved = {};
  Timer? _saveSoon;
  bool _awake = false;
  int _last = 0;

  static const outdatedKey = 'downloads.outdatedTool';

  /// Streams that are answered with this old are asked for again.
  static const _infoAge = Duration(hours: 3);

  Downloader? get _tool => ref.read(downloaderProvider);
  DownloadSettings get _settings => ref.read(downloadSettingsProvider);

  @override
  DownloadsState build() {
    final paths = ref.watch(appPathsProvider).value;
    ref.onDispose(() {
      _saveSoon?.cancel();
      for (final j in _jobs.values.toList()) {
        unawaited(j.stop(_Stop.quit));
      }
      if (_awake) _shell?.keepAwake(false);
    });
    _shell = ref.read(systemShellProvider);
    if (paths == null) return const DownloadsState();
    final store = _store = DownloadStore(paths.appDataDir);
    final items = store.load();
    if (items.any((i) => i.status == DownloadStatus.waitingUpdate)) {
      unawaited(_checkUpdated());
    }
    return DownloadsState(
      loaded: true,
      items: items,
      outdated: items.any((i) => i.status == DownloadStatus.waitingUpdate),
    );
  }

  SystemShell? _shell;

  /// Another downloader than the one that failed: go on with one click.
  Future<void> _checkUpdated() async {
    final prefs = await ref.read(prefsStoreProvider.future);
    final now = await _tool?.version();
    if (!ref.mounted || now == null || now == prefs.get<String>(outdatedKey)) {
      return;
    }
    prefs.set(outdatedKey, null);
    _all(DownloadStatus.waitingUpdate, DownloadStatus.paused);
    state = state.copyWith(outdated: false);
  }

  // ------------------------------------------------------------- the list

  void _put(
    String id,
    DownloadItem Function(DownloadItem) change, {
    bool save = true,
  }) {
    if (!ref.mounted) return;
    state = state.copyWith(
      items: [for (final i in state.items) i.id == id ? change(i) : i],
    );
    if (save) {
      _save();
    } else {
      _saveSoon ??= Timer(const Duration(seconds: 10), _save);
    }
  }

  void _live(String id, LiveNumbers? n) {
    if (!ref.mounted) return;
    final live = {...state.live}..remove(id);
    if (n != null) live[id] = n;
    state = state.copyWith(live: live);
  }

  void _all(DownloadStatus from, DownloadStatus to) {
    state = state.copyWith(
      items: [
        for (final i in state.items)
          i.status == from ? i.copyWith(status: to) : i,
      ],
    );
    _save();
  }

  void _save() {
    _saveSoon?.cancel();
    _saveSoon = null;
    _store?.save(state.items);
  }

  String _newId() {
    final now = DateTime.now().microsecondsSinceEpoch;
    _last = now > _last ? now : _last + 1;
    return 'd_${_last.toRadixString(36)}';
  }

  /// Puts the videos at the end of the queue.
  void add(List<DownloadOrder> orders) {
    final now = DateTime.now();
    final folder = ref.read(downloadSettingsProvider.notifier).folder;
    final made = [
      for (final o in orders)
        DownloadItem(
          id: _newId(),
          video: o.video,
          quality: o.quality,
          folder: o.reuse?.folder ?? folder,
          createdAt: now,
          rights: o.rights,
          after: o.after,
          project: o.project,
          subtitles: o.subtitles,
          status: o.reuse == null ? DownloadStatus.queued : DownloadStatus.done,
          path: o.reuse?.path,
          subtitlePath: o.reuse?.subtitlePath,
          bytes: o.reuse?.bytes,
          received: o.reuse?.received ?? 0,
          finishedAt: o.reuse?.finishedAt,
        ),
    ];
    final reused = {for (final o in orders) ?o.reuse?.id};
    state = state.copyWith(
      items: [
        for (final i in state.items)
          if (!reused.contains(i.id)) i,
        ...made,
      ],
    );
    _save();
    for (final (n, o) in orders.indexed) {
      if (o.reuse != null) unawaited(_after(made[n].id));
    }
    _pump();
  }

  void _pump() {
    if (!ref.mounted || state.outdated) return;
    for (final i in state.items) {
      if (_jobs.length >= _settings.atOnce) break;
      if (i.status == DownloadStatus.queued && !_jobs.containsKey(i.id)) {
        unawaited(_work(i.id));
      }
    }
    final busy = _jobs.isNotEmpty;
    if (busy != _awake) {
      _awake = busy;
      _shell?.keepAwake(busy);
    }
  }

  Future<void> pause(String id) async {
    if (_jobs[id] case final job?) return job.stop(_Stop.pause);
    if (state[id]?.status == DownloadStatus.queued) {
      _put(id, (i) => i.copyWith(status: DownloadStatus.paused));
    }
  }

  /// Also after a failure: goes on with what is there.
  void resume(String id) {
    final i = state[id];
    if (i == null || _jobs.containsKey(id)) return;
    if (i.status == DownloadStatus.waitingUpdate) return retryOutdated();
    _put(
      id,
      (i) => i.copyWith(
        status: DownloadStatus.queued,
        error: () => null,
        detail: '',
      ),
    );
    _pump();
  }

  /// In case it only was a bad day of the platform.
  void retryOutdated() {
    state = state.copyWith(outdated: false);
    ref.read(prefsStoreProvider).value?.set(outdatedKey, null);
    _all(DownloadStatus.waitingUpdate, DownloadStatus.queued);
    _pump();
  }

  /// Before the others that wait.
  void moveFirst(String id) {
    final i = state[id];
    if (i == null) return;
    state = state.copyWith(
      items: [
        i,
        for (final x in state.items)
          if (x.id != id) x,
      ],
    );
    _save();
  }

  /// Stops it and removes what is there of an unfinished one. The file of a
  /// finished one stays.
  Future<void> remove(String id) async {
    await _jobs[id]?.stop(_Stop.cancel);
    if (!ref.mounted) return;
    final i = state[id];
    if (i == null) return;
    if (i.status != DownloadStatus.done) await _clear(i);
    if (!ref.mounted) return;
    state = state.copyWith(
      items: [
        for (final x in state.items)
          if (x.id != id) x,
      ],
    );
    _live(id, null);
    _save();
    _pump();
  }

  void hide(String id) => _put(id, (i) => i.copyWith(hidden: true));

  /// Removes a finished file with its subtitles, and the entry. Throws
  /// [FileSystemException].
  Future<void> deleteFile(String id) async {
    final i = state[id];
    if (i == null || i.status != DownloadStatus.done) return;
    for (final path in [?i.path, ?i.subtitlePath]) {
      final f = File(path);
      if (await f.exists()) await f.delete();
    }
    // Other entries of the same file.
    if (!ref.mounted) return;
    state = state.copyWith(
      items: [
        for (final x in state.items)
          if (x.id != id && (x.path == null || x.path != i.path)) x,
      ],
    );
    _save();
  }

  // ------------------------------------------------------------- analysis

  /// Always there and always public; only its details are read.
  static const _knownVideo = 'jNQXAC9IVRw';

  /// Details of a video. A failure that may come from the downloader itself
  /// is checked with another video first (F-062 7).
  Future<VideoInfo> analyze(String videoId, {String? saveTo}) =>
      _analyze(videoId, saveTo: saveTo, run: (f) => f.done);

  Future<VideoInfo> _analyze(
    String videoId, {
    String? saveTo,
    required Future<VideoInfo> Function(Fetch<VideoInfo>) run,
  }) async {
    final tool = _tool;
    if (tool == null) throw const DownloadFailure(DownloadError.toolMissing);
    try {
      return await run(tool.analyze(videoId, saveTo: saveTo));
    } on DownloadFailure catch (e) {
      if (!e.extractor) rethrow;
    }
    // Once more, in case it passes by itself.
    try {
      return await run(tool.analyze(videoId, saveTo: saveTo));
    } on DownloadFailure catch (e) {
      if (!e.extractor) rethrow;
      try {
        await run(tool.analyze(_knownVideo));
      } on DownloadFailure catch (known) {
        if (known.extractor) {
          final all = DownloadFailure(
            DownloadError.outdated,
            detail: e.detail,
            step: e.step,
          );
          await _nowOutdated(videoId, all);
          throw all;
        }
        if (known.error == DownloadError.network) rethrow;
      }
      await _log(videoId, e);
      rethrow;
    }
  }

  Future<void> _nowOutdated(String videoId, DownloadFailure e) async {
    final version = await _tool?.version();
    if (!ref.mounted) return;
    (await ref.read(prefsStoreProvider.future)).set(outdatedKey, version);
    await _log(videoId, e);
    if (!ref.mounted || state.outdated) return;
    state = state.copyWith(outdated: true);
    for (final j in _jobs.values.toList()) {
      unawaited(j.stop(_Stop.update));
    }
    _all(DownloadStatus.queued, DownloadStatus.waitingUpdate);
  }

  Future<void> _log(String videoId, DownloadFailure e) async {
    final version = await _tool?.version();
    _store?.log({
      'time': DateTime.now().toIso8601String(),
      'app': kAppVersion,
      'tool': version,
      'os': Platform.operatingSystem,
      'osVersion': Platform.operatingSystemVersion,
      'video': videoId,
      'step': e.step.name,
      'error': e.error.name,
      'detail': e.detail,
    });
  }

  static const kAppVersion = '0.1.0';

  /// For whoever looks after the downloader.
  Future<String> report(DownloadItem? i, {String detail = ''}) async => [
    'Autocut $kAppVersion',
    'yt-dlp ${await _tool?.version() ?? '-'}',
    '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
    if (i != null) ...['video ${i.video.id}', 'error ${i.error?.name}'],
    i?.detail ?? detail,
  ].join('\n');

  // ------------------------------------------------------------- one item

  Directory _workDir(DownloadItem i) =>
      Directory(p.join(i.folder, '.autocut-tai', i.id));

  Future<void> _clear(DownloadItem i) async {
    final dir = _workDir(i);
    for (var n = 0; n < 5; n++) {
      try {
        if (await dir.exists()) await dir.delete(recursive: true);
        // Fails while there are others, which is right.
        if (await dir.parent.exists()) await dir.parent.delete();
        return;
      } on FileSystemException {
        if (!await dir.exists()) return;
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }
  }

  Future<void> _work(String id) async {
    final job = _jobs[id] = _Job();
    _put(id, (i) => i.copyWith(status: DownloadStatus.downloading));
    var tries = 0;
    var best = state[id]!.received;
    try {
      while (true) {
        try {
          await _streams(id, job);
          break;
        } on DownloadFailure catch (e) {
          if (!e.error.passing) rethrow;
          job.check();
          // It got further since: that counts as a new start.
          final now = state[id]?.received ?? 0;
          if (now > best) tries = 0;
          best = now;
          await _waitForNetwork(id, job, tries++);
        }
      }
      await _merge(id, job);
    } on DownloadStopped {
      if (ref.mounted && job.why != _Stop.cancel) {
        _put(
          id,
          (i) => i.copyWith(
            status: job.why == _Stop.update
                ? DownloadStatus.waitingUpdate
                : DownloadStatus.paused,
          ),
        );
      }
    } on DownloadFailure catch (e) {
      if (ref.mounted) await _failed(id, e);
    } on FileSystemException catch (e) {
      if (ref.mounted) {
        final full = const {28, 112, 39}.contains(e.osError?.errorCode);
        await _failed(
          id,
          DownloadFailure(
            full ? DownloadError.diskFull : DownloadError.folder,
            detail: e.osError?.message ?? e.message,
            step: DownloadStep.download,
          ),
        );
      }
    } finally {
      _jobs.remove(id);
      if (!job.ended.isCompleted) job.ended.complete();
      if (ref.mounted) {
        _live(id, null);
        _pump();
      }
    }
    if (ref.mounted && state[id]?.status == DownloadStatus.done) {
      await _after(id);
    }
  }

  Future<void> _failed(String id, DownloadFailure e) async {
    const gone = {
      DownloadError.unavailable,
      DownloadError.private,
      DownloadError.membersOnly,
      DownloadError.region,
      DownloadError.loginRequired,
      DownloadError.ageRestricted,
      DownloadError.noAudio,
      DownloadError.incomplete,
      DownloadError.merge,
    };
    final i = state[id];
    // What is there is of no use any more.
    if (i != null && gone.contains(e.error)) await _clear(i);
    if (!ref.mounted) return;
    _put(
      id,
      (i) => i.copyWith(
        status: switch (e.error) {
          DownloadError.diskFull => DownloadStatus.paused,
          DownloadError.outdated => DownloadStatus.waitingUpdate,
          _ => DownloadStatus.failed,
        },
        error: () => e.error,
        detail: e.detail,
        received: gone.contains(e.error) ? 0 : null,
      ),
    );
  }

  Future<void> _waitForNetwork(String id, _Job job, int tries) async {
    final timing = ref.read(downloadTimingProvider);
    void show(LiveNumbers n) {
      _put(id, (i) => i.copyWith(status: DownloadStatus.waitingNetwork));
      _live(id, n);
    }

    if (tries < timing.retries.length) {
      final d = timing.retries[tries];
      show(LiveNumbers(retryAt: DateTime.now().add(d), attempt: tries + 1));
      await job.wait(d);
    } else {
      show(const LiveNumbers());
      final online = ref.read(onlineCheckProvider);
      do {
        await job.wait(timing.poll);
      } while (!await online());
      job.check();
    }
    _live(id, null);
    _put(id, (i) => i.copyWith(status: DownloadStatus.downloading));
  }

  static const _videoFile = 'v.mp4', _soundFile = 'a.m4a';

  /// Both streams, as far as they are not there yet.
  Future<void> _streams(String id, _Job job) async {
    final dir = _workDir(state[id]!);
    for (var left = 3; ; left--) {
      try {
        await dir.create(recursive: true);
        break;
      } on FileSystemException {
        // Another download that just ended took the empty parent away.
        if (left == 0) rethrow;
      }
    }
    final info = File(p.join(dir.path, 'info.json'));
    final stat = await info.stat();
    var fresh =
        stat.type != FileSystemEntityType.notFound &&
        DateTime.now().difference(stat.modified) < _infoAge;
    for (var again = false; ; again = true) {
      if (!fresh) await _renew(id, job, dir, info.path);
      job.check();
      try {
        await _fetchAll(id, job, dir, info.path);
        return;
      } on DownloadFailure catch (e) {
        // Addresses end after a while, or with another network: ask anew,
        // once. The analysis tells when it is the downloader itself.
        if (!e.extractor) rethrow;
        if (again) {
          await _log(state[id]!.video.id, e);
          rethrow;
        }
        fresh = false;
      }
    }
  }

  /// Asks for the addresses again. The quality stays when it still is there;
  /// parts of a stream that is another one now are removed.
  Future<void> _renew(String id, _Job job, Directory dir, String info) async {
    final was = state[id]!;
    final v = await _analyze(was.video.id, saveTo: info, run: job.run);
    if (!ref.mounted) throw const DownloadStopped();
    final q = was.quality.soundOnly
        ? v.sound
        : v.qualities
                  .where(
                    (q) =>
                        q.height == was.quality.height &&
                        q.fps == was.quality.fps,
                  )
                  .firstOrNull ??
              v.pick(was.quality.height!);
    if (q == null) throw const DownloadFailure(DownloadError.noFormat);
    Future<void> compare(StreamPick? a, StreamPick? b, String file) async {
      if (a?.formatId == b?.formatId && a?.bytes == b?.bytes) return;
      for (final f in [file, '$file.part']) {
        final x = File(p.join(dir.path, f));
        if (await x.exists()) await x.delete();
      }
    }

    await compare(was.quality.video, q.video, _videoFile);
    await compare(was.quality.audio, q.audio, _soundFile);
    _put(id, (i) => i.copyWith(quality: q));
  }

  Future<void> _fetchAll(
    String id,
    _Job job,
    Directory dir,
    String info,
  ) async {
    final item = state[id]!;
    var before = 0;
    for (final (stream, name) in [
      (item.quality.video, _videoFile),
      (item.quality.audio, _soundFile),
    ]) {
      if (stream == null) continue;
      job.check();
      final file = File(p.join(dir.path, name));
      if (!await file.exists()) {
        final base = before;
        await job.run(
          _tool!.fetch(
            item.video.id,
            stream,
            file.path,
            info: info,
            onProgress: (n) {
              if (job.why != null) return;
              _put(
                id,
                (i) => i.copyWith(received: base + n.received),
                save: false,
              );
              _live(id, LiveNumbers(speed: n.speed));
            },
          ),
        );
        job.check();
        if (!await file.exists()) {
          throw const DownloadFailure(
            DownloadError.source,
            detail: 'no file',
            step: DownloadStep.download,
            extractor: true,
          );
        }
      }
      before += await file.length();
      _put(id, (i) => i.copyWith(received: before));
    }
  }

  Future<void> _merge(String id, _Job job) async {
    job.check();
    final item = state[id]!;
    DownloadFailure bad(DownloadError e, [String detail = '']) =>
        DownloadFailure(e, detail: detail, step: DownloadStep.merge);
    _live(id, const LiveNumbers(merge: 0));
    _put(id, (i) => i.copyWith(status: DownloadStatus.merging));
    final engine = await ref.read(engineProvider.future);
    if (!engine.canRemux) throw bad(DownloadError.merge, 'engine');
    final work = _workDir(item).path;
    final (sub, names) = namesFor(item.video, _settings.names);
    final folder = Directory(
      sub.isEmpty ? item.folder : p.join(item.folder, sub),
    );
    await folder.create(recursive: true);
    final target = freePath(
      folder.path,
      names,
      item.quality.soundOnly ? '.m4a' : '.mp4',
      (f) => _reserved.contains(f.toLowerCase()) || File(f).existsSync(),
      p.join,
    );
    _reserved.add(target.toLowerCase());
    final RemuxResult r;
    try {
      job.check();
      final task = engine.remux([
        if (item.quality.video != null) p.join(work, _videoFile),
        if (item.quality.audio != null) p.join(work, _soundFile),
      ], target);
      job.stopNow = () => engine.cancelTask(task.id);
      final news = task.progress.listen(
        (e) => _live(id, LiveNumbers(merge: e.progress)),
        onError: (_) {},
      );
      try {
        r = await task.result;
      } finally {
        job.stopNow = null;
        unawaited(news.cancel());
      }
    } on TaskCancelledException {
      throw const DownloadStopped();
    } on EngineException catch (e) {
      throw bad(
        e.error == AcError.diskFull
            ? DownloadError.diskFull
            : DownloadError.merge,
        e.message ?? e.error.wireName,
      );
    } finally {
      _reserved.remove(target.toLowerCase());
    }

    // The sound is there and as long as the picture, and nothing is cut off.
    const slack = 2 * Flicks.perSecond;
    final wanted = item.video.duration.inSeconds * Flicks.perSecond;
    final problem =
        r.audioFl == 0 ||
            (!item.quality.soundOnly && r.videoFl - r.audioFl > slack)
        ? DownloadError.noAudio
        : wanted > 0 && wanted - r.durationFl > 5 * Flicks.perSecond
        ? DownloadError.incomplete
        : null;
    if (problem != null) {
      await File(target).delete();
      throw bad(
        problem,
        'video ${r.videoFl ~/ Flicks.perSecond} s, '
        'sound ${r.audioFl ~/ Flicks.perSecond} s, '
        'expected ${item.video.duration.inSeconds} s',
      );
    }
    String? subtitles;
    if (item.subtitles && item.video.subtitles != null && job.why == null) {
      try {
        subtitles = await job.run(
          _tool!.subtitles(
            item.video.id,
            item.video.subtitles!,
            p.withoutExtension(target),
          ),
        );
      } on Exception {
        // The video is what counts; the entry shows that there are none.
      }
    }
    await _clear(item);
    if (!ref.mounted) return;
    _put(
      id,
      (i) => i.copyWith(
        status: DownloadStatus.done,
        path: () => target,
        subtitlePath: subtitles,
        bytes: r.bytes,
        finishedAt: DateTime.now(),
        error: () => null,
        detail: '',
      ),
    );
  }

  // ------------------------------------------------------------ afterwards

  /// What can be done without taking the user away from what they do. The
  /// rest is a button on the entry.
  Future<void> _after(String id) async {
    final i = state[id];
    final path = i?.path;
    if (i == null || path == null || i.handled) return;
    if (i.after == AfterDownload.thisProject && i.project != null) {
      await addToProject(id, i.project!);
    } else if (i.after == AfterDownload.talkshow && !i.quality.soundOnly) {
      final r = await ref.read(talkshowControllerProvider.notifier).addFiles([
        path,
      ]);
      if (ref.mounted && r.first != null) done(id);
    }
  }

  void done(String id) => _put(id, (i) => i.copyWith(handled: true));

  /// Into the media of [project] when that is open now. False = it is not.
  Future<bool> addToProject(String id, String project) async {
    final path = state[id]?.path;
    if (path == null || !ref.read(editorControllerProvider(project).exists)) {
      return false;
    }
    final keep = ref.listen(mediaImportProvider(project), (_, _) {});
    try {
      final r = await ref
          .read(mediaImportProvider(project).notifier)
          .importLocators([path]);
      final ok = r != null && r.added + r.reused > 0;
      if (ok && ref.mounted) done(id);
      return ok;
    } finally {
      keep.close();
    }
  }
}

final downloadsProvider = NotifierProvider<DownloadsController, DownloadsState>(
  DownloadsController.new,
);

/// Queues on screen: the bar at the bottom is not needed then.
final downloadViewsProvider = Provider<ValueNotifier<int>>(
  // Not disposed here: a screen may go in the same frame as the app.
  (ref) => ValueNotifier(0),
);
