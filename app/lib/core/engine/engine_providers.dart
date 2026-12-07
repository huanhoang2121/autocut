// Riverpod wiring for the engine: chooses Fake or FFI and owns its lifetime.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'engine_api.dart';
import 'fake_engine.dart';
import 'ffi_engine.dart';

enum EngineBackend { fake, ffi }

/// Build-time switch: `--dart-define=AUTOCUT_ENGINE=ffi` selects the native
/// engine. Default is the fake engine until FE-10.
final engineBackendProvider = Provider<EngineBackend>((ref) {
  const v = String.fromEnvironment('AUTOCUT_ENGINE', defaultValue: 'fake');
  return v == 'ffi' ? EngineBackend.ffi : EngineBackend.fake;
});

/// Engine configuration. TODO(FE-4): resolve real app data / cache folders
/// per platform (overview §5.1, §7) via a platform plugin.
final engineConfigProvider = Provider<EngineConfig>(
  (ref) => const EngineConfig(appDataDir: 'Autocut', cacheDir: 'Autocut/Cache'),
);

/// The initialized engine. Disposed with the ProviderScope.
final engineProvider = FutureProvider<EngineApi>((ref) async {
  final backend = ref.watch(engineBackendProvider);
  final EngineApi engine = switch (backend) {
    EngineBackend.fake => FakeEngine(),
    EngineBackend.ffi => FfiEngine(),
  };
  ref.onDispose(engine.dispose);
  await engine.initialize(ref.watch(engineConfigProvider));
  final (major, _) = engine.abiVersion;
  if (major != kExpectedAbiMajor) {
    throw const EngineException(AcError.abiMismatch, 'abi_major_mismatch');
  }
  return engine;
});
