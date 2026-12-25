// Opens a project an import made, the way the project list does; the project
// that is open is saved and closed first, after asking.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../voiceover/application/voice_controller.dart';
import '../application/package_job.dart';

/// Closes the dialog of [context] and opens the project. Returns why not, or
/// null when it went on or the user said no.
Future<String?> openImportedProject(
  BuildContext context,
  PackageImportResult imported,
) async {
  final c = ProviderScope.containerOf(context, listen: false);
  final l = AppLocalizations.of(context);
  final folder = importedFolder(imported);
  final editors = c.read(openEditorsProvider);
  final open = editors.current;
  if (open != null && open.projectFolder != folder) {
    if (c.read(videoExportRunningProvider)()) return l.pkgOpenExporting;
    final current = c
        .read(editorControllerProvider(open.projectFolder))
        .value
        ?.name;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.pkgOpenAsk(imported.name)),
        content: Text(l.pkgOpenAskNote(current ?? '')),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const ValueKey('pkg-open-confirm'),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.pkgOpenProject),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return null;
  }
  final router = c.read(appRouterProvider);
  Navigator.of(context).pop();
  if (open == null) {
    router.go(AppRoutes.editor(folder));
    return null;
  }
  if (open.projectFolder == folder) return null;
  final voice = voiceProvider(open.projectFolder);
  // A recording in progress is kept.
  if (c.read(voice.exists)) await c.read(voice.notifier).close();
  await open.settleText();
  router.go(AppRoutes.home);
  final left = Completer<void>();
  void look() {
    if (editors.current == null && !left.isCompleted) left.complete();
  }

  editors.addListener(look);
  look();
  await left.future.timeout(const Duration(seconds: 15), onTimeout: () {});
  editors.removeListener(look);
  router.go(AppRoutes.editor(folder));
  return null;
}
