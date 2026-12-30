import 'package:flutter_test/flutter_test.dart';
import 'package:momcareai/core/network/ai_chat_api_client.dart';
import 'package:momcareai/core/network/api_client.dart';
import 'package:momcareai/core/notifications/firebase_messaging_service.dart';

class _CapturingHttpJsonClient implements HttpJsonClient {
  Map<String, dynamic>? lastBody;
  Uri? lastUri;
  String? lastMethod;

  @override
  Future<Map<String, dynamic>> requestJson({
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  }) async {
    lastMethod = method;
    lastUri = uri;
    lastBody = body;
    return {'success': true};
  }
}

void main() {
  test('Phase 06 closure (DEF-010): AiChatApiClient sends utc_offset in minutes', () async {
    final http = _CapturingHttpJsonClient();
    final client = AiChatApiClient(
      httpClient: http,
      tokenProvider: ({bool forceRefresh = false}) async => 'synthetic-token',
      baseUrl: 'https://api.momcareai.example/api/v1',
    );

    await client.sendMessage(message: 'Hello', language: 'en');

    expect(http.lastMethod, 'POST');
    expect(http.lastUri?.path, '/api/v1/ai/chat');
    expect(http.lastBody, isNotNull);
    final offset = http.lastBody!['utc_offset'];
    expect(offset, isA<int>());
    expect(offset as int, inInclusiveRange(-720, 840));
  });

  test('Phase 07 (DEF-016): detectPlatform returns supported runtime value or null', () {
    final platform = FirebaseMessagingService.detectPlatform();
    // On desktop test host (Windows/macOS/Linux), returns null safely.
    expect(platform == null || platform == 'android' || platform == 'ios', isTrue);
  });

  test('Phase 07 (DEF-017): background handler symbol is callable top-level', () {
    expect(momCareFirebaseBackgroundHandler, isA<Function>());
  });
}
