// Byte channels between processes of the same user on the same machine:
// a named pipe on Windows, a unix socket elsewhere. Never a network port.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'pipe_windows.dart';

abstract interface class ControlChannel {
  /// Bytes from the peer; closes when the peer is gone.
  Stream<Uint8List> get input;

  /// Completes when the bytes were handed over; throws [IOException] when
  /// the peer is gone.
  Future<void> write(Uint8List bytes);
  Future<void> close();
}

abstract interface class ControlListener {
  String get endpoint;
  Stream<ControlChannel> get connections;
  Future<void> close();
}

/// Starts listening on [endpoint] (`\\.\pipe\…` or a socket path).
Future<ControlListener> bindControl(String endpoint) async => Platform.isWindows
    ? PipeListener.bind(endpoint)
    : await _SocketListener.bind(endpoint);

/// Connects to [endpoint]; throws [IOException] when nobody listens.
Future<ControlChannel> connectControl(String endpoint) async =>
    Platform.isWindows
    ? await connectPipe(endpoint)
    : _SocketChannel(
        await Socket.connect(
          InternetAddress(endpoint, type: InternetAddressType.unix),
          0,
        ),
      );

class _SocketListener implements ControlListener {
  _SocketListener(this.endpoint, this._server);

  /// The folder must already be private (0700): that is what keeps other
  /// users out, since `dart:io` cannot ask for the peer's uid.
  static Future<_SocketListener> bind(String endpoint) async {
    final stale = File(endpoint);
    if (FileSystemEntity.typeSync(endpoint) != FileSystemEntityType.notFound) {
      stale.deleteSync();
    }
    final server = await ServerSocket.bind(
      InternetAddress(endpoint, type: InternetAddressType.unix),
      0,
    );
    await Process.run('chmod', ['600', endpoint]);
    return _SocketListener(endpoint, server);
  }

  @override
  final String endpoint;
  final ServerSocket _server;

  @override
  Stream<ControlChannel> get connections => _server.map(_SocketChannel.new);

  @override
  Future<void> close() async {
    await _server.close();
    try {
      File(endpoint).deleteSync();
    } on FileSystemException {
      // Already gone.
    }
  }
}

class _SocketChannel implements ControlChannel {
  _SocketChannel(this._socket);

  final Socket _socket;

  @override
  Stream<Uint8List> get input => _socket;

  @override
  Future<void> write(Uint8List bytes) async {
    _socket.add(bytes);
    await _socket.flush();
  }

  @override
  Future<void> close() async {
    try {
      await _socket.flush();
    } on IOException {
      // Peer gone.
    }
    _socket.destroy();
  }
}
