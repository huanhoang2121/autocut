// Caption actions shared by the panel, shortcuts, the clip menu and Autocut
// (F-036): dialogs, files and messages.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/platform/media_picker.dart';
import '../../../core/platform/system_shell.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/inspector_ui.dart';
import '../../editor/presentation/engine_error_text.dart';
import '../../export/application/export_controller.dart';
import '../application/captions_controller.dart';

/// Why recognition cannot run here; null when it can.
String? asrProblem(AppLocalizations l, AsrInfo? info) =>
    info == null || info.available
    ? null
    : info.unsupported
    ? l.capUnsupported
    : l.capModelMissing(info.reason);

class CaptionActions {
  CaptionActions(this.context, this.ref, this.projectId);

  final BuildContext context;
  final WidgetRef ref;
  final String projectId;

  AppLocalizations get _l => AppLocalizations.of(context);
  EditorController get _c =>
      ref.read(editorControllerProvider(projectId).notifier);
  EditorState? get _s => ref.read(editorControllerProvider(projectId)).value;

  void _say(String text, {SnackBarAction? action, int seconds = 5}) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(text),
            action: action,
            persist: false,
            duration: Duration(seconds: seconds),
          ),
        );

  /// Dialog "Phụ đề tự động"; [clipIds] preselects those clips.
  Future<void> generate({List<String>? clipIds}) async {
    final s = _s;
    if (s == null) return;
    if (ref.read(captionJobProvider(projectId)).running) {
      showPanel();
      return;
    }
    final o = await showDialog<_Options>(
      context: context,
      builder: (_) => _GenerateDialog(state: s, clipIds: clipIds),
    );
    if (o == null || !context.mounted) return;
    ref.read(phraseWordsProvider.notifier).set(o.words);
    showPanel();
    await run(clipIds: o.clipIds, range: o.range, keepEdited: o.keepEdited);
  }

  void showPanel() => ref
      .read(inspectorUiProvider(projectId).notifier)
      .showLeft(LeftPanel.captions);

  /// Recognises and reports. [subclipId]: offer the question heard as the
  /// title of that child clip while it has none.
  Future<void> run({
    List<String>? clipIds,
    (int, int)? range,
    bool keepEdited = true,
    String? subclipId,
  }) async {
    final CaptionResult? r;
    try {
      r = await ref
          .read(captionJobProvider(projectId).notifier)
          .generate(clipIds: clipIds, range: range, keepEdited: keepEdited);
    } on EngineException catch (e) {
      if (context.mounted) _say(engineErrorText(_l, e), seconds: 8);
      return;
    }
    if (r == null || !context.mounted) return;
    if (r.noSpeech) {
      _say(_l.capNoSpeech);
      return;
    }
    final text = [
      _l.capDone('${r.count}'),
      if (r.stale > 0) _l.capStale('${r.stale}'),
    ].join(' ');
    final question = r.question;
    final clip = _s?.subclipById(subclipId);
    if (clip != null && clip.titleClipId == null && question.isNotEmpty) {
      _say(
        '$text ${_l.capQuestion(question)}',
        seconds: 15,
        action: SnackBarAction(
          label: _l.capUseAsTitle,
          onPressed: () => _c.autocut(subclipId: clip.id, title: question),
        ),
      );
      return;
    }
    _say(text);
  }

  Future<void> add() async {
    final s = _s;
    if (s == null) return;
    final r = await _c.execute({
      'cmd': 'captions.add',
      'text': _l.capNewText,
      'startFl': s.playheadFl,
    });
    if (r?['clipId'] case final String id) _c.select({id});
  }

  Future<void> clear() async {
    final n = _s?.timeline.captions.length ?? 0;
    final ok = await _confirm(
      _l.capClear,
      _l.capClearBody('$n'),
      _l.actionDelete,
      key: 'captions-clear-ok',
    );
    if (ok) await _c.execute({'cmd': 'captions.clear'});
  }

  Future<bool> _confirm(
    String title,
    String body,
    String action, {
    required String key,
  }) async =>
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
              key: ValueKey(key),
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> importSrt() async {
    final l = _l;
    final files = await ref.read(mediaPickerProvider).pick(MediaSource.files);
    if (files.isEmpty || !context.mounted) return;
    final String srt;
    try {
      srt = utf8.decode(File(files.first).readAsBytesSync());
    } on Object {
      // Not UTF-8, or not readable: nothing was changed.
      if (context.mounted) _say(l.capSrtBad);
      return;
    }
    if (!context.mounted) return;
    final now = _s?.timeline.captions.length ?? 0;
    if (now > 0 &&
        !await _confirm(
          l.capImport,
          l.capImportReplace('$now'),
          l.capReplaceDo,
          key: 'captions-import-ok',
        )) {
      return;
    }
    final r = await _c.execute({'cmd': 'captions.import_srt', 'srt': srt});
    if (r == null || !context.mounted) return;
    final bad = r['errorLines'] as List? ?? const [];
    _say(
      bad.isEmpty
          ? l.capImported('${r['count']}')
          : l.capImportedSkipped(
              '${r['count']}',
              '${bad.length}',
              bad.take(5).join(', ') + (bad.length > 5 ? '…' : ''),
            ),
      seconds: 8,
    );
  }

  Future<void> exportSrt() async {
    final l = _l;
    final s = _s;
    if (s == null) return;
    await _c.settleText();
    final shell = ref.read(systemShellProvider);
    final dir = await shell.pickFolder(
      initial: shell.defaultExportFolder(),
      title: l.capExport,
    );
    if (dir == null) return;
    String note;
    try {
      final r = await _c.engine.getJson(_c.handle, 'captions.srt');
      final path = uniqueExportPath(
        dir,
        sanitizeExportStem(s.name),
        extension: '.srt',
      );
      File(path).writeAsStringSync(r['srt']! as String, flush: true);
      note = l.capExported(p.basename(path));
    } on FileSystemException catch (e) {
      note = l.actionFailed(e.osError?.message ?? e.message);
    } on EngineException catch (e) {
      note = engineErrorText(l, e);
    }
    if (context.mounted) _say(note);
  }

  Future<void> replace() async {
    final r = await showDialog<JsonMap>(
      context: context,
      builder: (_) => const _ReplaceDialog(),
    );
    if (r == null) return;
    final done = await _c.execute({'cmd': 'captions.replace', ...r});
    if (done == null || !context.mounted) return;
    _say(_l.capReplaced('${done['replaced']}', '${done['captions']}'));
  }

  /// Start and end of one caption, typed.
  Future<void> editTimes(String clipId) async {
    final c = _s?.timeline.clipById(clipId);
    if (c == null) return;
    final r = await showDialog<(int, int)>(
      context: context,
      builder: (_) => _TimesDialog(startFl: c.startFl, endFl: c.endFl),
    );
    if (r == null || r == (c.startFl, c.endFl)) return;
    await _c.execute({
      'cmd': 'captions.update',
      'clipId': clipId,
      'startFl': r.$1,
      'endFl': r.$2,
    });
  }
}

class _Options {
  const _Options(this.clipIds, this.range, this.words, this.keepEdited);
  final List<String>? clipIds;
  final (int, int)? range;
  final int words;
  final bool keepEdited;
}

enum _Scope { clips, range, all }

class _GenerateDialog extends ConsumerStatefulWidget {
  const _GenerateDialog({required this.state, this.clipIds});

  final EditorState state;
  final List<String>? clipIds;

  @override
  ConsumerState<_GenerateDialog> createState() => _GenerateDialogState();
}

class _GenerateDialogState extends ConsumerState<_GenerateDialog> {
  late final List<String> _clips = [
    for (final id in widget.clipIds ?? widget.state.selection)
      if (widget.state.timeline.clipById(id) case final c?
          // Music has no speech; only when asked for (F-018 2).
          when c.hasAudio && (widget.clipIds != null || !c.isMusic))
        id,
  ];
  late final (int, int)? _range =
      widget.state.range ??
      switch (widget.state.subclip) {
        final c? => (c.startFl, c.endFl),
        null => null,
      };
  late _Scope _scope = _clips.isNotEmpty
      ? _Scope.clips
      : _range != null
      ? _Scope.range
      : _Scope.all;
  late int _words = ref.read(phraseWordsProvider);
  bool _keep = true;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final info = ref.watch(asrInfoProvider).value;
    final problem = asrProblem(l, info);
    final clips = _scope == _Scope.clips ? _clips : null;
    final range = _scope == _Scope.range ? _range : null;
    final old = widget.state.timeline.captionsIn(clipIds: clips, range: range);
    final edited = old.where((c) => c.captionEdited).length;
    final label = t.text.label.copyWith(color: t.colors.text2);
    Widget scope(_Scope v, String text) => RadioListTile<_Scope>(
      key: ValueKey('captions-scope-${v.name}'),
      value: v,
      title: Text(text, style: t.text.body),
      dense: true,
      contentPadding: EdgeInsets.zero,
    );
    return AlertDialog(
      key: const ValueKey('captions-dialog'),
      title: Text(l.capAuto),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l.capIntro,
                style: t.text.bodyS.copyWith(color: t.colors.text2),
              ),
              const SizedBox(height: AcSpace.s4),
              Text(l.capScope, style: label),
              RadioGroup<_Scope>(
                groupValue: _scope,
                onChanged: (v) => setState(() => _scope = v ?? _scope),
                child: Column(
                  children: [
                    if (_clips.isNotEmpty)
                      scope(_Scope.clips, l.capScopeClips('${_clips.length}')),
                    if (_range != null) scope(_Scope.range, l.capScopeRange),
                    scope(_Scope.all, l.capScopeAll),
                  ],
                ),
              ),
              const SizedBox(height: AcSpace.s3),
              Text(l.capWords, style: label),
              const SizedBox(height: AcSpace.s2),
              SegmentedButton<int>(
                key: const ValueKey('captions-words'),
                segments: [
                  for (var n = 1; n <= maxPhraseWords; n++)
                    ButtonSegment(value: n, label: Text('$n')),
                ],
                selected: {_words},
                onSelectionChanged: (v) => setState(() => _words = v.single),
              ),
              if (old.isNotEmpty) ...[
                const SizedBox(height: AcSpace.s4),
                Text(
                  l.capWillReplace('${old.length}'),
                  key: const ValueKey('captions-will-replace'),
                  style: t.text.bodyS.copyWith(color: t.colors.warning),
                ),
                if (edited > 0)
                  CheckboxListTile(
                    key: const ValueKey('captions-keep-edited'),
                    value: _keep,
                    onChanged: (v) => setState(() => _keep = v ?? true),
                    title: Text(l.capKeepEdited('$edited'), style: t.text.body),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
              ],
              if (problem != null) ...[
                const SizedBox(height: AcSpace.s4),
                Text(
                  problem,
                  key: const ValueKey('captions-problem'),
                  style: t.text.bodyS.copyWith(color: t.colors.danger),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const ValueKey('captions-do'),
          onPressed: info == null || problem != null
              ? null
              : () => Navigator.pop(
                  context,
                  _Options(clips, range, _words, _keep),
                ),
          child: Text(old.isEmpty ? l.capCreate : l.capReplaceDo),
        ),
      ],
    );
  }
}

class _ReplaceDialog extends StatefulWidget {
  const _ReplaceDialog();

  @override
  State<_ReplaceDialog> createState() => _ReplaceDialogState();
}

class _ReplaceDialogState extends State<_ReplaceDialog> {
  final _find = TextEditingController();
  final _with = TextEditingController();
  bool _case = false;
  bool _accents = false;

  @override
  void dispose() {
    _find.dispose();
    _with.dispose();
    super.dispose();
  }

  void _done() {
    if (_find.text.trim().isEmpty) return;
    Navigator.pop(context, <String, Object?>{
      'find': _find.text.trim(),
      'replace': _with.text.trim(),
      'matchCase': _case,
      'ignoreAccents': _accents,
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    Widget check(String key, String text, bool v, ValueChanged<bool> set) =>
        CheckboxListTile(
          key: ValueKey(key),
          value: v,
          onChanged: (x) => setState(() => set(x ?? false)),
          title: Text(text, style: t.text.body),
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
        );
    return AlertDialog(
      title: Text(l.capFindReplace),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const ValueKey('captions-find'),
              controller: _find,
              autofocus: true,
              decoration: InputDecoration(labelText: l.capFind),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AcSpace.s3),
            TextField(
              key: const ValueKey('captions-with'),
              controller: _with,
              decoration: InputDecoration(labelText: l.capReplaceWith),
              onSubmitted: (_) => _done(),
            ),
            check('captions-case', l.capMatchCase, _case, (v) => _case = v),
            check(
              'captions-accents',
              l.capIgnoreAccents,
              _accents,
              (v) => _accents = v,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const ValueKey('captions-replace-ok'),
          onPressed: _find.text.trim().isEmpty ? null : _done,
          child: Text(l.capReplaceAll),
        ),
      ],
    );
  }
}

/// `m:ss.mmm` (or `h:mm:ss.mmm`).
String captionTime(int fl) {
  final ms = (Flicks.toSeconds(fl) * 1000).round();
  final h = ms ~/ 3600000, m = ms ~/ 60000 % 60, s = ms ~/ 1000 % 60;
  final tail = '${'$s'.padLeft(2, '0')}.${'${ms % 1000}'.padLeft(3, '0')}';
  return h > 0 ? '$h:${'$m'.padLeft(2, '0')}:$tail' : '$m:$tail';
}

/// Reverse of [captionTime]; plain seconds work too. Null = not a time.
int? parseCaptionTime(String text) {
  final parts = text.trim().replaceAll(',', '.').split(':');
  if (parts.length > 3) return null;
  var total = 0.0;
  for (final (i, x) in parts.indexed) {
    final v = i == parts.length - 1 ? double.tryParse(x) : int.tryParse(x);
    if (v == null || !v.isFinite || v < 0 || (i > 0 && v >= 60)) return null;
    total = total * 60 + v;
  }
  return (total * Flicks.perSecond).round();
}

class _TimesDialog extends StatefulWidget {
  const _TimesDialog({required this.startFl, required this.endFl});

  final int startFl;
  final int endFl;

  @override
  State<_TimesDialog> createState() => _TimesDialogState();
}

class _TimesDialogState extends State<_TimesDialog> {
  late final _start = TextEditingController(text: captionTime(widget.startFl));
  late final _end = TextEditingController(text: captionTime(widget.endFl));

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  (int, int)? get _value {
    // An untouched field keeps its exact value.
    int? read(TextEditingController c, int old) =>
        c.text.trim() == captionTime(old) ? old : parseCaptionTime(c.text);
    final a = read(_start, widget.startFl), b = read(_end, widget.endFl);
    return a == null || b == null || b <= a ? null : (a, b);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final v = _value;
    Widget field(String key, String label, TextEditingController c) => Expanded(
      child: TextField(
        key: ValueKey(key),
        controller: c,
        decoration: InputDecoration(labelText: label),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) {
          if (_value case final v?) Navigator.pop(context, v);
        },
      ),
    );
    return AlertDialog(
      title: Text(l.capEditTimes),
      content: SizedBox(
        width: 360,
        child: Row(
          spacing: AcSpace.s4,
          children: [
            field('caption-start', l.capStart, _start),
            field('caption-end', l.capEnd, _end),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const ValueKey('caption-times-ok'),
          onPressed: v == null ? null : () => Navigator.pop(context, v),
          child: const Text('OK'),
        ),
      ],
    );
  }
}

/// Stored transcripts: size and "clear all" (settings, caption panel).
class TranscriptCacheTile extends ConsumerWidget {
  const TranscriptCacheTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final info = ref.watch(asrInfoProvider).value;
    final mb = (info?.cacheBytes ?? 0) / 1e6;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.capCache(mb.toStringAsFixed(mb < 10 ? 2 : 0)),
                key: const ValueKey('transcript-size'),
                style: t.text.body,
              ),
              Text(
                l.capCacheHint,
                style: t.text.caption.copyWith(color: t.colors.text3),
              ),
            ],
          ),
        ),
        TextButton(
          key: const ValueKey('transcript-clear'),
          onPressed: (info?.cacheBytes ?? 0) == 0
              ? null
              : () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: Text(l.capCacheClear),
                      content: SizedBox(
                        width: 400,
                        child: Text(l.capCacheClearBody),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(l.cancel),
                        ),
                        FilledButton(
                          key: const ValueKey('transcript-clear-ok'),
                          onPressed: () => Navigator.pop(context, true),
                          child: Text(l.actionDelete),
                        ),
                      ],
                    ),
                  );
                  if (ok != true) return;
                  final engine = await ref.read(engineProvider.future);
                  await engine.asrInfo(clearCache: true);
                  ref.invalidate(asrInfoProvider);
                },
          child: Text(l.capCacheClear),
        ),
      ],
    );
  }
}

Future<void> showTranscriptCache(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.capCacheTitle),
      content: const SizedBox(width: 440, child: TranscriptCacheTile()),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.closeLabel),
        ),
      ],
    );
  },
);
