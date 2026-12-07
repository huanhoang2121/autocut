// App-level UI preferences. TODO(settings): persist the choice (design-system
// 12: "remember at app level"); kept in memory for the M1 skeleton.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Theme mode; dark is the default (design-system.md N5).
class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.dark;

  void set(ThemeMode mode) => state = mode;

  void toggle() =>
      state = state == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

/// UI locale; Vietnamese by default, English available.
class LocaleController extends Notifier<Locale> {
  @override
  Locale build() => const Locale('vi');

  void set(Locale locale) => state = locale;
}

final localeProvider = NotifierProvider<LocaleController, Locale>(
  LocaleController.new,
);
