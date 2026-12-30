// What the screens do with a download: questions, messages, and what comes
// after it (F-062 6).

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import '../../../core/platform/system_shell.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../media/application/media_import_controller.dart';
import '../../profanity/presentation/profanity_actions.dart' show confirmDialog;
import '../../projects/application/projects_controller.dart';
import '../../talkshow/presentation/talkshow_screen.dart' show LiveActions;
import '../application/downloads_controller.dart';
import '../domain/download_item.dart';

class DownloadActions {
  DownloadActions(this.context, this.ref);

  final BuildContext context;
  final WidgetRef ref;

  AppLocalizations get _l => AppLocalizations.of(context);
  DownloadsController get _c => ref.read(downloadsProvider.notifier);

  void say(String text) => ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> cancel(DownloadItem i) async {
    final yes = await confirmDialog(
      context,
      _l.dlCancelTitle(i.video.title),
      _l.dlCancelBody,
      _l.dlCancelYes,
    );
    if (yes) await _c.remove(i.id);
  }

  Future<void> deleteFile(DownloadItem i) async {
    final yes = await confirmDialog(
      context,
      _l.dlDeleteTitle(p.basename(i.path ?? '')),
      _l.dlDeleteBody,
      _l.dlDeleteYes,
    );
    if (!yes) return;
    try {
      await _c.deleteFile(i.id);
    } on FileSystemException {
      if (context.mounted) say(_l.dlDeleteFailed);
    }
  }

  bool _there(DownloadItem i) {
    final ok = i.path != null && File(i.path!).existsSync();
    if (!ok) say(_l.dlGone);
    return ok;
  }

  Future<void> reveal(DownloadItem i) async {
    if (_there(i)) await ref.read(systemShellProvider).revealInFolder(i.path!);
  }

  Future<void> copyReport(DownloadItem? i) async {
    final text = await _c.report(i);
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) say(_l.dlCopied);
  }

  /// [before] closes what lies above the screens, e.g. a dialog.
  Future<void> run(
    DownloadItem i,
    AfterDownload what, {
    VoidCallback? before,
  }) async {
    if (!_there(i)) return;
    final path = i.path!;
    // The dialog and its context go; these stay.
    final router = ref.read(appRouterProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final downloads = _c;
    switch (what) {
      case AfterDownload.save:
        return;
      case AfterDownload.thisProject:
        if (!await downloads.addToProject(i.id, i.project ?? '') &&
            context.mounted) {
          say(_l.dlNotOpen);
        }
      case AfterDownload.talkshow:
        if (!await LiveActions(context, ref).add([path])) return;
        downloads.done(i.id);
        if (context.mounted) before?.call();
        router.go(AppRoutes.talkshow);
      case AfterDownload.newProject || AfterDownload.thumbnail:
        final messenger = ScaffoldMessenger.maybeOf(context);
        final l = _l;
        final thumbnail = what == AfterDownload.thumbnail;
        try {
          final folder = await ref
              .read(projectsControllerProvider.notifier)
              .create(
                name: p.basenameWithoutExtension(path),
                aspect: thumbnail
                    ? ProjectAspect.landscape
                    : ProjectAspect.portrait,
                creatorId: await ref.read(selectedCreatorProvider.future),
              );
          downloads.done(i.id);
          if (context.mounted) before?.call();
          if (thumbnail) {
            router.go(AppRoutes.thumbnail(folder, import: path));
          } else {
            router.go(AppRoutes.editor(folder));
            await _importInto(container, folder, path);
          }
        } on EngineException catch (e) {
          messenger?.showSnackBar(
            SnackBar(
              content: Text(l.actionFailed(e.message ?? e.error.wireName)),
            ),
          );
        }
    }
  }

  static Future<void> _importInto(
    ProviderContainer container,
    String project,
    String path,
  ) async {
    // Held until it is in, also when the page is slow to appear.
    final editor = container.listen(
      editorControllerProvider(project),
      (_, _) {},
    );
    final media = container.listen(mediaImportProvider(project), (_, _) {});
    try {
      await container.read(editorControllerProvider(project).future);
      await container
          .read(mediaImportProvider(project).notifier)
          .importLocators([path], toTimeline: true);
    } finally {
      media.close();
      editor.close();
    }
  }
}
