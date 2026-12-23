// The AI control channel (F-075, ADR-012): a local server that lets an AI
// assistant or a script on this computer read and edit the open project.
// Off by default; named pipe / unix socket only, never a network port.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:autocut_control/autocut_control.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/platform/app_paths.dart';
import '../../../core/settings/prefs_store.dart';
import '../../editor/application/editor_controller.dart';
import 'ai_log.dart';
import 'ai_queue.dart';
import 'ai_state.dart';
import 'ai_tools.dart';

const kAppVersion = '0.1.0';

/// Limits that tests shorten.
class AiControlTimeouts {
  const AiControlTimeouts({
    this.confirm = const Duration(seconds: 60),
    this.auth = const Duration(seconds: 5),
    this.userBusy = const Duration(seconds: 5),
    this.lockout = const Duration(seconds: 60),
  });

  final Duration confirm;
  final Duration auth;
  final Duration userBusy;
  final Duration lockout;
}

final aiControlTimeoutsProvider = Provider<AiControlTimeouts>(
  (ref) => const AiControlTimeouts(),
);

/// The channel exists on desktop only (F-075).
final aiControlSupportedProvider = Provider<bool>(
  (ref) => Platform.isWindows || Platform.isMacOS,
);

class AiControl extends Notifier<AiControlState> {
  static const _prefMode = 'aiControl.mode';
  static const _prefAsk = 'aiControl.askOnConnect';
  static const maxClients = 4;
  static const _maxFailures = 5;

  late AiLog log;
  late AiTools _tools;
  late AiEditQueue _queue;
  late ControlDirs _dirs;
  late AiControlTimeouts _timeouts;
  late OpenEditors _editors;
  PrefsStore? _prefs;

  ControlListener? _listener;
  final List<_Client> _clients = [];
  final Map<int, _Question> _questions = {};
  final List<DateTime> _failures = [];
  DateTime? _lockedUntil;
  int _nextId = 1;
  int _focusedAt = 0;
  String? _openProject;
  StreamSubscription<EngineEvent>? _engineEvents;
  Future<void> _switching = Future.value();
  bool _disposed = false;

  @override
  AiControlState build() {
    _timeouts = ref.read(aiControlTimeoutsProvider);
    _editors = ref.read(openEditorsProvider);
    log = AiLog();
    ref.onDispose(() {
      _disposed = true;
      _editors.removeListener(_onEditors);
      unawaited(_engineEvents?.cancel());
      unawaited(_stop(ControlError.appExiting));
      log.dispose();
    });
    if (!ref.read(aiControlSupportedProvider)) return const AiControlState();
    _editors.addListener(_onEditors);
    ready = _load();
    return const AiControlState(supported: true);
  }

  /// Completes when the saved mode is in effect.
  late Future<void> ready;

  Future<void> _load() async {
    final paths = await ref.read(appPathsProvider.future);
    if (_disposed) return;
    _dirs = ControlDirs(paths.appDataDir);
    log = AiLog(folder: p.join(paths.appDataDir, 'logs'));
    _queue = AiEditQueue(
      userBusy: () => _editors.current?.userBusy ?? false,
      busyTimeout: _timeouts.userBusy,
    );
    _tools = AiTools(
      ref: ref,
      queue: _queue,
      dirs: _dirs,
      appVersion: kAppVersion,
      exports: () => state.exports,
      setExports: (next) {
        if (!_disposed) state = state.copyWith(exports: next);
      },
    );
    final prefs = await ref.read(prefsStoreProvider.future);
    _prefs = prefs;
    if (_disposed) return;
    state = state.copyWith(
      askOnConnect: prefs.get<bool>(_prefAsk) ?? false,
      token: _readToken(),
    );
    unawaited(log.removeOld(DateTime.now()));
    await setMode(AiMode.parse(prefs.get<String>(_prefMode)), save: false);
  }

  // ------------------------------------------------------------- settings

  Future<void> setMode(AiMode mode, {bool save = true}) {
    if (save) _prefs?.set(_prefMode, mode.name);
    return _switching = _switching.then((_) async {
      if (_disposed) return;
      state = state.copyWith(mode: mode);
      if (mode == AiMode.off) {
        await _stop(ControlError.channelDisabled);
        if (!_disposed) state = state.copyWith(status: AiServerStatus.off);
      } else if (_listener == null) {
        await _start();
      }
    });
  }

  void setAskOnConnect(bool v) {
    _prefs?.set(_prefAsk, v);
    state = state.copyWith(askOnConnect: v);
  }

  String _readToken() {
    try {
      final t = File(_dirs.tokenFile).readAsStringSync().trim();
      return t.length >= 32 ? t : '';
    } on FileSystemException {
      return '';
    }
  }

  static String _random(int bytes) {
    final r = math.Random.secure();
    return base64Url
        .encode([for (var i = 0; i < bytes; i++) r.nextInt(256)])
        .replaceAll('=', '');
  }

  Future<void> _newToken() async {
    final token = _random(32);
    await _dirs.createPrivate();
    File(_dirs.tokenFile).writeAsStringSync(token, flush: true);
    if (!Platform.isWindows) {
      await Process.run('chmod', ['600', _dirs.tokenFile]);
    }
    state = state.copyWith(token: token);
  }

  /// A new access code; whoever used the old one is disconnected (AC 7).
  Future<void> regenerateToken() async {
    await _newToken();
    _publish();
    await disconnectAll();
  }

  /// The app is closing: tells the clients and leaves no files behind.
  Future<void> shutdown() =>
      _stop(ControlError.appExiting)
          .timeout(const Duration(milliseconds: 800), onTimeout: () {});

  Future<void> disconnectAll() => _dropClients('disconnected');

  // --------------------------------------------------------------- server

  Future<void> _start() async {
    state = state.copyWith(status: AiServerStatus.starting);
    try {
      await _dirs.createPrivate();
      if (state.token.isEmpty) await _newToken();
      await _removeStaleInstances();
      _clearSnapshots();
      final l = await bindControl(_dirs.endpointFor(pid, _random(12)));
      if (_disposed) return await l.close();
      _listener = l;
      l.connections.listen(_onConnection);
      _publish();
      state = state.copyWith(status: AiServerStatus.on);
    } on Object catch (e) {
      if (_disposed) return;
      state = state.copyWith(status: AiServerStatus.failed, error: '$e');
      return;
    }
    // Project changes for `autocut watch`.
    try {
      final engine = await ref.read(engineProvider.future);
      if (_disposed || _listener == null) return;
      await _engineEvents?.cancel();
      _engineEvents = engine.events
          .where((e) => e.type == EngineEventType.projectChanged)
          .listen(_onProjectChanged);
    } on Object {
      // Without an engine there is no project to watch either.
    }
  }

  Future<void> _stop(String code) async {
    final l = _listener;
    _listener = null;
    if (l == null) return;
    _queue.cancel(ControlException(code, _reason(code)));
    try {
      File(_dirs.instanceFile(pid)).deleteSync();
    } on FileSystemException {
      // Never written.
    }
    await Future.wait([l.close(), _dropClients(code)]);
    _clearSnapshots();
  }

  static String _reason(String code) => switch (code) {
    ControlError.channelDisabled => 'the user switched the channel off',
    ControlError.appExiting => 'Autocut is closing',
    ControlError.projectClosed => 'the project was closed',
    _ => 'the user disconnected you',
  };

  void _publish() {
    if (_listener == null) return;
    final c = _editors.current;
    final f = File(_dirs.instanceFile(pid));
    final tmp = File('${f.path}.tmp');
    try {
      tmp.writeAsStringSync(
        jsonEncode(
          InstanceInfo(
            pid: pid,
            endpoint: _listener!.endpoint,
            token: state.token,
            appVersion: kAppVersion,
            projects: [
              if (c != null)
                (
                  id: c.projectFolder,
                  name:
                      ref
                          .read(editorControllerProvider(c.projectFolder))
                          .value
                          ?.name ??
                      '',
                ),
            ],
            focusedAt: _focusedAt,
          ).toJson(),
        ),
      );
      tmp.renameSync(f.path);
    } on FileSystemException {
      // The next change writes it again.
    }
  }

  /// The window got the focus: `autocut` prefers it among several.
  void onFocus() {
    _focusedAt = DateTime.now().millisecondsSinceEpoch;
    _publish();
  }

  /// Files of app processes that crashed.
  Future<void> _removeStaleInstances() async {
    for (final i in _dirs.readInstances()) {
      if (i.pid != pid) {
        try {
          final c = await connectControl(i.endpoint);
          await c.close();
          continue;
        } on IOException {
          // Nobody there.
        }
      }
      try {
        File(_dirs.instanceFile(i.pid)).deleteSync();
      } on FileSystemException {
        // Not important.
      }
    }
  }

  /// Own pictures, and those of processes that are gone.
  void _clearSnapshots() {
    final others = {
      for (final i in _dirs.readInstances())
        if (i.pid != pid) '${i.pid}',
    };
    final dir = Directory(_dirs.snapshots);
    if (!dir.existsSync()) return;
    for (final f in dir.listSync().whereType<File>()) {
      final owner = RegExp(r'^snap-(\d+)-\d+\.png$')
          .firstMatch(p.basename(f.path))
          ?.group(1);
      if (owner == null || others.contains(owner)) continue;
      try {
        f.deleteSync();
      } on FileSystemException {
        // Still being read.
      }
    }
  }

  // -------------------------------------------------------------- clients

  void _onConnection(ControlChannel channel) {
    final c = _Client(_nextId++, channel);
    _clients.add(c);
    c.authTimer = Timer(_timeouts.auth, () => _drop(c, null));
    unawaited(_serve(c));
  }

  Future<void> _serve(_Client c) async {
    try {
      await for (final line in splitLines(c.channel.input)) {
        final Object? m;
        try {
          m = jsonDecode(line);
        } on FormatException {
          break;
        }
        if (m is! Map || m['id'] is! int || c.closing) break;
        final id = m['id'] as int;
        final params = (m['params'] as Map?)?.cast<String, Object?>() ?? {};
        if (!c.signedIn) {
          if (m['method'] != 'auth' || c.authTimer == null) break;
          c.authTimer!.cancel();
          c.authTimer = null;
          final r = await _auth(c, params);
          await c.send({'id': id, 'result': r});
          if (r['ok'] != true) break;
        } else if (m['method'] == 'call') {
          unawaited(_call(c, id, params));
        } else {
          break;
        }
      }
    } on Object catch (e) {
      debugPrint('AI control: connection ended: $e');
    }
    await _drop(c, null);
  }

  Future<Json> _auth(_Client c, Json params) async {
    final info = (params['client'] as Map?) ?? const {};
    c.name = _cleanName(info['name']);
    Json refuse(String code, String message, [Json? details]) {
      _logCall(c, 'connect', '', code, 0);
      return ControlException(code, message, details: details).toResult();
    }

    final now = DateTime.now();
    if (_lockedUntil case final until? when now.isBefore(until)) {
      return refuse(ControlError.unauthorized, 'too many wrong access codes');
    }
    if (!_sameToken(params['token'])) {
      _failures
        ..removeWhere((t) => now.difference(t) > const Duration(minutes: 1))
        ..add(now);
      if (_failures.length >= _maxFailures) {
        _failures.clear();
        _lockedUntil = now.add(_timeouts.lockout);
      }
      return refuse(ControlError.unauthorized, 'wrong access code');
    }
    final version = '${params['protocol']}'.split('.').first;
    final own = controlProtocolVersion.split('.').first;
    if (version != own) {
      return refuse(
        ControlError.protocolVersion,
        'this Autocut speaks protocol $controlProtocolVersion',
        {'supported': controlProtocolVersion},
      );
    }
    if (_clients.where((x) => x.signedIn).length >= maxClients) {
      return refuse(
        ControlError.tooManyClients,
        'already $maxClients connections',
      );
    }
    if (state.askOnConnect) {
      try {
        await _ask(
          c,
          (id, name) => AiConfirm(
            id: id,
            client: name,
            kinds: const {AiConfirmKind.connect},
          ),
        );
      } on ControlException catch (e) {
        _logCall(c, 'connect', '', e.code, 0);
        return e.toResult();
      }
      if (_clients.where((x) => x.signedIn).length >= maxClients) {
        return refuse(ControlError.tooManyClients, 'too many connections');
      }
    }
    c.signedIn = true;
    _syncClients();
    _logCall(c, 'connect', '', 'ok', 0, readOnly: true);
    return {
      'ok': true,
      'appVersion': kAppVersion,
      'autocutProtocol': controlProtocolVersion,
      'mode': state.mode.name,
    };
  }

  /// One short line; it becomes part of undo labels.
  static String _cleanName(Object? v) {
    final s = '${v ?? ''}'
        .replaceAll(RegExp(r'[\x00-\x1F\x7F()]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (s.isEmpty) return 'Trợ lý AI';
    return s.length <= 40 ? s : s.substring(0, 40).trim();
  }

  bool _sameToken(Object? given) {
    final want = utf8.encode(state.token);
    if (given is! String || want.isEmpty) return false;
    final got = utf8.encode(given);
    var diff = got.length ^ want.length;
    for (var i = 0; i < want.length; i++) {
      diff |= want[i] ^ (i < got.length ? got[i] : 0);
    }
    return diff == 0;
  }

  void _syncClients() {
    if (_disposed) return;
    state = state.copyWith(
      clients: [
        for (final c in _clients)
          if (c.signedIn && !c.closing) AiClientInfo(c.id, c.name),
      ],
    );
  }

  Future<void> _drop(_Client c, String? code) async {
    if (!_clients.remove(c)) return;
    c.closing = true;
    c.authTimer?.cancel();
    final wasIn = c.signedIn;
    _queue
      ..cancel(
        ControlException(code ?? 'disconnected', 'the client is gone'),
        client: c,
      )
      ..forget(c);
    for (final q in _questions.values.where((q) => q.client == c).toList()) {
      q.answer(false, reason: 'disconnected');
    }
    if (wasIn) _syncClients();
    if (code != null) {
      try {
        await c
            .send({'event': 'closing', 'code': code, 'message': _reason(code)})
            .timeout(const Duration(milliseconds: 300));
      } on Object {
        // Does not read; closing is enough.
      }
    }
    await c.channel.close();
  }

  Future<void> _dropClients(String code) =>
      Future.wait([for (final c in _clients.toList()) _drop(c, code)]);

  // ---------------------------------------------------------------- calls

  Future<void> _call(_Client c, int id, Json params) async {
    final tool = '${params['tool']}';
    final args = (params['args'] as Map?)?.cast<String, Object?>() ?? {};
    final note = AiCallNote();
    final sw = Stopwatch()..start();
    Json r;
    try {
      final spec = controlToolsByName[tool];
      if (spec == null) {
        throw ControlException(
          ControlError.unknownTool,
          'unknown tool "$tool"',
          details: {'suggestions': closestNames(tool, controlToolsByName.keys)},
        );
      }
      checkSchema(args, spec.input);
      if (spec.permission != Permission.read && state.mode != AiMode.edit) {
        throw const ControlException(
          ControlError.notAllowed,
          'the user allows reading only '
          '(Cài đặt → Kênh điều khiển cho AI)',
        );
      }
      r = await _tools.run(
        AiCaller(key: c, name: c.name, ask: (q) => _ask(c, q)),
        tool,
        args,
        note,
      );
    } on ControlException catch (e) {
      r = e.toResult();
    } on Object catch (e, s) {
      debugPrint('AI control: $tool failed: $e\n$s');
      r = ControlException('internal', '$e').toResult();
    }
    final readOnly = controlToolsByName[tool]?.permission == Permission.read;
    final command = args['command'];
    _logCall(
      c,
      tool == 'command_execute' && command is Map ? '${command['cmd']}' : tool,
      AiLog.summarize(
        tool == 'command_execute' && command is Map
            ? ({...command}..remove('cmd'))
            : args,
      ),
      r['ok'] == true ? 'ok' : '${r['code']}',
      sw.elapsedMilliseconds,
      note: note,
      readOnly: readOnly,
    );
    if (c.closing) return;
    try {
      await c.send({'id': id, 'result': r});
    } on IOException {
      // Gone: the read side notices.
    }
  }

  void _logCall(
    _Client c,
    String tool,
    String summary,
    String result,
    int ms, {
    AiCallNote? note,
    bool readOnly = false,
  }) {
    if (_disposed) return;
    log.add(
      AiLogEntry(
        time: DateTime.now(),
        client: c.name,
        tool: tool,
        summary: summary,
        result: result,
        undoLabel: note?.undoLabel,
        revision: note?.revision,
        ms: ms,
        readOnly: readOnly,
      ),
    );
  }

  // ------------------------------------------------------------ questions

  Future<void> _ask(
    _Client c,
    AiConfirm Function(int id, String client) question,
  ) async {
    if (c.closing) {
      throw const ControlException(ControlError.denied, 'disconnected');
    }
    final id = _nextId++;
    final q = _questions[id] = _Question(c, question(id, c.name));
    _syncQuestions();
    final reason = await q.done.future;
    _questions.remove(id);
    if (!_disposed) _syncQuestions();
    if (reason == null) return;
    throw ControlException(
      ControlError.denied,
      switch (reason) {
        'user' => 'the user said no',
        'timeout' => 'the user did not answer in time',
        _ => 'the connection ended',
      },
      details: {'reason': reason},
    );
  }

  /// Shows the first question; its time starts when it is on screen.
  void _syncQuestions() {
    if (_disposed) return;
    final first = _questions.values.firstOrNull;
    if (first != null) {
      first.timer ??= Timer(
        _timeouts.confirm,
        () => first.answer(false, reason: 'timeout'),
      );
    }
    state = state.copyWith(
      confirms: [for (final q in _questions.values) q.confirm],
    );
  }

  /// The user's answer. [remember] allows this kind until the app closes.
  void answer(int id, {required bool allow, bool remember = false}) {
    final q = _questions[id];
    if (q == null) return;
    if (allow && remember) {
      _tools.allowed.addAll(q.confirm.kinds.where((k) => k.canRemember));
    }
    q.answer(allow);
  }

  Future<void> cancelExport(int id) => _tools.cancelExport(id);

  // --------------------------------------------------------------- events

  void _broadcast(Json event) {
    for (final c in _clients) {
      if (c.signedIn) unawaited(c.send(event).catchError((Object _) {}));
    }
  }

  void _onEditors() {
    final now = _editors.current?.projectFolder;
    if (now == _openProject) return;
    final old = _openProject;
    _openProject = now;
    if (_listener == null) return;
    if (old != null) {
      _queue.cancel(
        const ControlException(
          ControlError.projectClosed,
          'the project was closed',
        ),
      );
      _broadcast({'event': 'project_closed', 'projectId': old});
    }
    if (now != null) {
      _broadcast({'event': 'project_opened', 'projectId': now});
    }
    // This runs while an editor is being disposed: read providers later.
    Timer.run(() {
      if (!_disposed) _publish();
    });
  }

  Timer? _changeTimer;
  final Set<String> _changed = {};
  final Set<String> _removed = {};
  int _changedRevision = 0;

  /// At most five notices per second (ADR-012 5).
  void _onProjectChanged(EngineEvent e) {
    if (_clients.isEmpty) return;
    final d = e.data ?? const {};
    _changed.addAll((d['changed'] as List? ?? const []).cast());
    _removed.addAll((d['removed'] as List? ?? const []).cast());
    _changedRevision = e.valueI64;
    _changeTimer ??= Timer(const Duration(milliseconds: 200), () {
      _changeTimer = null;
      _broadcast({
        'event': 'project_changed',
        'projectId': ?_openProject,
        'revision': _changedRevision,
        // Looked up now: the edit has finished and is on record.
        'by': _tools.authorOf(_changedRevision) ?? 'user',
        'changed': _changed.toList(),
        'removed': _removed.toList(),
      });
      _changed.clear();
      _removed.clear();
    });
  }
}

class _Client {
  _Client(this.id, this.channel);

  final int id;
  final ControlChannel channel;
  String name = '';
  bool signedIn = false;
  bool closing = false;
  Timer? authTimer;

  Future<void> send(Json m) => channel.write(encodeLine(m));
}

class _Question {
  _Question(this.client, this.confirm);

  final _Client client;
  final AiConfirm confirm;

  /// null = allowed, else why not.
  final Completer<String?> done = Completer();
  Timer? timer;

  void answer(bool allow, {String reason = 'user'}) {
    timer?.cancel();
    if (!done.isCompleted) done.complete(allow ? null : reason);
  }
}

final aiControlProvider = NotifierProvider<AiControl, AiControlState>(
  AiControl.new,
);
