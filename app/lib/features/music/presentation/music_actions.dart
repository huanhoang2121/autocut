// Messages after music edits and the file picker of the library (F-018 5,
// F-058).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/platform/media_picker.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/presentation/engine_error_text.dart';
import '../application/music_edit.dart';
import '../application/music_library.dart';
import '../domain/song.dart';
import 'music_log_dialogs.dart';

void _show(
  ScaffoldMessengerState messenger,
  List<String> parts, {
  SnackBarAction? action,
}) {
  if (parts.isEmpty || !messenger.mounted) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: const ValueKey('music-result'),
        content: Text(parts.join(' · ')),
        action: action,
      ),
    );
}

String _failure(AppLocalizations l, String name, AcError e) =>
    l.musicFileFailed(
      name,
      e == AcError.drmProtected ? l.musicDrm : importErrorText(l, e),
    );

/// Adds [songs] at [atFl], or at the playhead.
Future<void> addSongs(
  BuildContext context,
  WidgetRef ref,
  String projectId,
  List<Song> songs, {
  int? atFl,
}) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final editor = ref.read(editorControllerProvider(projectId).notifier);
  final at =
      atFl ??
      ref.read(editorControllerProvider(projectId)).value?.playheadFl ??
      0;
  final r = await MusicEdit(ref, projectId).add(songs, at);
  final n = r.clipIds.length;
  _show(
    messenger,
    [
      if (r.skipped > 0)
        l.musicAddedSkipped('$n', '${r.skipped}')
      else if (n > 1)
        l.musicAdded('$n'),
      for (final name in r.banned) l.musicIsBanned(name),
      for (final (name, e) in r.failed) _failure(l, name, e),
    ],
    action: n == 0
        ? null
        : SnackBarAction(label: l.undoAction, onPressed: editor.undo),
  );
}

Future<void> replaceSong(
  BuildContext context,
  WidgetRef ref,
  String projectId,
  String clipId,
  Song song,
) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final r = await MusicEdit(ref, projectId).replace(clipId, song);
  _show(messenger, [
    for (final name in r.banned) l.musicIsBanned(name),
    for (final (name, e) in r.failed) _failure(l, name, e),
  ]);
}

/// Picks files and copies the songs among them into the library.
Future<void> pickSongs(BuildContext context, WidgetRef ref) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final library = ref.read(musicLibraryProvider.notifier);
  final files = await ref.read(mediaPickerProvider).pick(MediaSource.files);
  if (files.isEmpty) return;
  final r = await library.import(
    files,
    ask: (file, record, {required sameSound}) =>
        askBannedSong(context, ref, record, file, sameSound: sameSound),
  );
  _show(messenger, [
    if (r.added > 0) l.musicImported('${r.added}'),
    if (r.existing > 0) l.musicExisting('${r.existing}'),
    for (final name in r.banned) l.musicImportBanned(name),
    for (final (name, problem, e) in r.failed)
      l.musicFileFailed(name, switch (problem) {
        SongProblem.noSound => l.musicNoSound,
        SongProblem.video => l.musicVideoFile,
        SongProblem.drm => l.musicDrm,
        SongProblem.unreadable => importErrorText(l, e),
      }),
  ]);
}
