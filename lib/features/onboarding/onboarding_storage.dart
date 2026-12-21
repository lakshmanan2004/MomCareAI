import 'package:shared_preferences/shared_preferences.dart';

/// Durable local persistence for onboarding completion using SharedPreferences.
class OnboardingStorage {
  OnboardingStorage._();

  static const String _prefKey = 'momcare_onboarding_completed';
  static bool _inMemoryCompleted = false;

  /// Returns whether the user has already completed onboarding.
  static Future<bool> isCompleted() async {
    if (_inMemoryCompleted) return true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _inMemoryCompleted = prefs.getBool(_prefKey) ?? false;
      return _inMemoryCompleted;
    } catch (_) {
      // Fallback safely to in-memory state if preferences are unavailable.
      return false;
    }
  }

  /// Marks onboarding as completed for subsequent launches.
  static Future<void> markCompleted() async {
    _inMemoryCompleted = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, true);
    } catch (_) {
      // In-memory flag remains set for the current session.
    }
  }

  /// Resets onboarding completion state (useful for testing/debugging).
  static Future<void> reset() async {
    _inMemoryCompleted = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefKey);
    } catch (_) {
      // Ignore cleanup errors.
    }
  }
}
