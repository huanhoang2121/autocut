// "Vùng nhạc" (F-055, m2-inspector.html S5/P5): right panel on computers,
// tray on phones, for the selected regions.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../captions/presentation/caption_actions.dart'
    show captionTime, parseCaptionTime;
import '../../editor/application/editor_controller.dart';
import '../../editor/presentation/inspector/inspector_fields.dart';
import '../application/region_edit.dart';
import '../application/region_ui.dart';
import '../domain/music_region.dart';
import 'region_actions.dart';

int _ms(int fl) => (Flicks.toSeconds(fl) * 1000).round();

class MusicRegionPanel extends ConsumerWidget {
  const MusicRegionPanel({
    super.key,
    required this.projectId,
    this.compact = false,
  });

  final String projectId;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final regions = ref.watch(selectedRegionsProvider(projectId));
    final timeline = ref.watch(
      editorControllerProvider(projectId).select((s) => s.value?.timeline),
    );
    if (regions.isEmpty || timeline == null) return const SizedBox.shrink();
    final act = RegionActions(context, ref, projectId);
    final edit = ref.read(regionEditorProvider(projectId));
    final ui = ref.read(regionUiProvider(projectId).notifier);
    final one = regions.length == 1 ? regions.single : null;
    final music = regions.every((m) => m.region.isMusic);
    final words = regions.every((m) => !m.region.isMusic);
    final note = t.text.caption.copyWith(color: t.colors.text3);

    T? same<T>(T Function(TimelineMute m) of) {
      final v = of(regions.first);
      return regions.every((m) => of(m) == v) ? v : null;
    }

    final mode = same((m) => m.region.style.mode);
    final percent = same((m) => m.region.style.percent);
    final fade = same((m) => _ms(m.region.fadeFl));
    final replacement = one == null ? null : timeline.musicOf(one);

    final purpose = InspectorRow(
      label: l.mregPurpose,
      child: SegmentedButton<bool>(
        key: const ValueKey('region-purpose'),
        showSelectedIcon: false,
        emptySelectionAllowed: true,
        segments: [
          ButtonSegment(
            value: false,
            label: Text(
              l.railBannedWords,
              key: const ValueKey('region-purpose-word'),
            ),
          ),
          ButtonSegment(
            value: true,
            label: Text(
              l.mregMusic,
              key: const ValueKey('region-purpose-music'),
            ),
          ),
        ],
        selected: {if (music) true else if (words) false},
        onSelectionChanged: (v) {
          if (v.isEmpty) return;
          act.update(
            [
              for (final m in regions)
                if (m.region.isMusic != v.single) m,
            ],
            {'purpose': v.single ? 'music' : 'word'},
          );
        },
      ),
    );

    final style = InspectorRow(
      label: l.mregStyle,
      child: SegmentedButton<String>(
        key: const ValueKey('region-mode'),
        showSelectedIcon: false,
        emptySelectionAllowed: true,
        segments: [
          for (final (v, label) in [
            ('mute', l.muteSilence),
            ('reduce', l.mregReduce),
          ])
            ButtonSegment(
              value: v,
              label: Text(label, key: ValueKey('region-mode-$v')),
            ),
        ],
        selected: {?mode},
        onSelectionChanged: (v) {
          if (v.isNotEmpty) act.update(regions, {'mode': v.single});
        },
      ),
    );

    final kept = InspectorRow(
      label: l.mregLeft,
      child: _SliderField(
        key: const ValueKey('region-percent'),
        value: percent,
        max: 50,
        step: 5,
        suffix: '%',
        onCommit: (v) =>
            act.update(regions, {'mode': 'reduce', 'percent': v.round()}),
      ),
    );

    final buttons = Row(
      spacing: AcSpace.s3,
      children: [
        for (final (key, text, hint, run) in [
          (
            'region-replace',
            l.mregReplace,
            one == null ? l.mregPickOne : 'R',
            one == null ? null : act.replace,
          ),
          (
            'region-listen',
            l.mregListen,
            '${l.mregListenHint}  P · ${l.mregOriginalHint}  Q',
            act.listen,
          ),
        ])
          Expanded(
            child: Tooltip(
              message: hint,
              child: SizedBox(
                height: compact ? AcLayout.mobileTouchTarget : null,
                child: OutlinedButton(
                  key: ValueKey(key),
                  onPressed: run,
                  child: Text(text, overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ),
      ],
    );

    final overlapping = one == null || !music
        ? 0
        : timeline.allRegions
              .where(
                (m) =>
                    !m.region.isMusic &&
                    m.clip.id == one.clip.id &&
                    m.startFl < one.endFl &&
                    m.endFl > one.startFl,
              )
              .length;

    final times = one == null
        ? null
        : Column(
            children: [
              for (final (label, name, atStart) in [
                (l.mregStart, 'start', true),
                (l.mregEnd, 'end', false),
              ])
                InspectorRow(
                  label: label,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _TimeField(
                      key: ValueKey('region-$name'),
                      value: atStart ? one.startFl : one.endFl,
                      onCommit: (fl) {
                        final least = music ? minMusicRegionFl : 0;
                        final a = atStart
                            ? fl.clamp(
                                one.clip.startFl,
                                (one.endFl - least).clamp(
                                  one.clip.startFl,
                                  one.clip.endFl,
                                ),
                              )
                            : one.startFl;
                        final b = atStart
                            ? one.endFl
                            : fl.clamp(
                                (one.startFl + least).clamp(
                                  one.clip.startFl,
                                  one.clip.endFl,
                                ),
                                one.clip.endFl,
                              );
                        if ((a, b) != (one.startFl, one.endFl)) {
                          act.setTimes(one, a, b);
                        }
                      },
                    ),
                  ),
                ),
            ],
          );

    final fades = InspectorRow(
      label: l.mregFade,
      child: Tooltip(
        message: l.mregFadeNote,
        child: _SliderField(
          key: const ValueKey('region-fade'),
          value: fade?.toDouble(),
          max: 2000,
          step: 50,
          suffix: 'ms',
          onCommit: (v) =>
              act.update(regions, {'fadeFl': Flicks.fromSeconds(v / 1000)}),
        ),
      ),
    );

    final delete = TextButton(
      key: const ValueKey('region-delete'),
      onPressed: act.remove,
      style: TextButton.styleFrom(
        foregroundColor: t.colors.danger,
        minimumSize: Size(0, compact ? AcLayout.mobileTouchTarget : 32),
      ),
      child: Text(
        one == null ? l.mregDeleteMany('${regions.length}') : l.mregDelete,
      ),
    );

    const gap = SizedBox(height: AcSpace.s3);
    final replaced = replacement == null
        ? null
        : _Replacement(
            music: replacement,
            onChange: act.replace,
            onClear: () => edit.clearMusic(one!),
            onLoop: (v) => edit.setLoop(replacement.clip.id, loop: v),
            onRealign: () => edit.realign(one!),
          );
    final warning = mode == 'reduce'
        ? Text(
            l.mregReduceRisk,
            key: const ValueKey('region-reduce-risk'),
            style: t.text.caption.copyWith(color: t.colors.warning),
          )
        : null;

    final List<Widget> rows;
    if (!music) {
      rows = [
        ?times,
        purpose,
        Text(words ? l.mregWordNote : l.mregMixed, style: note),
        gap,
        delete,
      ];
    } else if (compact) {
      // What is used most is in sight without scrolling.
      rows = [
        style,
        if (mode == 'reduce') kept,
        gap,
        buttons,
        gap,
        if (replaced != null) ...[replaced, gap],
        ?warning,
        fades,
        ?times,
        purpose,
        if (overlapping > 0) Text(l.mregOverlap('$overlapping'), style: note),
        gap,
        const _VoiceWarning(),
        gap,
        delete,
      ];
    } else {
      rows = [
        ?times,
        purpose,
        style,
        if (mode == 'reduce') ...[kept, ?warning],
        fades,
        if (overlapping > 0) Text(l.mregOverlap('$overlapping'), style: note),
        gap,
        if (replaced != null) ...[replaced, gap],
        buttons,
        gap,
        const _VoiceWarning(),
        gap,
        delete,
      ];
    }

    return Column(
      key: const ValueKey('region-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            t.panelPadding,
            compact ? AcSpace.s2 : AcSpace.s4,
            AcSpace.s2,
            compact ? 0 : AcSpace.s2,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  one == null
                      ? music
                            ? l.mregMany('${regions.length}')
                            : l.mregManyMixed('${regions.length}')
                      : music
                      ? '${l.toolMusicRegion} ♫'
                      : l.toolMuteWord,
                  key: const ValueKey('region-title'),
                  style: t.text.titleS,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (one != null)
                Text(
                  '${formatDecimal(context, Flicks.toSeconds(one.durationFl), 2)} s',
                  key: const ValueKey('region-length'),
                  style: t.text.monoS.copyWith(color: t.colors.text2),
                ),
              if (music)
                AcIconButton(
                  key: const ValueKey('region-info'),
                  icon: Icons.info_outline,
                  tooltip: l.mregNoticeTitle,
                  onPressed: () => showRegionNotice(context, ref, again: true),
                ),
              AcIconButton(
                key: const ValueKey('region-close'),
                icon: Icons.close,
                tooltip: l.closeLabel,
                shortcut: 'Esc',
                onPressed: ui.clear,
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(compact ? AcSpace.s4 : t.panelPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: rows,
            ),
          ),
        ),
      ],
    );
  }
}

/// The song in the region, and what to do when it no longer fits.
class _Replacement extends StatelessWidget {
  const _Replacement({
    required this.music,
    required this.onChange,
    required this.onClear,
    required this.onLoop,
    required this.onRealign,
  });

  final RegionMusic music;
  final VoidCallback onChange;
  final VoidCallback onClear;
  final ValueChanged<bool> onLoop;
  final VoidCallback onRealign;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return Container(
      key: const ValueKey('region-music'),
      padding: const EdgeInsets.all(AcSpace.s3),
      decoration: BoxDecoration(
        border: Border.all(
          color: music.drift ? t.colors.warning : t.colors.border,
        ),
        borderRadius: BorderRadius.circular(AcRadius.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '⇄ ${music.clip.name}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.text.body,
          ),
          Wrap(
            children: [
              TextButton(
                key: const ValueKey('region-music-change'),
                onPressed: onChange,
                child: Text(l.mregChange),
              ),
              TextButton(
                key: const ValueKey('region-music-clear'),
                onPressed: onClear,
                child: Text(l.mregClear),
              ),
            ],
          ),
          if (music.short || music.clip.loop)
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                key: const ValueKey('region-music-loop'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: music.clip.loop,
                onChanged: onLoop,
                title: Text(l.mregLoop, style: t.text.bodyS),
              ),
            ),
          if (music.drift) ...[
            Text(
              l.mregDrift,
              style: t.text.caption.copyWith(color: t.colors.warning),
            ),
            const SizedBox(height: AcSpace.s2),
            OutlinedButton(
              key: const ValueKey('region-realign'),
              onPressed: onRealign,
              child: Text(l.mregRealign),
            ),
          ],
        ],
      ),
    );
  }
}

/// Voice goes with the music until the two can be told apart.
class _VoiceWarning extends StatelessWidget {
  const _VoiceWarning();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return Container(
      key: const ValueKey('region-voice-warning'),
      padding: const EdgeInsets.all(AcSpace.s3),
      decoration: BoxDecoration(
        border: Border.all(color: t.colors.warning),
        borderRadius: BorderRadius.circular(AcRadius.sm),
      ),
      child: Text.rich(
        TextSpan(
          text: '${l.mregVoice} ',
          children: [
            TextSpan(
              text: '${l.mregSplit} (${l.mregSoon})',
              style: TextStyle(color: t.colors.text3),
            ),
          ],
        ),
        style: t.text.bodyS,
      ),
    );
  }
}

/// Slider and number for the same value; letting go is one undo step.
class _SliderField extends StatefulWidget {
  const _SliderField({
    super.key,
    required this.value,
    required this.max,
    required this.step,
    required this.suffix,
    required this.onCommit,
  });

  /// Null = not the same in all regions.
  final double? value;
  final double max;
  final double step;
  final String suffix;
  final ValueChanged<double> onCommit;

  @override
  State<_SliderField> createState() => _SliderFieldState();
}

class _SliderFieldState extends State<_SliderField> {
  double? _drag;

  void _commit(double v) {
    final x = (v / widget.step).round() * widget.step;
    if (x != widget.value) widget.onCommit(x);
  }

  @override
  Widget build(BuildContext context) {
    final v = _drag ?? widget.value;
    return Row(
      children: [
        Expanded(
          child: Slider(
            value: (v ?? 0).clamp(0, widget.max).toDouble(),
            max: widget.max,
            divisions: (widget.max / widget.step).round(),
            onChanged: (v) => setState(() => _drag = v),
            onChangeEnd: (v) {
              setState(() => _drag = null);
              _commit(v);
            },
          ),
        ),
        NumberField(
          value: v,
          suffix: widget.suffix,
          step: widget.step,
          min: 0,
          max: widget.max,
          onCommit: _commit,
        ),
      ],
    );
  }
}

/// `m:ss.mmm`; ↑/↓ change it by 10 ms, Shift by 100.
class _TimeField extends StatefulWidget {
  const _TimeField({super.key, required this.value, required this.onCommit});

  final int value;
  final ValueChanged<int> onCommit;

  @override
  State<_TimeField> createState() => _TimeFieldState();
}

class _TimeFieldState extends State<_TimeField> {
  late final _text = TextEditingController(text: captionTime(widget.value));
  late final _focus = FocusNode()..addListener(_onFocus);

  void _onFocus() {
    if (!_focus.hasFocus) _commit();
  }

  @override
  void didUpdateWidget(_TimeField old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _text.text = captionTime(widget.value);
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocus)
      ..dispose();
    _text.dispose();
    super.dispose();
  }

  void _commit() {
    final shown = captionTime(widget.value);
    if (_text.text.trim() == shown) return;
    final v = parseCaptionTime(_text.text);
    // Comes back as the engine took it.
    _text.text = shown;
    if (v != null) widget.onCommit(v);
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final dir = switch (e.logicalKey) {
      LogicalKeyboardKey.arrowUp => 1,
      LogicalKeyboardKey.arrowDown => -1,
      _ => 0,
    };
    if (dir == 0) return KeyEventResult.ignored;
    final ms = HardwareKeyboard.instance.isShiftPressed ? 100 : 10;
    widget.onCommit(
      (widget.value + dir * ms * (Flicks.perSecond ~/ 1000)).clamp(0, 1 << 52),
    );
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return SizedBox(
      width: 112,
      height: t.controlHeight,
      child: Focus(
        onKeyEvent: _onKey,
        skipTraversal: true,
        child: TextField(
          controller: _text,
          focusNode: _focus,
          textAlign: TextAlign.right,
          style: t.text.monoS.copyWith(color: t.colors.text1),
          keyboardType: TextInputType.datetime,
          onSubmitted: (_) => _commit(),
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.symmetric(
              horizontal: AcSpace.s3,
              vertical: AcSpace.s2,
            ),
          ),
        ),
      ),
    );
  }
}

/// Phones: over the tracks two handles, here their length and "Tạo".
class RegionHandlesBar extends ConsumerWidget {
  const RegionHandlesBar({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final d = ref.watch(regionUiProvider(projectId).select((u) => u.draft));
    if (d == null) return const SizedBox.shrink();
    final size = WidgetStatePropertyAll(Size(72, AcLayout.mobileTouchTarget));
    return AcPanel(
      key: const ValueKey('region-handles'),
      border: const AcBorderSides(top: true),
      padding: const EdgeInsets.symmetric(horizontal: AcSpace.s4),
      child: Row(
        spacing: AcSpace.s3,
        children: [
          Expanded(
            child: Text(
              '${l.toolMusicRegion} ♫  '
              '${formatDecimal(context, Flicks.toSeconds(d.durationFl), 1)} s',
              style: t.text.body,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            key: const ValueKey('region-handles-cancel'),
            style: ButtonStyle(minimumSize: size),
            onPressed: () =>
                ref.read(regionUiProvider(projectId).notifier).setTool(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const ValueKey('region-handles-create'),
            style: ButtonStyle(minimumSize: size),
            onPressed: () =>
                RegionActions(context, ref, projectId).createFromHandles(),
            child: Text(l.mregCreateNow),
          ),
        ],
      ),
    );
  }
}
