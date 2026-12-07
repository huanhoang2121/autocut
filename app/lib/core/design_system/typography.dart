// Type scale from design-system.md 3.2.

import 'package:material_ui/material_ui.dart';

/// Font families (design-system.md 3.1).
///
/// TODO(fonts): Be Vietnam Pro and JetBrains Mono (both SIL OFL 1.1) are not
/// bundled yet. Add the font files under `assets/fonts/` and declare them in
/// pubspec.yaml; until then Flutter resolves these names to nothing and uses
/// [fallback] (system UI fonts), which still render Vietnamese diacritics.
abstract final class AcFonts {
  static const String ui = 'Be Vietnam Pro';
  static const String mono = 'JetBrains Mono';
  static const List<String> fallback = [
    'Segoe UI',
    'SF Pro Text',
    '.AppleSystemUIFont',
    'Roboto',
    'Noto Sans',
  ];
  static const List<String> monoFallback = [
    'Cascadia Mono',
    'Consolas',
    'SF Mono',
    'Menlo',
    'Roboto Mono',
    'monospace',
  ];
}

/// The ten text styles of the scale. Desktop uses px, mobile uses pt values.
@immutable
class AcTypography {
  const AcTypography({
    required this.display,
    required this.titleL,
    required this.titleM,
    required this.titleS,
    required this.body,
    required this.bodyS,
    required this.label,
    required this.caption,
    required this.monoL,
    required this.monoS,
  });

  final TextStyle display;
  final TextStyle titleL;
  final TextStyle titleM;
  final TextStyle titleS;
  final TextStyle body;
  final TextStyle bodyS;
  final TextStyle label;
  final TextStyle caption;
  final TextStyle monoL;
  final TextStyle monoS;

  static TextStyle _ui(double size, double lineHeight, FontWeight weight) =>
      TextStyle(
        fontFamily: AcFonts.ui,
        fontFamilyFallback: AcFonts.fallback,
        fontSize: size,
        // Vietnamese stacked diacritics need >= 1.35 line height (3.2).
        height: (lineHeight / size).clamp(1.35, 3.0),
        fontWeight: weight,
      );

  static TextStyle _mono(double size, double lineHeight, FontWeight weight) =>
      TextStyle(
        fontFamily: AcFonts.mono,
        fontFamilyFallback: AcFonts.monoFallback,
        fontSize: size,
        height: (lineHeight / size).clamp(1.2, 3.0),
        fontWeight: weight,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static final AcTypography desktop = AcTypography(
    display: _ui(28, 36, FontWeight.w700),
    titleL: _ui(20, 28, FontWeight.w600),
    titleM: _ui(15, 22, FontWeight.w600),
    titleS: _ui(13, 20, FontWeight.w600),
    body: _ui(13, 20, FontWeight.w400),
    bodyS: _ui(12, 18, FontWeight.w400),
    label: _ui(12, 16, FontWeight.w500),
    caption: _ui(11, 16, FontWeight.w500),
    monoL: _mono(20, 28, FontWeight.w500),
    monoS: _mono(12, 16, FontWeight.w400),
  );

  static final AcTypography mobile = AcTypography(
    display: _ui(28, 36, FontWeight.w700),
    titleL: _ui(22, 28, FontWeight.w600),
    titleM: _ui(17, 24, FontWeight.w600),
    titleS: _ui(15, 22, FontWeight.w600),
    body: _ui(15, 22, FontWeight.w400),
    bodyS: _ui(13, 20, FontWeight.w400),
    label: _ui(13, 18, FontWeight.w500),
    caption: _ui(12, 16, FontWeight.w500),
    monoL: _mono(17, 22, FontWeight.w500),
    monoS: _mono(12, 16, FontWeight.w400),
  );

  AcTypography withColor(Color c) => AcTypography(
    display: display.copyWith(color: c),
    titleL: titleL.copyWith(color: c),
    titleM: titleM.copyWith(color: c),
    titleS: titleS.copyWith(color: c),
    body: body.copyWith(color: c),
    bodyS: bodyS.copyWith(color: c),
    label: label.copyWith(color: c),
    caption: caption.copyWith(color: c),
    monoL: monoL.copyWith(color: c),
    monoS: monoS.copyWith(color: c),
  );
}
