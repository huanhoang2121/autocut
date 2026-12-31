// Settings of the AI control channel (F-075 A, B): mode, access code, how to
// connect, log.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/platform/system_shell.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../captions/presentation/caption_actions.dart';
import '../application/ai_control.dart';
import '../application/ai_state.dart';

/// Where the build puts the `autocut` tool. In its own folder: next to the
/// app both would be called autocut.exe.
String get aiCliPath {
  final app = p.dirname(Platform.resolvedExecutable);
  return Platform.isMacOS
      ? p.normalize(p.join(app, '../Resources/cli/autocut'))
      : p.join(app, 'cli', Platform.isWindows ? 'autocut.exe' : 'autocut');
}

/// [more] opens the other settings of the app.
Future<void> showAiSettings(BuildContext context, {Widget? more}) =>
    showDialog<void>(
      context: context,
      routeSettings: const RouteSettings(name: 'ai-settings'),
      builder: (context) {
        final l = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(l.aiTitle),
          content: const SizedBox(width: 620, child: AiSettingsPanel()),
          actions: [
            ?more,
            TextButton(
              key: const ValueKey('ai-settings-close'),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l.closeLabel),
            ),
          ],
        );
      },
    );

class AiSettingsPanel extends ConsumerStatefulWidget {
  const AiSettingsPanel({super.key, this.cliPath});

  /// Tests only.
  final String? cliPath;

  @override
  ConsumerState<AiSettingsPanel> createState() => _AiSettingsPanelState();
}

class _AiSettingsPanelState extends ConsumerState<AiSettingsPanel> {
  bool _showToken = false;
  String? _note;

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) setState(() => _note = AppLocalizations.of(context).aiCopied);
  }

  Future<void> _exportLog(AppLocalizations l) async {
    final log = ref.read(aiControlProvider.notifier).log;
    final dir = await ref
        .read(systemShellProvider)
        .pickFolder(title: l.aiLogExport);
    if (dir == null) return;
    var path = p.join(dir, 'autocut-ai-log.txt');
    for (var n = 2; File(path).existsSync(); n++) {
      path = p.join(dir, 'autocut-ai-log_$n.txt');
    }
    String note;
    try {
      await File(path).writeAsString('${log.toText()}\n');
      note = l.aiLogExported(path);
    } on FileSystemException catch (e) {
      note = e.message;
    }
    if (mounted) setState(() => _note = note);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = ref.watch(aiControlProvider);
    final ctrl = ref.read(aiControlProvider.notifier);
    final on = s.mode != AiMode.off;
    final cli = widget.cliPath ?? aiCliPath;
    final hasCli = File(cli).existsSync();
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: AcSpace.s6, bottom: AcSpace.s3),
      child: Text(text, style: t.text.titleS),
    );
    final hint = t.text.caption.copyWith(color: t.colors.text3);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l.aiIntro, style: t.text.body),
          const SizedBox(height: AcSpace.s4),
          SegmentedButton<AiMode>(
            key: const ValueKey('ai-mode'),
            segments: [
              ButtonSegment(value: AiMode.off, label: Text(l.aiModeOff)),
              ButtonSegment(value: AiMode.read, label: Text(l.aiModeRead)),
              ButtonSegment(value: AiMode.edit, label: Text(l.aiModeEdit)),
            ],
            selected: {s.mode},
            onSelectionChanged: (v) => ctrl.setMode(v.single),
          ),
          const SizedBox(height: AcSpace.s3),
          if (on)
            Text(
              switch (s.status) {
                AiServerStatus.on => l.aiOn(s.clients.length),
                AiServerStatus.failed => l.aiFailed(s.error ?? ''),
                _ => l.aiStarting,
              },
              key: const ValueKey('ai-status'),
              style: t.text.bodyS.copyWith(
                color: s.status == AiServerStatus.failed
                    ? t.colors.danger
                    : t.colors.success,
              ),
            ),
          const SizedBox(height: AcSpace.s3),
          Text(
            l.aiPrivacy,
            style: t.text.bodyS.copyWith(color: t.colors.warning),
          ),
          SwitchListTile(
            key: const ValueKey('ai-ask-on-connect'),
            value: s.askOnConnect,
            onChanged: ctrl.setAskOnConnect,
            title: Text(l.aiAskOnConnect, style: t.text.body),
            contentPadding: EdgeInsets.zero,
            dense: true,
          ),
          if (on && s.status == AiServerStatus.on) ...[
            heading(l.aiConnectHow),
            if (!hasCli)
              Text(
                l.aiCliMissing(cli),
                style: t.text.bodyS.copyWith(color: t.colors.warning),
              ),
            _Snippet(
              title: l.aiConnectClaude,
              text: 'claude mcp add --scope user autocut -- "$cli" mcp',
              onCopy: _copy,
            ),
            _Snippet(
              title: l.aiConnectJson,
              text: const JsonEncoder.withIndent('  ').convert({
                'mcpServers': {
                  'autocut': {
                    'command': cli,
                    'args': ['mcp'],
                  },
                },
              }),
              onCopy: _copy,
            ),
            _Snippet(
              title: l.aiConnectCli,
              text: Platform.isWindows ? '& "$cli" status' : '"$cli" status',
              onCopy: _copy,
            ),
            heading(l.aiToken),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _showToken ? s.token : '•' * 24,
                    key: const ValueKey('ai-token'),
                    style: t.text.body,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  key: const ValueKey('ai-token-show'),
                  onPressed: () => setState(() => _showToken = !_showToken),
                  child: Text(_showToken ? l.aiHide : l.aiShow),
                ),
                TextButton(
                  onPressed: () => _copy(s.token),
                  child: Text(l.aiCopy),
                ),
                TextButton(
                  key: const ValueKey('ai-token-new'),
                  onPressed: ctrl.regenerateToken,
                  child: Text(l.aiNewToken),
                ),
              ],
            ),
            Text(l.aiTokenHint, style: hint),
          ],
          heading(l.capCacheTitle),
          const TranscriptCacheTile(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: heading(l.aiLog)),
              if (s.clients.isNotEmpty)
                TextButton(
                  onPressed: ctrl.disconnectAll,
                  child: Text(l.aiDisconnect),
                ),
              TextButton(
                key: const ValueKey('ai-log-export'),
                onPressed: () => _exportLog(l),
                child: Text(l.aiLogExport),
              ),
            ],
          ),
          if (_note != null) Text(_note!, style: hint),
          Container(
            height: 180,
            decoration: BoxDecoration(
              color: t.colors.bg,
              borderRadius: BorderRadius.circular(AcRadius.md),
              border: Border.all(color: t.colors.border),
            ),
            child: ListenableBuilder(
              listenable: ctrl.log,
              builder: (context, _) {
                final entries = ctrl.log.entries;
                if (entries.isEmpty) {
                  return Center(child: Text(l.aiLogEmpty, style: hint));
                }
                return ListView.builder(
                  key: const ValueKey('ai-log'),
                  reverse: true,
                  padding: const EdgeInsets.all(AcSpace.s3),
                  itemCount: entries.length,
                  itemBuilder: (context, i) {
                    final e = entries[entries.length - 1 - i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        e.line,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.text.caption.copyWith(
                          color: e.result != 'ok'
                              ? t.colors.warning
                              : e.readOnly
                              ? t.colors.text3
                              : t.colors.text1,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Snippet extends StatelessWidget {
  const _Snippet({
    required this.title,
    required this.text,
    required this.onCopy,
  });

  final String title;
  final String text;
  final ValueChanged<String> onCopy;

  @override
  Widget build(BuildContext context) {
    final t = context.ac;
    return Padding(
      padding: const EdgeInsets.only(bottom: AcSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: t.text.bodyS)),
              TextButton(
                onPressed: () => onCopy(text),
                child: Text(AppLocalizations.of(context).aiCopy),
              ),
            ],
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AcSpace.s3),
            decoration: BoxDecoration(
              color: t.colors.bg,
              borderRadius: BorderRadius.circular(AcRadius.md),
            ),
            child: SelectableText(text, style: t.text.caption),
          ),
        ],
      ),
    );
  }
}
