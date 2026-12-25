// Motion tab of text clips (F-016, flows/F-016): how the text comes in and
// goes out. A tile applies its kind at once and plays it one time; the
// playhead stays where it is.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/arrow_grid.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/design_system/widgets.dart';
import '../../../../core/engine/engine_api.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../application/editor_controller.dart';
import '../../application/inspector_ui.dart';
import '../../application/playback_controller.dart';
import '../../domain/clip_look.dart';
import '../../domain/timeline_model.dart';
import 'inspector_fields.dart';

/// Text clips that can move: captions cannot.
List<TimelineClip> motionClips(
  TimelineModel timeline,
  Iterable<TimelineClip> clips,
) => [
  for (final c in clips)
    if (c.isText && timeline.trackById(c.trackId)?.kind == TrackKind.text) c,
];

/// Plays the way in or out of the selected text once (`P`): the clip under
/// the playhead, else the first one that moves.
bool tryMotion(WidgetRef ref, String projectId) {
  final s = ref.read(editorControllerProvider(projectId)).value;
  if (s == null) return false;
  final out = ref.read(inspectorUiProvider(projectId)).motionOut;
  final clips = [
    for (final c in motionClips(s.timeline, [
      for (final id in s.selection) ?s.timeline.clipById(id),
    ]))
      if (_running(c, out) > 0) c,
  ];
  if (clips.isEmpty) return false;
  final at = s.playheadFl;
  final c = clips.firstWhere(
    (c) => c.startFl <= at && at < c.endFl,
    orElse: () => clips.first,
  );
  // A little of the text standing still next to it.
  final still = Flicks.fromSeconds(0.3);
  final length = (_running(c, out) + still).clamp(0, c.durationFl);
  return ref
      .read(playbackControllerProvider(projectId).notifier)
      .playRange(
        out ? c.endFl - length : c.startFl,
        out ? c.endFl : c.startFl + length,
      );
}

int _running(TimelineClip c, bool out) {
  final m = out ? c.motionOut : c.motionIn;
  if (m == null || m.kind == MotionKind.unknown) return 0;
  return out ? c.motions.$2 : c.motions.$1;
}

class MotionTab extends ConsumerStatefulWidget {
  const MotionTab({
    super.key,
    required this.projectId,
    required this.state,
    required this.clips,
    this.others = false,
    this.compact = false,
  });

  final String projectId;
  final EditorState state;

  /// Text clips of the selection, at least one.
  final List<TimelineClip> clips;

  /// Clips of other kinds are selected too.
  final bool others;
  final bool compact;

  @override
  ConsumerState<MotionTab> createState() => _MotionTabState();
}

class _MotionTabState extends ConsumerState<MotionTab> {
  /// Tiles, in order; the first one is "none".
  static const _kinds = <MotionKind?>[
    null,
    MotionKind.fade,
    MotionKind.slide,
    MotionKind.zoom,
    MotionKind.type,
  ];

  /// Newest value of a slider drag not sent yet, and the one on its way.
  double? _unsent;
  Future<void>? _sending;
  MotionResult? _last;

  EditorController get _ctrl =>
      ref.read(editorControllerProvider(widget.projectId).notifier);
  bool get _out => ref.read(inspectorUiProvider(widget.projectId)).motionOut;
  List<String> get _ids => [for (final c in widget.clips) c.id];

  TextMotion? _of(TimelineClip c, [bool? out]) =>
      (out ?? _out) ? c.motionOut : c.motionIn;

  void _say(String text, {bool undo = false}) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: const ValueKey('motion-result'),
        content: Text(text),
        action: undo
            ? SnackBarAction(
                label: AppLocalizations.of(context).undoAction,
                onPressed: _ctrl.undo,
              )
            : null,
      ),
    );

  /// Tells what got less time than asked for.
  void _tell(MotionResult? r) {
    if (!mounted || r == null || r.limited.isEmpty) return;
    final l = AppLocalizations.of(context);
    if (widget.clips.length > 1) {
      _say(l.motionDoneLimited('${r.count}', '${r.limited.length}'));
      return;
    }
    String s(int fl) => formatDecimal(context, Flicks.toSeconds(fl), 2);
    _say(
      l.motionLimited(
        s(widget.clips.first.durationFl),
        s(r.limited.values.first),
      ),
    );
  }

  Future<void> _then(Future<MotionResult?> edit, {bool play = true}) async {
    final r = await edit;
    if (!mounted || r == null) return;
    _tell(r);
    if (play) tryMotion(ref, widget.projectId);
  }

  void _choose(MotionKind? kind) => _then(
    _ctrl.setMotion(_ids, out: _out, kind: kind),
    play: kind != null,
  );

  Future<void> _drain() async {
    while (_unsent != null && mounted) {
      final v = _unsent!;
      _unsent = null;
      _last = await _ctrl.tuneMotion(_ids, out: _out, seconds: v);
    }
    _sending = null;
  }

  Future<void> _applyToTrack() async {
    final l = AppLocalizations.of(context);
    final r = await _ctrl.applyMotionToTrack(widget.clips.first.id);
    if (!mounted || r == null) return;
    _say(
      r.limited.isEmpty
          ? l.motionDone('${r.count}')
          : l.motionDoneLimited('${r.count}', '${r.limited.length}'),
      undo: true,
    );
  }

  String _name(AppLocalizations l, TextMotion? m) => switch (m?.kind) {
    null => l.motionNone,
    MotionKind.slide => switch (m!.dir) {
      MotionDir.up => l.motionSlideUp,
      MotionDir.down => l.motionSlideDown,
      MotionDir.left => l.motionSlideLeft,
      MotionDir.right => l.motionSlideRight,
    },
    final k => _kindName(l, k),
  };

  String _kindName(AppLocalizations l, MotionKind? k) => switch (k) {
    null => l.motionNone,
    MotionKind.fade => l.motionFade,
    MotionKind.slide => l.motionSlide,
    MotionKind.zoom => l.motionZoom,
    MotionKind.type => l.motionType,
    MotionKind.unknown => l.motionOther,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final out = ref.watch(
      inspectorUiProvider(widget.projectId).select((u) => u.motionOut),
    );
    final clips = widget.clips;
    final single = clips.length == 1 ? clips.first : null;
    final first = _of(clips.first, out);
    final sameKind = clips.every((c) => _of(c, out)?.kind == first?.kind);
    final slides = [
      for (final c in clips)
        if (_of(c, out)?.kind == MotionKind.slide) _of(c, out)!.dir,
    ];
    final dir = slides.toSet().length == 1 ? slides.first : null;
    final moving = [
      for (final c in clips)
        if (_of(c, out) case final m? when m.kind != MotionKind.unknown) m,
    ];
    final length =
        moving.isNotEmpty &&
            moving.every((m) => m.durationFl == moving.first.durationFl)
        ? Flicks.toSeconds(moving.first.durationFl)
        : null;
    final note = t.text.caption.copyWith(color: t.colors.text3);

    String side(bool out) {
      final m = _of(clips.first, out);
      final same = clips.every(
        (c) => _of(c, out)?.kind == m?.kind && _of(c, out)?.dir == m?.dir,
      );
      final name = same ? _name(l, m) : '—';
      return out ? l.motionOut(name) : l.motionIn(name);
    }

    Widget tile(BuildContext context, int i) => Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          switch (_kinds[i]) {
            null => Icons.block,
            MotionKind.fade => Icons.gradient,
            MotionKind.slide => Icons.north,
            MotionKind.zoom => Icons.open_in_full,
            _ => Icons.keyboard_outlined,
          },
          size: 20,
          color: t.colors.text2,
        ),
        const SizedBox(height: AcSpace.s1),
        Text(
          _kindName(l, _kinds[i]),
          style: t.text.caption.copyWith(color: t.colors.text1),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
    Widget tiles(int columns, Size size) => ArrowGrid(
      key: const ValueKey('motion-tiles'),
      count: _kinds.length,
      columns: columns,
      cellSize: size,
      spacing: AcSpace.s3,
      selected: !sameKind || !_kinds.contains(first?.kind)
          ? null
          : _kinds.indexOf(first?.kind),
      labelOf: (i) => _kindName(l, _kinds[i]),
      keyOf: (i) => ValueKey('motion-kind-${_kinds[i]?.name ?? 'none'}'),
      onChosen: (i) => _choose(_kinds[i]),
      cell: tile,
    );

    Widget? running;
    if (single != null && moving.isNotEmpty) {
      final now = _running(single, out);
      if (now != moving.first.durationFl) {
        running = Text(
          l.motionRunning(formatDecimal(context, Flicks.toSeconds(now), 2)),
          key: const ValueKey('motion-running'),
          style: note,
        );
      }
    }
    final still = clips.every(
      (c) =>
          (c.text?.isTitle ?? false) &&
          c.motionIn == null &&
          c.motionOut == null,
    );

    return Column(
      key: const ValueKey('motion-tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.others)
          Padding(
            padding: const EdgeInsets.only(bottom: AcSpace.s3),
            child: Text(l.motionForTexts('${clips.length}'), style: note),
          ),
        SizedBox(
          height: widget.compact ? AcLayout.mobileTouchTarget : 32,
          child: SegmentedButton<bool>(
            key: const ValueKey('motion-side'),
            showSelectedIcon: false,
            style: const ButtonStyle(
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: AcSpace.s2),
              ),
            ),
            segments: [
              for (final o in [false, true])
                ButtonSegment(
                  value: o,
                  label: Text(
                    side(o),
                    key: ValueKey(o ? 'motion-side-out' : 'motion-side-in'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            selected: {out},
            onSelectionChanged: (v) => ref
                .read(inspectorUiProvider(widget.projectId).notifier)
                .showMotionOut(v.first),
          ),
        ),
        const SizedBox(height: AcSpace.s4),
        if (widget.compact)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: tiles(_kinds.length, const Size(72, 64)),
          )
        else
          LayoutBuilder(
            builder: (context, c) =>
                tiles(3, Size((c.maxWidth - AcSpace.s3 * 2) / 3 - 0.01, 64)),
          ),
        const SizedBox(height: AcSpace.s3),
        if (still)
          Text(
            l.motionTitleStill,
            key: const ValueKey('motion-title-still'),
            style: note,
          ),
        if (!sameKind) Text(l.valuesDiffer, style: note),
        if (clips.any((c) => _of(c, out)?.kind == MotionKind.unknown))
          Text(l.motionNewer, key: const ValueKey('motion-newer'), style: note),
        if (slides.isNotEmpty)
          InspectorRow(
            label: l.motionDirection,
            child: Row(
              spacing: AcSpace.s2,
              children: [
                for (final (d, icon, name) in [
                  (MotionDir.up, Icons.arrow_upward, l.motionUp),
                  (MotionDir.down, Icons.arrow_downward, l.motionDown),
                  (MotionDir.left, Icons.arrow_back, l.motionLeft),
                  (MotionDir.right, Icons.arrow_forward, l.motionRight),
                ])
                  AcIconButton(
                    key: ValueKey('motion-dir-${d.name}'),
                    icon: icon,
                    tooltip: name,
                    selected: d == dir,
                    onPressed: () =>
                        _then(_ctrl.tuneMotion(_ids, out: out, dir: d)),
                  ),
              ],
            ),
          ),
        if (moving.isNotEmpty)
          InspectorRow(
            label: l.motionLength,
            child: Row(
              children: [
                Expanded(
                  child: GestureSlider(
                    key: const ValueKey('motion-length-slider'),
                    value: length ?? TextMotion.minSeconds,
                    min: TextMotion.minSeconds,
                    max: TextMotion.maxSeconds,
                    divisions: 38,
                    onStart: () => _ctrl.beginGesture('Text motion'),
                    onChanged: (v) {
                      _unsent = v;
                      _sending ??= _drain();
                    },
                    onEnd: () async {
                      final ctrl = _ctrl;
                      await _sending;
                      await ctrl.endGesture();
                      _tell(_last);
                      _last = null;
                      if (mounted) tryMotion(ref, widget.projectId);
                    },
                  ),
                ),
                NumberField(
                  key: const ValueKey('motion-length-field'),
                  value: length,
                  text: length == null
                      ? null
                      : formatDecimal(context, length, 2),
                  suffix: 's',
                  width: 76,
                  min: TextMotion.minSeconds,
                  max: TextMotion.maxSeconds,
                  stepBy: (v, n) =>
                      ((v / TextMotion.stepSeconds).round() + n) *
                      TextMotion.stepSeconds,
                  onCommit: (v) =>
                      _then(_ctrl.tuneMotion(_ids, out: out, seconds: v)),
                ),
              ],
            ),
          ),
        ?running,
        const SizedBox(height: AcSpace.s4),
        Wrap(
          spacing: AcSpace.s3,
          runSpacing: AcSpace.s3,
          children: [
            Tooltip(
              message:
                  '${l.motionTry}  ${AcKbd.format('P', defaultTargetPlatform)}',
              child: OutlinedButton.icon(
                key: const ValueKey('motion-try'),
                onPressed: moving.isEmpty
                    ? null
                    : () => tryMotion(ref, widget.projectId),
                icon: const Icon(Icons.play_arrow, size: 16),
                label: Text(l.motionTry),
              ),
            ),
            if (single != null)
              TextButton(
                key: const ValueKey('motion-apply-track'),
                onPressed: _applyToTrack,
                child: Text(l.motionApplyToTrack),
              ),
          ],
        ),
      ],
    );
  }
}
