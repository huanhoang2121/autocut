// "Phụ đề" panel (F-036, subtitles.html): progress of the recognition and the
// list of captions, edited without leaving the keyboard.

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/domain/timeline_model.dart';
import '../application/captions_controller.dart';
import 'caption_actions.dart';

const _rowHeight = 68.0;

class CaptionPanel extends ConsumerStatefulWidget {
  const CaptionPanel({super.key, required this.projectId});

  final String projectId;

  @override
  ConsumerState<CaptionPanel> createState() => _CaptionPanelState();
}

class _CaptionPanelState extends ConsumerState<CaptionPanel> {
  final _scroll = ScrollController();

  /// Row that takes the focus as soon as it is on screen.
  String? _focusId;

  EditorController get _c =>
      ref.read(editorControllerProvider(widget.projectId).notifier);
  CaptionActions get _act => CaptionActions(context, ref, widget.projectId);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _reveal(int i) {
    if (i < 0 || !_scroll.hasClients) return;
    final pos = _scroll.position;
    final top = i * _rowHeight;
    if (top >= pos.pixels &&
        top + _rowHeight <= pos.pixels + pos.viewportDimension) {
      return;
    }
    _scroll.jumpTo(
      (top - pos.viewportDimension / 3).clamp(0, pos.maxScrollExtent),
    );
  }

  void _next(List<TimelineClip> list, int i) {
    if (i + 1 >= list.length) return;
    _reveal(i + 1);
    setState(() => _focusId = list[i + 1].id);
  }

  Future<void> _merge(List<TimelineClip> list, int i) async {
    if (i + 1 >= list.length) return;
    await _c.execute({
      'cmd': 'captions.merge',
      'clipIds': [list[i].id, list[i + 1].id],
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final provider = editorControllerProvider(widget.projectId);
    // Not the whole state: it changes on every frame while playing.
    final timeline = ref.watch(provider.select((s) => s.value?.timeline));
    final selection = ref.watch(provider.select((s) => s.value?.selection));
    final playing = ref.watch(
      provider.select((s) {
        final v = s.value;
        return v?.timeline.tracks
            .where((t) => t.kind == TrackKind.subtitle)
            .firstOrNull
            ?.clipAt(v.playheadFl)
            ?.id;
      }),
    );
    final job = ref.watch(captionJobProvider(widget.projectId));
    ref.listen(provider.select((s) => s.value?.selection), (old, now) {
      if (now?.length != 1 || now!.single == old?.singleOrNull) return;
      final list = ref.read(provider).value?.timeline.captions ?? const [];
      _reveal(list.indexWhere((c) => c.id == now.single));
    });
    if (timeline == null) return const SizedBox.shrink();
    final list = timeline.captions;
    return AcPanel(
      key: const ValueKey('caption-panel'),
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
                    '${l.railSubtitles} (${list.length})',
                    style: t.text.titleS,
                  ),
                ),
                PopupMenuButton<void>(
                  key: const ValueKey('captions-menu'),
                  iconSize: t.iconSize,
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      key: const ValueKey('captions-import'),
                      onTap: _act.importSrt,
                      child: Text(l.capImport),
                    ),
                    PopupMenuItem(
                      key: const ValueKey('captions-export'),
                      enabled: list.isNotEmpty,
                      onTap: _act.exportSrt,
                      child: Text(l.capExport),
                    ),
                    PopupMenuItem(
                      key: const ValueKey('captions-replace'),
                      enabled: list.isNotEmpty,
                      onTap: _act.replace,
                      child: Text(l.capFindReplace),
                    ),
                    PopupMenuItem(
                      key: const ValueKey('captions-clear'),
                      enabled: list.isNotEmpty,
                      onTap: _act.clear,
                      child: Text(l.capClear),
                    ),
                    PopupMenuItem(
                      onTap: () => showTranscriptCache(context),
                      child: Text(l.capCacheTitle),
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
                Tooltip(
                  message: AcKbd.format('Mod+Shift+T', defaultTargetPlatform),
                  child: FilledButton(
                    key: const ValueKey('captions-generate'),
                    onPressed: job.running ? null : _act.generate,
                    child: Text(l.capAutoShort),
                  ),
                ),
                OutlinedButton(
                  key: const ValueKey('captions-add'),
                  onPressed: _act.add,
                  child: Text('＋ ${l.capAdd}'),
                ),
              ],
            ),
          ),
          if (job.running) _Progress(job: job, projectId: widget.projectId),
          const SizedBox(height: AcSpace.s3),
          Expanded(
            child: list.isEmpty
                ? job.running
                      ? const SizedBox.shrink()
                      : AcEmptyState(
                          icon: Icons.subtitles_outlined,
                          title: l.capEmpty,
                          description: l.capEmptyHint,
                        )
                : ListView.builder(
                    key: const ValueKey('caption-list'),
                    controller: _scroll,
                    itemCount: list.length,
                    itemExtent: _rowHeight,
                    itemBuilder: (context, i) => _Row(
                      key: ValueKey('caption-row-${list[i].id}'),
                      clip: list[i],
                      number: i + 1,
                      selected: selection?.contains(list[i].id) ?? false,
                      playing: list[i].id == playing,
                      takeFocus: list[i].id == _focusId,
                      onFocusTaken: () => _focusId = null,
                      editor: _c,
                      onNext: () => _next(list, i),
                      onMerge: i + 1 < list.length
                          ? () => _merge(list, i)
                          : null,
                      onTimes: () => _act.editTimes(list[i].id),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Progress extends ConsumerWidget {
  const _Progress({required this.job, required this.projectId});

  final CaptionJob job;
  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final eta = job.eta;
    final percent = '${(job.progress * 100).floor()}%';
    return Padding(
      key: const ValueKey('captions-progress'),
      padding: const EdgeInsets.fromLTRB(AcSpace.s4, AcSpace.s4, AcSpace.s2, 0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AcSpace.s2,
              children: [
                Text(
                  job.loading
                      ? l.capLoading
                      : eta == null
                      ? l.capRunning(percent)
                      : l.capRunningEta(
                          percent,
                          '${(eta.inMilliseconds / 1000).ceil()}',
                        ),
                  style: t.text.bodyS.copyWith(color: t.colors.text2),
                ),
                LinearProgressIndicator(
                  value: job.loading ? null : job.progress,
                ),
              ],
            ),
          ),
          TextButton(
            key: const ValueKey('captions-cancel'),
            onPressed: ref.read(captionJobProvider(projectId).notifier).cancel,
            child: Text(l.cancel),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatefulWidget {
  const _Row({
    super.key,
    required this.clip,
    required this.number,
    required this.selected,
    required this.playing,
    required this.takeFocus,
    required this.onFocusTaken,
    required this.editor,
    required this.onNext,
    required this.onMerge,
    required this.onTimes,
  });

  final TimelineClip clip;
  final int number;
  final bool selected;
  final bool playing;
  final bool takeFocus;
  final VoidCallback onFocusTaken;
  final EditorController editor;
  final VoidCallback onNext;
  final VoidCallback? onMerge;
  final VoidCallback onTimes;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  late final _text = TextEditingController(text: _saved);
  late final _focus = FocusNode()..addListener(_onFocus);

  String get _saved => widget.clip.text?.content ?? '';

  @override
  void initState() {
    super.initState();
    _takeFocus();
  }

  @override
  void didUpdateWidget(_Row old) {
    super.didUpdateWidget(old);
    // Undo, replace, split…: the project is right unless text is being typed.
    if (_saved != old.clip.text?.content) _text.text = _saved;
    _takeFocus();
  }

  void _takeFocus() {
    if (!widget.takeFocus) return;
    widget.onFocusTaken();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _onFocus() {
    if (!_focus.hasFocus) {
      _save();
      return;
    }
    widget.editor
      ..select({widget.clip.id})
      ..setPlayhead(widget.clip.startFl);
  }

  Future<void> _save() async {
    final now = _text.text.trim();
    if (now.isEmpty) {
      _text.text = _saved;
      return;
    }
    if (now == _saved) return;
    await widget.editor.execute({
      'cmd': 'captions.update',
      'clipId': widget.clip.id,
      'text': now,
    });
  }

  /// The word under the cursor stays in the first caption.
  Future<void> _split() async {
    final at = _text.selection.extentOffset;
    if (at < 0) return;
    int words(String s) =>
        s.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final before = words(_text.text.substring(0, at));
    if (before < 1 || before >= words(_text.text)) return;
    await _save();
    await widget.editor.execute({
      'cmd': 'captions.split',
      'clipId': widget.clip.id,
      'wordIndex': before,
    });
  }

  Future<void> _merge() async {
    final merge = widget.onMerge;
    if (merge == null) return;
    await _save();
    merge();
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    // Scrolled away or closed while typing: keep the text.
    if (_focus.hasFocus) _save();
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final c = widget.clip;
    final tooWide = c.text?.captionTooWide ?? false;
    String keys(String label, String mod) =>
        '$label  ${AcKbd.format(mod, defaultTargetPlatform)}';
    return Material(
      color: widget.playing || widget.selected
          ? t.colors.accentSoft
          : Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AcSpace.s4, AcSpace.s2, 0, 0),
        child: Row(
          children: [
            SizedBox(
              width: 32,
              child: Text(
                '${widget.number}',
                style: t.text.monoS.copyWith(color: t.colors.text3),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InkWell(
                    onTap: widget.onTimes,
                    child: Text(
                      '${captionTime(c.startFl)} → ${captionTime(c.endFl)}'
                      '${tooWide ? '  ⇿ ${l.capTooWide}' : ''}'
                      '${c.shownText == null ? '' : '  · ${l.capShown(c.shownText!)}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.text.monoS.copyWith(
                        color: tooWide ? t.colors.warning : t.colors.text2,
                      ),
                    ),
                  ),
                  CallbackShortcuts(
                    bindings: {
                      const SingleActivator(
                        LogicalKeyboardKey.keyK,
                        control: true,
                      ): _split,
                      const SingleActivator(
                        LogicalKeyboardKey.keyK,
                        meta: true,
                      ): _split,
                      const SingleActivator(
                        LogicalKeyboardKey.keyJ,
                        control: true,
                      ): _merge,
                      const SingleActivator(
                        LogicalKeyboardKey.keyJ,
                        meta: true,
                      ): _merge,
                    },
                    child: TextField(
                      key: ValueKey('caption-text-${c.id}'),
                      controller: _text,
                      focusNode: _focus,
                      style: t.text.body,
                      inputFormatters: [LengthLimitingTextInputFormatter(300)],
                      decoration: const InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                      ),
                      onEditingComplete: () {}, // keeps the focus for onNext
                      onSubmitted: (_) {
                        _save();
                        widget.onNext();
                      },
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuButton<void>(
              key: ValueKey('caption-menu-${c.id}'),
              iconSize: t.iconSize,
              itemBuilder: (_) => [
                PopupMenuItem(
                  onTap: _split,
                  child: Text(keys(l.capSplit, 'Mod+K')),
                ),
                PopupMenuItem(
                  enabled: widget.onMerge != null,
                  onTap: _merge,
                  child: Text(keys(l.capMerge, 'Mod+J')),
                ),
                PopupMenuItem(
                  onTap: widget.onTimes,
                  child: Text(l.capEditTimes),
                ),
                PopupMenuItem(
                  key: ValueKey('caption-delete-${c.id}'),
                  onTap: () => widget.editor.execute({
                    'cmd': 'clip.delete',
                    'clipIds': [c.id],
                  }),
                  child: Text(l.actionDelete),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
