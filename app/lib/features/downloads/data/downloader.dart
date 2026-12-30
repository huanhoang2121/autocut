// The program that reads and fetches videos: yt-dlp, a file that comes with
// the app (ADR-007). It runs with nothing of the user: no settings, no
// cookies, no account. Behind [Downloader] so that tests can play one.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import '../domain/failure.dart';
import '../domain/links.dart';
import '../domain/video_info.dart';

class FetchProgress {
  const FetchProgress(this.received, {this.total, this.speed});

  /// Bytes of this stream on disk.
  final int received;
  final int? total;

  /// Bytes per second.
  final double? speed;
}

/// Something that goes on and can be stopped. [done] ends with
/// [DownloadStopped] after [stop].
class Fetch<T> {
  Fetch(this.done, this.stop);

  final Future<T> done;

  /// Ends when nothing writes any more; what is there stays.
  final Future<void> Function() stop;
}

class DownloadStopped implements Exception {
  const DownloadStopped();
}

abstract interface class Downloader {
  /// Null = this build has none.
  Future<String?> version();

  /// What there is to know about a video. Its raw answer is kept in
  /// [saveTo] for [fetch]. Fails with [DownloadFailure].
  Fetch<VideoInfo> analyze(String videoId, {String? saveTo});

  /// One stream into [file]; goes on where an earlier one ended. [info] =
  /// a fresh answer of [analyze].
  Fetch<void> fetch(
    String videoId,
    StreamPick stream,
    String file, {
    String? info,
    void Function(FetchProgress)? onProgress,
  });

  /// Vietnamese subtitles next to [base] (no extension): path, or null.
  Fetch<String?> subtitles(String videoId, String kind, String base);
}

class YtDlp implements Downloader {
  YtDlp({required this.executable, required this.workDir});

  /// Null = not part of this build.
  final String? executable;

  /// For its own files: unpacked parts of the program, a small cache.
  final String workDir;

  /// Where the build puts it (app/windows/CMakeLists.txt), or
  /// `AUTOCUT_YTDLP` while developing.
  static String? find() {
    final env = Platform.environment['AUTOCUT_YTDLP'];
    if (env != null && File(env).existsSync()) return env;
    final dir = p.dirname(Platform.resolvedExecutable);
    for (final path in [
      if (Platform.isWindows) p.join(dir, 'tools', 'yt-dlp', 'yt-dlp.exe'),
      if (Platform.isWindows) p.join(dir, 'tools', 'yt-dlp.exe'),
      if (Platform.isMacOS)
        p.join(dir, '..', 'Resources', 'tools', 'yt-dlp_macos'),
    ]) {
      if (File(path).existsSync()) return p.normalize(path);
    }
    return null;
  }

  static final _random = Random();
  String get _tmpRoot => p.join(workDir, 'tmp');

  /// Folders of runs that were cut off with the app.
  void cleanUp() {
    final dir = Directory(_tmpRoot);
    if (!dir.existsSync()) return;
    final old = DateTime.now().subtract(const Duration(days: 1));
    for (final e in dir.listSync(followLinks: false)) {
      try {
        if (e is Directory && e.statSync().modified.isBefore(old)) {
          e.deleteSync(recursive: true);
        }
      } on FileSystemException {
        // Next time.
      }
    }
  }

  List<String> get _common => [
    '--ignore-config',
    '--no-playlist',
    '--no-warnings',
    '--encoding',
    'utf-8',
    '--cache-dir',
    p.join(workDir, 'cache'),
    '--socket-timeout',
    '20',
    // Whichever of them this computer has; it also works without.
    '--js-runtimes',
    'deno',
    '--js-runtimes',
    'node',
  ];

  /// [onLine] gets what it prints while it runs; the result is all of it
  /// when there is no [onLine].
  Fetch<String> _run(
    List<String> args,
    DownloadStep step, {
    void Function(String line)? onLine,
  }) {
    Process? process;
    var stopped = false;
    final ended = Completer<void>();

    Future<String> go() async {
      final exe = executable;
      if (exe == null) {
        throw DownloadFailure(DownloadError.toolMissing, step: step);
      }
      final tmp = Directory(
        p.join(
          _tmpRoot,
          '${DateTime.now().microsecondsSinceEpoch}'
          '_${_random.nextInt(1 << 20)}',
        ),
      );
      try {
        try {
          await tmp.create(recursive: true);
          process = await Process.start(
            exe,
            [..._common, ...args],
            // It unpacks itself there; cleared below even when it was killed.
            environment: {
              'TMP': tmp.path,
              'TEMP': tmp.path,
              'TMPDIR': tmp.path,
              'PYTHONIOENCODING': 'utf-8',
            },
          );
        } on ProcessException catch (e) {
          throw DownloadFailure(
            DownloadError.toolMissing,
            detail: e.message,
            step: step,
          );
        } on FileSystemException catch (e) {
          throw DownloadFailure(
            DownloadError.folder,
            detail: e.message,
            step: step,
          );
        }
        final run = process!;
        unawaited(run.stdin.close().catchError((Object _) {}));
        if (stopped) await _kill(run);
        const utf = Utf8Decoder(allowMalformed: true);
        final out = StringBuffer();
        final err = StringBuffer();
        final reading = [
          onLine == null
              ? run.stdout.transform(utf).forEach(out.write)
              : run.stdout
                    .transform(utf)
                    .transform(const LineSplitter())
                    .forEach(onLine),
          run.stderr.transform(utf).forEach((s) {
            if (err.length < 200000) err.write(s);
          }),
        ];
        final code = await run.exitCode;
        await Future.wait(reading);
        if (stopped) throw const DownloadStopped();
        if (code != 0) throw classifyFailure('$err', step);
        return '$out';
      } finally {
        unawaited(_remove(tmp));
        ended.complete();
      }
    }

    return Fetch(go(), () async {
      stopped = true;
      if (process case final run?) await _kill(run);
      await ended.future;
    });
  }

  /// The program runs as two processes; both have to go.
  static Future<void> _kill(Process run) async {
    if (Platform.isWindows) {
      final r = await Process.run('taskkill', [
        '/PID',
        '${run.pid}',
        '/T',
        '/F',
      ]);
      if (r.exitCode != 0) run.kill();
    } else {
      run.kill();
      Timer(const Duration(seconds: 1), () => run.kill(ProcessSignal.sigkill));
    }
  }

  static Future<void> _remove(Directory dir) async {
    for (var i = 0; i < 5; i++) {
      try {
        if (await dir.exists()) await dir.delete(recursive: true);
        return;
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
    }
  }

  Fetch<T> _map<T>(Fetch<String> f, FutureOr<T> Function(String) then) =>
      Fetch(f.done.then(then), f.stop);

  String? _version;

  @override
  Future<String?> version() async {
    if (executable == null) return null;
    try {
      return _version ??= (await _run([
        '--version',
      ], DownloadStep.analyze).done).trim();
    } on DownloadFailure {
      return null;
    }
  }

  @override
  Fetch<VideoInfo> analyze(String videoId, {String? saveTo}) => _map(
    _run([
      '--skip-download',
      '--retries',
      '1',
      '--extractor-retries',
      '1',
      '--dump-single-json',
      watchUrl(videoId),
    ], DownloadStep.analyze),
    (text) async {
      final Json json;
      try {
        json = (jsonDecode(text) as Map).cast<String, Object?>();
      } on Object {
        throw const DownloadFailure(
          DownloadError.source,
          detail: 'no JSON in the answer',
          extractor: true,
        );
      }
      final info = VideoInfo.parse(json);
      if (saveTo != null) {
        await File(saveTo).parent.create(recursive: true);
        await File(saveTo).writeAsString(text);
      }
      return info;
    },
  );

  static const _mark = 'AC|';

  static FetchProgress? parseProgress(String line) {
    if (!line.startsWith(_mark)) return null;
    final f = line.substring(_mark.length).split('|');
    final received = double.tryParse(f.first)?.round();
    if (received == null) return null;
    double? at(int i) => i < f.length ? double.tryParse(f[i]) : null;
    return FetchProgress(received, total: at(1)?.round(), speed: at(2));
  }

  @override
  Fetch<void> fetch(
    String videoId,
    StreamPick stream,
    String file, {
    String? info,
    void Function(FetchProgress)? onProgress,
  }) => _run(
    [
      '--format',
      stream.formatId,
      '--output',
      file.replaceAll('%', '%%'),
      '--continue',
      '--no-mtime',
      // The engine puts the file right.
      '--fixup',
      'never',
      '--retries',
      '2',
      '--newline',
      '--progress',
      '--progress-delta',
      '0.5',
      '--progress-template',
      'download:$_mark%(progress.downloaded_bytes)s'
          '|%(progress.total_bytes)s|%(progress.speed)s',
      if (info != null) ...['--load-info-json', info] else watchUrl(videoId),
    ],
    DownloadStep.download,
    onLine: (line) {
      final now = parseProgress(line);
      if (now != null) onProgress?.call(now);
    },
  );

  @override
  Fetch<String?> subtitles(String videoId, String kind, String base) => _map(
    _run([
      '--skip-download',
      '--write-subs',
      '--sub-langs',
      'vi,vi-.*',
      '--sub-format',
      kind,
      '--output',
      base.replaceAll('%', '%%'),
      watchUrl(videoId),
    ], DownloadStep.download),
    (_) {
      final dir = Directory(p.dirname(base));
      final name = p.basename(base);
      return dir.listSync().whereType<File>().map((f) => f.path).where((f) {
        final n = p.basename(f);
        return n.startsWith('$name.vi') && n.endsWith('.$kind');
      }).firstOrNull;
    },
  );
}
