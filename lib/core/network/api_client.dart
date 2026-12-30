import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Normalized exception for HTTP and network failures.
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.code,
  });

  final String message;
  final int? statusCode;
  final String? code;

  @override
  String toString() => 'ApiException($statusCode, $code): $message';
}

/// Lightweight HTTP JSON client backed by `dart:io` [HttpClient].
///
/// Keeps network communication injectable for unit and widget tests without
/// requiring external HTTP packages.
abstract class HttpJsonClient {
  Future<Map<String, dynamic>> requestJson({
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  });
}

class DartIoHttpJsonClient implements HttpJsonClient {
  DartIoHttpJsonClient({
    this.timeout = const Duration(seconds: 45),
    HttpClient? httpClient,
  }) : _httpClient = httpClient ?? HttpClient();

  final Duration timeout;
  final HttpClient _httpClient;

  @override
  Future<Map<String, dynamic>> requestJson({
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  }) async {
    try {
      final request = await _httpClient.openUrl(method, uri).timeout(timeout);
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/json; charset=utf-8',
      );
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      headers?.forEach((key, value) {
        request.headers.set(key, value);
      });

      if (body != null) {
        final encoded = utf8.encode(jsonEncode(body));
        request.contentLength = encoded.length;
        request.add(encoded);
      }

      final response = await request.close().timeout(timeout);
      final rawBody = await response.transform(utf8.decoder).join().timeout(timeout);
      final decoded = rawBody.trim().isEmpty
          ? <String, dynamic>{}
          : jsonDecode(rawBody);
      final map = decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{'data': decoded};

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final detail = _extractErrorMessage(map, response.statusCode);
        final errorCode = _extractErrorCode(map);
        throw ApiException(
          message: detail,
          statusCode: response.statusCode,
          code: errorCode,
        );
      }

      return map;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        message: 'Request timed out. The server took too long to respond.',
        code: 'NETWORK_TIMEOUT',
      );
    } on SocketException {
      throw const ApiException(
        message: 'Unable to reach the server. Please check your connection.',
        code: 'NETWORK_UNAVAILABLE',
      );
    } on FormatException {
      throw const ApiException(
        message: 'Received an unexpected response from the server.',
        code: 'INVALID_RESPONSE',
      );
    } catch (_) {
      throw const ApiException(
        message: 'A network error occurred. Please try again.',
        code: 'UNKNOWN_NETWORK_ERROR',
      );
    }
  }

  String _extractErrorMessage(Map<String, dynamic> body, int statusCode) {
    final detail = body['detail'];
    if (detail is String && detail.trim().isNotEmpty) {
      return detail;
    }
    if (detail is List) {
      final messages = detail.map(_validationMessage).whereType<String>().toList();
      if (messages.isNotEmpty) return messages.join('; ');
    }
    final error = body['error'];
    if (error is Map<String, dynamic>) {
      final message = error['message'];
      if (message is String && message.trim().isNotEmpty) {
        return message;
      }
    }
    final message = body['message'];
    if (message is String && message.trim().isNotEmpty) {
      return message;
    }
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
    final error = body['error'];
    if (error is Map<String, dynamic> && error['message'] is String) {
      return error['message'] as String;
    }
    if (body['code'] is String) {
      return body['code'] as String;
    }
    return null;
  }
}
