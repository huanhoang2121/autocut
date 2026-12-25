// Clip inspector (clip-inspector.html): right panel 320 on desktop, bottom
// sheet on phones. Tabs per clip kind (C7): Picture (F-013/F-003) and
// Audio (F-014). Every release / Enter is one undo step (F-006 5).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/design_system/widgets.dart';
import '../../../../core/engine/engine_api.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../media/presentation/media_panel.dart' show formatDuration;
import '../../application/editor_controller.dart';
import '../../application/inspector_ui.dart';
import '../../domain/clip_transform.dart';
import '../../domain/timeline_model.dart';
import '../../../music/presentation/music_clip_group.dart';
import '../../../region_layout/presentation/layout_actions.dart';
import '../background/background_panel.dart';
import '../text/font_picker.dart';
import '../text/text_tab.dart';
import 'fade_group.dart';
import 'inspector_fields.dart';
import 'motion_tab.dart';
import 'overlay_group.dart';
import 'speed_tab.dart';

class ClipInspector extends ConsumerWidget {
  const ClipInspector({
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
    final clips = [
      for (final id in state.selection) ?state.timeline.clipById(id),
    ];
    if (clips.isEmpty) {
      return Center(
        child: Text(
          l.inspectorEmpty,
          style: t.text.caption.copyWith(color: t.colors.text3),
        ),
      );
    }
    final ui = ref.watch(inspectorUiProvider(projectId));
    final uiCtrl = ref.read(inspectorUiProvider(projectId).notifier);
    final single = clips.length == 1 ? clips.first : null;

    if (single != null && single.isText && ui.fontPickerClipId == single.id) {
      return FontPicker(
        key: ValueKey('font-picker-${single.id}'),
        projectId: projectId,
        clip: single,
        compact: compact,
      );
    }

    final texts = motionClips(state.timeline, clips);
    final List<InspectorTab> tabs;
    final String kindKey;
    if (single != null) {
      kindKey = single.kind;
      tabs = [
        for (final t in InspectorUiController.tabsFor(
          single.kind,
          hasAudio: single.sourceHasAudio,
        ))
          // Captions do not move (F-016 7).
          if (t != InspectorTab.motion || texts.isNotEmpty) t,
      ];
    } else {
      // Several clips (C5): audio settings apply to all; picture needs one.
      kindKey = 'multi';
      tabs = [
        if (texts.isEmpty || clips.any((c) => c.hasVideo)) InspectorTab.picture,
        if (texts.isNotEmpty) InspectorTab.motion,
        if (clips.any((c) => c.hasAudioTab)) InspectorTab.audio,
        if (clips.any((c) => c.hasSpeed)) InspectorTab.speed,
      ];
    }
    final remembered = ui.tabByKind[kindKey];
    // Default: first tab (Picture) for one clip; Audio for several (C5).
    final tab = tabs.contains(remembered)
        ? remembered!
        : (single == null && tabs.contains(InspectorTab.audio)
              ? InspectorTab.audio
              : tabs.first);

    final Widget content = switch (tab) {
      InspectorTab.text => TextTab(
        key: ValueKey('text-tab-${single!.id}'),
        projectId: projectId,
        clip: single,
      ),
      InspectorTab.motion => MotionTab(
        key: ValueKey('motion-tab-${[for (final c in texts) c.id].join(',')}'),
        projectId: projectId,
        state: state,
        clips: texts,
        others: texts.length < clips.length,
        compact: compact,
      ),
      InspectorTab.picture =>
        single == null
            ? _ManyPictures(
                projectId: projectId,
                state: state,
                clips: clips,
                compact: compact,
              )
            : PictureTab(
                projectId: projectId,
                state: state,
                clip: single,
                compact: compact,
              ),
      InspectorTab.audio => AudioTab(
        projectId: projectId,
        timeline: state.timeline,
        clips: clips,
        compact: compact,
      ),
      InspectorTab.speed => SpeedTab(
        key: ValueKey('speed-tab-${[for (final c in clips) c.id].join(',')}'),
        projectId: projectId,
        state: state,
        clips: clips,
        compact: compact,
      ),
    };

    return Column(
      key: const ValueKey('clip-inspector'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(
          projectId: projectId,
          state: state,
          clips: clips,
          compact: compact,
          onClose: () {
            uiCtrl.closeSheet();
            ref
                .read(editorControllerProvider(projectId).notifier)
                .clearSelection();
          },
        ),
        if (tabs.length > 1 || compact)
          _Tabs(
            tabs: tabs,
            selected: tab,
            compact: compact,
            onSelect: (v) => uiCtrl.selectTab(kindKey, v),
          ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(t.panelPadding),
            child: content,
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.projectId,
    required this.state,
    required this.clips,
    required this.compact,
    required this.onClose,
  });

  final String projectId;
  final EditorState state;
  final List<TimelineClip> clips;
  final bool compact;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final single = clips.length == 1 ? clips.first : null;
    final title = single == null
        ? l.selectedCount(clips.length)
        : '${switch (single.kind) {
            'audio' => l.clipKindAudio,
            'image' => l.clipKindImage,
            'text' => l.clipKindTitle,
            _ => l.clipKindVideo,
          }} · ${trackName(l, state.timeline, single.trackId)}';
    String? info;
    if (single != null) {
      final size = !single.hasVideo
          ? null
          : '${single.sourceSize.width.round()}×'
                '${single.sourceSize.height.round()}';
      info = [
        single.name,
        l.inspectorDuration(
          formatDuration(Flicks.toSeconds(single.durationFl)),
        ),
        if (size != null) l.inspectorSource(size),
      ].join(' · ');
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(
        t.panelPadding,
        AcSpace.s4,
        compact ? AcSpace.s2 : t.panelPadding,
        AcSpace.s2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  key: const ValueKey('inspector-title'),
                  style: t.text.titleS,
                  overflow: TextOverflow.ellipsis,
                ),
                if (info != null)
                  Text(
                    info,
                    style: t.text.caption.copyWith(color: t.colors.text3),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          if (clips.every((c) => c.kind == 'audio'))
            AudioRoleSelect(projectId: projectId, clips: clips),
          if (compact)
            AcIconButton(
              key: const ValueKey('inspector-close'),
              icon: Icons.close,
              tooltip: l.closeLabel,
              onPressed: onClose,
            ),
        ],
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.tabs,
    required this.selected,
    required this.compact,
    required this.onSelect,
  });

  final List<InspectorTab> tabs;
  final InspectorTab selected;
  final bool compact;
  final ValueChanged<InspectorTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return Container(
      height: compact ? AcLayout.mobileTouchTarget : 32,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.colors.border)),
      ),
      padding: EdgeInsets.symmetric(horizontal: t.panelPadding),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final tab in tabs)
            InkWell(
              key: ValueKey('inspector-tab-${tab.name}'),
              onTap: () => onSelect(tab),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: AcSpace.s4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: tab == selected
                          ? t.colors.accent
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
                child: Text(
                  switch (tab) {
                    InspectorTab.text => l.tabText,
                    InspectorTab.motion => l.tabMotion,
                    InspectorTab.picture => l.tabPicture,
                    InspectorTab.audio => l.tabAudio,
                    InspectorTab.speed => l.tabSpeed,
                  },
                  style: t.text.label.copyWith(
                    color: tab == selected ? t.colors.text1 : t.colors.text2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Text(text, style: t.text.caption.copyWith(color: t.colors.text3));
  }
}

// ------------------------------------------------------------ Picture tab

/// Several clips: what they share (F-031 5).
class _ManyPictures extends StatelessWidget {
  const _ManyPictures({
    required this.projectId,
    required this.state,
    required this.clips,
    required this.compact,
  });

  final String projectId;
  final EditorState state;
  final List<TimelineClip> clips;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final pictures = [
      for (final c in clips)
        if (c.hasVideo) c,
    ];
    if (pictures.isNotEmpty && pictures.every(state.timeline.isOverlay)) {
      return OverlayGroup(
        projectId: projectId,
        state: state,
        clips: pictures,
        compact: compact,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OpacityRow(projectId: projectId, clips: pictures),
        BackgroundRow(projectId: projectId, state: state),
        const SizedBox(height: AcSpace.s3),
        _Hint(AppLocalizations.of(context).multiPictureHint),
      ],
    );
  }
}

class PictureTab extends ConsumerStatefulWidget {
  const PictureTab({
    super.key,
    required this.projectId,
    required this.state,
    required this.clip,
    this.compact = false,
  });

  final String projectId;
  final EditorState state;
  final TimelineClip clip;
  final bool compact;

  @override
  ConsumerState<PictureTab> createState() => _PictureTabState();
}

class _PictureTabState extends ConsumerState<PictureTab> {
  /// Position unit: canvas pixels (1080p canvas) or percent.
  bool _percent = false;

  EditorController get _ctrl =>
      ref.read(editorControllerProvider(widget.projectId).notifier);

  ClipTransform get _t => widget.clip.transform;

  Future<void> _set(ClipTransform t) => _ctrl.setTransform(widget.clip.id, t);

  Future<void> _applyToTrack() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final n = await _ctrl.applyTransformToTrack(widget.clip.id);
    if (n == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(l.appliedToClips(n)),
        action: SnackBarAction(label: l.undoAction, onPressed: _ctrl.undo),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final tr = _t;
    final canvas = widget.state.canvasSize;
    final onMain =
        widget.state.timeline.trackById(widget.clip.trackId)?.kind ==
        TrackKind.main;
    double toUnit(double frac, double size) =>
        _percent ? frac * 100 : frac * size;
    double fromUnit(double v, double size) => _percent ? v / 100 : v / size;
    final crop = tr.crop;
    final src = widget.clip.sourceSize;
    final regions = widget.clip.regions;
    final layoutRow = InspectorRow(
      label: l.layoutLabel,
      child: Row(
        children: [
          Expanded(
            child: Text(
              regions.isEmpty ? l.cropNone : l.layoutCount('${regions.length}'),
              key: const ValueKey('layout-status'),
              style: t.text.caption.copyWith(color: t.colors.text2),
            ),
          ),
          OutlinedButton.icon(
            key: const ValueKey('layout-open'),
            onPressed: () =>
                openLayout(context, ref, widget.projectId, widget.clip),
            icon: const Icon(Icons.dashboard_outlined, size: 16),
            label: Text(l.layoutOpen),
          ),
        ],
      ),
    );
    final overlay = widget.state.timeline.isOverlay(widget.clip);
    final layer = overlay
        ? OverlayGroup(
            projectId: widget.projectId,
            state: widget.state,
            clips: [widget.clip],
            compact: widget.compact,
          )
        : null;
    final opacity = overlay
        ? null
        : OpacityRow(projectId: widget.projectId, clips: [widget.clip]);
    // Position, size and crop belong to each region then (F-064).
    if (regions.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?layer,
          layoutRow,
          ?opacity,
          BackgroundRow(projectId: widget.projectId, state: widget.state),
          const SizedBox(height: AcSpace.s3),
          Text(
            regions.reversed.map((r) => r.name).join(' · '),
            style: t.text.caption.copyWith(color: t.colors.text3),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?layer,
        InspectorRow(
          label: l.frameLabel,
          child: SegmentedButton<bool>(
            key: const ValueKey('fit-mode'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: false,
                label: Text(l.fitContain, key: const ValueKey('fit-contain')),
              ),
              ButtonSegment(
                value: true,
                label: Text(l.fitFill, key: const ValueKey('fit-fill')),
              ),
            ],
            selected: {tr.fill},
            onSelectionChanged: (v) => _ctrl.setFit(widget.clip.id, v.first),
          ),
        ),
        InspectorRow(
          label: l.positionLabel,
          child: Wrap(
            spacing: AcSpace.s3,
            runSpacing: AcSpace.s2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              NumberField(
                key: const ValueKey('pos-x'),
                value: toUnit(tr.x, canvas.width).roundToDouble(),
                suffix: 'X',
                onCommit: (v) =>
                    _set(tr.copyWith(x: fromUnit(v, canvas.width))),
              ),
              NumberField(
                key: const ValueKey('pos-y'),
                value: toUnit(tr.y, canvas.height).roundToDouble(),
                suffix: 'Y',
                onCommit: (v) =>
                    _set(tr.copyWith(y: fromUnit(v, canvas.height))),
              ),
              TextButton(
                key: const ValueKey('pos-unit'),
                onPressed: () => setState(() => _percent = !_percent),
                child: Text(_percent ? '%' : 'px'),
              ),
            ],
          ),
        ),
        // A layer has its size in the group above.
        if (!overlay)
          InspectorRow(
            label: l.scaleLabel,
            child: Row(
              children: [
                Expanded(
                  child: GestureSlider(
                    key: const ValueKey('scale-slider'),
                    value: tr.scale * 100,
                    min: ClipTransform.minScale * 100,
                    max: ClipTransform.maxScale * 100,
                    onStart: () => _ctrl.beginGesture('Scale'),
                    onChanged: (v) =>
                        _set(tr.copyWith(scale: v.roundToDouble() / 100)),
                    onEnd: _ctrl.endGesture,
                  ),
                ),
                NumberField(
                  key: const ValueKey('scale-field'),
                  value: (tr.scale * 100).roundToDouble(),
                  suffix: '%',
                  onCommit: (v) => _set(
                    tr.copyWith(
                      scale: (v / 100).clamp(
                        ClipTransform.minScale,
                        ClipTransform.maxScale,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        InspectorRow(
          label: l.rotationLabel,
          child: Row(
            children: [
              NumberField(
                key: const ValueKey('rotation-field'),
                value: tr.rotationDeg.roundToDouble(),
                suffix: '°',
                onCommit: (v) => _set(
                  tr.copyWith(
                    rotationDeg: v.roundToDouble().clamp(
                      -ClipTransform.maxRotation,
                      ClipTransform.maxRotation,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AcSpace.s3),
              OutlinedButton.icon(
                key: const ValueKey('rotate-90'),
                onPressed: () {
                  // 4 presses return to 0° (F-013 2).
                  final next = (tr.rotationDeg.round() + 90) % 360;
                  _set(tr.copyWith(rotationDeg: next.toDouble()));
                },
                icon: const Icon(Icons.rotate_right, size: 16),
                label: Text(l.rotate90),
              ),
            ],
          ),
        ),
        InspectorRow(
          label: l.flipLabel,
          child: Wrap(
            spacing: AcSpace.s3,
            children: [
              FilterChip(
                key: const ValueKey('flip-h'),
                selected: tr.flipH,
                showCheckmark: false,
                avatar: const Icon(Icons.flip, size: 16),
                label: Text(l.flipHorizontal),
                onSelected: (v) => _set(tr.copyWith(flipH: v)),
              ),
              FilterChip(
                key: const ValueKey('flip-v'),
                selected: tr.flipV,
                showCheckmark: false,
                avatar: const RotatedBox(
                  quarterTurns: 1,
                  child: Icon(Icons.flip, size: 16),
                ),
                label: Text(l.flipVertical),
                onSelected: (v) => _set(tr.copyWith(flipV: v)),
              ),
            ],
          ),
        ),
        InspectorRow(
          label: l.cropLabel,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  crop == null || crop.isFull
                      ? l.cropNone
                      : '${(crop.w * src.width).round()} × '
                            '${(crop.h * src.height).round()} px',
                  key: const ValueKey('crop-status'),
                  style: t.text.caption.copyWith(color: t.colors.text2),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('crop-open'),
                onPressed: () => ref
                    .read(inspectorUiProvider(widget.projectId).notifier)
                    .startCrop(widget.clip.id),
                icon: const Icon(Icons.crop, size: 16),
                label: Text(l.cropOpen),
              ),
            ],
          ),
        ),
        layoutRow,
        BackgroundRow(projectId: widget.projectId, state: widget.state),
        ?opacity,
        const SizedBox(height: AcSpace.s4),
        Wrap(
          spacing: AcSpace.s3,
          runSpacing: AcSpace.s3,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('transform-reset'),
              onPressed: tr.isTransformed
                  ? () => _ctrl.resetTransform(widget.clip.id)
                  : null,
              icon: const Icon(Icons.restart_alt, size: 16),
              label: Text(l.resetTransform),
            ),
            if (onMain)
              TextButton(
                key: const ValueKey('apply-main-track'),
                onPressed: _applyToTrack,
                child: Text(l.applyToMainTrack),
              ),
          ],
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ Audio tab

class AudioTab extends ConsumerWidget {
  const AudioTab({
    super.key,
    required this.projectId,
    required this.timeline,
    required this.clips,
    this.compact = false,
  });

  final TimelineModel timeline;
  final bool compact;
  final String projectId;
  final List<TimelineClip> clips;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final ctrl = ref.read(editorControllerProvider(projectId).notifier);
    final audible = clips.where((c) => c.hasAudioTab).toList();
    final ids = [for (final c in audible) c.id];
    final first = audible.first;
    final same = audible.every((c) => (c.volume - first.volume).abs() < 1e-6);
    final volume = same ? first.volume : null;
    final mutedCount = audible.where((c) => c.muted).length;
    // A video whose audio was detached is silent: nothing to adjust here.
    final silent = audible.every((c) => c.audioDetached);
    final single = clips.length == 1 ? clips.first : null;
    final db = volume == null ? null : volumeToDb(volume);
    final dbText = db == null
        ? null
        : db.isInfinite
        ? '−∞'
        : '${db >= 0 ? '+' : '−'}${formatDecimal(context, db.abs(), 1)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InspectorRow(
          label: l.volumeLabel,
          child: Row(
            children: [
              Expanded(
                child: GestureSlider(
                  key: const ValueKey('volume-slider'),
                  value: (volume ?? 1) * 100,
                  min: 0,
                  max: 400,
                  enabled: !silent,
                  onStart: () => ctrl.beginGesture('Volume'),
                  onChanged: (v) =>
                      ctrl.setVolume(ids, v.roundToDouble() / 100),
                  onEnd: ctrl.endGesture,
                ),
              ),
              NumberField(
                key: const ValueKey('volume-field'),
                value: volume == null ? null : (volume * 100).roundToDouble(),
                suffix: '%',
                width: 68,
                enabled: !silent,
                onCommit: (v) => ctrl.setVolume(ids, v.clamp(0, 400) / 100),
              ),
            ],
          ),
        ),
        Row(
          children: [
            const SizedBox(width: 64),
            NumberField(
              key: const ValueKey('volume-db-field'),
              value: db == null || db.isInfinite ? null : db,
              text: dbText,
              suffix: 'dB',
              step: 0.1,
              width: 88,
              enabled: !silent,
              onCommit: (v) => ctrl.setVolume(
                ids,
                dbToVolume(v.clamp(-96, volumeToDb(4))).clamp(0, 4),
              ),
            ),
            const SizedBox(width: AcSpace.s3),
            TextButton(
              key: const ValueKey('volume-reset'),
              onPressed: silent ? null : () => ctrl.setVolume(ids, 1),
              child: Text(l.volumeReset),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 64, top: AcSpace.s2),
          child: Text(
            volume == null ? l.valuesDiffer : l.volumeHint,
            style: t.text.caption.copyWith(color: t.colors.text3),
          ),
        ),
        const SizedBox(height: AcSpace.s4),
        if (clips.every((c) => c.isMusic))
          MusicLevels(
            key: ValueKey('levels-${ids.join(',')}'),
            projectId: projectId,
            clips: clips,
          ),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.muteLabel, style: t.text.label),
                  Text(
                    audible.length > 1
                        ? l.muteMixed(mutedCount, audible.length)
                        : l.muteKeeps((first.volume * 100).round()),
                    style: t.text.caption.copyWith(color: t.colors.text3),
                  ),
                ],
              ),
            ),
            Switch(
              key: const ValueKey('mute-switch'),
              value: mutedCount == audible.length,
              onChanged: silent
                  ? null
                  : (v) => ctrl.setMuted(ids, mutedCount != audible.length),
            ),
          ],
        ),
        const SizedBox(height: AcSpace.s4),
        FadeGroup(projectId: projectId, clips: clips, compact: compact),
        if (single != null && single.isMusic)
          MusicClipGroup(
            projectId: projectId,
            clip: single,
            timeline: timeline,
          ),
        if (single != null && single.kind == 'video') ...[
          const SizedBox(height: AcSpace.s2),
          Tooltip(
            message: single.canDetachAudio
                ? ''
                : (single.sourceHasAudio ? l.detachAlready : l.detachNoAudio),
            child: OutlinedButton.icon(
              key: const ValueKey('detach-audio'),
              onPressed: single.canDetachAudio
                  ? () async {
                      final id = await ctrl.detachAudio(single.id);
                      if (id != null) ctrl.select({id});
                    }
                  : null,
              icon: const Icon(Icons.call_split, size: 16),
              label: Text(l.detachAudio),
            ),
          ),
          const SizedBox(height: AcSpace.s2),
          Text(
            l.detachAudioHint,
            style: t.text.caption.copyWith(color: t.colors.text3),
          ),
        ],
      ],
    );
  }
}

/// Inspector opened as the phone bottom sheet; [AcPanel] around it.
class ClipInspectorSheet extends StatelessWidget {
  const ClipInspectorSheet({
    super.key,
    required this.projectId,
    required this.state,
  });

  final String projectId;
  final EditorState state;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Material(
      color: t.colors.surface1,
      elevation: 8,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AcRadius.xl)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ClipInspector(projectId: projectId, state: state, compact: true),
    );
  }
}
