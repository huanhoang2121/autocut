// Dialogs of the review: running the rules again (C8), making the projects
// and what came of it (B1, B2).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../application/review_controller.dart';
import '../application/talkshow_controller.dart';
import '../domain/review.dart';
import '../domain/times.dart';
import 'rules_dialog.dart';
import 'talkshow_text.dart';

/// Keep (true) or replace (false) what was changed by hand; null = do not
/// run.
Future<bool?> askRerun(BuildContext context, String id) => showDialog<bool>(
  context: context,
  routeSettings: const RouteSettings(name: 'talkshow-rerun'),
  builder: (_) => _RerunDialog(id),
);

class _RerunDialog extends ConsumerStatefulWidget {
  const _RerunDialog(this.id);

  final String id;

  @override
  ConsumerState<_RerunDialog> createState() => _RerunDialogState();
}

class _RerunDialogState extends ConsumerState<_RerunDialog> {
  bool _keep = true;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final edited = ref.watch(
      reviewControllerProvider(widget.id).select((s) => s.review.editedCount),
    );
    return AlertDialog(
      title: Text(l.tsRerunTitle),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.tsRerunBody, style: t.text.bodyS),
            TextButton(
              key: const ValueKey('rerun-rules'),
              onPressed: () => showTalkshowRules(context),
              child: Text(l.tsRules),
            ),
            const SizedBox(height: AcSpace.s3),
            Text(l.tsRerunEdited(edited), style: t.text.label),
            RadioGroup<bool>(
              groupValue: _keep,
              onChanged: (v) => setState(() => _keep = v!),
              child: Column(
                children: [
                  RadioListTile<bool>(
                    key: const ValueKey('rerun-keep'),
                    value: true,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.tsRerunKeep, style: t.text.bodyS),
                  ),
                  RadioListTile<bool>(
                    key: const ValueKey('rerun-replace'),
                    value: false,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.tsRerunReplace, style: t.text.bodyS),
                  ),
                ],
              ),
            ),
            Text(
              l.tsRerunManual,
              style: t.text.caption.copyWith(color: t.colors.text3),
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
          key: const ValueKey('rerun-do'),
          autofocus: true,
          onPressed: () => Navigator.pop(context, _keep),
          child: Text(l.tsRerunDo),
        ),
      ],
    );
  }
}

/// True = the user wants to see the flagged proposals that were not opened.
Future<bool> showCreateProjects(BuildContext context, String id) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      routeSettings: const RouteSettings(name: 'talkshow-create'),
      builder: (_) => CreateDialog(id),
    ) ??
    false;

class CreateDialog extends ConsumerStatefulWidget {
  const CreateDialog(this.id, {super.key});

  final String id;

  @override
  ConsumerState<CreateDialog> createState() => _CreateDialogState();
}

class _CreateDialogState extends ConsumerState<CreateDialog> {
  late bool _highlight;
  late bool _long;
  bool _busy = false;
  ({String highlight, String long})? _names;
  BuildResult? _result;

  Review get _review => ref.read(reviewControllerProvider(widget.id)).review;

  @override
  void initState() {
    super.initState();
    final n = _review.selected.length;
    _highlight = n > 0 && n <= maxHighlights;
    _long = _review.longRanges.isNotEmpty;
    _readNames();
  }

  Future<void> _readNames() async {
    try {
      final n = await ref
          .read(talkshowControllerProvider.notifier)
          .projectNames(widget.id);
      if (mounted) setState(() => _names = n);
    } on EngineException {
      // The names are settled again when the projects are made.
    }
  }

  Future<void> _make() async {
    setState(() => _busy = true);
    if (_highlight) {
      await ref.read(reviewControllerProvider(widget.id).notifier).fillTitles();
    }
    if (!mounted) return;
    final r = await ref
        .read(talkshowControllerProvider.notifier)
        .makeProjects(widget.id, highlight: _highlight, long: _long);
    if (mounted) {
      setState(() {
        _busy = false;
        _result = r;
      });
    }
  }

  void _go(String route) {
    // The router outlives this dialog.
    final router = GoRouter.of(context);
    Navigator.pop(context, false);
    router.go(route);
  }

  @override
  Widget build(BuildContext context) {
    // The title field may still be typing when the dialog opens.
    ref.watch(reviewControllerProvider(widget.id));
    return switch (_result) {
      final r? => _summary(r),
      null => _question(),
    };
  }

  Widget _option({
    required Key key,
    required bool value,
    required String title,
    required String note,
    required ValueChanged<bool>? onChanged,
  }) => CheckboxListTile(
    key: key,
    value: value,
    onChanged: onChanged == null ? null : (v) => onChanged(v ?? false),
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    title: Text(title, style: context.ac.text.label),
    subtitle: Text(
      note,
      style: context.ac.text.caption.copyWith(color: context.ac.colors.text2),
    ),
  );

  Widget _line(IconData icon, Color color, String text, [Widget? action]) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: AcSpace.s2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: AcSpace.s3),
            Expanded(child: Text(text, style: context.ac.text.bodyS)),
            ?action,
          ],
        ),
      );

  Widget _question() {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final review = _review;
    final label = ref.watch(talkshowControllerProvider).labelOf(widget.id);
    final wanted = (
      highlight: '${label}Talkshow',
      long: '${label}Talkshow_Full',
    );
    final names = _names ?? wanted;
    final n = review.selected.length;
    final longRanges = review.longRanges;
    final unseen = review.unseenFlagged.length;
    final untitled = review.selected.where((c) => c.manual && c.noTitle).length;
    final count = (_highlight ? 1 : 0) + (_long ? 1 : 0);

    return AlertDialog(
      title: Text(l.tsCreateTitle(label)),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _option(
                key: const ValueKey('create-highlight'),
                value: _highlight,
                title: l.tsCreateHl(names.highlight),
                note: n == 0
                    ? l.tsCreateNoHl
                    : n > maxHighlights
                    ? l.tsCreateMany(maxHighlights)
                    : l.tsCreateHlNote(n, lengthText(review.selectedFl)),
                onChanged: _busy || n == 0 || n > maxHighlights
                    ? null
                    : (v) => setState(() => _highlight = v),
              ),
              _option(
                key: const ValueKey('create-long'),
                value: _long,
                title: l.tsCreateLong(names.long),
                note: longRanges.isEmpty
                    ? l.tsCreateNoLong
                    : l.tsCreateLongNote(
                        hmsText(review.talk!.startFl),
                        hmsText(review.talk!.endFl),
                        lengthText(review.longFl),
                      ),
                onChanged: _busy || longRanges.isEmpty
                    ? null
                    : (v) => setState(() => _long = v),
              ),
              const Divider(),
              if (_highlight && unseen > 0)
                _line(
                  Icons.warning_amber_rounded,
                  t.colors.warning,
                  l.tsCreateUnseen(unseen),
                  TextButton(
                    key: const ValueKey('create-see'),
                    onPressed: _busy
                        ? null
                        : () => Navigator.pop(context, true),
                    child: Text(l.tsCreateSee),
                  ),
                ),
              if (_highlight && names.highlight != wanted.highlight)
                _line(
                  Icons.info_outline,
                  t.colors.info,
                  l.tsCreateTaken(wanted.highlight, names.highlight),
                ),
              if (_long && names.long != wanted.long)
                _line(
                  Icons.info_outline,
                  t.colors.info,
                  l.tsCreateTaken(wanted.long, names.long),
                ),
              if (_highlight && untitled > 0)
                _line(
                  Icons.info_outline,
                  t.colors.info,
                  l.tsCreateUntitled(untitled),
                ),
              _line(Icons.check, t.colors.success, l.tsCreateCopy),
              if (_highlight)
                _line(Icons.info_outline, t.colors.info, l.tsCreateScan),
              if (_busy) ...[
                const SizedBox(height: AcSpace.s3),
                const LinearProgressIndicator(),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const ValueKey('create-do'),
          autofocus: true,
          onPressed: _busy || count == 0 ? null : _make,
          child: Text(_busy ? l.tsCreating : l.tsCreateDo(count)),
        ),
      ],
    );
  }

  Widget _summary(BuildResult r) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final made = [?r.highlight, ?r.long];
    return AlertDialog(
      title: Text(
        made.isEmpty
            ? l.tsCreateTitle(
                ref.watch(talkshowControllerProvider).labelOf(widget.id),
              )
            : l.tsDone(made.length),
      ),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (r.highlight case final p?)
              _line(Icons.check, t.colors.success, l.tsDoneHl(p.name, r.clips)),
            if (r.long case final p?)
              _line(
                Icons.check,
                t.colors.success,
                l.tsDoneLong(p.name, lengthText(_review.longFl)),
              ),
            for (final (wanted, name) in r.renamed)
              _line(
                Icons.info_outline,
                t.colors.info,
                l.tsDoneRenamed(wanted, name),
              ),
            if (r.untitled.isNotEmpty)
              _line(
                Icons.title,
                t.colors.warning,
                l.tsDoneUntitled(r.untitled.join(', ')),
              ),
            if (r.error case final e?)
              _line(
                Icons.error_outline,
                t.colors.danger,
                l.tsCreateError(talkshowError(l, e)),
              ),
            if (r.highlight != null)
              _line(Icons.info_outline, t.colors.info, l.tsCreateScan),
          ],
        ),
      ),
      actions: [
        if (made.isEmpty)
          TextButton(
            onPressed: () => setState(() => _result = null),
            child: Text(l.tsRetry),
          )
        else
          TextButton(
            key: const ValueKey('done-back'),
            onPressed: () => _go(AppRoutes.talkshow),
            child: Text(l.tsDoneBack),
          ),
        if (r.highlight ?? r.long case final p?)
          FilledButton(
            key: const ValueKey('done-open'),
            autofocus: true,
            onPressed: () => _go(AppRoutes.editor(p.folder)),
            child: Text(r.highlight == null ? l.tsOpenLong : l.tsOpenHighlight),
          )
        else
          FilledButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.closeLabel),
          ),
      ],
    );
  }
}
