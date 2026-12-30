// Small controls of the thumbnail panels: value rows and colours.

import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/presentation/background/background_panel.dart'
    show backgroundColors;
import '../../editor/presentation/inspector/inspector_fields.dart';
import '../domain/thumb_model.dart';

/// Label, slider and number. [onChanged] gets every value of a drag; [onDone]
/// ends the undo step.
class ValueRow extends StatelessWidget {
  const ValueRow({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.onDone,
    this.suffix,
    this.enabled = true,
  });

  final String label;
  final double value, min, max;
  final String? suffix;
  final bool enabled;
  final ValueChanged<double> onChanged;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => InspectorRow(
    label: label,
    child: Row(
      children: [
        Expanded(
          child: GestureSlider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            enabled: enabled,
            onStart: onDone,
            onChanged: onChanged,
            onEnd: onDone,
          ),
        ),
        NumberField(
          value: value,
          min: min,
          max: max,
          suffix: suffix,
          enabled: enabled,
          onCommit: (v) {
            onDone();
            onChanged(v);
            onDone();
          },
        ),
      ],
    ),
  );
}

class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(label, style: context.ac.text.body)),
      Transform.scale(
        scale: .75,
        child: Switch(value: value, onChanged: onChanged),
      ),
    ],
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AcSpace.s4, bottom: AcSpace.s2),
    child: Row(
      children: [
        Expanded(child: Text(text, style: context.ac.text.titleS)),
        ?trailing,
      ],
    ),
  );
}

class ColourBox extends StatelessWidget {
  const ColourBox(this.fill, {super.key, this.size = 24});

  final ThumbFill fill;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: fill.to == null ? fill.color : null,
      gradient: fill.to == null
          ? null
          : LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [fill.color, fill.to!],
            ),
      borderRadius: BorderRadius.circular(AcRadius.sm),
      border: Border.all(color: context.ac.colors.border),
    ),
  );
}

/// A colour that opens the picker; every change is sent as it is made.
class ColourButton extends StatelessWidget {
  const ColourButton({
    super.key,
    required this.color,
    required this.label,
    required this.onChanged,
    required this.onDone,
  });

  final Color color;
  final String label;
  final ValueChanged<Color> onChanged;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: '$label ${thumbHex(color)}',
    child: InkWell(
      onTap: () async {
        onDone();
        await showDialog<void>(
          context: context,
          barrierColor: Colors.transparent,
          builder: (_) =>
              ColourDialog(title: label, color: color, onChanged: onChanged),
        );
        onDone();
      },
      child: ColourBox(ThumbFill(color)),
    ),
  );
}

class ColourDialog extends StatefulWidget {
  const ColourDialog({
    super.key,
    required this.title,
    required this.color,
    required this.onChanged,
  });

  final String title;
  final Color color;
  final ValueChanged<Color> onChanged;

  @override
  State<ColourDialog> createState() => _ColourDialogState();
}

class _ColourDialogState extends State<ColourDialog> {
  late HSVColor _c = HSVColor.fromColor(widget.color);
  late final _hex = TextEditingController(text: thumbHex(widget.color));
  bool _bad = false;

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _use(HSVColor c, {bool typed = false}) {
    setState(() {
      _c = c;
      _bad = false;
      if (!typed) _hex.text = thumbHex(c.toColor());
    });
    widget.onChanged(c.toColor());
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Widget bar(double v, double max, HSVColor Function(double) to) => SizedBox(
      height: 30,
      child: Slider(
        value: v.clamp(0, max),
        max: max,
        activeColor: to(v).withAlpha(1).toColor(),
        onChanged: (v) => _use(to(v)),
      ),
    );
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 280,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final h in ['#F93209', '#F5AA24', ...backgroundColors])
                    InkWell(
                      key: ValueKey('thumb-colour-$h'),
                      onTap: () => _use(
                        HSVColor.fromColor(parseThumbColor(h)!)
                            .withAlpha(_c.alpha == 0 ? 1 : _c.alpha),
                      ),
                      child: ColourBox(ThumbFill(parseThumbColor(h)!)),
                    ),
                ],
              ),
              const SizedBox(height: AcSpace.s3),
              bar(_c.hue, 360, (v) => _c.withHue(v.clamp(0, 360))),
              bar(_c.saturation, 1, _c.withSaturation),
              bar(_c.value, 1, _c.withValue),
              bar(_c.alpha, 1, _c.withAlpha),
              TextField(
                key: const ValueKey('thumb-colour-hex'),
                controller: _hex,
                decoration: InputDecoration(
                  isDense: true,
                  errorText: _bad ? '#RRGGBB' : null,
                ),
                onChanged: (s) {
                  final c = parseThumbColor(s.trim());
                  if (c == null) {
                    setState(() => _bad = true);
                  } else {
                    _use(HSVColor.fromColor(c), typed: true);
                  }
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.thClose),
        ),
      ],
    );
  }
}

/// One colour or a blend of two.
class FillRows extends StatelessWidget {
  const FillRows({
    super.key,
    required this.label,
    required this.fill,
    required this.onChanged,
    required this.onDone,
    this.trailing,
  });

  final String label;
  final ThumbFill fill;
  final ValueChanged<ThumbFill> onChanged;
  final VoidCallback onDone;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final to = fill.to;
    return Column(
      children: [
        InspectorRow(
          label: label,
          child: Row(
            spacing: AcSpace.s3,
            children: [
              ColourButton(
                color: fill.color,
                label: label,
                onChanged: (c) => onChanged(ThumbFill(c, to, fill.angle)),
                onDone: onDone,
              ),
              if (to != null)
                ColourButton(
                  color: to,
                  label: l.thGradient,
                  onChanged: (c) =>
                      onChanged(ThumbFill(fill.color, c, fill.angle)),
                  onDone: onDone,
                ),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FilterChip(
                    key: ValueKey('thumb-gradient-$label'),
                    label: Text(l.thGradient),
                    selected: to != null,
                    onSelected: (on) {
                      onDone();
                      onChanged(
                        on
                            ? ThumbFill(fill.color, const Color(0xFFF5AA24))
                            : ThumbFill(fill.color),
                      );
                      onDone();
                    },
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
        ),
        if (to != null)
          ValueRow(
            label: l.thAngle,
            value: fill.angle,
            min: -180,
            max: 180,
            suffix: '°',
            onChanged: (v) =>
                onChanged(ThumbFill(fill.color, to, v.roundToDouble())),
            onDone: onDone,
          ),
      ],
    );
  }
}
