// Saved layouts (F-064 item 7): kept in the app, grouped by creator.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/engine/engine_api.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/domain/timeline_model.dart';
import '../../projects/application/projects_controller.dart';
import '../application/region_layout_controller.dart';
import '../domain/region_layout.dart';
import 'layout_panel.dart';

class LayoutPresetsSection extends ConsumerStatefulWidget {
  const LayoutPresetsSection({
    super.key,
    required this.projectId,
    required this.state,
    required this.clip,
  });

  final String projectId;
  final EditorState state;
  final TimelineClip clip;

  @override
  ConsumerState<LayoutPresetsSection> createState() =>
      _LayoutPresetsSectionState();
}

class _LayoutPresetsSectionState extends ConsumerState<LayoutPresetsSection> {
  /// Creator shown; null = all.
  late String? _creator = widget.state.creatorId;

  LayoutPresetsController get _store =>
      ref.read(layoutPresetsProvider.notifier);
  LayoutEditController get _edit =>
      ref.read(layoutEditProvider(widget.projectId).notifier);

  static String _id() =>
      DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    final r = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _SaveDialog(
        creators: {
          ...ref.read(creatorsProvider),
          for (final p in ref.read(layoutPresetsProvider))
            if (p.creator.isNotEmpty) p.creator,
        }.toList(),
        creator: _creator ?? widget.state.creatorId ?? '',
        taken: _store.taken,
      ),
    );
    if (r == null || !mounted) return;
    final behind = _edit.behind;
    _store.add(
      LayoutPreset(
        id: _id(),
        name: r.$1,
        creator: r.$2,
        canvas: widget.state.canvasSize,
        source: widget.clip.sourceSize,
        regions: _edit.regions,
        background: behind.background,
        picture: behind.picture,
      ),
    );
    if (_creator != null) setState(() => _creator = r.$2);
    _say(l.layoutPresetSaved(r.$1));
  }

  Future<void> _apply(LayoutPreset p) async {
    final l = AppLocalizations.of(context);
    String? aspect;
    if (!LayoutPreset.sameShape(p.canvas, widget.state.canvasSize)) {
      final wanted = ProjectAspect.values.where(
        (a) => LayoutPreset.sameShape(
          Size(a.canvasWidth.toDouble(), a.canvasHeight.toDouble()),
          p.canvas,
        ),
      );
      final to = wanted.isEmpty ? null : wanted.first.wire;
      // '' = keep the project as it is.
      final choice = to == null
          ? ''
          : await showDialog<String>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(l.layoutAspectTitle(to)),
                content: Text(l.layoutAspectBody(widget.state.aspect.wire)),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l.cancel),
                  ),
                  OutlinedButton(
                    key: const ValueKey('layout-aspect-keep'),
                    onPressed: () => Navigator.pop(context, ''),
                    child: Text(l.layoutAspectKeep),
                  ),
                  FilledButton(
                    key: const ValueKey('layout-aspect-change'),
                    onPressed: () => Navigator.pop(context, to),
                    child: Text(l.layoutAspectChange(to)),
                  ),
                ],
              ),
            );
      if (choice == null) return;
      if (choice.isNotEmpty) aspect = choice;
    }
    final missing = _edit.missingPicture(p);
    if (!await _edit.applyPreset(p, useAspect: aspect) || !mounted) return;
    if (missing != null) {
      _say(l.bgPresetMissing(missing));
    } else if (!LayoutPreset.sameShape(p.source, widget.clip.sourceSize)) {
      _say(l.layoutMayShift);
    }
  }

  Future<void> _rename(LayoutPreset p) async {
    final l = AppLocalizations.of(context);
    final name = await askName(
      context,
      title: l.layoutRename,
      initial: p.name,
      maxLength: LayoutPreset.maxName,
      check: (v) =>
          _store.taken(v, p.creator, except: p.id) ? l.layoutNameTaken : null,
    );
    if (name != null) _store.replace(p.copyWith(name: name));
  }

  void _duplicate(LayoutPreset p) {
    final l = AppLocalizations.of(context);
    var n = 2;
    String name() {
      final tail = ' $n';
      final room = LayoutPreset.maxName - tail.length;
      return '${p.name.length > room ? p.name.substring(0, room) : p.name}$tail';
    }

    while (_store.taken(name(), p.creator)) {
      n++;
    }
    _store.add(p.copyWith(id: _id(), name: name()));
    _say(l.layoutPresetSaved(name()));
  }

  Future<void> _delete(LayoutPreset p) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.layoutDeleteTitle(p.name)),
        content: Text(l.layoutDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const ValueKey('layout-preset-delete-ok'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.actionDelete),
          ),
        ],
      ),
    );
    if (ok == true) _store.remove(p.id);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final all = ref.watch(layoutPresetsProvider);
    final creators = {
      for (final p in all)
        if (p.creator.isNotEmpty) p.creator,
      if (_creator case final c? when c.isNotEmpty) c,
    };
    final shown = [
      for (final p in all)
        if (_creator == null || p.creator == _creator) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (creators.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AcSpace.s3),
            child: Wrap(
              spacing: AcSpace.s2,
              runSpacing: AcSpace.s2,
              children: [
                for (final c in <String?>[null, ...creators])
                  ChoiceChip(
                    key: ValueKey('layout-creator-${c ?? 'all'}'),
                    visualDensity: VisualDensity.compact,
                    label: Text(c ?? l.layoutAllCreators),
                    selected: _creator == c,
                    onSelected: (_) => setState(() => _creator = c),
                  ),
              ],
            ),
          ),
        if (shown.isEmpty)
          Text(
            l.layoutNoPresets,
            style: t.text.caption.copyWith(color: t.colors.text3),
          ),
        for (final p in shown)
          InkWell(
            key: ValueKey('layout-preset-${p.name}'),
            onTap: () => _apply(p),
            borderRadius: BorderRadius.circular(AcRadius.md),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AcSpace.s2),
              child: Row(
                children: [
                  SizedBox(
                    width: 80,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: LayoutThumb(
                        canvas: p.canvas,
                        boxes: [
                          for (final r in p.regions)
                            if (!r.hidden) r.box,
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.name, overflow: TextOverflow.ellipsis),
                        if (p.creator.isNotEmpty)
                          Text(
                            p.creator,
                            style: t.text.caption.copyWith(
                              color: t.colors.text3,
                            ),
                          ),
                      ],
                    ),
                  ),
                  PopupMenuButton<VoidCallback>(
                    key: ValueKey('layout-preset-menu-${p.name}'),
                    tooltip: '',
                    icon: const Icon(Icons.more_vert, size: 16),
                    onSelected: (f) => f(),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        enabled: _edit.regions.isNotEmpty,
                        value: () {
                          _store.replace(
                            p.copyWith(
                              regions: _edit.regions,
                              canvas: widget.state.canvasSize,
                              source: widget.clip.sourceSize,
                              behind: _edit.behind,
                            ),
                          );
                          _say(l.layoutPresetSaved(p.name));
                        },
                        child: Text(l.layoutPresetUpdate),
                      ),
                      PopupMenuItem(
                        value: () => unawaited(_rename(p)),
                        child: Text(l.layoutRename),
                      ),
                      PopupMenuItem(
                        value: () => _duplicate(p),
                        child: Text(l.actionDuplicate),
                      ),
                      PopupMenuItem(
                        value: () => unawaited(_delete(p)),
                        child: Text(l.actionDelete),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: AcSpace.s2),
        OutlinedButton.icon(
          key: const ValueKey('layout-preset-save'),
          onPressed: widget.clip.regions.isEmpty ? null : _save,
          icon: const Icon(Icons.bookmark_add_outlined, size: 16),
          label: Text(l.layoutPresetSave),
        ),
      ],
    );
  }
}

class _SaveDialog extends StatefulWidget {
  const _SaveDialog({
    required this.creators,
    required this.creator,
    required this.taken,
  });

  final List<String> creators;
  final String creator;
  final bool Function(String name, String creator) taken;

  @override
  State<_SaveDialog> createState() => _SaveDialogState();
}

class _SaveDialogState extends State<_SaveDialog> {
  final _name = TextEditingController();
  late final _creator = TextEditingController(text: widget.creator);
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _creator.dispose();
    super.dispose();
  }

  void _ok() {
    final name = _name.text.trim(), creator = _creator.text.trim();
    if (name.isEmpty) return;
    if (widget.taken(name, creator)) {
      setState(() => _error = AppLocalizations.of(context).layoutNameTaken);
      return;
    }
    Navigator.pop(context, (name, creator));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.layoutPresetSave),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const ValueKey('layout-preset-name'),
              controller: _name,
              autofocus: true,
              maxLength: LayoutPreset.maxName,
              decoration: InputDecoration(
                labelText: l.layoutPresetName,
                errorText: _error,
              ),
              onSubmitted: (_) => _ok(),
            ),
            TextField(
              key: const ValueKey('layout-preset-creator'),
              controller: _creator,
              maxLength: LayoutPreset.maxName,
              decoration: InputDecoration(labelText: l.creatorLabel),
              onSubmitted: (_) => _ok(),
            ),
            Wrap(
              spacing: AcSpace.s2,
              children: [
                for (final c in widget.creators)
                  ActionChip(
                    label: Text(c),
                    onPressed: () => _creator.text = c,
                  ),
              ],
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
          key: const ValueKey('layout-preset-ok'),
          onPressed: _ok,
          child: Text(l.save),
        ),
      ],
    );
  }
}
