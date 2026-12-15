import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// App-wide locale controller allowing live English / Tamil switching.
class AppLocaleController {
  AppLocaleController._();

  static const Locale english = Locale('en');
  static const Locale tamil = Locale('ta');

  static const List<Locale> supportedLocales = [english, tamil];

  static final ValueNotifier<Locale> locale = ValueNotifier<Locale>(english);

  static bool get isTamil => locale.value.languageCode == 'ta';

  static const String _fileName = 'momcare_app_locale.flag';

  static File _localeFile() {
    return File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}$_fileName',
    );
  }

  static void loadSavedLocale() {
    if (kIsWeb) return;
    try {
      final file = _localeFile();
      if (!file.existsSync()) return;
      final code = file.readAsStringSync().trim();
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
    if (kIsWeb) return;
    try {
      _localeFile().writeAsStringSync(normalized.languageCode, flush: true);
    } catch (_) {
      // Keep in-memory locale active.
    }
  }

  static void setTamil(bool isTamilSelected) {
    setLocale(isTamilSelected ? tamil : english);
  }

  static void reset() {
    locale.value = english;
    if (kIsWeb) return;
    try {
      final file = _localeFile();
      if (file.existsSync()) file.deleteSync();
    } catch (_) {}
  }
}
