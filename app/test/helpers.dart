import 'package:autocut/core/design_system/ac_theme.dart';
import 'package:autocut/l10n/gen/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Wraps [child] in theme + localizations (+ ProviderScope) for widget tests.
Widget wrapForTest(
  Widget child, {
  Brightness brightness = Brightness.dark,
  Locale locale = const Locale('vi'),
}) {
  return ProviderScope(
    child: MaterialApp(
      theme: buildAcTheme(
        brightness: brightness,
        platform: defaultTargetPlatform,
      ),
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: Scaffold(body: child),
    ),
  );
}
