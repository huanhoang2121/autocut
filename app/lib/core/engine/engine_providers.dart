// Riverpod wiring for the engine: chooses Fake or FFI and owns its lifetime.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/app_paths.dart';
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

/// Engine configuration from the real app data / cache folders.
final engineConfigProvider = FutureProvider<EngineConfig>((ref) async {
  final paths = await ref.watch(appPathsProvider.future);
  return EngineConfig(appDataDir: paths.appDataDir, cacheDir: paths.cacheDir);
});

/// The initialized engine. Disposed with the ProviderScope.
final engineProvider = FutureProvider<EngineApi>((ref) async {
  final backend = ref.watch(engineBackendProvider);
  final EngineApi engine = switch (backend) {
    // Fake engine persists projects to disk so the project list survives
    // restarts while the native engine is not available.
    EngineBackend.fake => FakeEngine(
      options: const FakeEngineOptions(persistToDisk: true),
    ),
    EngineBackend.ffi => FfiEngine(),
  };
  ref.onDispose(engine.dispose);
  await engine.initialize(await ref.watch(engineConfigProvider.future));
  final (major, _) = engine.abiVersion;
  if (major != kExpectedAbiMajor) {
    throw const EngineException(AcError.abiMismatch, 'abi_major_mismatch');
  }
  return engine;
});
