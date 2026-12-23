// Text tab of the inspector (F-015, F-074): title content with the
// long-title flag, font and weight.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/design_system/widgets.dart';
import '../../../../core/engine/engine_api.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../application/editor_controller.dart';
import '../../application/font_library.dart';
import '../../application/inspector_ui.dart';
import '../../domain/timeline_model.dart';
import '../inspector/inspector_fields.dart';
import 'font_text.dart';

/// Keeps a title to two lines: further line breaks become spaces.
class TwoLineFormatter extends TextInputFormatter {
  const TwoLineFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue v) {
    final first = v.text.indexOf('\n');
    if (first < 0 || v.text.indexOf('\n', first + 1) < 0) return v;
    // Same length, so the caret stays valid.
    return v.copyWith(
      text:
          v.text.substring(0, first + 1) +
          v.text.substring(first + 1).replaceAll('\n', ' '),
    );
  }
}

class TextTab extends ConsumerStatefulWidget {
  const TextTab({super.key, required this.projectId, required this.clip});

  final String projectId;
  final TimelineClip clip;

  @override
  ConsumerState<TextTab> createState() => _TextTabState();
}

class _TextTabState extends ConsumerState<TextTab> {
  late final _content = TextEditingController(text: _text.content);
  late final FocusNode _focus = FocusNode()..addListener(_onFocus);
  late final EditorController _ctrl;

  /// Content when the field got the focus; restored if it is left blank.
  late String _before = _text.content;

  ClipText get _text => widget.clip.text!;
  bool get _blank => _content.text.trim().isEmpty;

  @override
  void initState() {
    super.initState();
    _ctrl = ref.read(editorControllerProvider(widget.projectId).notifier);
    if (ref.read(inspectorUiProvider(widget.projectId)).focusTextClipId ==
        widget.clip.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _focus.requestFocus();
        _content.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _content.text.length,
        );
        ref.read(inspectorUiProvider(widget.projectId).notifier).textFocused();
      });
    }
  }

  @override
  void didUpdateWidget(TextTab old) {
    super.didUpdateWidget(old);
    // Changes from outside (undo, redo). While typing the field is ahead.
    final content = _text.content;
    if (content == _content.text || _ctrl.isTyping(widget.clip.id)) return;
    if (_focus.hasFocus && _blank) return;
    final caret = _content.selection.extentOffset.clamp(0, content.length);
    _content.value = TextEditingValue(
      text: content,
      selection: TextSelection.collapsed(offset: caret),
    );
  }

  @override
  void dispose() {
    // Removed while focused (selection changed): keep what was typed.
    _focus.removeListener(_onFocus);
    if (_blank) _ctrl.typeText(widget.clip.id, _before);
    _ctrl.settleText();
    _focus.dispose();
    _content.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (_focus.hasFocus) {
      _before = _text.content;
      return;
    }
    if (_blank) {
      _content.text = _before;
      _ctrl.typeText(widget.clip.id, _before);
    }
    _ctrl.settleText();
    if (mounted) setState(() {});
  }

  void _onChanged(String v) {
    if (_blank) {
      _ctrl.holdTyping();
    } else {
      _ctrl.typeText(widget.clip.id, v);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final text = _text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l.titleContent,
          style: t.text.label.copyWith(color: t.colors.text2),
        ),
        const SizedBox(height: AcSpace.s2),
        TextField(
          key: const ValueKey('title-content'),
          controller: _content,
          focusNode: _focus,
          // Karaoke words are timed one by one (caption panel, F-036).
          readOnly: !text.isTitle,
          minLines: 2,
          maxLines: 2,
          style: t.text.body,
          inputFormatters: [
            const TwoLineFormatter(),
            LengthLimitingTextInputFormatter(1000),
          ],
          decoration: InputDecoration(
            isDense: true,
            border: const OutlineInputBorder(),
            errorText: _blank ? l.titleEmpty : null,
          ),
          onChanged: _onChanged,
        ),
        if (text.tooLong)
          Padding(
            key: const ValueKey('title-too-long'),
            padding: const EdgeInsets.only(top: AcSpace.s2),
            child: Text(
              '⇿ ${l.titleTooLong}',
              style: t.text.caption.copyWith(color: t.colors.warning),
            ),
          ),
        const SizedBox(height: AcSpace.s4),
        _FontRows(projectId: widget.projectId, clip: widget.clip),
        // F-074 4b: the font belongs to this title until asked otherwise.
        // One look for all captions (F-036 5); their text is edited in the list.
        if (text.preset == TextPresets.karaoke) ...[
          const SizedBox(height: AcSpace.s4),
          OutlinedButton(
            key: const ValueKey('caption-font-all'),
            onPressed: () => _ctrl.execute({
              'cmd': 'captions.set_look',
              'look': {'font': text.wantedFont.toJson()},
            }),
            child: Text(l.capFontAll, textAlign: TextAlign.center),
          ),
          const SizedBox(height: AcSpace.s2),
          OutlinedButton(
            key: const ValueKey('caption-open-panel'),
            onPressed: () => ref
                .read(inspectorUiProvider(widget.projectId).notifier)
                .showLeft(LeftPanel.captions),
            child: Text(l.capEditInPanel, textAlign: TextAlign.center),
          ),
        ],
        if (text.isTitle &&
            (ref
                    .watch(editorControllerProvider(widget.projectId))
                    .value
                    ?.subclips
                    .isNotEmpty ??
                false))
          Padding(
            padding: const EdgeInsets.only(top: AcSpace.s4),
            child: OutlinedButton(
              key: const ValueKey('title-font-all'),
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                final n = await _ctrl.applyTitleFont(text.wantedFont);
                if (n == null) return;
                messenger.showSnackBar(
                  SnackBar(content: Text(l.titleFontAllDone('$n'))),
                );
              },
              child: Text(l.titleFontAll, textAlign: TextAlign.center),
            ),
          ),
      ],
    );
  }
}

/// Finds [ref] in the loaded font lists. The machine is only scanned when
/// the clip uses one of its fonts.
FontFamilyInfo? watchFontInfo(WidgetRef ref, FontRef font) {
  final list = ref.watch(
    font.isSystem ? systemFontsProvider : bundledFontsProvider,
  );
  for (final f in list.value ?? const <FontFamilyInfo>[]) {
    if (f.matches(font)) return f;
  }
  return null;
}

class _FontRows extends ConsumerWidget {
  const _FontRows({required this.projectId, required this.clip});

  final String projectId;
  final TimelineClip clip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final text = clip.text!;
    final font = text.wantedFont;
    final info = watchFontInfo(ref, font);
    final weights = info?.weights ?? [font.weight];
    final weight = info?.nearestWeight(font.weight) ?? font.weight;
    final caption = t.text.caption.copyWith(color: t.colors.text3);
    final name = t.text.body.copyWith(
      color: text.fontReplaced ? t.colors.text3 : t.colors.text1,
      decoration: text.fontReplaced ? TextDecoration.lineThrough : null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InspectorRow(
          label: l.fontLabel,
          child: InkWell(
            key: const ValueKey('font-field'),
            onTap: () => ref
                .read(inspectorUiProvider(projectId).notifier)
                .openFontPicker(clip.id),
            child: InputDecorator(
              decoration: const InputDecoration(
                isDense: true,
                border: OutlineInputBorder(),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: FontText(
                      font.family,
                      info: info,
                      weight: weight,
                      style: name,
                    ),
                  ),
                  Text(
                    font.isSystem ? l.fontSourceSystem : l.fontSourceApp,
                    style: caption,
                  ),
                  const Icon(Icons.arrow_drop_down, size: 18),
                ],
              ),
            ),
          ),
        ),
        if (text.fontReplaced)
          Padding(
            key: const ValueKey('font-replaced'),
            padding: const EdgeInsets.only(left: 64, bottom: AcSpace.s2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AcSpace.s2,
              children: [
                Text('→ ${text.layout!.font.family}', style: t.text.body),
                AcChip(l.fontReplaced),
                Text(l.fontReplacedNote, style: caption),
              ],
            ),
          ),
        if (info != null && !info.faceFor(weight).supportsVietnamese)
          Padding(
            key: const ValueKey('font-no-vietnamese'),
            padding: const EdgeInsets.only(left: 64, bottom: AcSpace.s2),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AcChip(l.fontNoVietnamese),
            ),
          ),
        InspectorRow(
          label: l.weightLabel,
          child: Tooltip(
            message: weights.length == 1 ? l.fontOneWeight : '',
            child: DropdownButton<int>(
              key: const ValueKey('font-weight'),
              isExpanded: true,
              isDense: true,
              value: weight,
              style: t.text.body.copyWith(color: t.colors.text1),
              items: [
                for (final w in weights)
                  DropdownMenuItem(value: w, child: Text(weightName(l, w))),
              ],
              onChanged: info == null || weights.length == 1
                  ? null
                  : (w) {
                      if (w == null || w == font.weight) return;
                      ref
                          .read(editorControllerProvider(projectId).notifier)
                          .chooseFont(clip.id, info.refFor(w));
                    },
            ),
          ),
        ),
      ],
    );
  }
}
