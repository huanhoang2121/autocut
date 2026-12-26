// Left column of the review: three tabs, filters, one row per proposal
// (talkshow-auto.html A3-4..5, C6, C7). No score of any kind is shown.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../application/review_controller.dart';
import '../application/talkshow_controller.dart';
import '../domain/review.dart';
import '../domain/times.dart';
import 'talkshow_text.dart';

class ReviewList extends ConsumerStatefulWidget {
  const ReviewList({
    super.key,
    required this.id,
    required this.onOpen,
    required this.onManual,
  });

  final String id;
  final ValueChanged<String> onOpen;
  final VoidCallback onManual;

  @override
  ConsumerState<ReviewList> createState() => _ReviewListState();
}

class _ReviewListState extends ConsumerState<ReviewList> {
  static const _row = 80.0;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// The open proposal stays in sight when the keys walk through the list.
  void _reveal(String? id) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !_scroll.hasClients || id == null) return;
    final ui = ref.read(reviewUiProvider(widget.id));
    final i = ref
        .read(reviewControllerProvider(widget.id))
        .review
        .clips
        .where(ui.shows)
        .toList()
        .indexWhere((c) => c.id == id);
    if (i < 0) return;
    final p = _scroll.position;
    final top = i * _row;
    if (top < p.pixels) {
      _scroll.jumpTo(top);
    } else if (top + _row > p.pixels + p.viewportDimension) {
      _scroll.jumpTo(top + _row - p.viewportDimension);
    }
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final ctrl = ref.read(reviewControllerProvider(widget.id).notifier);
    final (review, current) = ref.watch(
      reviewControllerProvider(widget.id)
          .select((s) => (s.review, s.currentId)),
    );
    ref.listen(
      reviewControllerProvider(widget.id).select((s) => s.currentId),
      (_, id) => _reveal(id),
    );
    final ui = ref.watch(reviewUiProvider(widget.id));
    final uiCtrl = ref.read(reviewUiProvider(widget.id).notifier);
    final limit = ref.watch(
      talkshowControllerProvider.select(
        (s) => (s[widget.id]?.rules?['maxSelected'] as num?)?.round(),
      ),
    );
    final inTab = [
      for (final c in review.clips)
        if (c.list == ui.tab) c,
    ];
    final rows = [
      for (final c in inTab)
        if (ui.shows(c)) c,
    ];
    final numbers = {for (final (i, c) in inTab.indexed) c.id: i + 1};

    Widget tab(ProposalList list, String text, String tip) => Expanded(
      child: Tooltip(
        message: tip,
        child: InkWell(
          key: ValueKey('rv-tab-${list.name}'),
          onTap: () => uiCtrl.setTab(list),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: AcSpace.s3),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: ui.tab == list ? t.colors.accent : t.colors.border,
                  width: 2,
                ),
              ),
            ),
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.text.label.copyWith(
                color: ui.tab == list ? t.colors.text1 : t.colors.text2,
              ),
            ),
          ),
        ),
      ),
    );

    Widget filter(ReviewFilter f, String text) => ChoiceChip(
      key: ValueKey('rv-filter-${f.name}'),
      label: Text(text, style: t.text.caption),
      visualDensity: VisualDensity.compact,
      showCheckmark: false,
      selected: ui.filter == f,
      onSelected: (_) => uiCtrl.setFilter(f),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AcSpace.s4,
            AcSpace.s2,
            AcSpace.s2,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l.tsProposals,
                  style: t.text.titleS,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton.icon(
                key: const ValueKey('rv-manual'),
                onPressed: widget.onManual,
                icon: const Icon(Icons.add, size: 16),
                label: Text(l.tsManualClip),
              ),
            ],
          ),
        ),
        Row(
          children: [
            tab(
              ProposalList.main,
              l.tsTabMain(review.count(ProposalList.main)),
              '',
            ),
            tab(
              ProposalList.short,
              l.tsTabShort(review.count(ProposalList.short)),
              l.tsTabShortTip,
            ),
            tab(
              ProposalList.dropped,
              l.tsTabDropped(review.count(ProposalList.dropped)),
              '',
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(AcSpace.s3),
          child: Wrap(
            spacing: AcSpace.s2,
            runSpacing: AcSpace.s2,
            children: [
              filter(ReviewFilter.all, l.tsFAll),
              filter(
                ReviewFilter.flagged,
                l.tsFFlagged(inTab.where((c) => c.needsLook).length),
              ),
              filter(
                ReviewFilter.unseen,
                l.tsFUnseen(inTab.where((c) => !c.seen).length),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: AcSpace.s4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l.tsPicked(
                    review.selected.length,
                    lengthText(review.selectedFl),
                  ),
                  key: const ValueKey('rv-picked'),
                  overflow: TextOverflow.ellipsis,
                  style: t.text.caption.copyWith(color: t.colors.text2),
                ),
              ),
              if (ui.tab != ProposalList.dropped && rows.isNotEmpty)
                TextButton(
                  key: const ValueKey('rv-pick-all'),
                  onPressed: () {
                    final on = rows.any((c) => !c.selected);
                    ctrl.apply((r) => r.selectMany(rows.map((c) => c.id), on));
                  },
                  child: Text(
                    rows.any((c) => !c.selected) ? l.tsPickAll : l.tsPickNone,
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AcSpace.s5),
                    child: Text(
                      inTab.isEmpty ? l.tsNoneHere : l.tsNoneFilter,
                      textAlign: TextAlign.center,
                      style: t.text.bodyS.copyWith(color: t.colors.text3),
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scroll,
                  itemExtent: _row,
                  itemCount: rows.length,
                  itemBuilder: (_, i) => _ProposalRow(
                    key: ValueKey('rv-row-${rows[i].id}'),
                    clip: rows[i],
                    number: numbers[rows[i].id]!,
                    current: rows[i].id == current,
                    flags: clipFlags(
                      l,
                      rows[i],
                      maxClipFl: review.maxClipFl,
                      limit: limit,
                    ),
                    onOpen: () => widget.onOpen(rows[i].id),
                    onToggle: () => ctrl.apply((r) => r.toggle(rows[i].id)),
                    onRestore: () => ctrl.apply((r) => r.restore(rows[i].id)),
                  ),
                ),
        ),
      ],
    );
  }
}

class _ProposalRow extends StatelessWidget {
  const _ProposalRow({
    super.key,
    required this.clip,
    required this.number,
    required this.current,
    required this.flags,
    required this.onOpen,
    required this.onToggle,
    required this.onRestore,
  });

  final ReviewClip clip;
  final int number;
  final bool current;
  final List<ClipFlag> flags;
  final VoidCallback onOpen;
  final VoidCallback onToggle;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final c = clip;
    final dropped = c.list == ProposalList.dropped;
    final heard = c.question?.text ?? '';
    final title = c.title.replaceAll('\n', ' ').trim();
    final dim = !dropped && !c.selected;
    return Material(
      color: current ? t.colors.accentSoft : Colors.transparent,
      child: InkWell(
        onTap: onOpen,
        child: Container(
          padding: const EdgeInsets.only(right: AcSpace.s3),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                width: 3,
                color: current ? t.colors.accent : Colors.transparent,
              ),
              bottom: BorderSide(color: t.colors.border),
            ),
          ),
          child: Row(
            children: [
              if (dropped)
                const SizedBox(width: AcSpace.s4)
              else
                Checkbox(
                  key: ValueKey('rv-check-${c.id}'),
                  value: c.selected,
                  onChanged: (_) => onToggle(),
                ),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.isNotEmpty
                          ? title
                          : heard.isNotEmpty
                          ? heard
                          : dropped
                          ? '—'
                          : l.tsFlNoTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.text.bodyS.copyWith(
                        fontWeight: c.seen ? null : FontWeight.w600,
                        color: dim ? t.colors.text2 : t.colors.text1,
                      ),
                    ),
                    const SizedBox(height: AcSpace.s1),
                    Row(
                      children: [
                        Flexible(
                          flex: 2,
                          child: Text(
                            '${number.toString().padLeft(2, '0')} · '
                            '${hmsText(c.startFl)} · ${lengthText(c.durationFl)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.text.monoS.copyWith(
                              fontSize: 11,
                              color: t.colors.text3,
                            ),
                          ),
                        ),
                        const SizedBox(width: AcSpace.s3),
                        if (dropped)
                          Expanded(
                            child: Text(
                              reasonText(l, c.reason),
                              overflow: TextOverflow.ellipsis,
                              style: t.text.caption.copyWith(
                                color: t.colors.text2,
                              ),
                            ),
                          )
                        else if (flags.isNotEmpty)
                          Expanded(
                            child: Tooltip(
                              message: flags.map((f) => f.text).join('\n'),
                              child: Row(
                                children: [
                                  Flexible(child: FlagChip(flags.first)),
                                  if (flags.length > 1)
                                    Text(
                                      ' +${flags.length - 1}',
                                      style: t.text.caption.copyWith(
                                        color: t.colors.text3,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (dropped)
                TextButton(
                  key: ValueKey('rv-restore-${c.id}'),
                  onPressed: onRestore,
                  child: Text(l.tsRestore),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The three lists of the review never scroll sideways; [AcPanel] around one.
class ReviewColumn extends StatelessWidget {
  const ReviewColumn({
    super.key,
    required this.width,
    required this.child,
    this.left = false,
  });

  final double width;
  final bool left;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: AcPanel(
      border: left
          ? const AcBorderSides(left: true)
          : const AcBorderSides(right: true),
      child: Material(type: MaterialType.transparency, child: child),
    ),
  );
}
