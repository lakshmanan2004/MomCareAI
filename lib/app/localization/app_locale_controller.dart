import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App-wide locale controller allowing live English / Tamil switching
/// with durable SharedPreferences persistence.
class AppLocaleController {
  AppLocaleController._();

  static const Locale english = Locale('en');
  static const Locale tamil = Locale('ta');

  static const List<Locale> supportedLocales = [english, tamil];

  static final ValueNotifier<Locale> locale = ValueNotifier<Locale>(english);

  static bool get isTamil => locale.value.languageCode == 'ta';

  static const String _prefKey = 'momcare_app_locale';

  static void loadSavedLocale() {
    unawaited(_loadSavedLocaleAsync());
  }

  static Future<void> _loadSavedLocaleAsync() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString(_prefKey)?.trim();
      if (code == 'ta') {
        locale.value = tamil;
      } else if (code == 'en') {
        locale.value = english;
      }
    } catch (_) {
      // Default safely to English.
    }
  }

  static void setLocale(Locale next) {
    final normalized = next.languageCode == 'ta' ? tamil : english;
    if (locale.value != normalized) {
      locale.value = normalized;
    }
    unawaited(_persistLocale(normalized.languageCode));
  }

  static Future<void> _persistLocale(String code) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, code);
    } catch (_) {
      // Keep in-memory locale active.
    }
  }

  static void setTamil(bool isTamilSelected) {
    setLocale(isTamilSelected ? tamil : english);
  }

  static void reset() {
    locale.value = english;
    unawaited(_clearLocale());
  }

  static Future<void> _clearLocale() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefKey);
    } catch (_) {}
  }
}
