// Entry points for importing media (F-002): picker (with the photo-library /
// files choice on phones), dropped paths, result snackbars and the
// permission hint.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/platform/media_picker.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../application/media_import_controller.dart';
import '../domain/media_item.dart';

/// Asks where to look when there is a choice, then for the files. Null =
/// cancelled, or refused (then it was told).
Future<List<String>?> pickMediaFiles(
  BuildContext context,
  MediaPicker picker,
) async {
  final l = AppLocalizations.of(context);
  var source = picker.sources.first;
  if (picker.sources.length > 1) {
    final chosen = await showModalBottomSheet<MediaSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final s in picker.sources)
              ListTile(
                key: ValueKey('import-source-${s.name}'),
                leading: Icon(
                  s == MediaSource.library
                      ? Icons.photo_library_outlined
                      : Icons.folder_open,
                ),
                title: Text(
                  s == MediaSource.library
                      ? l.importSourceLibrary
                      : l.importSourceFiles,
                ),
                onTap: () => Navigator.of(context).pop(s),
              ),
          ],
        ),
      ),
    );
    if (chosen == null) return null;
    source = chosen;
  }
  try {
    return await picker.pick(source);
  } on MediaPermissionDenied {
    if (context.mounted) await showPhotoPermissionHint(context);
    return null;
  }
}

/// Opens the platform picker and imports the picked files. With
/// [toTimeline] the clips are also placed at the playhead (F-002 2), with
/// [layersAt] pictures and videos become layers there (F-031).
Future<ImportResult?> pickAndImportMedia(
  BuildContext context,
  WidgetRef ref,
  String projectId, {
  bool toTimeline = false,
  int? layersAt,
}) async {
  final picked = await pickMediaFiles(context, ref.read(mediaPickerProvider));
  if (picked == null || picked.isEmpty || !context.mounted) return null;
  return importMediaLocators(
    context,
    ref,
    projectId,
    picked,
    toTimeline: toTimeline,
    layersAt: layersAt,
  );
}

/// Adds [item] as a layer at [atFl], or at the playhead (F-031). A file with
/// sound only is offered for an audio track instead.
Future<void> addLayer(
  BuildContext context,
  WidgetRef ref,
  String projectId,
  MediaItem item, {
  int? atFl,
  String? trackId,
}) async {
  final editor = ref.read(editorControllerProvider(projectId).notifier);
  if (item.kind == MediaKind.audio) {
    _soundOnly(context, editor, item.id);
    return;
  }
  await editor.addOverlay(item.id, atFl: atFl, trackId: trackId);
}

void _soundOnly(BuildContext context, EditorController editor, String id) {
  final l = AppLocalizations.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: const ValueKey('layer-sound-only'),
        content: Text(l.layerSoundOnly),
        action: SnackBarAction(
          label: l.layerAddToAudio,
          onPressed: () => editor.insertMedia(id),
        ),
      ),
    );
}

/// `Shift+P`: the item picked in the media pool, else what to do first.
Future<void> addPickedLayer(
  BuildContext context,
  WidgetRef ref,
  String projectId,
  String? mediaId,
) async {
  final s = ref.read(editorControllerProvider(projectId)).value;
  if (s == null) return;
  final item = s.media.where((m) => m.id == mediaId).firstOrNull;
  if (item != null) return addLayer(context, ref, projectId, item);
  final l = AppLocalizations.of(context);
  final empty = s.media.isEmpty;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: const ValueKey('layer-pick-first'),
        content: Text(empty ? l.layerPoolEmpty : l.layerPickMedia),
        action: empty
            ? SnackBarAction(
                label: l.importMedia,
                onPressed: () => pickAndImportMedia(
                  context,
                  ref,
                  projectId,
                  layersAt: s.playheadFl,
                ),
              )
            : null,
      ),
    );
}

/// Imports [locators] (picked or dropped) and shows the summary snackbar.
Future<ImportResult?> importMediaLocators(
  BuildContext context,
  WidgetRef ref,
  String projectId,
  List<String> locators, {
  bool toTimeline = false,
  int? layersAt,
  String? layerTrackId,
}) async {
  final editor = ref.read(editorControllerProvider(projectId).notifier);
  final messenger = ScaffoldMessenger.of(context);
  final l = AppLocalizations.of(context);
  final result = await ref
      .read(mediaImportProvider(projectId).notifier)
      .importLocators(
        locators,
        toTimeline: toTimeline,
        layersAt: layersAt,
        layerTrackId: layerTrackId,
      );
  if (result == null) return null;
  if (result.layerIds.isNotEmpty) editor.showOverlay(result.layerIds.last);
  if (result.soundOnlyId case final id?
      when result.layerIds.isEmpty && context.mounted) {
    _soundOnly(context, editor, id);
    return result;
  }
  final parts = <String>[
    if (result.skippedOverLimit > 0) l.importOverLimit(result.skippedOverLimit),
    if (result.cancelled)
      l.importCancelled(result.added + result.reused)
    else if (result.added > 0)
      l.importResultAdded(result.added),
    if (result.reusedName != null)
      l.importResultReusedOne(result.reusedName!)
    else if (result.reused > 0)
      l.importResultReused(result.reused),
    if (result.failed > 0) l.importResultFailed(result.failed),
  ];
  if (parts.isEmpty) return result;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: const ValueKey('import-result'),
        content: Text(parts.join(' · ')),
      ),
    );
  return result;
}

/// Guidance when photo-library access was refused (F-002 edge cases).
Future<void> showPhotoPermissionHint(BuildContext context) {
  final l = AppLocalizations.of(context);
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l.permissionPhotosTitle),
      content: Text(l.permissionPhotosBody),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.gotIt),
        ),
      ],
    ),
  );
}
