// Frames for picture layers (F-066 2): the source file at its own size, or
// the project as the preview shows it.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/preview_frame.dart';
import 'thumb_assets.dart';

/// Exactly the frame of [locator] shown at [timeFl].
Future<ui.Image> grabSourceFrame(
  EngineApi engine,
  String locator,
  int timeFl, {
  int maxSide = maxPictureSide,
}) async {
  final got = Completer<ui.Image>();
  int? id;
  final sub = engine.events.listen((e) {
    if (e.type != EngineEventType.thumbnailReady || e.taskId != id) return;
    final px = e.buffer, d = e.data;
    if (px == null || d == null || got.isCompleted) return;
    final w = d['width'] as int? ?? 0, h = d['height'] as int? ?? 0;
    if (w <= 0 || h <= 0) return;
    got.complete(imageFromRgba(px, w, h, stride: d['stride'] as int?));
  });
  try {
    final task = engine.thumbnails(
      ThumbnailRequest(
        locator: locator,
        timesFl: [timeFl],
        maxWidth: maxSide,
        maxHeight: maxSide,
        accurate: true,
      ),
    );
    id = task.id;
    await task.result;
    return await got.future.timeout(
      const Duration(seconds: 5),
      onTimeout: () => throw const EngineException(
        AcError.decoder,
        'no_frame: nothing at this time',
      ),
    );
  } finally {
    await sub.cancel();
  }
}

/// Finished frames of the project; owns a preview of its own, so the one of
/// the editor stays where it is.
class BuiltFrames {
  BuiltFrames(this.engine, this.handle, this.canvas);

  final EngineApi engine;
  final ProjectHandle handle;
  final ui.Size canvas;
  final _previews = <int, Future<int>>{};
  final _drawn = <int>{};
  Future<void> _last = Future.value();
  bool _disposed = false;

  Future<ui.Image> grab(int timeFl, {int maxSide = maxPictureSide}) {
    final r = _last.then((_) => _grab(timeFl, maxSide));
    _last = r.then((_) {}, onError: (Object _) {});
    return r;
  }

  Future<ui.Image> _grab(int t, int maxSide) async {
    if (_disposed) throw const EngineException(AcError.cancelled, 'closed');
    final k = math.min(1.0, maxSide / canvas.longestSide);
    int even(double v) => math.max(2, (v / 2).round() * 2);
    final w = even(canvas.width * k), h = even(canvas.height * k);
    // One preview per size: its output is fixed at the first frame.
    final preview = await (_previews[w] ??= engine.createPreview(
      handle,
      enableAudio: false,
    ));
    final px = await renderPreviewFrame(
      engine,
      handle,
      preview,
      t,
      w,
      h,
      _drawn.add(w),
    );
    return imageFromRgba(px, w, h);
  }

  Future<void> dispose() async {
    _disposed = true;
    await _last;
    for (final p in _previews.values) {
      try {
        await engine.destroyPreview(await p);
      } on EngineException {
        // It never came up.
      }
    }
  }
}
