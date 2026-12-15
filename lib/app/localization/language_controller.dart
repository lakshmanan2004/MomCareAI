import 'package:material_ui/material_ui.dart';

enum AppLanguage { english, tamil }

/// Lightweight app-wide language controller supporting English and Tamil.
class AppLanguageController {
  AppLanguageController._();

  static final ValueNotifier<AppLanguage> language =
      ValueNotifier<AppLanguage>(AppLanguage.english);

  static void setLanguage(AppLanguage lang) {
    language.value = lang;
  }
}
