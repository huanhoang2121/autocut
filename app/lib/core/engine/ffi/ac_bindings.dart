// dart:ffi bindings for engine/include/autocut_engine.h (ABI 0.6).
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

  /// [0.6] Folder holding `fonts/<family>/*.ttf`; NULL = `<DLL folder>/resources`.
  external Pointer<Utf8> resourcesDir;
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

/// Opaque `ac_waveform*`.
typedef AcWaveformPtr = Pointer<Void>;

final class AcWaveformInfo extends Struct {
  @Uint32()
  external int structSize;
  @Int32()
  external int sampleRate;
  @Int32()
  external int levelCount;
  @Int32()
  external int baseSamplesPerBucket;
  @Int64()
  external int bucketCountLevel0;
  @Int64()
  external int duration;
  @Double()
  external double readyFraction;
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
      ac_waveform_open = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Pointer<Utf8>, Pointer<AcWaveformPtr>),
            int Function(AcEnginePtr, Pointer<Utf8>, Pointer<AcWaveformPtr>)
          >('ac_waveform_open'),
      ac_waveform_close = lib
          .lookupFunction<
            Void Function(AcWaveformPtr),
            void Function(AcWaveformPtr)
          >('ac_waveform_close'),
      ac_waveform_get_info = lib
          .lookupFunction<
            Int32 Function(AcWaveformPtr, Pointer<AcWaveformInfo>),
            int Function(AcWaveformPtr, Pointer<AcWaveformInfo>)
          >('ac_waveform_get_info', isLeaf: true),
      ac_waveform_prioritize = lib
          .lookupFunction<
            Int32 Function(AcWaveformPtr, Int64, Int64),
            int Function(AcWaveformPtr, int, int)
          >('ac_waveform_prioritize'),
      ac_waveform_read = lib
          .lookupFunction<
            Int32 Function(
              AcWaveformPtr,
              Int32,
              Int64,
              Int32,
              Pointer<Uint16>,
              Pointer<Uint8>,
            ),
            int Function(
              AcWaveformPtr,
              int,
              int,
              int,
              Pointer<Uint16>,
              Pointer<Uint8>,
            )
          >('ac_waveform_read', isLeaf: true),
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
  final int Function(AcEnginePtr, Pointer<Utf8>, Pointer<AcWaveformPtr>)
  ac_waveform_open;
  final void Function(AcWaveformPtr) ac_waveform_close;
  final int Function(AcWaveformPtr, Pointer<AcWaveformInfo>)
  ac_waveform_get_info;
  final int Function(AcWaveformPtr, int, int) ac_waveform_prioritize;
  final int Function(
    AcWaveformPtr,
    int,
    int,
    int,
    Pointer<Uint16>,
    Pointer<Uint8>,
  )
  ac_waveform_read;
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

// ------------------------------------------------------------------ text

/// `AC_FONT_LIST_SYSTEM`: also list the fonts installed on the machine.
const int acFontListSystem = 1;

/// `AC_FONT_LIST_RESCAN`: look for fonts added or removed since the last scan.
const int acFontListRescan = 2;

/// Text layer functions (ABI 0.6, engine-api.md 6.7). Kept apart from
/// [AcBindings] so an older engine DLL still loads everything else.
class AcTextBindings {
  AcTextBindings(DynamicLibrary lib)
    : ac_font_list_start = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Int32, Pointer<Uint64>),
            int Function(AcEnginePtr, int, Pointer<Uint64>)
          >('ac_font_list_start'),
      ac_text_measure = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>),
            int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>)
          >('ac_text_measure');

  final int Function(AcEnginePtr, int, Pointer<Uint64>) ac_font_list_start;
  final int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>)
  ac_text_measure;
}

/// Speech recognition (ABI 0.7, engine-api.md 9).
class AcAsrBindings {
  AcAsrBindings(DynamicLibrary lib)
    : ac_asr_start = lib
          .lookupFunction<
            Int32 Function(Pointer<Void>, Pointer<Utf8>, Pointer<Uint64>),
            int Function(Pointer<Void>, Pointer<Utf8>, Pointer<Uint64>)
          >('ac_asr_start'),
      ac_asr_info = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Int32, Pointer<Pointer<Utf8>>),
            int Function(AcEnginePtr, int, Pointer<Pointer<Utf8>>)
          >('ac_asr_info');

  final int Function(Pointer<Void>, Pointer<Utf8>, Pointer<Uint64>)
  ac_asr_start;
  final int Function(AcEnginePtr, int, Pointer<Pointer<Utf8>>) ac_asr_info;
}

/// Forbidden words (ABI 0.8, engine-api.md 9).
class AcProfanityBindings {
  AcProfanityBindings(DynamicLibrary lib)
    : ac_profanity_match = lib
          .lookupFunction<
            Int32 Function(
              AcEnginePtr,
              Pointer<Utf8>,
              Pointer<Utf8>,
              Pointer<Pointer<Utf8>>,
            ),
            int Function(
              AcEnginePtr,
              Pointer<Utf8>,
              Pointer<Utf8>,
              Pointer<Pointer<Utf8>>,
            )
          >('ac_profanity_match'),
      ac_audio_find_word_bounds_start = lib
          .lookupFunction<
            Int32 Function(
              Pointer<Void>,
              Pointer<Utf8>,
              Int64,
              Pointer<Utf8>,
              Pointer<Uint64>,
            ),
            int Function(
              Pointer<Void>,
              Pointer<Utf8>,
              int,
              Pointer<Utf8>,
              Pointer<Uint64>,
            )
          >('ac_audio_find_word_bounds_start');

  final int Function(
    AcEnginePtr,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Pointer<Pointer<Utf8>>,
  )
  ac_profanity_match;
  final int Function(
    Pointer<Void>,
    Pointer<Utf8>,
    int,
    Pointer<Utf8>,
    Pointer<Uint64>,
  )
  ac_audio_find_word_bounds_start;
}

// ---------------------------------------------------------------- preview

/// Opaque `ac_preview*`.
typedef AcPreviewPtr = Pointer<Void>;

/// `AC_OUTPUT_*`.
abstract final class AcOutputKind {
  static const none = 0;
  static const winDxgiShared = 3;
  static const cpuRgba = 4;
}

final class AcPreviewConfig extends Struct {
  @Uint32()
  external int structSize;
  @Int32()
  external int maxWidth;
  @Int32()
  external int maxHeight;
  @Int32()
  external int enableAudio;
}

final class AcOutputTarget extends Struct {
  @Uint32()
  external int structSize;
  @Int32()
  external int kind;
  @Int32()
  external int width;
  @Int32()
  external int height;
  external Pointer<Void> nativeWindow;
  @Int64()
  external int adapterLuid;
}

final class AcPreviewStats extends Struct {
  @Uint32()
  external int structSize;
  @Double()
  external double fpsActual;
  @Int64()
  external int framesPresented;
  @Int64()
  external int framesDropped;
  @Double()
  external double decodeMsP95;
  @Double()
  external double renderMsP95;
  @Double()
  external double avOffsetMs;
  @Int32()
  external int renderScalePct;
  @Int32()
  external int hwDecodeActive;
}

/// Preview functions (engine-api.md 5). Kept apart from [AcBindings] so an
/// engine build without them still loads everything else.
class AcPreviewBindings {
  AcPreviewBindings(DynamicLibrary lib)
    : ac_preview_create = lib
          .lookupFunction<
            Int32 Function(
              AcProjectPtr,
              Pointer<AcPreviewConfig>,
              Pointer<AcPreviewPtr>,
            ),
            int Function(
              AcProjectPtr,
              Pointer<AcPreviewConfig>,
              Pointer<AcPreviewPtr>,
            )
          >('ac_preview_create'),
      ac_preview_destroy = lib
          .lookupFunction<
            Void Function(AcPreviewPtr),
            void Function(AcPreviewPtr)
          >('ac_preview_destroy'),
      ac_preview_set_output = lib
          .lookupFunction<
            Int32 Function(AcPreviewPtr, Pointer<AcOutputTarget>),
            int Function(AcPreviewPtr, Pointer<AcOutputTarget>)
          >('ac_preview_set_output'),
      ac_preview_read_pixels = lib
          .lookupFunction<
            Int32 Function(AcPreviewPtr, Pointer<Uint8>, Int32, Int32, Int32),
            int Function(AcPreviewPtr, Pointer<Uint8>, int, int, int)
          >('ac_preview_read_pixels'),
      ac_preview_seek = lib
          .lookupFunction<
            Int32 Function(AcPreviewPtr, Int64, Int32),
            int Function(AcPreviewPtr, int, int)
          >('ac_preview_seek'),
      ac_preview_play = lib
          .lookupFunction<
            Int32 Function(AcPreviewPtr),
            int Function(AcPreviewPtr)
          >('ac_preview_play'),
      ac_preview_pause = lib
          .lookupFunction<
            Int32 Function(AcPreviewPtr),
            int Function(AcPreviewPtr)
          >('ac_preview_pause'),
      ac_preview_set_rate = lib
          .lookupFunction<
            Int32 Function(AcPreviewPtr, Double),
            int Function(AcPreviewPtr, double)
          >('ac_preview_set_rate'),
      ac_preview_get_state = lib
          .lookupFunction<
            Int32 Function(AcPreviewPtr),
            int Function(AcPreviewPtr)
          >('ac_preview_get_state', isLeaf: true),
      ac_preview_step = lib
          .lookupFunction<
            Int32 Function(AcPreviewPtr, Int32),
            int Function(AcPreviewPtr, int)
          >('ac_preview_step'),
      ac_preview_get_position = lib
          .lookupFunction<
            Int64 Function(AcPreviewPtr),
            int Function(AcPreviewPtr)
          >('ac_preview_get_position', isLeaf: true),
      ac_preview_get_stats = lib
          .lookupFunction<
            Int32 Function(AcPreviewPtr, Pointer<AcPreviewStats>),
            int Function(AcPreviewPtr, Pointer<AcPreviewStats>)
          >('ac_preview_get_stats');

  final int Function(
    AcProjectPtr,
    Pointer<AcPreviewConfig>,
    Pointer<AcPreviewPtr>,
  )
  ac_preview_create;
  final void Function(AcPreviewPtr) ac_preview_destroy;
  final int Function(AcPreviewPtr, Pointer<AcOutputTarget>)
  ac_preview_set_output;
  final int Function(AcPreviewPtr, Pointer<Uint8>, int, int, int)
  ac_preview_read_pixels;
  final int Function(AcPreviewPtr, int, int) ac_preview_seek;
  final int Function(AcPreviewPtr, int) ac_preview_step;
  final int Function(AcPreviewPtr) ac_preview_play;
  final int Function(AcPreviewPtr) ac_preview_pause;
  final int Function(AcPreviewPtr, double) ac_preview_set_rate;
  final int Function(AcPreviewPtr) ac_preview_get_state;
  final int Function(AcPreviewPtr) ac_preview_get_position;
  final int Function(AcPreviewPtr, Pointer<AcPreviewStats>)
  ac_preview_get_stats;
}

/// Plays a piece once and shows a given frame again (m2-motion-overlay.md 1);
/// missing in engines before ABI 0.10.
class AcPreviewRangeBindings {
  AcPreviewRangeBindings(DynamicLibrary lib)
    : ac_preview_play_range = lib
          .lookupFunction<
            Int32 Function(AcPreviewPtr, Int64, Int64, Int64, Int32),
            int Function(AcPreviewPtr, int, int, int, int)
          >('ac_preview_play_range');

  final int Function(AcPreviewPtr, int, int, int, int) ac_preview_play_range;
}

// ---------------------------------------------------------------- sound

/// `ac_recorder_status` (m2-music-voice.md 4).
final class AcRecorderStatus extends Struct {
  @Uint32()
  external int structSize;
  @Int32()
  external int state;
  @Int64()
  external int elapsed;
  @Double()
  external double peakDb;
  @Int32()
  external int reason;
}

/// Listening to a file (m2-music-voice.md 3); missing in older engines.
class AcAuditionBindings {
  AcAuditionBindings(DynamicLibrary lib)
    : ac_audition_play = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Pointer<Utf8>, Int64),
            int Function(AcEnginePtr, Pointer<Utf8>, int)
          >('ac_audition_play'),
      ac_audition_stop = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr),
            int Function(AcEnginePtr)
          >('ac_audition_stop'),
      ac_audition_get = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Pointer<Pointer<Utf8>>),
            int Function(AcEnginePtr, Pointer<Pointer<Utf8>>)
          >('ac_audition_get');

  final int Function(AcEnginePtr, Pointer<Utf8>, int) ac_audition_play;
  final int Function(AcEnginePtr) ac_audition_stop;
  final int Function(AcEnginePtr, Pointer<Pointer<Utf8>>) ac_audition_get;
}

/// Sound of a file as a song (m2-music-regions.md 3); ABI 0.11.
class AcExtractBindings {
  AcExtractBindings(DynamicLibrary lib)
    : ac_audio_extract_start = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Pointer<Utf8>, Pointer<Uint64>),
            int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Uint64>)
          >('ac_audio_extract_start');

  final int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Uint64>)
  ac_audio_extract_start;
}

/// `ac_media_remux_start`; does something since ABI 0.16.
class AcRemuxBindings {
  AcRemuxBindings(DynamicLibrary lib)
    : ac_media_remux_start = lib
          .lookupFunction<AcPackageStartNative, AcPackageStart>(
            'ac_media_remux_start',
          );

  final AcPackageStart ac_media_remux_start;
}

typedef AcPackageStartNative = Int32 Function(
  AcEnginePtr,
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Uint64>,
);
typedef AcPackageStart = int Function(
  AcEnginePtr,
  Pointer<Utf8>,
  Pointer<Utf8>,
  Pointer<Uint64>,
);

/// Project packages (m3-project-package.md); work since ABI 0.12.
class AcPackageBindings {
  AcPackageBindings(DynamicLibrary lib)
    : ac_package_export_estimate_start = lib
          .lookupFunction<AcPackageStartNative, AcPackageStart>(
            'ac_package_export_estimate_start',
          ),
      ac_package_export_start = lib
          .lookupFunction<
            Int32 Function(
              AcEnginePtr,
              Pointer<Utf8>,
              Pointer<Utf8>,
              Pointer<Utf8>,
              Pointer<Uint64>,
            ),
            int Function(
              AcEnginePtr,
              Pointer<Utf8>,
              Pointer<Utf8>,
              Pointer<Utf8>,
              Pointer<Uint64>,
            )
          >('ac_package_export_start'),
      ac_package_inspect_start = lib
          .lookupFunction<AcPackageStartNative, AcPackageStart>(
            'ac_package_inspect_start',
          ),
      ac_package_import_start = lib
          .lookupFunction<AcPackageStartNative, AcPackageStart>(
            'ac_package_import_start',
          ),
      ac_package_import_finish = lib
          .lookupFunction<
            Int32 Function(
              AcEnginePtr,
              Pointer<Utf8>,
              Int32,
              Pointer<Pointer<Utf8>>,
            ),
            int Function(
              AcEnginePtr,
              Pointer<Utf8>,
              int,
              Pointer<Pointer<Utf8>>,
            )
          >('ac_package_import_finish'),
      ac_project_query_owned_media = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>),
            int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>)
          >('ac_project_query_owned_media');

  final AcPackageStart ac_package_export_estimate_start;
  final int Function(
    AcEnginePtr,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Pointer<Uint64>,
  )
  ac_package_export_start;
  final AcPackageStart ac_package_inspect_start;
  final AcPackageStart ac_package_import_start;
  final int Function(AcEnginePtr, Pointer<Utf8>, int, Pointer<Pointer<Utf8>>)
  ac_package_import_finish;
  final int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>)
  ac_project_query_owned_media;
}

/// Microphone (m2-music-voice.md 4); missing in older engines.
class AcRecorderBindings {
  AcRecorderBindings(DynamicLibrary lib)
    : ac_audio_inputs = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Pointer<Pointer<Utf8>>),
            int Function(AcEnginePtr, Pointer<Pointer<Utf8>>)
          >('ac_audio_inputs'),
      ac_recorder_open = lib
          .lookupFunction<
            Int32 Function(AcProjectPtr, Pointer<Utf8>, Pointer<Pointer<Void>>),
            int Function(AcProjectPtr, Pointer<Utf8>, Pointer<Pointer<Void>>)
          >('ac_recorder_open'),
      ac_recorder_close = lib
          .lookupFunction<
            Void Function(Pointer<Void>),
            void Function(Pointer<Void>)
          >('ac_recorder_close'),
      ac_recorder_start = lib
          .lookupFunction<
            Int32 Function(Pointer<Void>, AcPreviewPtr, Pointer<Utf8>),
            int Function(Pointer<Void>, AcPreviewPtr, Pointer<Utf8>)
          >('ac_recorder_start'),
      ac_recorder_stop = lib
          .lookupFunction<
            Int32 Function(Pointer<Void>, Pointer<Pointer<Utf8>>),
            int Function(Pointer<Void>, Pointer<Pointer<Utf8>>)
          >('ac_recorder_stop'),
      ac_recorder_get = lib
          .lookupFunction<
            Int32 Function(Pointer<Void>, Pointer<AcRecorderStatus>),
            int Function(Pointer<Void>, Pointer<AcRecorderStatus>)
          >('ac_recorder_get'),
      ac_recording_discard = lib
          .lookupFunction<
            Int32 Function(AcProjectPtr, Pointer<Utf8>),
            int Function(AcProjectPtr, Pointer<Utf8>)
          >('ac_recording_discard');

  final int Function(AcEnginePtr, Pointer<Pointer<Utf8>>) ac_audio_inputs;
  final int Function(AcProjectPtr, Pointer<Utf8>, Pointer<Pointer<Void>>)
  ac_recorder_open;
  final void Function(Pointer<Void>) ac_recorder_close;
  final int Function(Pointer<Void>, AcPreviewPtr, Pointer<Utf8>)
  ac_recorder_start;
  final int Function(Pointer<Void>, Pointer<Pointer<Utf8>>) ac_recorder_stop;
  final int Function(Pointer<Void>, Pointer<AcRecorderStatus>) ac_recorder_get;
  final int Function(AcProjectPtr, Pointer<Utf8>) ac_recording_discard;
}

/// Automatic music volume (m3-music-auto-volume.md); ABI 0.14.
class AcAutoVolumeBindings {
  AcAutoVolumeBindings(DynamicLibrary lib)
    : ac_music_scene_analyze_start = lib
          .lookupFunction<
            Int32 Function(AcProjectPtr, Pointer<Utf8>, Pointer<Uint64>),
            int Function(AcProjectPtr, Pointer<Utf8>, Pointer<Uint64>)
          >('ac_music_scene_analyze_start'),
      ac_clip_sample_volume_keyframes = lib
          .lookupFunction<
            Int32 Function(
              AcProjectPtr,
              Pointer<Utf8>,
              Int64,
              Int64,
              Int32,
              Pointer<Float>,
            ),
            int Function(
              AcProjectPtr,
              Pointer<Utf8>,
              int,
              int,
              int,
              Pointer<Float>,
            )
          >('ac_clip_sample_volume_keyframes');

  final int Function(AcProjectPtr, Pointer<Utf8>, Pointer<Uint64>)
  ac_music_scene_analyze_start;
  final int Function(AcProjectPtr, Pointer<Utf8>, int, int, int, Pointer<Float>)
  ac_clip_sample_volume_keyframes;
}

/// Automatic talkshow (m3-talkshow-auto.md); ABI 0.15.
class AcTalkshowBindings {
  AcTalkshowBindings(DynamicLibrary lib)
    : ac_talkshow_analyze_start = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Pointer<Utf8>, Pointer<Uint64>),
            int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Uint64>)
          >('ac_talkshow_analyze_start'),
      ac_talkshow_propose = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>),
            int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>)
          >('ac_talkshow_propose'),
      ac_talkshow_default_rules = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Pointer<Pointer<Utf8>>),
            int Function(AcEnginePtr, Pointer<Pointer<Utf8>>)
          >('ac_talkshow_default_rules'),
      ac_talkshow_window = lib
          .lookupFunction<
            Int32 Function(AcEnginePtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>),
            int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>)
          >('ac_talkshow_window'),
      ac_talkshow_overview = lib
          .lookupFunction<
            Int32 Function(
              AcEnginePtr,
              Pointer<Utf8>,
              Int32,
              Pointer<Pointer<Utf8>>,
            ),
            int Function(
              AcEnginePtr,
              Pointer<Utf8>,
              int,
              Pointer<Pointer<Utf8>>,
            )
          >('ac_talkshow_overview');

  final int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Uint64>)
  ac_talkshow_analyze_start;
  final int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>)
  ac_talkshow_propose;
  final int Function(AcEnginePtr, Pointer<Pointer<Utf8>>)
  ac_talkshow_default_rules;
  final int Function(AcEnginePtr, Pointer<Utf8>, Pointer<Pointer<Utf8>>)
  ac_talkshow_window;
  final int Function(AcEnginePtr, Pointer<Utf8>, int, Pointer<Pointer<Utf8>>)
  ac_talkshow_overview;
}
