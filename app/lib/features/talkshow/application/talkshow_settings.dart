// Rules, names and crop of the automatic talkshow, kept for the whole app
// (there are no creator profiles yet), and whether this machine can do it.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/settings/prefs_store.dart';
import '../domain/session.dart';

/// Windows and macOS only (CLAUDE.md 2026-12-05).
final talkshowDesktopProvider = Provider<bool>(
  (ref) =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS),
);

/// The engine has it (ABI 0.15); null while the engine starts.
final talkshowSupportProvider = Provider<bool?>(
  (ref) => ref.watch(engineProvider).value?.canTalkshow,
);

/// Rules as the engine ships them.
final defaultRulesProvider = FutureProvider<TalkshowRules>((ref) async {
  final engine = await ref.watch(engineProvider.future);
  return engine.talkshowDefaultRules();
}, retry: (_, _) => null);

@immutable
class TalkshowSettings {
  const TalkshowSettings({
    this.ruleChanges = const {},
    this.names = const [],
    this.crop = const FrameCrop(),
  });

  /// Only what is not the engine's default, so that better defaults of a later
  /// version reach the user.
  final JsonMap ruleChanges;
  final List<TalkshowName> names;
  final FrameCrop crop;

  JsonMap toJson() => {
    'rules': ruleChanges,
    'names': [for (final n in names) n.toJson()],
    'crop': crop.toJson(),
  };

  static TalkshowSettings fromJson(Object? v) {
    if (v is! Map) return const TalkshowSettings();
    return TalkshowSettings(
      ruleChanges: v['rules'] is Map ? (v['rules'] as Map).cast() : const {},
      names: [
        if (v['names'] is List)
          for (final n in v['names'] as List) ?TalkshowName.fromJson(n),
      ],
      crop: FrameCrop.fromJson(v['crop']),
    );
  }
}

class TalkshowSettingsStore extends Notifier<TalkshowSettings> {
  static const _key = 'talkshow.settings';

  @override
  TalkshowSettings build() => TalkshowSettings.fromJson(
    ref.watch(prefsStoreProvider).value?.get<Map<Object?, Object?>>(_key),
  );

  void save(TalkshowSettings s) {
    state = s;
    ref.read(prefsStoreProvider).value?.set(_key, s.toJson());
  }
}

final talkshowSettingsProvider =
    NotifierProvider<TalkshowSettingsStore, TalkshowSettings>(
      TalkshowSettingsStore.new,
    );

/// Highlight projects whose swear words were not looked for yet (F-063 12):
/// the editor does it the first time one is opened.
class PendingScans extends Notifier<Set<String>> {
  static const _key = 'talkshow.scanPending';

  @override
  Set<String> build() => {
    for (final f
        in ref.watch(prefsStoreProvider).value?.get<List<Object?>>(_key) ??
            const [])
      '$f',
  };

  void add(String folder) => _put({...state, folder});

  void done(String folder) {
    if (state.contains(folder)) _put({...state}..remove(folder));
  }

  void _put(Set<String> s) {
    state = s;
    ref
        .read(prefsStoreProvider)
        .value
        ?.set(_key, s.isEmpty ? null : s.toList());
  }
}

final pendingScansProvider = NotifierProvider<PendingScans, Set<String>>(
  PendingScans.new,
);
