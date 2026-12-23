// Design tokens from docs/02-design/design-system.md (v0.5).
//
// Raw values only. Widgets read them through [AcTokens] (a ThemeExtension,
// see ac_theme.dart) so dark/light switch in one place.

import 'package:material_ui/material_ui.dart';

/// Semantic + timeline colours for one brightness (design-system.md 2.1-2.5).
@immutable
class AcColors {
  const AcColors({
    required this.page,
    required this.bg,
    required this.surface1,
    required this.surface2,
    required this.surface3,
    required this.surface4,
    required this.border,
    required this.borderStrong,
    required this.text1,
    required this.text2,
    required this.text3,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.danger,
    required this.warning,
    required this.success,
    required this.info,
    required this.scrim,
    required this.trackMain,
    required this.trackOverlay,
    required this.trackAudio,
    required this.trackText,
    required this.trackSubtitle,
    required this.waveform,
    required this.regionMute,
    required this.regionMusic,
    required this.regionStem,
    required this.onRegionMute,
    required this.onRegionMusic,
    required this.layout,
  });

  final Color page;
  final Color bg;
  final Color surface1;
  final Color surface2;
  final Color surface3;
  final Color surface4;
  final Color border;
  final Color borderStrong;
  final Color text1;
  final Color text2;
  final Color text3;
  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color danger;
  final Color warning;
  final Color success;
  final Color info;
  final Color scrim;

  // Timeline tracks (2.2).
  final Color trackMain;
  final Color trackOverlay;
  final Color trackAudio;
  final Color trackText;
  final Color trackSubtitle;
  final Color waveform;

  // Regions on the waveform (2.3).
  final Color regionMute;
  final Color regionMusic;
  final Color regionStem;
  final Color onRegionMute;
  final Color onRegionMusic;

  /// Layout region colours layout1..layout5 (2.5).
  final List<Color> layout;

  static const AcColors dark = AcColors(
    page: Color(0xFF08090B),
    bg: Color(0xFF0E1013),
    surface1: Color(0xFF15181D),
    surface2: Color(0xFF1C2027),
    surface3: Color(0xFF242932),
    surface4: Color(0xFF2C323C),
    border: Color(0xFF2E343E),
    borderStrong: Color(0xFF3D4552),
    text1: Color(0xFFECEFF3),
    text2: Color(0xFFA6AEBB),
    text3: Color(0xFF7E8796),
    accent: Color(0xFFC8F03C),
    onAccent: Color(0xFF141C05),
    // accent at 14% alpha.
    accentSoft: Color(0x24C8F03C),
    danger: Color(0xFFF2555A),
    warning: Color(0xFFFF9B42),
    success: Color(0xFF3FB57A),
    info: Color(0xFF5AA9F0),
    // black 60%.
    scrim: Color(0x99000000),
    trackMain: Color(0xFF5577E8),
    trackOverlay: Color(0xFF2FB4C8),
    trackAudio: Color(0xFF3FB57A),
    trackText: Color(0xFF9B7BF2),
    trackSubtitle: Color(0xFFC2AEFA),
    waveform: Color(0xFFC9D1DD),
    regionMute: Color(0xFFFF4F7B),
    regionMusic: Color(0xFFF2C94C),
    regionStem: Color(0xFF7FD3F7),
    onRegionMute: Color(0xFF1A0610),
    onRegionMusic: Color(0xFF1F1700),
    layout: [
      Color(0xFFFF8FD8),
      Color(0xFF6FE3FF),
      Color(0xFFFFD36E),
      Color(0xFFB5F28A),
      Color(0xFFC9B5FF),
    ],
  );

  static const AcColors light = AcColors(
    page: Color(0xFFE9ECF0),
    bg: Color(0xFFF4F5F7),
    surface1: Color(0xFFFFFFFF),
    surface2: Color(0xFFF0F2F5),
    surface3: Color(0xFFE6E9EE),
    surface4: Color(0xFFDCE0E6),
    border: Color(0xFFD5DAE1),
    borderStrong: Color(0xFFBAC1CB),
    text1: Color(0xFF14171C),
    text2: Color(0xFF4A5260),
    text3: Color(0xFF687180),
    accent: Color(0xFF4D6A00),
    onAccent: Color(0xFFFFFFFF),
    // accent at 12% alpha.
    accentSoft: Color(0x1F4D6A00),
    danger: Color(0xFFC8323A),
    warning: Color(0xFFB35A00),
    success: Color(0xFF1F7A4A),
    info: Color(0xFF1F6FB8),
    // black 40%.
    scrim: Color(0x66000000),
    trackMain: Color(0xFF3456C9),
    trackOverlay: Color(0xFF12808F),
    trackAudio: Color(0xFF23824F),
    trackText: Color(0xFF6B4BD1),
    trackSubtitle: Color(0xFF8B6FE0),
    waveform: Color(0xFF3B4350),
    regionMute: Color(0xFFD61F55),
    regionMusic: Color(0xFFA77A00),
    regionStem: Color(0xFF1D7FB0),
    onRegionMute: Color(0xFF1A0610),
    onRegionMusic: Color(0xFF1F1700),
    layout: [
      Color(0xFFB0207F),
      Color(0xFF00799A),
      Color(0xFF8F6400),
      Color(0xFF3C7A12),
      Color(0xFF5A3FC0),
    ],
  );

  /// Clip body colour: track colour blended into surface1
  /// (30% dark / 22% light, design-system.md 2.2).
  Color clipFill(Color track, Brightness brightness) {
    final t = brightness == Brightness.dark ? 0.30 : 0.22;
    return Color.lerp(surface1, track, t)!;
  }
}

/// Spacing scale on a 4 px grid (4.1).
abstract final class AcSpace {
  static const double s0 = 0;
  static const double s1 = 2;
  static const double s2 = 4;
  static const double s3 = 8;
  static const double s4 = 12;
  static const double s5 = 16;
  static const double s6 = 20;
  static const double s7 = 24;
  static const double s8 = 32;
  static const double s9 = 48;
}

/// Corner radii (4.3).
abstract final class AcRadius {
  static const double xs = 3;
  static const double sm = 4;
  static const double md = 6;
  static const double lg = 8;
  static const double xl = 12;
  static const double xxl = 16;
  static const double full = 999;
}

/// Motion tokens (5).
abstract final class AcMotion {
  static const Duration instant = Duration.zero;
  static const Duration fast = Duration(milliseconds: 80);
  static const Duration base = Duration(milliseconds: 140);
  static const Duration panel = Duration(milliseconds: 200);
  static const Duration sheet = Duration(milliseconds: 260);
  static const Duration snap = Duration(milliseconds: 60);
  static const Duration tooltipDelay = Duration(milliseconds: 400);

  static const Curve standard = Cubic(0.2, 0, 0, 1);
  static const Curve emphasized = Cubic(0.3, 0, 0, 1);
}

/// Window-width classes (6.1).
enum AcWindowClass {
  compact,
  medium,
  expanded,
  large;

  static AcWindowClass of(double width) {
    if (width < 600) return compact;
    if (width < 1024) return medium;
    if (width < 1440) return expanded;
    return large;
  }

  bool get isCompact => this == compact;
  bool get isDesktopLayout => this == expanded || this == large;
}

/// Fixed layout sizes used by the skeleton screens (6.1, screens/README.md).
abstract final class AcLayout {
  static const double titleBar = 44;
  static const double homeSidebar = 220;
  static const double homeDownloads = 340;
  static const double editorRail = 60;
  static const double editorLeftPanel = 276;
  static const double editorRightPanel = 320;
  static const double editorTimeline = 380;
  static const double timelineToolbar = 36;
  static const double timelineRuler = 24;
  static const double subclipStrip = 36;
  static const double timelineOverview = 20;
  static const double trackHeader = 168;
  static const double mobileTransport = 40;
  static const double mobileToolbar = 64;
  static const double mobileTouchTarget = 44;
  static const double controlHeight = 28;
}
