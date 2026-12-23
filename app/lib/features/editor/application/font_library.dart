// Fonts for the text panel (F-015): lists from the engine and on-demand
// loading of font files so names and samples are drawn in their own font.

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';

/// Fonts shipped with the app.
final bundledFontsProvider = FutureProvider<List<FontFamilyInfo>>((ref) async {
  final engine = await ref.watch(engineProvider.future);
  return engine.listFonts().result;
}, retry: (_, _) => null);

/// Fonts installed on this machine. Invalidate to look for fonts installed or
/// removed meanwhile; the old list stays available until the new one is there.
final systemFontsProvider = FutureProvider<List<FontFamilyInfo>>((ref) async {
  final engine = await ref.watch(engineProvider.future);
  final all = await engine.listFonts(system: true).result;
  return [
    for (final f in all)
      if (f.source == FontSource.system) f,
  ]..sort((a, b) => a.family.toLowerCase().compareTo(b.family.toLowerCase()));
}, retry: (_, _) => null);

/// How to draw text in a preview font.
class PreviewFont {
  const PreviewFont(this.alias, {this.variations});

  final String alias;
  final List<ui.FontVariation>? variations;
}

typedef FontFileLoader = Future<void> Function(String path, String alias);

Future<void> _loadFontFile(String path, String alias) async =>
    ui.loadFontFromList(await File(path).readAsBytes(), fontFamily: alias);

/// Loads font files into Flutter, two at a time and newest request first
/// (the rows on screen now). Flutter cannot unload a font, so the total is
/// capped; fonts beyond it are listed in the UI font.
class FontPreviewLoader {
  FontPreviewLoader({this.load = _loadFontFile});

  static const maxFileBytes = 16 << 20;
  static const maxTotalBytes = 192 << 20;
  static const _parallel = 2;

  final FontFileLoader load;
  final _loaded = <String, String?>{};
  final _pending = <String, Completer<String?>>{};
  final _stack = <String>[];
  int _running = 0;
  int _bytes = 0;

  /// Already loaded font for [info], without starting anything.
  PreviewFont? peek(FontFamilyInfo info, int weight) =>
      _style(info.faceFor(weight), weight, _loaded[info.faceFor(weight).path]);

  /// Null when the face cannot be previewed (collections with several faces,
  /// very large or unreadable files).
  Future<PreviewFont?> request(FontFamilyInfo info, int weight) async {
    final face = info.faceFor(weight);
    // Flutter always takes the first face of a .ttc file.
    if (face.path.isEmpty || face.faceIndex != 0) return null;
    if (_loaded.containsKey(face.path)) {
      return _style(face, weight, _loaded[face.path]);
    }
    var c = _pending[face.path];
    if (c == null) {
      c = _pending[face.path] = Completer<String?>();
    } else {
      _stack.remove(face.path);
    }
    _stack.add(face.path);
    _pump();
    return _style(face, weight, await c.future);
  }

  /// The row left the screen before its font was loaded.
  void cancel(FontFamilyInfo info, int weight) {
    final path = info.faceFor(weight).path;
    if (_stack.remove(path)) _pending.remove(path)?.complete(null);
  }

  static PreviewFont? _style(FontFaceInfo face, int weight, String? alias) {
    if (alias == null) return null;
    final r = face.weightRange;
    return PreviewFont(
      alias,
      variations: r == null
          ? null
          : [ui.FontVariation('wght', weight.clamp(r.$1, r.$2).toDouble())],
    );
  }

  void _pump() {
    while (_running < _parallel && _stack.isNotEmpty) {
      final path = _stack.removeLast();
      _running++;
      unawaited(
        _loadOne(path)
            .then((alias) {
              _loaded[path] = alias;
              _pending.remove(path)?.complete(alias);
            })
            .whenComplete(() {
              _running--;
              _pump();
            }),
      );
    }
  }

  Future<String?> _loadOne(String path) async {
    try {
      final size = await File(path).length();
      if (size > maxFileBytes || _bytes + size > maxTotalBytes) return null;
      _bytes += size;
      final alias = 'preview:$path';
      await load(path, alias);
      return alias;
    } on Object {
      return null; // unreadable or unsupported: the UI font is used
    }
  }
}

final fontPreviewLoaderProvider = Provider((ref) => FontPreviewLoader());
