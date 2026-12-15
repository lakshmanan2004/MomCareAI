import 'dart:io';

import 'package:flutter/foundation.dart';

/// Lightweight local persistence for onboarding completion without external
/// package dependencies.
class OnboardingStorage {
  OnboardingStorage._();

  static const String _fileName = 'momcare_onboarding_completed.flag';
  static bool _inMemoryCompleted = false;

  static File _flagFile() {
    return File('${Directory.systemTemp.path}${Platform.pathSeparator}$_fileName');
  }

  /// Returns whether the user has already completed onboarding.
  static Future<bool> isCompleted() async {
    if (_inMemoryCompleted) return true;
    if (kIsWeb) return false;

    try {
      final file = _flagFile();
      if (await file.exists()) {
        final content = (await file.readAsString()).trim();
        _inMemoryCompleted = content == '1';
        return _inMemoryCompleted;
      }
    } catch (_) {
      // Fallback safely to in-memory state if filesystem is unavailable.
    }
    return false;
  }

  /// Marks onboarding as completed for subsequent launches.
  static Future<void> markCompleted() async {
    _inMemoryCompleted = true;
    if (kIsWeb) return;

    try {
      final file = _flagFile();
      await file.writeAsString('1', flush: true);
    } catch (_) {
      // In-memory flag remains set for the current session.
    }
  }

  /// Resets onboarding completion state (useful for testing/debugging).
  static Future<void> reset() async {
    _inMemoryCompleted = false;
    if (kIsWeb) return;

    try {
      final file = _flagFile();
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore cleanup errors.
    }
  }
}
