// First page of the import dialog (project-package.html A2, B3, C6-C8): the
// package is checked, then the user says yes. Nothing is written before.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/partial_media_chip.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/platform/app_paths.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../export/presentation/export_fields.dart';
import '../application/package_job.dart';
import '../domain/package_names.dart';
import 'package_frame.dart';
import 'package_texts.dart';

/// Kept free on the device besides the project (F-073 6).
const _reserveBytes = 1 << 30;

class PackageImportPage extends ConsumerStatefulWidget {
  const PackageImportPage({
    super.key,
    required this.locator,
    required this.onClose,
    required this.onPickOther,
    required this.onStart,
  });

  final String locator;
  final VoidCallback onClose;
  final VoidCallback onPickOther;
  final ValueChanged<ImportOrder> onStart;

  @override
  ConsumerState<PackageImportPage> createState() => _PackageImportPageState();
}

class _PackageImportPageState extends ConsumerState<PackageImportPage> {
  EngineApi? _engine;
  int _task = 0;
  PackageInspection? _found;
  EngineException? _error;
  final _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    unawaited(_inspect());
  }

  @override
  void dispose() {
    if (_task != 0) _engine?.cancelTask(_task).ignore();
    super.dispose();
  }

  Future<void> _inspect() async {
    try {
      final engine = await ref.read(engineProvider.future);
      _engine = engine;
      final paths = await ref.read(appPathsProvider.future);
      if (!mounted) return;
      final task = engine.inspectPackage(
        widget.locator,
        projectsDir: paths.projectsDir,
      );
      _task = task.id;
      final r = await task.result;
      _task = 0;
      if (mounted) setState(() => _found = r);
    } on EngineException catch (e) {
      _task = 0;
      if (!mounted) return;
      if (e.error == AcError.notImplemented) {
        ref.read(packageSupportProvider.notifier).refused();
      }
      setState(() => _error = e);
    }
  }

  /// Null = the name in the package is free to use.
  String? _newName(AppLocalizations l) => _found!.existingProjects.isEmpty
      ? null
      : importedName(
          _found!.projectName,
          l.pkgImportSuffix(DateFormat('dd-MM-yyyy HH:mm').format(_now)),
        );

  void _start() {
    final found = _found;
    if (found == null || !found.fits) return;
    final name = _newName(AppLocalizations.of(context));
    widget.onStart(
      ImportOrder(
        locator: widget.locator,
        inspection: found,
        projectName: name ?? found.projectName,
        newName: name,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final found = _found, error = _error;
    return PackageFrame(
      title: l.pkgImportTitle,
      subtitle: fileNameOf(widget.locator),
      onClose: widget.onClose,
      onEnter: found == null ? null : _start,
      actions: [
        PackageAction('cancel', l.cancel, widget.onClose),
        if (error != null)
          PackageAction('other', l.pkgOtherFile, widget.onPickOther, main: true)
        else
          PackageAction(
            'start',
            l.pkgDoImport,
            found?.fits ?? false ? _start : null,
            main: true,
          ),
      ],
      children: error != null
          ? [
              PackageLine(
                key: const ValueKey('pkg-inspect-error'),
                PackageLineKind.block,
                // Nothing was written yet.
                error.error == AcError.io
                    ? l.pkgReadError
                    : packageImportError(l, error),
              ),
            ]
          : found == null
          ? [
              Row(
                children: [
                  const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: AcSpace.s4),
                  Text(l.pkgInspecting, key: const ValueKey('pkg-inspecting')),
                ],
              ),
            ]
          : _details(context, l, found),
    );
  }

  List<Widget> _details(
    BuildContext context,
    AppLocalizations l,
    PackageInspection r,
  ) {
    final t = context.ac;
    final free = bytesText(context, r.freeBytes ?? 0);
    final name = _newName(l);
    Widget row(String label, String value) =>
        ExportRow(label, Text(value, style: t.text.body));
    return [
      Text(
        r.projectName,
        key: const ValueKey('pkg-project'),
        style: t.text.titleS,
      ),
      const SizedBox(height: AcSpace.s3),
      Align(
        alignment: Alignment.centerLeft,
        child: AcChip(
          '${r.partialMedia ? '$partialGlyph ' : ''}'
          '${r.kind == PackageKind.full ? l.pkgFull : l.pkgUsed}',
          key: const ValueKey('pkg-inspected-kind'),
        ),
      ),
      const SizedBox(height: AcSpace.s5),
      row(
        l.pkgFrom,
        [
          'Autocut ${r.writerApp}'.trim(),
          if (r.writerPlatform.isNotEmpty) platformName(r.writerPlatform),
          if (r.createdAt case final at?)
            DateFormat('dd/MM/yyyy HH:mm').format(at),
        ].join(' · '),
      ),
      row(l.pkgMediaLabel, l.pkgFiles(r.mediaCount)),
      row(l.pkgNeed, bytesText(context, r.requiredBytes)),
      PackageLine(
        key: const ValueKey('pkg-room'),
        r.fits ? PackageLineKind.ok : PackageLineKind.block,
        r.fits
            ? l.pkgRoomOk(bytesText(context, r.requiredBytes), free)
            : l.pkgRoomLow(
                bytesText(context, r.requiredBytes + _reserveBytes),
                free,
              ),
      ),
      if (r.truncated)
        PackageLine(
          key: const ValueKey('pkg-truncated'),
          PackageLineKind.warning,
          l.pkgTruncated,
        ),
      if (r.missingMedia > 0)
        PackageLine(
          key: const ValueKey('pkg-source-missing'),
          PackageLineKind.warning,
          l.pkgSourceMissing(r.missingMedia),
        ),
      if (name != null)
        PackageLine(
          key: const ValueKey('pkg-exists'),
          PackageLineKind.info,
          l.pkgExists(name),
        ),
      if (r.unsupportedFeatures.isNotEmpty)
        PackageLine(
          key: const ValueKey('pkg-unsupported'),
          PackageLineKind.info,
          l.pkgUnsupported,
        ),
    ];
  }
}
