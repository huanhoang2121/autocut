// The running task and how it ended (project-package.html C3, C4, C9, C10,
// B2, B5).

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/platform/system_shell.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../export/presentation/export_fields.dart';
import '../application/package_job.dart';
import 'package_export_page.dart' show onPhone;
import 'package_frame.dart';
import 'package_open.dart';
import 'package_texts.dart';

class PackageJobPage extends ConsumerWidget {
  const PackageJobPage({
    super.key,
    required this.job,
    required this.onClose,
    required this.onBack,
    this.refused = false,
  });

  final PackageJob job;

  /// Closes the dialog; a running task goes on.
  final VoidCallback onClose;

  /// Back to the choices of an export.
  final ValueChanged<ExportOrder> onBack;

  /// Another export or import was asked for while this one runs.
  final bool refused;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(packageJobProvider.notifier);
    return switch (job.phase) {
      PackagePhase.saving ||
      PackagePhase.running ||
      PackagePhase.finishing => _running(context, ctrl),
      PackagePhase.asking => _ask(context, ctrl),
      PackagePhase.failed => _failed(context, ctrl),
      PackagePhase.done when job.isExport => _exported(context, ref),
      PackagePhase.done => _Imported(job: job, onClose: onClose),
    };
  }

  String _title(AppLocalizations l) =>
      job.isExport ? l.pkgExportTitle : l.pkgImportTitle;

  Widget _running(BuildContext context, PackageJobController ctrl) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final order = job.order;
    final pct = (job.progress * 100).floor().clamp(0, 100);
    final verify = job.step == PackageStep.verify;
    final note = t.text.caption.copyWith(color: t.colors.text3);
    final facts = [
      if (job.bytesTotal > 0)
        l.pkgOf(
          bytesText(context, job.bytesDone),
          bytesText(context, job.bytesTotal),
        ),
      if (job.speed case final s?) l.pkgSpeed(bytesText(context, s)),
      if (job.eta case final eta? when !job.cancelling)
        l.exportEta(clockText(eta)),
    ].join(' · ');
    final compact = PackageFrame.compactOf(context);
    return PackageFrame(
      key: const ValueKey('pkg-page-running'),
      title: _title(l),
      subtitle: order.projectName,
      onClose: onClose,
      actions: [
        if (!compact) PackageAction('background', l.pkgBackground, onClose),
        PackageAction(
          'stop',
          l.cancel,
          job.cancelling || job.phase == PackagePhase.finishing
              ? null
              : ctrl.cancel,
        ),
      ],
      children: [
        if (refused) ...[
          AcNoteBox(
            l.pkgBusy,
            key: const ValueKey('pkg-busy'),
            color: t.colors.info,
          ),
          const SizedBox(height: AcSpace.s4),
        ],
        Semantics(
          liveRegion: true,
          child: Text(
            job.cancelling
                ? l.pkgCancelling
                : job.phase == PackagePhase.saving
                ? l.pkgSaving
                : job.phase == PackagePhase.finishing
                ? l.pkgFinishing
                : !job.isExport
                ? l.pkgImporting(pct)
                : verify
                ? l.pkgVerifying(pct)
                : l.pkgPacking(pct),
            key: const ValueKey('pkg-status'),
            style: t.text.titleS,
          ),
        ),
        const SizedBox(height: AcSpace.s3),
        LinearProgressIndicator(
          key: const ValueKey('pkg-progress'),
          value: job.phase == PackagePhase.running ? job.progress : null,
          minHeight: 6,
        ),
        const SizedBox(height: AcSpace.s3),
        Text(
          facts,
          key: const ValueKey('pkg-facts'),
          style: t.text.bodyS.copyWith(color: t.colors.text2),
        ),
        if (order is ExportOrder) ...[
          const SizedBox(height: AcSpace.s4),
          for (final (i, label) in [
            l.pkgStepSave,
            l.pkgStepCopy,
            l.pkgStepFinalize,
            if (order.request.thorough) l.pkgStepVerify,
          ].indexed)
            _StepRow(
              label,
              at: (job.phase == PackagePhase.saving ? 0 : 1 + job.step.index)
                  .compareTo(i),
            ),
        ],
        const SizedBox(height: AcSpace.s4),
        Text(
          !job.isExport
              ? l.pkgCancelImportNote
              : verify
              ? l.pkgCancelCheckNote
              : l.pkgCancelNote,
          style: note,
        ),
        if (compact) Text(l.pkgKeepOpen, style: note),
      ],
    );
  }

  Widget _ask(BuildContext context, PackageJobController ctrl) {
    final l = AppLocalizations.of(context);
    final damaged = job.imported!.damaged;
    return PackageFrame(
      key: const ValueKey('pkg-page-ask'),
      title: l.pkgImportTitle,
      subtitle: job.order.projectName,
      onClose: onClose,
      onEnter: () => ctrl.decide(accept: true),
      actions: [
        PackageAction('drop', l.pkgAskCancel, () => ctrl.decide(accept: false)),
        PackageAction(
          'rest',
          l.pkgAskRest,
          () => ctrl.decide(accept: true),
          main: true,
        ),
      ],
      children: [
        PackageLine(
          PackageLineKind.warning,
          l.pkgAskTitle(damaged.length),
          note:
              '${[for (final m in damaged) m.name].join(', ')}\n'
              '${l.pkgAskNote(clipsOf(damaged))}',
        ),
      ],
    );
  }

  Widget _failed(BuildContext context, PackageJobController ctrl) {
    final l = AppLocalizations.of(context);
    final order = job.order;
    final e = job.error!;
    // The same again; after other failures of an export the place or the
    // name may have to change first.
    final again = order is ImportOrder || isVerifyMismatch(e);
    final updateNeeded = e.error == AcError.notImplemented;
    final retry = again
        ? () => ctrl.retry()
        : () => onBack(order as ExportOrder);
    return PackageFrame(
      key: const ValueKey('pkg-page-failed'),
      title: _title(l),
      subtitle: order.projectName,
      onClose: onClose,
      onEnter: updateNeeded ? onClose : retry,
      actions: [
        PackageAction('done', l.closeLabel, onClose),
        if (!updateNeeded)
          PackageAction(
            'retry',
            isVerifyMismatch(e) ? l.pkgExportAgain : l.exportRetry,
            retry,
            main: true,
          ),
      ],
      children: [
        PackageLine(
          key: const ValueKey('pkg-error'),
          PackageLineKind.block,
          order is ExportOrder ? l.pkgExportFailed : l.pkgImportFailed,
          note: order is ExportOrder
              ? packageExportError(l, e)
              : packageImportError(l, e),
        ),
      ],
    );
  }

  Widget _exported(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final r = job.exported!;
    final asked = (job.order as ExportOrder).request.outputPath;
    final name = fileNameOf(r.path);
    return PackageFrame(
      key: const ValueKey('pkg-page-exported'),
      title: l.pkgExportTitle,
      subtitle: job.order.projectName,
      onClose: onClose,
      onEnter: onClose,
      actions: [
        if (!onPhone)
          PackageAction(
            'reveal',
            l.exportOpenFolder,
            () => ref.read(systemShellProvider).revealInFolder(r.path),
          ),
        PackageAction('done', l.pkgFinish, onClose, main: true),
      ],
      children: [
        PackageLine(
          key: const ValueKey('pkg-exported'),
          PackageLineKind.ok,
          l.pkgDone(bytesText(context, r.bytes)),
        ),
        SelectableText(
          r.path,
          key: const ValueKey('pkg-path'),
          style: t.text.bodyS.copyWith(color: t.colors.text2),
        ),
        const SizedBox(height: AcSpace.s3),
        if (name != fileNameOf(asked))
          PackageLine(
            key: const ValueKey('pkg-renamed'),
            PackageLineKind.info,
            l.pkgDoneRenamed(name),
          ),
        if ((job.order as ExportOrder).request.kind == PackageKind.usedRanges)
          PackageLine(
            key: const ValueKey('pkg-exported-parts'),
            PackageLineKind.info,
            r.partialMedia ? l.pkgDonePartial : l.pkgDoneWhole,
          ),
        if (r.verified == PackageVerified.full)
          PackageLine(PackageLineKind.ok, l.pkgVerified)
        else if (r.verified == PackageVerified.skipped)
          PackageLine(
            key: const ValueKey('pkg-verify-skipped'),
            PackageLineKind.info,
            l.pkgVerifySkipped,
          ),
      ],
    );
  }
}

/// Done, going on now or still to come.
class _StepRow extends StatelessWidget {
  const _StepRow(this.label, {required this.at});

  final String label;

  /// Positive when the task is past it, 0 = now.
  final int at;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AcSpace.s1),
      child: Row(
        children: [
          Icon(
            at > 0
                ? Icons.check
                : at == 0
                ? Icons.circle
                : Icons.circle_outlined,
            size: 14,
            color: at > 0
                ? t.colors.success
                : at == 0
                ? t.colors.accent
                : t.colors.text3,
          ),
          const SizedBox(width: AcSpace.s3),
          Expanded(
            child: Text(
              label,
              style: t.text.bodyS.copyWith(
                color: at < 0 ? t.colors.text3 : t.colors.text1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Summary of an import; on phones also offers to delete the package.
class _Imported extends StatefulWidget {
  const _Imported({required this.job, required this.onClose});

  final PackageJob job;
  final VoidCallback onClose;

  @override
  State<_Imported> createState() => _ImportedState();
}

class _ImportedState extends State<_Imported> {
  String? _problem;
  bool _opening = false;

  /// Null = not asked yet, else whether it is gone.
  bool? _deleted;
  bool _kept = false;

  PackageImportResult get r => widget.job.imported!;
  ImportOrder get order => widget.job.order as ImportOrder;

  Future<void> _open() async {
    if (_opening) return;
    _opening = true;
    final problem = await openImportedProject(context, r);
    _opening = false;
    if (mounted) setState(() => _problem = problem);
  }

  /// Not after an import that left damaged media out: the package is needed
  /// to try again (F-073 8).
  bool get _offerDelete =>
      onPhone &&
      r.packageReleased &&
      r.missingMedia.length <= order.inspection.missingMedia &&
      !order.locator.contains('://');

  void _delete() {
    var gone = false;
    try {
      File(order.locator).deleteSync();
      gone = true;
    } on FileSystemException {
      // Not ours to delete: said below.
    }
    setState(() => _deleted = gone);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final size = bytesText(
      context,
      r.packageBytes > 0 ? r.packageBytes : order.inspection.packageBytes,
    );
    return PackageFrame(
      key: const ValueKey('pkg-page-imported'),
      title: l.pkgImportTitle,
      onClose: widget.onClose,
      onEnter: _open,
      actions: [
        PackageAction('done', l.closeLabel, widget.onClose),
        PackageAction('open', l.pkgOpenProject, _open, main: true),
      ],
      children: [
        PackageLine(
          key: const ValueKey('pkg-imported'),
          PackageLineKind.ok,
          l.pkgImported(r.name),
          note: l.pkgSummaryMedia(
            order.inspection.mediaCount,
            bytesText(context, r.importedBytes),
          ),
        ),
        if (r.partialMedia)
          PackageLine(
            key: const ValueKey('pkg-imported-partial'),
            PackageLineKind.info,
            l.partialMediaTip,
          ),
        if (r.reusedMedia > 0)
          PackageLine(PackageLineKind.info, l.pkgReused(r.reusedMedia)),
        if (r.missingMedia.isNotEmpty)
          PackageLine(
            key: const ValueKey('pkg-still-missing'),
            PackageLineKind.warning,
            l.pkgStillMissing(
              r.missingMedia.length,
              clipsOf(r.missingMedia),
              someNames([for (final m in r.missingMedia) m.name]),
            ),
          ),
        if (r.missingFonts.isNotEmpty)
          PackageLine(
            key: const ValueKey('pkg-fonts-missing'),
            PackageLineKind.warning,
            l.pkgFontsMissing(r.missingFonts.length, someNames(r.missingFonts)),
          ),
        if (_problem case final x?)
          PackageLine(
            key: const ValueKey('pkg-open-problem'),
            PackageLineKind.block,
            x,
          ),
        if (_deleted case final gone?)
          PackageLine(
            key: const ValueKey('pkg-deleted'),
            gone ? PackageLineKind.ok : PackageLineKind.warning,
            gone ? l.pkgDeleted(size) : l.pkgDeleteFailed,
          )
        else if (_offerDelete && !_kept) ...[
          const SizedBox(height: AcSpace.s4),
          Text(l.pkgDeleteAsk(size), style: t.text.titleS),
          Text(
            l.pkgDeleteNote,
            style: t.text.bodyS.copyWith(color: t.colors.text2),
          ),
          const SizedBox(height: AcSpace.s3),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const ValueKey('pkg-keep-file'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => setState(() => _kept = true),
                  child: Text(l.pkgKeep),
                ),
              ),
              const SizedBox(width: AcSpace.s3),
              Expanded(
                child: OutlinedButton(
                  key: const ValueKey('pkg-delete-file'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: t.colors.danger,
                  ),
                  onPressed: _delete,
                  child: Text(l.pkgDelete),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
