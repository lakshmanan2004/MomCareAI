import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// App-wide theme mode controller allowing live Light / Dark / System switching
/// with local persistence across app restarts.
class AppThemeController {
  AppThemeController._();

  static final ValueNotifier<ThemeMode> themeMode =
      ValueNotifier<ThemeMode>(ThemeMode.system);

  static const String _fileName = 'momcare_theme_mode.flag';

  static File _themeFile() {
    return File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}$_fileName',
    );
  }

  static void loadSavedTheme() {
    if (kIsWeb) return;
    try {
      final file = _themeFile();
      if (!file.existsSync()) return;
      final raw = file.readAsStringSync().trim().toLowerCase();
      themeMode.value = switch (raw) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => ThemeMode.system,
      };
    } catch (_) {
      // Default safely to system theme.
    }
  }

  static void setThemeMode(ThemeMode mode) {
    themeMode.value = mode;
    if (kIsWeb) return;
    try {
      final value = switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      };
      _themeFile().writeAsStringSync(value, flush: true);
    } catch (_) {
      // Keep in-memory theme active.
    }
  }

  static void toggleBrightness(Brightness currentBrightness) {
    setThemeMode(
      currentBrightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }
}
