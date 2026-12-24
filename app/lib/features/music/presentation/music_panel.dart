// "Nhạc" (m2-inspector.html S4/P4, music.html A1): the songs of this machine;
// pick one or several, listen, add at the playhead or drag onto the timeline.
// Left panel on computers, sheet on phones.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/inspector_ui.dart';
import '../../editor/application/playback_controller.dart';
import '../../editor/presentation/engine_error_text.dart';
import '../../media/presentation/media_panel.dart' show formatDuration;
import '../application/audition_controller.dart';
import '../application/music_edit.dart';
import '../application/music_library.dart';
import '../domain/song.dart';
import 'music_actions.dart';

/// Phone, and windows too narrow for the left panel.
Future<void> showMusicSheet(BuildContext context, String projectId) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: MusicPanel(projectId: projectId, sheet: true),
      ),
    );

class MusicPanel extends ConsumerStatefulWidget {
  const MusicPanel({super.key, required this.projectId, this.sheet = false});

  final String projectId;

  /// Shown as a sheet, which closes when songs are added.
  final bool sheet;

  @override
  ConsumerState<MusicPanel> createState() => _MusicPanelState();
}

class _MusicPanelState extends ConsumerState<MusicPanel> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _listFocus = FocusNode(debugLabel: 'songs');
  SongFilter _filter = SongFilter.all;

  /// Picked songs in the order they were picked.
  final List<String> _picked = [];
  int _cursor = 0;
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onHide: () => ref.read(auditionProvider.notifier).stop(),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
    _listFocus.addListener(_redraw);
  }

  void _redraw() => setState(() {});

  @override
  void dispose() {
    _lifecycle.dispose();
    _search.dispose();
    _searchFocus.dispose();
    _listFocus
      ..removeListener(_redraw)
      ..dispose();
    super.dispose();
  }

  InspectorUiController get _ui =>
      ref.read(inspectorUiProvider(widget.projectId).notifier);
  MusicLibraryController get _library =>
      ref.read(musicLibraryProvider.notifier);

  List<Song> _shown(MusicLibrary lib) => lib.list(_filter, _search.text);

  void _pick(Song s) {
    if (_filter == SongFilter.banned) return;
    final one =
        ref.read(inspectorUiProvider(widget.projectId)).replaceMusicId != null;
    setState(() {
      if (_picked.remove(s.id)) return;
      if (one) _picked.clear();
      _picked.add(s.id);
    });
  }

  Future<void> _listen(Song s) async {
    final audition = ref.read(auditionProvider.notifier);
    if (ref.read(auditionProvider) == s.id) return audition.stop();
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    ref.read(playbackControllerProvider(widget.projectId).notifier).pause();
    void tell(EngineException e) {
      if (!messenger.mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(engineErrorText(l, e))));
    }

    try {
      await audition.play(s.id, _library.pathOf(s), onError: tell);
    } on EngineException catch (e) {
      tell(e);
    }
  }

  void _confirm(MusicLibrary lib) {
    var songs = [for (final id in _picked) ?lib.byId(id)];
    if (songs.isEmpty) {
      final list = _shown(lib);
      if (!_listFocus.hasFocus || _cursor >= list.length) return;
      songs = [list[_cursor]];
    }
    final replaceId = ref
        .read(inspectorUiProvider(widget.projectId))
        .replaceMusicId;
    ref.read(auditionProvider.notifier).stop();
    setState(_picked.clear);
    if (replaceId == null) {
      addSongs(context, ref, widget.projectId, songs);
    } else {
      replaceSong(context, ref, widget.projectId, replaceId, songs.first);
    }
    if (widget.sheet) Navigator.of(context).pop();
  }

  KeyEventResult _onListKey(KeyEvent e, MusicLibrary lib) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed || keys.isMetaPressed || keys.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final list = _shown(lib);
    final k = e.logicalKey;
    void move(int by) => setState(
      () =>
          _cursor = (_cursor + by).clamp(0, list.isEmpty ? 0 : list.length - 1),
    );
    if (k == LogicalKeyboardKey.arrowDown) {
      move(1);
    } else if (k == LogicalKeyboardKey.arrowUp) {
      if (_cursor == 0) {
        _searchFocus.requestFocus();
      } else {
        move(-1);
      }
    } else if (k == LogicalKeyboardKey.escape) {
      if (widget.sheet) return KeyEventResult.ignored;
      _ui.endMusicReplace();
      _listFocus.unfocus();
    } else if (list.isEmpty || _cursor >= list.length || e is! KeyDownEvent) {
      return KeyEventResult.ignored;
    } else if (k == LogicalKeyboardKey.space) {
      _listen(list[_cursor]);
    } else if (k == LogicalKeyboardKey.keyX && !keys.isShiftPressed) {
      _pick(list[_cursor]);
    } else if (k == LogicalKeyboardKey.enter ||
        k == LogicalKeyboardKey.numpadEnter) {
      if (_filter == SongFilter.banned) return KeyEventResult.handled;
      _confirm(lib);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  Future<void> _menu(Song s, String action) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final library = _library;
    Future<bool> ask(String title, String body, String yes) async =>
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(body),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(l.cancel),
              ),
              FilledButton(
                key: const ValueKey('song-confirm'),
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(yes),
              ),
            ],
          ),
        ) ??
        false;
    void stopIfPlaying() {
      if (ref.read(auditionProvider) == s.id) {
        ref.read(auditionProvider.notifier).stop();
      }
    }

    switch (action) {
      case 'favorite':
        library.toggleFavorite(s.id);
      case 'rename':
        final name = await showDialog<String>(
          context: context,
          builder: (_) => _RenameDialog(title: s.title),
        );
        if (name != null) library.rename(s.id, name);
      case 'ban':
        stopIfPlaying();
        setState(() => _picked.remove(s.id));
        library.setBanned(s, banned: true);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(l.musicBanned(s.title)),
              action: SnackBarAction(
                label: l.undoAction,
                onPressed: () => library.setBanned(s, banned: false),
              ),
            ),
          );
      case 'unban':
        if (!await ask(
          l.musicUnbanTitle(s.title),
          l.musicUnbanBody,
          l.musicUnban,
        )) {
          return;
        }
        library.setBanned(s, banned: false);
        if (mounted) setState(() => _filter = SongFilter.all);
      case 'delete':
        if (!await ask(
          l.musicDeleteTitle(s.title),
          l.musicDeleteBody,
          l.delete,
        )) {
          return;
        }
        if (mounted) {
          stopIfPlaying();
          setState(() => _picked.remove(s.id));
        }
        await library.delete(s.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    // Kept while the panel is open; stops when it closes.
    final playing = ref.watch(auditionProvider);
    ref.listen(
      playbackControllerProvider(widget.projectId).select((p) => p.playing),
      (_, now) {
        if (now) ref.read(auditionProvider.notifier).stop();
      },
    );
    final ui = ref.watch(inspectorUiProvider(widget.projectId));
    if (ui.focusMusicSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _searchFocus.requestFocus();
        _ui.musicSearchFocused();
      });
    }
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final replaced = ui.replaceMusicId == null
        ? null
        : ref
              .watch(editorControllerProvider(widget.projectId))
              .value
              ?.timeline
              .clipById(ui.replaceMusicId!);
    final shown = _shown(lib);
    final bannedCount = lib.songs.where((s) => lib.isBanned(s.fingerprint));
    final note = t.text.caption.copyWith(color: t.colors.text3);
    final filters = [
      (SongFilter.recent, l.musicRecent),
      (SongFilter.favorites, l.musicFavorites),
      (SongFilter.all, l.musicAll),
      if (bannedCount.isNotEmpty || _filter == SongFilter.banned)
        (SongFilter.banned, l.musicBannedList('${bannedCount.length}')),
    ];

    return AcPanel(
      key: const ValueKey('music-panel'),
      border: widget.sheet
          ? const AcBorderSides.none()
          : const AcBorderSides(right: true),
      padding: EdgeInsets.all(t.panelPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(l.musicPanelTitle, style: t.text.titleM)),
              OutlinedButton.icon(
                key: const ValueKey('music-import'),
                onPressed: lib.importing == null
                    ? () => pickSongs(context, ref)
                    : null,
                icon: const Icon(Icons.add, size: 16),
                label: Text(l.musicImport),
              ),
            ],
          ),
          if (lib.importing case (final done, final total)) ...[
            const SizedBox(height: AcSpace.s3),
            Text(l.musicImporting('$done', '$total'), style: note),
            const SizedBox(height: AcSpace.s2),
            LinearProgressIndicator(value: total == 0 ? null : done / total),
          ],
          const SizedBox(height: AcSpace.s3),
          SizedBox(
            height: t.controlHeight + 4,
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: (_, e) {
                if (e is KeyDownEvent &&
                    e.logicalKey == LogicalKeyboardKey.arrowDown) {
                  _listFocus.requestFocus();
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: TextField(
                key: const ValueKey('music-search'),
                controller: _search,
                focusNode: _searchFocus,
                onChanged: (_) => setState(() => _cursor = 0),
                onSubmitted: (_) => _listFocus.requestFocus(),
                style: t.text.bodyS,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: l.musicSearchHint,
                  prefixIcon: const Icon(Icons.search, size: 16),
                  prefixIconConstraints: const BoxConstraints(minWidth: 28),
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: AcSpace.s2,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AcSpace.s3),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: AcSpace.s2,
              children: [
                for (final (f, label) in filters)
                  ChoiceChip(
                    key: ValueKey('music-filter-${f.name}'),
                    showCheckmark: false,
                    selected: _filter == f,
                    label: Text(label),
                    onSelected: (_) => setState(() {
                      _filter = f;
                      _cursor = 0;
                    }),
                  ),
              ],
            ),
          ),
          if (replaced != null)
            Row(
              key: const ValueKey('music-replacing'),
              children: [
                Expanded(
                  child: Text(
                    l.musicReplaceFor(replaced.name),
                    style: t.text.caption.copyWith(color: t.colors.info),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    _ui.endMusicReplace();
                    if (widget.sheet) Navigator.of(context).pop();
                  },
                  child: Text(l.cancel),
                ),
              ],
            ),
          const SizedBox(height: AcSpace.s2),
          Expanded(
            child: Focus(
              focusNode: _listFocus,
              onKeyEvent: (_, e) => _onListKey(e, lib),
              child: _list(l, t, lib, shown, playing),
            ),
          ),
          if (_filter != SongFilter.banned) ...[
            const SizedBox(height: AcSpace.s3),
            SizedBox(
              height: widget.sheet ? 48 : null,
              child: FilledButton(
                key: const ValueKey('music-add'),
                onPressed: _picked.isEmpty ? null : () => _confirm(lib),
                child: Text(
                  replaced != null
                      ? l.musicReplaceNow
                      : _picked.length > 1
                      ? l.musicAddMany('${_picked.length}')
                      : l.musicAdd,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _list(
    AppLocalizations l,
    AcTokens t,
    MusicLibrary lib,
    List<Song> shown,
    String? playing,
  ) {
    final note = t.text.caption.copyWith(color: t.colors.text3);
    return CustomScrollView(
      slivers: [
        if (!lib.noticeSeen)
          SliverToBoxAdapter(
            child: Container(
              key: const ValueKey('music-copyright'),
              margin: const EdgeInsets.only(bottom: AcSpace.s3),
              padding: const EdgeInsets.all(AcSpace.s3),
              decoration: BoxDecoration(
                color: t.colors.surface2,
                border: Border.all(color: t.colors.info),
                borderRadius: BorderRadius.circular(AcRadius.sm),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(l.musicCopyright, style: t.text.caption),
                  TextButton(
                    key: const ValueKey('music-copyright-ok'),
                    onPressed: _library.dismissNotice,
                    child: Text(l.gotIt),
                  ),
                ],
              ),
            ),
          ),
        if (lib.songs.isEmpty)
          SliverToBoxAdapter(
            child: Column(
              children: [
                AcEmptyState(
                  icon: Icons.library_music_outlined,
                  title: l.musicEmpty,
                  action: FilledButton(
                    key: const ValueKey('music-empty-import'),
                    onPressed: () => pickSongs(context, ref),
                    child: Text(l.musicImport),
                  ),
                ),
                OutlinedButton(onPressed: null, child: Text(l.musicExtract)),
              ],
            ),
          )
        else if (shown.isEmpty)
          SliverToBoxAdapter(
            child: Column(
              children: [
                const SizedBox(height: AcSpace.s4),
                Text(
                  _search.text.trim().isEmpty
                      ? l.musicNoneHere
                      : l.musicNoMatch(_search.text.trim()),
                  textAlign: TextAlign.center,
                  style: note,
                ),
                if (_search.text.trim().isNotEmpty)
                  TextButton(
                    key: const ValueKey('music-search-clear'),
                    onPressed: () => setState(_search.clear),
                    child: Text(l.musicClearSearch),
                  ),
              ],
            ),
          )
        else
          SliverList.builder(
            itemCount: shown.length,
            itemBuilder: (context, i) {
              final s = shown[i];
              final order = _picked.indexOf(s.id);
              // Keys go to the list, not to the buttons of a row.
              final row = ExcludeFocus(
                child: _SongRow(
                  song: s,
                  playing: playing == s.id,
                  order: order < 0 ? null : order + 1,
                  cursor: _listFocus.hasFocus && i == _cursor,
                  banned: _filter == SongFilter.banned,
                  sheet: widget.sheet,
                  onTap: () {
                    _cursor = i;
                    _listFocus.requestFocus();
                    _pick(s);
                  },
                  onListen: () => _listen(s),
                  onMenu: (a) => _menu(s, a),
                ),
              );
              if (widget.sheet || _filter == SongFilter.banned) return row;
              return Draggable<MusicDragData>(
                data: MusicDragData(
                  order < 0 ? [s] : [for (final id in _picked) ?lib.byId(id)],
                ),
                dragAnchorStrategy: pointerDragAnchorStrategy,
                feedback: Material(
                  color: Colors.transparent,
                  child: AcChip('♪ ${s.title}', accent: true),
                ),
                child: row,
              );
            },
          ),
      ],
    );
  }
}

class _SongRow extends StatelessWidget {
  const _SongRow({
    required this.song,
    required this.playing,
    required this.order,
    required this.cursor,
    required this.banned,
    required this.sheet,
    required this.onTap,
    required this.onListen,
    required this.onMenu,
  });

  final Song song;
  final bool playing;

  /// Place among the picked songs, from 1.
  final int? order;
  final bool cursor;
  final bool banned;
  final bool sheet;
  final VoidCallback onTap;
  final VoidCallback onListen;
  final ValueChanged<String> onMenu;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final target = sheet ? AcLayout.mobileTouchTarget : 28.0;
    PopupMenuItem<String> item(String v, String text) => PopupMenuItem(
      value: v,
      height: sheet ? AcLayout.mobileTouchTarget : 32,
      child: Text(text, key: ValueKey('song-menu-$v')),
    );
    return InkWell(
      key: ValueKey('song-${song.title}'),
      canRequestFocus: false,
      onTap: banned ? null : onTap,
      child: Container(
        height: sheet ? 52 : 40,
        decoration: BoxDecoration(
          color: order == null ? null : t.colors.accentSoft,
          borderRadius: BorderRadius.circular(AcRadius.sm),
          border: Border.all(
            color: cursor ? t.colors.accent : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            SizedBox.square(
              dimension: target,
              child: IconButton(
                key: ValueKey('song-play-${song.title}'),
                padding: EdgeInsets.zero,
                tooltip: playing ? l.musicStop : l.musicPlay,
                iconSize: 18,
                onPressed: onListen,
                icon: Icon(playing ? Icons.stop : Icons.play_arrow),
              ),
            ),
            const SizedBox(width: AcSpace.s2),
            Expanded(
              child: Text(
                song.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.text.bodyS,
              ),
            ),
            if (song.favorite)
              Icon(Icons.star, size: 14, color: t.colors.warning),
            const SizedBox(width: AcSpace.s2),
            Text(
              formatDuration(Flicks.toSeconds(song.durationFl)),
              style: t.text.caption.copyWith(color: t.colors.text3),
            ),
            PopupMenuButton<String>(
              key: ValueKey('song-more-${song.title}'),
              tooltip: l.musicMore,
              padding: EdgeInsets.zero,
              onSelected: onMenu,
              itemBuilder: (_) => [
                item(
                  'favorite',
                  song.favorite ? l.musicUnfavorite : l.musicFavorite,
                ),
                item('rename', l.musicRename),
                banned ? item('unban', l.musicUnban) : item('ban', l.musicBan),
                item('delete', l.musicDelete),
              ],
              child: SizedBox.square(
                dimension: target,
                child: Icon(Icons.more_vert, size: 16, color: t.colors.text2),
              ),
            ),
            if (!banned)
              Semantics(
                button: true,
                checked: order != null,
                label: l.musicPick,
                child: InkWell(
                  key: ValueKey('song-pick-${song.title}'),
                  canRequestFocus: false,
                  onTap: onTap,
                  child: SizedBox.square(
                    dimension: target,
                    child: Center(
                      child: Container(
                        width: 20,
                        height: 20,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: order == null ? null : t.colors.accent,
                          borderRadius: BorderRadius.circular(AcRadius.sm),
                          border: Border.all(
                            color: order == null
                                ? t.colors.borderStrong
                                : t.colors.accent,
                          ),
                        ),
                        child: order == null
                            ? null
                            : Text(
                                '$order',
                                style: t.text.caption.copyWith(
                                  color: t.colors.onAccent,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.title});

  final String title;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _name = TextEditingController(text: widget.title);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() => Navigator.of(context).pop(_name.text);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.musicRenameTitle),
      content: TextField(
        key: const ValueKey('song-name'),
        controller: _name,
        autofocus: true,
        maxLength: 200,
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const ValueKey('song-name-save'),
          onPressed: _save,
          child: Text(l.save),
        ),
      ],
    );
  }
}
