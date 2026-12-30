// Pictures and fonts of the thumbnails on screen, loaded once.

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../../core/engine/engine_api.dart';
import '../../editor/application/font_library.dart';
import '../domain/thumb_model.dart';
import '../presentation/thumb_painter.dart';

typedef FontFamilies = Future<List<FontFamilyInfo>> Function(bool system);

class ThumbAssetCache extends ChangeNotifier implements ThumbAssets {
  ThumbAssetCache({
    required this.pathOf,
    required this.families,
    required this.fonts,
  });

  /// Where picture `name` is; null when it is nowhere.
  final String? Function(String name) pathOf;
  final FontFamilies families;
  final FontPreviewLoader fonts;

  final _images = <String, ui.Image?>{};
  final _loading = <String, Future<void>>{};
  final _fonts = <(FontSource, String, int), ThumbFont>{};
  final _missing = <(FontSource, String)>{};
  bool _disposed = false;

  /// Fonts this machine does not have (F-066: another one is used).
  bool isMissing(FontRef f) =>
      _missing.contains((f.source, f.family.toLowerCase()));

  /// Keeps a picture that is already decoded.
  void put(String name, ui.Image image) {
    _images[name]?.dispose();
    _images[name] = image;
    _changed();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  ui.Image? image(String file) {
    if (!_images.containsKey(file)) unawaited(_loadImage(file));
    return _images[file];
  }

  Future<void> _loadImage(String file) => _loading[file] ??=
      () async {
        ui.Image? img;
        try {
          final path = pathOf(file);
          if (path != null) {
            img = await decodePicture(await File(path).readAsBytes());
          }
        } on Object {
          // Gone or damaged: the layer stays empty.
        }
        if (_disposed || _images.containsKey(file)) {
          img?.dispose();
          return;
        }
        _images[file] = img;
        _changed();
      }().whenComplete(() {
        // Not returned: the future would wait for itself.
        _loading.remove(file)?.ignore();
      });

  static (FontSource, String, int) _key(FontRef f) =>
      (f.source, f.family.toLowerCase(), f.weight);

  @override
  ThumbFont font(FontRef font) {
    final known = _fonts[_key(font)];
    if (known != null) return known;
    unawaited(_loadFont(font));
    return ThumbFont.fallback;
  }

  Future<void> _loadFont(FontRef f) => _loading['font:${_key(f)}'] ??=
      () async {
        ThumbFont? got;
        try {
          FontFamilyInfo? info;
          for (final i in await families(f.isSystem)) {
            if (i.source == f.source &&
                i.family.toLowerCase() == f.family.toLowerCase()) {
              info = i;
              break;
            }
          }
          if (info == null) {
            _missing.add((f.source, f.family.toLowerCase()));
          } else {
            final w = info.nearestWeight(f.weight);
            final shown = await fonts.request(info, w);
            if (shown != null) {
              final bytes = await File(info.faceFor(w).path).readAsBytes();
              got = ThumbFont(
                shown.alias,
                variations: shown.variations,
                capHeight: capHeightOf(bytes) ?? .72,
              );
            }
          }
        } on Object {
          // Unreadable: the app font.
        }
        if (_disposed) return;
        _fonts[_key(f)] = got ?? ThumbFont.fallback;
        _changed();
      }().whenComplete(() {
        _loading.remove('font:${_key(f)}')?.ignore();
      });

  /// Everything [v] shows is loaded.
  Future<void> ready(ThumbVariant v) => Future.wait([
    for (final f in v.files)
      if (!_images.containsKey(f)) _loadImage(f),
    for (final l in v.layers)
      if (l.isText && !_fonts.containsKey(_key(l.font))) _loadFont(l.font),
  ]);

  @override
  void dispose() {
    _disposed = true;
    for (final i in _images.values) {
      i?.dispose();
    }
    super.dispose();
  }
}

/// Longest side kept of a picture.
const maxPictureSide = 4096;

/// Throws when it is not a picture Flutter can read.
Future<ui.Image> decodePicture(Uint8List bytes) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final d = await ui.ImageDescriptor.encoded(buffer);
  final big = d.width > d.height ? d.width : d.height;
  final codec = await d.instantiateCodec(
    targetWidth: big > maxPictureSide && d.width >= d.height
        ? maxPictureSide
        : null,
    targetHeight: big > maxPictureSide && d.height > d.width
        ? maxPictureSide
        : null,
  );
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
    d.dispose();
    buffer.dispose();
  }
}

Future<ui.Image> imageFromRgba(Uint8List rgba, int w, int h, {int? stride}) {
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    rgba,
    w,
    h,
    ui.PixelFormat.rgba8888,
    done.complete,
    rowBytes: stride,
  );
  return done.future;
}

Future<Uint8List> pngOf(ui.Image image) async =>
    (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
        .asUint8List();

/// Whether part of the picture is see-through.
Future<bool> hasAlpha(ui.Image image) async {
  final d = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  final px = d!.buffer.asUint8List();
  var clear = 0;
  for (var i = 3; i < px.length; i += 4 * 7) {
    if (px[i] < 200) clear++;
  }
  // More than a few soft corner pixels.
  return clear * 7 * 4 > px.length ~/ 100;
}
