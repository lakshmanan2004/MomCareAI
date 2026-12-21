import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted background wallpaper preference for Mom & Dad portals.
/// `'default'` renders the clean gradient with no background image.
/// `'artwork'` renders the portal's illustrated wallpaper behind glass cards.
class PortalBackgroundController {
  PortalBackgroundController._();

  static const String defaultMode = 'default';
  static const String artworkMode = 'artwork';

  static const String _momKey = 'momcare_mom_bg_theme';
  static const String _dadKey = 'momcare_dad_bg_theme';

  static final ValueNotifier<String> momBg = ValueNotifier<String>(defaultMode);
  static final ValueNotifier<String> dadBg = ValueNotifier<String>(defaultMode);

  static void loadSaved() {
    unawaited(_loadAsync());
  }

  static Future<void> _loadAsync() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final m = prefs.getString(_momKey);
      if (m == defaultMode || m == artworkMode) momBg.value = m!;
      final d = prefs.getString(_dadKey);
      if (d == defaultMode || d == artworkMode) dadBg.value = d!;
    } catch (_) {
      // Keep clean default gradient if preferences are unavailable.
    }
  }

  static void setMomBg(String mode) {
    final normalized = mode == artworkMode ? artworkMode : defaultMode;
    momBg.value = normalized;
    unawaited(_persist(_momKey, normalized));
  }

  static void setDadBg(String mode) {
    final normalized = mode == artworkMode ? artworkMode : defaultMode;
    dadBg.value = normalized;
    unawaited(_persist(_dadKey, normalized));
  }

  static Future<void> _persist(String key, String value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } catch (_) {}
  }
}
