// Programs that make music out of a description (F-081). Each runs on this
// computer as a process of its own, so that stopping it frees everything and
// a crash of it is not one of the app. Behind [MusicGenerator] so that tests
// can play one.

import 'dart:async';

import '../domain/music_request.dart';

/// Why this computer cannot make music with a generator.
enum GenBlock {
  /// The program or its model files are not on this computer.
  missing,

  /// Less memory than the model takes.
  memory,
}

enum GenPhase { compose, sound, finish }

enum GenError { missing, memory, disk, failed }

class GenFailure implements Exception {
  const GenFailure(this.error, [this.detail = '']);

  final GenError error;
  final String detail;

  @override
  String toString() => 'GenFailure(${error.name}, $detail)';
}

class GenStopped implements Exception {
  const GenStopped();
}

typedef GenProgress = void Function(GenPhase phase, double fraction);

/// Music in the making. [file] ends with [GenStopped] after [stop].
class GenRun {
  GenRun(this.file, this.stop);

  /// Path of the finished sound file, inside the folder given.
  final Future<String> file;

  /// Ends when nothing of it runs any more.
  final Future<void> Function() stop;
}

abstract interface class MusicGenerator {
  /// Name of the model, for the source log.
  String get name;
  String get url;

  /// False: the model decides, the length asked for is only a wish.
  bool get exactLength;

  /// From where to where each step goes on the bar of the whole work.
  Map<GenPhase, (double, double)> get shares;

  /// Null = this computer can run it.
  GenBlock? check();

  GenRun generate(MusicRequest request, String dir, {GenProgress? onProgress});
}
