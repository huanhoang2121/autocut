import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/design_system/ac_theme.dart';
import 'core/router/app_router.dart';
import 'core/settings/app_settings.dart';
import 'features/ai_control/presentation/ai_overlay.dart';
import 'features/downloads/presentation/download_bar.dart';
import 'features/project_package/presentation/package_bar.dart';
import 'features/talkshow/presentation/talkshow_status_bar.dart';
import 'l10n/gen/app_localizations.dart';

class AutocutApp extends ConsumerWidget {
  const AutocutApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final platform = defaultTargetPlatform;
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      builder: (context, child) => PackageBarArea(
        child: TalkshowBarArea(
          child: DownloadBarArea(
            child: AiControlOverlay(child: child ?? const SizedBox.shrink()),
          ),
        ),
      ),
      themeMode: ref.watch(themeModeProvider),
      theme: buildAcTheme(brightness: Brightness.light, platform: platform),
      darkTheme: buildAcTheme(brightness: Brightness.dark, platform: platform),
      locale: ref.watch(localeProvider),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
    );
  }
}
