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
import '../../editor/presentation/engine_error_text.dart';
import '../../export/presentation/export_fields.dart';
import '../../media/presentation/relink_actions.dart';
import '../../projects/application/projects_controller.dart';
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

  /// Picked here; never remembered, the full package always comes first.
  PackageKind? _chosen;
  final _kinds = FocusNode(debugLabel: 'package kind');

  /// Where the package goes; null while it is looked up.
  String? _place;

  EngineApi? _engine;
  EngineTask<PackageEstimate>? _task;
  int _run = 0;
  PackageEstimate? _estimate;
  EngineException? _error;

  /// Files are being relinked; what came of it.
  bool _relinking = false;
  RelinkDone? _relinked;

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
    _kinds.dispose();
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

  /// "Liên kết lại…" at the missing files (D1): opens the project for it when
  /// it is not on screen, then measures again.
  Future<void> _relink() async {
    if (_relinking) return;
    setState(() => _relinking = true);
    final provider = editorControllerProvider(widget.folder);
    final open = ref.listenManual(provider, (_, _) {});
    try {
      await ref.read(provider.future);
      if (!mounted) return;
      final done = await relinkMedia(
        context,
        widget.folder,
        only: {for (final m in _estimate!.missingMedia) m.mediaId},
      );
      if (!mounted || done.ids.isEmpty) return;
      final editor = ref.read(provider.notifier);
      await editor.engine.saveProjectNow(editor.handle);
      if (!mounted) return;
      final before = _relinked;
      _relinked = (
        ids: {...?before?.ids, ...done.ids},
        cut: (before?.cut ?? 0) + done.cut,
      );
      unawaited(ref.read(projectsControllerProvider.notifier).refresh());
      unawaited(_measure());
    } on EngineException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const ValueKey('pkg-relink-error'),
          content: Text(engineErrorText(AppLocalizations.of(context), e)),
        ),
      );
    } finally {
      open.close();
      if (mounted) setState(() => _relinking = false);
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
      : checkPackageExport(_estimate!, _kind, projectOpen: _open);

  PackageKind get _kind => packageKindFor(_estimate, _chosen);

  void _choose(PackageKind kind) {
    if (_estimate?.bytes.containsKey(kind) ?? false) {
      setState(() => _chosen = kind);
    }
  }

  /// Arrow keys go from one kind to the other; Enter exports as it does
  /// everywhere in the dialog.
  KeyEventResult _onKindKey(FocusNode _, KeyEvent e) {
    if (e is KeyDownEvent &&
        (e.logicalKey == LogicalKeyboardKey.enter ||
            e.logicalKey == LogicalKeyboardKey.numpadEnter)) {
      _start();
      return KeyEventResult.handled;
    }
    final kind = switch (e.logicalKey) {
      LogicalKeyboardKey.arrowLeft ||
      LogicalKeyboardKey.arrowUp => PackageKind.full,
      LogicalKeyboardKey.arrowRight ||
      LogicalKeyboardKey.arrowDown => PackageKind.usedRanges,
      _ => null,
    };
    if (kind == null) return KeyEventResult.ignored;
    if (e is KeyDownEvent) _choose(kind);
    return KeyEventResult.handled;
  }

  String get _stem => cleanPackageStem(_name.text);

  bool get _ready =>
      !_relinking &&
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
          kind: _kind,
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
        if (_relinked case final r?)
          PackageLine(
            key: const ValueKey('pkg-relinked'),
            PackageLineKind.ok,
            relinkDoneText(l, r),
          ),
        const SizedBox(height: AcSpace.s5),
        ExportRow(
          l.pkgKind,
          Focus(
            focusNode: _kinds,
            onKeyEvent: _onKindKey,
            onFocusChange: (_) => setState(() {}),
            child: _kindCards(l),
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

  Widget _kindCards(AppLocalizations l) {
    final e = _estimate;
    final partial = e?.partialMedia ?? false;
    Widget card(PackageKind kind, Key key, String title, String note) {
      final made = e?.bytes.containsKey(kind) ?? false;
      return _KindCard(
        key: key,
        title: title,
        note: note,
        size: e == null || made
            ? _sizeText(l, kind)
            : kind == PackageKind.full
            ? '—'
            : l.pkgNotYet,
        selected: _kind == kind,
        focused: _kind == kind && _kinds.hasFocus,
        onTap: made
            ? () {
                _kinds.requestFocus();
                _choose(kind);
              }
            : null,
      );
    }

    final cards = [
      card(
        PackageKind.full,
        const ValueKey('pkg-kind-full'),
        l.pkgFull,
        partial && !e!.bytes.containsKey(PackageKind.full)
            ? l.pkgFullGone
            : l.pkgFullNote,
      ),
      card(
        PackageKind.usedRanges,
        const ValueKey('pkg-kind-used'),
        l.pkgUsed,
        partial ? '${l.pkgUsedHere}. ${l.pkgUsedNote}' : l.pkgUsedNote,
      ),
    ];
    if (AcWindowClass.of(MediaQuery.sizeOf(context).width).isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          cards[0],
          const SizedBox(height: AcSpace.s3),
          cards[1],
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: cards[0]),
          const SizedBox(width: AcSpace.s3),
          Expanded(child: cards[1]),
        ],
      ),
    );
  }

  static bool _urgent(PackageCheckKind c) =>
      c.blocks || c == PackageCheckKind.missingMedia;

  Widget _checkLine(AppLocalizations l, PackageCheckKind c) {
    final (kind, text) = _lineOf(l, c);
    final line = PackageLine(
      key: ValueKey('pkg-check-${c.name}'),
      kind,
      text,
      note: c == PackageCheckKind.missingMedia ? l.pkgMissingNote : null,
    );
    final other =
        c == PackageCheckKind.diskLow || c == PackageCheckKind.fileTooLarge
        ? packageKindThatFits(_estimate!, _kind)
        : null;
    if (c == PackageCheckKind.missingMedia) {
      return _withButton(
        line,
        OutlinedButton(
          key: const ValueKey('pkg-relink'),
          onPressed: _relinking ? null : _relink,
          child: Text(l.relinkMenu),
        ),
      );
    }
    if (other == null) return line;
    return _withButton(
      line,
      OutlinedButton(
        key: const ValueKey('pkg-switch-used'),
        onPressed: () => _choose(other),
        child: Text(
          l.pkgSwitchUsed(bytesText(context, _estimate!.bytes[other]!)),
        ),
      ),
    );
  }

  static Widget _withButton(Widget line, Widget button) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        line,
        Padding(
          padding: const EdgeInsets.only(left: 16 + AcSpace.s3),
          child: button,
        ),
      ],
    );
  }

  String _sizeText(AppLocalizations l, PackageKind kind) {
    final bytes = _estimate?.bytes[kind];
    return bytes == null ? '…' : l.pkgAbout(bytesText(context, bytes));
  }

  (PackageLineKind, String) _lineOf(AppLocalizations l, PackageCheckKind c) {
    final e = _estimate!;
    String size(int? b) => bytesText(context, b ?? 0);
    final bytes = e.bytes[_kind] ?? 0;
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
      PackageCheckKind.partialKept => (PackageLineKind.info, l.pkgPartialKept),
      PackageCheckKind.wholeMedia => (
        PackageLineKind.info,
        l.pkgWhole(
          e.wholeMedia.length,
          someNames([for (final m in e.wholeMedia) m.name]),
        ),
      ),
      PackageCheckKind.systemFonts => (
        PackageLineKind.info,
        l.pkgFonts(e.systemFonts.length, someNames(e.systemFonts)),
      ),
      PackageCheckKind.projectOpen => (PackageLineKind.info, l.pkgOpenNote),
    };
  }
}

/// `PackageTypeOption`: radio card of a package type; without [onTap] it
/// cannot be chosen.
class _KindCard extends StatelessWidget {
  const _KindCard({
    super.key,
    required this.title,
    required this.note,
    required this.size,
    required this.selected,
    required this.focused,
    this.onTap,
  });

  final String title;
  final String note;
  final String size;
  final bool selected;
  final bool focused;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    // The chosen one stays lit while the size is measured again.
    final on = selected || onTap != null;
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: on,
      child: Opacity(
        opacity: on ? 1 : 0.5,
        child: Material(
          color: selected ? t.colors.accentSoft : t.colors.surface2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AcRadius.md),
            side: BorderSide(
              color: focused
                  ? t.colors.text1
                  : selected
                  ? t.colors.accent
                  : t.colors.border,
              width: selected ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            canRequestFocus: false,
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.all(AcSpace.s4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: selected ? t.colors.accent : t.colors.text3,
                  ),
                  const SizedBox(width: AcSpace.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: t.text.titleS),
                        Text(size, style: t.text.label),
                        const SizedBox(height: AcSpace.s1),
                        Text(
                          note,
                          style: t.text.bodyS.copyWith(color: t.colors.text2),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
