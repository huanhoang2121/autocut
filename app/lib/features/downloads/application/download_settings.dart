// Choices kept for the whole app (F-062 2, 3, 4, 6).

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/platform/system_shell.dart';
import '../../../core/settings/prefs_store.dart';
import '../domain/download_item.dart';
import '../domain/file_names.dart';

/// The downloader comes with the Windows and macOS builds only for now.
final downloadsDesktopProvider = Provider<bool>(
  (ref) =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS),
);

@immutable
class DownloadSettings {
  const DownloadSettings({
    this.folder,
    this.maxHeight = 1080,
    this.atOnce = 2,
    this.names = NameStyle.date,
    this.after = AfterDownload.newProject,
    this.team = const {},
  });

  /// Null = the default one ([DownloadSettingsStore.folder]).
  final String? folder;
  final int maxHeight;

  /// 1–3.
  final int atOnce;
  final NameStyle names;
  final AfterDownload after;

  /// Channels of the team: id and name.
  final Map<String, String> team;

  DownloadSettings copyWith({
    String? folder,
    int? maxHeight,
    int? atOnce,
    NameStyle? names,
    AfterDownload? after,
    Map<String, String>? team,
  }) => DownloadSettings(
    folder: folder ?? this.folder,
    maxHeight: maxHeight ?? this.maxHeight,
    atOnce: atOnce ?? this.atOnce,
    names: names ?? this.names,
    after: after ?? this.after,
    team: team ?? this.team,
  );

  Map<String, Object?> toJson() => {
    'folder': ?folder,
    'maxHeight': maxHeight,
    'atOnce': atOnce,
    'names': names.name,
    'after': after.name,
    'team': team,
  };

  static DownloadSettings fromJson(Object? v) {
    if (v is! Map) return const DownloadSettings();
    return DownloadSettings(
      folder: v['folder'] is String ? v['folder'] as String : null,
      maxHeight: v['maxHeight'] is int ? v['maxHeight'] as int : 1080,
      atOnce: v['atOnce'] is int ? (v['atOnce'] as int).clamp(1, 3) : 2,
      names: NameStyle.values.asNameMap()[v['names']] ?? NameStyle.date,
      after:
          AfterDownload.values.asNameMap()[v['after']] ??
          AfterDownload.newProject,
      team: v['team'] is Map
          ? {
              for (final e in (v['team'] as Map).entries)
                '${e.key}': '${e.value}',
            }
          : const {},
    );
  }
}

class DownloadSettingsStore extends Notifier<DownloadSettings> {
  static const _key = 'downloads.settings';

  @override
  DownloadSettings build() => DownloadSettings.fromJson(
    ref.watch(prefsStoreProvider).value?.get<Map<Object?, Object?>>(_key),
  );

  String get folder =>
      state.folder ??
      p.join(
        ref.read(systemShellProvider).defaultExportFolder(),
        'Autocut Downloads',
      );

  void save(DownloadSettings s) {
    state = s;
    ref.read(prefsStoreProvider).value?.set(_key, s.toJson());
  }

  void addTeam(Map<String, String> channels) {
    if (channels.isEmpty) return;
    save(state.copyWith(team: {...state.team, ...channels}));
  }

  void removeTeam(String id) =>
      save(state.copyWith(team: {...state.team}..remove(id)));
}

final downloadSettingsProvider =
    NotifierProvider<DownloadSettingsStore, DownloadSettings>(
      DownloadSettingsStore.new,
    );
