// "Quy tắc…" (m3-talkshow-auto.md §5): brightness, crop, lengths, limit, word
// lists and names, used for every live on this machine.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/presentation/inspector/inspector_fields.dart';
import '../application/talkshow_settings.dart';
import '../domain/session.dart';

/// True when something was saved.
Future<bool> showTalkshowRules(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      routeSettings: const RouteSettings(name: 'talkshow-rules'),
      builder: (_) => const RulesDialog(),
    ) ??
    false;

/// `Bi Bô, Bi Bo = BiBo` per line; or the number of the line that is wrong.
(List<TalkshowName>, int?) parseNames(String text) {
  final out = <TalkshowName>[];
  for (final (i, line) in text.split('\n').indexed) {
    if (line.trim().isEmpty) continue;
    final parts = line.split('=');
    final heard = [
      for (final h in parts.first.split(','))
        if (h.trim().isNotEmpty) h.trim(),
    ];
    if (parts.length != 2 || heard.isEmpty || parts.last.trim().isEmpty) {
      return (const [], i + 1);
    }
    out.add(TalkshowName(parts.last.trim(), heard));
  }
  return (out, null);
}

String namesText(List<TalkshowName> names) =>
    names.map((n) => '${n.heard.join(', ')} = ${n.right}').join('\n');

class RulesDialog extends ConsumerStatefulWidget {
  const RulesDialog({super.key});

  @override
  ConsumerState<RulesDialog> createState() => _RulesDialogState();
}

class _RulesDialogState extends ConsumerState<RulesDialog> {
  TalkshowRules? _base;
  late TalkshowRules _rules;
  late FrameCrop _crop;
  final Map<String, TextEditingController> _words = {};
  final _names = TextEditingController();
  String? _error;

  @override
  void dispose() {
    for (final c in _words.values) {
      c.dispose();
    }
    _names.dispose();
    super.dispose();
  }

  void _load(TalkshowRules base) {
    if (_base != null) return;
    final s = ref.read(talkshowSettingsProvider);
    _base = base;
    _fill(base.merged(s.ruleChanges), s.crop, s.names);
  }

  void _fill(TalkshowRules rules, FrameCrop crop, List<TalkshowName> names) {
    _rules = rules;
    _crop = crop;
    for (final k in TalkshowRules.lists) {
      (_words[k] ??= TextEditingController()).text = rules.words(k).join('\n');
    }
    _names.text = namesText(names);
  }

  /// Names are the user's own: "defaults" leaves them alone.
  void _reset() => setState(() {
    _error = null;
    final names = _names.text;
    _fill(_base!, const FrameCrop(), const []);
    _names.text = names;
  });

  void _save() {
    final l = AppLocalizations.of(context);
    final (names, bad) = parseNames(_names.text);
    if (bad != null) return setState(() => _error = l.tsRNamesBad(bad));
    var rules = _rules;
    for (final k in TalkshowRules.lists) {
      if (_words[k]!.text != _base!.words(k).join('\n')) {
        rules = rules.putWords(k, _words[k]!.text.split('\n'));
      } else {
        rules = rules.put(k, _base!.json[k]);
      }
    }
    if (rules.minSec > rules.shortSec || rules.shortSec > rules.maxSec) {
      return setState(() => _error = l.tsROrder);
    }
    ref
        .read(talkshowSettingsProvider.notifier)
        .save(
          TalkshowSettings(
            ruleChanges: rules.changesFrom(_base!),
            names: names,
            crop: _crop,
          ),
        );
    Navigator.pop(context, true);
  }

  Widget _row(String label, Widget field) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AcSpace.s2),
    child: Row(
      children: [
        Expanded(child: Text(label, style: context.ac.text.bodyS)),
        const SizedBox(width: AcSpace.s4),
        field,
      ],
    ),
  );

  Widget _number(
    String key,
    double value, {
    required double min,
    required double max,
    int digits = 0,
  }) => NumberField(
    key: ValueKey('rule-$key'),
    value: value,
    text: formatDecimal(context, value, digits),
    min: min,
    max: max,
    step: digits == 0 ? 1 : 0.1,
    onCommit: (v) => setState(() {
      _error = null;
      _rules = _rules.put(key, digits == 0 ? v.round() : v);
    }),
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: AcSpace.s5, bottom: AcSpace.s2),
    child: Text(text, style: context.ac.text.titleS),
  );

  Widget _lines(String key, TextEditingController c) => TextField(
    key: ValueKey('rule-$key'),
    controller: c,
    minLines: 2,
    maxLines: 6,
    style: context.ac.text.bodyS,
  );

  Widget _form(AppLocalizations l) {
    final t = context.ac;
    final note = t.text.caption.copyWith(color: t.colors.text3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.tsRulesNote, style: note),
        SwitchListTile(
          key: const ValueKey('rule-useBrightness'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(l.tsRBrightness, style: t.text.bodyS),
          value: _rules.useBrightness,
          onChanged: (v) =>
              setState(() => _rules = _rules.put('useBrightness', v)),
        ),
        if (_rules.useBrightness)
          _row(
            l.tsRDark,
            _number('darkBelow', _rules.darkBelow, min: 1, max: 255),
          ),
        _row(l.tsRMin, _number('minSec', _rules.minSec, min: 1, max: 600)),
        _row(
          l.tsRShort,
          _number('shortSec', _rules.shortSec, min: 1, max: 600),
        ),
        _row(l.tsRMax, _number('maxSec', _rules.maxSec, min: 10, max: 3600)),
        _row(
          l.tsRHead,
          _number('headPadSec', _rules.headPadSec, min: 0, max: 5, digits: 1),
        ),
        _row(
          l.tsRTail,
          _number('tailPadSec', _rules.tailPadSec, min: 0, max: 5, digits: 1),
        ),
        SwitchListTile(
          key: const ValueKey('rule-limit'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(l.tsRLimit, style: t.text.bodyS),
          value: _rules.maxSelected != null,
          onChanged: (v) =>
              setState(() => _rules = _rules.put('maxSelected', v ? 15 : null)),
        ),
        if (_rules.maxSelected case final n?)
          _row(
            l.tsRLimitN,
            _number('maxSelected', n.toDouble(), min: 1, max: 200),
          ),
        _heading(l.tsRCrop),
        SwitchListTile(
          key: const ValueKey('rule-crop'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(l.tsRCropAuto, style: t.text.bodyS),
          value: _crop.automatic,
          onChanged: (v) => setState(() {
            // 8.99–91.01 %: the 2796×1290 screens of the team's phones.
            _crop = v
                ? const FrameCrop()
                : const FrameCrop(left: 0.0899, right: 0.9101);
          }),
        ),
        if (!_crop.automatic)
          _row(
            l.tsRCropHand,
            Row(
              children: [
                NumberField(
                  key: const ValueKey('rule-crop-left'),
                  value: _crop.left! * 100,
                  text: formatDecimal(context, _crop.left! * 100, 2),
                  min: 0,
                  max: _crop.right! * 100 - 5,
                  onCommit: (v) => setState(
                    () => _crop = FrameCrop(left: v / 100, right: _crop.right),
                  ),
                ),
                const SizedBox(width: AcSpace.s2),
                NumberField(
                  key: const ValueKey('rule-crop-right'),
                  value: _crop.right! * 100,
                  text: formatDecimal(context, _crop.right! * 100, 2),
                  min: _crop.left! * 100 + 5,
                  max: 100,
                  onCommit: (v) => setState(
                    () => _crop = FrameCrop(left: _crop.left, right: v / 100),
                  ),
                ),
              ],
            ),
          ),
        _heading(l.tsRNames),
        Text(l.tsRNamesNote, style: note),
        const SizedBox(height: AcSpace.s2),
        _lines('names', _names),
        _heading(l.tsRWords),
        Text(l.tsRWordsNote, style: note),
        for (final (key, label) in [
          ('questionStrong', l.tsWStrong),
          ('questionWeak', l.tsWWeak),
          ('leadIn', l.tsWLead),
          ('trailing', l.tsWTrail),
          ('answerEnd', l.tsWAnswerEnd),
          ('songAnswer', l.tsWSong),
          ('dropAuto', l.tsWDrop),
          ('suggestDrop', l.tsWSuggest),
          ('phoneCall', l.tsWPhone),
          ('talkEnd', l.tsWEnd),
          ('longDrop', l.tsWLong),
        ]) ...[
          const SizedBox(height: AcSpace.s4),
          Text(label, style: t.text.label),
          const SizedBox(height: AcSpace.s2),
          _lines(key, _words[key]!),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final base = ref.watch(defaultRulesProvider);
    if (base.value case final b?) _load(b);
    return AlertDialog(
      title: Text(l.tsRulesTitle),
      content: SizedBox(
        width: 520,
        child: _base != null
            ? SingleChildScrollView(child: _form(l))
            : base.hasError
            ? AcNoteBox(l.tsNeedUpdate, color: t.colors.warning)
            : const LinearProgressIndicator(),
      ),
      actions: [
        if (_error case final e?)
          Text(e, style: t.text.caption.copyWith(color: t.colors.danger)),
        TextButton(
          key: const ValueKey('rules-reset'),
          onPressed: _base == null ? null : _reset,
          child: Text(l.tsRReset),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const ValueKey('rules-save'),
          onPressed: _base == null
              ? null
              : () {
                  // A number being typed counts.
                  FocusManager.instance.primaryFocus?.unfocus();
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _save();
                  });
                  WidgetsBinding.instance.scheduleFrame();
                },
          child: Text(l.tsRSave),
        ),
      ],
    );
  }
}
