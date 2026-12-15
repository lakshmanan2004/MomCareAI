import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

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
/// Can be backed by hardware-backed secure storage (`flutter_secure_storage`)
/// in production Android builds without modifying callers.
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

/// Local session storage that persists only when `rememberMe` is enabled.
///
/// Stores session tokens (never plaintext passwords) in an app-scoped local
/// file, with an in-memory fallback on web or restricted filesystems.
class LocalAuthTokenStorage implements TokenStorage {
  LocalAuthTokenStorage({this.fileName = 'momcare_auth_session.json'});

  final String fileName;
  PersistedAuthSession? _memorySession;

  File _sessionFile() {
    return File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}$fileName',
    );
  }

  @override
  Future<PersistedAuthSession?> readSession() async {
    if (_memorySession != null) return _memorySession;
    if (kIsWeb) return null;

    try {
      final file = _sessionFile();
      if (!file.existsSync()) return null;
      final content = file.readAsStringSync();
      if (content.trim().isEmpty) return null;
      final decoded = jsonDecode(content);
      if (decoded is! Map<String, dynamic>) return null;
      final session = PersistedAuthSession.fromJson(decoded);
      if (!session.rememberMe || session.idToken.isEmpty) {
        return null;
      }
      _memorySession = session;
      return session;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveSession(PersistedAuthSession session) async {
    _memorySession = session;
    if (kIsWeb) return;

    try {
      final file = _sessionFile();
      if (!session.rememberMe) {
        if (file.existsSync()) {
          file.deleteSync();
        }
        return;
      }
      file.writeAsStringSync(jsonEncode(session.toJson()), flush: true);
    } catch (_) {
      // In-memory session remains active for current launch.
    }
  }

  @override
  Future<void> clearSession() async {
    _memorySession = null;
    if (kIsWeb) return;

    try {
      final file = _sessionFile();
      if (file.existsSync()) {
        file.deleteSync();
      }
    } catch (_) {
      // Ignore cleanup errors.
    }
  }
}
