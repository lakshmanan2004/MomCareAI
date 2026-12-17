import 'package:flutter/foundation.dart';

import '../../../core/network/authenticated_api_client.dart';
import '../../../core/network/api_client.dart';
import '../../../core/security/account_session_cleanup.dart';

class PrivacyControlPreferences {
  const PrivacyControlPreferences({
    this.familySharing = true,
    this.profileVisibility = true,
    this.notificationPreferences = true,
    this.personalInfoVisibility = false,
  });

  factory PrivacyControlPreferences.fromJson(
    Map<String, dynamic> json,
  ) => PrivacyControlPreferences(
    familySharing: json['family_sharing'] as bool? ?? true,
    profileVisibility: json['profile_visibility'] as bool? ?? true,
    notificationPreferences: json['notification_preferences'] as bool? ?? true,
    personalInfoVisibility: json['personal_info_visibility'] as bool? ?? false,
  );

  final bool familySharing;
  final bool profileVisibility;
  final bool notificationPreferences;
  final bool personalInfoVisibility;

  Map<String, dynamic> toJson() => {
    'family_sharing': familySharing,
    'profile_visibility': profileVisibility,
    'notification_preferences': notificationPreferences,
    'personal_info_visibility': personalInfoVisibility,
  };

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
  LocalPrivacySecurityStore({AuthenticatedApiClient? apiClient})
    : _apiClient = apiClient ?? AuthenticatedApiClient();

  AuthenticatedApiClient _apiClient;
  bool _loaded = false;
  bool _saving = false;
  int _generation = 0;
  bool get saving => _saving;

  void configureForTest(HttpJsonClient client) {
    _apiClient = AuthenticatedApiClient(
      httpClient: client,
      tokenProvider: ({bool forceRefresh = false}) async => 'test-token',
    );
  }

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

  Future<void> loadPreferences() async {
    final generation = _generation;
    try {
      final response = await _apiClient.getJson('/users/privacy-preferences');
      if (generation != _generation) return;
      _preferences = PrivacyControlPreferences.fromJson(response);
      _loaded = true;
      notifyListeners();
    } catch (_) {
      if (!_loaded) rethrow;
    }
  }

  Future<void> updatePreferences(PrivacyControlPreferences updated) async {
    final generation = _generation;
    final previous = _preferences;
    _preferences = updated;
    _saving = true;
    notifyListeners();
    try {
      final response = await _apiClient.patchJson(
        '/users/privacy-preferences',
        body: updated.toJson(),
      );
      if (generation != _generation) return;
      _preferences = PrivacyControlPreferences.fromJson(response);
      _loaded = true;
    } catch (_) {
      if (generation != _generation) return;
      _preferences = previous;
      rethrow;
    } finally {
      if (generation == _generation) _saving = false;
      notifyListeners();
    }
  }

  Future<void> resetPreferences() {
    return updatePreferences(const PrivacyControlPreferences());
  }

  void clearAllForTest() {
    clearForAccountChange();
  }

  void clearForAccountChange() {
    _generation++;
    _preferences = const PrivacyControlPreferences();
    _loaded = false;
    notifyListeners();
  }
}
