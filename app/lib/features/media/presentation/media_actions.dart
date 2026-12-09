// Entry points for importing media (F-002): picker (with the photo-library /
// files choice on phones), dropped paths, result snackbars and the
// permission hint.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/platform/media_picker.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../application/media_import_controller.dart';

/// Opens the platform picker and imports the picked files. With
/// [toTimeline] the clips are also placed at the playhead (F-002 2).
Future<void> pickAndImportMedia(
  BuildContext context,
  WidgetRef ref,
  String projectId, {
  bool toTimeline = false,
}) async {
  final picker = ref.read(mediaPickerProvider);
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
    if (chosen == null) return;
    source = chosen;
  }
  final List<String> picked;
  try {
    picked = await picker.pick(source);
  } on MediaPermissionDenied {
    if (context.mounted) await showPhotoPermissionHint(context);
    return;
  }
  if (picked.isEmpty || !context.mounted) return;
  await importMediaLocators(
    context,
    ref,
    projectId,
    picked,
    toTimeline: toTimeline,
  );
}

/// Imports [locators] (picked or dropped) and shows the summary snackbar.
Future<void> importMediaLocators(
  BuildContext context,
  WidgetRef ref,
  String projectId,
  List<String> locators, {
  bool toTimeline = false,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final l = AppLocalizations.of(context);
  final result = await ref
      .read(mediaImportProvider(projectId).notifier)
      .importLocators(locators, toTimeline: toTimeline);
  if (result == null) return;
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
  if (parts.isEmpty) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: const ValueKey('import-result'),
        content: Text(parts.join(' · ')),
      ),
    );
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
