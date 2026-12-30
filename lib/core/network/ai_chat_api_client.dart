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
    final utcOffsetMinutes = DateTime.now().timeZoneOffset.inMinutes.clamp(-720, 840);
    final payload = <String, dynamic>{
      'message': message.trim(),
      'language': language == 'ta' ? 'ta' : 'en',
      'utc_offset': utcOffsetMinutes,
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
      uri: _uri('/ai/conversations/${Uri.encodeComponent(conversationId.trim())}', query),
      language: language,
    );
  }

  Future<Map<String, dynamic>> renameConversation(
    String conversationId,
    String title, {
    String language = 'en',
  }) async {
    return _authorizedRequest(
      method: 'PATCH',
      uri: _uri('/ai/conversations/${Uri.encodeComponent(conversationId.trim())}'),
      body: {'title': title.trim()},
      language: language,
    );
  }

  Future<Map<String, dynamic>> deleteConversation(
    String conversationId, {
    String language = 'en',
  }) async {
    return _authorizedRequest(
      method: 'DELETE',
      uri: _uri('/ai/conversations/${Uri.encodeComponent(conversationId.trim())}'),
      language: language,
    );
  }

  Future<Map<String, dynamic>> generateDietReview({
    required String period,
    required String language,
    required int daysLogged,
    required int totalMeals,
    required Map<String, int> mealsBySlot,
    required List<String> sampleMeals,
    required double avgWaterGlasses,
    required int waterTargetGlasses,
    required int daysHitWaterTarget,
  }) async {
    return _authorizedRequest(
      method: 'POST',
      uri: _uri('/ai/diet-review'),
      body: {
        'period': period == 'monthly' ? 'monthly' : 'weekly',
        'language': language == 'ta' ? 'ta' : 'en',
        'days_logged': daysLogged.clamp(0, 31),
        'total_meals': totalMeals.clamp(0, 500),
        'meals_by_slot': mealsBySlot,
        'sample_meals': sampleMeals.take(30).toList(),
        'avg_water_glasses': avgWaterGlasses.clamp(0.0, 50.0),
        'water_target_glasses': waterTargetGlasses.clamp(1, 30),
        'days_hit_water_target': daysHitWaterTarget.clamp(0, 31),
      },
      language: language,
    );
  }

  Future<Map<String, dynamic>> generateDoctorQuestions({
    required String language,
    required List<String> recentMoods,
    required List<String> recentVitals,
    required int kickSessionsCount,
    String? upcomingAppointmentTitle,
  }) async {
    return _authorizedRequest(
      method: 'POST',
      uri: _uri('/ai/doctor-questions'),
      body: {
        'language': language == 'ta' ? 'ta' : 'en',
        'recent_moods': recentMoods.take(10).toList(),
        'recent_vitals': recentVitals.take(10).toList(),
        'kick_sessions_count': kickSessionsCount.clamp(0, 200),
        if (upcomingAppointmentTitle != null &&
            upcomingAppointmentTitle.trim().isNotEmpty)
          'upcoming_appointment_title': upcomingAppointmentTitle.trim(),
      },
      language: language,
    );
  }

  Future<Map<String, dynamic>> explainHealthRecord({
    required String recordId,
    required String language,
  }) async {
    return _authorizedRequest(
      method: 'POST',
      uri: _uri('/ai/explain-record'),
      body: {
        'record_id': recordId.trim(),
        'language': language == 'ta' ? 'ta' : 'en',
      },
      language: language,
    );
  }

  Future<Map<String, dynamic>> generateWellnessCheckin({
    required String language,
    required List<String> recentMoods,
    required int exerciseSessionsCount,
    required double avgWaterGlasses,
    required int waterTargetGlasses,
  }) async {
    return _authorizedRequest(
      method: 'POST',
      uri: _uri('/ai/wellness-checkin'),
      body: {
        'language': language == 'ta' ? 'ta' : 'en',
        'recent_moods': recentMoods.take(20).toList(),
        'exercise_sessions_count': exerciseSessionsCount.clamp(0, 100),
        'avg_water_glasses': avgWaterGlasses.clamp(0.0, 50.0),
        'water_target_glasses': waterTargetGlasses.clamp(1, 30),
      },
      language: language,
    );
  }

  Future<Map<String, dynamic>> generateVitalsTrend({
    required String language,
    required List<String> recentVitals,
    required List<String> kickSessions,
  }) async {
    return _authorizedRequest(
      method: 'POST',
      uri: _uri('/ai/vitals-trend'),
      body: {
        'language': language == 'ta' ? 'ta' : 'en',
        'recent_vitals': recentVitals.take(20).toList(),
        'kick_sessions': kickSessions.take(15).toList(),
      },
      language: language,
    );
  }

  Future<Map<String, dynamic>> generatePartnerBrief({
    required String language,
  }) async {
    return _authorizedRequest(
      method: 'POST',
      uri: _uri('/ai/partner-brief'),
      body: {
        'language': language == 'ta' ? 'ta' : 'en',
      },
      language: language,
    );
  }

  Future<Map<String, dynamic>> generatePostpartumSummary({
    required String language,
    int? recoveryDay,
    required int checkinsCount,
    required int feedingLogsCount,
    required int sleepLogsCount,
    required int diaperLogsCount,
    required int completedVaccinesCount,
    required List<String> recentNotes,
  }) async {
    return _authorizedRequest(
      method: 'POST',
      uri: _uri('/ai/postpartum-summary'),
      body: {
        'language': language == 'ta' ? 'ta' : 'en',
        if (recoveryDay != null) 'recovery_day': recoveryDay.clamp(0, 365),
        'checkins_count': checkinsCount.clamp(0, 500),
        'feeding_logs_count': feedingLogsCount.clamp(0, 500),
        'sleep_logs_count': sleepLogsCount.clamp(0, 500),
        'diaper_logs_count': diaperLogsCount.clamp(0, 500),
        'completed_vaccines_count': completedVaccinesCount.clamp(0, 100),
        'recent_notes': recentNotes.take(15).toList(),
      },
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
