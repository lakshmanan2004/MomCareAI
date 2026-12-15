import 'package:material_ui/material_ui.dart';

/// App-wide theme mode controller allowing live Light / Dark / System switching.
class AppThemeController {
  AppThemeController._();

  static final ValueNotifier<ThemeMode> themeMode =
      ValueNotifier<ThemeMode>(ThemeMode.system);

  static void setThemeMode(ThemeMode mode) {
    themeMode.value = mode;
  }

  static void toggleBrightness(Brightness currentBrightness) {
    themeMode.value = currentBrightness == Brightness.dark
        ? ThemeMode.light
        : ThemeMode.dark;
  }
}
