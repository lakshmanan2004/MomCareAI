import '../../core/constants/app_config.dart';
import '../../core/network/api_client.dart';
import 'auth_models.dart';

class BackendProfileRecord {
  const BackendProfileRecord({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.role,
    this.pregnancySetupCompleted = false,
  });

  final String uid;
  final String? email;
  final String displayName;
  final AuthPortalRole role;
  final bool pregnancySetupCompleted;
}

/// FastAPI backend authentication and profile API contract.
abstract class BackendAuthApi {
  Future<void> completePregnancySetup({required String idToken});

  Future<Map<String, dynamic>> getAuthMe({required String idToken});

  Future<BackendProfileRecord?> getUserProfile({required String idToken});

  Future<BackendProfileRecord> createUserProfile({
    required String idToken,
    required String displayName,
    required AuthPortalRole role,
    String? phoneNumber,
  });

  Future<VerificationStatusResult> getVerificationStatus({
    required String idToken,
  });

  Future<VerificationSendResult> sendVerificationEmail({required String idToken});

  Future<VerificationRefreshResult> refreshVerificationStatus({
    required String idToken,
  });

  Future<void> verifyPortalAuthorization({
    required String idToken,
    required AuthPortalRole role,
  });

  Future<void> logout({required String idToken});
}

/// Local offline implementation for UI-flow verification without FastAPI.
class LocalBackendAuthApi implements BackendAuthApi {
  BackendProfileRecord? _profile;

  @override
  Future<void> completePregnancySetup({required String idToken}) async {
    final current = _profile;
    if (current == null) throw StateError('Missing profile');
    _profile = BackendProfileRecord(
      uid: current.uid,
      email: current.email,
      displayName: current.displayName,
      role: current.role,
      pregnancySetupCompleted: true,
    );
  }



  @override
  Future<Map<String, dynamic>> getAuthMe({required String idToken}) async {
    return {'success': true};
  }

  @override
  Future<BackendProfileRecord?> getUserProfile({required String idToken}) async {
    return _profile;
  }

  @override
  Future<BackendProfileRecord> createUserProfile({
    required String idToken,
    required String displayName,
    required AuthPortalRole role,
    String? phoneNumber,
  }) async {
    _profile = BackendProfileRecord(
      uid: 'local_user',
      email: null,
      displayName: displayName.trim(),
      role: role,
    );
    return _profile!;
  }

  @override
  Future<VerificationStatusResult> getVerificationStatus({
    required String idToken,
  }) async {
    return const VerificationStatusResult(
      uid: 'local_user',
      email: 'mom@example.com',
      emailVerified: true,
    );
  }

  @override
  Future<VerificationSendResult> sendVerificationEmail({
    required String idToken,
  }) async {
    return const VerificationSendResult(
      success: true,
      message:
          'Local UI preview mode: tap Refresh Verification Status to continue.',
      email: '',
      emailVerified: false,
      deliveryMethod: 'dev_link',
      verificationLink: 'https://momcareai.local/verify-preview',
    );
  }

  @override
  Future<VerificationRefreshResult> refreshVerificationStatus({
    required String idToken,
  }) async {
    return const VerificationRefreshResult(
      success: true,
      message: 'Email verification confirmed (local UI mode).',
      emailVerified: true,
      tokenEmailVerified: true,
      tokenRefreshed: true,
    );
  }

  @override
  Future<void> verifyPortalAuthorization({
    required String idToken,
    required AuthPortalRole role,
  }) async {}

  @override
  Future<void> logout({required String idToken}) async {}
}

class FastApiBackendAuthApi implements BackendAuthApi {
  FastApiBackendAuthApi({
    HttpJsonClient? httpClient,
    String? baseUrl,
  })  : _httpClient = httpClient ?? DartIoHttpJsonClient(),
        _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final HttpJsonClient _httpClient;
  final String _baseUrl;

  Map<String, String> _authHeaders(String idToken) => {
        'Authorization': 'Bearer $idToken',
      };

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  @override
  Future<Map<String, dynamic>> getAuthMe({required String idToken}) async {
    try {
      return await _httpClient.requestJson(
        method: 'GET',
        uri: _uri('/auth/me'),
        headers: _authHeaders(idToken),
      );
    } on ApiException catch (e) {
      throw _mapBackendError(e);
    }
  }

  @override
  Future<void> completePregnancySetup({required String idToken}) async {
    try {
      await _httpClient.requestJson(
        method: 'PATCH',
        uri: _uri('/users/profile'),
        headers: _authHeaders(idToken),
        body: {'pregnancy_setup_completed': true},
      );
    } on ApiException catch (e) {
      throw _mapBackendError(e);
    }
  }

  @override
  Future<BackendProfileRecord?> getUserProfile({required String idToken}) async {
    try {
      final response = await _httpClient.requestJson(
        method: 'GET',
        uri: _uri('/users/profile'),
        headers: _authHeaders(idToken),
      );
      return BackendProfileRecord(
        pregnancySetupCompleted: response['pregnancy_setup_completed'] == true,
        uid: response['uid'] as String? ?? '',
        email: response['email'] as String?,
        displayName: response['display_name'] as String? ?? '',
        role: AuthPortalRoleX.fromApi(response['role'] as String?),
      );
    } on ApiException catch (e) {
      // Backend returns 401/404 when the Firestore user profile does not exist yet.
      if (e.statusCode == 404 ||
          (e.statusCode == 401 && e.message.toLowerCase().contains('not found'))) {
        return null;
      }
      throw _mapBackendError(e);
    }
  }

  @override
  Future<BackendProfileRecord> createUserProfile({
    required String idToken,
    required String displayName,
    required AuthPortalRole role,
    String? phoneNumber,
  }) async {
    try {
      final trimmedPhone = phoneNumber?.trim();
      final response = await _httpClient.requestJson(
        method: 'POST',
        uri: _uri('/users/profile'),
        headers: _authHeaders(idToken),
        body: {
          'display_name': displayName.trim(),
          'role': role.apiValue,
          if (trimmedPhone != null && trimmedPhone.isNotEmpty)
            'phone_number': trimmedPhone,
        },
      );
      return BackendProfileRecord(
        uid: response['uid'] as String? ?? '',
        email: response['email'] as String?,
        displayName: response['display_name'] as String? ?? displayName.trim(),
        role: AuthPortalRoleX.fromApi(response['role'] as String?),
      );
    } on ApiException catch (e) {
      throw _mapBackendError(e);
    }
  }

  @override
  Future<VerificationStatusResult> getVerificationStatus({
    required String idToken,
  }) async {
    try {
      final response = await _httpClient.requestJson(
        method: 'GET',
        uri: _uri('/auth/verification-status'),
        headers: _authHeaders(idToken),
      );
      return VerificationStatusResult(
        uid: response['uid'] as String? ?? '',
        email: response['email'] as String?,
        emailVerified: response['email_verified'] as bool? ?? false,
        disabled: response['disabled'] as bool? ?? false,
        needsTokenRefresh: response['needs_token_refresh'] as bool? ?? false,
      );
    } on ApiException catch (e) {
      throw _mapBackendError(e);
    }
  }

  @override
  Future<VerificationSendResult> sendVerificationEmail({
    required String idToken,
  }) async {
    try {
      final response = await _httpClient.requestJson(
        method: 'POST',
        uri: _uri('/auth/send-verification-email'),
        headers: _authHeaders(idToken),
      );
      return VerificationSendResult(
        success: response['success'] as bool? ?? true,
        message: response['message'] as String? ?? 'Verification email sent.',
        email: response['email'] as String? ?? '',
        emailVerified: response['email_verified'] as bool? ?? false,
        deliveryMethod: response['delivery_method'] as String? ?? 'smtp',
        verificationLink: response['verification_link'] as String?,
      );
    } on ApiException catch (e) {
      throw _mapBackendError(e);
    }
  }

  @override
  Future<VerificationRefreshResult> refreshVerificationStatus({
    required String idToken,
  }) async {
    try {
      final response = await _httpClient.requestJson(
        method: 'POST',
        uri: _uri('/auth/verification-refresh'),
        headers: _authHeaders(idToken),
      );
      return VerificationRefreshResult(
        success: response['success'] as bool? ?? false,
        message: response['message'] as String? ?? '',
        emailVerified: response['email_verified'] as bool? ?? false,
        tokenEmailVerified: response['token_email_verified'] as bool? ?? false,
        tokenRefreshed: response['token_refreshed'] as bool? ?? false,
      );
    } on ApiException catch (e) {
      throw _mapBackendError(e);
    }
  }

  @override
  Future<void> verifyPortalAuthorization({
    required String idToken,
    required AuthPortalRole role,
  }) async {
    final path = role == AuthPortalRole.mom
        ? '/users/mom/dashboard'
        : '/users/dad/dashboard';
    try {
      await _httpClient.requestJson(
        method: 'GET',
        uri: _uri('$path?authorize_only=true'),
        headers: _authHeaders(idToken),
      );
    } on ApiException catch (e) {
      throw _mapBackendError(e);
    }
  }

  @override
  Future<void> logout({required String idToken}) async {
    try {
      await _httpClient.requestJson(
        method: 'POST',
        uri: _uri('/auth/logout'),
        headers: _authHeaders(idToken),
      );
    } on ApiException catch (e) {
      throw _mapBackendError(e);
    }
  }

  AuthException _mapBackendError(ApiException e) {
    final code = (e.code ?? '').toUpperCase();
    if (code == 'NETWORK_TIMEOUT' || code == 'NETWORK_UNAVAILABLE') {
      return AuthException(
        message: e.message,
        code: code,
        isNetworkError: true,
      );
    }
    if (e.statusCode == 401) {
      return AuthException(
        message: e.message,
        code: 'UNAUTHORIZED',
        isExpiredSession: true,
      );
    }
    if (e.statusCode == 403) {
      return AuthException(
        message: e.message,
        code: 'FORBIDDEN',
      );
    }
    return AuthException(
      message: e.message,
      code: 'BACKEND_${e.statusCode ?? 'ERROR'}',
    );
  }
}
