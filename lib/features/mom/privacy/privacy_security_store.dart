import 'package:flutter/foundation.dart';

import '../../../core/security/account_session_cleanup.dart';

class PrivacyControlPreferences {
  const PrivacyControlPreferences({
    this.familySharing = true,
    this.profileVisibility = true,
    this.notificationPreferences = true,
    this.personalInfoVisibility = false,
  });

  final bool familySharing;
  final bool profileVisibility;
  final bool notificationPreferences;
  final bool personalInfoVisibility;

  PrivacyControlPreferences copyWith({
    bool? familySharing,
    bool? profileVisibility,
    bool? notificationPreferences,
    bool? personalInfoVisibility,
  }) {
    return PrivacyControlPreferences(
      familySharing: familySharing ?? this.familySharing,
      profileVisibility: profileVisibility ?? this.profileVisibility,
      notificationPreferences:
          notificationPreferences ?? this.notificationPreferences,
      personalInfoVisibility:
          personalInfoVisibility ?? this.personalInfoVisibility,
    );
  }
}

class MockActiveSession {
  const MockActiveSession({
    required this.id,
    required this.deviceName,
    required this.platform,
    required this.lastActiveLabel,
    this.isCurrentDevice = false,
  });

  final String id;
  final String deviceName;
  final String platform;
  final String lastActiveLabel;
  final bool isCurrentDevice;
}

/// Session-local store for Privacy Controls and mock active session info.
class LocalPrivacySecurityStore extends ChangeNotifier {
  LocalPrivacySecurityStore();

  static final LocalPrivacySecurityStore instance = _createInstance();

  static LocalPrivacySecurityStore _createInstance() {
    final store = LocalPrivacySecurityStore();
    AccountSessionCleanup.register(store, store.clearForAccountChange);
    return store;
  }

  PrivacyControlPreferences _preferences = const PrivacyControlPreferences();

  final List<MockActiveSession> _activeSessions = const [
    MockActiveSession(
      id: 'sess_current',
      deviceName: 'Android Phone (Sample)',
      platform: 'Android',
      lastActiveLabel: 'Active now · Local UI preview',
      isCurrentDevice: true,
    ),
    MockActiveSession(
      id: 'sess_prev',
      deviceName: 'Secondary Device (Sample)',
      platform: 'Mobile',
      lastActiveLabel: 'Yesterday · Sample session',
    ),
  ];

  PrivacyControlPreferences get preferences => _preferences;
  List<MockActiveSession> get activeSessions =>
      List.unmodifiable(_activeSessions);

  void updatePreferences(PrivacyControlPreferences updated) {
    _preferences = updated;
    notifyListeners();
  }

  void resetPreferences() {
    _preferences = const PrivacyControlPreferences();
    notifyListeners();
  }

  void clearAllForTest() {
    clearForAccountChange();
  }

  void clearForAccountChange() {
    _preferences = const PrivacyControlPreferences();
    notifyListeners();
  }
}
