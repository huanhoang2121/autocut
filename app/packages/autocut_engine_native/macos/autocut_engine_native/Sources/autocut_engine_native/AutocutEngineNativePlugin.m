// macOS preview texture for the Autocut engine (FE-8, engine-api.md 5.2). The
// channel is the one of windows/autocut_engine_native_plugin.cpp:
//   createTexture {preview: int64 (ac_preview*), width, height}
//       -> {textureId: int64, mode: "pixelbuffer"}
//   resize {textureId, width, height}
//   disposeTexture {textureId}
//   releasePreview {preview}      (after ac_preview_destroy returned)
//
// Engine functions are resolved at run time from the framework that Dart opens
// through dart:ffi, so nothing is linked against the engine.
//
// The engine draws into Metal-backed CVPixelBuffers; frame_ready (engine
// render thread) -> textureFrameAvailable (main thread) -> copyPixelBuffer
// (raster thread) hands the newest one to Flutter without a copy.

#import "include/autocut_engine_native/AutocutEngineNativePlugin.h"

#import <CoreVideo/CoreVideo.h>
#include <dlfcn.h>
#include <stdatomic.h>

#include "../../../../../../../engine/include/autocut_engine.h"

// --------------------------------------------------------------- engine fns

static struct {
  __typeof__(&ac_preview_set_output) set_output;
  __typeof__(&ac_preview_set_frame_ready_callback) set_frame_ready;
  __typeof__(&ac_preview_acquire_frame) acquire_frame;
  __typeof__(&ac_preview_release_frame) release_frame;
  __typeof__(&ac_last_error_message) last_error;
} gEngine;

static BOOL LoadEngine(void) {
  if (gEngine.set_output != NULL) return YES;
  NSString* path = NSProcessInfo.processInfo.environment[@"AUTOCUT_ENGINE_LIB"];
  if (path.length == 0) {
    path = [NSBundle.mainBundle.privateFrameworksPath
        stringByAppendingPathComponent:@"autocut_engine.framework/autocut_engine"];
  }
  void* lib = dlopen(path.fileSystemRepresentation, RTLD_LAZY);
  if (lib == NULL) return NO;
  gEngine.set_frame_ready = dlsym(lib, "ac_preview_set_frame_ready_callback");
  gEngine.acquire_frame = dlsym(lib, "ac_preview_acquire_frame");
  gEngine.release_frame = dlsym(lib, "ac_preview_release_frame");
  gEngine.last_error = dlsym(lib, "ac_last_error_message");
  if (!gEngine.set_frame_ready || !gEngine.acquire_frame || !gEngine.release_frame || !gEngine.last_error) return NO;
  gEngine.set_output = dlsym(lib, "ac_preview_set_output");
  return gEngine.set_output != NULL;
}

// --------------------------------------------------------------- frame sink

// Target of frame_ready. The engine may call it until ac_preview_destroy
// returns, so it outlives the texture: the plugin keeps it until Dart reports
// the preview destroyed.
@interface ACFrameSink : NSObject {
 @public
  atomic_bool _pending;  // a call to the main thread is on its way
}
@property(nonatomic, weak) id<FlutterTextureRegistry> registry;  // main thread only
@property(nonatomic) int64_t textureId;                          // main thread only
@end

@implementation ACFrameSink
- (void)tell {
  atomic_store(&_pending, false);
  if (self.textureId != 0) [self.registry textureFrameAvailable:self.textureId];
}
@end

// Engine render thread.
static void OnFrameReady(void* user_data, int64_t frame_time) {
  (void)frame_time;
  ACFrameSink* sink = (__bridge ACFrameSink*)user_data;
  if (atomic_exchange(&sink->_pending, true)) return;
  dispatch_async(dispatch_get_main_queue(), ^{
    [sink tell];
  });
}

// --------------------------------------------------------------- texture

@interface ACPreviewTexture : NSObject <FlutterTexture>
@property(nonatomic) int64_t textureId;
@property(nonatomic, readonly) ACFrameSink* sink;
@end

@implementation ACPreviewTexture {
  ac_preview* _preview;
  // The two newest frames stay ours: Flutter may still draw the older one.
  uint64_t _held[2];
  int _heldCount;
  CVPixelBufferRef _latest;
  BOOL _closed;
}

- (instancetype)initWithPreview:(ac_preview*)preview sink:(ACFrameSink*)sink {
  self = [super init];
  if (self) {
    _preview = preview;
    _sink = sink;
  }
  return self;
}

- (void)dealloc {
  CVPixelBufferRelease(_latest);
}

- (BOOL)setOutput:(int32_t)kind width:(int)width height:(int)height {
  ac_output_target t = {0};
  t.struct_size = sizeof(t);
  t.kind = kind;
  t.width = width;
  t.height = height;
  return gEngine.set_output(_preview, &t) == AC_OK;
}

// Raster thread.
- (CVPixelBufferRef)copyPixelBuffer {
  @synchronized(self) {
    if (_closed) return NULL;
    ac_native_frame frame = {0};
    frame.struct_size = sizeof(frame);
    if (gEngine.acquire_frame(_preview, &frame) == AC_OK) {
      if (_heldCount == 2) {
        gEngine.release_frame(_preview, _held[0]);
        _held[0] = _held[1];
        _heldCount = 1;
      }
      _held[_heldCount++] = frame.frame_id;
      CVPixelBufferRelease(_latest);
      _latest = (CVPixelBufferRef)frame.handle;  // the reference is ours
    }
    return CVPixelBufferRetain(_latest);
  }
}

// Main thread. The preview may be destroyed afterwards.
- (void)close {
  self.sink.textureId = 0;
  gEngine.set_frame_ready(_preview, NULL, NULL);
  @synchronized(self) {
    _closed = YES;
    for (int i = 0; i < _heldCount; ++i) gEngine.release_frame(_preview, _held[i]);
    _heldCount = 0;
  }
  [self setOutput:AC_OUTPUT_NONE width:0 height:0];
}
@end

// --------------------------------------------------------------- plugin

@implementation AutocutEngineNativePlugin {
  __weak id<FlutterTextureRegistry> _registry;
  NSMutableDictionary<NSNumber*, ACPreviewTexture*>* _textures;
  NSMutableDictionary<NSNumber*, ACFrameSink*>* _sinks;  // by preview
}

+ (void)registerWithRegistrar:(id<FlutterPluginRegistrar>)registrar {
  FlutterMethodChannel* channel = [FlutterMethodChannel methodChannelWithName:@"autocut/preview"
                                                              binaryMessenger:registrar.messenger];
  AutocutEngineNativePlugin* plugin = [AutocutEngineNativePlugin new];
  plugin->_registry = registrar.textures;
  plugin->_textures = [NSMutableDictionary new];
  plugin->_sinks = [NSMutableDictionary new];
  [registrar addMethodCallDelegate:plugin channel:channel];
}

static FlutterError* EngineError(void) {
  return [FlutterError errorWithCode:@"set_output_failed"
                             message:[NSString stringWithFormat:@"set_output: %s", gEngine.last_error()]
                             details:nil];
}

- (void)handleMethodCall:(FlutterMethodCall*)call result:(FlutterResult)result {
  if (!LoadEngine()) {
    result([FlutterError errorWithCode:@"engine_not_loaded" message:@"autocut_engine not loaded" details:nil]);
    return;
  }
  NSDictionary* args = [call.arguments isKindOfClass:NSDictionary.class] ? call.arguments : @{};
  NSNumber* textureId = args[@"textureId"];
  NSNumber* address = args[@"preview"];
  const int width = [args[@"width"] intValue];
  const int height = [args[@"height"] intValue];

  if ([call.method isEqualToString:@"createTexture"]) {
    ac_preview* preview = (ac_preview*)(intptr_t)address.longLongValue;
    if (preview == NULL || width <= 0 || height <= 0) {
      result([FlutterError errorWithCode:@"bad_args" message:@"preview, width, height required" details:nil]);
      return;
    }
    ACFrameSink* sink = _sinks[address];
    if (sink == nil) {
      sink = [ACFrameSink new];
      sink.registry = _registry;
      _sinks[address] = sink;
    }
    ACPreviewTexture* texture = [[ACPreviewTexture alloc] initWithPreview:preview sink:sink];
    if (![texture setOutput:AC_OUTPUT_APPLE_PIXEL_BUFFER width:width height:height]) {
      result(EngineError());
      return;
    }
    texture.textureId = [_registry registerTexture:texture];
    _textures[@(texture.textureId)] = texture;
    sink.textureId = texture.textureId;
    gEngine.set_frame_ready(preview, OnFrameReady, (__bridge void*)sink);
    result(@{@"textureId" : @(texture.textureId), @"mode" : @"pixelbuffer"});
  } else if ([call.method isEqualToString:@"resize"]) {
    ACPreviewTexture* texture = textureId != nil ? _textures[textureId] : nil;
    if (texture == nil) {
      result([FlutterError errorWithCode:@"unknown_texture" message:nil details:nil]);
    } else if (![texture setOutput:AC_OUTPUT_APPLE_PIXEL_BUFFER width:width height:height]) {
      result(EngineError());
    } else {
      result(nil);
    }
  } else if ([call.method isEqualToString:@"disposeTexture"]) {
    ACPreviewTexture* texture = textureId != nil ? _textures[textureId] : nil;
    if (texture != nil) {
      [_textures removeObjectForKey:textureId];
      [texture close];
      [_registry unregisterTexture:textureId.longLongValue];
    }
    result(nil);
  } else if ([call.method isEqualToString:@"releasePreview"]) {
    if (address != nil) [_sinks removeObjectForKey:address];
    result(nil);
  } else {
    result(FlutterMethodNotImplemented);
  }
}

@end
