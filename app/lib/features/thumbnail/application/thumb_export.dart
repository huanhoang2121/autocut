// Pictures out (F-066 10): one file per variant, never over another one.

import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path/path.dart' as p;

import '../data/jpeg_encoder.dart';
import '../domain/thumb_model.dart';
import '../presentation/thumb_painter.dart';
import 'thumb_assets.dart';

enum ThumbFormat { jpg, png }

/// What to do with a file over the size limit.
enum OverLimit { save, toJpg, skip }

class ThumbExportResult {
  const ThumbExportResult({
    required this.path,
    required this.bytes,
    required this.format,
    this.quality,
  });

  final String path;
  final int bytes;
  final ThumbFormat format;

  /// Of a JPG, as it was written.
  final int? quality;
}

/// First free name: `x.png`, `x_2.png`…
File freeFile(String dir, String name, String ending) {
  for (var i = 1; ; i++) {
    final f = File(p.join(dir, '$name${i == 1 ? '' : '_$i'}.$ending'));
    if (!f.existsSync()) return f;
  }
}

/// Null when the person skipped it. [overLimit] is asked for a PNG over
/// [maxBytes], and for a JPG that does not fit even at the lowest quality.
Future<ThumbExportResult?> exportThumb(
  ThumbVariant v,
  ThumbAssetCache assets, {
  required ThumbFormat format,
  required int quality,
  required int maxBytes,
  required String dir,
  required String name,
  required Future<OverLimit> Function(ThumbFormat format, int bytes) overLimit,
}) async {
  await assets.ready(v);
  final image = renderThumb(v, assets);
  try {
    if (format == ThumbFormat.png) {
      final png = await pngOf(image);
      final what = png.length > maxBytes
          ? await overLimit(ThumbFormat.png, png.length)
          : OverLimit.save;
      if (what == OverLimit.skip) return null;
      if (what == OverLimit.save) {
        return ThumbExportResult(
          path: await _write(dir, name, 'png', png),
          bytes: png.length,
          format: ThumbFormat.png,
        );
      }
    }
    final w = image.width, h = image.height;
    final raw = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    final out = await Isolate.run(
      () => encodeJpegWithin(raw, w, h, quality: quality, maxBytes: maxBytes),
    );
    if (out.bytes.length > maxBytes &&
        await overLimit(ThumbFormat.jpg, out.bytes.length) != OverLimit.save) {
      return null;
    }
    return ThumbExportResult(
      path: await _write(dir, name, 'jpg', out.bytes),
      bytes: out.bytes.length,
      format: ThumbFormat.jpg,
      quality: out.quality,
    );
  } finally {
    image.dispose();
  }
}

Future<String> _write(
  String dir,
  String name,
  String ending,
  Uint8List bytes,
) async {
  await Directory(dir).create(recursive: true);
  final tmp = File(
    p.join(dir, '.${DateTime.now().microsecondsSinceEpoch}.thumb.tmp'),
  );
  try {
    await tmp.writeAsBytes(bytes, flush: true);
    final to = freeFile(dir, name, ending);
    await tmp.rename(to.path);
    return to.path;
  } on Object {
    if (tmp.existsSync()) tmp.deleteSync();
    rethrow;
  }
}
