// Runs the programs of one piece of music, one after the other.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'music_generator.dart';

typedef StartProgram = Future<Process> Function(
  String exe,
  List<String> args,
  String dir,
  Map<String, String> environment,
);

Future<Process> startProgram(
  String exe,
  List<String> args,
  String dir,
  Map<String, String> environment,
) => Process.start(exe, args, workingDirectory: dir, environment: environment);

class Programs {
  Programs(this._start);

  final StartProgram _start;
  final _ended = Completer<void>();
  Process? _process;
  bool stopped = false;

  /// What the program running now, or the last one, has said.
  final log = <String>[];

  /// Its exit code; [GenStopped] when [stop] came first.
  Future<int> run(
    String exe,
    List<String> args,
    String dir, {
    Map<String, String> environment = const {},
    void Function(String line)? onLine,
  }) async {
    if (stopped) throw const GenStopped();
    log.clear();
    final Process now;
    try {
      now = _process = await _start(exe, args, dir, environment);
    } on ProcessException catch (e) {
      throw GenFailure(GenError.missing, e.message);
    }
    unawaited(now.stdin.close().catchError((Object _) {}));
    if (stopped) now.kill();
    Future<void> read(Stream<List<int>> s) => s
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .forEach((line) {
          log.add(line);
          // The first lines tell what it runs on.
          if (log.length > 400) log.removeRange(100, 300);
          if (!stopped) onLine?.call(line);
        });
    final reading = [read(now.stdout), read(now.stderr)];
    final code = await now.exitCode;
    await Future.wait(reading);
    if (stopped) throw const GenStopped();
    return code;
  }

  /// [work] as something that can be stopped; trouble with files becomes a
  /// [GenFailure].
  GenRun start(Future<String> Function() work) {
    Future<String> go() async {
      try {
        return await work();
      } on FileSystemException catch (e) {
        throw GenFailure(
          const {28, 39, 112}.contains(e.osError?.errorCode)
              ? GenError.disk
              : GenError.failed,
          e.message,
        );
      } finally {
        _ended.complete();
      }
    }

    return GenRun(go(), () async {
      stopped = true;
      _process?.kill();
      await _ended.future;
    });
  }
}
