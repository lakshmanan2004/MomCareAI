import '../../core/constants/app_config.dart';
import '../../core/network/api_client.dart';
import 'auth_models.dart';

/// Gateway for Firebase Authentication client operations.
abstract class FirebaseAuthGateway {
  Future<AuthTokens> signInWithEmailPassword({
    required String email,
    required String password,
  });

  Future<AuthTokens> signUpWithEmailPassword({
    required String email,
    required String password,
    required String displayName,
  });

  Future<AuthTokens> refreshIdToken({required String refreshToken});

  Future<AuthTokens> lookupAccount({
    required String idToken,
    required String refreshToken,
    required int expiresAtEpochMs,
  });

  Future<void> sendEmailVerification({required String idToken});

  Future<void> sendPasswordResetEmail({required String email});

  Future<void> signOut();
}

/// Local offline gateway for UI-flow verification without Firebase network calls.
class LocalFirebaseAuthGateway implements FirebaseAuthGateway {
  @override
  Future<AuthTokens> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim();
    return AuthTokens(
      uid: 'local_${normalized.hashCode.abs()}',
      email: normalized,
      idToken: 'local_id_token',
      refreshToken: 'local_refresh_token',
      expiresAtEpochMs: DateTime.now().millisecondsSinceEpoch + 3600000,
      emailVerified: false,
      displayName: normalized.split('@').first,
    );
  }

  @override
  Future<AuthTokens> signUpWithEmailPassword({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final normalized = email.trim();
    return AuthTokens(
      uid: 'local_${normalized.hashCode.abs()}',
      email: normalized,
      idToken: 'local_id_token',
      refreshToken: 'local_refresh_token',
      expiresAtEpochMs: DateTime.now().millisecondsSinceEpoch + 3600000,
      emailVerified: false,
      displayName: displayName.trim(),
    );
  }

  @override
  Future<AuthTokens> refreshIdToken({required String refreshToken}) async {
    return AuthTokens(
      uid: 'local_user',
      email: 'mom@example.com',
      idToken: 'local_id_token_refreshed',
      refreshToken: refreshToken,
      expiresAtEpochMs: DateTime.now().millisecondsSinceEpoch + 3600000,
      emailVerified: true,
    );
  }

  @override
  Future<AuthTokens> lookupAccount({
    required String idToken,
    required String refreshToken,
    required int expiresAtEpochMs,
  }) async {
    return AuthTokens(
      uid: 'local_user',
      email: 'mom@example.com',
      idToken: idToken,
      refreshToken: refreshToken,
      expiresAtEpochMs: expiresAtEpochMs,
      emailVerified: true,
    );
  }

  @override
  Future<void> sendEmailVerification({required String idToken}) async {}

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {}

  @override
  Future<void> signOut() async {}
}

/// Firebase Authentication REST implementation backed by Identity Toolkit v1.
class FirebaseRestAuthGateway implements FirebaseAuthGateway {
  FirebaseRestAuthGateway({
    HttpJsonClient? httpClient,
    String? apiKey,
  })  : _httpClient = httpClient ?? DartIoHttpJsonClient(),
        _apiKey = apiKey ?? AppConfig.firebaseWebApiKey;

  final HttpJsonClient _httpClient;
  final String _apiKey;

  static const String _identityToolkitBase =
      'https://identitytoolkit.googleapis.com/v1';
  static const String _secureTokenBase =
      'https://securetoken.googleapis.com/v1';

  String _requireApiKey() {
    final trimmed = _apiKey.trim();
    if (trimmed.isEmpty) {
      throw const AuthException(
        message:
            'Firebase Web API key is not configured. Provide --dart-define=FIREBASE_WEB_API_KEY.',
        code: 'FIREBASE_NOT_CONFIGURED',
      );
    }
    return trimmed;
  }

  @override
  Future<AuthTokens> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    final key = _requireApiKey();
    try {
      final response = await _httpClient.requestJson(
        method: 'POST',
        uri: Uri.parse('$_identityToolkitBase/accounts:signInWithPassword?key=$key'),
        body: {
          'email': email.trim(),
          'password': password,
          'returnSecureToken': true,
        },
      );

      final idToken = response['idToken'] as String? ?? '';
      final refreshToken = response['refreshToken'] as String? ?? '';
      final expiresInSec =
          int.tryParse(response['expiresIn']?.toString() ?? '3600') ?? 3600;
      final expiresAt = DateTime.now().millisecondsSinceEpoch + (expiresInSec * 1000);

      // Lookup account to read authoritative emailVerified and displayName.
      return await lookupAccount(
        idToken: idToken,
        refreshToken: refreshToken,
        expiresAtEpochMs: expiresAt,
      );
    } on ApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<AuthTokens> signUpWithEmailPassword({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final key = _requireApiKey();
    try {
      final response = await _httpClient.requestJson(
        method: 'POST',
        uri: Uri.parse('$_identityToolkitBase/accounts:signUp?key=$key'),
        body: {
          'email': email.trim(),
          'password': password,
          'returnSecureToken': true,
        },
      );

      final idToken = response['idToken'] as String? ?? '';
      final refreshToken = response['refreshToken'] as String? ?? '';
      final uid = response['localId'] as String? ?? '';
      final expiresInSec =
          int.tryParse(response['expiresIn']?.toString() ?? '3600') ?? 3600;
      final expiresAt = DateTime.now().millisecondsSinceEpoch + (expiresInSec * 1000);

      if (displayName.trim().isNotEmpty && idToken.isNotEmpty) {
        await _httpClient.requestJson(
          method: 'POST',
          uri: Uri.parse('$_identityToolkitBase/accounts:update?key=$key'),
          body: {
            'idToken': idToken,
            'displayName': displayName.trim(),
            'returnSecureToken': false,
          },
        );
      }

      return AuthTokens(
        uid: uid,
        email: email.trim(),
        idToken: idToken,
        refreshToken: refreshToken,
        expiresAtEpochMs: expiresAt,
        emailVerified: false,
        displayName: displayName.trim(),
      );
    } on ApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<AuthTokens> refreshIdToken({required String refreshToken}) async {
    final key = _requireApiKey();
    try {
      final response = await _httpClient.requestJson(
        method: 'POST',
        uri: Uri.parse('$_secureTokenBase/token?key=$key'),
        body: {
          'grant_type': 'refresh_token',
          'refresh_token': refreshToken,
        },
      );

      final newIdToken = response['id_token'] as String? ?? '';
      final newRefreshToken = response['refresh_token'] as String? ?? refreshToken;
      final expiresInSec =
          int.tryParse(response['expires_in']?.toString() ?? '3600') ?? 3600;
      final expiresAt = DateTime.now().millisecondsSinceEpoch + (expiresInSec * 1000);

      return await lookupAccount(
        idToken: newIdToken,
        refreshToken: newRefreshToken,
        expiresAtEpochMs: expiresAt,
      );
    } on ApiException catch (e) {
      throw _mapApiException(e, isRefresh: true);
    }
  }

  @override
  Future<AuthTokens> lookupAccount({
    required String idToken,
    required String refreshToken,
    required int expiresAtEpochMs,
  }) async {
    final key = _requireApiKey();
    try {
      final response = await _httpClient.requestJson(
        method: 'POST',
        uri: Uri.parse('$_identityToolkitBase/accounts:lookup?key=$key'),
        body: {'idToken': idToken},
      );

      final users = response['users'];
      if (users is! List || users.isEmpty || users.first is! Map<String, dynamic>) {
        throw const AuthException(
          message: 'Account record could not be loaded.',
          code: 'USER_NOT_FOUND',
        );
      }

      final user = users.first as Map<String, dynamic>;
      if (user['disabled'] == true) {
        throw const AuthException(
          message: 'This account has been disabled.',
          code: 'USER_DISABLED',
        );
      }

      return AuthTokens(
        uid: user['localId'] as String? ?? '',
        email: user['email'] as String? ?? '',
        idToken: idToken,
        refreshToken: refreshToken,
        expiresAtEpochMs: expiresAtEpochMs,
        emailVerified: user['emailVerified'] as bool? ?? false,
        displayName: user['displayName'] as String?,
      );
    } on ApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<void> sendEmailVerification({required String idToken}) async {
    final key = _requireApiKey();
    try {
      await _httpClient.requestJson(
        method: 'POST',
        uri: Uri.parse('$_identityToolkitBase/accounts:sendOobCode?key=$key'),
        body: {
          'requestType': 'VERIFY_EMAIL',
          'idToken': idToken,
        },
      );
    } on ApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    final key = _requireApiKey();
    try {
      await _httpClient.requestJson(
        method: 'POST',
        uri: Uri.parse('$_identityToolkitBase/accounts:sendOobCode?key=$key'),
        body: {
          'requestType': 'PASSWORD_RESET',
          'email': email.trim(),
        },
      );
    } on ApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<void> signOut() async {
    // Firebase Identity Toolkit REST is stateless; session revocation is
    // performed via the backend /auth/logout endpoint and local TokenStorage.
  }

  AuthException _mapApiException(ApiException e, {bool isRefresh = false}) {
    final code = (e.code ?? '').toUpperCase();
    final isNetwork =
        code == 'NETWORK_TIMEOUT' || code == 'NETWORK_UNAVAILABLE';
    if (isNetwork) {
      return AuthException(
        message: e.message,
        code: code,
        isNetworkError: true,
      );
    }

    switch (code) {
      case 'EMAIL_EXISTS':
        return const AuthException(
          message: 'An account with this email already exists.',
          code: 'EMAIL_EXISTS',
        );
      case 'INVALID_LOGIN_CREDENTIALS':
      case 'INVALID_PASSWORD':
      case 'EMAIL_NOT_FOUND':
        return const AuthException(
          message: 'Invalid email or password. Please check and try again.',
          code: 'INVALID_CREDENTIALS',
        );
      case 'USER_DISABLED':
        return const AuthException(
          message: 'This account has been disabled. Contact support.',
          code: 'USER_DISABLED',
        );
      case 'TOO_MANY_ATTEMPTS_TRY_LATER':
        return const AuthException(
          message: 'Too many attempts. Please wait a moment and try again.',
          code: 'TOO_MANY_ATTEMPTS',
        );
      case 'EXPIRED_OOB_CODE':
      case 'INVALID_OOB_CODE':
        return const AuthException(
          message: 'This verification link is invalid or has expired. Please request a new one.',
          code: 'EXPIRED_VERIFICATION',
        );
      case 'TOKEN_EXPIRED':
      case 'INVALID_REFRESH_TOKEN':
      case 'USER_NOT_FOUND':
        return AuthException(
          message: 'Your session has expired. Please sign in again.',
          code: code,
          isExpiredSession: true,
        );
      default:
        final statusCode = e.statusCode;
        final isDefinitiveAuthFailure =
            isRefresh && (statusCode == 400 || statusCode == 401 || statusCode == 403);
        return AuthException(
          message: e.message,
          code: code.isEmpty ? 'FIREBASE_AUTH_ERROR' : code,
          isExpiredSession: isDefinitiveAuthFailure,
        );
    }
  }
}
