import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/app/localization/language_controller.dart';
import 'package:momcareai/core/network/ai_chat_api_client.dart';
import 'package:momcareai/core/network/api_client.dart';
import 'package:momcareai/features/dad/ai_chat/dad_ai_assistant_view.dart';
import 'package:momcareai/features/dad/ai_chat/dad_assistant_models.dart';
import 'package:momcareai/features/dad/ai_chat/dad_assistant_service.dart';
import 'package:momcareai/features/mom/ai_assistant/mom_assistant_models.dart';
import 'package:momcareai/features/mom/ai_assistant/mom_assistant_service.dart';
import 'package:momcareai/features/mom/ai_assistant/mom_conversation_repository.dart';

class _RecordedAiRequest {
  _RecordedAiRequest({
    required this.method,
    required this.uri,
    this.headers,
    this.body,
  });

  final String method;
  final Uri uri;
  final Map<String, String>? headers;
  final Map<String, dynamic>? body;
}

class _FakeAiHttpClient implements HttpJsonClient {
  final List<_RecordedAiRequest> requests = [];
  Future<Map<String, dynamic>> Function(_RecordedAiRequest)? handler;

  @override
  Future<Map<String, dynamic>> requestJson({
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  }) async {
    final req = _RecordedAiRequest(
      method: method,
      uri: uri,
      headers: headers,
      body: body,
    );
    requests.add(req);
    if (handler != null) {
      return handler!(req);
    }
    return <String, dynamic>{};
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLanguageController.setLanguage(AppLanguage.english);
  });

  tearDown(() {
    AppLanguageController.setLanguage(AppLanguage.english);
  });

  group('AiChatApiClient token refresh & error handling', () {
    test('refreshes token once on HTTP 401 and retries request', () async {
      final httpClient = _FakeAiHttpClient();
      var tokenCalls = 0;
      httpClient.handler = (req) async {
        if (req.headers?['Authorization'] == 'Bearer stale-token') {
          throw const ApiException(message: 'Expired', statusCode: 401);
        }
        return {
          'success': true,
          'conversation': {
            'conversation_id': 'conv-1',
            'uid': 'mom-1',
            'portal_role': 'mom',
            'language': 'en',
            'title': 'Hydration',
            'last_message_preview': 'Drink water.',
            'message_count': 2,
            'created_at': '2026-12-16T10:00:00Z',
            'updated_at': '2026-12-16T10:00:00Z',
          },
          'assistant_message': {
            'role': 'assistant',
            'content': 'Drink water.',
            'language': 'en',
            'timestamp': '2026-12-16T10:00:00Z',
          },
        };
      };

      final client = AiChatApiClient(
        httpClient: httpClient,
        baseUrl: 'http://10.0.2.2:8000/api/v1',
        tokenProvider: ({bool forceRefresh = false}) async {
          tokenCalls++;
          return forceRefresh ? 'fresh-token' : 'stale-token';
        },
      );

      final service = BackendMomAssistantService(apiClient: client);
      final reply = await service.sendMessage(
        history: [
          MomChatMessage(
            id: '1',
            role: MomChatRole.user,
            content: 'How much water?',
            timestamp: DateTime(2026, 12, 16),
          ),
        ],
        pregnancyContext: const MomPregnancyContext(week: 20, preferredLanguage: 'en'),
      );

      expect(tokenCalls, 2);
      expect(reply.content, 'Drink water.');
      expect(reply.conversation?.conversationId, 'conv-1');
      expect(httpClient.requests.length, 2);
      expect(httpClient.requests[1].body?['pregnancy_week'], 20);
    });

    test('maps 429, 502, 504, 403, and network errors cleanly in Tamil and English',
        () async {
      final httpClient = _FakeAiHttpClient();
      final client = AiChatApiClient(
        httpClient: httpClient,
        baseUrl: 'http://10.0.2.2:8000/api/v1',
        tokenProvider: ({bool forceRefresh = false}) async => 'valid-token',
      );
      final momService = BackendMomAssistantService(apiClient: client);

      Future<void> expectError(
        ApiException thrown,
        MomAssistantErrorKind expectedKind, {
        String lang = 'en',
      }) async {
        httpClient.handler = (_) async => throw thrown;
        await expectLater(
          () => momService.sendMessage(
            history: [
              MomChatMessage(
                id: '1',
                role: MomChatRole.user,
                content: 'Hi',
                timestamp: DateTime(2026, 12, 16),
              ),
            ],
            pregnancyContext: MomPregnancyContext(preferredLanguage: lang),
          ),
          throwsA(
            isA<MomAssistantException>().having((e) => e.kind, 'kind', expectedKind),
          ),
        );
      }

      await expectError(
        const ApiException(message: 'Rate limit', statusCode: 429),
        MomAssistantErrorKind.rateLimited,
        lang: 'ta',
      );
      await expectError(
        const ApiException(message: 'Timeout', statusCode: 504),
        MomAssistantErrorKind.timeout,
      );
      await expectError(
        const ApiException(message: 'Bad gateway', statusCode: 502),
        MomAssistantErrorKind.server,
      );
      await expectError(
        const ApiException(message: 'Forbidden', statusCode: 403),
        MomAssistantErrorKind.forbidden,
      );
      await expectError(
        const ApiException(message: 'Offline', code: 'NETWORK_UNAVAILABLE'),
        MomAssistantErrorKind.network,
      );
    });
  });

  group('Mom conversation history restoration', () {
    test('BackendMomConversationRepository fetches conversations and messages',
        () async {
      final httpClient = _FakeAiHttpClient();
      httpClient.handler = (req) async {
        if (req.uri.path.endsWith('/ai/conversations')) {
          return {
            'success': true,
            'conversations': [
              {
                'conversation_id': 'conv-mom-1',
                'uid': 'mom-1',
                'portal_role': 'mom',
                'language': 'ta',
                'title': 'இரண்டாம் மூன்று மாதம்',
                'last_message_preview': 'ஓய்வு அவசியம்',
                'message_count': 2,
                'created_at': '2026-12-16T09:00:00Z',
                'updated_at': '2026-12-16T09:05:00Z',
              }
            ],
          };
        }
        return {
          'conversation': {
            'conversation_id': 'conv-mom-1',
            'uid': 'mom-1',
            'portal_role': 'mom',
            'language': 'ta',
            'title': 'இரண்டாம் மூன்று மாதம்',
            'last_message_preview': 'ஓய்வு அவசியம்',
            'message_count': 2,
            'created_at': '2026-12-16T09:00:00Z',
            'updated_at': '2026-12-16T09:05:00Z',
          },
          'messages': [
            {
              'message_id': 'm1',
              'role': 'user',
              'content': 'தண்ணீர் எவ்வளவு குடிக்க வேண்டும்?',
              'language': 'ta',
              'timestamp': '2026-12-16T09:00:00Z',
            },
            {
              'message_id': 'm2',
              'role': 'assistant',
              'content': 'போதுமான தண்ணீர் குடிக்கவும்.',
              'language': 'ta',
              'timestamp': '2026-12-16T09:05:00Z',
            },
          ],
          'total_messages': 2,
          'has_more': false,
        };
      };

      final client = AiChatApiClient(
        httpClient: httpClient,
        baseUrl: 'http://10.0.2.2:8000/api/v1',
        tokenProvider: ({bool forceRefresh = false}) async => 'mom-token',
      );
      final repo = BackendMomConversationRepository(apiClient: client);

      final list = await repo.fetchConversations();
      expect(list.length, 1);
      expect(list.first.conversationId, 'conv-mom-1');

      final msgs = await repo.fetchMessages('conv-mom-1');
      expect(msgs.length, 2);
      expect(msgs[0].role, MomChatRole.user);
      expect(msgs[1].role, MomChatRole.assistant);
    });
  });

  group('Dad live service & retry UI without duplicate messages', () {
    test('BackendDadAssistantService sends Tamil context and restores history',
        () async {
      final httpClient = _FakeAiHttpClient();
      httpClient.handler = (req) async {
        if (req.method == 'POST') {
          return {
            'success': true,
            'conversation': {
              'conversation_id': 'conv-dad-1',
              'uid': 'dad-1',
              'portal_role': 'dad',
              'language': 'ta',
              'title': 'Support Mom',
              'last_message_preview': 'அன்புடன் உதவுங்கள்.',
              'message_count': 2,
              'created_at': '2026-12-16T10:00:00Z',
              'updated_at': '2026-12-16T10:00:00Z',
            },
            'assistant_message': {
              'role': 'assistant',
              'content': 'அன்புடன் உதவுங்கள்.',
              'language': 'ta',
              'timestamp': '2026-12-16T10:00:00Z',
            },
          };
        }
        return {
          'success': true,
          'conversations': [
            {
              'conversation_id': 'conv-dad-1',
              'uid': 'dad-1',
              'portal_role': 'dad',
              'language': 'ta',
              'title': 'Support Mom',
              'last_message_preview': 'அன்புடன் உதவுங்கள்.',
              'message_count': 2,
              'created_at': '2026-12-16T10:00:00Z',
              'updated_at': '2026-12-16T10:00:00Z',
            }
          ],
        };
      };

      final client = AiChatApiClient(
        httpClient: httpClient,
        baseUrl: 'http://10.0.2.2:8000/api/v1',
        tokenProvider: ({bool forceRefresh = false}) async => 'dad-token',
      );
      final dadService = BackendDadAssistantService(apiClient: client);

      final reply = await dadService.sendMessage(
        history: [
          DadChatMessage(
            id: '1',
            isUser: true,
            content: 'எப்படி உதவலாம்?',
            timestamp: DateTime(2026, 12, 16),
          ),
        ],
        context: const DadAssistantContext(
          pregnancyWeek: 28,
          language: AppLanguage.tamil,
        ),
      );
      expect(reply.content, 'அன்புடன் உதவுங்கள்.');
      expect(reply.conversation?.id, 'conv-dad-1');
      expect(httpClient.requests.first.body?['language'], 'ta');
      expect(httpClient.requests.first.body?['pregnancy_week'], 28);

      final history = await dadService.fetchConversations(language: 'ta');
      expect(history.length, 1);
      expect(history.first.id, 'conv-dad-1');
    });

    testWidgets('DadAiAssistantView retries failed send without duplicating user message',
        (WidgetTester tester) async {
      final httpClient = _FakeAiHttpClient();
      var attempts = 0;
      httpClient.handler = (req) async {
        if (req.method == 'GET') {
          return {'success': true, 'conversations': []};
        }
        attempts++;
        if (attempts == 1) {
          throw const ApiException(message: 'Rate limit', statusCode: 429);
        }
        return {
          'success': true,
          'conversation': {
            'conversation_id': 'conv-dad-retry',
            'uid': 'dad-1',
            'portal_role': 'dad',
            'language': 'en',
            'title': 'Help',
            'last_message_preview': 'Be supportive.',
            'message_count': 2,
            'created_at': '2026-12-16T10:00:00Z',
            'updated_at': '2026-12-16T10:00:00Z',
          },
          'assistant_message': {
            'role': 'assistant',
            'content': 'Be supportive.',
            'language': 'en',
            'timestamp': '2026-12-16T10:00:00Z',
          },
        };
      };

      final client = AiChatApiClient(
        httpClient: httpClient,
        baseUrl: 'http://10.0.2.2:8000/api/v1',
        tokenProvider: ({bool forceRefresh = false}) async => 'dad-token',
      );
      final dadService = BackendDadAssistantService(apiClient: client);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DadAiAssistantView(service: dadService),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'How can I help today?');
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pumpAndSettle();

      expect(find.textContaining('Too many requests right now'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Be supportive.'), findsOneWidget);
      // User message appears only once (no duplicate on retry).
      expect(find.text('How can I help today?'), findsOneWidget);
    });
  });
}
