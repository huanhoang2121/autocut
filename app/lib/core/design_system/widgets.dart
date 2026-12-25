// Shared basic components (design-system.md 8.1). Only the subset needed by
// the M1 skeleton screens; more variants are added with the features.

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'ac_theme.dart';
import 'tokens.dart';

/// Elevation-1 fixed panel: surface1 + 1 px border (4.4).
class AcPanel extends StatelessWidget {
  const AcPanel({
    super.key,
    required this.child,
    this.padding,
    this.color,
    this.border = const AcBorderSides.all(),
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final AcBorderSides border;

  @override
  Widget build(BuildContext context) {
    final c = context.ac.colors;
    final side = BorderSide(color: c.border);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? c.surface1,
        border: Border(
          top: border.top ? side : BorderSide.none,
          bottom: border.bottom ? side : BorderSide.none,
          left: border.left ? side : BorderSide.none,
          right: border.right ? side : BorderSide.none,
        ),
      ),
      child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
    );
  }
}

/// Which edges of an [AcPanel] draw the border.
@immutable
class AcBorderSides {
  const AcBorderSides({
    this.top = false,
    this.bottom = false,
    this.left = false,
    this.right = false,
  });
  const AcBorderSides.all()
    : top = true,
      bottom = true,
      left = true,
      right = true;
  const AcBorderSides.none()
    : top = false,
      bottom = false,
      left = false,
      right = false;

  final bool top;
  final bool bottom;
  final bool left;
  final bool right;
}

/// Platform-aware key cap (`Ctrl` on Windows/Android, `⌘` on Apple).
class AcKbd extends StatelessWidget {
  const AcKbd(this.keys, {super.key});

  /// Keys written with the portable modifier `Mod`, e.g. `Mod+N`.
  final String keys;

  static String format(String keys, TargetPlatform platform) {
    final apple =
        platform == TargetPlatform.macOS || platform == TargetPlatform.iOS;
    return keys
        .replaceAll('Mod', apple ? '⌘' : 'Ctrl')
        .replaceAll('Alt', apple ? '⌥' : 'Alt');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AcSpace.s2),
      decoration: BoxDecoration(
        color: t.colors.surface3,
        borderRadius: BorderRadius.circular(AcRadius.sm),
        border: Border.all(color: t.colors.border),
      ),
      child: Text(
        format(keys, defaultTargetPlatform),
        style: t.text.caption.copyWith(color: t.colors.text2),
      ),
    );
  }
}

/// Icon button with tooltip that always shows the shortcut (principle N2).
class AcIconButton extends StatelessWidget {
  const AcIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.shortcut,
    this.onPressed,
    this.selected = false,
  });

  final IconData icon;
  final String tooltip;
  final String? shortcut;
  final VoidCallback? onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final size = t.iconButtonSize;
    final message = shortcut == null
        ? tooltip
        : '$tooltip  ${AcKbd.format(shortcut!, defaultTargetPlatform)}';
    return Tooltip(
      message: message,
      child: SizedBox.square(
        dimension: size,
        child: IconButton(
          onPressed: onPressed,
          padding: EdgeInsets.zero,
          iconSize: t.iconSize,
          isSelected: selected,
          style: IconButton.styleFrom(
            foregroundColor: t.colors.text2,
            backgroundColor: selected ? t.colors.accentSoft : null,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AcRadius.md),
            ),
          ),
          icon: Icon(icon, semanticLabel: tooltip),
        ),
      ),
    );
  }
}

/// Small pill label (8.1 AcChip/AcBadge, neutral and accent variants).
class AcChip extends StatelessWidget {
  const AcChip(this.label, {super.key, this.accent = false});

  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AcSpace.s3,
        vertical: AcSpace.s1,
      ),
      decoration: BoxDecoration(
        color: accent ? t.colors.accentSoft : t.colors.surface3,
        borderRadius: BorderRadius.circular(AcRadius.sm),
      ),
      child: Text(
        label,
        style: t.text.caption.copyWith(
          color: accent ? t.colors.accent : t.colors.text2,
        ),
      ),
    );
  }
}

/// Empty state: icon + title + description + optional action (8.1).
class AcEmptyState extends StatelessWidget {
  const AcEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AcSpace.s7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 32, color: t.colors.text3),
            const SizedBox(height: AcSpace.s4),
            Text(title, style: t.text.titleS, textAlign: TextAlign.center),
            if (description != null) ...[
              const SizedBox(height: AcSpace.s2),
              Text(
                description!,
                style: t.text.bodyS.copyWith(color: t.colors.text2),
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AcSpace.s5),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// A note inside a dialog or panel; [color] says how serious it is, the icon
/// says it without colour.
class AcNoteBox extends StatelessWidget {
  const AcNoteBox(this.text, {super.key, required this.color, this.action});

  final String text;
  final Color color;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Container(
      padding: const EdgeInsets.all(AcSpace.s3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(AcRadius.sm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            color == t.colors.info
                ? Icons.info_outline
                : Icons.warning_amber_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: AcSpace.s3),
          Expanded(child: Text(text, style: t.text.bodyS)),
          ?action,
        ],
      ),
    );
  }
}

/// Labelled placeholder for skeleton areas not implemented yet.
class AcPlaceholder extends StatelessWidget {
  const AcPlaceholder({super.key, required this.label, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return ColoredBox(
      color: color ?? t.colors.bg,
      child: Center(
        child: Text(
          label,
          style: t.text.caption.copyWith(color: t.colors.text3),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
