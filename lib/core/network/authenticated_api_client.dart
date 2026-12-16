import '../../features/authentication/auth_models.dart';
import '../../features/authentication/auth_repository.dart';
import '../constants/app_config.dart';
import 'api_client.dart';

enum BackendApiErrorKind {
  unauthorized,
  forbidden,
  notFound,
  conflict,
  validation,
  network,
  timeout,
  server,
}

class BackendApiException implements Exception {
  const BackendApiException({
    required this.kind,
    required this.message,
    this.statusCode,
  });

  final BackendApiErrorKind kind;
  final String message;
  final int? statusCode;

  @override
  String toString() => 'BackendApiException($kind, $statusCode): $message';
}

/// Shared authenticated FastAPI client with automatic single 401 token refresh.
class AuthenticatedApiClient {
  AuthenticatedApiClient({
    HttpJsonClient? httpClient,
    Future<String> Function({bool forceRefresh})? tokenProvider,
    String? baseUrl,
  })  : _httpClient = httpClient ?? DartIoHttpJsonClient(),
        _tokenProvider = tokenProvider ?? _defaultTokenProvider,
        _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final HttpJsonClient _httpClient;
  final Future<String> Function({bool forceRefresh}) _tokenProvider;
  final String _baseUrl;

  static Future<String> _defaultTokenProvider({bool forceRefresh = false}) {
    return AuthRepository().getValidIdToken(forceRefresh: forceRefresh);
  }

  Uri _uri(String path, [Map<String, String>? queryParameters]) {
    final parsed = Uri.parse('$_baseUrl$path');
    if (queryParameters == null || queryParameters.isEmpty) {
      return parsed;
    }
    return parsed.replace(queryParameters: queryParameters);
  }

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, String>? queryParameters,
  }) {
    return _request(
      method: 'GET',
      uri: _uri(path, queryParameters),
    );
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Map<String, dynamic>? body,
  }) {
    return _request(
      method: 'POST',
      uri: _uri(path),
      body: body,
    );
  }

  Future<Map<String, dynamic>> patchJson(
    String path, {
    Map<String, dynamic>? body,
  }) {
    return _request(
      method: 'PATCH',
      uri: _uri(path),
      body: body,
    );
  }

  Future<Map<String, dynamic>> deleteJson(String path) {
    return _request(
      method: 'DELETE',
      uri: _uri(path),
    );
  }

  Future<Map<String, dynamic>> _request({
    required String method,
    required Uri uri,
    Map<String, dynamic>? body,
  }) async {
    String idToken;
    try {
      idToken = await _tokenProvider(forceRefresh: false);
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    }

    try {
      return await _httpClient.requestJson(
        method: method,
        uri: uri,
        headers: {'Authorization': 'Bearer $idToken'},
        body: body,
      );
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        try {
          final refreshedToken = await _tokenProvider(forceRefresh: true);
          return await _httpClient.requestJson(
            method: method,
            uri: uri,
            headers: {'Authorization': 'Bearer $refreshedToken'},
            body: body,
          );
        } on AuthException catch (authErr) {
          throw _mapAuthException(authErr);
        } on ApiException catch (retryErr) {
          throw _mapApiException(retryErr);
        }
      }
      throw _mapApiException(e);
    }
  }

  BackendApiException _mapAuthException(AuthException e) {
    if (e.isNetworkError) {
      return BackendApiException(
        kind: BackendApiErrorKind.network,
        message: e.message,
      );
    }
    return BackendApiException(
      kind: BackendApiErrorKind.unauthorized,
      message: e.message,
      statusCode: 401,
    );
  }

  BackendApiException _mapApiException(ApiException e) {
    final code = (e.code ?? '').toUpperCase();
    if (code == 'NETWORK_UNAVAILABLE') {
      return BackendApiException(
        kind: BackendApiErrorKind.network,
        message: e.message,
      );
    }
    if (code == 'NETWORK_TIMEOUT' || e.statusCode == 504) {
      return BackendApiException(
        kind: BackendApiErrorKind.timeout,
        message: e.message,
        statusCode: e.statusCode,
      );
    }
    switch (e.statusCode) {
      case 401:
        return BackendApiException(
          kind: BackendApiErrorKind.unauthorized,
          message: e.message,
          statusCode: 401,
        );
      case 403:
        return BackendApiException(
          kind: BackendApiErrorKind.forbidden,
          message: e.message,
          statusCode: 403,
        );
      case 404:
        return BackendApiException(
          kind: BackendApiErrorKind.notFound,
          message: e.message,
          statusCode: 404,
        );
      case 409:
        return BackendApiException(
          kind: BackendApiErrorKind.conflict,
          message: e.message,
          statusCode: 409,
        );
      case 400:
      case 422:
        return BackendApiException(
          kind: BackendApiErrorKind.validation,
          message: e.message,
          statusCode: e.statusCode,
        );
      default:
        return BackendApiException(
          kind: BackendApiErrorKind.server,
          message: e.message,
          statusCode: e.statusCode,
        );
    }
  }
}
