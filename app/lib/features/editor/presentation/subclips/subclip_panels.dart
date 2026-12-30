// "Clip con" list next to the rail, and the right panel for the marked range
// or the selected child clip (F-074; editor.html part E).

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/design_system/widgets.dart';
import '../../../../core/engine/engine_api.dart';
import '../../../../core/router/app_router.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../media/presentation/media_panel.dart' show formatDuration;
import '../../../music_region/presentation/region_actions.dart';
import '../../../voiceover/application/voice_controller.dart';
import '../../application/editor_controller.dart';
import '../../domain/subclip.dart';
import 'subclip_actions.dart';
import 'subclip_widgets.dart';

class SubclipPanel extends ConsumerWidget {
  const SubclipPanel({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = ref.watch(editorControllerProvider(projectId)).value;
    if (s == null) return const SizedBox.shrink();
    final c = ref.read(editorControllerProvider(projectId).notifier);
    final act = SubclipActions(context, ref, projectId);
    final parts = s.hasParts;
    // Only what is not a highlight is long enough to be divided.
    final canSplit =
        parts || (s.subclips.isEmpty && s.aspect != ProjectAspect.portrait);
    return AcPanel(
      key: const ValueKey('subclip-panel'),
      border: const AcBorderSides(right: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AcSpace.s4,
              AcSpace.s3,
              AcSpace.s2,
              AcSpace.s2,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${parts ? l.parts : l.subclips} (${s.subclips.length})',
                    style: t.text.titleS,
                  ),
                ),
                if (!parts)
                  PopupMenuButton<void>(
                    key: const ValueKey('subclip-menu'),
                    iconSize: t.iconSize,
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        enabled: s.subclips.isNotEmpty,
                        onTap: act.renumber,
                        child: Text(l.subclipRenumber),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AcSpace.s4),
            child: Wrap(
              spacing: AcSpace.s2,
              runSpacing: AcSpace.s2,
              children: [
                if (canSplit)
                  Tooltip(
                    message: l.partSplitHint,
                    child: OutlinedButton(
                      key: const ValueKey('part-split'),
                      onPressed: s.timeline.clipCount == 0
                          ? null
                          : act.splitPart,
                      child: Text('✂ ${l.partSplit}'),
                    ),
                  ),
                if (!parts)
                  _tip(
                    'Mod+Shift+N',
                    OutlinedButton(
                      key: const ValueKey('subclip-create'),
                      onPressed: act.create,
                      child: Text('＋ ${l.subclipCreate}'),
                    ),
                  ),
                _tip(
                  'Mod+Shift+H',
                  FilledButton(
                    key: const ValueKey('subclip-autocut'),
                    onPressed: act.autocut,
                    child: Text(l.subclipAutocutShort),
                  ),
                ),
                _tip(
                  'Mod+Shift+E',
                  OutlinedButton(
                    key: const ValueKey('subclip-export'),
                    onPressed: s.subclips.isEmpty ? null : act.export,
                    child: Text(l.subclipExport),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AcSpace.s3),
          Expanded(
            child: s.subclips.isEmpty
                ? SingleChildScrollView(
                    child: AcEmptyState(
                      icon: Icons.view_agenda_outlined,
                      title: l.subclipEmpty,
                      description: l.subclipEmptyHint,
                    ),
                  )
                : ListView.builder(
                    itemCount: s.subclips.length,
                    itemBuilder: (context, i) => _Row(
                      clip: s.subclips[i],
                      flags: s.flagsOf(s.subclips[i]),
                      first: i == 0,
                      place: parts ? _place(l, s, s.subclips[i]) : null,
                      selected: s.subclips[i].id == s.subclipId,
                      onTap: () {
                        c
                          ..selectSubclip(s.subclips[i].id, seek: true)
                          ..saveUiState();
                      },
                      onRename: () => act.rename(s.subclips[i].id),
                      onDelete: () => c.removeSubclip(s.subclips[i].id),
                      onThumbnail: () async {
                        await ref
                            .read(voiceProvider(projectId).notifier)
                            .close();
                        if (!context.mounted) return;
                        context.go(
                          AppRoutes.thumbnail(
                            projectId,
                            subclip: s.subclips[i].id,
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  /// `00:00–34:10 · nguồn 12:48–52:02`.
  static String _place(AppLocalizations l, EditorState s, Subclip c) {
    final source = sourceRange(s.timeline, c);
    return [
      rangeText(c.startFl, c.endFl, s.timeline.fps),
      if (source != null)
        l.partSource(rangeText(source.$1, source.$2, s.timeline.fps)),
    ].join(' · ');
  }

  static Widget _tip(String keys, Widget child) =>
      Tooltip(message: AcKbd.format(keys, defaultTargetPlatform), child: child);
}

class _Row extends StatelessWidget {
  const _Row({
    required this.clip,
    required this.flags,
    required this.selected,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
    required this.onThumbnail,
    this.first = false,
    this.place,
  });

  final Subclip clip;
  final Set<SubclipFlag> flags;

  /// First of the list, and where a part is on the timeline and in its file.
  final bool first;
  final String? place;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback onThumbnail;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final l = AppLocalizations.of(context);
    return Focus(
      // Delete on a row takes the mark away, never the clips under it.
      onKeyEvent: (_, e) {
        if (e is! KeyDownEvent) return KeyEventResult.ignored;
        if (e.logicalKey == LogicalKeyboardKey.delete ||
            e.logicalKey == LogicalKeyboardKey.backspace) {
          onDelete();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Material(
        color: selected ? t.colors.accentSoft : Colors.transparent,
        child: InkWell(
          key: ValueKey('subclip-row-${clip.id}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AcSpace.s4,
              AcSpace.s3,
              AcSpace.s2,
              AcSpace.s3,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SubclipCode(clip),
                const SizedBox(width: AcSpace.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AcSpace.s1,
                    children: [
                      Text(subclipName(l, clip), style: t.text.body),
                      Wrap(
                        spacing: AcSpace.s3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            formatDuration(Flicks.toSeconds(clip.durationFl)),
                            style: t.text.monoS.copyWith(color: t.colors.text2),
                          ),
                          SubclipStatusTag(clip),
                        ],
                      ),
                      if (place case final place?)
                        Text(
                          place,
                          key: ValueKey('part-place-${clip.id}'),
                          style: t.text.caption.copyWith(color: t.colors.text3),
                        ),
                      SubclipFlags(flags),
                    ],
                  ),
                ),
                if (!clip.part)
                  AcIconButton(
                    icon: Icons.edit_outlined,
                    tooltip: l.subclipRename,
                    shortcut: 'F2',
                    onPressed: onRename,
                  ),
                AcIconButton(
                  key: ValueKey('subclip-thumbnail-${clip.id}'),
                  icon: Icons.photo_size_select_actual_outlined,
                  tooltip: l.thPart,
                  onPressed: onThumbnail,
                ),
                AcIconButton(
                  key: ValueKey('subclip-delete-${clip.id}'),
                  icon: clip.part ? Icons.call_merge : Icons.close,
                  tooltip: clip.part
                      ? (first ? l.partMergeNext : l.partMerge)
                      : '${l.subclipRemove}\n${l.subclipRemoveHint}',
                  onPressed: onDelete,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Right panel while no clip is selected: the child clip, or the range.
class SubclipInspector extends ConsumerWidget {
  const SubclipInspector({super.key, required this.projectId});

  final String projectId;

  /// Whether there is anything to show for [s].
  static bool applies(EditorState s) =>
      s.selection.isEmpty && (s.range != null || s.subclip != null);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = ref.watch(editorControllerProvider(projectId)).value;
    if (s == null || !applies(s)) return const SizedBox.shrink();
    final c = ref.read(editorControllerProvider(projectId).notifier);
    final act = SubclipActions(context, ref, projectId);
    final clip = s.subclip;
    final (start, end) = s.range ?? (clip!.startFl, clip.endFl);

    Widget line(String label, Widget value) => Padding(
      padding: const EdgeInsets.only(bottom: AcSpace.s3),
      child: Row(
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: t.text.label.copyWith(color: t.colors.text2),
            ),
          ),
          Expanded(
            child: Align(alignment: Alignment.centerLeft, child: value),
          ),
        ],
      ),
    );

    return SingleChildScrollView(
      key: const ValueKey('subclip-inspector'),
      padding: const EdgeInsets.all(AcSpace.s5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: clip == null
                    ? Text(l.subclipRange, style: t.text.titleS)
                    : Row(
                        spacing: AcSpace.s3,
                        children: [
                          Text(
                            clip.part ? l.partOne : l.subclips,
                            style: t.text.titleS,
                          ),
                          SubclipCode(clip),
                        ],
                      ),
              ),
              AcIconButton(
                icon: Icons.close,
                tooltip: clip == null ? l.subclipRangeClear : l.closeLabel,
                shortcut: clip == null ? 'Alt+X' : null,
                onPressed: c.clearSelection,
              ),
            ],
          ),
          const SizedBox(height: AcSpace.s4),
          if (clip != null && !clip.part) ...[
            _TitleField(
              key: ValueKey('subclip-title-${clip.id}'),
              clip: clip,
              onSubmit: (v) => c.renameSubclip(clip.id, v),
            ),
            const SizedBox(height: AcSpace.s4),
          ],
          line(
            l.subclipPosition,
            Text(
              rangeText(start, end, s.timeline.fps),
              style: t.text.monoS.copyWith(color: t.colors.text1),
            ),
          ),
          line(
            l.subclipDuration,
            Text(
              formatDuration(Flicks.toSeconds(end - start)),
              key: const ValueKey('subclip-duration'),
              style: t.text.monoS.copyWith(color: t.colors.text1),
            ),
          ),
          if (clip == null || !clip.part ? null : sourceRange(s.timeline, clip)
              case final r?)
            line(
              l.partSourceLabel,
              Text(
                rangeText(r.$1, r.$2, s.timeline.fps),
                style: t.text.monoS.copyWith(color: t.colors.text1),
              ),
            ),
          if (clip != null) ...[
            line(l.subclipStatus, SubclipStatusTag(clip)),
            SubclipFlags(s.flagsOf(clip)),
          ],
          const SizedBox(height: AcSpace.s5),
          if (!(clip?.part ?? false)) ...[
            FilledButton(
              key: const ValueKey('inspector-autocut'),
              onPressed: act.autocut,
              child: Text(l.subclipAutocut),
            ),
            const SizedBox(height: AcSpace.s3),
          ],
          if (clip == null) ...[
            if (!s.hasParts) ...[
              OutlinedButton(
                key: const ValueKey('inspector-create'),
                onPressed: act.create,
                child: Text(l.subclipCreate),
              ),
              const SizedBox(height: AcSpace.s3),
            ],
            Tooltip(
              message: 'Shift+G',
              child: TextButton(
                key: const ValueKey('inspector-music-region'),
                onPressed: RegionActions(
                  context,
                  ref,
                  projectId,
                ).createFromRange,
                child: Text(l.mregCreate),
              ),
            ),
          ] else ...[
            OutlinedButton(
              onPressed: () => act.export(only: clip.id),
              child: Text(clip.part ? l.partExportOne : l.subclipExportOne),
            ),
            const SizedBox(height: AcSpace.s3),
            Tooltip(
              message: l.subclipRemoveHint,
              child: TextButton(
                onPressed: () => c.removeSubclip(clip.id),
                child: Text(
                  !clip.part
                      ? l.subclipRemove
                      : clip.startFl == 0
                      ? l.partMergeNext
                      : l.partMerge,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Title of the child clip: saved on Enter or when the focus leaves.
class _TitleField extends StatefulWidget {
  const _TitleField({super.key, required this.clip, required this.onSubmit});

  final Subclip clip;
  final ValueChanged<String> onSubmit;

  @override
  State<_TitleField> createState() => _TitleFieldState();
}

class _TitleFieldState extends State<_TitleField> {
  late final _text = TextEditingController(text: widget.clip.titleText);
  late final _focus = FocusNode()..addListener(_onFocus);
  late String _saved = widget.clip.titleText;

  void _onFocus() {
    if (!_focus.hasFocus) _save();
  }

  void _save() {
    if (_text.text.trim() == _saved.trim()) return;
    _saved = _text.text;
    widget.onSubmit(_text.text);
  }

  @override
  void didUpdateWidget(_TitleField old) {
    super.didUpdateWidget(old);
    final now = widget.clip.titleText;
    if (now == old.clip.titleText || _focus.hasFocus) return;
    _saved = now;
    _text.text = now;
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    if (_focus.hasFocus) _save();
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return TextField(
      controller: _text,
      focusNode: _focus,
      inputFormatters: [LengthLimitingTextInputFormatter(200)],
      decoration: InputDecoration(
        labelText: l.subclipTitle,
        helperText: widget.clip.title == null ? l.subclipTitleAuto : null,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      onSubmitted: (_) => _save(),
    );
  }
}
