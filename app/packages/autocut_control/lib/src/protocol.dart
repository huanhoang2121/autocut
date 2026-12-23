// Messages between the app and its clients: one JSON object per line, UTF-8.
//
//   -> {"id":1,"method":"auth","params":{"token":..,"protocol":"1.0",
//                                        "client":{"name":..,"version":..}}}
//   -> {"id":2,"method":"call","params":{"tool":..,"args":{..}}}
//   <- {"id":2,"result":{"ok":true,..}} | {"id":2,"result":{"ok":false,
//        "code":..,"message":..,"retryable":..}}
//   <- {"event":"project_changed",..}   (no id: pushed by the app)

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

typedef Json = Map<String, Object?>;

/// Version of this protocol. Same major: only additions.
const controlProtocolVersion = '1.0';

/// Largest message accepted by the app.
const maxMessageBytes = 4 * 1024 * 1024;

/// Stable error codes of the channel (F-075); engine codes such as
/// `clip_not_found` are passed on unchanged.
abstract final class ControlError {
  static const channelDisabled = 'channel_disabled';
  static const unauthorized = 'unauthorized';
  static const tooManyClients = 'too_many_clients';
  static const protocolVersion = 'protocol_version';
  static const appNotRunning = 'app_not_running';
  static const noProjectOpen = 'no_project_open';
  static const unknownCommand = 'unknown_command';
  static const unknownTool = 'unknown_tool';
  static const badParams = 'bad_params';
  static const userBusy = 'user_busy';
  static const queueFull = 'queue_full';
  static const rateLimited = 'rate_limited';
  static const revisionConflict = 'revision_conflict';
  static const undoNotOwned = 'undo_not_owned';
  static const notAllowed = 'not_allowed';
  static const denied = 'denied';
  static const fileExists = 'file_exists';
  static const projectClosed = 'project_closed';
  static const appExiting = 'app_exiting';
}

/// A failed call, sent to the client as `{"ok":false,...}`.
class ControlException implements Exception {
  const ControlException(
    this.code,
    this.message, {
    this.details,
    this.retryAfterMs,
  });

  final String code;
  final String message;
  final Json? details;

  /// Set when trying again later can work.
  final int? retryAfterMs;

  Json toResult() => {
    'ok': false,
    'code': code,
    'message': message,
    'details': ?details,
    'retryable': retryAfterMs != null,
    'retryAfterMs': ?retryAfterMs,
  };

  @override
  String toString() => 'ControlException($code: $message)';
}

/// A line longer than [maxMessageBytes].
class MessageTooLongException implements Exception {
  const MessageTooLongException();
}

/// Splits a byte stream into lines. Bytes are joined before decoding, so a
/// character cut between two reads stays intact.
Stream<String> splitLines(
  Stream<Uint8List> input, {
  int maxBytes = maxMessageBytes,
}) async* {
  var pending = BytesBuilder(copy: false);
  await for (final chunk in input) {
    var start = 0;
    while (true) {
      final nl = chunk.indexOf(10, start);
      final end = nl < 0 ? chunk.length : nl;
      if (pending.length + end - start > maxBytes) {
        throw const MessageTooLongException();
      }
      pending.add(Uint8List.sublistView(chunk, start, end));
      if (nl < 0) break;
      final line = utf8.decode(pending.takeBytes(), allowMalformed: true);
      pending = BytesBuilder(copy: false);
      if (line.trim().isNotEmpty) yield line;
      start = nl + 1;
    }
  }
}

Uint8List encodeLine(Object? message) =>
    utf8.encode('${jsonEncode(message)}\n');
