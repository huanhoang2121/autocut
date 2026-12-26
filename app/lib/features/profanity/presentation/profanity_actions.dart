// Swear word actions shared by the panel, shortcuts and the clip menu
// (F-051..F-054): messages and dialogs.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/inspector_ui.dart';
import '../../editor/presentation/engine_error_text.dart';
import '../application/profanity_controller.dart';

class ProfanityActions {
  ProfanityActions(this.context, this.ref, this.projectId);

  final BuildContext context;
  final WidgetRef ref;
  final String projectId;

  AppLocalizations get _l => AppLocalizations.of(context);
  EditorController get _c =>
      ref.read(editorControllerProvider(projectId).notifier);

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), persist: false));

  void showPanel() => ref
      .read(inspectorUiProvider(projectId).notifier)
      .showLeft(LeftPanel.profanity);

  /// Scans [clipIds], else the marked range, else the whole project. True =
  /// it ran to its end, or the user stopped it.
  Future<bool> scan({List<String>? clipIds}) async {
    final s = ref.read(editorControllerProvider(projectId)).value;
    if (s == null) return false;
    showPanel();
    final scan = ref.read(scanProvider(projectId).notifier);
    if (ref.read(scanProvider(projectId)).job.running) return false;
    try {
      final done = await scan.scan(
        clipIds: clipIds,
        range: clipIds == null ? s.range : null,
      );
      if (!done || !context.mounted) return context.mounted;
      final n = s.timeline
          .pending(ref.read(scanProvider(projectId)).found ?? const [])
          .length;
      _say(n == 0 ? _l.badNone : _l.badFound('$n'));
      return true;
    } on EngineException catch (e) {
      if (context.mounted) _say(engineErrorText(_l, e));
      return false;
    }
  }

  Future<void> apply() async {
    final n = await ref.read(scanProvider(projectId).notifier).apply();
    if (n > 0 && context.mounted) _say(_l.badApplied('$n'));
  }

  void _report(MuteOutcome r) {
    if (!context.mounted) return;
    switch (r) {
      case MuteOutcome.noSpeech:
        _say(_l.muteNoSpeech);
      case MuteOutcome.already:
        _say(_l.muteAlready);
      case MuteOutcome.noClip:
        _say(_l.muteNoClip);
      case MuteOutcome.done || MuteOutcome.failed: // seen, or reported
    }
  }

  Future<void> muteHere() async =>
      _report(await ref.read(muteEditorProvider(projectId)).atPlayhead());

  Future<void> extend(TimelineMute m, {required bool right}) async => _report(
    await ref
        .read(muteEditorProvider(projectId))
        .extend(m.clip, m.region, right: right),
  );

  Future<void> remove(TimelineMute m) =>
      ref.read(muteEditorProvider(projectId)).remove(m.clip, m.region);

  /// Every muted word, but no region of music: those have a panel of their
  /// own (F-055).
  List<JsonMap> get _words => [
    for (final m
        in ref
            .read(editorControllerProvider(projectId))
            .requireValue
            .timeline
            .mutes)
      {'clipId': m.clip.id, 'regionId': m.region.id},
  ];

  Future<void> restyleAll() async {
    final words = _words;
    if (words.isEmpty) return;
    final r = await _c.execute({
      'cmd': 'regions.update',
      'regions': words,
      ...ref.read(muteStyleProvider).toJson(),
    });
    if (r != null && context.mounted) _say(_l.muteRestyled('${r['count']}'));
  }

  Future<void> removeAll(int n) async {
    if (await confirmDialog(
      context,
      _l.muteRemoveAll,
      _l.muteRemoveAllBody('$n'),
      _l.muteRemove,
    )) {
      final words = _words;
      if (words.isEmpty) return;
      await _c.execute({'cmd': 'regions.remove', 'regions': words});
    }
  }

  Future<void> editWords() => showDialog<void>(
    context: context,
    builder: (_) => const WordListDialog(),
  );
}

Future<bool> confirmDialog(
  BuildContext context,
  String title,
  String body,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(width: 400, child: Text(body)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          FilledButton(
            key: const ValueKey('confirm-ok'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// The forbidden words of this machine (F-052).
class WordListDialog extends ConsumerStatefulWidget {
  const WordListDialog({super.key});

  @override
  ConsumerState<WordListDialog> createState() => _WordListDialogState();
}

class _WordListDialogState extends ConsumerState<WordListDialog> {
  final _text = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<bool> _save(List<JsonMap> entries) async {
    final l = AppLocalizations.of(context);
    try {
      await ref.read(wordListProvider.notifier).save(entries);
      if (mounted) setState(() => _error = null);
      return true;
    } on EngineException catch (e) {
      if (mounted) setState(() => _error = engineErrorText(l, e));
      return false;
    }
  }

  Future<void> _add(List<JsonMap> now) async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    if (await _save([
      {'text': text, 'source': 'user'},
      ...now,
    ])) {
      _text.clear();
    }
  }

  Future<void> _reset() async {
    final l = AppLocalizations.of(context);
    if (await confirmDialog(
      context,
      l.badListReset,
      l.badListResetBody,
      l.badListReset,
    )) {
      await ref.read(wordListProvider.notifier).reset();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final list = ref.watch(wordListProvider).value;
    final entries = list == null
        ? const <JsonMap>[]
        : WordListController.entriesOf(list);
    List<JsonMap> changed(int i, JsonMap? to) => [
      for (final (j, e) in entries.indexed)
        if (j != i) e else ?to,
    ];
    return AlertDialog(
      key: const ValueKey('word-list-dialog'),
      title: Text(l.badList),
      content: SizedBox(
        width: 480,
        height: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AcSpace.s3,
          children: [
            Text(
              l.badListHint,
              style: t.text.bodyS.copyWith(color: t.colors.text2),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('word-add-text'),
                    controller: _text,
                    inputFormatters: [LengthLimitingTextInputFormatter(60)],
                    decoration: InputDecoration(
                      labelText: l.badListAdd,
                      errorText: _error,
                      errorMaxLines: 2,
                    ),
                    onSubmitted: (_) => _add(entries),
                  ),
                ),
                AcIconButton(
                  key: const ValueKey('word-add'),
                  icon: Icons.add,
                  tooltip: l.badListAdd,
                  onPressed: () => _add(entries),
                ),
              ],
            ),
            Expanded(
              child: ListView.builder(
                itemCount: entries.length,
                itemBuilder: (context, i) {
                  final e = entries[i];
                  final other = [
                    for (final v in e['variants'] as List? ?? const [])
                      (v as Map)['text'],
                  ].join(', ');
                  final risky = e['risky'] == true;
                  return Row(
                    children: [
                      Checkbox(
                        key: ValueKey('word-on-${e['text']}'),
                        value: e['enabled'] != false,
                        onChanged: (v) =>
                            _save(changed(i, {...e, 'enabled': v})),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${e['text']}', style: t.text.body),
                            if (other.isNotEmpty)
                              Text(
                                l.badListSpellings(other),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.text.caption.copyWith(
                                  color: t.colors.text3,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Tooltip(
                        message: l.badListRiskyHint,
                        child: FilterChip(
                          label: Text(l.badListRisky),
                          selected: risky,
                          onSelected: (v) =>
                              _save(changed(i, {...e, 'risky': v})),
                        ),
                      ),
                      AcIconButton(
                        key: ValueKey('word-delete-${e['text']}'),
                        icon: Icons.close,
                        tooltip: l.actionDelete,
                        onPressed: () => _save(changed(i, null)),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('word-reset'),
          onPressed: _reset,
          child: Text(l.badListReset),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.closeLabel),
        ),
      ],
    );
  }
}
