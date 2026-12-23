// State of the AI control channel shown in the app (F-075).

import 'package:flutter/foundation.dart';

enum AiMode {
  off,
  read,
  edit;

  static AiMode parse(Object? s) =>
      values.firstWhere((m) => m.name == s, orElse: () => off);
}

enum AiServerStatus { off, starting, on, failed }

/// What the user is asked about.
enum AiConfirmKind {
  connect,
  deleteClips,
  setAspect,
  setFps,
  forceRelink,
  openProject,
  closeProject;

  /// The dialog offers "allow for this session" (F-075 AC 35); opening or
  /// closing a project is asked every time.
  bool get canRemember => switch (this) {
    deleteClips || setAspect || setFps || forceRelink => true,
    connect || openProject || closeProject => false,
  };
}

@immutable
class AiConfirm {
  const AiConfirm({
    required this.id,
    required this.client,
    required this.kinds,
    this.clips = 0,
    this.duration = Duration.zero,
    this.percent = 0,
    this.value,
    this.exporting = false,
  });

  final int id;
  final String client;
  final Set<AiConfirmKind> kinds;

  /// [AiConfirmKind.deleteClips]: what disappears.
  final int clips;
  final Duration duration;
  final int percent;

  /// New aspect or fps, or the name of the project.
  final String? value;

  /// An export is running and would be stopped.
  final bool exporting;
}

@immutable
class AiClientInfo {
  const AiClientInfo(this.id, this.name);

  final int id;
  final String name;
}

enum AiExportState { running, done, failed, cancelled }

@immutable
class AiExport {
  const AiExport({
    required this.id,
    required this.client,
    required this.path,
    this.state = AiExportState.running,
    this.progress = 0,
    this.eta,
    this.fallback = false,
    this.result,
    this.error,
  });

  /// Engine task id.
  final int id;
  final String client;
  final String path;
  final AiExportState state;
  final double progress;
  final Duration? eta;

  /// The hardware encoder failed and the software one took over.
  final bool fallback;
  final Map<String, Object?>? result;
  final String? error;

  bool get running => state == AiExportState.running;

  AiExport copyWith({
    AiExportState? state,
    double? progress,
    Duration? eta,
    bool? fallback,
    Map<String, Object?>? result,
    String? error,
  }) => AiExport(
    id: id,
    client: client,
    path: path,
    state: state ?? this.state,
    progress: progress ?? this.progress,
    eta: eta,
    fallback: fallback ?? this.fallback,
    result: result ?? this.result,
    error: error ?? this.error,
  );
}

@immutable
class AiControlState {
  const AiControlState({
    this.supported = false,
    this.mode = AiMode.off,
    this.status = AiServerStatus.off,
    this.askOnConnect = false,
    this.token = '',
    this.error,
    this.clients = const [],
    this.confirms = const [],
    this.exports = const [],
  });

  /// Windows and macOS only.
  final bool supported;
  final AiMode mode;
  final AiServerStatus status;
  final bool askOnConnect;
  final String token;
  final String? error;
  final List<AiClientInfo> clients;

  /// Questions waiting for the user; the first one is on screen.
  final List<AiConfirm> confirms;
  final List<AiExport> exports;

  AiControlState copyWith({
    bool? supported,
    AiMode? mode,
    AiServerStatus? status,
    bool? askOnConnect,
    String? token,
    String? error,
    List<AiClientInfo>? clients,
    List<AiConfirm>? confirms,
    List<AiExport>? exports,
  }) => AiControlState(
    supported: supported ?? this.supported,
    mode: mode ?? this.mode,
    status: status ?? this.status,
    askOnConnect: askOnConnect ?? this.askOnConnect,
    token: token ?? this.token,
    error: error,
    clients: clients ?? this.clients,
    confirms: confirms ?? this.confirms,
    exports: exports ?? this.exports,
  );
}
