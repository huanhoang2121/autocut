// Real engine over dart:ffi (autocut_engine.h). NOT IMPLEMENTED YET.
//
// TODO(FE-10): generate bindings with ffigen from
// engine/include/autocut_engine.h into bindings.g.dart once the native
// library builds (BE-1 / DevOps-3), then implement each call:
//   - load the library per platform (DynamicLibrary.open / process()),
//   - check ac_get_abi_version() major == kExpectedAbiMajor at startup,
//   - register NativeCallable.listener wakeup -> drain ac_engine_poll_event,
//     copy each ac_event into EngineEvent, then ac_event_dispose,
//   - wrap char** results with a takeString() helper + ac_string_free,
//   - read ac_last_error_message() synchronously right after a failure,
//   - run BLOCKING calls (open/close/save_now) off the UI isolate.

import 'engine_api.dart';

class FfiEngine implements EngineApi {
  FfiEngine();

  static Never _missing() => throw const EngineException(
    AcError.notImplemented,
    'ffi_engine_not_available',
  );

  @override
  (int, int) get abiVersion => _missing();

  @override
  String get versionString => _missing();

  @override
  Stream<EngineEvent> get events => const Stream.empty();

  @override
  Future<void> initialize(EngineConfig config) async => _missing();

  @override
  Future<void> dispose() async {}

  @override
  Future<void> setAppState(EngineAppState state) async => _missing();

  @override
  Future<JsonMap> getCapabilities() async => _missing();

  @override
  Future<void> cancelTask(int taskId) async => _missing();

  @override
  Future<void> setTaskPriority(int taskId, TaskPriority priority) async =>
      _missing();

  @override
  EngineTask<ProbeResult> probe(String locator) => _missing();

  @override
  EngineTask<void> thumbnails(ThumbnailRequest request) => _missing();

  @override
  Future<ProjectHandle> createProject(
    String dir, {
    required String name,
    ProjectAspect aspect = ProjectAspect.portrait,
    FrameRate fps = const FrameRate.fps(30),
    String? creatorId,
  }) async => _missing();

  @override
  Future<void> deleteProject(
    String dir, {
    bool deleteOwnedMedia = false,
  }) async => _missing();

  @override
  Future<OpenProjectResult> openProject(String dir) async => _missing();

  @override
  Future<void> closeProject(ProjectHandle project) async => _missing();

  @override
  Future<void> saveProjectNow(ProjectHandle project) async => _missing();

  @override
  Future<void> setAutosaveDelay(ProjectHandle project, Duration delay) async =>
      _missing();

  @override
  Future<JsonMap> readProjectSummary(String dir) async => _missing();

  @override
  Future<void> duplicateProject(
    String srcDir,
    String newDir,
    String newName,
  ) async => _missing();

  @override
  Future<JsonMap> execute(ProjectHandle project, JsonMap command) async =>
      _missing();

  @override
  Future<void> beginTransaction(
    ProjectHandle project,
    String label, {
    bool coalesce = false,
  }) async => _missing();

  @override
  Future<void> commitTransaction(ProjectHandle project) async => _missing();

  @override
  Future<void> rollbackTransaction(ProjectHandle project) async => _missing();

  @override
  Future<void> undo(ProjectHandle project) async => _missing();

  @override
  Future<void> redo(ProjectHandle project) async => _missing();

  @override
  Future<JsonMap> getHistory(ProjectHandle project) async => _missing();

  @override
  Future<int> getRevision(ProjectHandle project) async => _missing();

  @override
  Future<JsonMap> getJson(ProjectHandle project, String query) async =>
      _missing();

  @override
  Future<JsonMap> estimateExport(
    ProjectHandle project,
    ExportSettings settings,
  ) async => _missing();

  @override
  EngineTask<JsonMap> startExport(
    ProjectHandle project,
    ExportSettings settings,
    String outputPath,
  ) => _missing();
}
