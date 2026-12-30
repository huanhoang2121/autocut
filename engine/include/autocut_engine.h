/*
 * autocut_engine.h - Public C API of the Autocut video engine.
 *
 * STATUS: DRAFT v0.5 (2026-12-07). Implemented: versioning, errors, memory
 * helpers, engine lifecycle, events and task control (BE-1); project editing,
 * transactions and undo/redo (BE-3); project create/open/save/autosave/close,
 * summary, duplicate, delete (BE-4). Every other function is exported and
 * returns AC_ERR_NOT_IMPLEMENTED for now. See
 * docs/03-architecture/engine-api.md for the contract, stability levels and
 * the JSON schemas referenced below.
 *
 * Stability markers used in comments:
 *   [STABLE-M1]  Intended to be frozen for M1 after spike S2; changes need an
 *                engine-api.md change log entry and FE sign-off.
 *   [DRAFT]      Shape may still change during M1.
 *   [SKETCH]     M2/M3 outline only; will change.
 *
 * General rules (details in engine-api.md):
 *   - Pure C, no C++ types, no exceptions cross this boundary.
 *   - All strings are UTF-8, NUL-terminated. Input strings are borrowed for the
 *     duration of the call only (the engine copies what it keeps).
 *   - Strings/buffers returned by the engine are owned by the caller and must
 *     be released with ac_string_free / ac_buffer_free / ac_event_dispose.
 *   - Every function returning ac_result never blocks on I/O, GPU or decoding
 *     unless documented ("BLOCKING"). Long work runs as tasks.
 *   - All functions are thread-safe unless documented otherwise.
 *   - Time is int64 "flicks": 1 second = 705,600,000 flicks (AC_FLICKS_PER_SECOND).
 */
#ifndef AUTOCUT_ENGINE_H
#define AUTOCUT_ENGINE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* ------------------------------------------------------------------------- */
/* Export macro                                                              */
/* ------------------------------------------------------------------------- */
#if defined(_WIN32)
#  if defined(AC_ENGINE_BUILD)
#    define AC_API __declspec(dllexport)
#  else
#    define AC_API __declspec(dllimport)
#  endif
#else
#  define AC_API __attribute__((visibility("default")))
#endif

/* ------------------------------------------------------------------------- */
/* Versioning [STABLE-M1]                                                    */
/* ------------------------------------------------------------------------- */
/* ABI major changes break binary compatibility; minor changes only add. */
#define AC_ABI_VERSION_MAJOR 0
#define AC_ABI_VERSION_MINOR 16

#define AC_FLICKS_PER_SECOND 705600000LL

/* Returns (major << 16) | minor of the loaded library. The Dart side must
 * compare with the header it was generated from and refuse to run on a major
 * mismatch. */
AC_API uint32_t ac_get_abi_version(void);
/* Human readable engine version, e.g. "0.1.0+abc123". Static storage; do not free. */
AC_API const char* ac_get_version_string(void);

/* ------------------------------------------------------------------------- */
/* Result codes [STABLE-M1]                                                  */
/* ------------------------------------------------------------------------- */
typedef int32_t ac_result;

enum {
  AC_OK = 0,
  AC_ERR_INVALID_ARGUMENT = 1,   /* null pointer, out of range value, bad JSON */
  AC_ERR_INVALID_STATE = 2,      /* call not allowed now (e.g. edit during export commit) */
  AC_ERR_NOT_FOUND = 3,          /* unknown id / file does not exist */
  AC_ERR_IO = 4,                 /* read/write failure */
  AC_ERR_DISK_FULL = 5,
  AC_ERR_NO_MEMORY = 6,
  AC_ERR_UNSUPPORTED_FORMAT = 7, /* container/codec not supported (F-002) */
  AC_ERR_CORRUPT_FILE = 8,       /* damaged media or project file */
  AC_ERR_DRM_PROTECTED = 9,      /* F-002 "file duoc bao ve" */
  AC_ERR_MEDIA_OFFLINE = 10,     /* referenced media missing (F-001 relink) */
  AC_ERR_VERSION_TOO_NEW = 11,   /* project written by a newer app (F-001) */
  AC_ERR_PROJECT_LOCKED = 12,    /* project already open elsewhere (F-001) */
  AC_ERR_CANCELLED = 13,
  AC_ERR_BUSY = 14,              /* e.g. another export already running (F-023) */
  AC_ERR_DECODER = 15,
  AC_ERR_ENCODER = 16,
  AC_ERR_GPU = 17,
  AC_ERR_UNSUPPORTED_ON_DEVICE = 18, /* e.g. 4K60 export, AI on low-end device */
  AC_ERR_MODEL_MISSING = 19,     /* AI model not installed / checksum mismatch */
  AC_ERR_ABI_MISMATCH = 20,
  AC_ERR_NOT_IMPLEMENTED = 21,
  AC_ERR_FILE_TOO_LARGE = 22,    /* [0.3] destination file system cannot hold a file
                                    this large (e.g. FAT32 4 GiB limit) - F-073 */
  AC_ERR_INTERNAL = 99
};

/* Detailed message for the last error that occurred on the CALLING THREAD.
 * Valid until the next ac_* call on the same thread. Do not free. Never NULL
 * (empty string when no detail). Intended for logs, not for end-user text. */
AC_API const char* ac_last_error_message(void);

/* ------------------------------------------------------------------------- */
/* Memory helpers [STABLE-M1]                                                */
/* ------------------------------------------------------------------------- */
/* Free a string returned through a `char** out_*` parameter. NULL is a no-op. */
AC_API void ac_string_free(char* s);

typedef struct ac_buffer {
  uint8_t* data;
  size_t size;
} ac_buffer;

/* Free buffer->data allocated by the engine and zero the struct. NULL-safe. */
AC_API void ac_buffer_free(ac_buffer* buffer);

/* ------------------------------------------------------------------------- */
/* Opaque handles                                                            */
/* ------------------------------------------------------------------------- */
typedef struct ac_engine ac_engine;     /* one per process */
typedef struct ac_project ac_project;   /* an open project document */
typedef struct ac_preview ac_preview;   /* a preview player bound to a project */
typedef struct ac_waveform ac_waveform; /* read access to a media waveform cache */
typedef struct ac_recorder ac_recorder; /* [0.9] an open microphone bound to a project */

typedef uint64_t ac_task_id;            /* 0 is never a valid task id */

/* ------------------------------------------------------------------------- */
/* Logging [STABLE-M1]                                                       */
/* ------------------------------------------------------------------------- */
enum { AC_LOG_ERROR = 0, AC_LOG_WARN = 1, AC_LOG_INFO = 2, AC_LOG_DEBUG = 3, AC_LOG_TRACE = 4 };

/* Called from ANY engine thread. Must be fast and thread-safe; `message` is
 * valid only during the call. Use a native sink (file/os_log/logcat); do not
 * route to Dart synchronously. */
typedef void (*ac_log_fn)(void* user_data, int32_t level, const char* tag, const char* message);

/* ------------------------------------------------------------------------- */
/* Platform file access [DRAFT]                                              */
/* ------------------------------------------------------------------------- */
/* Optional resolver for non-file locators (Android content:// URIs, iOS
 * bookmarks). Implemented by the native platform plugin, NOT by Dart.
 * Must be callable from any engine thread.
 * open_fn returns a readable file descriptor (POSIX) / HANDLE cast to intptr_t
 * (Windows) or -1 on failure; the engine calls close_fn when done. */
typedef intptr_t (*ac_platform_open_fn)(void* user_data, const char* locator_utf8);
typedef void (*ac_platform_close_fn)(void* user_data, intptr_t fd);

/* ------------------------------------------------------------------------- */
/* Engine lifecycle [STABLE-M1]                                              */
/* ------------------------------------------------------------------------- */
typedef struct ac_engine_config {
  uint32_t struct_size;          /* = sizeof(ac_engine_config); for forward compat */
  const char* app_data_dir;      /* projects, userdata, downloads state (UTF-8, absolute) */
  const char* cache_dir;         /* waveform/thumbnail/proxy/asr/stem cache */
  const char* temp_dir;          /* task temp files; cleaned on start */
  int64_t cache_quota_bytes;     /* 0 = engine default for the platform */
  int32_t max_worker_threads;    /* 0 = auto */
  int32_t log_level;             /* AC_LOG_* */
  ac_log_fn log_fn;              /* may be NULL */
  void* log_user_data;
  ac_platform_open_fn platform_open_fn;   /* may be NULL on desktop */
  ac_platform_close_fn platform_close_fn;
  void* platform_user_data;
  void* android_java_vm;         /* JavaVM* (Android only, for MediaCodec); else NULL */
  /* [0.6] Folder with the engine resources ("fonts/<family>/*.ttf" bundled
   * OFL fonts). NULL or "" = "<folder of the engine library>/resources".
   * macOS/iOS bundles: pass the path inside the app bundle. Older callers
   * with a smaller struct_size get the default. */
  const char* resources_dir;
} ac_engine_config;

/* Creates the engine. BLOCKING (short: creates threads, probes GPU). Call once. */
AC_API ac_result ac_engine_create(const ac_engine_config* config, ac_engine** out_engine);
/* Cancels all tasks, closes projects/previews still open, joins threads.
 * BLOCKING (bounded, target < 2 s). Handles derived from the engine become invalid. */
AC_API void ac_engine_destroy(ac_engine* engine);

/* JSON describing device capabilities: GPU backend, hw decoders, available
 * encoders per codec ("system" hw/OS encoder, "x264"/"x265" only in the GPL
 * FFmpeg flavor), FFmpeg build flavor, max export resolution/fps, AI
 * availability. Schema: engine-api.md sec. 4.4. */
AC_API ac_result ac_engine_get_capabilities(ac_engine* engine, char** out_json);

enum {
  AC_APP_STATE_FOREGROUND = 0,
  AC_APP_STATE_BACKGROUND = 1,
  AC_APP_STATE_BACKGROUND_GRANTED = 2 /* [0.4] in background WITH an OS execution grant (Android FGS) */
};
/* Mobile lifecycle:
 * - BACKGROUND: pauses GPU work (preview, export render), pauses AI tasks at the
 *   next checkpoint and [0.4] pauses export jobs at the next checkpoint
 *   (reason "app_background"; they resume automatically on FOREGROUND).
 *   iOS always uses this state when the app leaves the foreground (no background
 *   export on iPhone, ADR-011 decision 2026-12-05).
 * - BACKGROUND_GRANTED [0.4]: the host holds an execution grant (today: Android
 *   foreground service only). Preview and AI stay paused; export jobs keep
 *   running on the normal GPU/HW path. If that path fails in background (EGL /
 *   MediaCodec errors) the engine pauses the job with reason "resources_lost"
 *   at a segment boundary (there is no CPU render path). Desktop hosts never
 *   need to call this (they stay FOREGROUND). */
AC_API ac_result ac_engine_set_app_state(ac_engine* engine, int32_t state);

/* OS low-memory signal: engine drops frame caches and unloads idle models. */
AC_API void ac_engine_on_memory_warning(ac_engine* engine);

/* ------------------------------------------------------------------------- */
/* Events: wakeup + poll [STABLE-M1]                                         */
/* ------------------------------------------------------------------------- */
/* Called from ANY engine thread when the event queue becomes non-empty.
 * It carries no data; the receiver must call ac_engine_poll_event until it
 * returns 0. Designed for Dart NativeCallable.listener. */
typedef void (*ac_wakeup_fn)(void* user_data);
AC_API ac_result ac_engine_set_wakeup_callback(ac_engine* engine, ac_wakeup_fn fn, void* user_data);

enum {
  AC_EVENT_NONE = 0,
  /* tasks */
  AC_EVENT_TASK_PROGRESS = 1,     /* task_id, progress, eta_ms, json: optional detail */
  AC_EVENT_TASK_COMPLETED = 2,    /* task_id, json: result (schema per task kind) */
  AC_EVENT_TASK_FAILED = 3,       /* task_id, error, json: {"message":..} */
  AC_EVENT_TASK_CANCELLED = 4,    /* task_id */
  /* project */
  AC_EVENT_PROJECT_CHANGED = 10,  /* object_id = project id, value_i64 = revision, json: changed ids */
  AC_EVENT_PROJECT_SAVED = 11,    /* value_i64 = revision saved */
  AC_EVENT_PROJECT_SAVE_FAILED = 12, /* error (e.g. AC_ERR_DISK_FULL) */
  AC_EVENT_MEDIA_STATUS = 13,     /* json: {"mediaId":..,"status":"online|offline|probing"} */
  /* [0.6] A text clip refers to a font that is not available on this machine;
   * the clip is drawn with the preset default font. object_id = project id,
   * json: {"clipIds":[..],"font":{..},"fallback":{..},"reason":"font_not_found"} */
  AC_EVENT_FONT_MISSING = 14,
  /* preview */
  AC_EVENT_PLAYBACK_STATE = 20,   /* value_i64: AC_PLAYBACK_*; position in value2_i64 */
  AC_EVENT_PREVIEW_ERROR = 21,    /* error */
  /* caches */
  AC_EVENT_WAVEFORM_UPDATED = 30, /* json: {"fingerprint":..,"level":..,"tiles":[..]} */
  AC_EVENT_THUMBNAIL_READY = 31,  /* task_id, value_i64 = index in request, image in `buffer` */
  /* AI (M2/M3) */
  AC_EVENT_STEM_READY = 40,       /* [SKETCH] json: {"clipId":..,"range":[..]} */
  AC_EVENT_MODEL_STATE = 41,      /* [SKETCH] json: {"modelId":..,"state":..} */
  /* export jobs [0.4 DRAFT] - object_id = job id */
  AC_EVENT_EXPORT_JOB_STATE = 50,    /* json: job status (engine-api.md sec. 16.4) */
  AC_EVENT_EXPORT_JOB_PROGRESS = 51, /* progress (whole job), eta_ms, value_i64 = items done,
                                        json: {"itemId":..,"itemProgress":..} */
  AC_EVENT_EXPORT_ITEM_DONE = 52,    /* error, json: item result (engine-api.md sec. 16.4) */
  /* [0.5] The engine switched from the requested encoder to the software
   * fallback (allowFallback=true, F-023). Emitted ONCE per output file, at the
   * moment of the switch, for ac_export_start (task_id set, object_id NULL) and
   * for export jobs (task_id 0, object_id = job id). error = the encoder error
   * that triggered it (usually AC_ERR_ENCODER). json (engine-api.md sec. 7.2):
   * {"itemId":"hl05"|null,"requested":"system","failed":"h264_mediacodec",
   *  "used":"x264"|"openh264","stage":"init"|"runtime","restartedFromFl":0,
   *  "reasonCode":"session_invalid"|"init_failed"|"encode_error"|..}
   * The same facts are repeated in the result ("encoder.fallback*"), so a UI
   * that missed the event (e.g. app restarted) can still tell the user. */
  AC_EVENT_EXPORT_ENCODER_FALLBACK = 53
};

typedef struct ac_event {
  int32_t type;          /* AC_EVENT_* */
  ac_result error;       /* AC_OK unless the event reports a failure */
  ac_task_id task_id;    /* 0 if not task-related */
  double progress;       /* 0..1 for TASK_PROGRESS, else 0 */
  int64_t eta_ms;        /* -1 if unknown */
  int64_t value_i64;
  int64_t value2_i64;
  char* object_id;       /* engine-owned until ac_event_dispose; may be NULL */
  char* json;            /* engine-owned until ac_event_dispose; may be NULL */
  ac_buffer buffer;      /* engine-owned until ac_event_dispose; may be empty */
} ac_event;

/* Pops one event into *out_event. Returns 1 if an event was written, 0 if the
 * queue is empty, negative ac_result on error. Every written event MUST be
 * released with ac_event_dispose. */
AC_API int32_t ac_engine_poll_event(ac_engine* engine, ac_event* out_event);
AC_API void ac_event_dispose(ac_event* event);

/* ------------------------------------------------------------------------- */
/* Tasks [STABLE-M1]                                                         */
/* ------------------------------------------------------------------------- */
/* Request cancellation. Completion is reported by AC_EVENT_TASK_CANCELLED (or
 * COMPLETED/FAILED if it finished first). Unknown/finished id -> AC_ERR_NOT_FOUND. */
AC_API ac_result ac_task_cancel(ac_engine* engine, ac_task_id task);

enum { AC_PRIORITY_INTERACTIVE = 0, AC_PRIORITY_USER = 1, AC_PRIORITY_BACKGROUND = 2 };
AC_API ac_result ac_task_set_priority(ac_engine* engine, ac_task_id task, int32_t priority);

/* ------------------------------------------------------------------------- */
/* Media probe, thumbnails [STABLE-M1 / DRAFT]                               */
/* ------------------------------------------------------------------------- */
/* Async probe of a file path or platform locator. Result JSON (engine-api.md
 * sec. 7.1): duration, streams, codecs, size, rotation, fps, vfr, audio, fingerprint.
 * Failure codes: AC_ERR_UNSUPPORTED_FORMAT, AC_ERR_CORRUPT_FILE, AC_ERR_DRM_PROTECTED,
 * AC_ERR_NOT_FOUND. [STABLE-M1] */
AC_API ac_result ac_media_probe_start(ac_engine* engine, const char* locator, ac_task_id* out_task);

enum { AC_PIXEL_RGBA8 = 0, AC_PIXEL_BGRA8 = 1 };

typedef struct ac_thumbnail_request {
  uint32_t struct_size;
  const char* locator;        /* media file / locator */
  const int64_t* times;       /* source times in flicks, borrowed during the call */
  int32_t time_count;
  int32_t max_width;          /* thumbnail fits within max_width x max_height */
  int32_t max_height;
  int32_t pixel_format;       /* AC_PIXEL_* */
  int32_t accurate;           /* 0 = nearest keyframe (fast, filmstrip), 1 = exact frame */
} ac_thumbnail_request;

/* Each thumbnail arrives as AC_EVENT_THUMBNAIL_READY with a tightly packed
 * image in event.buffer; event.json = {"width":..,"height":..,"stride":..,"time":..}.
 * Engine also stores them in the disk cache. [DRAFT] */
AC_API ac_result ac_thumbnails_start(ac_engine* engine, const ac_thumbnail_request* request,
                                     ac_task_id* out_task);

/* ------------------------------------------------------------------------- */
/* Waveform (ADR-008) [DRAFT]                                                */
/* ------------------------------------------------------------------------- */
/* Opens (and starts generating in background if missing) the waveform cache of
 * a media's first audio stream. Progress arrives as AC_EVENT_WAVEFORM_UPDATED. */
AC_API ac_result ac_waveform_open(ac_engine* engine, const char* locator, ac_waveform** out_waveform);
AC_API void ac_waveform_close(ac_waveform* waveform);

typedef struct ac_waveform_info {
  uint32_t struct_size;
  int32_t sample_rate;          /* analysis rate, 48000 */
  int32_t level_count;          /* number of pyramid levels */
  int32_t base_samples_per_bucket; /* 64 at level 0; level k = base * 4^k */
  int64_t bucket_count_level0;
  int64_t duration;             /* flicks */
  double ready_fraction;        /* 0..1 of level 0 generated */
} ac_waveform_info;

AC_API ac_result ac_waveform_get_info(ac_waveform* waveform, ac_waveform_info* out_info);
/* Generate [start, end) (source flicks) first. */
AC_API ac_result ac_waveform_prioritize(ac_waveform* waveform, int64_t start, int64_t end);
/* Copies `count` buckets of `level` starting at `first_bucket` into caller
 * buffers. peaks_out: uint16 linear peak (0..65535). ready_out (optional, may be
 * NULL): 1 if the bucket is generated, else 0 (peak then 0). Non-blocking, safe
 * to call as a Dart leaf call. */
AC_API ac_result ac_waveform_read(ac_waveform* waveform, int32_t level, int64_t first_bucket,
                                  int32_t count, uint16_t* peaks_out, uint8_t* ready_out);

/* ------------------------------------------------------------------------- */
/* Text layer and fonts [0.6] (engine-api.md sec. 6.7)                       */
/* ------------------------------------------------------------------------- */
/* ac_font_list_start flags */
#define AC_FONT_LIST_SYSTEM 1   /* also list the fonts installed on the machine */
#define AC_FONT_LIST_RESCAN 2   /* with SYSTEM: look for fonts added or removed since the last scan */

/* Lists fonts: bundled (always) and, with AC_FONT_LIST_SYSTEM, the system
 * fonts. Result in AC_EVENT_TASK_COMPLETED json:
 * {"families":[{"family":"Baloo 2","source":"bundled|system",
 *   "supportsVietnamese":true,"weights":[400,..,800],
 *   "faces":[{"path":..,"faceIndex":0,"style":"Regular","postscriptName":..,
 *     "weight":400,"italic":false,"supportsVietnamese":true,
 *     "axes":[{"tag":"wght","min":400,"default":400,"max":800}],
 *     "weightRange":[400,800]}]}]}
 * The system fonts are scanned on the first call and then cached; with
 * AC_FONT_LIST_RESCAN the folders are read again (unchanged files are not
 * reopened). Condensed faces are a family of their own ("Arial Narrow"). */
AC_API ac_result ac_font_list_start(ac_engine* engine, int32_t flags, ac_task_id* out_task);

/* Lays out a text layer without a project: line breaks, measured widths and
 * flags ("title_too_long", "caption_too_wide"). text_json = the "text" object
 * of a text clip ({"preset":..,"content":..|"words":[..],"font":{..}}).
 * BLOCKING, fast (< 5 ms for a title; first use of a font loads it). Result:
 * {"lines":[..],"lineWidthsPx":[..],"maxWidthPx":..,"flags":[..],
 *  "font":{..},"fontFallback":false} */
AC_API ac_result ac_text_measure(ac_engine* engine, const char* text_json, char** out_json);

/* ------------------------------------------------------------------------- */
/* Project lifecycle [STABLE-M1]                                             */
/* ------------------------------------------------------------------------- */
/* Creates a new project folder at project_dir (must not exist) using
 * init_json = {"name":..,"aspect":"9:16","fps":{"num":30,"den":1}}. */
AC_API ac_result ac_project_create(ac_engine* engine, const char* project_dir, const char* init_json,
                                   ac_project** out_project);
/* Opens an existing project. BLOCKING: parses the file (target < 300 ms for a
 * 100-clip project); media checks continue in background (AC_EVENT_MEDIA_STATUS).
 * Errors: AC_ERR_VERSION_TOO_NEW, AC_ERR_PROJECT_LOCKED, AC_ERR_CORRUPT_FILE
 * (only if both main and backup copies are unreadable). out_warnings_json (may
 * be NULL) lists recoveries/migrations performed. */
AC_API ac_result ac_project_open(ac_engine* engine, const char* project_dir, ac_project** out_project,
                                 char** out_warnings_json);
/* Saves if dirty (BLOCKING, bounded) and releases the project and its lock.
 * Previews bound to it must be destroyed first. If the save fails (e.g.
 * AC_ERR_DISK_FULL) the error is returned and the handle stays VALID. */
AC_API ac_result ac_project_close(ac_project* project);
/* Forces an immediate save, e.g. when the app goes to background (F-001).
 * BLOCKING, target < 100 ms for typical projects. */
AC_API ac_result ac_project_save_now(ac_project* project);
/* Autosave debounce in ms (default 1500, max 5000). */
AC_API ac_result ac_project_set_autosave_delay(ac_project* project, int32_t delay_ms);

/* Project list helpers; do not open the full document. */
AC_API ac_result ac_project_read_summary(ac_engine* engine, const char* project_dir, char** out_json);
/* Copies a closed (or open, using its last saved state) project into new_dir with new_name. */
AC_API ac_result ac_project_duplicate(ac_engine* engine, const char* src_dir, const char* new_dir,
                                      const char* new_name);

/* ------------------------------------------------------------------------- */
/* Project editing: commands, transactions, undo [DRAFT]                     */
/* ------------------------------------------------------------------------- */
/* Executes one edit command. command_json = {"cmd":"clip.split", ...}; command
 * catalogue and schemas in engine-api.md sec. 6. Fast (in-memory), never blocks.
 * out_result_json (may be NULL) receives e.g. ids of created objects. A few errors
 * set it as well (user_points_exist): free it whatever the result is.
 * Outside a transaction each successful command is one undo step. */
AC_API ac_result ac_project_execute(ac_project* project, const char* command_json, char** out_result_json);

/* Groups commands into ONE undo step (F-006). For continuous gestures pass
 * coalesce=1: each subsequent command of the same "cmd"+target REPLACES the
 * previous one inside the transaction (preview still updates live). */
AC_API ac_result ac_project_begin_transaction(ac_project* project, const char* label, int32_t coalesce);
AC_API ac_result ac_project_commit_transaction(ac_project* project);
AC_API ac_result ac_project_rollback_transaction(ac_project* project);

AC_API ac_result ac_project_undo(ac_project* project);
AC_API ac_result ac_project_redo(ac_project* project);
/* {"canUndo":true,"canRedo":false,"undoLabel":"...","redoLabel":null,"depth":42} */
AC_API ac_result ac_project_get_history(ac_project* project, char** out_json);

/* Current document revision (increments on every change, including undo). */
AC_API int64_t ac_project_get_revision(ac_project* project);
/* Read model as JSON. query: "project" (whole document), "summary",
 * "object:<id>", "track:<id>", "media",
 * [0.9] "recordings". engine-api.md sec. 6.1. */
AC_API ac_result ac_project_get_json(ac_project* project, const char* query, char** out_json);

/* ------------------------------------------------------------------------- */
/* Preview (ADR-003) [DRAFT until spike S2]                                  */
/* ------------------------------------------------------------------------- */
typedef struct ac_preview_config {
  uint32_t struct_size;
  int32_t max_width;      /* render size cap; engine may render lower when dropping frames */
  int32_t max_height;
  int32_t enable_audio;   /* 1 = open the audio output device */
} ac_preview_config;

AC_API ac_result ac_preview_create(ac_project* project, const ac_preview_config* config,
                                   ac_preview** out_preview);
/* BLOCKING (bounded): stops playback, releases GPU resources. */
AC_API void ac_preview_destroy(ac_preview* preview);

enum {
  AC_OUTPUT_NONE = 0,
  AC_OUTPUT_ANDROID_NATIVE_WINDOW = 1, /* push: engine renders into ANativeWindow* */
  AC_OUTPUT_APPLE_PIXEL_BUFFER = 2,    /* pull: CVPixelBufferRef via ac_preview_acquire_frame */
  AC_OUTPUT_WIN_DXGI_SHARED = 3,       /* pull: DXGI shared HANDLE via ac_preview_acquire_frame */
  AC_OUTPUT_CPU_RGBA = 4               /* fallback/tests: ac_preview_read_pixels */
};

typedef struct ac_output_target {
  uint32_t struct_size;
  int32_t kind;              /* AC_OUTPUT_* */
  int32_t width;             /* output size in pixels */
  int32_t height;
  void* native_window;       /* ANativeWindow* for AC_OUTPUT_ANDROID_NATIVE_WINDOW, else NULL */
  int64_t adapter_luid;      /* Windows: LUID of Flutter's D3D adapter (0 = default) */
} ac_output_target;

/* Called on the render thread after a new frame is ready (native code only,
 * e.g. to call textureFrameAvailable / MarkTextureFrameAvailable). Must not
 * call back into ac_preview_* synchronously except ac_preview_acquire_frame. */
typedef void (*ac_frame_ready_fn)(void* user_data, int64_t frame_time);

AC_API ac_result ac_preview_set_output(ac_preview* preview, const ac_output_target* target);
AC_API ac_result ac_preview_set_frame_ready_callback(ac_preview* preview, ac_frame_ready_fn fn,
                                                     void* user_data);

typedef struct ac_native_frame {
  uint32_t struct_size;
  uint64_t frame_id;         /* pass back to ac_preview_release_frame */
  int64_t frame_time;        /* timeline flicks */
  int32_t width;
  int32_t height;
  void* handle;              /* CVPixelBufferRef (retained for caller) or DXGI shared HANDLE */
} ac_native_frame;

/* Pull model (Apple, Windows): latest completed frame. Returns AC_ERR_NOT_FOUND
 * if no frame yet. Caller must release each acquired frame. */
AC_API ac_result ac_preview_acquire_frame(ac_preview* preview, ac_native_frame* out_frame);
AC_API ac_result ac_preview_release_frame(ac_preview* preview, uint64_t frame_id);
/* CPU fallback: copies the latest frame (RGBA8) into dst (stride bytes per row). */
AC_API ac_result ac_preview_read_pixels(ac_preview* preview, uint8_t* dst, int32_t dst_stride,
                                        int32_t width, int32_t height);

enum { AC_PLAYBACK_STOPPED = 0, AC_PLAYBACK_PLAYING = 1, AC_PLAYBACK_PAUSED = 2, AC_PLAYBACK_BUFFERING = 3 };
enum { AC_SEEK_EXACT = 0, AC_SEEK_SCRUB = 1 }; /* SCRUB: nearest available frame first, then exact */

AC_API ac_result ac_preview_play(ac_preview* preview);
AC_API ac_result ac_preview_pause(ac_preview* preview);
AC_API ac_result ac_preview_seek(ac_preview* preview, int64_t timeline_time, int32_t seek_mode);
/* Moves by +/- n frames at project fps (F-007 step). */
AC_API ac_result ac_preview_step(ac_preview* preview, int32_t frames);
/* Current playhead position in flicks. Lock-free; safe as Dart leaf call every vsync. */
AC_API int64_t ac_preview_get_position(ac_preview* preview);
AC_API int32_t ac_preview_get_state(ac_preview* preview);
/* 1.0 normal. [DRAFT] 0.5/1.5/2.0 for Q-F007-2. */
AC_API ac_result ac_preview_set_rate(ac_preview* preview, double rate);

typedef struct ac_preview_stats {
  uint32_t struct_size;
  double fps_actual;
  int64_t frames_presented;
  int64_t frames_dropped;
  double decode_ms_p95;
  double render_ms_p95;
  double av_offset_ms;        /* video - audio */
  int32_t render_scale_pct;   /* 100, 50, 25 when degraded */
  int32_t hw_decode_active;   /* 1 if all active decoders are hardware */
} ac_preview_stats;

AC_API ac_result ac_preview_get_stats(ac_preview* preview, ac_preview_stats* out_stats);
AC_API ac_result ac_preview_reset_stats(ac_preview* preview);

/* ------------------------------------------------------------------------- */
/* Listening to a file, voice recorder (F-018, F-020) [0.9]                  */
/* (engine-api.md sec. 6.12, 6.13)                                           */
/* ------------------------------------------------------------------------- */
/* Plays the sound of one file from `start` (flicks) on the default output,
 * replacing the file being played. The app pauses the project preview first.
 * Returns at once; the file is opened on another thread.
 * AC_ERR_NOT_FOUND "media_not_found". */
AC_API ac_result ac_audition_play(ac_engine* engine, const char* locator, int64_t start);
AC_API ac_result ac_audition_stop(ac_engine* engine);
/* {"playing":true,"positionFl":..,"durationFl":..} and, when the file cannot be
 * played, "error":"no_audio"|"no_output". durationFl is 0 until it is open. */
AC_API ac_result ac_audition_get(ac_engine* engine, char** out_json);

/* Sound of a file as a file of its own (F-058) [0.11] (engine-api.md sec. 6.15).
 * params_json: {"locator","startFl","endFl","fadeInFl":0,"fadeOutFl":0,"outPath"},
 * source time, 1 s to 60 min, fades up to 5 s; outPath has no extension.
 * COMPLETED json: {"path","durationFl","sampleRate","channels","bytes",
 * "fingerprint","codec"}. Same sample rate and channels as the source, lossless
 * (FLAC in ".m4a", else ".wav"). Never replaces a file; leaves none behind when
 * it fails or is cancelled. Errors: "bad_range", "bad_params", "target_exists"
 * (AC_ERR_INVALID_ARGUMENT), "no_audio" (AC_ERR_INVALID_STATE),
 * "media_not_found" (AC_ERR_NOT_FOUND), AC_ERR_DISK_FULL,
 * AC_ERR_NOT_IMPLEMENTED (engine built without FFmpeg). */
AC_API ac_result ac_audio_extract_start(ac_engine* engine, const char* params_json, ac_task_id* out_task);

/* {"inputs":[{"id","name","isDefault","bluetooth"}],"access":"granted|denied|unknown"}.
 * Never opens a microphone. BLOCKING (short: asks the system). */
AC_API ac_result ac_audio_inputs(ac_engine* engine, char** out_json);

enum { AC_RECORDER_METERING = 0, AC_RECORDER_RECORDING = 1, AC_RECORDER_STOPPED = 2 };
/* Why a recording ended. */
enum {
  AC_RECORD_END_USER = 0,
  AC_RECORD_END_LENGTH = 1,
  AC_RECORD_END_MIC_LOST = 2,
  AC_RECORD_END_DISK_FULL = 3,
  AC_RECORD_END_WRITE_ERROR = 4
};

/* OPENS THE MICROPHONE and starts measuring its level. Only call it while the
 * user is on the recording screen. config_json: {"deviceId":""}, "" = the
 * system's choice. BLOCKING (device start; the OS may ask for permission).
 * Errors: "mic_denied" (AC_ERR_INVALID_STATE), "mic_busy" (AC_ERR_BUSY, also
 * when another recorder is open), "no_mic" (AC_ERR_NOT_FOUND). */
AC_API ac_result ac_recorder_open(ac_project* project, const char* config_json, ac_recorder** out_recorder);
/* Closes the microphone at once. A running recording is completed and shows up
 * in ac_project_get_json "recordings". Closing the project does the same; the
 * handle must still be closed. NULL is a no-op. */
AC_API void ac_recorder_close(ac_recorder* recorder);
/* params_json: {"atFl":..,"playProject":false,"maxFl":..}. Plays `preview` from
 * atFl (moved to the frame grid) at normal speed and records what is said from
 * the moment that position is heard/shown. playProject false: silent. Past the
 * end of the video the last frame stays and recording goes on. preview may be
 * NULL (record only). maxFl: 60 minutes at most, the default. BLOCKING (creates
 * the file). May be called again after ac_recorder_stop. */
AC_API ac_result ac_recorder_start(ac_recorder* recorder, ac_preview* preview, const char* params_json);
/* Ends the recording and pauses the preview, or takes the result of a recording
 * that ended by itself: {"recordingId","atFl","durationFl","peakDb","reason"}.
 * "too_short" (under 0.5 s, the file is deleted), "not_recording". BLOCKING
 * (completes the file). */
AC_API ac_result ac_recorder_stop(ac_recorder* recorder, char** out_json);

typedef struct ac_recorder_status {
  uint32_t struct_size;
  int32_t state;   /* AC_RECORDER_* */
  int64_t elapsed; /* flicks recorded; 0 until the start position is reached */
  double peak_db;  /* highest level since the last call (at least the last 100 ms), -120..0 dBFS */
  int32_t reason;  /* AC_RECORD_END_*, valid when state is AC_RECORDER_STOPPED */
} ac_recorder_status;
/* Never waits for the disk: poll it for the level meter. */
AC_API ac_result ac_recorder_get(ac_recorder* recorder, ac_recorder_status* out_status);
/* Deletes a recording that is not on the timeline. "recording_not_found",
 * "recording_in_use" (undo voice.add first). */
AC_API ac_result ac_recording_discard(ac_project* project, const char* recording_id);

/* ------------------------------------------------------------------------- */
/* Export (F-023) [DRAFT]                                                    */
/* ------------------------------------------------------------------------- */
/* settings_json (engine-api.md sec. 7.2):
 *   {"shortSide":1080,"fps":{"num":30,"den":1},"videoCodec":"h264"|"hevc",
 *    "encoder":"system"|"x264"|"x265",          (default "system" = hw/OS encoder)
 *    "encoderPreset":"fast"|"balanced"|"best",   (default "balanced")
 *    "quality":"low"|"recommended"|"high",       (bitrate for system, CRF+VBV for x264/x265)
 *    "allowFallback":true,                        (default true: system failure -> x264 / OpenH264)
 *    "audio":{"codec":"aac","sampleRate":48000,"channels":2}}
 * Fallback (decided 2026-12-07, F-023): allowed by default but NEVER silent -
 * AC_EVENT_EXPORT_ENCODER_FALLBACK is emitted when it happens and the result
 * carries encoder.fallback=true + fallbackReason. A runtime failure restarts
 * the output (single export: from the start; job item: the item from its start)
 * because SPS/PPS change. allowFallback=false -> task fails with AC_ERR_ENCODER.
 * Validation errors: AC_ERR_INVALID_ARGUMENT "encoder_codec_mismatch";
 * AC_ERR_UNSUPPORTED_ON_DEVICE "encoder_not_in_build" (LGPL flavor) / "desktop_only".
 * Result: {"supported":true,"reason":null,"estimatedBytes":..,"width":..,"height":..,
 *          "encoder":"x264","rateControl":"bitrate"|"crf_capped",
 *          "estimateConfidence":"high"|"medium","relativeSpeed":"fast"|"slow"|"very_slow"} */
AC_API ac_result ac_export_estimate(ac_project* project, const char* settings_json, char** out_json);
/* Snapshots the document and starts exporting to output_path (written to a temp
 * file next to it, renamed on success, deleted on cancel/failure).
 * AC_ERR_BUSY if another export is running. Result JSON:
 * {"path":..,"bytes":..,"durationFl":..,"elapsedMs":..,
 *  "encoder":{"requested":"system","used":"h264_videotoolbox","fallback":false}}
 * [0.5] when fallback happened:
 *  "encoder":{"requested":"system","used":"x264","fallback":true,
 *             "failed":"h264_mediacodec","fallbackStage":"init"|"runtime",
 *             "fallbackReason":"encode_error"} */
AC_API ac_result ac_export_start(ac_project* project, const char* settings_json, const char* output_path,
                                 ac_task_id* out_task);

/* ------------------------------------------------------------------------- */
/* Export jobs: persistent, resumable queue (F-023, F-063 item 15) [DRAFT, 0.4] */
/* ------------------------------------------------------------------------- */
/* A job = one user "Export" action with 1..N items (one output file each, e.g.
 * one highlight = one timeline range). Jobs live in <app_data_dir>/jobs/export/,
 * survive process death and resume from a per-segment checkpoint (ADR-011).
 * Job ids are engine-generated strings, stable across restarts.
 *
 * job_json (engine-api.md sec. 16.2):
 *   {"label":"Highlight 28/11",
 *    "settings":{...export settings sec. 7.2...},
 *    "items":[{"itemId":"hl05","rangeFl":[start,end]|null,"name":"11282026_HL05.mp4"}],
 *    "destination":{"kind":"path","dir":"D:/Videos/11282026"} | {"kind":"staging"},
 *    "ifExists":"skip"|"fail",            (never overwrites; default "skip")
 *    "segmentSeconds":10}                  (0 = engine default)
 * Snapshots the document at the current revision (in memory, O(1)); persisting
 * happens on a worker, then AC_EVENT_EXPORT_JOB_STATE "queued" is emitted.
 * Validation errors as ac_export_start (+ AC_ERR_INVALID_ARGUMENT for bad ranges
 * / duplicate item ids / names invalid on any OS). */
AC_API ac_result ac_export_job_submit(ac_project* project, const char* job_json, char** out_job_id);

/* JSON array of all known jobs with status (sec. 16.4). After engine start the job
 * index is loaded asynchronously; this call waits for it (BLOCKING, bounded,
 * typically < 50 ms). Jobs found "running" OR "paused" (any reason, e.g. iOS
 * app_background) from a dead process are reported as "paused" with reason
 * "interrupted" and "awaitingDecision":true.
 * [0.5, decided 2026-12-07] Awaiting decision: the engine NEVER resumes such a
 * job by itself (not even on FOREGROUND). The FE asks the user
 * Resume / Cancel and calls ac_export_job_resume or ac_export_job_cancel;
 * until then the job stays paused and blocks nothing (other jobs may run).
 * Finished items of the job stay listed with their result.path (staging on
 * mobile) so the host can (re)publish them before ac_export_job_remove. */
AC_API ac_result ac_export_job_list(ac_engine* engine, char** out_json);
AC_API ac_result ac_export_job_get(ac_engine* engine, const char* job_id, char** out_json);

/* Pause at the next frame boundary: flush the current segment if possible,
 * write the checkpoint, emit STATE "paused" (reason "user", or "system_expired"
 * when reason_system=1) within 2 s. */
AC_API ac_result ac_export_job_pause(ac_engine* engine, const char* job_id, int32_t reason_system);
/* paused -> queued. AC_ERR_INVALID_STATE if the app state is BACKGROUND (no grant).
 * Jobs paused with reason "app_background" resume by themselves on FOREGROUND. */
AC_API ac_result ac_export_job_resume(ac_engine* engine, const char* job_id);
/* Cancel the whole job: stops within 2 s, deletes temp segments and the current
 * item's partial output; finished items are kept. STATE "cancelled". */
AC_API ac_result ac_export_job_cancel(ac_engine* engine, const char* job_id);
/* Skip one pending/running item (ITEM_DONE with status "cancelled"); job continues. */
AC_API ac_result ac_export_job_cancel_item(ac_engine* engine, const char* job_id, const char* item_id);
/* Forget a finished/cancelled/failed job and delete its temp directory
 * (staging outputs included: the host must have published them first).
 * AC_ERR_INVALID_STATE if queued/running/paused. */
AC_API ac_result ac_export_job_remove(ac_engine* engine, const char* job_id);

enum {
  AC_JOB_QUEUED = 0, AC_JOB_RUNNING = 1, AC_JOB_PAUSED = 2,
  AC_JOB_COMPLETED = 3, AC_JOB_FAILED = 4, AC_JOB_CANCELLED = 5
};
enum {
  AC_JOB_REASON_NONE = 0,
  AC_JOB_REASON_USER = 1,            /* ac_export_job_pause(..., 0) */
  AC_JOB_REASON_APP_BACKGROUND = 2,  /* BACKGROUND without grant; auto-resumes on FOREGROUND */
  AC_JOB_REASON_SYSTEM_EXPIRED = 3,  /* grant revoked (Android FGS onTimeout) */
  AC_JOB_REASON_INTERRUPTED = 4,     /* process died (incl. iOS killing a paused app); found at
                                        next start; awaits user decision, never auto-resumes */
  AC_JOB_REASON_RESOURCES_LOST = 5   /* GPU/HW path failed in background (Android) */
};

/* Status snapshot for the NATIVE platform plugin (not Dart): drives the Android
 * FGS notification and the iOS "export paused" local notification text.
 * All pointers are valid during the callback only. */
typedef struct ac_job_status {
  uint32_t struct_size;          /* = sizeof(ac_job_status) as compiled into the engine */
  const char* job_id;
  const char* label;             /* job_json "label" */
  const char* current_item_name; /* may be NULL */
  int32_t state;                 /* AC_JOB_* */
  int32_t reason;                /* AC_JOB_REASON_* */
  int32_t items_total;
  int32_t items_done;            /* completed */
  int32_t items_failed;
  int32_t items_skipped;         /* cancelled or skipped (exists) */
  double progress;               /* whole job 0..1, monotonic */
  int64_t eta_ms;                /* -1 if unknown */
  int32_t queue_active;          /* 1 while any job is queued/running after this change */
  /* [0.5] fields below exist only if struct_size covers them */
  int32_t awaiting_decision;     /* 1: paused/interrupted, waiting for the user's Resume/Cancel choice */
  int32_t items_fallback;        /* items exported with the fallback encoder so far */
} ac_job_status;

/* Called from an engine thread on every state change and at most ~2x/s for
 * progress. Must be fast and thread-safe. One observer per engine (NULL clears).
 * Independent from the Dart event queue (which still gets AC_EVENT_EXPORT_*). */
typedef void (*ac_job_observer_fn)(void* user_data, const ac_job_status* status);
AC_API ac_result ac_export_job_set_observer(ac_engine* engine, ac_job_observer_fn fn, void* user_data);

/* ------------------------------------------------------------------------- */
/* M2/M3 sketches [SKETCH] - signatures will change                          */
/* ------------------------------------------------------------------------- */
/* F-054: the syllable said at timeline_time in a clip [0.8]. params_json NULL, or
 * {"extend":"left"|"right","srcStartFl","srcEndFl"}: grow that region by the
 * next syllable. Result: {"clipId","srcStartFl","srcEndFl","estimated",
 * "noSpeech"} for the command regions.add / regions.update.
 * Errors: AC_ERR_INVALID_STATE "no_audio", AC_ERR_MEDIA_OFFLINE. */
AC_API ac_result ac_audio_find_word_bounds_start(ac_project* project, const char* clip_id,
                                                 int64_t timeline_time, const char* params_json,
                                                 ac_task_id* out_task);

/* Try-out (F-016), ABI 0.10: plays [start, end) once at 1x, then stops and shows the
 * frame at `return_to` again. mute != 0: no sound. ac_preview_get_position keeps its
 * value meanwhile and is `return_to` afterwards. play, pause, step and seek end the
 * try-out without going back: the preview then is where it had come to. Another
 * play_range replaces a running one. Not blocking.
 * Errors: AC_ERR_INVALID_ARGUMENT (empty or negative range, or start past the end of the
 * project), AC_ERR_INVALID_STATE (a voice recording is running). */
AC_API ac_result ac_preview_play_range(ac_preview* preview, int64_t start, int64_t end, int64_t return_to,
                                       int32_t mute);

/* Replacement sound library (F-051 4a): import a short sound (copied into app data). */
AC_API ac_result ac_sound_import(ac_engine* engine, const char* locator, const char* name, char** out_json);

/* AI models are bundled inside the app package (no download). Register a
 * bundled model: model_locator is an absolute path, or on Android
 * "fd:<fd>?offset=<o>&length=<n>" for an uncompressed APK asset (the engine
 * dup()s the fd and memory-maps the range; no copy). manifest_json is the
 * model's entry from models/manifest.json plus "verify":"quick"|"full"
 * (quick = size + header check; full = SHA-256 and BLOCKING: call it from a
 * background isolate/thread). Missing/corrupt ->
 * AC_ERR_MODEL_MISSING. */
AC_API ac_result ac_model_verify(ac_engine* engine, const char* model_locator, const char* manifest_json,
                                 char** out_json);

/* F-056 / F-051 4b: separate stems for clips/ranges (scope_json). */
AC_API ac_result ac_separation_start(ac_project* project, const char* scope_json, ac_task_id* out_task);

/* F-036: offline Vietnamese speech recognition of timeline clips [0.7].
 * scope_json (all optional): {"clipIds":[..] | "rangeFl":{"startFl","endFl"},
 * "maxWords":1..5, "names":[{"right","heard":[..]}], "falsePhrases":[..],
 * "look":{"preset","font"}, "profanity": true | word list}. With "profanity"
 * [0.8] the result has no captions but "matches" (forbidden words with bounds,
 * ready for regions.add) and "heavy" (ranges full of swearing); the sound is
 * heard twice, the second time with the forbidden words as hints, unless
 * "thorough":false. Without clipIds: every audible main-track clip and
 * detached voice clip (music clips are skipped). The project is not changed:
 * pass the TASK_COMPLETED json to the command captions.apply {"asr": json}.
 * Recognised audio is kept in app data and reused by every project; a
 * cancelled run continues at the last finished block (~5 min).
 * Errors: AC_ERR_MODEL_MISSING (message = reason), AC_ERR_BUSY (one run at a
 * time), AC_ERR_INVALID_STATE "no_audio". JSON: engine-api.md sec. 9. */
AC_API ac_result ac_asr_start(ac_project* project, const char* scope_json, ac_task_id* out_task);
/* Speech model and stored transcripts: {"available","reason","version",
 * "cacheBytes"}. clear_cache != 0 deletes the stored transcripts first [0.7]. */
AC_API ac_result ac_asr_info(ac_engine* engine, int32_t clear_cache, char** out_json);
/* F-052/F-053 matching of words ([{"text","startFl","endFl"}] or NULL) against a
 * forbidden word list (NULL = the default list) [0.8]. Result: {"matches":
 * [{"first","count","entry","reason","selected"}], "heavy":[..], "wordlist":
 * the checked list}: with NULL words it returns the defaults or validates a
 * list. Errors: AC_ERR_INVALID_ARGUMENT "bad_entry: ..", "duplicate_entry: ..". */
AC_API ac_result ac_profanity_match(ac_engine* engine, const char* transcript_json, const char* wordlist_json,
                                    char** out_matches_json);

/* F-062 [0.16]: the picture of one file and the sound of another (or one alone) in
 * one MP4, without encoding again. inputs_json: ["v.mp4","a.m4a"] (1 or 2 files; the
 * first video and the first sound found are taken).
 * COMPLETED json: {"path","bytes","durationFl","videoFl","audioFl"}, the last two =
 * where each really ends (0 = there is none), to notice a cut-off download.
 * Never replaces a file; leaves none behind when it fails or is cancelled.
 * Errors: "bad_params", "target_exists" (AC_ERR_INVALID_ARGUMENT), "media_not_found"
 * (AC_ERR_NOT_FOUND), "bad_media" (AC_ERR_CORRUPT_FILE / AC_ERR_UNSUPPORTED_FORMAT),
 * AC_ERR_DISK_FULL, AC_ERR_NOT_IMPLEMENTED (engine built without FFmpeg). */
AC_API ac_result ac_media_remux_start(ac_engine* engine, const char* inputs_json, const char* output_path,
                                      ac_task_id* out_task);
/* Not implemented yet. */
AC_API ac_result ac_media_transcode_start(ac_engine* engine, const char* input_locator,
                                          const char* settings_json, const char* output_path,
                                          ac_task_id* out_task);

/* ------------------------------------------------------------------------- */
/* Project package .acpkg (F-073, ADR-010) ["full" since 0.12, "used_ranges" since 0.13] */
/* ------------------------------------------------------------------------- */
/* All package functions work on a project DIRECTORY (closed, or open - then the
 * last SAVED state is used, like ac_project_duplicate). If the project is open
 * with unsaved changes, call ac_project_save_now first (F-073 item 1).
 * Package tasks are pure I/O: they keep running when the app state is
 * BACKGROUND (mobile keep-alive is the platform plugin's job, ADR-010 sec. 9).
 * Wrong arguments are returned at once; everything else ends in TASK_FAILED
 * with json {"message":"<reason>: ..."}. Not there yet (AC_ERR_NOT_IMPLEMENTED):
 * includeStems, "fd:" and "content://" locators, mediaStoreDir; kind "used_ranges"
 * in builds without FFmpeg.
 * Kind "used_ranges" (only the parts used): of each media file only the bytes
 * needed for the source ranges of the clips +-2 s, nothing is cut or encoded.
 * Such media is "partial": media JSON has "partial":{"ranges":[[startFl,endFl],..],
 * "originalBytes":n}, all times are those of the original. Commands never make a
 * clip reach outside of a range: they stop there ("clamped":"partial_media_range")
 * or fail with AC_ERR_MEDIA_OFFLINE "partial_media_range". Waveforms are silent and
 * thumbnails are left out where nothing is there. media.relink to the original
 * ends it.
 * Full description: engine-api.md sec. 13. */

/* Estimates the package and checks the destination.
 * options_json: {"destination":"<dir>"|null}
 * Result: {"project":{"name":..,"mediaCount":..,"clipCount":..,"mediaBytes":..,
 *                     "missingMedia":[{"mediaId":..,"name":..,"clipCount":..}],
 *                     "systemFonts":["<family>",..]},
 *          "partialMedia":false,        (true: some media is partial already, no "full" key)
 *          "kinds":{"full":{"bytes":..,"confidence":"high"},
 *                   "used_ranges":{"bytes":..,"confidence":"high",   (no key without FFmpeg)
 *                     "wholeMedia":[{"mediaId":..,"name":..,         (files kept as they are)
 *                                    "reason":"no_index"|"mostly_used"|"unsupported"}]}},
 *          "destination":{"freeBytes":..|null,"fsType":"ntfs|exfat|fat32|apfs|..|unknown",
 *                         "maxFileBytes":4294967295|null,"seekable":true,
 *                         "fits":{"full":true,"used_ranges":true},
 *                         "fileTooLarge":{"full":false,"used_ranges":false}}|null,
 *          "defaultFileName":"Talkshow 01-12_20261205-1030.acpkg"} */
AC_API ac_result ac_package_export_estimate_start(ac_engine* engine, const char* project_dir,
                                                  const char* options_json, ac_task_id* out_task);

/* Writes the package. options_json:
 *   {"kind":"full"|"used_ranges",             (default "full")
 *    "missingMedia":"fail"|"mark_missing",   (default "fail" -> AC_ERR_MEDIA_OFFLINE, json.missingMedia)
 *    "uniqueName":true,                       (add " (2)", " (3)"...; false: "target_exists")
 *    "verify":"structure"|"full",             (default "structure"; "full" = thorough check: reads
 *                                             the whole package back from the disk)
 *    "appVersion":".."}                       (kept as writer.app)
 * Writes "<output>.part", flushes, renames on success; never replaces a file.
 * Progress json: {"phase":"copy|finalize|verify","bytesDone":..,"bytesTotal":..,"entry":".."}
 *   (bytesTotal counts the second reading, too)
 * Result: {"path":..,"bytes":..,"kind":"full"|"used_ranges","partialMedia":false,"entries":..,"elapsedMs":..,
 *          "reencodedMedia":[],"missingMedia":["<id>"],"verified":"structure"|"full"|"skipped"}
 * Cancel: the .part is deleted -> TASK_CANCELLED. Cancel during "verify": the
 * package is kept -> TASK_COMPLETED with verified "skipped".
 * verify:"full" mismatch: renamed to "<name>_HONG.acpkg", AC_ERR_CORRUPT_FILE
 * "verify_mismatch", json {"path":..,"entries":[..]}.
 * Failures: AC_ERR_DISK_FULL, AC_ERR_FILE_TOO_LARGE, AC_ERR_MEDIA_OFFLINE,
 * AC_ERR_IO ("source_changed": a media file changed meanwhile),
 * AC_ERR_INVALID_ARGUMENT ("output_is_media", "target_exists"),
 * AC_ERR_BUSY (uniqueName false and "<output>.part" exists),
 * AC_ERR_INVALID_STATE ("partial_media": kind "full" of a project with partial media). */
AC_API ac_result ac_package_export_start(ac_engine* engine, const char* project_dir,
                                         const char* options_json, const char* output_locator,
                                         ac_task_id* out_task);

/* Reads the tables and the project of a package, no media.
 * options_json: {"projectsDir":"<dir>" (required), "reserveBytes":1073741824}
 * Result: {"valid":true,"formatVersion":1,"minReaderVersion":1,"kind":"full"|"used_ranges",
 *          "partialMedia":false,"writer":{"app":..,"engine":..,"platform":..},
 *          "createdAt":..,"project":{"name":..,"lineageId":..,"formatVersion":1},
 *          "mediaCount":..,"packageBytes":..,"requiredBytes":..,"dedupBytes":..,
 *          "freeBytes":..,"reserveBytes":..,"fits":true,
 *          "existingProjects":[{"dir":..,"name":..}],   (same lineage, in projectsDir)
 *          "unsupportedFeatures":[..],"missingMedia":<count>,
 *          "integrity":"structure_ok"|"truncated"}
 * Failures: AC_ERR_UNSUPPORTED_FORMAT "not_a_package", AC_ERR_VERSION_TOO_NEW
 * (json.writer.app), AC_ERR_CORRUPT_FILE
 * "truncated"|"bad_manifest"|"project_damaged". */
AC_API ac_result ac_package_inspect_start(ac_engine* engine, const char* package_locator,
                                          const char* options_json, ac_task_id* out_task);

/* Imports into a NEW project "<projectsDir>/<new id>" (never overwrites).
 * options_json: {"projectsDir":"<dir>" (required, same drive as app_data),
 *                "name":".."|null, "reserveBytes":1073741824,
 *                "onDamagedMedia":"ask"|"import_rest"|"fail"}
 * Result: {"state":"done","projectDir":..,"projectId":..,"name":..,"importedBytes":..,
 *          "kind":"full"|"used_ranges","partialMedia":false,
 *          "reusedMedia":["<id>"],"missingMedia":[{"mediaId":..,"name":..,"clipCount":..}],
 *          "missingFonts":["<family>"],"warnings":[],"creatorConflicts":[],
 *          "unsupportedFeatures":[..],"packageBytes":..,"packageReleased":true}
 *   or, with "ask" and damaged media (a cut-off package counts, too):
 *         {"state":"awaiting_confirmation","stagingId":"..","damaged":[{"mediaId":..,
 *          "name":..,"clipCount":..}],"packageBytes":..,"packageReleased":true}
 *         -> call ac_package_import_finish.
 * Before TASK_COMPLETED the engine has closed the package and never reads it
 * again, so the host may delete the file (the engine never does).
 * Cancel/failure removes everything written; the project folder appears with
 * the last rename. A cancel that comes during the final renames is too late:
 * TASK_COMPLETED.
 * Failures: AC_ERR_DISK_FULL, AC_ERR_CORRUPT_FILE ("project_damaged",
 * "media_damaged"), AC_ERR_VERSION_TOO_NEW, AC_ERR_IO, and those of inspect. */
AC_API ac_result ac_package_import_start(ac_engine* engine, const char* package_locator,
                                         const char* options_json, ac_task_id* out_task);

/* Completes (accept=1: import the rest, damaged media become "missing file")
 * or discards (accept=0) an import waiting for confirmation. Fast (renames).
 * out_json (may be NULL) = the "done" result above, or {"state":"discarded"}.
 * After a failure it can be called again. What is still waiting when the engine
 * is destroyed is discarded. */
AC_API ac_result ac_package_import_finish(ac_engine* engine, const char* staging_id, int32_t accept,
                                          char** out_json);

/* F-073 item 12: media in the app-managed store used ONLY by this project.
 * {"complete":true,"exclusiveBytes":..,"items":[{"mediaId":..,"name":..,"bytes":..}]}
 * complete=false: some project cannot be read, so nobody knows; items is empty.
 * Reads every project: not for the UI thread. */
AC_API ac_result ac_project_query_owned_media(ac_engine* engine, const char* project_dir,
                                              char** out_json);
/* Deletes a CLOSED project directory (AC_ERR_PROJECT_LOCKED if open) and, when
 * delete_owned_media=1, exactly the media listed by ac_project_query_owned_media.
 * Media that cannot be deleted are logged; the result is AC_OK. BLOCKING. */
AC_API ac_result ac_project_delete(ac_engine* engine, const char* project_dir, int32_t delete_owned_media);

/* ------------------------------------------------------------------------- */
/* Volume keyframes + music level by scene (F-071)      [IMPLEMENTED in 0.14]*/
/* ------------------------------------------------------------------------- */
/* Volume keyframes live in the document (clip.audio.volumeKeyframes) and are
 * edited with commands (engine-api.md sec. 6.5): clip.volume_kf.add|update|
 * delete|clear|set_enabled, scene.set_kind|clear_kind, music.auto_volume.apply.
 * Keyframe gain is linear (0..2), multiplied after the clip volume (F-014),
 * evaluated per sample in preview and export (same audio graph).
 * State of every music clip: ac_project_get_json(project, "music_volume", ..). */

/* Finds the scenes of the video for the level of the music. Changes nothing in
 * the project, which can be edited meanwhile; cancellable.
 * params_json: {"mode":"voice"|"scenes"}. voice: speech and b-roll only.
 * Speech = all sound that is heard and is not music: words of stored transcripts
 * (F-036) where there are some, else voice activity, stored per media for the
 * next time. Speech recognition is never started.
 * Progress json: {"stage":"scanning"}.
 * Result, passed on to music.auto_volume.apply:
 * {"signature":"..","speechSource":"transcript|vad|mixed|none",
 *  "scenes":[{"startFl":..,"endFl":..,"kind":"speech|broll|timelapse|teaser|montage|
 *            magic|film","source":"auto|user"}],   from 0 to the end of the main track
 *  "cutsFl":[..],                                  clip boundaries of the main track
 *  "skipped":[{"clipId":..,"reason":"offline|unreadable"}]}   taken as silent
 * Errors: AC_ERR_INVALID_STATE no_main_clip; the task fails with
 * AC_ERR_MODEL_MISSING "model_missing: <reason>" when something has to be listened
 * to and the model is not there. */
AC_API ac_result ac_music_scene_analyze_start(ac_project* project, const char* params_json,
                                              ac_task_id* out_task);

/* Samples the keyframe gain (linear, keyframes only: no clip volume, mute or
 * fades) of a clip at `count` evenly spaced TIMELINE times from t0 to t1, both
 * included, into gains_out (caller-allocated). 1.0 without keyframes or while
 * they are switched off. Non-blocking; Dart leaf call OK. Used by the FE to draw
 * the volume line exactly as the engine plays it.
 * Errors: AC_ERR_NOT_FOUND clip_not_found, AC_ERR_INVALID_ARGUMENT no_audio. */
AC_API ac_result ac_clip_sample_volume_keyframes(ac_project* project, const char* clip_id,
                                                 int64_t t0, int64_t t1, int32_t count,
                                                 float* gains_out);

/* ------------------------------------------------------------------------- */
/* Automatic talkshow editing (F-063)                   [IMPLEMENTED in 0.15]*/
/* ------------------------------------------------------------------------- */
/* analyze (once per live) -> propose (as often as the rules change) -> the user
 * reviews -> the command talkshow.build makes a project (engine-api.md sec. 17).
 * All times are SOURCE time. Everything stays on this device. */

/* Recognises the speech of a whole live and measures its loudness (every 10 ms)
 * and brightness (every 5 s). Both are stored next to the transcripts, count in
 * ac_asr_info "cacheBytes" and are deleted with them. What is stored is not done
 * again: a second run takes a moment. Opens the file: not for the UI thread.
 * params_json: {"locator":"<path>","fingerprint":"..","durationFl":..,"names":[..]?}
 * Progress json: {"stage":"transcribing|measuring|saving"}.
 * Result: {"fingerprint":"..","reused":{"transcript":bool,"measures":bool},
 *          "wordCount":..,"hasSpeech":bool}
 * Errors: AC_ERR_INVALID_ARGUMENT too_long (over 4 hours) | bad_params,
 * AC_ERR_INVALID_STATE no_audio. The task fails with AC_ERR_MODEL_MISSING
 * model_missing, AC_ERR_NOT_FOUND media_not_found, AC_ERR_DISK_FULL disk_full,
 * AC_ERR_BUSY while another recognition runs. Cancelled: recognised blocks stay
 * for the next time, measures are only stored when complete. */
AC_API ac_result ac_talkshow_analyze_start(ac_engine* engine, const char* params_json,
                                           ac_task_id* out_task);

/* The rules used for every field ac_talkshow_propose does not get. */
AC_API ac_result ac_talkshow_default_rules(ac_engine* engine, char** out_json);

/* Finds questions with their answers in an analysed live. Under 1 s for 4 hours,
 * still not for the UI thread. params_json: {"fingerprint":"..","rules":{..}?,
 * "names":[..]?}. Result: engine-api.md sec. 17.
 * Errors: AC_ERR_INVALID_STATE not_analyzed, AC_ERR_INVALID_ARGUMENT bad_params |
 * bad_rules. */
AC_API ac_result ac_talkshow_propose(ac_engine* engine, const char* params_json, char** out_json);

/* Words, loudness and quiet moments of at most 10 minutes of an analysed live:
 * {"words":[{"startFl":..,"endFl":..,"text":".."}],
 *  "loudness":{"startFl":..,"stepFl":..,"db":[..]},"dips":[fl..]}
 * params_json: {"fingerprint":"..","startFl":..,"endFl":..}.
 * Errors: not_analyzed, bad_params, bad_range. */
AC_API ac_result ac_talkshow_window(ac_engine* engine, const char* params_json, char** out_json);

/* The whole live in `count` (1..20000) equal parts:
 * {"durationFl":..,"loudnessDb":[peak..],"brightness":[mean luma 0..255..]}
 * brightness is empty without a picture. Errors: not_analyzed. */
AC_API ac_result ac_talkshow_overview(ac_engine* engine, const char* fingerprint, int32_t count,
                                      char** out_json);

#ifdef __cplusplus
} /* extern "C" */
#endif

#endif /* AUTOCUT_ENGINE_H */
