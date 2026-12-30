// Child-clip actions shared by shortcuts, panels and the phone toolbar
// (F-074): what they work on, their dialogs and their messages.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/engine/engine_api.dart';
import '../../../../core/router/app_router.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../captions/application/captions_controller.dart';
import '../../../captions/presentation/caption_actions.dart';
import '../../../projects/application/projects_controller.dart';
import '../../../talkshow/application/shared_mutes.dart';
import '../../../talkshow/application/talkshow_controller.dart';
import '../../application/editor_controller.dart';
import '../engine_error_text.dart';
import '../text/text_tab.dart' show TwoLineFormatter;
import 'subclip_widgets.dart';

class SubclipActions {
  SubclipActions(this.context, this.ref, this.projectId);

  final BuildContext context;
  final WidgetRef ref;
  final String projectId;

  AppLocalizations get _l => AppLocalizations.of(context);
  EditorController get _c =>
      ref.read(editorControllerProvider(projectId).notifier);
  EditorState? get _s => ref.read(editorControllerProvider(projectId)).value;

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  (int, int)? _range() {
    final target = _s?.target;
    if (target?.range == null) {
      _say(
        target?.notAdjacent ?? false
            ? _l.subclipNotAdjacent
            : _l.subclipNeedRange,
      );
    }
    return target?.range;
  }

  Future<void> create() async {
    final r = _range();
    if (r != null) await _c.createSubclip(r);
  }

  /// Cuts the long talkshow in two at the playhead.
  Future<void> splitPart() {
    final live = ref.read(liveOfProjectProvider(projectId));
    return _c.splitPart(
      liveDate: ref.read(talkshowControllerProvider)[live ?? '']?.date.code,
    );
  }

  /// On the selected child clip, else on the marked range.
  Future<void> autocut() async {
    final s = _s;
    if (s == null) return;
    final clip = (s.subclip?.part ?? false) ? null : s.subclip;
    final range = clip != null ? (clip.startFl, clip.endFl) : _range();
    if (range == null) return;
    final old = s.timeline.clipById(clip?.titleClipId ?? '')?.text?.content;
    final before = old ?? clip?.title ?? '';

    if (s.aspect != ProjectAspect.portrait) {
      final r = await showDialog<_AutocutChoice>(
        context: context,
        builder: (_) => _AutocutDialog(
          title: before,
          newProjectName: '${s.name} Highlight',
        ),
      );
      if (r != null) await _inNewProject(range, r.title);
      return;
    }
    final choice = await showDialog<_AutocutChoice>(
      context: context,
      builder: (_) => _AutocutDialog(
        title: before,
        hasCaptions: s.timeline.captionsIn(range: range).isNotEmpty,
      ),
    );
    if (choice == null || !context.mounted) return;
    final title = choice.title;
    final id = await _c.autocut(
      subclipId: clip?.id,
      range: range,
      title: title,
      keepText: title == before,
    );
    if (id == null || !context.mounted) return;
    final now = _s;
    final done = now?.subclipById(id);
    if (now == null || done == null) return;
    _say(
      [
        _l.autocutDone(done.code),
        for (final f in now.flagsOf(done)) subclipFlagText(_l, f),
      ].join(' · '),
    );
    if (choice.captions) {
      await CaptionActions(
        context,
        ref,
        projectId,
      ).run(range: (done.startFl, done.endFl), subclipId: id);
    }
  }

  Future<void> _inNewProject((int, int) range, String title) async {
    final router = GoRouter.of(context);
    try {
      final doc = await _c.engine.getJson(_c.handle, 'project');
      final folder = await ref
          .read(projectsControllerProvider.notifier)
          .createHighlight(
            document: doc,
            startFl: range.$1,
            endFl: range.$2,
            title: title,
          );
      router.go(AppRoutes.editor(folder));
    } on EngineException catch (e) {
      if (context.mounted) _say(engineErrorText(_l, e));
    }
  }

  Future<void> rename(String id) async {
    final clip = _s?.subclipById(id);
    if (clip == null || clip.part) return;
    final v = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(title: clip.titleText),
    );
    if (v != null && v != clip.titleText) await _c.renameSubclip(id, v);
  }

  Future<void> renumber() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_l.subclipRenumber),
        content: SizedBox(width: 400, child: Text(_l.subclipRenumberBody)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_l.cancel),
          ),
          FilledButton(
            key: const ValueKey('renumber-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(_l.subclipRenumberDo),
          ),
        ],
      ),
    );
    if (ok ?? false) await _c.renumberSubclips();
  }

  /// Export dialog on the child clips; the whole project when there are none.
  Future<void> export({String? only}) async {
    await _c.settleText();
    if (!context.mounted) return;
    context.go(
      _s?.subclips.isEmpty ?? true
          ? AppRoutes.export(projectId)
          : AppRoutes.exportSubclips(projectId, only: only),
    );
  }
}

typedef _AutocutChoice = ({String title, bool captions});

class _AutocutDialog extends ConsumerStatefulWidget {
  const _AutocutDialog({
    required this.title,
    this.newProjectName,
    this.hasCaptions = false,
  });

  /// The range has captions already: they are left alone unless asked.
  final bool hasCaptions;

  final String title;

  /// Set when the project is not 9:16: the result goes to a new one.
  final String? newProjectName;

  @override
  ConsumerState<_AutocutDialog> createState() => _AutocutDialogState();
}

class _AutocutDialogState extends ConsumerState<_AutocutDialog> {
  late bool _captions = !widget.hasCaptions;

  late final _text = TextEditingController(text: widget.title)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.title.length,
    );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() => Navigator.pop<_AutocutChoice>(context, (
    title: _text.text,
    captions:
        _captions &&
        widget.newProjectName == null &&
        (ref.read(asrInfoProvider).value?.available ?? false),
  ));

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final other = widget.newProjectName;
    final info = ref.watch(asrInfoProvider).value;
    final problem = asrProblem(l, info);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter, control: true): _done,
        const SingleActivator(LogicalKeyboardKey.enter, meta: true): _done,
      },
      child: AlertDialog(
        key: const ValueKey('autocut-dialog'),
        title: Text(
          other == null ? l.subclipAutocut : l.autocutNewProjectTitle,
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AcSpace.s4,
            children: [
              if (other != null) Text(l.autocutNewProjectBody(other)),
              Text(
                l.autocutDialogBody,
                style: t.text.bodyS.copyWith(color: t.colors.text2),
              ),
              Text(
                l.autocutTitleLabel,
                style: t.text.label.copyWith(color: t.colors.text2),
              ),
              TextField(
                key: const ValueKey('autocut-title'),
                controller: _text,
                autofocus: true,
                minLines: 2,
                maxLines: 2,
                inputFormatters: [
                  const TwoLineFormatter(),
                  LengthLimitingTextInputFormatter(1000),
                ],
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
              if (other == null)
                CheckboxListTile(
                  key: const ValueKey('autocut-captions'),
                  value: _captions && problem == null,
                  onChanged: info == null || problem != null
                      ? null
                      : (v) => setState(() => _captions = v ?? false),
                  title: Text(l.capWithAutocut, style: t.text.body),
                  subtitle: problem != null
                      ? Text(problem)
                      : widget.hasCaptions
                      ? Text(l.capWithAutocutReplace)
                      : null,
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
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
            key: const ValueKey('autocut-do'),
            onPressed: _done,
            child: Text(
              other == null ? l.subclipAutocut : l.autocutNewProjectDo,
            ),
          ),
        ],
      ),
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.title});

  final String title;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _text = TextEditingController(text: widget.title)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.title.length,
    );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.subclipRename),
      content: SizedBox(
        width: 440,
        child: TextField(
          key: const ValueKey('subclip-rename'),
          controller: _text,
          autofocus: true,
          inputFormatters: [LengthLimitingTextInputFormatter(200)],
          decoration: InputDecoration(hintText: l.subclipTitleAuto),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const ValueKey('subclip-rename-ok'),
          onPressed: () => Navigator.pop(context, _text.text),
          child: const Text('OK'),
        ),
      ],
    );
  }
}
