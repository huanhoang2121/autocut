// Client side of the channel, used by the CLI and the MCP bridge.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'channel.dart';
import 'discovery.dart';
import 'protocol.dart';

class ControlClient {
  ControlClient._(this._channel, this.instance);

  final ControlChannel _channel;
  final InstanceInfo instance;
  final Map<int, Completer<Json>> _pending = {};
  final _events = StreamController<Json>.broadcast();
  final _closed = Completer<void>();
  int _next = 1;
  String? _closeCode;

  /// Notifications pushed by the app.
  Stream<Json> get events => _events.stream;
  Future<void> get closed => _closed.future;
  bool get isClosed => _closed.isCompleted;

  /// Finds a running app and signs in. Throws [ControlException].
  static Future<ControlClient> connect(
    ControlDirs dirs, {
    required String clientName,
    String clientVersion = '',
    String? project,
    int? pid,
  }) async {
    final all = dirs.readInstances();
    final ranked = rankInstances(all, project: project, pid: pid);
    for (final i in ranked) {
      final ControlChannel channel;
      try {
        channel = await connectControl(i.endpoint);
      } on IOException {
        continue; // left by a crash
      }
      final c = ControlClient._(channel, i);
      unawaited(c._read());
      final r = await c._request('auth', {
        'token': i.token,
        'protocol': controlProtocolVersion,
        'client': {'name': clientName, 'version': clientVersion},
      });
      if (r['ok'] == true) return c;
      await c.close();
      throw ControlException(
        r['code'] as String? ?? ControlError.unauthorized,
        r['message'] as String? ?? 'sign-in failed',
        details: (r['details'] as Map?)?.cast(),
      );
    }
    if (all.isNotEmpty && ranked.isEmpty && project != null) {
      throw ControlException(
        ControlError.noProjectOpen,
        'No running Autocut has the project "$project" open.',
      );
    }
    throw const ControlException(
      ControlError.appNotRunning,
      'Autocut chưa chạy hoặc chưa bật kênh điều khiển '
      '(Cài đặt → Kênh điều khiển cho AI).',
    );
  }

  Future<void> _read() async {
    try {
      await for (final line in splitLines(
        _channel.input,
        maxBytes: 256 * 1024 * 1024,
      )) {
        final m = jsonDecode(line) as Map;
        final id = m['id'];
        if (id is int) {
          _pending.remove(id)?.complete((m['result'] as Map).cast());
        } else if (m['event'] is String) {
          final e = m.cast<String, Object?>();
          if (e['event'] == 'closing') _closeCode = e['code'] as String?;
          _events.add(e);
        }
      }
    } on Object {
      // Broken peer: treated as closed.
    }
    final code = _closeCode ?? ControlError.appNotRunning;
    for (final p in _pending.values) {
      p.complete(
        ControlException(code, 'The connection was closed.').toResult(),
      );
    }
    _pending.clear();
    if (!_closed.isCompleted) _closed.complete();
    unawaited(_events.close());
  }

  Future<Json> _request(String method, Json params) async {
    if (isClosed) {
      return ControlException(
        _closeCode ?? ControlError.appNotRunning,
        'The connection was closed.',
      ).toResult();
    }
    final id = _next++;
    final c = _pending[id] = Completer<Json>();
    try {
      await _channel.write(
        encodeLine({'id': id, 'method': method, 'params': params}),
      );
    } on IOException {
      // The read side ends too and completes the request.
    }
    return c.future;
  }

  /// Runs a tool; the result always has `ok`.
  Future<Json> call(String tool, [Json args = const {}]) =>
      _request('call', {'tool': tool, 'args': args});

  Future<void> close() => _channel.close();
}
