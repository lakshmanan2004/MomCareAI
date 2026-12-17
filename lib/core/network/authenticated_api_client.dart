import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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

  Future<String> getIdToken({bool forceRefresh = false}) {
    return _tokenProvider(forceRefresh: forceRefresh);
  }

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

  Future<Map<String, dynamic>> postMultipart({
    required String path,
    required String fieldName,
    required String fileName,
    required String contentType,
    required Uint8List bytes,
  }) async {
    Future<Map<String, dynamic>> send(String token) async {
      final boundary = 'MomCareBoundary${DateTime.now().microsecondsSinceEpoch}';
      final body = BytesBuilder()
        ..add(utf8.encode('--$boundary\r\n'))
        ..add(utf8.encode(
          'Content-Disposition: form-data; name="$fieldName"; '
          'filename="${_safeFileName(fileName)}"\r\n'
          'Content-Type: $contentType\r\n\r\n',
        ))
        ..add(bytes)
        ..add(utf8.encode('\r\n--$boundary--\r\n'));

      final client = HttpClient();
      try {
        final request = await client.postUrl(_uri(path)).timeout(
              const Duration(seconds: 30),
            );
        request.headers.contentType = ContentType(
          'multipart',
          'form-data',
          parameters: {'boundary': boundary},
        );
        request.headers.contentLength = body.length;
        request.headers.set(HttpHeaders.acceptHeader, 'application/json');
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
        request.add(body.takeBytes());
        final response = await request.close().timeout(
              const Duration(seconds: 30),
            );
        final raw = await response.transform(utf8.decoder).join().timeout(
              const Duration(seconds: 30),
            );
        final decoded = <String, dynamic>{};
        if (raw.trim().isNotEmpty) {
          final parsed = jsonDecode(raw);
          if (parsed is Map<String, dynamic>) {
            decoded.addAll(parsed);
          } else {
            decoded['detail'] = parsed.toString();
          }
        }
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw ApiException(
            message: _extractErrorMessage(decoded, response.statusCode),
            statusCode: response.statusCode,
            code: _extractErrorCode(decoded),
          );
        }
        return decoded;
      } finally {
        client.close(force: true);
      }
    }

    return _withRefresh(send);
  }

  Future<Uint8List> getBytes(String path) async {
    Future<Uint8List> send(String token) async {
      final client = HttpClient();
      try {
        final request = await client.getUrl(_uri(path)).timeout(
              const Duration(seconds: 30),
            );
        request.headers.set(HttpHeaders.acceptHeader, '*/*');
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
        final response = await request.close().timeout(
              const Duration(seconds: 30),
            );
        final bytes = await response.fold<List<int>>(
          <int>[],
          (buffer, chunk) => buffer..addAll(chunk),
        ).timeout(const Duration(seconds: 30));
        if (response.statusCode < 200 || response.statusCode >= 300) {
          Map<String, dynamic> decoded = const {};
          try {
            final parsed = jsonDecode(utf8.decode(bytes));
            if (parsed is Map<String, dynamic>) decoded = parsed;
          } catch (_) {}
          throw ApiException(
            message: _extractErrorMessage(decoded, response.statusCode),
            statusCode: response.statusCode,
            code: _extractErrorCode(decoded),
          );
        }
        return Uint8List.fromList(bytes);
      } finally {
        client.close(force: true);
      }
    }

    return _withRefresh(send);
  }

  Future<T> _withRefresh<T>(Future<T> Function(String token) send) async {
    String token;
    try {
      token = await _tokenProvider(forceRefresh: false);
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    }
    try {
      return await send(token);
    } on ApiException catch (e) {
      if (e.statusCode != 401) throw _mapApiException(e);
      try {
        final refreshed = await _tokenProvider(forceRefresh: true);
        return await send(refreshed);
      } on AuthException catch (authErr) {
        throw _mapAuthException(authErr);
      } on ApiException catch (retryErr) {
        throw _mapApiException(retryErr);
      } on SocketException catch (retryErr) {
        throw _mapTransportException(retryErr);
      } on IOException catch (retryErr) {
        throw _mapTransportException(retryErr);
      } on TimeoutException catch (retryErr) {
        throw _mapTransportException(retryErr);
      } on FormatException catch (retryErr) {
        throw _mapTransportException(retryErr);
      }
    } on SocketException catch (e) {
      throw _mapTransportException(e);
    } on IOException catch (e) {
      throw _mapTransportException(e);
    } on TimeoutException catch (e) {
      throw _mapTransportException(e);
    } on FormatException catch (e) {
      throw _mapTransportException(e);
    }
  }

  String _safeFileName(String value) =>
      value.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

  String _extractErrorMessage(Map<String, dynamic> body, int statusCode) {
    final detail = body['detail'];
    if (detail is String && detail.trim().isNotEmpty) return detail;
    if (detail is List) {
      final messages = detail.map(_validationMessage).whereType<String>().toList();
      if (messages.isNotEmpty) return messages.join('; ');
    }
    if (detail is Map<String, dynamic>) {
      final nested = detail['message'] ?? detail['msg'];
      if (nested is String && nested.trim().isNotEmpty) return nested;
    }
    final message = body['message'];
    if (message is String && message.trim().isNotEmpty) return message;
    return 'Request failed with status $statusCode.';
  }

  String? _validationMessage(dynamic item) {
    if (item is String && item.trim().isNotEmpty) return item;
    if (item is Map<String, dynamic>) {
      final message = item['msg'] ?? item['message'];
      if (message is String && message.trim().isNotEmpty) return message;
    }
    return null;
  }

  String? _extractErrorCode(Map<String, dynamic> body) {
    final code = body['code'];
    return code is String ? code : null;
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

  BackendApiException _mapTransportException(Object error) {
    final isTimeout = error is TimeoutException;
    return BackendApiException(
      kind: isTimeout
          ? BackendApiErrorKind.timeout
          : BackendApiErrorKind.network,
      message: isTimeout
          ? 'Request timed out. Please try again.'
          : 'Unable to reach the server. Please check your connection.',
    );
  }
}
