import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persisted authentication session metadata (never stores plaintext passwords).
class PersistedAuthSession {
  const PersistedAuthSession({
    required this.uid,
    required this.email,
    required this.idToken,
    required this.refreshToken,
    required this.expiresAtEpochMs,
    required this.emailVerified,
    required this.rememberMe,
    this.role,
    this.displayName,
    this.profileCompleted = false,
    this.profileCompletedAtIso,
    this.pregnancySetupCompleted = false,
  });

  final String uid;
  final String email;
  final String idToken;
  final String refreshToken;
  final int expiresAtEpochMs;
  final bool emailVerified;
  final bool rememberMe;
  final String? role;
  final String? displayName;
  final bool profileCompleted;
  final String? profileCompletedAtIso;
  final bool pregnancySetupCompleted;

  bool get isExpired {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    // Refresh proactively 60 seconds before actual expiry.
    return nowMs >= (expiresAtEpochMs - 60000);
  }

  PersistedAuthSession copyWith({
    String? uid,
    String? email,
    String? idToken,
    String? refreshToken,
    int? expiresAtEpochMs,
    bool? emailVerified,
    bool? rememberMe,
    String? role,
    String? displayName,
    bool? profileCompleted,
    String? profileCompletedAtIso,
    bool? pregnancySetupCompleted,
  }) {
    return PersistedAuthSession(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      idToken: idToken ?? this.idToken,
      refreshToken: refreshToken ?? this.refreshToken,
      expiresAtEpochMs: expiresAtEpochMs ?? this.expiresAtEpochMs,
      emailVerified: emailVerified ?? this.emailVerified,
      rememberMe: rememberMe ?? this.rememberMe,
      role: role ?? this.role,
      displayName: displayName ?? this.displayName,
      profileCompleted: profileCompleted ?? this.profileCompleted,
      profileCompletedAtIso:
          profileCompletedAtIso ?? this.profileCompletedAtIso,
      pregnancySetupCompleted:
          pregnancySetupCompleted ?? this.pregnancySetupCompleted,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'email': email,
      'idToken': idToken,
      'refreshToken': refreshToken,
      'expiresAtEpochMs': expiresAtEpochMs,
      'emailVerified': emailVerified,
      'rememberMe': rememberMe,
      'role': role,
      'displayName': displayName,
      'profileCompleted': profileCompleted,
      'profileCompletedAtIso': profileCompletedAtIso,
      'pregnancySetupCompleted': pregnancySetupCompleted,
    };
  }

  factory PersistedAuthSession.fromJson(Map<String, dynamic> json) {
    return PersistedAuthSession(
      uid: json['uid'] as String? ?? '',
      email: json['email'] as String? ?? '',
      idToken: json['idToken'] as String? ?? '',
      refreshToken: json['refreshToken'] as String? ?? '',
      expiresAtEpochMs: json['expiresAtEpochMs'] as int? ?? 0,
      emailVerified: json['emailVerified'] as bool? ?? false,
      rememberMe: json['rememberMe'] as bool? ?? false,
      role: json['role'] as String?,
      displayName: json['displayName'] as String?,
      profileCompleted: json['profileCompleted'] as bool? ?? false,
      profileCompletedAtIso: json['profileCompletedAtIso'] as String?,
      pregnancySetupCompleted:
          json['pregnancySetupCompleted'] as bool? ?? false,
    );
  }
}

/// Abstract token storage contract.
///
/// Uses the platform's secure storage for persisted sessions.
abstract class TokenStorage {
  Future<PersistedAuthSession?> readSession();
  Future<void> saveSession(PersistedAuthSession session);
  Future<void> clearSession();
}

/// In-memory session storage for tests and non-remembered sessions.
class InMemoryTokenStorage implements TokenStorage {
  PersistedAuthSession? _session;

  @override
  Future<PersistedAuthSession?> readSession() async => _session;

  @override
  Future<void> saveSession(PersistedAuthSession session) async {
    _session = session;
  }

  @override
  Future<void> clearSession() async {
    _session = null;
  }
}

/// Persists remembered sessions in platform secure storage. Non-remembered
/// sessions are shared across repository instances in this process only.
class LocalAuthTokenStorage implements TokenStorage {
  LocalAuthTokenStorage({
    this.fileName = 'momcare_auth_session.json',
    FlutterSecureStorage? secureStorage,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  final String fileName;
  final FlutterSecureStorage _secureStorage;
  static const _secureStorageKey = 'momcare_auth_session';
  static PersistedAuthSession? _processSession;

  bool get _isFlutterTest => Platform.environment['FLUTTER_TEST'] == 'true';

  File _sessionFile() {
    return File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}$fileName',
    );
  }

  @override
  Future<PersistedAuthSession?> readSession() async {
    final inProcess = _processSession;
    if (inProcess != null) return inProcess;

    try {
      final content = _isFlutterTest
          ? _readLegacySessionFile()
          : await _readSecureSessionWithLegacyMigration();
      // A login/logout may have changed identity while secure storage was
      // being read. Never replace a newer in-process session with stale data.
      final current = _processSession;
      if (current != null) return current;
      if (content.trim().isEmpty) return null;
      final decoded = jsonDecode(content);
      if (decoded is! Map<String, dynamic>) return null;
      final session = PersistedAuthSession.fromJson(decoded);
      if (!session.rememberMe || session.idToken.isEmpty) {
        return null;
      }
      _processSession = session;
      return session;
    } catch (_) {
      return null;
    }
  }

  Future<String> _readSecureSessionWithLegacyMigration() async {
    final secureContent = await _secureStorage.read(key: _secureStorageKey);
    if (secureContent != null && secureContent.trim().isNotEmpty) {
      return secureContent;
    }

    // Migrate a remembered session from older app builds which kept JSON in
    // the system temp directory. The legacy file is removed after secure save.
    final legacyContent = _readLegacySessionFile();
    if (legacyContent.trim().isEmpty) return '';
    final decoded = jsonDecode(legacyContent);
    if (decoded is! Map<String, dynamic>) return '';
    final legacySession = PersistedAuthSession.fromJson(decoded);
    if (!legacySession.rememberMe || legacySession.idToken.isEmpty) return '';

    await _secureStorage.write(
      key: _secureStorageKey,
      value: jsonEncode(legacySession.toJson()),
    );
    _deleteLegacySessionFile();
    return jsonEncode(legacySession.toJson());
  }

  String _readLegacySessionFile() {
    if (kIsWeb) return '';
    final file = _sessionFile();
    return file.existsSync() ? file.readAsStringSync() : '';
  }

  void _deleteLegacySessionFile() {
    if (kIsWeb) return;
    final file = _sessionFile();
    if (file.existsSync()) file.deleteSync();
  }

  @override
  Future<void> saveSession(PersistedAuthSession session) async {
    _processSession = session;

    try {
      if (_isFlutterTest) {
        if (!session.rememberMe) {
          _deleteLegacySessionFile();
          return;
        }
        _sessionFile().writeAsStringSync(
          jsonEncode(session.toJson()),
          flush: true,
        );
        return;
      }
      if (!session.rememberMe) {
        await _secureStorage.delete(key: _secureStorageKey);
        _deleteLegacySessionFile();
        return;
      }
      await _secureStorage.write(
        key: _secureStorageKey,
        value: jsonEncode(session.toJson()),
      );
      _deleteLegacySessionFile();
    } catch (_) {
      // Keep the session available for this launch, but never fall back to
      // writing authentication tokens as plaintext in production.
    }
  }

  @override
  Future<void> clearSession() async {
    _processSession = null;

    try {
      if (_isFlutterTest) {
        _deleteLegacySessionFile();
      } else {
        await _secureStorage.delete(key: _secureStorageKey);
        _deleteLegacySessionFile();
      }
    } catch (_) {
      // Ignore cleanup errors.
    }
  }
}
