// Platform texture for the engine preview (engine-api.md 5.2). The native
// plugin (packages/autocut_engine_native) attaches an `ac_preview*` to a
// Flutter texture: DXGI shared handle on Windows (CPU readback fallback),
// CVPixelBuffer on macOS.

import 'package:flutter/services.dart';

/// How the plugin delivers frames.
enum PreviewTextureMode { dxgi, pixelBuffer, cpu }

class PreviewTextureInfo {
  const PreviewTextureInfo(this.textureId, this.mode);

  final int textureId;
  final PreviewTextureMode mode;
}

/// MethodChannel `autocut/preview`.
class PreviewTextureChannel {
  const PreviewTextureChannel([
    this._channel = const MethodChannel('autocut/preview'),
  ]);

  final MethodChannel _channel;

  /// Registers a texture and sets the preview output to [width]×[height]
  /// physical pixels. Throws [MissingPluginException] where the platform has
  /// no plugin yet.
  Future<PreviewTextureInfo> create(
    int previewAddress,
    int width,
    int height,
  ) async {
    final r = await _channel.invokeMapMethod<String, Object?>('createTexture', {
      'preview': previewAddress,
      'width': width,
      'height': height,
    });
    return PreviewTextureInfo(r!['textureId']! as int, switch (r['mode']) {
      'cpu' => PreviewTextureMode.cpu,
      'pixelbuffer' => PreviewTextureMode.pixelBuffer,
      _ => PreviewTextureMode.dxgi,
    });
  }

  Future<void> resize(int textureId, int width, int height) =>
      _channel.invokeMethod<void>('resize', {
        'textureId': textureId,
        'width': width,
        'height': height,
      });

  /// Output NONE, unregisters the texture and waits until every frame is
  /// released. The preview may be destroyed afterwards.
  Future<void> dispose(int textureId) =>
      _channel.invokeMethod<void>('disposeTexture', {'textureId': textureId});

  /// After `ac_preview_destroy` returned: the plugin frees its frame_ready
  /// target (the engine may call it until destroy returns, 5.3).
  Future<void> releasePreview(int previewAddress) => _channel
      .invokeMethod<void>('releasePreview', {'preview': previewAddress});
}
