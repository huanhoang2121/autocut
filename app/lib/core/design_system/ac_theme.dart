// Single ThemeExtension carrying all Autocut tokens (design-system.md 12),
// plus the Material ThemeData built from them.

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';
import 'typography.dart';

/// Whether the platform uses the mobile size/typography column.
bool isMobilePlatform(TargetPlatform p) =>
    p == TargetPlatform.iOS || p == TargetPlatform.android;

@immutable
class AcTokens extends ThemeExtension<AcTokens> {
  const AcTokens({
    required this.brightness,
    required this.colors,
    required this.text,
    required this.mobile,
  });

  final Brightness brightness;
  final AcColors colors;

  /// Text styles already coloured with `text1`.
  final AcTypography text;

  /// True on iOS/Android: 44 pt touch targets, mobile type scale.
  final bool mobile;

  double get controlHeight => mobile ? 44 : AcLayout.controlHeight;
  double get iconButtonSize => mobile ? 44 : 28;
  double get iconSize => mobile ? 22 : 16;
  double get panelPadding => mobile ? AcSpace.s5 : AcSpace.s4;

  static AcTokens of(BuildContext context) =>
      Theme.of(context).extension<AcTokens>()!;

  @override
  AcTokens copyWith({
    Brightness? brightness,
    AcColors? colors,
    AcTypography? text,
    bool? mobile,
  }) => AcTokens(
    brightness: brightness ?? this.brightness,
    colors: colors ?? this.colors,
    text: text ?? this.text,
    mobile: mobile ?? this.mobile,
  );

  @override
  AcTokens lerp(covariant AcTokens? other, double t) {
    // Theme switches are instant; discrete swap at the midpoint is enough.
    if (other == null) return this;
    return t < 0.5 ? this : other;
  }
}

/// Convenience accessors: `context.ac.colors.accent`.
extension AcThemeContext on BuildContext {
  AcTokens get ac => AcTokens.of(this);
}

ThemeData buildAcTheme({
  required Brightness brightness,
  required TargetPlatform platform,
}) {
  final c = brightness == Brightness.dark ? AcColors.dark : AcColors.light;
  final mobile = isMobilePlatform(platform);
  final type = (mobile ? AcTypography.mobile : AcTypography.desktop).withColor(
    c.text1,
  );

  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    secondary: c.surface3,
    onSecondary: c.text1,
    error: c.danger,
    onError: brightness == Brightness.dark ? c.page : Colors.white,
    surface: c.surface1,
    onSurface: c.text1,
    onSurfaceVariant: c.text2,
    surfaceContainerLowest: c.bg,
    surfaceContainerLow: c.surface1,
    surfaceContainer: c.surface2,
    surfaceContainerHigh: c.surface3,
    surfaceContainerHighest: c.surface4,
    outline: c.borderStrong,
    outlineVariant: c.border,
    scrim: c.scrim,
  );

  final radiusMd = BorderRadius.circular(AcRadius.md);
  final minButton = Size(0, mobile ? 44 : AcLayout.controlHeight);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    platform: platform,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    dividerColor: c.border,
    fontFamily: AcFonts.ui,
    fontFamilyFallback: AcFonts.fallback,
    visualDensity: mobile ? VisualDensity.standard : VisualDensity.compact,
    textTheme: TextTheme(
      displaySmall: type.display,
      titleLarge: type.titleL,
      titleMedium: type.titleM,
      titleSmall: type.titleS,
      bodyLarge: type.body,
      bodyMedium: type.body,
      bodySmall: type.bodyS,
      labelLarge: type.label,
      labelMedium: type.label,
      labelSmall: type.caption,
    ),
    dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
    iconTheme: IconThemeData(color: c.text2, size: mobile ? 22 : 16),
    tooltipTheme: TooltipThemeData(
      waitDuration: AcMotion.tooltipDelay,
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(AcRadius.sm),
        border: Border.all(color: c.border),
      ),
      textStyle: type.caption.copyWith(color: c.text1),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.accent,
        foregroundColor: c.onAccent,
        minimumSize: minButton,
        textStyle: type.label,
        shape: RoundedRectangleBorder(borderRadius: radiusMd),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: c.surface3,
        foregroundColor: c.text1,
        side: BorderSide.none,
        minimumSize: minButton,
        textStyle: type.label,
        shape: RoundedRectangleBorder(borderRadius: radiusMd),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.text1,
        minimumSize: minButton,
        textStyle: type.label,
        shape: RoundedRectangleBorder(borderRadius: radiusMd),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: !mobile,
      filled: true,
      fillColor: c.surface2,
      hintStyle: type.body.copyWith(color: c.text3),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AcSpace.s3,
        vertical: AcSpace.s3,
      ),
      border: OutlineInputBorder(
        borderRadius: radiusMd,
        borderSide: BorderSide(color: c.borderStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radiusMd,
        borderSide: BorderSide(color: c.borderStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radiusMd,
        borderSide: BorderSide(color: c.accent, width: 2),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AcRadius.xl),
      ),
    ),
    extensions: [
      AcTokens(brightness: brightness, colors: c, text: type, mobile: mobile),
    ],
  );
}
