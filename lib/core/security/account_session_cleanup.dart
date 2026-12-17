import 'package:flutter/foundation.dart';

/// Registry for in-memory stores that hold account-scoped data.
///
/// Stores register their singleton instance when it is first accessed. A
/// logout or account transition clears only the stores that have existed in
/// this process, without coupling authentication to each feature module.
class AccountSessionCleanup {
  AccountSessionCleanup._();

  static final Map<Object, VoidCallback> _clearers = {};

  static void register(Object owner, VoidCallback clear) {
    _clearers[owner] = clear;
  }

  static void clearAll() {
    for (final clear in List<VoidCallback>.of(_clearers.values)) {
      clear();
    }
  }
}
