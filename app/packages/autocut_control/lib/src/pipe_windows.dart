// Windows named pipes over dart:ffi. All I/O is overlapped: the OS thread
// pool waits for the event of an operation and posts back to this isolate,
// so nothing blocks and nothing polls.
//
// Access: the DACL names only the current user, and remote clients are
// rejected by the pipe itself.

import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'channel.dart';

final class _Overlapped extends Struct {
  @UintPtr()
  external int internal;
  @UintPtr()
  external int internalHigh;
  @Uint32()
  external int offset;
  @Uint32()
  external int offsetHigh;
  @IntPtr()
  external int event;
}

final class _SecurityAttributes extends Struct {
  @Uint32()
  external int length;
  external Pointer<Void> descriptor;
  @Int32()
  external int inheritHandle;
}

typedef _WaitCallbackC = Void Function(Pointer<Void>, Uint8);

/// Bindings. Calls that report through GetLastError are leaf calls, as is
/// GetLastError: the VM then has no chance to touch the value in between.
class _Win {
  _Win._();
  static final _Win i = _Win._();

  final _k = DynamicLibrary.open('kernel32.dll');
  final _a = DynamicLibrary.open('advapi32.dll');

  late final lastError = _k.lookupFunction<Uint32 Function(), int Function()>(
    'GetLastError',
    isLeaf: true,
  );
  late final closeHandle = _k
      .lookupFunction<Int32 Function(IntPtr), int Function(int)>('CloseHandle');
  late final createEvent = _k
      .lookupFunction<
        IntPtr Function(Pointer<Void>, Int32, Int32, Pointer<Utf16>),
        int Function(Pointer<Void>, int, int, Pointer<Utf16>)
      >('CreateEventW');
  late final createPipe = _k
      .lookupFunction<
        IntPtr Function(
          Pointer<Utf16>,
          Uint32,
          Uint32,
          Uint32,
          Uint32,
          Uint32,
          Uint32,
          Pointer<_SecurityAttributes>,
        ),
        int Function(
          Pointer<Utf16>,
          int,
          int,
          int,
          int,
          int,
          int,
          Pointer<_SecurityAttributes>,
        )
      >('CreateNamedPipeW', isLeaf: true);
  late final connectPipe = _k
      .lookupFunction<
        Int32 Function(IntPtr, Pointer<_Overlapped>),
        int Function(int, Pointer<_Overlapped>)
      >('ConnectNamedPipe', isLeaf: true);
  late final createFile = _k
      .lookupFunction<
        IntPtr Function(
          Pointer<Utf16>,
          Uint32,
          Uint32,
          Pointer<Void>,
          Uint32,
          Uint32,
          IntPtr,
        ),
        int Function(Pointer<Utf16>, int, int, Pointer<Void>, int, int, int)
      >('CreateFileW', isLeaf: true);
  late final readFile = _k
      .lookupFunction<
        Int32 Function(
          IntPtr,
          Pointer<Uint8>,
          Uint32,
          Pointer<Uint32>,
          Pointer<_Overlapped>,
        ),
        int Function(
          int,
          Pointer<Uint8>,
          int,
          Pointer<Uint32>,
          Pointer<_Overlapped>,
        )
      >('ReadFile', isLeaf: true);
  late final writeFile = _k
      .lookupFunction<
        Int32 Function(
          IntPtr,
          Pointer<Uint8>,
          Uint32,
          Pointer<Uint32>,
          Pointer<_Overlapped>,
        ),
        int Function(
          int,
          Pointer<Uint8>,
          int,
          Pointer<Uint32>,
          Pointer<_Overlapped>,
        )
      >('WriteFile', isLeaf: true);
  late final overlappedResult = _k
      .lookupFunction<
        Int32 Function(IntPtr, Pointer<_Overlapped>, Pointer<Uint32>, Int32),
        int Function(int, Pointer<_Overlapped>, Pointer<Uint32>, int)
      >('GetOverlappedResult', isLeaf: true);
  late final cancelIo = _k
      .lookupFunction<
        Int32 Function(IntPtr, Pointer<_Overlapped>),
        int Function(int, Pointer<_Overlapped>)
      >('CancelIoEx');
  late final registerWait = _k
      .lookupFunction<
        Int32 Function(
          Pointer<IntPtr>,
          IntPtr,
          Pointer<NativeFunction<_WaitCallbackC>>,
          Pointer<Void>,
          Uint32,
          Uint32,
        ),
        int Function(
          Pointer<IntPtr>,
          int,
          Pointer<NativeFunction<_WaitCallbackC>>,
          Pointer<Void>,
          int,
          int,
        )
      >('RegisterWaitForSingleObject');
  late final unregisterWait = _k
      .lookupFunction<Int32 Function(IntPtr), int Function(int)>(
        'UnregisterWait',
      );
  late final currentProcess = _k
      .lookupFunction<IntPtr Function(), int Function()>('GetCurrentProcess');
  late final localFree = _k
      .lookupFunction<
        Pointer<Void> Function(Pointer<Void>),
        Pointer<Void> Function(Pointer<Void>)
      >('LocalFree');
  late final openToken = _a
      .lookupFunction<
        Int32 Function(IntPtr, Uint32, Pointer<IntPtr>),
        int Function(int, int, Pointer<IntPtr>)
      >('OpenProcessToken');
  late final tokenInfo = _a
      .lookupFunction<
        Int32 Function(IntPtr, Int32, Pointer<Void>, Uint32, Pointer<Uint32>),
        int Function(int, int, Pointer<Void>, int, Pointer<Uint32>)
      >('GetTokenInformation');
  late final sidToString = _a
      .lookupFunction<
        Int32 Function(Pointer<Void>, Pointer<Pointer<Utf16>>),
        int Function(Pointer<Void>, Pointer<Pointer<Utf16>>)
      >('ConvertSidToStringSidW');
  late final sddlToDescriptor = _a
      .lookupFunction<
        Int32 Function(
          Pointer<Utf16>,
          Uint32,
          Pointer<Pointer<Void>>,
          Pointer<Uint32>,
        ),
        int Function(
          Pointer<Utf16>,
          int,
          Pointer<Pointer<Void>>,
          Pointer<Uint32>,
        )
      >('ConvertStringSecurityDescriptorToSecurityDescriptorW');
}

const _invalidHandle = -1;
const _errFileNotFound = 2;
const _errPipeBusy = 231;
const _errPipeConnected = 535;
const _errIoPending = 997;

Never _fail(String what, int code) =>
    throw FileSystemException(what, null, OSError('', code));

/// SID of the user running this process, e.g. `S-1-5-21-…`.
String currentUserSid() => using((a) {
  final w = _Win.i;
  final token = a<IntPtr>();
  if (w.openToken(w.currentProcess(), 0x0008, token) == 0) {
    _fail('OpenProcessToken', w.lastError());
  }
  try {
    final size = a<Uint32>();
    w.tokenInfo(token.value, 1, nullptr, 0, size); // TokenUser
    final buf = a<Uint8>(size.value);
    if (w.tokenInfo(token.value, 1, buf.cast(), size.value, size) == 0) {
      _fail('GetTokenInformation', w.lastError());
    }
    final text = a<Pointer<Utf16>>();
    if (w.sidToString(buf.cast<Pointer<Void>>().value, text) == 0) {
      _fail('ConvertSidToStringSid', w.lastError());
    }
    final sid = text.value.toDartString();
    w.localFree(text.value.cast());
    return sid;
  } finally {
    w.closeHandle(token.value);
  }
});

/// One overlapped operation on a handle, waited for by the thread pool.
class _Op {
  static final Map<int, Completer<void>> _waiting = {};
  static int _next = 1;
  static final NativeCallable<_WaitCallbackC> _callback =
      NativeCallable<_WaitCallbackC>.listener(
        (Pointer<Void> id, int _) => _waiting.remove(id.address)?.complete(),
      );

  /// Runs [start]; returns the number of bytes moved, or null when the
  /// operation failed (peer gone, cancelled). [onError] sees the error of a
  /// start that failed at once and may turn it into success.
  static Future<int?> run(
    int handle,
    int Function(Pointer<_Overlapped>) start, {
    bool Function(int error)? onError,
  }) async {
    final w = _Win.i;
    final ov = calloc<_Overlapped>();
    final bytes = calloc<Uint32>();
    final wait = calloc<IntPtr>();
    final event = w.createEvent(nullptr, 1, 0, nullptr);
    ov.ref.event = event;
    // Resolves the function now: doing it after [start] would reset the
    // error it reports.
    w.lastError();
    try {
      if (start(ov) == 0) {
        final e = w.lastError();
        // 0: the VM touched the value after all; a real failure is never 0.
        if (e != _errIoPending && e != 0)
          return (onError?.call(e) ?? false) ? 0 : null;
        final id = _next++;
        final done = _waiting[id] = Completer<void>();
        // INFINITE, WT_EXECUTEINWAITTHREAD | WT_EXECUTEONLYONCE.
        if (w.registerWait(
              wait,
              event,
              _callback.nativeFunction,
              Pointer.fromAddress(id),
              0xFFFFFFFF,
              0x4 | 0x8,
            ) ==
            0) {
          _waiting.remove(id);
          w.cancelIo(handle, ov);
          w.overlappedResult(handle, ov, bytes, 1);
          return null;
        }
        await done.future;
        w.unregisterWait(wait.value);
      }
      return w.overlappedResult(handle, ov, bytes, 0) == 0 ? null : bytes.value;
    } finally {
      w.closeHandle(event);
      calloc
        ..free(ov)
        ..free(bytes)
        ..free(wait);
    }
  }
}

class PipeChannel implements ControlChannel {
  PipeChannel(this._handle) {
    unawaited(_readLoop());
  }

  static const _chunk = 64 * 1024;

  final int _handle;
  final _input = StreamController<Uint8List>();
  Future<void> _writes = Future.value();
  bool _closing = false;
  int _active = 0;
  final _idle = Completer<void>();

  @override
  Stream<Uint8List> get input => _input.stream;

  Future<T> _use<T>(Future<T> Function() op) async {
    _active++;
    try {
      return await op();
    } finally {
      _active--;
      _releaseIfIdle();
    }
  }

  void _releaseIfIdle() {
    if (!_closing || _active > 0 || _idle.isCompleted) return;
    _Win.i.closeHandle(_handle);
    _idle.complete();
  }

  Future<void> _readLoop() async {
    final buf = malloc<Uint8>(_chunk);
    await _use(() async {
      while (!_closing) {
        final n = await _Op.run(
          _handle,
          (ov) => _Win.i.readFile(_handle, buf, _chunk, nullptr, ov),
        );
        if (n == null) break;
        if (n > 0 && !_input.isClosed) {
          _input.add(Uint8List.fromList(buf.asTypedList(n)));
        }
      }
    });
    malloc.free(buf);
    unawaited(_input.close());
  }

  @override
  Future<void> write(Uint8List bytes) {
    final r = _writes.then((_) => _use(() => _write(bytes)));
    _writes = r.catchError((Object _) {});
    return r;
  }

  Future<void> _write(Uint8List bytes) async {
    final buf = malloc<Uint8>(_chunk);
    try {
      for (var at = 0; at < bytes.length;) {
        if (_closing) _fail('pipe closed', 0);
        final n = bytes.length - at < _chunk ? bytes.length - at : _chunk;
        buf.asTypedList(n).setRange(0, n, bytes, at);
        final done = await _Op.run(
          _handle,
          (ov) => _Win.i.writeFile(_handle, buf, n, nullptr, ov),
        );
        if (done == null) _fail('pipe write failed', 0);
        at += done;
      }
    } finally {
      malloc.free(buf);
    }
  }

  /// Data already written stays readable for the peer.
  @override
  Future<void> close() {
    if (!_closing) {
      _closing = true;
      _Win.i.cancelIo(_handle, nullptr);
      _releaseIfIdle();
    }
    return _idle.future;
  }
}

class PipeListener implements ControlListener {
  PipeListener._(this.endpoint, this._security) {
    _connections.onListen = () {
      _accepting = true;
      unawaited(_acceptLoop());
    };
  }

  /// Throws when another process already owns the name.
  factory PipeListener.bind(String endpoint) {
    final w = _Win.i;
    final security = calloc<_SecurityAttributes>();
    using((a) {
      final sd = a<Pointer<Void>>();
      final sddl = 'D:P(A;;GA;;;${currentUserSid()})'.toNativeUtf16(
        allocator: a,
      );
      if (w.sddlToDescriptor(sddl, 1, sd, nullptr) == 0) {
        _fail('security descriptor', w.lastError());
      }
      security.ref
        ..length = sizeOf<_SecurityAttributes>()
        ..descriptor = sd.value
        ..inheritHandle = 0;
    });
    final l = PipeListener._(endpoint, security);
    l._pending = l._create(first: true);
    return l;
  }

  @override
  final String endpoint;
  final Pointer<_SecurityAttributes> _security;
  final _connections = StreamController<ControlChannel>();
  int _pending = _invalidHandle;
  bool _accepting = false;
  bool _closed = false;
  final _stopped = Completer<void>();

  @override
  Stream<ControlChannel> get connections => _connections.stream;

  int _create({bool first = false}) => using((a) {
    final name = endpoint.toNativeUtf16(allocator: a);
    final h = _Win.i.createPipe(
      name,
      // PIPE_ACCESS_DUPLEX | FILE_FLAG_OVERLAPPED (| FIRST_PIPE_INSTANCE)
      0x3 | 0x40000000 | (first ? 0x00080000 : 0),
      0x8, // byte stream, blocking, PIPE_REJECT_REMOTE_CLIENTS
      255,
      64 * 1024,
      64 * 1024,
      0,
      _security,
    );
    if (h == _invalidHandle) _fail('CreateNamedPipe', _Win.i.lastError());
    return h;
  });

  Future<void> _acceptLoop() async {
    while (!_closed) {
      final h = _pending;
      final ok = await _Op.run(
        h,
        (ov) => _Win.i.connectPipe(h, ov),
        onError: (e) => e == _errPipeConnected,
      );
      if (_closed) break;
      // The next instance exists before this one is handed over, so the
      // name never disappears for other clients.
      try {
        _pending = _create();
      } on FileSystemException {
        _pending = _invalidHandle;
      }
      if (ok == null) {
        _Win.i.closeHandle(h);
      } else {
        _connections.add(PipeChannel(h));
      }
      if (_pending == _invalidHandle) {
        _closed = true;
      }
    }
    if (_pending != _invalidHandle) _Win.i.closeHandle(_pending);
    _Win.i.localFree(_security.ref.descriptor);
    calloc.free(_security);
    unawaited(_connections.close());
    _stopped.complete();
  }

  @override
  Future<void> close() {
    if (_closed) return _stopped.future;
    _closed = true;
    if (_accepting) {
      _Win.i.cancelIo(_pending, nullptr);
    } else {
      unawaited(_acceptLoop());
    }
    return _stopped.future;
  }
}

Future<ControlChannel> connectPipe(String endpoint) async {
  final w = _Win.i..lastError();
  for (var attempt = 0; ; attempt++) {
    final (h, error) = using((a) {
      final name = endpoint.toNativeUtf16(allocator: a);
      final h = w.createFile(
        name,
        0xC0000000, // GENERIC_READ | GENERIC_WRITE
        0,
        nullptr,
        3, // OPEN_EXISTING
        // FILE_FLAG_OVERLAPPED | SECURITY_SQOS_PRESENT |
        // SECURITY_IDENTIFICATION: the server cannot act as this user.
        0x40000000 | 0x00100000 | 0x00010000,
        0,
      );
      return (h, h == _invalidHandle ? w.lastError() : 0);
    });
    if (h != _invalidHandle) return PipeChannel(h);
    if (error == _errPipeBusy && attempt < 50) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      continue;
    }
    _fail(
      error == _errFileNotFound ? 'nobody listens' : 'cannot open pipe',
      error,
    );
  }
}
