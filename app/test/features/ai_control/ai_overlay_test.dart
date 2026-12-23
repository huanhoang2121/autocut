// What the user sees of the AI control channel (F-075): settings, badge,
// questions. The state is set directly; the server has its own tests.

import 'dart:io';

import 'package:autocut/core/design_system/ac_theme.dart';
import 'package:autocut/features/ai_control/application/ai_control.dart';
import 'package:autocut/features/ai_control/application/ai_log.dart';
import 'package:autocut/features/ai_control/application/ai_state.dart';
import 'package:autocut/features/ai_control/presentation/ai_overlay.dart';
import 'package:autocut/features/ai_control/presentation/ai_settings.dart';
import 'package:autocut/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Fake extends AiControl {
  final List<String> calls = [];

  @override
  AiControlState build() {
    log = AiLog();
    ready = Future.value();
    return const AiControlState(supported: true, token: 'secret-token');
  }

  void put(AiControlState s) => state = s;

  @override
  Future<void> setMode(AiMode mode, {bool save = true}) async =>
      state = state.copyWith(mode: mode, status: AiServerStatus.on);
  @override
  Future<void> disconnectAll() async => calls.add('disconnect');
  @override
  Future<void> cancelExport(int id) async => calls.add('cancel $id');
  @override
  void answer(int id, {required bool allow, bool remember = false}) =>
      calls.add('answer $id $allow $remember');
}

void main() {
  late _Fake fake;
  Future<void> pump(WidgetTester t, Widget child) async {
    fake = _Fake();
    t.view.physicalSize = const Size(1000, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [aiControlProvider.overrideWith(() => fake)],
        child: MaterialApp(
          theme: buildAcTheme(
            brightness: Brightness.dark,
            platform: TargetPlatform.windows,
          ),
          locale: const Locale('vi'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          builder: (context, c) => AiControlOverlay(child: c!),
          home: Scaffold(body: child),
        ),
      ),
    );
    await t.pump();
  }

  AiConfirm question(Set<AiConfirmKind> kinds) => AiConfirm(
    id: 7,
    client: 'Claude Code',
    kinds: kinds,
    clips: 12,
    duration: const Duration(seconds: 75),
    percent: 40,
    value: 'Talkshow',
  );

  testWidgets('badge: names, disconnect, lingers, exports', (t) async {
    await pump(t, const SizedBox());
    expect(find.byKey(const ValueKey('ai-badge')), findsNothing);
    const base = AiControlState(supported: true);
    fake.put(
      base.copyWith(
        clients: const [AiClientInfo(1, 'Claude Code'), AiClientInfo(2, 'Bot')],
      ),
    );
    await t.pump();
    expect(find.text('AI đang điều khiển: Claude Code, Bot'), findsOneWidget);
    await t.tap(find.text('Ngắt kết nối'));
    expect(fake.calls, ['disconnect']);

    fake.put(base);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('ai-badge')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('ai-badge')), findsNothing);

    fake.put(
      base.copyWith(
        exports: const [
          AiExport(id: 3, client: 'x', path: 'D:/a/hl.mp4', progress: 0.426),
        ],
      ),
    );
    await t.pump();
    expect(find.textContaining('hl.mp4 · 42%'), findsOneWidget);
    await t.tap(find.text('Huỷ'));
    expect(fake.calls.last, 'cancel 3');
  });

  testWidgets('question: text, no accidental yes, remember', (t) async {
    await pump(t, const TextField(autofocus: true));
    fake.put(
      fake.state.copyWith(
        confirms: [
          question({AiConfirmKind.deleteClips}),
        ],
      ),
    );
    await t.pump();
    expect(find.text('Xoá 12 clip (1m 15s, 40% thời lượng)'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.sendKeyEvent(LogicalKeyboardKey.space);
    await t.pump();
    expect(fake.calls, isEmpty);
    await t.tap(find.byKey(const ValueKey('ai-confirm-remember')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('ai-confirm-allow')));
    expect(fake.calls, ['answer 7 true true']);

    fake.put(
      fake.state.copyWith(
        confirms: [
          question({AiConfirmKind.openProject}),
        ],
      ),
    );
    await t.pump();
    expect(find.byKey(const ValueKey('ai-confirm-remember')), findsNothing);
    await t.tap(find.byKey(const ValueKey('ai-confirm-deny')));
    expect(fake.calls.last, startsWith('answer 7 false'));
  });

  testWidgets('settings: off by default, code hidden, warning', (t) async {
    await pump(
      t,
      Padding(
        padding: const EdgeInsets.all(20),
        child: AiSettingsPanel(cliPath: Platform.resolvedExecutable),
      ),
    );
    expect(
      find.textContaining('chỉ kết nối trợ lý bạn tin cậy'),
      findsOneWidget,
    );
    expect(find.textContaining('mcp add'), findsNothing);
    await t.tap(find.text('Đọc và sửa'));
    await t.pump();
    expect(fake.state.mode, AiMode.edit);
    expect(find.textContaining('mcp add'), findsOneWidget);
    expect(find.text('secret-token'), findsNothing);
    final show = find.byKey(const ValueKey('ai-token-show'));
    await t.ensureVisible(show);
    await t.tap(show);
    await t.pump();
    expect(find.text('secret-token'), findsOneWidget);
    fake.log.add(
      AiLogEntry(
        time: DateTime(2026, 12, 23, 9, 5),
        client: 'Claude Code',
        tool: 'clip.split',
        summary: '{"atSec":3}',
        result: 'ok',
        undoLabel: 'AI (Claude Code): Cắt clip',
      ),
    );
    await t.pump();
    expect(
      find.textContaining('09:05:00  Claude Code  clip.split'),
      findsOneWidget,
    );
  });
}
