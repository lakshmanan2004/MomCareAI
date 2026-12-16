enum AuthPortalRole { mom, dad }

extension AuthPortalRoleX on AuthPortalRole {
  String get apiValue => this == AuthPortalRole.mom ? 'mom' : 'dad';

  static AuthPortalRole fromApi(String? value) {
    return value == 'dad' ? AuthPortalRole.dad : AuthPortalRole.mom;
  }
}

enum AuthLanguage { english, tamil }

enum AuthDestination {
  login,
  emailVerification,
  profileSetup,
  pregnancySetup,
  momDashboard,
  dadDashboard,
}

class AuthUser {
  const AuthUser({
    required this.uid,
    required this.email,
    required this.emailVerified,
    this.displayName,
    this.role,
    this.disabled = false,
    this.profileCompleted = false,
    this.profileCompletedAt,
    this.pregnancySetupCompleted = false,
  });

  final String uid;
  final String email;
  final bool emailVerified;
  final String? displayName;
  final AuthPortalRole? role;
  final bool disabled;
  final bool profileCompleted;
  final DateTime? profileCompletedAt;
  final bool pregnancySetupCompleted;

  AuthUser copyWith({
    String? uid,
    String? email,
    bool? emailVerified,
    String? displayName,
    AuthPortalRole? role,
    bool? disabled,
    bool? profileCompleted,
    DateTime? profileCompletedAt,
    bool? pregnancySetupCompleted,
  }) {
    return AuthUser(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      emailVerified: emailVerified ?? this.emailVerified,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      disabled: disabled ?? this.disabled,
      profileCompleted: profileCompleted ?? this.profileCompleted,
      profileCompletedAt: profileCompletedAt ?? this.profileCompletedAt,
      pregnancySetupCompleted:
          pregnancySetupCompleted ?? this.pregnancySetupCompleted,
    );
  }
}

class AuthTokens {
  const AuthTokens({
    required this.uid,
    required this.email,
    required this.idToken,
    required this.refreshToken,
    required this.expiresAtEpochMs,
    required this.emailVerified,
    this.displayName,
  });

  final String uid;
  final String email;
  final String idToken;
  final String refreshToken;
  final int expiresAtEpochMs;
  final bool emailVerified;
  final String? displayName;
}

class VerificationSendResult {
  const VerificationSendResult({
    required this.success,
    required this.message,
    required this.email,
    required this.emailVerified,
    required this.deliveryMethod,
    this.verificationLink,
  });

  final bool success;
  final String message;
  final String email;
  final bool emailVerified;
  final String deliveryMethod;
  final String? verificationLink;
}

class VerificationRefreshResult {
  const VerificationRefreshResult({
    required this.success,
    required this.message,
    required this.emailVerified,
    required this.tokenEmailVerified,
    required this.tokenRefreshed,
  });

  final bool success;
  final String message;
  final bool emailVerified;
  final bool tokenEmailVerified;
  final bool tokenRefreshed;
}

class VerificationStatusResult {
  const VerificationStatusResult({
    required this.uid,
    required this.email,
    required this.emailVerified,
    this.disabled = false,
    this.needsTokenRefresh = false,
  });

  final String uid;
  final String? email;
  final bool emailVerified;
  final bool disabled;
  final bool needsTokenRefresh;
}

class AuthException implements Exception {
  const AuthException({
    required this.message,
    this.code = 'AUTH_ERROR',
    this.isNetworkError = false,
    this.isExpiredSession = false,
  });

  final String message;
  final String code;
  final bool isNetworkError;
  final bool isExpiredSession;

  @override
  String toString() => 'AuthException($code): $message';
}
