// A grid of cells walked through with the arrow keys: Tab enters it once,
// the arrows move, Enter chooses, Esc goes back to the chosen cell.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ac_theme.dart';
import 'tokens.dart';

class ArrowGrid extends StatefulWidget {
  const ArrowGrid({
    super.key,
    required this.count,
    required this.columns,
    required this.cellSize,
    required this.spacing,
    required this.labelOf,
    required this.onChosen,
    required this.cell,
    this.keyOf,
    this.selected,
    this.enabled = true,
  });

  final int count;
  final int columns;
  final Size cellSize;
  final double spacing;

  /// Read out by screen readers, and shown as a tooltip.
  final String Function(int i) labelOf;
  final ValueChanged<int> onChosen;
  final Widget Function(BuildContext context, int i) cell;
  final Key Function(int i)? keyOf;

  /// Lit cell; null = none.
  final int? selected;
  final bool enabled;

  @override
  State<ArrowGrid> createState() => _ArrowGridState();
}

class _ArrowGridState extends State<ArrowGrid> {
  late final _nodes = [for (var i = 0; i < widget.count; i++) FocusNode()];

  @override
  void dispose() {
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  KeyEventResult _onKey(int i, KeyEvent e) {
    if (e is KeyUpEvent || !widget.enabled) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final column = i % widget.columns;
    final next = switch (k) {
      LogicalKeyboardKey.arrowLeft => column == 0 ? i : i - 1,
      LogicalKeyboardKey.arrowRight => column == widget.columns - 1 ? i : i + 1,
      LogicalKeyboardKey.arrowUp => i - widget.columns,
      LogicalKeyboardKey.arrowDown => i + widget.columns,
      _ => null,
    };
    if (next != null) {
      if (next >= 0 && next < widget.count) _nodes[next].requestFocus();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) {
      widget.onChosen(i);
      return KeyEventResult.handled;
    }
    final chosen = widget.selected;
    if (k == LogicalKeyboardKey.escape && chosen != null && chosen != i) {
      _nodes[chosen].requestFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final entry = widget.selected ?? 0;
    Widget cell(int i) {
      final on = i == widget.selected;
      return Semantics(
        button: true,
        selected: on,
        enabled: widget.enabled,
        label: widget.labelOf(i),
        excludeSemantics: true,
        onTap: widget.enabled ? () => widget.onChosen(i) : null,
        child: Tooltip(
          message: widget.labelOf(i),
          child: SizedBox.fromSize(
            size: widget.cellSize,
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: (_, e) => _onKey(i, e),
              child: Material(
                color: on ? t.colors.accentSoft : t.colors.surface2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AcRadius.sm),
                  side: BorderSide(
                    color: on ? t.colors.accent : t.colors.border,
                    width: on ? 2 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: widget.keyOf?.call(i),
                  focusNode: _nodes[i]..skipTraversal = i != entry,
                  onTap: widget.enabled ? () => widget.onChosen(i) : null,
                  child: widget.cell(context, i),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: widget.spacing,
      children: [
        for (var from = 0; from < widget.count; from += widget.columns)
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: widget.spacing,
            children: [
              for (
                var i = from;
                i < from + widget.columns && i < widget.count;
                i++
              )
                cell(i),
            ],
          ),
      ],
    );
  }
}
