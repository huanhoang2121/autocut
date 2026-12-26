// "Liên kết lại…" on screen (F-001 6): file picker, questions about a file
// that is not the original, and the list when several files are wanted.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/partial_media_chip.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/platform/media_picker.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/presentation/engine_error_text.dart';
import '../../project_package/application/package_job.dart';
import '../application/media_relink.dart';
import '../domain/media_item.dart';
import 'media_actions.dart';
import 'media_panel.dart' show formatDuration;

/// What was done: media with a new file, and clips cut for it.
typedef RelinkDone = ({Set<String> ids, int cut});

const RelinkDone _nothing = (ids: {}, cut: 0);

String relinkDoneText(AppLocalizations l, RelinkDone r) =>
    [l.relinkDone(r.ids.length), if (r.cut > 0) l.relinkCut(r.cut)].join(' · ');

/// Relinks from the editor and tells the result in a snackbar. [only] = these
/// media; null = all that want a file.
Future<void> relinkInEditor(
  BuildContext context,
  String projectId, {
  Set<String>? only,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final l = AppLocalizations.of(context);
  final done = await relinkMedia(context, projectId, only: only);
  if (done.ids.isEmpty) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: const ValueKey('relink-done'),
        content: Text(relinkDoneText(l, done)),
      ),
    );
}

/// One media: asks for its file. Several: a list to go through. The project
/// must stay open meanwhile.
Future<RelinkDone> relinkMedia(
  BuildContext context,
  String projectId, {
  Set<String>? only,
}) async {
  final c = ProviderScope.containerOf(context, listen: false);
  final media =
      c.read(editorControllerProvider(projectId)).value?.media ??
      const <MediaItem>[];
  final wanted = [
    for (final m in media)
      if (only?.contains(m.id) ?? m.needsFile) m,
  ]..sort((a, b) => (a.offline ? 0 : 1) - (b.offline ? 0 : 1));
  if (wanted.isEmpty) return _nothing;
  if (wanted.length == 1) {
    return _relinkOne(context, projectId, wanted.single);
  }
  return await showDialog<RelinkDone>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _RelinkList(projectId: projectId, media: wanted),
      ) ??
      _nothing;
}

enum _Answer { use, other }

Future<RelinkDone> _relinkOne(
  BuildContext context,
  String projectId,
  MediaItem item, {
  Set<String> wanted = const {},
}) async {
  final c = ProviderScope.containerOf(context, listen: false);
  final l = AppLocalizations.of(context);

  Future<_Answer?> ask(String title, String body, {bool use = false}) =>
      showDialog<_Answer>(
        context: context,
        builder: (context) => AlertDialog(
          key: const ValueKey('relink-question'),
          title: Text(title),
          content: SizedBox(width: 420, child: Text(body)),
          actions: [
            TextButton(
              key: const ValueKey('relink-cancel'),
              onPressed: () => Navigator.pop(context),
              child: Text(l.cancel),
            ),
            if (use)
              OutlinedButton(
                key: const ValueKey('relink-use'),
                onPressed: () => Navigator.pop(context, _Answer.use),
                child: Text(l.relinkUse),
              ),
            FilledButton(
              key: const ValueKey('relink-other'),
              onPressed: () => Navigator.pop(context, _Answer.other),
              child: Text(l.relinkOther),
            ),
          ],
        ),
      );

  Future<void> tell(String body) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      key: const ValueKey('relink-stopped'),
      title: Text(l.relinkFailed),
      content: SizedBox(width: 420, child: Text(body)),
      actions: [
        FilledButton(
          key: const ValueKey('relink-stopped-ok'),
          onPressed: () => Navigator.pop(context),
          child: Text(l.gotIt),
        ),
      ],
    ),
  );

  /// An export reads the files: they stay what they are until it is over.
  String? blocked() => c.read(videoExportRunningProvider)()
      ? l.relinkExporting
      : c.read(packageJobProvider.notifier).packing(projectId)
      ? l.relinkPacking
      : null;

  while (true) {
    if (blocked() case final why?) {
      await tell(why);
      return _nothing;
    }
    if (!context.mounted) return _nothing;
    final List<String>? picked;
    try {
      picked = await pickMediaFiles(context, c.read(mediaPickerProvider));
    } on Exception {
      if (!context.mounted) return _nothing;
      await tell(l.importErrRead);
      return _nothing;
    }
    if (picked == null || picked.isEmpty || !context.mounted) return _nothing;

    final editor = c.read(editorControllerProvider(projectId).notifier);
    final relinker = MediaRelinker(editor);
    // Several picked at once: the one named like the original.
    final file = picked.firstWhere(
      (f) => _nameOf(f).toLowerCase() == item.name.toLowerCase(),
      orElse: () => picked!.first,
    );
    final ProbeResult probe;
    try {
      probe = await _slow(context, l.relinkReading, relinker.probe(file));
    } on EngineException catch (e) {
      if (!context.mounted) return _nothing;
      final again = await ask(
        l.relinkFailed,
        l.relinkUnreadable(_nameOf(file), importErrorText(l, e.error)),
      );
      if (again == null || !context.mounted) return _nothing;
      continue;
    }
    if (!context.mounted) return _nothing;

    final match = relinkMatch(item, probe);
    if (match != RelinkMatch.same) {
      final off = Flicks.toSeconds((probe.durationFl - item.durationFl).abs());
      final answer = await ask(
        switch (match) {
          RelinkMatch.otherLength => l.relinkOtherLengthTitle,
          RelinkMatch.otherKind => l.relinkFailed,
          _ => l.relinkOtherFileTitle,
        },
        switch (match) {
          RelinkMatch.otherLength => l.relinkOtherLength(
            formatDuration(Flicks.toSeconds(probe.durationFl)),
            formatDuration(Flicks.toSeconds(item.durationFl)),
            NumberFormat('0.0#', l.localeName).format(off),
          ),
          RelinkMatch.otherKind => l.relinkOtherKind(
            item.name,
            _kindText(l, item.kind),
            _nameOf(file),
            _kindText(l, kindOfProbe(probe)),
          ),
          _ => l.relinkOtherFile(_nameOf(file), item.name),
        },
        use: match != RelinkMatch.otherKind,
      );
      if (answer == null || !context.mounted) return _nothing;
      if (answer == _Answer.other) continue;
    }

    final media = c.read(editorControllerProvider(projectId)).value?.media;
    final others = await _slow(
      context,
      l.relinkReading,
      relinker.others(
        [
          for (final m in media ?? const <MediaItem>[])
            if (m.id != item.id && (m.needsFile || wanted.contains(m.id))) m,
        ],
        file,
        extras: [
          for (final f in picked)
            if (f != file) f,
        ],
      ),
    );
    if (!context.mounted) return _nothing;
    // One may have started while the files were read.
    if (blocked() case final why?) {
      await tell(why);
      return _nothing;
    }
    try {
      final cut = await relinker.apply([
        (
          mediaId: item.id,
          locator: file,
          probe: probe,
          force: match == RelinkMatch.otherLength,
        ),
        ...others,
      ]);
      return (ids: {item.id, for (final o in others) o.mediaId}, cut: cut);
    } on EngineException catch (e) {
      if (context.mounted) await tell(engineErrorText(l, e));
      return _nothing;
    }
  }
}

/// Waits for [work] with everything else held; a slow drive takes seconds, so
/// after a moment it says what is going on. Lies over open dialogs too.
Future<T> _slow<T>(BuildContext context, String text, Future<T> work) async {
  final entry = OverlayEntry(builder: (_) => _Reading(text));
  Overlay.of(context, rootOverlay: true).insert(entry);
  try {
    return await work;
  } finally {
    entry
      ..remove()
      ..dispose();
  }
}

class _Reading extends StatefulWidget {
  const _Reading(this.text);

  final String text;

  @override
  State<_Reading> createState() => _ReadingState();
}

class _ReadingState extends State<_Reading> {
  bool _shown = false;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(
      const Duration(milliseconds: 400),
      () => setState(() => _shown = true),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Stack(
      children: [
        const ModalBarrier(dismissible: false),
        if (_shown)
          Center(
            child: Material(
              key: const ValueKey('relink-reading'),
              color: t.colors.surface3,
              borderRadius: BorderRadius.circular(AcRadius.md),
              child: Padding(
                padding: const EdgeInsets.all(AcSpace.s5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: AcSpace.s4),
                    Text(widget.text, style: t.text.body),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

String _nameOf(String locator) => MediaItem(
  id: p.basename(locator),
  kind: MediaKind.video,
  locator: locator,
  fingerprint: '',
).name;

String _kindText(AppLocalizations l, MediaKind k) => switch (k) {
  MediaKind.video => l.mediaKindVideo,
  MediaKind.image => l.mediaKindImage,
  MediaKind.audio => l.mediaKindAudio,
};

/// Several files are wanted: picked one by one, each choice an undo step.
class _RelinkList extends ConsumerStatefulWidget {
  const _RelinkList({required this.projectId, required this.media});

  final String projectId;
  final List<MediaItem> media;

  @override
  ConsumerState<_RelinkList> createState() => _RelinkListState();
}

class _RelinkListState extends ConsumerState<_RelinkList> {
  RelinkDone _done = _nothing;
  bool _busy = false;

  Future<void> _pick(MediaItem item) async {
    setState(() => _busy = true);
    final r = await _relinkOne(
      context,
      widget.projectId,
      item,
      wanted: {
        for (final m in widget.media)
          if (!_done.ids.contains(m.id)) m.id,
      },
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _done = (ids: {..._done.ids, ...r.ids}, cut: _done.cut + r.cut);
    });
    if (widget.media.every((m) => _done.ids.contains(m.id))) {
      Navigator.pop(context, _done);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return PopScope<RelinkDone>(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_busy) Navigator.pop(context, _done);
      },
      child: AlertDialog(
        key: const ValueKey('relink-list'),
        title: Text(l.relinkTitle),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.relinkHint, style: t.text.bodyS),
              const SizedBox(height: AcSpace.s3),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [for (final m in widget.media) _row(l, m)],
                ),
              ),
              if (_done.ids.isNotEmpty)
                Text(
                  relinkDoneText(l, _done),
                  key: const ValueKey('relink-list-done'),
                  style: t.text.bodyS.copyWith(color: t.colors.success),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('relink-list-close'),
            onPressed: _busy ? null : () => Navigator.pop(context, _done),
            child: Text(l.closeLabel),
          ),
        ],
      ),
    );
  }

  Widget _row(AppLocalizations l, MediaItem m) {
    final t = context.ac;
    final done = _done.ids.contains(m.id);
    return Padding(
      key: ValueKey('relink-row-${m.id}'),
      padding: const EdgeInsets.symmetric(vertical: AcSpace.s2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.name,
                  style: t.text.body,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  done
                      ? l.relinkRowDone
                      : m.partial && !m.offline
                      ? '$partialGlyph ${l.partialMedia}'
                      : l.mediaOffline,
                  style: t.text.caption.copyWith(
                    color: done ? t.colors.success : t.colors.warning,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AcSpace.s3),
          if (done)
            Icon(Icons.check, size: 18, color: t.colors.success)
          else
            OutlinedButton(
              key: ValueKey('relink-pick-${m.id}'),
              onPressed: _busy ? null : () => _pick(m),
              child: Text(l.relinkPick),
            ),
        ],
      ),
    );
  }
}

/// "2 clip thiếu tệp · Liên kết lại" over the timeline (flow F-001 3).
class MissingMediaBanner extends StatelessWidget {
  const MissingMediaBanner({
    super.key,
    required this.projectId,
    required this.state,
  });

  final String projectId;
  final EditorState state;

  @override
  Widget build(BuildContext context) {
    final gone = {
      for (final m in state.media)
        if (m.offline && m.inUse) m.id: m,
    };
    if (gone.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final clips = [
      for (final track in state.timeline.tracks)
        for (final c in track.clips)
          if (gone.containsKey(c.mediaId)) c,
    ].length;
    return AcPanel(
      key: const ValueKey('missing-media-banner'),
      color: t.colors.surface3,
      border: const AcBorderSides(top: true, bottom: true),
      padding: const EdgeInsets.symmetric(horizontal: AcSpace.s4),
      child: Row(
        children: [
          Icon(Icons.link_off, size: 16, color: t.colors.warning),
          const SizedBox(width: AcSpace.s3),
          Expanded(
            child: Tooltip(
              message: gone.values.map((m) => m.name).join('\n'),
              child: Text(
                l.missingMediaBanner(clips),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.text.bodyS,
              ),
            ),
          ),
          TextButton(
            key: const ValueKey('missing-media-relink'),
            onPressed: () =>
                relinkInEditor(context, projectId, only: gone.keys.toSet()),
            child: Text(l.relink),
          ),
        ],
      ),
    );
  }
}
