// A downloader that is played by the tests: small files, no network.
import 'dart:async';
import 'dart:io';

import 'package:autocut/core/platform/system_shell.dart';
import 'package:autocut/features/downloads/data/downloader.dart';
import 'package:autocut/features/downloads/domain/failure.dart';
import 'package:autocut/features/downloads/domain/video_info.dart';

Map<String, Object?> fmt(
  String id, {
  int? h,
  num? fps,
  String v = 'none',
  String a = 'none',
  int? size,
  String protocol = 'https',
}) => {
  'format_id': id,
  'height': h,
  'width': h == null ? null : h * 16 ~/ 9,
  'fps': fps,
  'vcodec': v,
  'acodec': a,
  'filesize': size,
  'protocol': protocol,
};

/// 100 seconds, a live that began 2026-11-28 20:30 UTC.
Map<String, Object?> rawVideo({
  String id = 'abcdefghij1',
  String title = 'Buổi live thử',
  int soundSize = 150,
}) => {
  'id': id,
  'title': title,
  'channel': 'Kênh thử',
  'channel_id': 'UCthu',
  'duration': 100,
  'live_status': 'was_live',
  'availability': 'public',
  'release_timestamp':
      DateTime.utc(2026, 11, 28, 20, 30).millisecondsSinceEpoch ~/ 1000,
  'timestamp': DateTime.utc(2026, 11, 29).millisecondsSinceEpoch ~/ 1000,
  'formats': [
    fmt('sb0', h: 180, protocol: 'mhtml'),
    fmt('139', a: 'mp4a.40.5', size: 60),
    {...fmt('140-drc', a: 'mp4a.40.2', size: 151), 'abr': 129},
    {...fmt('140', a: 'mp4a.40.2', size: soundSize), 'abr': 129},
    fmt('251', a: 'opus', size: 140),
    fmt('18', h: 360, fps: 30, v: 'avc1.42001E', a: 'mp4a.40.2', size: 700),
    fmt('134', h: 360, fps: 30, v: 'avc1.4D401E', size: 300),
    fmt('136', h: 720, fps: 30, v: 'avc1.4D401F', size: 1300),
    fmt('298', h: 720, fps: 60, v: 'avc1.4D4020', size: 2100),
    fmt('312', h: 1080, fps: 60, v: 'avc1.64002A', protocol: 'm3u8_native'),
    fmt('299', h: 1080, fps: 60, v: 'avc1.64002A', size: 3000),
    fmt('303', h: 1080, fps: 60, v: 'vp9', size: 4000),
    fmt('308', h: 1440, fps: 60, v: 'vp9', size: 9000),
  ],
};

/// Every byte of its files counts as a second for the fake engine, so both
/// are 100 bytes for a video of 100 seconds.
class FakeDownloader implements Downloader {
  String tool = '2026.12.12';

  /// Answers by video; the rest gets [rawVideo].
  final Map<String, Object> answers = {};

  /// Thrown by the next fetches, in order; null = that one works.
  final List<DownloadFailure?> fetchFailures = [];

  /// Fetches wait for [go] after half of the bytes.
  bool hold = false;
  Completer<void> _go = Completer();

  void Function()? onFetch;

  final List<String> calls = [];
  int running = 0, most = 0;
  int videoBytes = 100, soundBytes = 100;

  void go() {
    hold = false;
    _go.complete();
    _go = Completer();
  }

  @override
  Future<String?> version() async => tool;

  @override
  Fetch<VideoInfo> analyze(String videoId, {String? saveTo}) {
    calls.add('analyze $videoId');
    Future<VideoInfo> go() async {
      await Future<void>.delayed(Duration.zero);
      final a = answers[videoId] ?? rawVideo(id: videoId, soundSize: 100);
      if (a is DownloadFailure) throw a;
      if (saveTo != null) File(saveTo).writeAsStringSync('{}');
      return VideoInfo.parse((a as Map).cast());
    }

    return Fetch(go(), () async {});
  }

  @override
  Fetch<void> fetch(
    String videoId,
    StreamPick stream,
    String file, {
    String? info,
    void Function(FetchProgress)? onProgress,
  }) {
    final part = File('$file.part');
    final had = part.existsSync() ? part.lengthSync() : 0;
    calls.add('fetch $videoId ${stream.formatId} from $had');
    onFetch?.call();
    final stopped = Completer<void>();
    final ended = Completer<void>();
    final size = file.endsWith('.m4a') ? soundBytes : videoBytes;
    Future<void> go() async {
      running++;
      most = running > most ? running : most;
      try {
        await Future<void>.delayed(Duration.zero);
        final failure = fetchFailures.isEmpty
            ? null
            : fetchFailures.removeAt(0);
        if (had < size ~/ 2) {
          part.writeAsBytesSync(List.filled(size ~/ 2, 1));
        }
        onProgress?.call(FetchProgress(size ~/ 2, total: size, speed: 1000));
        if (failure != null) throw failure;
        if (hold) await Future.any([_go.future, stopped.future]);
        if (stopped.isCompleted) throw const DownloadStopped();
        part.writeAsBytesSync(List.filled(size, 1));
        part.renameSync(file);
        onProgress?.call(FetchProgress(size, total: size, speed: 1000));
      } finally {
        running--;
        ended.complete();
      }
    }

    return Fetch(go(), () async {
      if (!stopped.isCompleted) stopped.complete();
      await ended.future;
    });
  }

  @override
  Fetch<String?> subtitles(String videoId, String kind, String base) {
    calls.add('subtitles $videoId');
    final path = '$base.vi.$kind';
    File(path).writeAsStringSync('1');
    return Fetch(Future.value(path), () async {});
  }
}

class FakeShell implements SystemShell {
  FakeShell(this.folder);

  final String folder;
  int awake = 0;
  int? free;
  String? revealed;

  @override
  Future<String?> pickFolder({String? initial, String? title}) async => null;
  @override
  Future<void> openFile(String path) async {}
  @override
  Future<void> revealInFolder(String path) async => revealed = path;
  @override
  int? freeBytes(String dir) => free;
  @override
  void keepAwake(bool on) => awake += on ? 1 : -1;
  @override
  String defaultExportFolder() => folder;
}
