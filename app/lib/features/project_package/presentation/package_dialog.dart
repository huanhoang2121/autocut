// Ways into the package dialogs (F-073), and the dialog that goes from the
// choices to the running task to how it ended.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/platform/media_picker.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../application/package_job.dart';
import 'package_export_page.dart';
import 'package_import_page.dart';
import 'package_job_page.dart';

/// "Xuất gói dự án…" of the project in [folder].
Future<void> showPackageExport(
  BuildContext context, {
  required String folder,
  required String projectName,
}) => _show(context, folder: folder, projectName: projectName);

/// "Nhập gói…": asks for the file unless [locator] was dropped.
Future<void> showPackageImport(BuildContext context, {String? locator}) async {
  final c = ProviderScope.containerOf(context, listen: false);
  // Another task runs: show it instead of asking for a file in vain.
  if (!(c.read(packageJobProvider)?.busy ?? false)) {
    locator ??= await pickPackage(context);
    if (locator == null) return;
  }
  if (context.mounted) await _show(context, locator: locator ?? '');
}

/// The running or finished task.
Future<void> showPackageJob(BuildContext context) => _show(context);

/// The file picked by the user; null when cancelled or refused.
Future<String?> pickPackage(BuildContext context) async {
  final c = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  final l = AppLocalizations.of(context);
  try {
    return (await c.read(mediaPickerProvider).pick(MediaSource.files))
        .firstOrNull;
  } on Exception {
    messenger.showSnackBar(SnackBar(content: Text(l.pkgReadError)));
    return null;
  }
}

Future<void> _show(
  BuildContext context, {
  String? folder,
  String? projectName,
  String? locator,
}) async {
  final c = ProviderScope.containerOf(context, listen: false);
  final open = c.read(packageDialogsProvider);
  if (open.value > 0) return;
  final jobs = c.read(packageJobProvider.notifier);
  // A new task: what the last one had to say is out of date.
  if (folder != null || locator != null) jobs.dismiss();
  open.value++;
  try {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      routeSettings: const RouteSettings(name: 'project-package'),
      builder: (_) => PackageDialog(
        folder: folder,
        projectName: projectName,
        locator: locator,
      ),
    );
  } finally {
    open.value--;
  }
  // The result was seen.
  jobs.dismiss();
}

class PackageDialog extends ConsumerStatefulWidget {
  const PackageDialog({super.key, this.folder, this.projectName, this.locator});

  /// Project to export.
  final String? folder;
  final String? projectName;

  /// Package to import.
  final String? locator;

  @override
  ConsumerState<PackageDialog> createState() => _PackageDialogState();
}

class _PackageDialogState extends ConsumerState<PackageDialog> {
  late String? _folder = widget.folder;
  late String? _name = widget.projectName;
  late String? _locator = widget.locator;

  /// Shows the task instead of the choices.
  late bool _following;

  /// The task on screen is not the one asked for.
  late final bool _refused;
  bool _closed = false;
  PackageJob? _shown;

  @override
  void initState() {
    super.initState();
    final busy = ref.read(packageJobProvider)?.busy ?? false;
    final asked = _folder != null || _locator != null;
    _following = busy || !asked;
    _refused = busy && asked;
  }

  void _close() {
    if (_closed) return;
    _closed = true;
    Navigator.of(context).pop();
  }

  void _start(bool started) => setState(() => _following = started);

  void _back(ExportOrder order) {
    setState(() {
      _following = false;
      _folder = order.folder;
      _name = order.projectName;
    });
    ref.read(packageJobProvider.notifier).dismiss();
  }

  Future<void> _pickOther() async {
    final next = await pickPackage(context);
    if (next != null && mounted) setState(() => _locator = next);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(packageJobProvider, (before, job) {
      // Only a cancelled task goes away while it is busy.
      if (job != null || !(before?.busy ?? false)) return;
      if (!_following || !(ModalRoute.of(context)?.isActive ?? false)) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const ValueKey('pkg-cancelled'),
          content: Text(AppLocalizations.of(context).pkgCancelled),
        ),
      );
      _close();
    });
    // The last one stays on screen while the dialog fades out.
    final job = _shown = ref.watch(packageJobProvider) ?? _shown;
    final jobs = ref.read(packageJobProvider.notifier);
    if (_following) {
      return job == null
          ? const SizedBox.shrink()
          : PackageJobPage(
              job: job,
              refused: _refused,
              onClose: _close,
              onBack: _back,
            );
    }
    if (_folder case final folder?) {
      return PackageExportPage(
        folder: folder,
        projectName: _name ?? '',
        onClose: _close,
        onStart: (o) => _start(jobs.export(o)),
      );
    }
    return PackageImportPage(
      key: ValueKey(_locator),
      locator: _locator!,
      onClose: _close,
      onPickOther: () => unawaited(_pickOther()),
      onStart: (o) => _start(jobs.import(o)),
    );
  }
}
