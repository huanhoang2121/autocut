// Speed tab of the inspector (F-009, flows/F-009): presets, number, log
// slider, fit to a duration. Every change is one undo step; the slider
// sends its value on release only.

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/design_system/widgets.dart';
import '../../../../core/engine/engine_api.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../application/editor_controller.dart';
import '../../application/inspector_ui.dart';
import '../../domain/clip_speed.dart';
import '../../domain/timeline_geometry.dart';
import '../../domain/timeline_model.dart';
import 'inspector_fields.dart';

/// "Âm 2": name of a track among those of its kind.
String trackName(AppLocalizations l, TimelineModel timeline, String trackId) {
  final track = timeline.trackById(trackId);
  if (track == null) return '';
  final same = timeline.tracks.where((x) => x.kind == track.kind);
  final n = same.toList().indexOf(track) + 1;
  return switch (track.kind) {
    TrackKind.main => l.trackMainLong,
    TrackKind.overlay => l.trackOverlayN(n),
    TrackKind.audio => l.trackAudioN(n),
    TrackKind.text => l.trackTextN(n),
    TrackKind.subtitle => l.trackSubtitle,
  };
}

class SpeedTab extends ConsumerStatefulWidget {
  const SpeedTab({
    super.key,
    required this.projectId,
    required this.state,
    required this.clips,
    this.compact = false,
  });

  final String projectId;
  final EditorState state;

  /// Selected clips; pictures and text among them are left alone.
  final List<TimelineClip> clips;
  final bool compact;

  @override
  ConsumerState<SpeedTab> createState() => _SpeedTabState();
}

class _SpeedTabState extends ConsumerState<SpeedTab> {
  final _field = FocusNode();

  /// Speed under the slider thumb, until the project has it.
  double? _live;
  bool _outOfRange = false;

  EditorController get _ctrl =>
      ref.read(editorControllerProvider(widget.projectId).notifier);

  List<TimelineClip> get _clips => [
    for (final c in widget.clips)
      if (c.hasSpeed) c,
  ];

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _say(String text, {bool undo = false}) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        action: undo
            ? SnackBarAction(
                label: AppLocalizations.of(context).undoAction,
                onPressed: _ctrl.undo,
              )
            : null,
      ),
    );

  String _x(double v) => ClipSpeed.text(
    v,
    comma: Localizations.localeOf(context).languageCode == 'vi',
  );

  void _moved(String? id) {
    if (id == null) return;
    final timeline = ref
        .read(editorControllerProvider(widget.projectId))
        .value
        ?.timeline;
    final clip = timeline?.clipById(id);
    if (clip == null) return;
    final l = AppLocalizations.of(context);
    _say(l.speedMoved(trackName(l, timeline!, clip.trackId)), undo: true);
  }

  Future<void> _apply(double wanted) async {
    final ids = [for (final c in _clips) c.id];
    final most = _ctrl.fastestSpeed(ids);
    final v = wanted > most ? most : wanted;
    if (v < wanted) _say(AppLocalizations.of(context).speedLimited(_x(v)));
    if (_outOfRange) setState(() => _outOfRange = false);
    if (_clips.every((c) => (c.speed - v).abs() < 1e-9)) return;
    final r = await _ctrl.setSpeed(ids, v);
    if (mounted) _moved(r.movedId);
  }

  Future<void> _release() async {
    final v = _live;
    if (v == null) return;
    await _apply(v);
    if (mounted) setState(() => _live = null);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    if (ref.watch(
      inspectorUiProvider(widget.projectId).select((u) => u.focusSpeed),
    )) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _field.requestFocus();
        ref.read(inspectorUiProvider(widget.projectId).notifier).speedFocused();
      });
    }
    final clips = _clips;
    final single = clips.length == 1 ? clips.first : null;
    final same = clips.every((c) => (c.speed - clips.first.speed).abs() < 1e-9);
    final speed = same ? clips.first.speed : null;
    final shown = _live ?? speed;
    final note = t.text.caption.copyWith(color: t.colors.text3);
    final audible = clips.any((c) => c.hasAudio);
    final pitch = clips.every((c) => c.keepPitch);

    Widget? sourceNote;
    if (shown != null && shown < 1) {
      final target = widget.state.timeline.fps.value;
      for (final c in clips) {
        if (c.kind != 'video') continue;
        final fps = widget.state.media
            .where((m) => m.id == c.mediaId)
            .firstOrNull
            ?.fps;
        if (fps == null || fps * shown >= target - 0.01) continue;
        sourceNote = Text(l.speedRepeats('${fps.round()}'), style: note);
        break;
      }
    }

    final presets = Column(
      children: [
        for (var row = 0; row < 2; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: AcSpace.s2),
            child: Row(
              spacing: AcSpace.s2,
              children: [
                for (final v in ClipSpeed.presets.skip(row * 4).take(4))
                  Expanded(
                    child: SizedBox(
                      height: widget.compact ? AcLayout.mobileTouchTarget : 30,
                      child: OutlinedButton(
                        key: ValueKey('speed-preset-${ClipSpeed.text(v)}'),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor: speed == v
                              ? t.colors.accentSoft
                              : null,
                        ),
                        onPressed: () => _apply(v),
                        child: Text('${_x(v)}x'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );

    void stepBy(int dir) {
      final n = HardwareKeyboard.instance.isShiftPressed ? dir * 10 : dir;
      _apply(ClipSpeed.step(speed ?? 1, n));
    }

    final number = InspectorRow(
      label: l.tabSpeed,
      child: Row(
        children: [
          AcIconButton(
            key: const ValueKey('speed-slower'),
            icon: Icons.remove,
            tooltip: l.speedSlower,
            onPressed: () => stepBy(-1),
          ),
          NumberField(
            key: const ValueKey('speed-field'),
            focusNode: _field,
            value: shown,
            text: shown == null ? null : _x(shown),
            suffix: 'x',
            width: 88,
            min: ClipSpeed.min,
            max: ClipSpeed.max,
            stepBy: ClipSpeed.step,
            onClamped: (_) => setState(() => _outOfRange = true),
            onCommit: (v) async {
              final out = _outOfRange;
              await _apply((v * 1000).roundToDouble() / 1000);
              if (mounted) setState(() => _outOfRange = out);
            },
          ),
          AcIconButton(
            key: const ValueKey('speed-faster'),
            icon: Icons.add,
            tooltip: l.speedFaster,
            onPressed: () => stepBy(1),
          ),
        ],
      ),
    );

    final slider = GestureDetector(
      onDoubleTap: () => _apply(1),
      child: GestureSlider(
        key: const ValueKey('speed-slider'),
        value: ClipSpeed.toSlider(shown ?? 1),
        min: 0,
        max: 1,
        onStart: () {},
        onChanged: (p) => setState(() => _live = ClipSpeed.fromSlider(p)),
        onEnd: _release,
      ),
    );

    final keepPitch = [
      if (audible) ...[
        Row(
          children: [
            Expanded(child: Text(l.speedKeepPitch, style: t.text.label)),
            Switch(
              key: const ValueKey('speed-pitch'),
              value: pitch,
              onChanged: (v) =>
                  _ctrl.setKeepPitch([for (final c in clips) c.id], v),
            ),
          ],
        ),
        if (shown != null && (shown < 0.5 || shown > 2))
          Text(l.speedDistorts, style: note),
      ],
    ];
    final fit = [
      if (single != null)
        _FitDuration(
          key: ValueKey('speed-fit-${single.id}'),
          clip: single,
          fps: widget.state.timeline.fps,
          format: _x,
          onApply: (fl) async {
            final r = await _ctrl.fitDuration(single.id, fl);
            if (mounted) _moved(r.movedId);
          },
        ),
    ];

    String? lasts;
    if (single != null && shown != null) {
      String s(double v) => formatDecimal(context, v, 1);
      final src = Flicks.toSeconds(single.srcLengthFl);
      lasts = shown == 1
          ? l.speedLastsSame(s(src))
          : l.speedLasts(s(src), s(src / shown));
    }

    return Column(
      key: const ValueKey('speed-tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        presets,
        number,
        if (_outOfRange)
          Text(
            l.speedRange,
            style: t.text.caption.copyWith(color: t.colors.warning),
          ),
        slider,
        if (lasts != null)
          Text(lasts, key: const ValueKey('speed-lasts'), style: note),
        if (!same) Text(l.valuesDiffer, style: note),
        ?sourceNote,
        const SizedBox(height: AcSpace.s4),
        if (widget.compact) ...[
          ...keepPitch,
          ...fit,
        ] else ...[
          ...fit,
          ...keepPitch,
        ],
      ],
    );
  }
}

/// "Vừa với thời lượng": the speed follows from the length wanted.
class _FitDuration extends StatefulWidget {
  const _FitDuration({
    super.key,
    required this.clip,
    required this.fps,
    required this.format,
    required this.onApply,
  });

  final TimelineClip clip;
  final FrameRate fps;
  final String Function(double speed) format;
  final Future<void> Function(int durationFl) onApply;

  @override
  State<_FitDuration> createState() => _FitDurationState();
}

class _FitDurationState extends State<_FitDuration> {
  late final _text = TextEditingController(text: _now);

  String _tc(double seconds) => formatTimecode(seconds, widget.fps);
  String get _now => _tc(Flicks.toSeconds(widget.clip.durationFl));

  double get _src => Flicks.toSeconds(widget.clip.srcLengthFl);
  double get _shortest => math.max(0.1, _src / ClipSpeed.max);
  double get _longest => _src / ClipSpeed.min;

  /// Reads the field itself: Enter may come before the next frame.
  void _apply() {
    final fl = parseTimecode(_text.text, widget.fps);
    if (fl == null || _text.text.trim() == _now) return;
    final want = Flicks.toSeconds(fl);
    if (want < _shortest - 1e-6 || want > _longest + 1e-6) return;
    widget.onApply(fl);
  }

  @override
  void didUpdateWidget(_FitDuration old) {
    super.didUpdateWidget(old);
    if (old.clip.durationFl != widget.clip.durationFl) _text.text = _now;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return ListenableBuilder(
      listenable: _text,
      builder: (context, _) {
        final want = Flicks.toSeconds(
          parseTimecode(_text.text, widget.fps) ?? 0,
        );
        final ok = want >= _shortest - 1e-6 && want <= _longest + 1e-6;
        final changed = ok && _text.text.trim() != _now;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.speedFit, style: t.text.label),
            const SizedBox(height: AcSpace.s2),
            Row(
              children: [
                SizedBox(
                  width: 116,
                  height: t.controlHeight,
                  child: TextField(
                    key: const ValueKey('speed-fit-field'),
                    controller: _text,
                    style: t.text.monoS.copyWith(color: t.colors.text1),
                    onSubmitted: (_) => _apply(),
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: AcSpace.s3,
                        vertical: AcSpace.s2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AcSpace.s3),
                OutlinedButton(
                  key: const ValueKey('speed-fit-apply'),
                  onPressed: changed ? _apply : null,
                  child: Text(l.speedApply),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: AcSpace.s2),
              child: Text(
                ok
                    ? '→ ${widget.format(_src / want)}x'
                    : l.speedFitRange(
                        // Rounded inwards: what is shown can be typed.
                        _tc(
                          (_shortest * widget.fps.value - 1e-6).ceil() /
                              widget.fps.value,
                        ),
                        _tc(_longest),
                      ),
                key: const ValueKey('speed-fit-note'),
                style: t.text.caption.copyWith(
                  color: ok ? t.colors.text3 : t.colors.warning,
                ),
              ),
            ),
            const SizedBox(height: AcSpace.s4),
          ],
        );
      },
    );
  }
}
