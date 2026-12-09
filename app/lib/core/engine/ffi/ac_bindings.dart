// dart:ffi bindings for engine/include/autocut_engine.h (ABI 0.5).
//
// Hand-written subset (only the functions FfiEngine calls) because ffigen
// needs libclang, which is not installed on the dev machines yet. Struct
// layouts and signatures mirror the header 1:1; when the header changes,
// update this file (or switch to ffigen.yaml once LLVM is available —
// noted for DevOps in the FE-3 report).

// ignore_for_file: non_constant_identifier_names

import 'dart:ffi';

import 'package:ffi/ffi.dart';

/// Opaque `ac_engine*` / `ac_project*`.
typedef AcEnginePtr = Pointer<Void>;
typedef AcProjectPtr = Pointer<Void>;

/// `ac_wakeup_fn`.
typedef AcWakeupNative = Void Function(Pointer<Void> userData);

final class AcBuffer extends Struct {
  external Pointer<Uint8> data;
  @Size()
  external int size;
}

final class AcEngineConfig extends Struct {
  @Uint32()
  external int structSize;
  external Pointer<Utf8> appDataDir;
  external Pointer<Utf8> cacheDir;
  external Pointer<Utf8> tempDir;
  @Int64()
  external int cacheQuotaBytes;
  @Int32()
  external int maxWorkerThreads;
  @Int32()
  external int logLevel;
  external Pointer<Void> logFn;
  external Pointer<Void> logUserData;
  external Pointer<Void> platformOpenFn;
  external Pointer<Void> platformCloseFn;
  external Pointer<Void> platformUserData;
  external Pointer<Void> androidJavaVm;
}

final class AcEvent extends Struct {
  @Int32()
  external int type;
  @Int32()
  external int error;
  @Uint64()
  external int taskId;
  @Double()
  external double progress;
  @Int64()
  external int etaMs;
  @Int64()
  external int valueI64;
  @Int64()
  external int value2I64;
  external Pointer<Utf8> objectId;
  external Pointer<Utf8> json;
  external AcBuffer buffer;
}

final class AcThumbnailRequest extends Struct {
  @Uint32()
  external int structSize;
  external Pointer<Utf8> locator;
  external Pointer<Int64> times;
  @Int32()
  external int timeCount;
  @Int32()
  external int maxWidth;
  @Int32()
  external int maxHeight;
  @Int32()
  external int pixelFormat;
  @Int32()
  external int accurate;
}

/// Resolved engine functions of one loaded library.
class AcBindings {
  AcBindings(DynamicLibrary lib)
    : ac_get_abi_version = lib
          .lookupFunction<Uint32 Function(), int Function()>(
            'ac_get_abi_version',
            isLeaf: true,
          ),
      ac_get_version_string = lib
          .lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>(
            'ac_get_version_string',
            isLeaf: true,
          ),
      ac_last_error_message = lib
          .lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>(
            'ac_last_error_message',
            isLeaf: true,
          ),
      ac_string_free = lib
          .lookupFunction<
            Void Function(Pointer<Utf8>),
            void Function(Pointer<Utf8>)
          >('ac_string_free', isLeaf: true),
      ac_engine_create = lib
          .lookupFunction<
            Int32 Function(Pointer<AcEngineConfig>, Pointer<AcEnginePtr>),
            int Function(Pointer<AcEngineConfig>, Pointer<AcEnginePtr>)
          >('ac_engine_create'),
      ac_engine_destroy = lib
          .lookupFunction<
            Void Function(AcEnginePtr),
            void Function(AcEnginePtr)
          >('ac_engine_destroy'),
      ac_engine_get_capabilities = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Pointer<Pointer<Utf8>>),
            int Function(AcEnginePtr, Pointer<Pointer<Utf8>>)
          >('ac_engine_get_capabilities'),
      ac_engine_set_app_state = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Int32),
            int Function(AcEnginePtr, int)
          >('ac_engine_set_app_state'),
      ac_engine_set_wakeup_callback = lib
          .lookupFunction<
            Int32 Function(
              AcEnginePtr,
              Pointer<NativeFunction<AcWakeupNative>>,
              Pointer<Void>,
            ),
            int Function(
              AcEnginePtr,
              Pointer<NativeFunction<AcWakeupNative>>,
              Pointer<Void>,
            )
          >('ac_engine_set_wakeup_callback'),
      ac_engine_poll_event = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Pointer<AcEvent>),
            int Function(AcEnginePtr, Pointer<AcEvent>)
          >('ac_engine_poll_event'),
      ac_event_dispose = lib
          .lookupFunction<
            Void Function(Pointer<AcEvent>),
            void Function(Pointer<AcEvent>)
          >('ac_event_dispose'),
      ac_task_cancel = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Uint64),
            int Function(AcEnginePtr, int)
          >('ac_task_cancel'),
      ac_task_set_priority = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Uint64, Int32),
            int Function(AcEnginePtr, int, int)
          >('ac_task_set_priority'),
      ac_media_probe_start = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Pointer<Utf8>, Pointer<Uint64>),
            int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Uint64>)
          >('ac_media_probe_start'),
      ac_thumbnails_start = lib
          .lookupFunction<
            Int32 Function(
              AcEnginePtr,
              Pointer<AcThumbnailRequest>,
              Pointer<Uint64>,
            ),
            int Function(
              AcEnginePtr,
              Pointer<AcThumbnailRequest>,
              Pointer<Uint64>,
            )
          >('ac_thumbnails_start'),
      ac_project_create = lib
          .lookupFunction<
            Int32 Function(
              AcEnginePtr,
              Pointer<Utf8>,
              Pointer<Utf8>,
              Pointer<AcProjectPtr>,
            ),
            int Function(
              AcEnginePtr,
              Pointer<Utf8>,
              Pointer<Utf8>,
              Pointer<AcProjectPtr>,
            )
          >('ac_project_create'),
      ac_project_open = lib
          .lookupFunction<
            Int32 Function(
              AcEnginePtr,
              Pointer<Utf8>,
              Pointer<AcProjectPtr>,
              Pointer<Pointer<Utf8>>,
            ),
            int Function(
              AcEnginePtr,
              Pointer<Utf8>,
              Pointer<AcProjectPtr>,
              Pointer<Pointer<Utf8>>,
            )
          >('ac_project_open'),
      ac_project_close = lib
          .lookupFunction<
            Int32 Function(AcProjectPtr),
            int Function(AcProjectPtr)
          >('ac_project_close'),
      ac_project_save_now = lib
          .lookupFunction<
            Int32 Function(AcProjectPtr),
            int Function(AcProjectPtr)
          >('ac_project_save_now'),
      ac_project_set_autosave_delay = lib
          .lookupFunction<
            Int32 Function(AcProjectPtr, Int32),
            int Function(AcProjectPtr, int)
          >('ac_project_set_autosave_delay'),
      ac_project_read_summary = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>),
            int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>)
          >('ac_project_read_summary'),
      ac_project_duplicate = lib
          .lookupFunction<
            Int32 Function(
              AcEnginePtr,
              Pointer<Utf8>,
              Pointer<Utf8>,
              Pointer<Utf8>,
            ),
            int Function(
              AcEnginePtr,
              Pointer<Utf8>,
              Pointer<Utf8>,
              Pointer<Utf8>,
            )
          >('ac_project_duplicate'),
      ac_project_delete = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Pointer<Utf8>, Int32),
            int Function(AcEnginePtr, Pointer<Utf8>, int)
          >('ac_project_delete'),
      ac_project_execute = lib
          .lookupFunction<
            Int32 Function(AcProjectPtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>),
            int Function(AcProjectPtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>)
          >('ac_project_execute'),
      ac_project_begin_transaction = lib
          .lookupFunction<
            Int32 Function(AcProjectPtr, Pointer<Utf8>, Int32),
            int Function(AcProjectPtr, Pointer<Utf8>, int)
          >('ac_project_begin_transaction'),
      ac_project_commit_transaction = lib
          .lookupFunction<
            Int32 Function(AcProjectPtr),
            int Function(AcProjectPtr)
          >('ac_project_commit_transaction'),
      ac_project_rollback_transaction = lib
          .lookupFunction<
            Int32 Function(AcProjectPtr),
            int Function(AcProjectPtr)
          >('ac_project_rollback_transaction'),
      ac_project_undo = lib
          .lookupFunction<
            Int32 Function(AcProjectPtr),
            int Function(AcProjectPtr)
          >('ac_project_undo'),
      ac_project_redo = lib
          .lookupFunction<
            Int32 Function(AcProjectPtr),
            int Function(AcProjectPtr)
          >('ac_project_redo'),
      ac_project_get_history = lib
          .lookupFunction<
            Int32 Function(AcProjectPtr, Pointer<Pointer<Utf8>>),
            int Function(AcProjectPtr, Pointer<Pointer<Utf8>>)
          >('ac_project_get_history'),
      ac_project_get_revision = lib
          .lookupFunction<
            Int64 Function(AcProjectPtr),
            int Function(AcProjectPtr)
          >('ac_project_get_revision'),
      ac_project_get_json = lib
          .lookupFunction<
            Int32 Function(AcProjectPtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>),
            int Function(AcProjectPtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>)
          >('ac_project_get_json'),
      ac_export_estimate = lib
          .lookupFunction<
            Int32 Function(AcProjectPtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>),
            int Function(AcProjectPtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>)
          >('ac_export_estimate'),
      ac_export_start = lib
          .lookupFunction<
            Int32 Function(
              AcProjectPtr,
              Pointer<Utf8>,
              Pointer<Utf8>,
              Pointer<Uint64>,
            ),
            int Function(
              AcProjectPtr,
              Pointer<Utf8>,
              Pointer<Utf8>,
              Pointer<Uint64>,
            )
          >('ac_export_start');

  final int Function() ac_get_abi_version;
  final Pointer<Utf8> Function() ac_get_version_string;
  final Pointer<Utf8> Function() ac_last_error_message;
  final void Function(Pointer<Utf8>) ac_string_free;
  final int Function(Pointer<AcEngineConfig>, Pointer<AcEnginePtr>)
  ac_engine_create;
  final void Function(AcEnginePtr) ac_engine_destroy;
  final int Function(AcEnginePtr, Pointer<Pointer<Utf8>>)
  ac_engine_get_capabilities;
  final int Function(AcEnginePtr, int) ac_engine_set_app_state;
  final int Function(
    AcEnginePtr,
    Pointer<NativeFunction<AcWakeupNative>>,
    Pointer<Void>,
  )
  ac_engine_set_wakeup_callback;
  final int Function(AcEnginePtr, Pointer<AcEvent>) ac_engine_poll_event;
  final void Function(Pointer<AcEvent>) ac_event_dispose;
  final int Function(AcEnginePtr, int) ac_task_cancel;
  final int Function(AcEnginePtr, int, int) ac_task_set_priority;
  final int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Uint64>)
  ac_media_probe_start;
  final int Function(AcEnginePtr, Pointer<AcThumbnailRequest>, Pointer<Uint64>)
  ac_thumbnails_start;
  final int Function(
    AcEnginePtr,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Pointer<AcProjectPtr>,
  )
  ac_project_create;
  final int Function(
    AcEnginePtr,
    Pointer<Utf8>,
    Pointer<AcProjectPtr>,
    Pointer<Pointer<Utf8>>,
  )
  ac_project_open;
  final int Function(AcProjectPtr) ac_project_close;
  final int Function(AcProjectPtr) ac_project_save_now;
  final int Function(AcProjectPtr, int) ac_project_set_autosave_delay;
  final int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>)
  ac_project_read_summary;
  final int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>)
  ac_project_duplicate;
  final int Function(AcEnginePtr, Pointer<Utf8>, int) ac_project_delete;
  final int Function(AcProjectPtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>)
  ac_project_execute;
  final int Function(AcProjectPtr, Pointer<Utf8>, int)
  ac_project_begin_transaction;
  final int Function(AcProjectPtr) ac_project_commit_transaction;
  final int Function(AcProjectPtr) ac_project_rollback_transaction;
  final int Function(AcProjectPtr) ac_project_undo;
  final int Function(AcProjectPtr) ac_project_redo;
  final int Function(AcProjectPtr, Pointer<Pointer<Utf8>>)
  ac_project_get_history;
  final int Function(AcProjectPtr) ac_project_get_revision;
  final int Function(AcProjectPtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>)
  ac_project_get_json;
  final int Function(AcProjectPtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>)
  ac_export_estimate;
  final int Function(
    AcProjectPtr,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Pointer<Uint64>,
  )
  ac_export_start;
}
