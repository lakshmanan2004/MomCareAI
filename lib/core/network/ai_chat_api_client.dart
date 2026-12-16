import '../../features/authentication/auth_models.dart';
import '../../features/authentication/auth_repository.dart';
import '../constants/app_config.dart';
import 'api_client.dart';

enum AiChatApiErrorKind {
  unauthorized,
  forbidden,
  rateLimited,
  timeout,
  network,
  server,
}

class AiChatApiException implements Exception {
  const AiChatApiException({
    required this.kind,
    required this.message,
  });

  final AiChatApiErrorKind kind;
  final String message;

  @override
  String toString() => 'AiChatApiException($kind): $message';
}

class AiChatApiClient {
  AiChatApiClient({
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

  Future<Map<String, dynamic>> _authorizedRequest({
    required String method,
    required Uri uri,
    Map<String, dynamic>? body,
    required String language,
  }) async {
    String idToken;
    try {
      idToken = await _tokenProvider(forceRefresh: false);
    } on AuthException catch (e) {
      throw _mapAuthException(e, language: language);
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
          throw _mapAuthException(authErr, language: language);
        } on ApiException catch (retryErr) {
          throw _mapApiException(retryErr, language: language);
        }
      }
      throw _mapApiException(e, language: language);
    }
  }

  Future<Map<String, dynamic>> sendMessage({
    String? conversationId,
    required String message,
    required String language,
    int? pregnancyWeek,
  }) async {
    final payload = <String, dynamic>{
      'message': message.trim(),
      'language': language == 'ta' ? 'ta' : 'en',
      if (conversationId != null && conversationId.trim().isNotEmpty)
        'conversation_id': conversationId.trim(),
      if (pregnancyWeek != null && pregnancyWeek >= 1 && pregnancyWeek <= 45)
        'pregnancy_week': pregnancyWeek,
    };

    return _authorizedRequest(
      method: 'POST',
      uri: _uri('/ai/chat'),
      body: payload,
      language: language,
    );
  }

  Future<Map<String, dynamic>> fetchConversations({
    int limit = 20,
    String? cursor,
    String language = 'en',
  }) async {
    final query = <String, String>{
      'limit': limit.clamp(1, 50).toString(),
      if (cursor != null && cursor.trim().isNotEmpty) 'cursor': cursor.trim(),
    };
    return _authorizedRequest(
      method: 'GET',
      uri: _uri('/ai/conversations', query),
      language: language,
    );
  }

  Future<Map<String, dynamic>> fetchConversationDetail(
    String conversationId, {
    int limit = 50,
    int offset = 0,
    String language = 'en',
  }) async {
    final query = <String, String>{
      'limit': limit.clamp(1, 100).toString(),
      'offset': offset < 0 ? '0' : offset.toString(),
    };
    return _authorizedRequest(
      method: 'GET',
      uri: _uri('/ai/conversations/${conversationId.trim()}', query),
      language: language,
    );
  }

  AiChatApiException _mapAuthException(
    AuthException e, {
    required String language,
  }) {
    final isTamil = language == 'ta';
    if (e.isNetworkError) {
      return AiChatApiException(
        kind: AiChatApiErrorKind.network,
        message: isTamil
            ? 'இணைய இணைப்பைச் சரிபார்த்து மீண்டும் முயற்சிக்கவும்.'
            : 'Unable to reach the server. Please check your internet connection.',
      );
    }
    return AiChatApiException(
      kind: AiChatApiErrorKind.unauthorized,
      message: isTamil
          ? 'உங்கள் அமர்வு காலாவதியானது. மீண்டும் உள்நுழையவும்.'
          : 'Your session has expired. Please sign in again.',
    );
  }

  AiChatApiException _mapApiException(
    ApiException e, {
    required String language,
  }) {
    final isTamil = language == 'ta';
    final code = (e.code ?? '').toUpperCase();
    if (code == 'NETWORK_UNAVAILABLE') {
      return AiChatApiException(
        kind: AiChatApiErrorKind.network,
        message: isTamil
            ? 'சேவையகத்தை அணுக முடியவில்லை. உங்கள் இணைய இணைப்பைச் சரிபார்க்கவும்.'
            : 'Unable to reach the server. Please check your connection.',
      );
    }
    if (code == 'NETWORK_TIMEOUT' || e.statusCode == 504) {
      return AiChatApiException(
        kind: AiChatApiErrorKind.timeout,
        message: isTamil
            ? 'பதில் வர அதிக நேரம் எடுக்கிறது. சிறிது நேரம் கழித்து மீண்டும் முயற்சிக்கவும்.'
            : 'The assistant took too long to respond. Please try again.',
      );
    }
    if (e.statusCode == 401) {
      return AiChatApiException(
        kind: AiChatApiErrorKind.unauthorized,
        message: isTamil
            ? 'உங்கள் அமர்வு காலாவதியானது. மீண்டும் உள்நுழையவும்.'
            : 'Your session has expired. Please sign in again.',
      );
    }
    if (e.statusCode == 403) {
      return AiChatApiException(
        kind: AiChatApiErrorKind.forbidden,
        message: isTamil
            ? 'இந்த உரையாடலை அணுக உங்களுக்கு அனுமதி இல்லை.'
            : 'You do not have permission to access this conversation.',
      );
    }
    if (e.statusCode == 429) {
      return AiChatApiException(
        kind: AiChatApiErrorKind.rateLimited,
        message: isTamil
            ? 'அதிக கோரிக்கைகள் அனுப்பப்பட்டுள்ளன. சிறிது நேரம் கழித்து மீண்டும் முயற்சிக்கவும்.'
            : 'Too many requests right now. Please wait a moment and try again.',
      );
    }
    return AiChatApiException(
      kind: AiChatApiErrorKind.server,
      message: isTamil
          ? 'AI உதவியாளர் தற்போது கிடைக்கவில்லை. மீண்டும் முயற்சிக்கவும்.'
          : 'AI assistant is temporarily unavailable. Please try again.',
    );
  }
}
