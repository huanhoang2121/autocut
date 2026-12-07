import 'package:autocut/core/design_system/ac_theme.dart';
import 'package:autocut/core/design_system/tokens.dart';
import 'package:autocut/core/design_system/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';

void main() {
  group('tokens', () {
    test('accent and surfaces match design-system.md', () {
      expect(AcColors.dark.accent, const Color(0xFFC8F03C));
      expect(AcColors.light.accent, const Color(0xFF4D6A00));
      expect(AcColors.dark.bg, const Color(0xFF0E1013));
      expect(AcColors.light.surface1, const Color(0xFFFFFFFF));
      expect(AcColors.dark.layout, hasLength(5));
    });

    test('window classes follow breakpoints 600/1024/1440', () {
      expect(AcWindowClass.of(390), AcWindowClass.compact);
      expect(AcWindowClass.of(600), AcWindowClass.medium);
      expect(AcWindowClass.of(1023), AcWindowClass.medium);
      expect(AcWindowClass.of(1024), AcWindowClass.expanded);
      expect(AcWindowClass.of(1440), AcWindowClass.large);
    });

    test('theme carries AcTokens for both brightness modes', () {
      for (final b in Brightness.values) {
        final theme = buildAcTheme(
          brightness: b,
          platform: TargetPlatform.windows,
        );
        final tokens = theme.extension<AcTokens>()!;
        expect(tokens.brightness, b);
        expect(theme.colorScheme.primary, tokens.colors.accent);
        expect(tokens.mobile, isFalse);
        // Desktop body 13 px, line height >= 1.35 for Vietnamese diacritics.
        expect(tokens.text.body.fontSize, 13);
        expect(tokens.text.body.height, greaterThanOrEqualTo(1.35));
      }
      final mobile = buildAcTheme(
        brightness: Brightness.dark,
        platform: TargetPlatform.iOS,
      ).extension<AcTokens>()!;
      expect(mobile.mobile, isTrue);
      expect(mobile.controlHeight, 44);
      expect(mobile.text.body.fontSize, 15);
    });
  });

  group('components', () {
    test('AcKbd formats modifiers per platform', () {
      expect(AcKbd.format('Mod+N', TargetPlatform.windows), 'Ctrl+N');
      expect(AcKbd.format('Mod+N', TargetPlatform.macOS), '⌘+N');
      expect(AcKbd.format('Alt+←', TargetPlatform.iOS), '⌥+←');
    });

    testWidgets('AcIconButton shows tooltip with shortcut and taps', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        wrapForTest(
          AcIconButton(
            icon: Icons.content_cut,
            tooltip: 'Cắt',
            shortcut: 'S',
            onPressed: () => taps++,
          ),
        ),
      );
      await tester.tap(find.byType(AcIconButton));
      expect(taps, 1);
      final tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
      expect(tooltip.message, 'Cắt  S');
      expect(find.bySemanticsLabel('Cắt'), findsOneWidget);
    });

    testWidgets('AcEmptyState renders title, description and action', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapForTest(
          AcEmptyState(
            icon: Icons.movie,
            title: 'Chưa có dự án nào',
            description: 'Ặc! Ỷ Ỹ Ở Ợ — piu piu',
            action: TextButton(onPressed: () {}, child: const Text('Tạo')),
          ),
        ),
      );
      expect(find.text('Chưa có dự án nào'), findsOneWidget);
      expect(find.text('Ặc! Ỷ Ỹ Ở Ợ — piu piu'), findsOneWidget);
      expect(find.text('Tạo'), findsOneWidget);
    });

    testWidgets('AcChip uses accentSoft background when accent', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapForTest(
          const Column(children: [AcChip('A', accent: true), AcChip('B')]),
          brightness: Brightness.light,
        ),
      );
      final boxes = tester
          .widgetList<Container>(find.byType(Container))
          .map((c) => (c.decoration as BoxDecoration?)?.color)
          .whereType<Color>()
          .toList();
      expect(boxes, contains(AcColors.light.accentSoft));
      expect(boxes, contains(AcColors.light.surface3));
    });
  });
}
