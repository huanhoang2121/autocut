// "Thay nhạc" (F-055 5, music.html A3/B3): a song of this machine for a music
// region. A dialog on computers, nearly the whole screen on phones.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/settings/prefs_store.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/playback_controller.dart';
import '../../editor/presentation/engine_error_text.dart';
import '../../editor/presentation/inspector/inspector_fields.dart';
import '../../media/presentation/media_panel.dart' show formatDuration;
import '../../music/application/audition_controller.dart';
import '../../music/application/music_edit.dart';
import '../../music/application/music_library.dart';
import '../../music/domain/song.dart';
import '../../music/domain/song_loop.dart';
import '../../music/presentation/extract_dialog.dart';
import '../../music/presentation/music_actions.dart';
import '../application/region_edit.dart';
import '../domain/music_region.dart';

typedef PickedSong = ({Song song, bool loop});

const _sourceKey = 'region.songSource';

Future<PickedSong?> showRegionSongPicker(
  BuildContext context,
  String projectId,
  TimelineMute region,
) {
  final size = MediaQuery.sizeOf(context);
  if (AcWindowClass.of(size.width).isCompact) {
    return showModalBottomSheet<PickedSong>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: size.height * 0.92,
          child: RegionSongPicker(
            projectId: projectId,
            region: region,
            compact: true,
          ),
        ),
      ),
    );
  }
  return showDialog<PickedSong>(
    context: context,
    builder: (_) => Dialog(
      child: SizedBox(
        width: 820,
        height: 600,
        child: RegionSongPicker(projectId: projectId, region: region),
      ),
    ),
  );
}

class RegionSongPicker extends ConsumerStatefulWidget {
  const RegionSongPicker({
    super.key,
    required this.projectId,
    required this.region,
    this.compact = false,
  });

  final String projectId;
  final TimelineMute region;
  final bool compact;

  @override
  ConsumerState<RegionSongPicker> createState() => _RegionSongPickerState();
}

class _RegionSongPickerState extends ConsumerState<RegionSongPicker> {
  final _search = TextEditingController();
  final _listFocus = FocusNode(debugLabel: 'region songs');
  late SongFilter _source =
      ref.read(prefsStoreProvider).value?.get<String>(_sourceKey) == 'recent'
      ? SongFilter.recent
      : SongFilter.all;
  bool _favorites = false;
  String? _picked;
  late bool _loop;
  late int _length;

  /// The song put on the timeline only to listen to it there.
  String? _trying;
  bool _busy = false;

  EditorController get _editor =>
      ref.read(editorControllerProvider(widget.projectId).notifier);
  MusicLibraryController get _library =>
      ref.read(musicLibraryProvider.notifier);

  /// For [dispose], when `ref` is gone.
  late final EditorController _forCleanup = _editor;

  @override
  void initState() {
    super.initState();
    _forCleanup;
    final timeline = ref
        .read(editorControllerProvider(widget.projectId))
        .value
        ?.timeline;
    final music = timeline?.musicOf(widget.region);
    _length = music == null
        ? widget.region.durationFl
        : music.endFl - music.startFl;
    _loop = music?.clip.loop ?? false;
  }

  @override
  void dispose() {
    if (_trying != null) unawaited(_forCleanup.cancelGesture());
    _search.dispose();
    _listFocus.dispose();
    super.dispose();
  }

  List<Song> _shown(MusicLibrary lib) => [
    for (final s in lib.list(_source, _search.text))
      if (!_favorites || s.favorite) s,
  ];

  void _open(SongFilter source) {
    ref
        .read(prefsStoreProvider)
        .value
        ?.set(_sourceKey, source == SongFilter.recent ? 'recent' : 'mine');
    setState(() => _source = source);
  }

  void _pick(Song s) {
    if (_picked == s.id) return;
    _stopTrial();
    setState(() => _picked = s.id);
  }

  void _tell(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _play(Song s) async {
    final l = AppLocalizations.of(context);
    final audition = ref.read(auditionProvider.notifier);
    if (ref.read(auditionProvider) == s.id) return audition.stop();
    await _stopTrial();
    if (!mounted) return;
    ref.read(playbackControllerProvider(widget.projectId).notifier).pause();
    void failed(EngineException e) {
      if (mounted) _tell(engineErrorText(l, e));
    }

    try {
      await audition.play(s.id, _library.pathOf(s), onError: failed);
    } on EngineException catch (e) {
      failed(e);
    }
  }

  /// `P`: puts the song into the region, plays it there with the picture,
  /// and takes it back when another is picked or the dialog closes.
  Future<void> _try(Song s, {required bool loop}) async {
    if (_busy) return;
    _busy = true;
    ref.read(auditionProvider.notifier).stop();
    final key = '${s.id}/$loop';
    if (_trying != null && _trying != key) await _stopTrial();
    if (_trying == null && mounted) {
      final edit = MusicEdit(ref, widget.projectId);
      final region = widget.region;
      _trying = key;
      final ok = await edit.tryRegion(
        region.clip.id,
        region.region.id,
        s,
        loop: loop,
      );
      if (!ok) _trying = null;
      // Closed meanwhile.
      if (!mounted && ok) await _forCleanup.cancelGesture();
    }
    _busy = false;
    if (!mounted) return;
    setState(() {});
    if (_trying == null) return;
    final m = widget.region;
    ref.read(regionEditorProvider(widget.projectId)).listen(m.startFl, m.endFl);
  }

  Future<void> _stopTrial() async {
    if (_trying == null) return;
    _trying = null;
    await _forCleanup.cancelGesture();
  }

  Future<void> _use(Song s, {required bool loop}) async {
    ref.read(auditionProvider.notifier).stop();
    await _stopTrial();
    if (mounted) Navigator.of(context).pop((song: s, loop: loop));
  }

  Future<void> _import() async {
    final before = {for (final s in (await _library.loaded()).songs) s.id};
    if (!mounted) return;
    await pickSongs(context, ref);
    if (!mounted) return;
    final now = ref.read(musicLibraryProvider).value;
    final added = now?.songs.where((s) => !before.contains(s.id)).firstOrNull;
    _open(SongFilter.all);
    if (added != null) _pick(added);
  }

  Future<void> _extract() async {
    final song = await showExtractDialog(
      context,
      ref,
      clipId: widget.region.clip.id,
      purpose: ExtractPurpose.replacement,
    );
    if (song == null || !mounted) return;
    _open(SongFilter.all);
    _pick(song);
  }

  KeyEventResult _onKey(KeyEvent e, List<Song> list, Song? picked, bool loop) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final i = list.indexWhere((s) => s.id == _picked);
    if (k == LogicalKeyboardKey.arrowDown) {
      if (i + 1 < list.length) _pick(list[i + 1]);
    } else if (k == LogicalKeyboardKey.arrowUp) {
      if (i > 0) _pick(list[i - 1]);
    } else if (picked == null || e is! KeyDownEvent) {
      return KeyEventResult.ignored;
    } else if (k == LogicalKeyboardKey.space) {
      _play(picked);
    } else if (k == LogicalKeyboardKey.keyP) {
      _try(picked, loop: loop);
    } else if (k == LogicalKeyboardKey.enter ||
        k == LogicalKeyboardKey.numpadEnter) {
      _use(picked, loop: loop);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final compact = widget.compact;
    final playing = ref.watch(auditionProvider);
    final lib = ref.watch(musicLibraryProvider).value ?? MusicLibrary();
    final list = _shown(lib);
    final found = lib.byId(_picked);
    // A song banned meanwhile is gone from the lists.
    final picked = found == null || lib.isBanned(found.fingerprint)
        ? null
        : found;
    final slack = picked == null ? 0 : picked.durationFl - _length;
    final short = slack < -Flicks.perSecond ~/ 20;
    final canLoop = picked != null && picked.durationFl >= minLoopFl;
    final loop = short && canLoop && _loop;
    final note = t.text.caption.copyWith(color: t.colors.text3);
    String seconds(int fl) => formatDecimal(context, Flicks.toSeconds(fl), 1);

    final sources = [
      (l.musicRecent, 'recent', SongFilter.recent, null),
      (l.mregMySongs, 'mine', SongFilter.all, null),
      (l.mregFromClip, 'extract', null, _extract),
      (l.mregOnline, 'online', null, null),
      (l.mregImport, 'import', null, _import),
    ];
    Widget source((String, String, SongFilter?, VoidCallback?) x) {
      final (label, name, filter, run) = x;
      final onTap = filter != null ? () => _open(filter) : run;
      return compact
          ? Padding(
              padding: const EdgeInsets.only(right: AcSpace.s2),
              child: ChoiceChip(
                key: ValueKey('region-source-$name'),
                showCheckmark: false,
                label: Text(label),
                selected: filter == _source,
                onSelected: onTap == null ? null : (_) => onTap(),
              ),
            )
          : ListTile(
              key: ValueKey('region-source-$name'),
              dense: true,
              enabled: onTap != null,
              selected: filter == _source,
              title: Text(label),
              onTap: onTap,
            );
    }

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: AcSpace.s3,
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('region-song-search'),
                controller: _search,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _listFocus.requestFocus(),
                style: t.text.bodyS,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: l.musicSearchHint,
                  prefixIcon: const Icon(Icons.search, size: 16),
                ),
              ),
            ),
            FilterChip(
              key: const ValueKey('region-favorites'),
              label: Text(l.musicFavorites),
              selected: _favorites,
              onSelected: (v) => setState(() => _favorites = v),
            ),
          ],
        ),
        const SizedBox(height: AcSpace.s3),
        Expanded(
          child: Focus(
            focusNode: _listFocus,
            autofocus: !compact,
            onKeyEvent: (_, e) => _onKey(e, list, picked, loop),
            child: list.isEmpty
                ? Center(
                    child: Text(
                      _search.text.trim().isNotEmpty
                          ? l.musicNoMatch(_search.text.trim())
                          : _source == SongFilter.all && !_favorites
                          ? l.musicEmpty
                          : l.musicNoneHere,
                      textAlign: TextAlign.center,
                      style: note,
                    ),
                  )
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final s = list[i];
                      final diff = s.durationFl - _length;
                      final less = diff < -Flicks.perSecond ~/ 20;
                      return _SongRow(
                        song: s,
                        selected: s.id == _picked,
                        playing: s.id == playing,
                        note: less
                            ? l.mregSongShorter(seconds(-diff))
                            : diff > Flicks.perSecond ~/ 20
                            ? l.mregSongLonger
                            : null,
                        warn: less,
                        onTap: () {
                          _listFocus.requestFocus();
                          _pick(s);
                        },
                        onPlay: () => _play(s),
                        onFavorite: () => _library.toggleFavorite(s.id),
                      );
                    },
                  ),
          ),
        ),
        if (picked != null) ...[
          const SizedBox(height: AcSpace.s3),
          _FitBar(songFl: picked.durationFl, regionFl: _length, loop: loop),
          if (short)
            CheckboxListTile(
              key: const ValueKey('region-song-loop'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: loop,
              onChanged: canLoop
                  ? (v) {
                      _stopTrial();
                      setState(() => _loop = v ?? false);
                    }
                  : null,
              title: Text(l.mregLoopFill, style: t.text.bodyS),
              subtitle: canLoop ? null : Text(l.errTooShortToLoop, style: note),
            ),
        ],
      ],
    );

    final buttons = [
      OutlinedButton(
        key: const ValueKey('region-song-try'),
        onPressed: picked == null ? null : () => _try(picked, loop: loop),
        child: Text(compact ? l.musicPlay : l.mregTryIn),
      ),
      FilledButton(
        key: const ValueKey('region-song-use'),
        onPressed: picked == null ? null : () => _use(picked, loop: loop),
        child: Text(l.mregUseSong),
      ),
    ];

    return Padding(
      key: const ValueKey('region-song-picker'),
      padding: EdgeInsets.all(compact ? AcSpace.s4 : AcSpace.s5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: AcSpace.s3,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(l.mregReplaceTitle, style: t.text.titleM),
                    Text(
                      l.mregPickerRegion(
                        seconds(_length),
                        '${(Flicks.toSeconds(widget.region.region.fadeFl) * 1000).round()}',
                      ),
                      style: note,
                    ),
                  ],
                ),
              ),
              AcIconButton(
                key: const ValueKey('region-song-close'),
                icon: Icons.close,
                tooltip: l.closeLabel,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: AcSpace.s3),
          if (compact) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [for (final s in sources) source(s)]),
            ),
            const SizedBox(height: AcSpace.s3),
            Expanded(child: body),
            const SizedBox(height: AcSpace.s3),
            SizedBox(
              height: 48,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AcSpace.s3,
                children: [for (final b in buttons) Expanded(child: b)],
              ),
            ),
          ] else ...[
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AcSpace.s5,
                children: [
                  SizedBox(
                    width: 180,
                    child: Material(
                      type: MaterialType.transparency,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final s in sources) source(s),
                          const Spacer(),
                          Text(l.mregSourceNote, style: note),
                        ],
                      ),
                    ),
                  ),
                  Expanded(child: body),
                ],
              ),
            ),
            const SizedBox(height: AcSpace.s4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: AcSpace.s3,
              children: buttons,
            ),
          ],
        ],
      ),
    );
  }
}

class _SongRow extends StatelessWidget {
  const _SongRow({
    required this.song,
    required this.selected,
    required this.playing,
    required this.note,
    required this.warn,
    required this.onTap,
    required this.onPlay,
    required this.onFavorite,
  });

  final Song song;
  final bool selected;
  final bool playing;
  final String? note;
  final bool warn;
  final VoidCallback onTap;
  final VoidCallback onPlay;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? t.colors.accentSoft : Colors.transparent,
        child: InkWell(
          key: ValueKey('region-song-${song.title}'),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: t.mobile ? 52 : 40),
            child: Row(
              children: [
                AcIconButton(
                  key: ValueKey('region-song-play-${song.title}'),
                  icon: playing ? Icons.stop : Icons.play_arrow,
                  tooltip: playing ? l.musicStop : l.musicPlay,
                  selected: playing,
                  onPressed: onPlay,
                ),
                const SizedBox(width: AcSpace.s2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.text.body,
                      ),
                      if (note != null)
                        Text(
                          note!,
                          style: t.text.caption.copyWith(
                            color: warn ? t.colors.warning : t.colors.text3,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  formatDuration(Flicks.toSeconds(song.durationFl)),
                  style: t.text.monoS.copyWith(color: t.colors.text2),
                ),
                AcIconButton(
                  icon: song.favorite ? Icons.star : Icons.star_border,
                  tooltip: song.favorite ? l.musicUnfavorite : l.musicFavorite,
                  selected: song.favorite,
                  onPressed: onFavorite,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// How much of the region the song fills.
class _FitBar extends StatelessWidget {
  const _FitBar({
    required this.songFl,
    required this.regionFl,
    required this.loop,
  });

  final int songFl;
  final int regionFl;
  final bool loop;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    final part = regionFl <= 0 ? 1.0 : (songFl / regionFl).clamp(0.0, 1.0);
    return ClipRRect(
      key: const ValueKey('region-song-fit'),
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: 6,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: t.colors.surface3),
            if (loop)
              ColoredBox(color: t.colors.regionMusic.withValues(alpha: 0.5)),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: part,
              child: ColoredBox(color: t.colors.regionMusic),
            ),
          ],
        ),
      ),
    );
  }
}
