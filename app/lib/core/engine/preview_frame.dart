// One finished frame out of a preview that draws to memory.

import 'dart:typed_data';

import 'engine_api.dart';

/// RGBA pixels of the project at [t] as [preview] shows it. [first] = nothing
/// was drawn with this preview yet. Throws [EngineException] when the GPU
/// gives no picture.
Future<Uint8List> renderPreviewFrame(
  EngineApi engine,
  ProjectHandle h,
  int preview,
  int t,
  int w,
  int ht,
  bool first,
) async {
  int presented() => engine.previewStats(preview)['framesPresented']! as int;
  while (true) {
    final rev = await engine.getRevision(h);
    final n = presented();
    engine.seekPreview(preview, t);
    // The output comes after the seek: the very first frame is at [t].
    if (first) engine.setPreviewOutputCpu(preview, w, ht);
    final sw = Stopwatch()..start();
    while (presented() <= n) {
      if (sw.elapsed > const Duration(seconds: 10)) {
        throw const EngineException(AcError.gpu, 'snapshot_timeout');
      }
      await Future<void>.delayed(const Duration(milliseconds: 4));
    }
    final pixels = await engine.readPreviewPixels(preview, w, ht);
    // An edit renders by itself: the frame seen may belong to it.
    if (await engine.getRevision(h) == rev) return pixels;
    first = false;
  }
}
