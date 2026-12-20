import 'package:material_ui/material_ui.dart';

import 'app_locale_controller.dart';

enum AppLanguage { english, tamil }

/// Lightweight app-wide language controller bridged to [AppLocaleController]
/// so Mom, Dad, and app-level locale always share a single source of truth.
class AppLanguageController {
  AppLanguageController._();

  static final ValueNotifier<AppLanguage> language = _createSyncedNotifier();

  static ValueNotifier<AppLanguage> _createSyncedNotifier() {
    final notifier = ValueNotifier<AppLanguage>(
      AppLocaleController.isTamil ? AppLanguage.tamil : AppLanguage.english,
    );
    AppLocaleController.locale.addListener(() {
      final mapped = AppLocaleController.isTamil
          ? AppLanguage.tamil
          : AppLanguage.english;
      if (notifier.value != mapped) {
        notifier.value = mapped;
      }
    });
    return notifier;
  }

  static void setLanguage(AppLanguage lang) {
    final nextLocale = lang == AppLanguage.tamil
        ? AppLocaleController.tamil
        : AppLocaleController.english;
    AppLocaleController.setLocale(nextLocale);
  }
}
