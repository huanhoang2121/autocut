// First page of the export dialog (project-package.html A1, B1): type, place,
// name and the check before the export.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/platform/app_paths.dart';
import '../../../core/platform/system_shell.dart';
import '../../../core/settings/prefs_store.dart';
import '../../ai_control/application/ai_control.dart' show kAppVersion;
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../export/presentation/export_fields.dart';
import '../application/package_job.dart';
import '../domain/package_check.dart';
import '../domain/package_names.dart';
import 'package_frame.dart';
import 'package_texts.dart';

bool get onPhone =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.android;

/// Where packages go until another folder is chosen. On phones the app's own
/// documents, which the Files app shows.
final packageFolderProvider = FutureProvider<String>((ref) async {
  if (onPhone) return (await getApplicationDocumentsDirectory()).path;
  return ref.read(systemShellProvider).defaultExportFolder();
});

class PackageExportPage extends ConsumerStatefulWidget {
  const PackageExportPage({
    super.key,
    required this.folder,
    required this.projectName,
    required this.onClose,
    required this.onStart,
  });

  /// Folder name under `projects/`.
  final String folder;
  final String projectName;
  final VoidCallback onClose;
  final ValueChanged<ExportOrder> onStart;

  @override
  ConsumerState<PackageExportPage> createState() => _PackageExportPageState();
}

class _PackageExportPageState extends ConsumerState<PackageExportPage> {
  static const _prefFolder = 'package.folder', _prefThorough = 'package.check';

  late final _name = TextEditingController(
    text: defaultPackageStem(widget.projectName, DateTime.now()),
  );
  bool _replaced = false;
  bool _thorough = false;
  PrefsStore? _prefs;

  /// Where the package goes; null while it is looked up.
  String? _place;

  EngineApi? _engine;
  EngineTask<PackageEstimate>? _task;
  int _run = 0;
  PackageEstimate? _estimate;
  EngineException? _error;

  bool get _open =>
      ref.read(openEditorsProvider).current?.projectFolder == widget.folder;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _stopTask();
    _name.dispose();
    super.dispose();
  }

  void _stopTask() {
    if (_task case final t? when t.id != 0) {
      _engine?.cancelTask(t.id).ignore();
    }
    _task = null;
  }

  Future<void> _load() async {
    final prefs = await ref.read(prefsStoreProvider.future);
    var folder = prefs.get<String>(_prefFolder);
    if (folder == null || !Directory(folder).existsSync()) {
      folder = await ref.read(packageFolderProvider.future);
    }
    if (!mounted) return;
    setState(() {
      _prefs = prefs;
      _place = folder;
      _thorough = prefs.get<bool>(_prefThorough) ?? false;
    });
    try {
      // The size is that of the saved project.
      await ref.read(packageJobProvider.notifier).saveIfOpen(widget.folder);
    } on EngineException {
      // Told when the export starts: it saves again.
    }
    await _measure();
  }

  Future<void> _measure() async {
    if (!mounted) return;
    final run = ++_run;
    _stopTask();
    setState(() {
      _estimate = null;
      _error = null;
    });
    try {
      final engine = await ref.read(engineProvider.future);
      _engine = engine;
      final paths = await ref.read(appPathsProvider.future);
      if (!mounted || run != _run) return;
      final task = _task = engine.estimatePackage(
        paths.projectDir(widget.folder),
        destination: _place,
      );
      final e = await task.result;
      if (!mounted || run != _run) return;
      _task = null;
      setState(() => _estimate = e);
    } on EngineException catch (e) {
      if (!mounted || run != _run) return;
      _task = null;
      if (e.error == AcError.notImplemented) {
        ref.read(packageSupportProvider.notifier).refused();
      }
      setState(() => _error = e);
    }
  }

  Future<void> _pickPlace() async {
    final l = AppLocalizations.of(context);
    final dir = await ref
        .read(systemShellProvider)
        .pickFolder(initial: _place, title: l.pkgPickFolder);
    if (dir == null || !mounted) return;
    _prefs?.set(_prefFolder, dir);
    setState(() => _place = dir);
    await _measure();
  }

  List<PackageCheckKind> get _checks => _estimate == null
      ? const []
      : checkPackageExport(_estimate!, PackageKind.full, projectOpen: _open);

  String get _stem => cleanPackageStem(_name.text);

  bool get _ready =>
      _estimate != null &&
      _place != null &&
      _stem.isNotEmpty &&
      !_checks.any((c) => c.blocks);

  void _start() {
    if (!_ready) return;
    widget.onStart(
      ExportOrder(
        folder: widget.folder,
        projectName: widget.projectName,
        request: PackageExportRequest(
          appVersion: kAppVersion,
          outputPath: p.join(_place!, '$_stem$packageExtension'),
          // The missing files were on screen.
          acceptMissing: _estimate!.missingMedia.isNotEmpty,
          thorough: _thorough,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final e = _estimate;
    final checks = _checks;
    final blocked = checks.where((c) => c.blocks).firstOrNull;
    final free = e?.destination?.freeBytes;
    final caption = t.text.caption.copyWith(color: t.colors.text3);
    return PackageFrame(
      title: l.pkgExportTitle,
      subtitle: l.pkgExportSubtitle,
      onClose: widget.onClose,
      onEnter: _start,
      actions: [
        PackageAction('cancel', l.cancel, widget.onClose),
        PackageAction(
          'start',
          l.pkgDoExport,
          _ready ? _start : null,
          main: true,
          tooltip: blocked == null ? null : _lineOf(l, blocked).$2,
        ),
      ],
      children: [
        Text(widget.projectName, style: t.text.titleS),
        if (e != null)
          Text(
            l.pkgContents(e.clipCount, e.mediaCount),
            key: const ValueKey('pkg-contents'),
            style: t.text.bodyS.copyWith(color: t.colors.text2),
          ),
        // On top: on a phone the rest of the checks may be out of sight.
        for (final c in checks)
          if (_urgent(c)) _checkLine(l, c),
        const SizedBox(height: AcSpace.s5),
        ExportRow(
          l.pkgKind,
          Column(
            children: [
              _KindCard(
                key: const ValueKey('pkg-kind-full'),
                title: l.pkgFull,
                note: l.pkgFullNote,
                size: _sizeText(l, PackageKind.full),
                selected: true,
              ),
              const SizedBox(height: AcSpace.s3),
              _KindCard(
                key: const ValueKey('pkg-kind-used'),
                title: l.pkgUsed,
                note: l.pkgUsedNote,
                size: l.pkgNotYet,
                selected: false,
              ),
            ],
          ),
        ),
        ExportRow(
          l.pkgFolder,
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _place ?? '…',
                      key: const ValueKey('pkg-folder'),
                      overflow: TextOverflow.ellipsis,
                      style: t.text.body,
                    ),
                    if (free != null)
                      Text(
                        l.pkgFree(bytesText(context, free)),
                        key: const ValueKey('pkg-free'),
                        style: caption,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AcSpace.s3),
              OutlinedButton(
                key: const ValueKey('pkg-pick-folder'),
                onPressed: _pickPlace,
                child: Text(l.exportFolderChange),
              ),
            ],
          ),
        ),
        ExportRow(
          l.pkgFileName,
          TextField(
            key: const ValueKey('pkg-name'),
            controller: _name,
            inputFormatters: [
              TextInputFormatter.withFunction((_, v) {
                final text = replaceInvalidChars(v.text);
                if (text == v.text) return v;
                _replaced = true;
                return v.copyWith(text: text);
              }),
            ],
            decoration: InputDecoration(
              suffixText: packageExtension,
              helperText: _replaced ? l.pkgNameReplaced : null,
              errorText: _stem.isEmpty ? l.pkgNameEmpty : null,
            ),
            onChanged: (_) => setState(() {}),
            // Keeps the focus when it cannot start yet.
            onEditingComplete: () {},
            onSubmitted: (_) => _start(),
          ),
        ),
        CheckboxListTile(
          key: const ValueKey('pkg-thorough'),
          value: _thorough,
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          title: Text(l.pkgThorough, style: t.text.body),
          subtitle: Text(l.pkgThoroughNote, style: caption),
          onChanged: (v) {
            _prefs?.set(_prefThorough, v);
            setState(() => _thorough = v ?? false);
          },
        ),
        const SizedBox(height: AcSpace.s4),
        Text(l.pkgChecks, style: t.text.label.copyWith(color: t.colors.text2)),
        const SizedBox(height: AcSpace.s2),
        if (_error case final x?)
          PackageLine(
            key: const ValueKey('pkg-estimate-error'),
            PackageLineKind.block,
            packageEstimateError(l, x),
          )
        else if (e == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AcSpace.s2),
            child: Text(
              l.pkgEstimating,
              key: const ValueKey('pkg-estimating'),
              style: caption,
            ),
          )
        else
          for (final c in checks)
            if (!_urgent(c)) _checkLine(l, c),
        const SizedBox(height: AcSpace.s3),
        Text(l.pkgPrivacy, style: caption),
      ],
    );
  }

  static bool _urgent(PackageCheckKind c) =>
      c.blocks || c == PackageCheckKind.missingMedia;

  Widget _checkLine(AppLocalizations l, PackageCheckKind c) {
    final (kind, text) = _lineOf(l, c);
    return PackageLine(
      key: ValueKey('pkg-check-${c.name}'),
      kind,
      text,
      note: c == PackageCheckKind.missingMedia ? l.pkgMissingNote : null,
    );
  }

  String _sizeText(AppLocalizations l, PackageKind kind) {
    final bytes = _estimate?.bytes[kind];
    return bytes == null ? '…' : l.pkgAbout(bytesText(context, bytes));
  }

  (PackageLineKind, String) _lineOf(AppLocalizations l, PackageCheckKind c) {
    final e = _estimate!;
    String size(int? b) => bytesText(context, b ?? 0);
    final bytes = e.bytes[PackageKind.full] ?? 0;
    final need = size(bytesWithReserve(bytes));
    final free = size(e.destination?.freeBytes);
    return switch (c) {
      PackageCheckKind.missingMedia => (
        PackageLineKind.warning,
        l.pkgMissing(
          e.missingMedia.length,
          clipsOf(e.missingMedia),
          someNames([for (final m in e.missingMedia) m.name]),
        ),
      ),
      PackageCheckKind.diskOk => (PackageLineKind.ok, l.pkgDiskOk(need, free)),
      PackageCheckKind.diskLow => (
        PackageLineKind.block,
        l.pkgDiskLow(need, free),
      ),
      PackageCheckKind.fileTooLarge => (
        PackageLineKind.block,
        l.pkgTooLarge(size(e.destination?.maxFileBytes), size(bytes)),
      ),
      PackageCheckKind.partialMedia => (PackageLineKind.block, l.pkgPartial),
      PackageCheckKind.systemFonts => (
        PackageLineKind.info,
        l.pkgFonts(e.systemFonts.length, someNames(e.systemFonts)),
      ),
      PackageCheckKind.projectOpen => (PackageLineKind.info, l.pkgOpenNote),
    };
  }
}

/// Radio card of a package type. Only the first can be chosen in this
/// version, so the cards do not react.
class _KindCard extends StatelessWidget {
  const _KindCard({
    super.key,
    required this.title,
    required this.note,
    required this.size,
    required this.selected,
  });

  final String title;
  final String note;
  final String size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: selected,
      child: Opacity(
        opacity: selected ? 1 : 0.5,
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.all(AcSpace.s4),
          decoration: BoxDecoration(
            color: selected ? t.colors.accentSoft : t.colors.surface2,
            borderRadius: BorderRadius.circular(AcRadius.md),
            border: Border.all(
              color: selected ? t.colors.accent : t.colors.border,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                size: 18,
                color: selected ? t.colors.accent : t.colors.text3,
              ),
              const SizedBox(width: AcSpace.s4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: t.text.titleS),
                    Text(
                      note,
                      style: t.text.bodyS.copyWith(color: t.colors.text2),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AcSpace.s3),
              Text(size, style: t.text.label),
            ],
          ),
        ),
      ),
    );
  }
}
