// The whole source picture of a clip at the playhead, for the source side of
// the layout mode: one exact frame at a time, always the newest one asked for.

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../../core/engine/engine_api.dart';

class SourceFrameLoader extends ChangeNotifier {
  SourceFrameLoader(this.engine) {
    _sub = engine.events.listen(_onEvent);
  }

  static const maxSide = 960;

  final EngineApi engine;
  late final StreamSubscription<EngineEvent> _sub;
  ui.Image? image;
  (String, int)? _shown;
  (String, int)? _wanted;
  int _task = 0;
  bool _busy = false;
  bool _disposed = false;

  void show(String locator, int sourceFl) {
    if (locator.isEmpty) return;
    _wanted = (locator, sourceFl);
    _next();
  }

  void _next() {
    final w = _wanted;
    if (_busy || _disposed || w == null || w == _shown) return;
    _shown = w;
    _busy = true;
    final task = engine.thumbnails(
      ThumbnailRequest(
        locator: w.$1,
        timesFl: [w.$2],
        maxWidth: maxSide,
        maxHeight: maxSide,
        accurate: true,
      ),
    );
    _task = task.id;
    void done() {
      _busy = false;
      _next();
    }

    task.result.then((_) => done(), onError: (Object _) => done());
  }

  void _onEvent(EngineEvent e) {
    if (_disposed ||
        e.type != EngineEventType.thumbnailReady ||
        e.taskId != _task) {
      return;
    }
    final buf = e.buffer, data = e.data;
    if (buf == null || data == null) return;
    final w = data['width'] as int? ?? 0, h = data['height'] as int? ?? 0;
    if (w <= 0 || h <= 0) return;
    ui.decodeImageFromPixels(buf, w, h, ui.PixelFormat.rgba8888, (img) {
      if (_disposed) {
        img.dispose();
        return;
      }
      image?.dispose();
      image = img;
      notifyListeners();
    }, rowBytes: data['stride'] as int? ?? w * 4);
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_sub.cancel());
    image?.dispose();
    super.dispose();
  }
}
