// "Fade" in the Audio tab (F-021, flows/F-021): fade in and out of the
// selected clips with sound.

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/engine/engine_api.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../application/editor_controller.dart';
import '../../application/inspector_ui.dart';
import '../../domain/timeline_geometry.dart';
import '../../domain/timeline_model.dart';
import 'inspector_fields.dart';

class FadeGroup extends ConsumerStatefulWidget {
  const FadeGroup({
    super.key,
    required this.projectId,
    required this.clips,
    this.compact = false,
  });

  final String projectId;

  /// Selected clips; those without sound are skipped and counted.
  final List<TimelineClip> clips;
  final bool compact;

  @override
  ConsumerState<FadeGroup> createState() => _FadeGroupState();
}

typedef _Fade = ({int count, int skipped, int? limitedFl});

class _FadeGroupState extends ConsumerState<FadeGroup> {
  static const _step = 0.05;

  /// Newest value of a slider drag not sent yet; one is on its way at a
  /// time, and all are in before the undo step is closed.
  double? _unsent;
  Future<void>? _sending;
  _Fade? _last;

  Future<void> _drain(bool atStart) async {
    while (_unsent != null && mounted) {
      final v = _unsent!;
      _unsent = null;
      _last = await _send(atStart, v);
    }
    _sending = null;
  }

  EditorController get _ctrl =>
      ref.read(editorControllerProvider(widget.projectId).notifier);

  Future<_Fade> _send(bool atStart, double seconds) {
    final fl = Flicks.fromSeconds((seconds / _step).round() * _step);
    return _ctrl.setFade(
      [for (final c in widget.clips) c.id],
      inFl: atStart ? fl : null,
      outFl: atStart ? null : fl,
    );
  }

  Future<void> _set(bool atStart, double seconds) async =>
      _tell(atStart, await _send(atStart, seconds));

  void _tell(bool atStart, _Fade r) {
    if (!mounted || r.count == 0) return;
    final l = AppLocalizations.of(context);
    final many = widget.clips.length > 1;
    final String text;
    if (many) {
      text = r.skipped == 0
          ? l.fadeDone('${r.count}')
          : l.fadeDoneSkipped('${r.count}', '${r.skipped}');
    } else if (r.limitedFl case final fl?) {
      final s = formatDecimal(context, Flicks.toSeconds(fl), 2);
      text = atStart ? l.fadeInLimited(s) : l.fadeOutLimited(s);
    } else {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          action: many
              ? SnackBarAction(label: l.undoAction, onPressed: _ctrl.undo)
              : null,
        ),
      );
  }

  Widget _row(bool atStart, List<TimelineClip> clips) {
    final l = AppLocalizations.of(context);
    int of(TimelineClip c) => atStart ? c.fadeInFl : c.fadeOutFl;
    final first = of(clips.first);
    final value = clips.every((c) => of(c) == first)
        ? Flicks.toSeconds(first)
        : null;
    final name = atStart ? 'in' : 'out';
    return InspectorRow(
      label: atStart ? l.fadeIn : l.fadeOut,
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onDoubleTap: () => _set(atStart, 0),
              // Square root scale: 0-1 s takes a third of it.
              child: GestureSlider(
                key: ValueKey('fade-$name-slider'),
                value: math.sqrt((value ?? 0) / 10),
                min: 0,
                max: 1,
                onStart: () => _ctrl.beginGesture('Fade'),
                onChanged: (p) {
                  _unsent = p * p * 10;
                  _sending ??= _drain(atStart);
                },
                onEnd: () async {
                  final ctrl = _ctrl;
                  await _sending;
                  await ctrl.endGesture();
                  final last = _last;
                  _last = null;
                  if (last != null) _tell(atStart, last);
                },
              ),
            ),
          ),
          NumberField(
            key: ValueKey('fade-$name-field'),
            value: value,
            text: value == null ? null : formatDecimal(context, value, 2),
            suffix: 's',
            width: 76,
            min: 0,
            max: 10,
            stepBy: (v, n) => ((v / _step).round() + n) * _step,
            onCommit: (v) => _set(atStart, v),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final clips = [
      for (final c in widget.clips)
        if (c.hasAudio) c,
    ];
    if (clips.isEmpty) return const SizedBox.shrink();
    final s = ref.watch(editorControllerProvider(widget.projectId)).value;
    final single = clips.length == 1 && widget.clips.length == 1
        ? clips.first
        : null;
    final note = t.text.caption.copyWith(color: t.colors.text3);
    String sec(int fl) => formatDecimal(context, Flicks.toSeconds(fl), 2);

    final notes = <Widget>[];
    if (single != null && s != null) {
      final (a, b) = single.fades;
      if (single.fadeInFl > 0 && a != single.fadeInFl) {
        notes.add(Text('${l.fadeIn}: ${l.fadeRunning(sec(a))}', style: note));
      }
      if (single.fadeOutFl > 0 && b != single.fadeOutFl) {
        notes.add(Text('${l.fadeOut}: ${l.fadeRunning(sec(b))}', style: note));
      }
      final track = s.timeline.trackById(single.trackId);
      final near = track?.clips ?? const <TimelineClip>[];
      final i = near.indexWhere((c) => c.id == single.id);
      bool touch(TimelineClip x, TimelineClip y) =>
          (y.startFl - x.endFl).abs() < Flicks.perSecond ~/ 100 &&
          x.hasAudio &&
          y.hasAudio &&
          x.fadeOutFl > 0 &&
          y.fadeInFl > 0;
      if ((i > 0 && touch(near[i - 1], single)) ||
          (i >= 0 && i + 1 < near.length && touch(single, near[i + 1]))) {
        notes.add(Text(l.fadeMeet, style: note));
      }
      final end = s.timeline.trackById('t_main')?.clips.lastOrNull?.endFl ?? 0;
      // Music has its own button for that.
      if (single.fadeOutFl > 0 &&
          end > 0 &&
          single.endFl > end &&
          !single.isMusic) {
        notes
          ..add(Text(l.fadePastEnd, style: note))
          ..add(
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('fade-match-end'),
                onPressed: single.startFl < end
                    ? () => _ctrl.trimClip(single.id, 'end', end - single.endFl)
                    : null,
                child: Text(l.fadeMatchEnd),
              ),
            ),
          );
      }
    }
    if (clips.any((c) => c.muted)) notes.add(Text(l.fadeMuted, style: note));

    final ui = ref.watch(inspectorUiProvider(widget.projectId));
    // A project never zoomed is shown at 50 px per second.
    final zoom = (s?.zoom ?? 1) > 1 ? s!.zoom : 50.0;
    final wide =
        single != null &&
        Flicks.toSeconds(single.durationFl) * zoom >= touchFadeMinWidth;

    return Column(
      key: const ValueKey('fade-group'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.fadeTitle, style: t.text.label),
        const SizedBox(height: AcSpace.s2),
        _row(true, clips),
        _row(false, clips),
        Wrap(
          spacing: AcSpace.s3,
          runSpacing: AcSpace.s2,
          children: [
            ActionChip(
              key: const ValueKey('fade-in-quick'),
              label: Text(l.fadeInChip(formatDecimal(context, 0.6, 1))),
              onPressed: () => _set(true, 0.6),
            ),
            ActionChip(
              key: const ValueKey('fade-out-quick'),
              label: Text(l.fadeOutChip(formatDecimal(context, 3.5, 1))),
              onPressed: () => _set(false, 3.5),
            ),
            if (widget.compact && single != null)
              FilterChip(
                key: const ValueKey('fade-drag'),
                showCheckmark: false,
                selected: ui.fadeDrag && wide,
                avatar: const Icon(Icons.swap_horiz, size: 16),
                label: Text(wide ? l.fadeDrag : l.fadeDragZoom),
                onSelected: wide
                    ? ref
                          .read(inspectorUiProvider(widget.projectId).notifier)
                          .setFadeDrag
                    : null,
              ),
          ],
        ),
        ...notes,
        const SizedBox(height: AcSpace.s4),
      ],
    );
  }
}
