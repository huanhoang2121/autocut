// Small controls shared by the clip inspector tabs (clip-inspector.html C):
// numeric field with Enter/↑/↓, slider whose drag is one undo step, and a
// labelled row.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/tokens.dart';

/// Formats [v] with [digits] decimals and the locale's decimal mark.
String formatDecimal(BuildContext context, double v, int digits) {
  final s = v.toStringAsFixed(digits);
  return Localizations.localeOf(context).languageCode == 'vi'
      ? s.replaceAll('.', ',')
      : s;
}

/// Parses user input accepting `,` or `.` as decimal mark; null if invalid.
double? parseDecimal(String text) {
  final t = text.trim().replaceAll(',', '.').replaceAll('+', '');
  if (t.isEmpty) return null;
  return double.tryParse(t);
}

/// Label on the left, controls on the right (panel rows of 320 px).
class InspectorRow extends StatelessWidget {
  const InspectorRow({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AcSpace.s2),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: t.text.label.copyWith(color: t.colors.text2),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// Numeric text field: Enter or leaving the field commits (one undo step);
/// ↑/↓ change by [step] (F-013 5, clip-inspector.html note 5).
class NumberField extends StatefulWidget {
  const NumberField({
    super.key,
    required this.value,
    required this.onCommit,
    this.text,
    this.suffix,
    this.step = 1,
    this.enabled = true,
    this.width = 72,
  });

  /// Current value; null shows an empty field ("—", mixed selection).
  final double? value;

  /// Display text for [value] (defaults to an integer).
  final String? text;
  final String? suffix;
  final double step;
  final bool enabled;
  final double width;
  final ValueChanged<double> onCommit;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late final TextEditingController _controller;
  final _focus = FocusNode();

  String get _display =>
      widget.text ??
      (widget.value == null ? '' : widget.value!.round().toString());

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _display);
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit();
    });
  }

  @override
  void didUpdateWidget(NumberField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && _controller.text != _display) {
      _controller.text = _display;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _commit() {
    final v = parseDecimal(_controller.text);
    if (v == null) {
      _controller.text = _display;
      return;
    }
    if (widget.value == null || (v - widget.value!).abs() > 1e-9) {
      widget.onCommit(v);
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final base = widget.value ?? 0;
    if (e.logicalKey == LogicalKeyboardKey.arrowUp) {
      widget.onCommit(base + widget.step);
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.arrowDown) {
      widget.onCommit(base - widget.step);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return SizedBox(
      width: widget.width,
      height: t.controlHeight,
      child: Focus(
        onKeyEvent: _onKey,
        skipTraversal: true,
        child: TextField(
          controller: _controller,
          focusNode: _focus,
          enabled: widget.enabled,
          textAlign: TextAlign.right,
          style: t.text.monoS.copyWith(color: t.colors.text1),
          keyboardType: const TextInputType.numberWithOptions(
            signed: true,
            decimal: true,
          ),
          onSubmitted: (_) => _commit(),
          decoration: InputDecoration(
            isDense: true,
            hintText: widget.value == null ? '—' : null,
            suffixText: widget.suffix,
            suffixStyle: t.text.caption.copyWith(color: t.colors.text3),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AcSpace.s3,
              vertical: AcSpace.s2,
            ),
          ),
        ),
      ),
    );
  }
}

/// Slider whose whole drag is one undo step: [onStart] opens a coalescing
/// transaction, [onChanged] sends live values, [onEnd] commits (F-006 5).
class GestureSlider extends StatefulWidget {
  const GestureSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.onStart,
    required this.onEnd,
    this.divisions,
    this.enabled = true,
  });

  final double value;
  final double min;
  final double max;
  final int? divisions;
  final bool enabled;
  final ValueChanged<double> onChanged;
  final VoidCallback onStart;
  final VoidCallback onEnd;

  @override
  State<GestureSlider> createState() => _GestureSliderState();
}

class _GestureSliderState extends State<GestureSlider> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    return Slider(
      value: (_drag ?? widget.value).clamp(widget.min, widget.max),
      min: widget.min,
      max: widget.max,
      divisions: widget.divisions,
      onChangeStart: widget.enabled
          ? (v) {
              _drag = v;
              widget.onStart();
            }
          : null,
      onChanged: widget.enabled
          ? (v) {
              setState(() => _drag = v);
              widget.onChanged(v);
            }
          : null,
      onChangeEnd: widget.enabled
          ? (v) {
              setState(() => _drag = null);
              widget.onEnd();
            }
          : null,
    );
  }
}
