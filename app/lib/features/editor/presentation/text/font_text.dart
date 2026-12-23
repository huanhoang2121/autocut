// Text drawn in a font from the engine list, loaded when first shown.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/engine_api.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../application/font_library.dart';

class FontText extends ConsumerStatefulWidget {
  const FontText(
    this.text, {
    super.key,
    required this.info,
    required this.weight,
    required this.style,
    this.loadingColor,
  });

  final String text;

  /// Null = not in the list (yet): drawn in the UI font.
  final FontFamilyInfo? info;
  final int weight;
  final TextStyle style;

  /// Colour while the font is loading.
  final Color? loadingColor;

  @override
  ConsumerState<FontText> createState() => _FontTextState();
}

class _FontTextState extends ConsumerState<FontText> {
  late final FontPreviewLoader _loader = ref.read(fontPreviewLoaderProvider);
  PreviewFont? _font;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(FontText old) {
    super.didUpdateWidget(old);
    if (old.info != widget.info || old.weight != widget.weight) {
      _cancel(old);
      _load();
    }
  }

  @override
  void dispose() {
    _cancel(widget);
    super.dispose();
  }

  void _cancel(FontText w) {
    if (_loading && w.info != null) _loader.cancel(w.info!, w.weight);
  }

  void _load() {
    final info = widget.info;
    final weight = widget.weight;
    _font = info == null ? null : _loader.peek(info, weight);
    _loading = info != null && _font == null;
    if (!_loading) return;
    _loader.request(info!, weight).then((f) {
      if (!mounted || widget.info != info || widget.weight != weight) return;
      setState(() {
        _loading = false;
        _font = f;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final f = _font;
    return Text(
      widget.text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: f == null
          ? widget.style.copyWith(color: _loading ? widget.loadingColor : null)
          // Regular weight: the file already has its weight, Flutter must not
          // add a synthetic bold.
          : widget.style.copyWith(
              fontFamily: f.alias,
              fontVariations: f.variations,
              fontWeight: FontWeight.w400,
            ),
    );
  }
}

/// "Đậm · 700".
String weightName(AppLocalizations l, int w) {
  final name = switch ((w / 100).round() * 100) {
    <= 100 => l.weight100,
    200 => l.weight200,
    300 => l.weight300,
    400 => l.weight400,
    500 => l.weight500,
    600 => l.weight600,
    700 => l.weight700,
    800 => l.weight800,
    _ => l.weight900,
  };
  return '$name · $w';
}
