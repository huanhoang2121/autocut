// Frame of the package dialogs: a dialog on computers, a sheet from the
// bottom on phones. Enter = main button, Esc = close.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../l10n/gen/app_localizations.dart';

/// The way out of a page and its buttons, the main one last.
class PackageAction {
  const PackageAction(
    this.id,
    this.label,
    this.onPressed, {
    this.main = false,
    this.tooltip,
  });

  /// `ValueKey('pkg-<id>')`.
  final String id;
  final String label;
  final VoidCallback? onPressed;
  final bool main;

  /// Why it cannot be pressed.
  final String? tooltip;
}

class PackageFrame extends StatefulWidget {
  const PackageFrame({
    super.key,
    required this.title,
    this.subtitle,
    required this.onClose,
    this.onEnter,
    this.actions = const [],
    required this.children,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onClose;
  final VoidCallback? onEnter;
  final List<PackageAction> actions;
  final List<Widget> children;

  static bool compactOf(BuildContext context) =>
      AcWindowClass.of(MediaQuery.sizeOf(context).width).isCompact;

  @override
  State<PackageFrame> createState() => _PackageFrameState();
}

class _PackageFrameState extends State<PackageFrame> {
  final _keys = FocusNode(debugLabel: 'package keys');

  @override
  void initState() {
    super.initState();
    // The button of the page before is gone and its focus with it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _keys.requestFocus();
    });
  }

  @override
  void dispose() {
    _keys.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.escape) {
      widget.onClose();
      return KeyEventResult.handled;
    }
    // A focused button or field takes Enter itself.
    if (node.hasPrimaryFocus &&
        (e.logicalKey == LogicalKeyboardKey.enter ||
            e.logicalKey == LogicalKeyboardKey.numpadEnter)) {
      widget.onEnter?.call();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _button(PackageAction a, {required bool compact}) {
    final key = ValueKey('pkg-${a.id}');
    final style = compact
        ? ButtonStyle(minimumSize: WidgetStatePropertyAll(Size.fromHeight(48)))
        : null;
    final button = a.main
        ? FilledButton(
            key: key,
            style: style,
            onPressed: a.onPressed,
            child: Text(a.label),
          )
        : OutlinedButton(
            key: key,
            style: style,
            onPressed: a.onPressed,
            child: Text(a.label),
          );
    return a.tooltip == null
        ? button
        : Tooltip(message: a.tooltip, child: button);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final compact = PackageFrame.compactOf(context);
    final buttons = [
      for (final a in widget.actions) _button(a, compact: compact),
    ];
    return Dialog(
      alignment: compact ? Alignment.bottomCenter : null,
      insetPadding: compact
          ? const EdgeInsets.only(top: AcSpace.s8)
          : const EdgeInsets.symmetric(vertical: AcSpace.s7),
      shape: compact
          ? const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(AcRadius.xxl),
              ),
            )
          : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: compact ? size.width : 0,
          maxWidth: compact ? size.width : (size.width * 0.9).clamp(0, 640),
        ),
        child: Focus(
          focusNode: _keys,
          skipTraversal: true,
          onKeyEvent: _onKey,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.all(compact ? AcSpace.s5 : AcSpace.s7),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.title, style: t.text.titleM),
                            if (widget.subtitle case final s?)
                              Text(
                                s,
                                key: const ValueKey('pkg-subtitle'),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: t.text.bodyS.copyWith(
                                  color: t.colors.text2,
                                ),
                              ),
                          ],
                        ),
                      ),
                      AcIconButton(
                        key: const ValueKey('pkg-close'),
                        icon: Icons.close,
                        tooltip: l.closeLabel,
                        onPressed: widget.onClose,
                      ),
                    ],
                  ),
                  const SizedBox(height: AcSpace.s4),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: widget.children,
                      ),
                    ),
                  ),
                  if (buttons.isNotEmpty) const SizedBox(height: AcSpace.s5),
                  if (compact)
                    for (final (i, b) in buttons.reversed.indexed) ...[
                      if (i > 0) const SizedBox(height: AcSpace.s3),
                      b,
                    ]
                  else if (buttons.isNotEmpty)
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: AcSpace.s3,
                      runSpacing: AcSpace.s3,
                      children: buttons,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum PackageLineKind { ok, info, warning, block }

/// One checked thing: an icon that tells the kind without colour, and text.
class PackageLine extends StatelessWidget {
  const PackageLine(this.kind, this.text, {super.key, this.note});

  final PackageLineKind kind;
  final String text;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final (icon, color) = switch (kind) {
      PackageLineKind.ok => (Icons.check, t.colors.success),
      PackageLineKind.info => (Icons.info_outline, t.colors.info),
      PackageLineKind.warning => (
        Icons.warning_amber_rounded,
        t.colors.warning,
      ),
      PackageLineKind.block => (Icons.error_outline, t.colors.danger),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AcSpace.s2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: AcSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: t.text.bodyS),
                if (note != null)
                  Text(
                    note!,
                    style: t.text.caption.copyWith(color: t.colors.text2),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
