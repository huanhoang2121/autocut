// Always on top of every screen: the "AI in control" badge (F-075 AC 10-11)
// and the questions an AI client raises (AC 35).

import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../application/ai_control.dart';
import '../application/ai_state.dart';
import 'ai_settings.dart';

class AiControlOverlay extends ConsumerStatefulWidget {
  const AiControlOverlay({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AiControlOverlay> createState() => _AiControlOverlayState();
}

class _AiControlOverlayState extends ConsumerState<AiControlOverlay> {
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onExitRequested: () async {
      await ref.read(aiControlProvider.notifier).shutdown();
      return AppExitResponse.exit;
    },
    onResume: () {
      if (ref.read(aiControlProvider).status == AiServerStatus.on) {
        ref.read(aiControlProvider.notifier).onFocus();
      }
    },
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(aiControlProvider);
    return Stack(
      children: [
        widget.child,
        if (s.supported)
          Positioned(
            right: AcSpace.s5,
            bottom: AcSpace.s7,
            child: _Badge(clients: s.clients, exports: s.exports),
          ),
        if (s.confirms.firstOrNull case final c?)
          Positioned.fill(
            child: _Question(key: ValueKey(c.id), confirm: c),
          ),
      ],
    );
  }
}

class _Badge extends ConsumerStatefulWidget {
  const _Badge({required this.clients, required this.exports});

  final List<AiClientInfo> clients;
  final List<AiExport> exports;

  @override
  ConsumerState<_Badge> createState() => _BadgeState();
}

class _BadgeState extends ConsumerState<_Badge> {
  /// A script connects for a few milliseconds per command: the badge stays a
  /// moment instead of flickering.
  static const _linger = Duration(milliseconds: 800);

  List<AiClientInfo> _shown = const [];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _shown = widget.clients;
  }

  @override
  void didUpdateWidget(_Badge old) {
    super.didUpdateWidget(old);
    if (widget.clients.isNotEmpty) {
      _timer?.cancel();
      _timer = null;
      _shown = widget.clients;
    } else if (_shown.isNotEmpty) {
      _timer ??= Timer(_linger, () {
        _timer = null;
        if (mounted) setState(() => _shown = const []);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final running = widget.exports.where((e) => e.running).toList();
    if (_shown.isEmpty && running.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final ctrl = ref.read(aiControlProvider.notifier);
    final names = <String, int>{};
    for (final c in _shown) {
      names[c.name] = (names[c.name] ?? 0) + 1;
    }
    Widget row(IconData icon, String text, String action, VoidCallback run) =>
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: t.colors.success),
            const SizedBox(width: AcSpace.s3),
            Flexible(
              child: Text(
                text,
                style: t.text.label,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AcSpace.s3),
            TextButton(onPressed: run, child: Text(action)),
          ],
        );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: Material(
        key: const ValueKey('ai-badge'),
        color: t.colors.surface3,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AcRadius.lg),
          side: BorderSide(color: t.colors.success),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AcSpace.s4, 2, AcSpace.s2, 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (names.isNotEmpty)
                InkWell(
                  onTap: () {
                    final c = ref
                        .read(appRouterProvider)
                        .routerDelegate
                        .navigatorKey
                        .currentContext;
                    if (c != null) showAiSettings(c);
                  },
                  child: row(
                    Icons.smart_toy_outlined,
                    l.aiActive(
                      [
                        for (final e in names.entries)
                          e.value > 1 ? '${e.key} (${e.value})' : e.key,
                      ].join(', '),
                    ),
                    l.aiDisconnect,
                    ctrl.disconnectAll,
                  ),
                ),
              for (final e in running)
                row(
                  Icons.movie_creation_outlined,
                  l.aiExporting(
                        p.basename(e.path),
                        (e.progress * 100).floor(),
                      ) +
                      (e.fallback ? ' · ${l.aiExportFallback}' : ''),
                  l.cancel,
                  () => ctrl.cancelExport(e.id),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Question extends ConsumerStatefulWidget {
  const _Question({super.key, required this.confirm});

  final AiConfirm confirm;

  @override
  ConsumerState<_Question> createState() => _QuestionState();
}

class _QuestionState extends ConsumerState<_Question> {
  bool _remember = false;

  static String _duration(Duration d) {
    final s = (d.inMilliseconds / 1000).round();
    final m = s ~/ 60;
    return m == 0 ? '${s}s' : '${m}m ${s % 60}s';
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final c = widget.confirm;
    final value = c.value ?? '';
    final lines = [
      for (final k in c.kinds)
        switch (k) {
          AiConfirmKind.connect => l.aiConfirmConnect,
          AiConfirmKind.deleteClips => l.aiConfirmDelete(
            c.clips,
            _duration(c.duration),
            c.percent,
          ),
          AiConfirmKind.setAspect => l.aiConfirmAspect(value),
          AiConfirmKind.setFps => l.aiConfirmFps(value),
          AiConfirmKind.forceRelink => l.aiConfirmRelink,
          AiConfirmKind.openProject => l.aiConfirmOpen(value),
          AiConfirmKind.closeProject => l.aiConfirmClose(value),
        },
    ];
    final canRemember = c.kinds.every((k) => k.canRemember);
    void answer(bool allow) => ref
        .read(aiControlProvider.notifier)
        .answer(c.id, allow: allow, remember: _remember);
    // Nothing is focused by itself: Enter or Space meant for the editor
    // must not say yes.
    return ColoredBox(
      color: t.colors.scrim,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Material(
            key: const ValueKey('ai-confirm'),
            color: t.colors.surface2,
            elevation: 12,
            borderRadius: BorderRadius.circular(AcRadius.xl),
            child: Padding(
              padding: const EdgeInsets.all(AcSpace.s7),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.aiConfirmTitle(c.client), style: t.text.titleM),
                  const SizedBox(height: AcSpace.s4),
                  for (final line in lines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AcSpace.s2),
                      child: Text(line, style: t.text.body),
                    ),
                  if (c.exporting)
                    Text(
                      l.aiConfirmExporting,
                      style: t.text.bodyS.copyWith(color: t.colors.warning),
                    ),
                  const SizedBox(height: AcSpace.s3),
                  Text(
                    canRemember ? l.aiConfirmUndo : l.aiConfirmTimeout,
                    style: t.text.caption.copyWith(color: t.colors.text3),
                  ),
                  if (canRemember)
                    CheckboxListTile(
                      key: const ValueKey('ai-confirm-remember'),
                      value: _remember,
                      onChanged: (v) => setState(() => _remember = v ?? false),
                      title: Text(l.aiConfirmRemember, style: t.text.bodyS),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                    ),
                  const SizedBox(height: AcSpace.s4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        key: const ValueKey('ai-confirm-deny'),
                        onPressed: () => answer(false),
                        child: Text(l.aiDeny),
                      ),
                      const SizedBox(width: AcSpace.s3),
                      FilledButton(
                        key: const ValueKey('ai-confirm-allow'),
                        onPressed: () => answer(true),
                        child: Text(l.aiAllow),
                      ),
                    ],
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
