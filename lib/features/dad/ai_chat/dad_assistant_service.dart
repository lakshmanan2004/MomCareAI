import '../../../app/localization/language_controller.dart';
import '../../../core/network/ai_chat_api_client.dart';
import 'dad_assistant_models.dart';

enum DadAssistantErrorKind {
  unauthorized,
  forbidden,
  rateLimited,
  timeout,
  network,
  server,
}

class DadAssistantException implements Exception {
  const DadAssistantException({
    required this.kind,
    required this.message,
  });

  final DadAssistantErrorKind kind;
  final String message;

  @override
  String toString() => message;
}

class DadAssistantReply {
  const DadAssistantReply({
    required this.content,
    required this.followUps,
    required this.timestamp,
    this.conversation,
  });

  final String content;
  final List<String> followUps;
  final DateTime timestamp;
  final DadConversation? conversation;
}

/// Abstract service interface for Dad AI Assistant responses.
///
/// Designed so Gemini backend integration can replace [MockDadAssistantService]
/// without changing UI presentation or conversation state.
abstract class DadAssistantService {
  Future<DadAssistantReply> sendMessage({
    required List<DadChatMessage> history,
    required DadAssistantContext context,
  });
}

/// Local mock response provider (no Gemini API calls).
class MockDadAssistantService implements DadAssistantService {
  const MockDadAssistantService();

  @override
  Future<DadAssistantReply> sendMessage({
    required List<DadChatMessage> history,
    required DadAssistantContext context,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 280));
    final lastUserText = history.lastWhere((m) => m.isUser).content;
    final lower = lastUserText.toLowerCase();
    final isTamil = context.language == AppLanguage.tamil;
    final weekLabel = context.pregnancyWeek != null
        ? 'Week ${context.pregnancyWeek}'
        : 'this stage';

    if (isTamil) {
      if (lower.contains('மருத்துவ') || lower.contains('பிரசவ')) {
        return DadAssistantReply(
          content:
              '### மருத்துவமனை & சந்திப்பு தயாரிப்பு (மாதிரி வழிகாட்டி)\n- மருத்துவக் கோப்புகள் மற்றும் அடையாள அட்டைகளைத் தயாராக வைக்கவும்\n- மருத்துவரிடம் கேட்க வேண்டிய கேள்விகளைக் குறிப்பெடுக்கவும்\n- அம்மா மற்றும் குழந்தைக்குத் தேவையான உடைகளை முன்கூட்டியே அடுக்கவும்',
          followUps: const [
            'மருத்துவமனை பையில் என்ன வைக்க வேண்டும்?',
            'அம்மாவிற்கு மனரீதியாக எப்படி ஆதரவு அளிக்கலாம்?',
          ],
          timestamp: DateTime.now(),
        );
      }

      return DadAssistantReply(
        content:
            '### அப்பா வழிகாட்டி (மாதிரி பதில்)\n- அம்மாவிற்கு குடிக்கத் தண்ணீர் மற்றும் சத்தான சிற்றுண்டி அருகில் வைக்கவும்\n- தினசரி சிறு நடைப்பயிற்சி மற்றும் ஓய்வில் உடன் இருக்கவும்\n- அம்மாவின் உணர்வுகளைக் கவனமாகக் கேட்டு அன்புடன் ஆதரவு அளிக்கவும்',
        followUps: const [
          'இந்த வாரம் என் குழந்தை எப்படி வளர்கிறது?',
          'கடைசி மூன்று மாதங்களில் அம்மாவிற்கு எப்படி உதவலாம்?',
        ],
        timestamp: DateTime.now(),
      );
    }

    if (lower.contains('baby') || lower.contains('developing')) {
      return DadAssistantReply(
        content:
            '### Baby Development ($weekLabel Preview)\n- Baby is growing steadily and becoming more responsive to familiar voices\n- Talking, reading, or playing soft music near Mom\'s bump is a wonderful way to bond',
        followUps: const [
          'How should I prepare for my newborn?',
          'How can I support Mom during pregnancy?',
        ],
        timestamp: DateTime.now(),
      );
    }

    if (lower.contains('appointment') ||
        lower.contains('delivery') ||
        lower.contains('newborn') ||
        lower.contains('hygiene')) {
      return DadAssistantReply(
        content:
            '### Practical Dad Checklist (Demo)\n- Keep prenatal clinic records and ID cards organized\n- Pack comfortable clothes, phone chargers, and snacks for delivery day\n- Practice gentle swaddling and safe sleep basics before baby arrives',
        followUps: const [
          'What should I know about pregnancy nutrition?',
          'How can I emotionally support Mom?',
        ],
        timestamp: DateTime.now(),
      );
    }

    return DadAssistantReply(
      content:
          '### Supporting Mom ($weekLabel Demo)\n- Keep hydration and balanced snacks within easy reach\n- Take over tiring evening chores so Mom can rest comfortably\n- Listen patiently without rushing to fix things—presence matters most',
      followUps: const [
        'What should I prepare for upcoming appointments?',
        'How can I help when Mom feels tired?',
      ],
      timestamp: DateTime.now(),
    );
  }
}

/// Production backend service adapter for Dad Portal AI conversations.
class BackendDadAssistantService implements DadAssistantService {
  const BackendDadAssistantService({this.apiClient});

  final AiChatApiClient? apiClient;

  AiChatApiClient get _client => apiClient ?? AiChatApiClient();

  @override
  Future<DadAssistantReply> sendMessage({
    required List<DadChatMessage> history,
    required DadAssistantContext context,
    String? conversationId,
  }) async {
    final lastUser = history.lastWhere(
      (m) => m.isUser,
      orElse: () => DadChatMessage(
        id: 'empty',
        isUser: true,
        content: '',
        timestamp: DateTime.now(),
      ),
    );
    final language = context.language == AppLanguage.tamil ? 'ta' : 'en';
    final effectiveConvId = (conversationId != null &&
            conversationId.trim().isNotEmpty &&
            !conversationId.startsWith('dad_conv_'))
        ? conversationId.trim()
        : null;

    try {
      final response = await _client.sendMessage(
        conversationId: effectiveConvId,
        message: lastUser.content,
        language: language,
        pregnancyWeek: context.pregnancyWeek,
      );

      final assistantJson =
          response['assistant_message'] as Map<String, dynamic>? ?? const {};
      final convJson = response['conversation'] as Map<String, dynamic>?;
      final content = (assistantJson['content'] as String? ?? '').trim();

      if (content.isEmpty) {
        throw DadAssistantException(
          kind: DadAssistantErrorKind.server,
          message: language == 'ta'
              ? 'AI உதவியாளர் காலியான பதிலை அனுப்பியது. மீண்டும் முயற்சிக்கவும்.'
              : 'AI assistant returned an empty response. Please try again.',
        );
      }

      final rawFollowUps = response['follow_ups'] as List<dynamic>? ?? const [];
      final followUps = rawFollowUps.whereType<String>().toList();
      final timestamp =
          DateTime.tryParse(assistantJson['timestamp'] as String? ?? '') ??
              DateTime.now();

      DadConversation? conversation;
      if (convJson != null) {
        conversation = DadConversation(
          id: convJson['conversation_id'] as String? ?? '',
          title: convJson['title'] as String? ?? 'DadCare AI Chat',
          updatedAt:
              DateTime.tryParse(convJson['updated_at'] as String? ?? '') ??
                  DateTime.now(),
          messages: const [],
        );
      }

      return DadAssistantReply(
        content: content,
        followUps: followUps,
        timestamp: timestamp,
        conversation: conversation,
      );
    } on AiChatApiException catch (e) {
      throw DadAssistantException(
        kind: _mapErrorKind(e.kind),
        message: e.message,
      );
    }
  }

  Future<List<DadConversation>> fetchConversations({
    int limit = 20,
    String? cursor,
    String language = 'en',
  }) async {
    try {
      final response = await _client.fetchConversations(
        limit: limit,
        cursor: cursor,
        language: language,
      );
      final rawList = response['conversations'] as List<dynamic>? ?? const [];
      final results = <DadConversation>[];
      for (final item in rawList) {
        if (item is! Map<String, dynamic>) continue;
        final id = item['conversation_id'] as String? ?? '';
        if (id.isEmpty) continue;
        results.add(
          DadConversation(
            id: id,
            title: item['title'] as String? ?? 'DadCare AI Chat',
            updatedAt:
                DateTime.tryParse(item['updated_at'] as String? ?? '') ??
                    DateTime.now(),
            messages: const [],
          ),
        );
      }
      return results;
    } on AiChatApiException catch (e) {
      throw DadAssistantException(
        kind: _mapErrorKind(e.kind),
        message: e.message,
      );
    }
  }

  Future<List<DadChatMessage>> fetchConversationMessages(
    String conversationId, {
    String language = 'en',
  }) async {
    try {
      final response = await _client.fetchConversationDetail(
        conversationId,
        language: language,
      );
      final rawMessages = response['messages'] as List<dynamic>? ?? const [];
      final messages = <DadChatMessage>[];
      for (final item in rawMessages) {
        if (item is! Map<String, dynamic>) continue;
        messages.add(
          DadChatMessage(
            id: item['message_id'] as String? ??
                'msg_${DateTime.now().microsecondsSinceEpoch}',
            isUser: item['role'] != 'assistant',
            content: item['content'] as String? ?? '',
            timestamp:
                DateTime.tryParse(item['timestamp'] as String? ?? '') ??
                    DateTime.now(),
          ),
        );
      }
      return messages;
    } on AiChatApiException catch (e) {
      throw DadAssistantException(
        kind: _mapErrorKind(e.kind),
        message: e.message,
      );
    }
  }

  DadAssistantErrorKind _mapErrorKind(AiChatApiErrorKind kind) {
    switch (kind) {
      case AiChatApiErrorKind.unauthorized:
        return DadAssistantErrorKind.unauthorized;
      case AiChatApiErrorKind.forbidden:
        return DadAssistantErrorKind.forbidden;
      case AiChatApiErrorKind.rateLimited:
        return DadAssistantErrorKind.rateLimited;
      case AiChatApiErrorKind.timeout:
        return DadAssistantErrorKind.timeout;
      case AiChatApiErrorKind.network:
        return DadAssistantErrorKind.network;
      case AiChatApiErrorKind.server:
        return DadAssistantErrorKind.server;
    }
  }
}
