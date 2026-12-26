// "Âm lượng theo cảnh" (F-071, music.html E): the panel on the right, the
// sheet on phones, and the two entries in the Audio tab.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/domain/timeline_geometry.dart';
import '../../editor/domain/timeline_model.dart';
import '../../editor/presentation/engine_error_text.dart';
import '../../editor/presentation/inspector/inspector_fields.dart';
import '../application/auto_volume.dart';
import '../domain/volume_points.dart';
import 'auto_volume_actions.dart';
import 'volume_levels_dialog.dart';

/// "Đang tìm đoạn nói… 40%" with its Cancel.
class AutoVolumeProgress extends ConsumerWidget {
  const AutoVolumeProgress({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final (busy, progress) = ref.watch(
      autoVolumeProvider(projectId).select(
        (s) => (s.searching || s.applying, s.searching ? s.progress : 1.0),
      ),
    );
    if (!busy) return const SizedBox.shrink();
    return Padding(
      key: const ValueKey('avol-progress'),
      padding: const EdgeInsets.only(bottom: AcSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l.avolSearching('${(progress * 100).round()}'),
                  style: t.text.bodyS,
                ),
              ),
              TextButton(
                key: const ValueKey('avol-cancel'),
                onPressed: ref
                    .read(autoVolumeProvider(projectId).notifier)
                    .cancel,
                child: Text(l.cancel),
              ),
            ],
          ),
          LinearProgressIndicator(value: progress),
        ],
      ),
    );
  }
}

/// "Cảnh đã thay đổi · Áp lại".
class AutoVolumeStale extends ConsumerWidget {
  const AutoVolumeStale({
    super.key,
    required this.projectId,
    required this.clip,
  });

  final String projectId;
  final TimelineClip clip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final stale = ref.watch(
      editorControllerProvider(projectId)
          .select((s) => s.value?.volumeStatus[clip.id]?.stale ?? false),
    );
    final busy = ref.watch(
      autoVolumeProvider(projectId).select((s) => s.applying),
    );
    final mode = clip.volumeKf?.mode;
    if (!stale || busy || mode == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AcSpace.s4),
      child: AcNoteBox(
        l.avolStale,
        key: const ValueKey('avol-stale'),
        color: context.ac.colors.warning,
        action: TextButton(
          key: const ValueKey('avol-stale-apply'),
          onPressed: () => AutoVolumeActions(
            context,
            ref,
            projectId,
          ).apply(mode, clipIds: [clip.id]),
          child: Text(l.avolReapply),
        ),
      ),
    );
  }
}

/// Entries in the "Nhạc nền" group of the Audio tab.
class AutoVolumeGroup extends ConsumerWidget {
  const AutoVolumeGroup({
    super.key,
    required this.projectId,
    required this.clip,
  });

  final String projectId;
  final TimelineClip clip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final can = ref.watch(canAutoVolumeProvider);
    final busy = ref.watch(
      autoVolumeProvider(projectId).select((s) => s.applying),
    );
    final level = ref.watch(
      volumeLevelsProvider.select(
        (v) => v[VolumeMode.voice]![SceneKind.speech],
      ),
    );
    final kf = clip.volumeKf;
    final on = kf?.mode == VolumeMode.voice;
    final dim = t.text.caption.copyWith(color: t.colors.text3);
    return Column(
      key: const ValueKey('avol-group'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            key: const ValueKey('avol-voice'),
            dense: !t.mobile,
            contentPadding: EdgeInsets.zero,
            value: on,
            onChanged: !can || busy
                ? null
                : (v) => AutoVolumeActions(
                    context,
                    ref,
                    projectId,
                  ).setVoice(clip, on: v),
            title: Text(l.avolVoice, style: t.text.bodyS),
            subtitle: Text(
              can
                  ? l.avolVoiceHint(levelText(context, level))
                  : l.avolNeedUpdate,
              style: dim,
            ),
          ),
        ),
        if (busy) AutoVolumeProgress(projectId: projectId),
        AutoVolumeStale(projectId: projectId, clip: clip),
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const ValueKey('avol-open'),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: Size(
                      0,
                      t.mobile ? AcLayout.mobileTouchTarget : 32,
                    ),
                  ),
                  onPressed: can
                      ? ref
                            .read(autoVolumeProvider(projectId).notifier)
                            .openPanel
                      : null,
                  child: Text(l.musicScenes),
                ),
              ),
            ),
            if (kf != null)
              Text(
                kf.mode == null
                    ? l.avolManual(kf.inside.length)
                    : l.avolApplied(kf.inside.length),
                key: const ValueKey('avol-count'),
                style: dim,
              ),
          ],
        ),
      ],
    );
  }
}

class AutoVolumePanel extends ConsumerWidget {
  const AutoVolumePanel({
    super.key,
    required this.projectId,
    required this.state,
    this.compact = false,
  });

  final String projectId;
  final EditorState state;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final ui = ref.watch(autoVolumeProvider(projectId));
    final ctrl = ref.read(autoVolumeProvider(projectId).notifier);
    final act = AutoVolumeActions(context, ref, projectId);
    final clips = [
      for (final id in state.selection)
        if (state.timeline.clipById(id) case final c? when c.isMusic) c,
    ];
    if (clips.isEmpty) return const SizedBox.shrink();
    final clip = clips.first;
    final unheard = ui.analysis?.mode == ui.mode
        ? unheardText(l, state.timeline, ui.analysis!.unheard)
        : null;
    final others = state.timeline.musicClips.length > clips.length;
    final ids = ui.allClips && others ? null : [for (final c in clips) c.id];
    final kf = clip.volumeKf;
    final applied = kf?.mode == ui.mode;
    final dim = t.text.caption.copyWith(color: t.colors.text3);
    final busy = ui.applying;

    Widget heading(String text, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.only(top: AcSpace.s5, bottom: AcSpace.s2),
      child: Row(
        children: [
          Expanded(child: Text(text, style: t.text.label)),
          ?trailing,
        ],
      ),
    );

    final apply = FilledButton(
      key: const ValueKey('avol-apply'),
      onPressed: busy ? null : () => act.apply(ui.mode, clipIds: ids),
      child: Text(
        applied
            ? '⟳ ${l.avolReapply}'
            : ui.mode == VolumeMode.voice
            ? l.avolVoice
            : l.avolApply,
      ),
    );

    return Column(
      key: const ValueKey('avol-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            t.panelPadding,
            AcSpace.s2,
            AcSpace.s3,
            AcSpace.s2,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.avolTitle,
                      style: t.text.titleS,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      clips.length == 1
                          ? '♪ ${clip.name}'
                          : l.selectedCount(clips.length),
                      style: dim,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              AcIconButton(
                key: const ValueKey('avol-close'),
                icon: Icons.close,
                tooltip: l.closeLabel,
                onPressed: ctrl.closePanel,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(t.panelPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                VolumeModeSelect(
                  mode: ui.mode,
                  onChanged: busy ? null : ctrl.setMode,
                ),
                const SizedBox(height: AcSpace.s4),
                AutoVolumeProgress(projectId: projectId),
                if (unheard != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AcSpace.s4),
                    child: AcNoteBox(
                      unheard,
                      key: const ValueKey('avol-unheard'),
                      color: t.colors.warning,
                    ),
                  ),
                if (ui.error case final e? when !ui.searching)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AcSpace.s4),
                    child: AcNoteBox(
                      engineErrorText(l, e),
                      key: const ValueKey('avol-error'),
                      color: t.colors.warning,
                    ),
                  ),
                if (kf != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AcSpace.s4),
                    child: Wrap(
                      spacing: AcSpace.s3,
                      runSpacing: AcSpace.s2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          kf.mode == null
                              ? l.avolManual(kf.inside.length)
                              : l.avolApplied(kf.inside.length),
                          key: const ValueKey('avol-state'),
                          style: t.text.bodyS.copyWith(
                            color: kf.mode == null
                                ? t.colors.text2
                                : t.colors.success,
                          ),
                        ),
                        if (kf.mode != null && kf.userPoints > 0)
                          AcChip(
                            l.avolEdited,
                            key: const ValueKey('avol-edited'),
                          ),
                      ],
                    ),
                  ),
                if (!applied)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AcSpace.s4),
                    child: Text(
                      ui.mode == VolumeMode.voice
                          ? l.avolIntroVoice
                          : l.avolIntroScenes,
                      style: t.text.bodyS.copyWith(color: t.colors.text2),
                    ),
                  ),
                AutoVolumeStale(projectId: projectId, clip: clip),
                if (others)
                  Material(
                    type: MaterialType.transparency,
                    child: CheckboxListTile(
                      key: const ValueKey('avol-all'),
                      dense: !t.mobile,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: ui.allClips,
                      onChanged: busy ? null : (v) => ctrl.setAllClips(v!),
                      title: Text(l.avolAll, style: t.text.bodyS),
                    ),
                  ),
                apply,
                const SizedBox(height: AcSpace.s2),
                Text(l.avolStepNote, style: dim),
                if (ui.mode == VolumeMode.scenes)
                  _SceneHere(projectId: projectId, state: state),
                if (kf != null) ...[
                  heading(l.avolPoint),
                  _PointEditor(projectId: projectId, state: state, clip: clip),
                ],
                heading(
                  l.avolLevels,
                  trailing: TextButton(
                    key: const ValueKey('avol-levels-edit'),
                    onPressed: () => showVolumeLevels(context, mode: ui.mode),
                    child: Text(l.avolLevelsEdit),
                  ),
                ),
                _LevelTable(mode: ui.mode),
                if (kf != null) ...[
                  const SizedBox(height: AcSpace.s4),
                  Material(
                    type: MaterialType.transparency,
                    child: SwitchListTile(
                      key: const ValueKey('avol-enabled'),
                      dense: !t.mobile,
                      contentPadding: EdgeInsets.zero,
                      value: kf.enabled,
                      onChanged: (v) => ctrl.setEnabled([
                        for (final c in clips)
                          if (c.volumeKf != null) c.id,
                      ], v),
                      title: Text(l.avolEnabled, style: t.text.bodyS),
                    ),
                  ),
                  OutlinedButton(
                    key: const ValueKey('avol-clear'),
                    onPressed: busy
                        ? null
                        : () => act.clear([
                            for (final c in clips)
                              if (c.volumeKf != null) c.id,
                          ]),
                    child: Text(l.avolClear),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LevelTable extends ConsumerWidget {
  const _LevelTable({required this.mode});

  final VolumeMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final levels = ref.watch(volumeLevelsProvider)[mode]!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final k in levelRows(mode))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AcSpace.s1),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    levelRowName(l, k, mode),
                    style: t.text.caption.copyWith(color: t.colors.text2),
                  ),
                ),
                Text(levelText(context, levels[k]), style: t.text.monoS),
              ],
            ),
          ),
        const SizedBox(height: AcSpace.s2),
        Text(
          l.avolLevelsNote,
          style: t.text.caption.copyWith(color: t.colors.text3),
        ),
      ],
    );
  }
}

/// The kind of the scene under the playhead, to be set by hand.
class _SceneHere extends ConsumerWidget {
  const _SceneHere({required this.projectId, required this.state});

  final String projectId;
  final EditorState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final dim = t.text.caption.copyWith(color: t.colors.text3);
    final found = ref.watch(
      autoVolumeProvider(projectId).select((s) => s.analysis),
    );
    final scene = found?.mode == VolumeMode.scenes
        ? found!.at(state.playheadFl)
        : null;
    final ctrl = ref.read(autoVolumeProvider(projectId).notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AcSpace.s5),
        Text(l.avolSceneHere, style: t.text.label),
        const SizedBox(height: AcSpace.s2),
        if (scene == null)
          Text(l.avolSceneNone, style: dim)
        else ...[
          PopupMenuButton<SceneKind?>(
            key: const ValueKey('avol-scene'),
            tooltip: '',
            initialValue: scene.kind,
            onSelected: (k) => ctrl.setKind(scene, k),
            itemBuilder: (_) => [
              for (final k in SceneKind.values)
                PopupMenuItem(
                  value: k,
                  child: Text(
                    sceneName(l, k, VolumeMode.scenes),
                    key: ValueKey('avol-scene-${k.name}'),
                  ),
                ),
              if (scene.manual) ...[
                const PopupMenuDivider(),
                PopupMenuItem(
                  // null would mean that the menu was closed.
                  onTap: () => ctrl.setKind(scene, null),
                  child: Text(
                    l.avolSceneReset,
                    key: const ValueKey('avol-scene-reset'),
                  ),
                ),
              ],
            ],
            child: Container(
              constraints: BoxConstraints(
                minHeight: t.mobile ? AcLayout.mobileTouchTarget : 32,
              ),
              padding: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
              decoration: BoxDecoration(
                color: t.colors.surface3,
                borderRadius: BorderRadius.circular(AcRadius.sm),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${scene.manual ? '◤ ' : ''}'
                      '${sceneName(l, scene.kind, VolumeMode.scenes)} · '
                      '${scene.manual ? l.avolSceneManual : l.avolSceneAuto}',
                      style: t.text.bodyS,
                    ),
                  ),
                  Icon(Icons.arrow_drop_down, size: 18, color: t.colors.text2),
                ],
              ),
            ),
          ),
          const SizedBox(height: AcSpace.s2),
          Text(l.avolSceneNote, style: dim),
        ],
      ],
    );
  }
}

class _PointEditor extends ConsumerStatefulWidget {
  const _PointEditor({
    required this.projectId,
    required this.state,
    required this.clip,
  });

  final String projectId;
  final EditorState state;
  final TimelineClip clip;

  @override
  ConsumerState<_PointEditor> createState() => _PointEditorState();
}

class _PointEditorState extends ConsumerState<_PointEditor> {
  final _level = FocusNode();

  @override
  void dispose() {
    _level.dispose();
    super.dispose();
  }

  AutoVolumeController get _ctrl =>
      ref.read(autoVolumeProvider(widget.projectId).notifier);

  /// The point before or after the chosen one, or the playhead.
  void _go(VolumePoint? from, int step) {
    final c = widget.clip;
    final points = c.volumeKf!.inside.toList();
    if (points.isEmpty) return;
    final int i;
    if (from != null) {
      i = points.indexWhere((p) => p.id == from.id) + step;
    } else {
      final at = widget.state.playheadFl;
      i = step > 0
          ? points.indexWhere((p) => c.lineOfPoint(p) >= at)
          : points.lastIndexWhere((p) => c.lineOfPoint(p) <= at);
    }
    final p = points[i.clamp(0, points.length - 1)];
    _ctrl.selectPoint(c.id, p.id);
    ref
        .read(editorControllerProvider(widget.projectId).notifier)
        .setPlayhead(c.lineOfPoint(p));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = widget.state;
    final chosen = ref.watch(selectedPointProvider(widget.projectId));
    final it = chosen?.clip.id == widget.clip.id ? chosen : null;
    if (it != null &&
        ref.watch(
          autoVolumeProvider(widget.projectId).select((s) => s.focusLevel),
        )) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _level.requestFocus();
        Scrollable.ensureVisible(context, alignment: 0.3);
        _ctrl.levelFocused();
      });
    }
    // Phones: the sheet is low, so a tapped point brings its fields up.
    ref.listen(autoVolumeProvider(widget.projectId).select((s) => s.point), (
      _,
      p,
    ) {
      if (p == null || !t.mobile) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) this.context.findRenderObject()?.showOnScreen();
      });
    });
    final dim = t.text.caption.copyWith(color: t.colors.text3);
    final head = widget.state.playheadFl;
    final canAdd = head > widget.clip.startFl && head < widget.clip.endFl;
    final nav = Row(
      children: [
        AcIconButton(
          key: const ValueKey('avol-prev'),
          icon: Icons.chevron_left,
          tooltip: l.avolPointPrev,
          onPressed: () => _go(it?.point, -1),
        ),
        AcIconButton(
          key: const ValueKey('avol-next'),
          icon: Icons.chevron_right,
          tooltip: l.avolPointNext,
          onPressed: () => _go(it?.point, 1),
        ),
        AcIconButton(
          key: const ValueKey('avol-add'),
          icon: Icons.add_circle_outline,
          tooltip: l.avolPointAdd,
          onPressed: canAdd ? () => _ctrl.addPoint(widget.clip.id, head) : null,
        ),
        const Spacer(),
        AcIconButton(
          key: const ValueKey('avol-delete'),
          icon: Icons.delete_outline,
          tooltip: l.avolPointDelete,
          shortcut: 'Del',
          onPressed: it == null ? null : _ctrl.deletePoint,
        ),
      ],
    );
    if (it == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          nav,
          Text(
            t.mobile ? l.avolPointNoneTouch : l.avolPointNone,
            key: const ValueKey('avol-point-none'),
            style: dim,
          ),
        ],
      );
    }
    final (:clip, :point) = it;
    void set(double v) => _ctrl.updatePoint(
      clip.id,
      point.id,
      // Steps of 0.05 stay clean numbers.
      gain: (v * 1000).round() / 1000,
    );
    final at = clip.lineOfPoint(point);
    final sceneLevel = _ctrl.sceneLevel(clip, point);
    // Point in a speech scene that all but silences the music.
    final low = point.gain < minSpeechLevel - 1e-6;
    return Column(
      key: const ValueKey('avol-point'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        nav,
        InspectorRow(
          label: l.avolPointTime,
          child: Row(
            children: [
              NumberField(
                key: const ValueKey('avol-point-time'),
                value: Flicks.toSeconds(at),
                text: formatDecimal(context, Flicks.toSeconds(at), 2),
                suffix: 's',
                width: 96,
                step: 0.1,
                min: Flicks.toSeconds(clip.startFl),
                max: Flicks.toSeconds(clip.endFl),
                onCommit: (v) => _ctrl.updatePoint(
                  clip.id,
                  point.id,
                  timelineFl: Flicks.fromSeconds(v),
                ),
              ),
              const SizedBox(width: AcSpace.s3),
              Expanded(
                child: Text(
                  formatTimecode(Flicks.toSeconds(at), s.timeline.fps),
                  style: dim,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        InspectorRow(
          label: l.avolPointLevel,
          child: Row(
            children: [
              AcIconButton(
                key: const ValueKey('avol-less'),
                icon: Icons.remove,
                tooltip: l.avolLess,
                onPressed: point.gain <= 0
                    ? null
                    : () => set((point.gain - 0.05).clamp(0, maxVolumeGain)),
              ),
              NumberField(
                key: const ValueKey('avol-point-level'),
                focusNode: _level,
                value: point.gain,
                text: formatDecimal(context, point.gain, 2),
                width: 64,
                step: 0.05,
                min: 0,
                max: maxVolumeGain,
                onCommit: set,
              ),
              AcIconButton(
                key: const ValueKey('avol-more'),
                icon: Icons.add,
                tooltip: l.avolMore,
                onPressed: point.gain >= maxVolumeGain
                    ? null
                    : () => set((point.gain + 0.05).clamp(0, maxVolumeGain)),
              ),
              Expanded(
                child: Text(
                  dbText(context, point.gain),
                  key: const ValueKey('avol-point-db'),
                  style: dim,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        if (low)
          AcNoteBox(
            l.avolLevelsLow(formatDecimal(context, point.gain, 2)),
            color: t.colors.warning,
          ),
        if (sceneLevel != null && (sceneLevel - point.gain).abs() > 0.001)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const ValueKey('avol-point-scene-level'),
              onPressed: () => set(sceneLevel),
              child: Text(
                '${l.avolPointScene} (${levelText(context, sceneLevel)})',
              ),
            ),
          ),
      ],
    );
  }
}
