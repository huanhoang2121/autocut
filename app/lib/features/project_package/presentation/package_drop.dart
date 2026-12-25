// A package dropped on the project list (project-package.html C14).

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../application/package_job.dart';
import '../domain/package_names.dart';
import 'package_dialog.dart';

class PackageDropArea extends ConsumerStatefulWidget {
  const PackageDropArea({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PackageDropArea> createState() => _PackageDropAreaState();
}

class _PackageDropAreaState extends ConsumerState<PackageDropArea> {
  bool _over = false;

  static bool get _desktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.linux);

  /// The list stays alive under the editor and under dialogs, where a drop
  /// is not meant for it.
  bool get _onTop => ModalRoute.of(context)?.isCurrent ?? true;

  void _enter(bool over) {
    final show = over && _onTop;
    if (show != _over) setState(() => _over = show);
  }

  void _drop(DropDoneDetails d) {
    _enter(false);
    if (!_onTop || d.files.isEmpty) return;
    final l = AppLocalizations.of(context);
    void say(String text) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
    if (ref.read(packageSupportProvider) == false) return say(l.pkgNeedUpdate);
    final packages = [
      for (final f in d.files)
        if (f.path.toLowerCase().endsWith(packageExtension)) f.path,
    ];
    if (packages.isEmpty) return say(l.pkgDropOnly);
    if (packages.length > 1) say(l.pkgDropOne);
    showPackageImport(context, locator: packages.first);
  }

  @override
  Widget build(BuildContext context) {
    if (!_desktop) return widget.child;
    final t = context.ac;
    final l = AppLocalizations.of(context);
    return DropTarget(
      onDragEntered: (_) => _enter(true),
      onDragExited: (_) => _enter(false),
      onDragDone: _drop,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (_over)
            IgnorePointer(
              child: Container(
                key: const ValueKey('pkg-drop'),
                margin: const EdgeInsets.all(AcSpace.s5),
                decoration: BoxDecoration(
                  color: t.colors.surface2.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(AcRadius.xl),
                  border: Border.all(color: t.colors.accent, width: 2),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.unarchive_outlined,
                      size: 32,
                      color: t.colors.accent,
                    ),
                    const SizedBox(height: AcSpace.s4),
                    Text(l.pkgDrop, style: t.text.titleM),
                    Text(
                      l.pkgDropNote,
                      style: t.text.bodyS.copyWith(color: t.colors.text2),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
