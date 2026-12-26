// Right column of the review: the open proposal: its title, edges, cuts and
// length (talkshow-auto.html A3-7..9, C9).

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/presentation/inspector/inspector_fields.dart'
    show formatDecimal;
import '../application/review_controller.dart';
import '../application/review_player.dart';
import '../application/talkshow_controller.dart';
import '../domain/review.dart';
import '../domain/times.dart';
import 'talkshow_text.dart';

class ReviewDetail extends ConsumerWidget {
  const ReviewDetail({
    super.key,
    required this.id,
    required this.titleFocus,
    required this.onStep,
    required this.onSeek,
    required this.onAutoTitle,
    required this.onHear,
  });

  final String id;
  final FocusNode titleFocus;

  /// To the next (1) or previous (-1) proposal of the list.
  final ValueChanged<int> onStep;
  final ValueChanged<int> onSeek;
  final VoidCallback onAutoTitle;
  final ValueChanged<ClipEdge> onHear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final (review, clip, edge) = ref.watch(
      reviewControllerProvider(id).select((s) => (s.review, s.current, s.edge)),
    );
    final ctrl = ref.read(reviewControllerProvider(id).notifier);
    final c = clip;
    if (c == null) {
      return AcEmptyState(
        icon: Icons.touch_app_outlined,
        title: l.tsPaneDetail,
        description: l.tsDetailNone,
      );
    }
    final ui = ref.watch(reviewUiProvider(id));
    final limit = ref.watch(
      talkshowControllerProvider.select(
        (s) => (s[id]?.rules?['maxSelected'] as num?)?.round(),
      ),
    );
    final row = review.clips.where((x) => x.list == c.list).toList();
    final grey = t.text.caption.copyWith(color: t.colors.text3);
    final flags = clipFlags(l, c, maxClipFl: review.maxClipFl, limit: limit);
    String seconds(int fl) => formatDecimal(context, Flicks.toSeconds(fl), 1);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AcSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l.tsDetail(
                    row.indexWhere((x) => x.id == c.id) + 1,
                    row.length,
                  ),
                  key: const ValueKey('rv-detail'),
                  style: t.text.titleS,
                ),
              ),
              AcIconButton(
                icon: Icons.chevron_left,
                tooltip: l.tsPrev,
                shortcut: '↑',
                onPressed: () => onStep(-1),
              ),
              AcIconButton(
                icon: Icons.chevron_right,
                tooltip: l.tsNext,
                shortcut: '↓',
                onPressed: () => onStep(1),
              ),
            ],
          ),
          if (c.list == ProposalList.dropped) ...[
            const SizedBox(height: AcSpace.s3),
            AcNoteBox(
              reasonText(l, c.reason),
              color: t.colors.info,
              action: TextButton(
                onPressed: () => ctrl.apply((r) => r.restore(c.id)),
                child: Text(l.tsRestore),
              ),
            ),
          ],
          if (flags.isNotEmpty) ...[
            const SizedBox(height: AcSpace.s3),
            Wrap(
              spacing: AcSpace.s2,
              runSpacing: AcSpace.s2,
              children: [for (final f in flags) FlagChip(f)],
            ),
          ],
          const SizedBox(height: AcSpace.s5),
          Row(
            children: [
              Expanded(child: Text(l.tsTitleLabel, style: t.text.label)),
              const AcKbd('F2'),
            ],
          ),
          const SizedBox(height: AcSpace.s2),
          _TitleField(
            key: ValueKey('title-${c.id}'),
            id: id,
            clip: c,
            focus: titleFocus,
          ),
          Wrap(
            spacing: AcSpace.s2,
            children: [
              TextButton.icon(
                key: const ValueKey('rv-auto-title'),
                onPressed: onAutoTitle,
                icon: const Icon(Icons.auto_awesome, size: 14),
                label: Text(l.tsTitleAuto),
              ),
              if (c.edited.contains(Edited.title) && !c.manual)
                TextButton(
                  key: const ValueKey('rv-title-reset'),
                  onPressed: () => ctrl.apply((r) => r.resetTitle(c.id)),
                  child: Text(l.tsTitleReset),
                ),
            ],
          ),
          if (c.question?.text case final heard? when heard.isNotEmpty)
            Text(l.tsHeard(heard), style: grey),
          const SizedBox(height: AcSpace.s5),
          for (final e in ClipEdge.values)
            _EdgeRow(
              id: id,
              clip: c,
              edge: e,
              active: edge == e,
              onHear: () => onHear(e),
            ),
          if ((c.edited.contains(Edited.edges) ||
                  c.edited.contains(Edited.cuts)) &&
              !c.manual)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('rv-edges-reset'),
                onPressed: () => ctrl.apply((r) => r.resetEdges(c.id)),
                child: Text(l.tsTitleReset),
              ),
            ),
          const SizedBox(height: AcSpace.s5),
          Text(l.tsCuts(c.cuts.length), style: t.text.label),
          const SizedBox(height: AcSpace.s2),
          for (final (i, x) in c.cuts.indexed)
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () {
                      ref.read(reviewUiProvider(id).notifier).setRange(x.span);
                      onSeek(x.startFl);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: AcSpace.s2),
                      child: Text(
                        '${hmsText(x.startFl)} · ${seconds(x.lengthFl)} s · '
                        '${cutText(l, x.reason)}',
                        overflow: TextOverflow.ellipsis,
                        style: t.text.caption.copyWith(
                          color: ui.range == x.span
                              ? t.colors.accent
                              : t.colors.text2,
                        ),
                      ),
                    ),
                  ),
                ),
                AcIconButton(
                  key: ValueKey('rv-cut-remove-$i'),
                  icon: Icons.close,
                  tooltip: l.tsCutRemove,
                  onPressed: () => ctrl.apply(
                    (r) => r.setCuts(c.id, [
                      for (final o in c.cuts)
                        if (o != x) o,
                    ]),
                  ),
                ),
              ],
            ),
          Text(l.tsCutsHint, style: grey),
          const SizedBox(height: AcSpace.s5),
          Row(
            children: [
              Expanded(child: Text(l.tsLength, style: t.text.label)),
              Text(
                lengthText(c.durationFl),
                key: const ValueKey('rv-length'),
                style: t.text.monoS.copyWith(
                  color: c.durationFl > review.maxClipFl
                      ? t.colors.warning
                      : t.colors.text1,
                ),
              ),
            ],
          ),
          if (c.cutFl > 0)
            Text(
              l.tsLengthNote(lengthText(c.span.lengthFl), seconds(c.cutFl)),
              style: grey,
            ),
          if (c.manual) ...[
            const SizedBox(height: AcSpace.s5),
            OutlinedButton(
              key: const ValueKey('rv-remove-manual'),
              onPressed: () => ctrl.apply((r) => r.removeManual(c.id)),
              child: Text(l.tsRemoveManual),
            ),
          ],
        ],
      ),
    );
  }
}

/// Typing is one undo step, from getting the focus to losing it.
class _TitleField extends ConsumerStatefulWidget {
  const _TitleField({
    super.key,
    required this.id,
    required this.clip,
    required this.focus,
  });

  final String id;
  final ReviewClip clip;
  final FocusNode focus;

  @override
  ConsumerState<_TitleField> createState() => _TitleFieldState();
}

class _TitleFieldState extends ConsumerState<_TitleField> {
  late final _text = TextEditingController(text: widget.clip.title);
  late final ReviewController _ctrl = ref.read(
    reviewControllerProvider(widget.id).notifier,
  );

  @override
  void initState() {
    super.initState();
    widget.focus.addListener(_focus);
  }

  @override
  void didUpdateWidget(_TitleField old) {
    super.didUpdateWidget(old);
    if (_text.text.trimRight() != widget.clip.title) {
      _text.text = widget.clip.title;
    }
  }

  @override
  void dispose() {
    widget.focus.removeListener(_focus);
    _text.dispose();
    super.dispose();
  }

  void _focus() =>
      widget.focus.hasFocus ? _ctrl.beginGesture() : _ctrl.endGesture();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return TextField(
      key: const ValueKey('rv-title'),
      controller: _text,
      focusNode: widget.focus,
      minLines: 2,
      maxLines: 2,
      style: t.text.body,
      inputFormatters: [
        // Two lines at most (CLAUDE.md 2026-12-16).
        TextInputFormatter.withFunction(
          (old, now) => '\n'.allMatches(now.text).length > 1 ? old : now,
        ),
      ],
      decoration: InputDecoration(hintText: l.tsTitleHint),
      onChanged: (v) => unawaited(_ctrl.setTitle(widget.clip.id, v)),
    );
  }
}

class _EdgeRow extends ConsumerStatefulWidget {
  const _EdgeRow({
    required this.id,
    required this.clip,
    required this.edge,
    required this.active,
    required this.onHear,
  });

  final String id;
  final ReviewClip clip;
  final ClipEdge edge;
  final bool active;
  final VoidCallback onHear;

  @override
  ConsumerState<_EdgeRow> createState() => _EdgeRowState();
}

class _EdgeRowState extends ConsumerState<_EdgeRow> {
  late final _text = TextEditingController(text: hmsMsText(_fl));
  final _focus = FocusNode();
  bool _bad = false;

  int get _fl =>
      widget.edge == ClipEdge.start ? widget.clip.startFl : widget.clip.endFl;

  ReviewController get _ctrl =>
      ref.read(reviewControllerProvider(widget.id).notifier);

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (_focus.hasFocus) {
        _ctrl.switchEdge(widget.edge);
      } else {
        _commit();
      }
    });
  }

  @override
  void didUpdateWidget(_EdgeRow old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus) _text.text = hmsMsText(_fl);
  }

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  void _commit() {
    if (!mounted || _text.text == hmsMsText(_fl)) return;
    final v = parseHms(_text.text);
    setState(() => _bad = v == null);
    if (v != null) {
      _ctrl.moveEdge(widget.clip.id, widget.edge, v);
      _text.text = hmsMsText(_fl);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final start = widget.edge == ClipEdge.start;
    return Padding(
      padding: const EdgeInsets.only(bottom: AcSpace.s2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 56,
                child: InkWell(
                  onTap: () => _ctrl.switchEdge(widget.edge),
                  child: Text(
                    start ? l.tsEdgeStart : l.tsEdgeEnd,
                    style: t.text.label.copyWith(
                      color: widget.active ? t.colors.accent : t.colors.text2,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: TextField(
                  key: ValueKey('rv-edge-${widget.edge.name}'),
                  controller: _text,
                  focusNode: _focus,
                  style: t.text.monoS,
                  onSubmitted: (_) => _commit(),
                  decoration: InputDecoration(
                    isDense: true,
                    enabledBorder: widget.active
                        ? OutlineInputBorder(
                            borderSide: BorderSide(color: t.colors.accent),
                          )
                        : null,
                  ),
                ),
              ),
              AcIconButton(
                icon: Icons.my_location,
                tooltip: l.tsAtPlayhead,
                shortcut: start ? 'I' : 'O',
                onPressed: () => _ctrl.moveEdge(
                  widget.clip.id,
                  widget.edge,
                  ref.read(reviewControllerProvider(widget.id)).playheadFl,
                ),
              ),
              AcIconButton(
                icon: Icons.hearing,
                tooltip: l.tsHear,
                shortcut: 'P',
                onPressed: widget.onHear,
              ),
            ],
          ),
          if (_bad)
            Text(
              l.tsEdgeBad,
              style: t.text.caption.copyWith(color: t.colors.danger),
            ),
        ],
      ),
    );
  }
}

/// Picture, mode and transport (A3-6).
class ReviewPreview extends ConsumerStatefulWidget {
  const ReviewPreview({
    super.key,
    required this.id,
    required this.onSeek,
    required this.onMode,
    required this.onToggle,
  });

  final String id;
  final ValueChanged<int> onSeek;
  final ValueChanged<PlayerMode> onMode;
  final VoidCallback onToggle;

  @override
  ConsumerState<ReviewPreview> createState() => _ReviewPreviewState();
}

class _ReviewPreviewState extends ConsumerState<ReviewPreview>
    with SingleTickerProviderStateMixin {
  late final _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final step = now - _last;
    _last = now;
    final at = ref.read(reviewPlayerProvider(widget.id).notifier).tick(step);
    ref.read(reviewControllerProvider(widget.id).notifier).setPlayhead(at);
    ref.read(reviewUiProvider(widget.id).notifier).follow(at);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    ref.listen(reviewPlayerProvider(widget.id).select((p) => p.playing), (
      _,
      playing,
    ) {
      _last = Duration.zero;
      if (playing && !_ticker.isActive) unawaited(_ticker.start());
      if (!playing && _ticker.isActive) _ticker.stop();
    });
    final p = ref.watch(reviewPlayerProvider(widget.id));
    final player = ref.read(reviewPlayerProvider(widget.id).notifier);
    final (clip, playhead) = ref.watch(
      reviewControllerProvider(widget.id)
          .select((s) => (s.current, s.playheadFl)),
    );
    final highlight = p.mode == PlayerMode.highlight;
    final frame = Flicks.perSecond ~/ 30;

    Widget picture(BoxConstraints box) {
      final ratio = highlight ? 9 / 16 : 16 / 9;
      final dpr = MediaQuery.devicePixelRatioOf(context);
      var w = box.maxWidth, h = box.maxWidth / ratio;
      if (h > box.maxHeight) (w, h) = (box.maxHeight * ratio, box.maxHeight);
      if (p.texture != null && w > 0) {
        final size = ((w * dpr).round(), (h * dpr).round());
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) player.resize(size.$1, size.$2);
        });
      }
      return SizedBox(
        width: w,
        height: h,
        child: ColoredBox(
          color: Colors.black,
          child: p.texture != null
              ? Texture(
                  key: const ValueKey('rv-texture'),
                  textureId: p.texture!.textureId,
                  filterQuality: FilterQuality.medium,
                )
              : Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AcSpace.s3),
                    child: Text(
                      p.simulated ? l.tsNoPicture : '',
                      textAlign: TextAlign.center,
                      style: t.text.caption.copyWith(color: Colors.white70),
                    ),
                  ),
                ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(AcSpace.s3),
          child: SegmentedButton<PlayerMode>(
            key: const ValueKey('rv-mode'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: PlayerMode.highlight,
                label: Text(l.tsModeHl),
                enabled: clip != null,
              ),
              ButtonSegment(value: PlayerMode.source, label: Text(l.tsModeSrc)),
            ],
            selected: {p.mode},
            onSelectionChanged: (s) => widget.onMode(s.first),
          ),
        ),
        if (p.error case final e?)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
            child: AcNoteBox(
              l.tsPreviewFailed(talkshowError(l, e)),
              color: t.colors.danger,
            ),
          ),
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
              LayoutBuilder(builder: (_, box) => Center(child: picture(box))),
              if (p.building)
                Positioned(top: AcSpace.s3, child: AcChip(l.tsBuilding))
              else if (highlight && p.pieces.length > 1)
                Positioned(
                  top: AcSpace.s3,
                  child: AcChip(
                    l.tsPiece(
                      p.pieceAt(playhead),
                      p.pieces.length,
                      p.pieces.length - 1,
                    ),
                  ),
                ),
            ],
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (highlight) ...[
                Text(
                  '${lengthText(lineAt(p.pieces, playhead))} / '
                  '${lengthText(p.lengthFl)}',
                  style: t.text.monoS.copyWith(color: t.colors.text2),
                ),
                const SizedBox(width: AcSpace.s3),
              ],
              Text(
                l.tsPos(hmsText(playhead)),
                key: const ValueKey('rv-position'),
                style: t.text.monoS,
              ),
              const SizedBox(width: AcSpace.s4),
              AcIconButton(
                icon: Icons.first_page,
                tooltip: l.tsToStart,
                onPressed: clip == null
                    ? null
                    : () => widget.onSeek(clip.startFl),
              ),
              AcIconButton(
                icon: Icons.chevron_left,
                tooltip: l.tsFrameBack,
                shortcut: '←',
                onPressed: () => widget.onSeek(playhead - frame),
              ),
              AcIconButton(
                key: const ValueKey('rv-play'),
                icon: p.playing ? Icons.pause : Icons.play_arrow,
                tooltip: l.tsPlay,
                shortcut: 'Space',
                onPressed: p.pieces.isEmpty ? null : widget.onToggle,
              ),
              AcIconButton(
                icon: Icons.chevron_right,
                tooltip: l.tsFrameNext,
                shortcut: '→',
                onPressed: () => widget.onSeek(playhead + frame),
              ),
              AcIconButton(
                icon: Icons.last_page,
                tooltip: l.tsToEnd,
                onPressed: clip == null
                    ? null
                    : () => widget.onSeek(clip.endFl),
              ),
            ],
          ),
        ),
        const SizedBox(height: AcSpace.s2),
      ],
    );
  }
}
