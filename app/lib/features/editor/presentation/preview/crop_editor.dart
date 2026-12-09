// Crop mode on the preview (clip-inspector.html C4, F-013 4): the whole
// source is shown, everything outside the kept area is dimmed 55% with a
// 3×3 grid; corners resize, the inside moves. Free or fixed ratio, minimum
// 5% per side, non-destructive (re-entering shows the full source again).
// Enter = Done (one undo step), Esc = Cancel.

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../application/editor_controller.dart';
import '../../application/inspector_ui.dart';
import '../../domain/clip_transform.dart';
import '../../domain/timeline_model.dart';
import '../timeline/timeline_painter.dart';

class CropEditor extends ConsumerStatefulWidget {
  const CropEditor({super.key, required this.projectId, required this.clip});

  final String projectId;
  final TimelineClip clip;

  @override
  ConsumerState<CropEditor> createState() => _CropEditorState();
}

/// Ratio presets (C4); null = free.
const _ratios = <String, double?>{
  'free': null,
  'original': -1,
  '9:16': 9 / 16,
  '16:9': 16 / 9,
  '1:1': 1,
  '4:5': 4 / 5,
  '3:4': 3 / 4,
};

class _CropEditorState extends ConsumerState<CropEditor> {
  late CropRect _rect = widget.clip.transform.crop ?? CropRect.full;
  String _ratio = 'free';
  int _corner = -1; // 0..3 = TL, TR, BR, BL; 4 = move
  Offset _last = Offset.zero;

  // Crop mode takes keyboard focus even when the "Crop" button that opened
  // it still holds it (autofocus alone does not steal focus).
  final _focus = FocusNode(debugLabel: 'crop-editor');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Size get _src => widget.clip.sourceSize;

  double? get _aspect {
    final r = _ratios[_ratio];
    if (r == null) return null;
    return r < 0 ? _src.width / _src.height : r;
  }

  void _close() =>
      ref.read(inspectorUiProvider(widget.projectId).notifier).endCrop();

  Future<void> _done() async {
    final ctrl = ref.read(editorControllerProvider(widget.projectId).notifier);
    if (_rect != (widget.clip.transform.crop ?? CropRect.full)) {
      await ctrl.setCrop(widget.clip.id, _rect);
    }
    _close();
  }

  /// Applies the ratio preset centred on the current crop.
  void _setRatio(String key) {
    setState(() {
      _ratio = key;
      final a = _aspect;
      if (a == null) return;
      // Work in source pixels, keep the centre, fit inside the source.
      final cx = (_rect.x + _rect.w / 2) * _src.width;
      final cy = (_rect.y + _rect.h / 2) * _src.height;
      var w = _rect.w * _src.width;
      var h = w / a;
      if (h > _rect.h * _src.height) {
        h = _rect.h * _src.height;
        w = h * a;
      }
      _rect = _clampRect(
        CropRect(
          (cx - w / 2) / _src.width,
          (cy - h / 2) / _src.height,
          w / _src.width,
          h / _src.height,
        ),
      );
    });
  }

  static CropRect _clampRect(CropRect r) {
    final w = r.w.clamp(CropRect.minSide, 1.0);
    final h = r.h.clamp(CropRect.minSide, 1.0);
    return CropRect(r.x.clamp(0.0, 1 - w), r.y.clamp(0.0, 1 - h), w, h);
  }

  void _onDown(Offset p, Rect image) {
    final k = _rect.toRect(image.size).shift(image.topLeft);
    final corners = [k.topLeft, k.topRight, k.bottomRight, k.bottomLeft];
    _corner = -1;
    for (var i = 0; i < 4; i++) {
      if ((p - corners[i]).distance <= 20) _corner = i;
    }
    if (_corner < 0 && k.contains(p)) _corner = 4;
    _last = p;
  }

  void _onMove(Offset p, Rect image) {
    if (_corner < 0) return;
    final d = p - _last;
    _last = p;
    final dx = d.dx / image.width;
    final dy = d.dy / image.height;
    var r = _rect;
    if (_corner == 4) {
      r = _clampRect(CropRect(r.x + dx, r.y + dy, r.w, r.h));
    } else {
      var l = r.x, t = r.y, rr = r.x + r.w, b = r.y + r.h;
      if (_corner == 0 || _corner == 3) l += dx;
      if (_corner == 1 || _corner == 2) rr += dx;
      if (_corner == 0 || _corner == 1) t += dy;
      if (_corner == 2 || _corner == 3) b += dy;
      l = l.clamp(0.0, rr - CropRect.minSide);
      rr = rr.clamp(l + CropRect.minSide, 1.0);
      t = t.clamp(0.0, b - CropRect.minSide);
      b = b.clamp(t + CropRect.minSide, 1.0);
      final a = _aspect;
      if (a != null) {
        // Keep the ratio: height follows width (source pixels).
        final wPx = (rr - l) * _src.width;
        final hFrac = (wPx / a) / _src.height;
        if (_corner == 0 || _corner == 1) {
          t = b - hFrac;
        } else {
          b = t + hFrac;
        }
        if (t < 0 || b > 1) return;
      }
      r = CropRect(l, t, rr - l, b - t);
    }
    setState(() => _rect = r);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final atMin =
        _rect.w <= CropRect.minSide + 1e-6 ||
        _rect.h <= CropRect.minSide + 1e-6;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): _done,
        const SingleActivator(LogicalKeyboardKey.escape): _close,
      },
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        child: ColoredBox(
          key: const ValueKey('crop-editor'),
          color: t.colors.page,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(AcSpace.s4),
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final s = math.min(
                        c.maxWidth / _src.width,
                        c.maxHeight / _src.height,
                      );
                      final size = Size(_src.width * s, _src.height * s);
                      final image = Rect.fromCenter(
                        center: c.biggest.center(Offset.zero),
                        width: size.width,
                        height: size.height,
                      );
                      return GestureDetector(
                        key: const ValueKey('crop-area'),
                        behavior: HitTestBehavior.opaque,
                        onPanDown: (d) => _onDown(d.localPosition, image),
                        onPanUpdate: (d) => _onMove(d.localPosition, image),
                        child: CustomPaint(
                          size: c.biggest,
                          painter: _CropPainter(
                            image: image,
                            crop: _rect,
                            seed: FakeMediaVisuals.seedOf(
                              widget.clip.fingerprint,
                            ),
                            brightness: t.brightness,
                            accent: t.colors.accent,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(AcSpace.s3),
                color: t.colors.surface1,
                child: Wrap(
                  spacing: AcSpace.s3,
                  runSpacing: AcSpace.s3,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final k in _ratios.keys)
                      ChoiceChip(
                        key: ValueKey('crop-ratio-$k'),
                        label: Text(switch (k) {
                          'free' => l.cropFree,
                          'original' => l.cropOriginal,
                          _ => k,
                        }),
                        selected: _ratio == k,
                        onSelected: (_) => _setRatio(k),
                      ),
                    Text(
                      l.cropKeep(
                        (_rect.w * _src.width).round(),
                        (_rect.h * _src.height).round(),
                        _src.width.round(),
                        _src.height.round(),
                      ),
                      key: const ValueKey('crop-size'),
                      style: t.text.caption.copyWith(
                        color: atMin ? t.colors.warning : t.colors.text2,
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('crop-reset'),
                      onPressed: () => setState(() => _rect = CropRect.full),
                      child: Text(l.cropReset),
                    ),
                    OutlinedButton(
                      key: const ValueKey('crop-cancel'),
                      onPressed: _close,
                      child: Text('${l.cancel}  Esc'),
                    ),
                    FilledButton(
                      key: const ValueKey('crop-done'),
                      onPressed: _done,
                      child: Text('${l.cropDone}  Enter'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CropPainter extends CustomPainter {
  _CropPainter({
    required this.image,
    required this.crop,
    required this.seed,
    required this.brightness,
    required this.accent,
  });

  final Rect image;
  final CropRect crop;
  final int seed;
  final Brightness brightness;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      image,
      Paint()
        ..shader = LinearGradient(
          colors: [
            FakeMediaVisuals.thumbColor(seed, 0, brightness),
            FakeMediaVisuals.thumbColor(seed, 7, brightness),
          ],
        ).createShader(image),
    );
    final k = crop.toRect(image.size).shift(image.topLeft);
    // Dim 55% outside the kept area.
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(image)
        ..addRect(k),
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );
    final line = Paint()
      ..color = Colors.white54
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      final x = k.left + k.width * i / 3;
      final y = k.top + k.height * i / 3;
      canvas.drawLine(Offset(x, k.top), Offset(x, k.bottom), line);
      canvas.drawLine(Offset(k.left, y), Offset(k.right, y), line);
    }
    canvas.drawRect(
      k,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final h = Paint()..color = Colors.white;
    for (final p in [k.topLeft, k.topRight, k.bottomRight, k.bottomLeft]) {
      canvas.drawRect(Rect.fromCenter(center: p, width: 10, height: 10), h);
    }
  }

  @override
  bool shouldRepaint(_CropPainter old) => true;
}
