// Memory of this computer: whether a music model fits (F-081).

import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

typedef DeviceMemory = ({int total, int free});

final class _MemoryStatusEx extends Struct {
  @Uint32()
  external int length;
  @Uint32()
  external int load;
  @Uint64()
  external int totalPhys;
  @Uint64()
  external int availPhys;
  @Uint64()
  external int totalPageFile;
  @Uint64()
  external int availPageFile;
  @Uint64()
  external int totalVirtual;
  @Uint64()
  external int availVirtual;
  @Uint64()
  external int availExtendedVirtual;
}

/// Null = not known here.
DeviceMemory? readDeviceMemory() {
  try {
    if (Platform.isWindows) {
      return using((a) {
        final s = a<_MemoryStatusEx>();
        s.ref.length = sizeOf<_MemoryStatusEx>();
        final ok = DynamicLibrary.open('kernel32.dll')
            .lookupFunction<
              Int32 Function(Pointer<_MemoryStatusEx>),
              int Function(Pointer<_MemoryStatusEx>)
            >('GlobalMemoryStatusEx')(s);
        return ok == 0 ? null : (total: s.ref.totalPhys, free: s.ref.availPhys);
      });
    }
    if (Platform.isMacOS) {
      final r = Process.runSync('/usr/sbin/sysctl', ['-n', 'hw.memsize']);
      final total = int.tryParse('${r.stdout}'.trim());
      // macOS gives back memory on demand; "free" there says little.
      return total == null ? null : (total: total, free: total);
    }
  } on Object {
    // Not known.
  }
  return null;
}
